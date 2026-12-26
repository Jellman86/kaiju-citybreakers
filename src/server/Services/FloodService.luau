--!strict

-- Lets the sea into a city in The Deep when the kaiju walks through its dome, or the air
-- out of one on the moon. The rush
-- throws commanders and shoves vehicles, hardest near the hole. It happens to a city
-- once in a round: after that it is full. The kaiju and its young belong in the sea and
-- feel nothing.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FactoryContract = require(ReplicatedStorage.Shared.FactoryContract)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local Launch = require(script.Parent.Parent.World.Launch)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VehicleDrive = require(ReplicatedStorage.Shared.VehicleDrive)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local STEP_SECONDS = 0.05
-- Where a vehicle feels for walls: across it, from its middle.
local FEELERS = { -4, 0, 4 }
local NOSE = 9

type Flood = {
	dome: FloodRules.Dome,
	breach: Vector3,
	startedAt: number,
	-- Whatever it has already hit.
	passed: { [Instance]: boolean },
}
type Slide = {
	model: Model,
	push: Vector3,
	furthest: number,
	gone: number,
	startedAt: number,
}

local FloodService = {}
FloodService.__index = FloodService

function FloodService.new(remote: RemoteEvent, roundService: any, enemyService: any)
	local self = setmetatable({}, FloodService)
	self._remote = remote
	self._roundService = roundService
	self._enemyService = enemyService
	-- For whoever comes to look later.
	local folder = Instance.new("Folder")
	folder.Name = FloodRules.FolderName
	folder.Parent = ReplicatedStorage
	self._folder = folder
	self._broken = {} :: { [string]: { [number]: boolean } }
	self._floods = {} :: { [string]: Flood }
	self._slides = {} :: { Slide }
	self._clock = 0
	self._connection = nil :: RBXScriptConnection?
	return self
end

function FloodService:Clear()
	table.clear(self._broken)
	table.clear(self._floods)
	table.clear(self._slides)
	for name in self._folder:GetAttributes() do
		self._folder:SetAttribute(name, nil)
	end
end

function FloodService:_watchGlass(now: number)
	local kaiju = KaijuLocator.Character()
	local root = if kaiju then kaiju:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if kaiju then kaiju:FindFirstChildOfClass("Humanoid") else nil
	if
		not root
		or not root:IsA("BasePart")
		or not humanoid
		or humanoid.Health <= 0
		or not WorldPlan.HasDomes(WorldPlan.RegionAt(root.Position.X))
	then
		return
	end
	local giant = root.Position
	for _, city in WorldPlan.CitiesOf(WorldPlan.RegionAt(giant.X).id) do
		local cityId = city.cityId
		local broken = self._broken[cityId] or {}
		local fresh = {}
		for _, sector in FloodRules.SectorsAt(city.center, WorldPlan.DomeRadius, giant) do
			if not broken[sector] then
				broken[sector] = true
				table.insert(fresh, sector)
			end
		end
		if #fresh == 0 then
			continue
		end
		self._broken[cityId] = broken
		local gone = {}
		for sector in broken do
			table.insert(gone, tostring(sector))
		end
		self._folder:SetAttribute(cityId .. FloodRules.GlassSuffix, table.concat(gone, ","))
		local isFirst = self._floods[cityId] == nil
		if isFirst then
			local dome = WorldPlan.DomeOf(city)
			self._floods[cityId] = {
				dome = dome,
				breach = FloodRules.Breach(dome, giant),
				startedAt = now,
				passed = {},
			}
			self._folder:SetAttribute(cityId, workspace:GetServerTimeNow())
		end
		self._remote:FireAllClients({
			cityId = cityId,
			sectors = fresh,
			giant = giant,
			startedAt = if isFirst then self._folder:GetAttribute(cityId) else nil,
		})
	end
end

-- How hard the water has just hit something, or nil if it has not got there, has been
-- there already, or never will.
function FloodService:_hit(flood: Flood, target: Instance, position: Vector3, rush: number): number?
	if flood.passed[target] or not FloodRules.IsInside(flood.dome, position) then
		return nil
	end
	local distance = (position - flood.breach).Magnitude
	if distance > rush then
		return nil
	end
	flood.passed[target] = true
	return FloodRules.Strength(flood.dome, distance)
end

function FloodService:_hitCommanders(flood: Flood, rush: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			not character
			or not humanoid
			or not root
			or not root:IsA("BasePart")
			or not PlayerRole.IsHuman(player)
		then
			continue
		end
		local strength = self:_hit(flood, character, root.Position, rush)
		if strength and strength > FloodRules.Harmless and VehicleContract.IsOnFoot(player) then
			Launch.Strike(
				character,
				humanoid,
				math.min(FloodRules.Scratch, humanoid.Health * FloodRules.MostOfHealth),
				root.Position - FloodRules.Push(flood.dome, flood.breach, root.Position) * 10,
				"Flood"
			)
		end
	end
end

function FloodService:_hitVehicles(flood: Flood, rush: number, now: number)
	for _, target in self._enemyService:GetTargets() do
		local model = target.character
		if
			target.team ~= FactoryContract.Team.Human
			or not CollectionService:HasTag(model, VehicleContract.Tag)
		then
			continue
		end
		local position = model:GetPivot().Position
		local strength = self:_hit(flood, model, position, rush)
		if not strength then
			continue
		end
		self._enemyService:Stun(target.id, FloodRules.VehicleStunSeconds)
		table.insert(self._slides, {
			model = model,
			push = FloodRules.Push(flood.dome, flood.breach, position),
			furthest = FloodRules.Slide(strength),
			gone = 0,
			startedAt = now,
		})
	end
end

local function hasRoom(model: Model, frame: CFrame, step: Vector3): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { model }
	params.RespectCanCollide = true
	local across = step.Unit:Cross(Vector3.yAxis)
	for _, side in FEELERS do
		local from = frame.Position + across * side + Vector3.new(0, 2, 0)
		if workspace:Raycast(from, step + step.Unit * NOSE, params) then
			return false
		end
	end
	return true
end

function FloodService:_sweep(now: number)
	for index = #self._slides, 1, -1 do
		local slide = self._slides[index]
		local model = slide.model
		local health = model:GetAttribute(VehicleContract.Attribute.Health)
		if not model:IsDescendantOf(workspace) or type(health) ~= "number" or health <= 0 then
			table.remove(self._slides, index)
			continue
		end
		local done = math.clamp((now - slide.startedAt) / FloodRules.SlideSeconds, 0, 1)
		local wanted = slide.furthest * (1 - (1 - done) ^ 2)
		local step = slide.push * (wanted - slide.gone)
		slide.gone = wanted
		if step.Magnitude > 0.01 then
			local frame = model:GetPivot()
			if not hasRoom(model, frame, step) then
				table.remove(self._slides, index)
				continue
			end
			model:PivotTo(frame + step)
			-- Whoever is driving is told where the water took them.
			model:SetAttribute(VehicleDrive.ResetAttribute, frame + step)
		end
		if done >= 1 then
			table.remove(self._slides, index)
		end
	end
end

function FloodService:_step()
	local now = os.clock()
	if self._roundService:GetPhase() ~= "Active" then
		return
	end
	self:_watchGlass(now)
	for _, flood in self._floods do
		local seconds = now - flood.startedAt
		-- One step more, so that the far side is not missed.
		if seconds <= FloodRules.RushSeconds + STEP_SECONDS * 4 then
			local rush = FloodRules.Rush(flood.dome, seconds)
			self:_hitCommanders(flood, rush)
			self:_hitVehicles(flood, rush, now)
		end
	end
	self:_sweep(now)
end

function FloodService:Start()
	if self._connection then
		return
	end
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= STEP_SECONDS then
			self._clock = 0
			self:_step()
		end
	end)
end

function FloodService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self:Clear()
end

return FloodService
