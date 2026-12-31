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
local VehicleShove = require(script.Parent.Parent.World.VehicleShove)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local STEP_SECONDS = 0.05

type Flood = {
	dome: FloodRules.Dome,
	breach: Vector3,
	startedAt: number,
	-- Whatever it has already hit.
	passed: { [Instance]: boolean },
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
	self._clock = 0
	self._connection = nil :: RBXScriptConnection?
	return self
end

function FloodService:Clear()
	table.clear(self._broken)
	table.clear(self._floods)
	VehicleShove.Clear()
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

-- Whether there is still glass between two places. The missiles of whoever flies outside go
-- in by the way the kaiju did, or not at all.
function FloodService:IsGlassBetween(from: Vector3, to: Vector3): boolean
	for _, city in WorldPlan.CitiesOf(WorldPlan.RegionAt(to.X).id) do
		if WorldPlan.HasDomes(WorldPlan.RegionAt(to.X)) then
			local sector = FloodRules.SectorBetween(WorldPlan.DomeOf(city), from, to)
			if sector and not (self._broken[city.cityId] or {})[sector] then
				return true
			end
		end
	end
	return false
end

-- For somebody under glass: which way the hole nearest to it lies, from the middle of the
-- city. Nil in the open, and where nothing is broken.
function FloodService:HoleBy(position: Vector3): (WorldPlan.CityPlan?, Vector3?)
	if not WorldPlan.HasDomes(WorldPlan.RegionAt(position.X)) then
		return nil, nil
	end
	for _, city in WorldPlan.CitiesOf(WorldPlan.RegionAt(position.X).id) do
		if FloodRules.IsInside(WorldPlan.DomeOf(city), position) then
			local offset = position - city.center
			local best, most = nil :: Vector3?, -math.huge
			for sector in self._broken[city.cityId] or {} do
				local out = FloodRules.SectorOut(sector)
				local along = offset:Dot(out)
				if along > most then
					best, most = out, along
				end
			end
			return city, best
		end
	end
	return nil, nil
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
				if flood.dome.airless then "Vacuum" else "Flood"
			)
		end
	end
end

function FloodService:_hitVehicles(flood: Flood, rush: number)
	for _, target in self._enemyService:GetTargets() do
		local model = target.character
		if
			target.team ~= FactoryContract.Team.Human
			or not CollectionService:HasTag(model, VehicleContract.Tag)
			or model:GetAttribute(VehicleContract.Attribute.Archetype)
				== VehicleContract.Archetype.Jet
		then
			continue
		end
		local position = model:GetPivot().Position
		local strength = self:_hit(flood, model, position, rush)
		if not strength then
			continue
		end
		self._enemyService:Stun(target.id, FloodRules.VehicleStunSeconds)
		VehicleShove.Push(
			model,
			FloodRules.Push(flood.dome, flood.breach, position),
			FloodRules.Slide(flood.dome, strength),
			FloodRules.SlideSeconds
		)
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
			self:_hitVehicles(flood, rush)
		end
	end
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
