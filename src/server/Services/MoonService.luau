--!strict

-- The moon's own rules, as the server keeps them: how hard the ground pulls, which cities
-- still hold their weight, the kaiju's long leap, and the cable that ends one early
-- (MoonRules, docs/MOON.md). On the other maps it only sets their gravity, which a round of
-- LOW GRAVITY changes (RoundTwist). Nothing else on the server sets it.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local STEP_SECONDS = 0.1
-- A cable holds on a little further out than it can be fired.
local STRETCH = 1.3
-- Further off the ground than this and there is something to drag it down from.
local OFF_THE_GROUND = 24
local CABLE = Color3.fromRGB(170, 236, 255)

type Cable = { ship: Model, kaiju: Model, endsAt: number, parts: { Instance } }

local MoonService = {}
MoonService.__index = MoonService

function MoonService.new(onSent: (velocity: Vector3) -> ())
	return setmetatable({
		-- Tells the computer's kaiju to go. A player's own device moves theirs.
		_onSent = onSent,
		_isOn = false,
		_stations = nil :: { [string]: Model }?,
		_cable = nil :: Cable?,
		_restUntil = 0,
		_clock = 0,
		_connection = nil :: RBXScriptConnection?,
	}, MoonService)
end

function MoonService:SetMap(map: MapRoster.Map)
	self._isOn = map.id == WorldPlan.Moon.id
	-- First, as it takes back what was set before.
	self:Clear()
	local gravity = RoundTwist.Gravity(map.gravity)
	workspace.Gravity = gravity
	-- What drives by itself, and whoever walks, asks MoonRules and not the workspace.
	ReplicatedStorage:SetAttribute(
		MoonRules.LightAttribute,
		if gravity < map.gravity then true else nil
	)
end

-- Between two rounds everybody is in the lobby, which is always on Earth.
function MoonService:Clear()
	ReplicatedStorage:SetAttribute(MoonRules.LightAttribute, nil)
	workspace.Gravity = MoonRules.EarthGravity
	self:Snap()
	self._restUntil = 0
	self:_weigh()
end

function MoonService:_findStations(): { [string]: Model }
	local known = self._stations
	if known then
		return known
	end
	local wanted = {}
	for _, city in WorldPlan.CitiesOf(WorldPlan.Moon.id) do
		wanted[WorldPlan.PowerStationId(city.cityId)] = city.cityId
	end
	local found = {}
	for _, model in CollectionService:GetTagged(DestructibleContract.Tag) do
		local cityId = wanted[model:GetAttribute(DestructibleContract.Attribute.StructureId)]
		if cityId and model:IsA("Model") then
			found[cityId] = model
		end
	end
	self._stations = found
	return found
end

-- A city keeps its weight for as long as its power station stands.
function MoonService:_weigh()
	if not self._isOn then
		return
	end
	for cityId, station in self:_findStations() do
		local stands = station:GetAttribute(DestructibleContract.Attribute.State) ~= "Collapsed"
		local name = MoonRules.HeavyPrefix .. cityId
		if ReplicatedStorage:GetAttribute(name) ~= stands then
			ReplicatedStorage:SetAttribute(name, stands)
		end
	end
end

-- Off it goes, up or down.
function MoonService:Send(kaiju: Model, velocity: Vector3)
	kaiju:SetAttribute(MoonRules.LeapAttribute, velocity)
	self._onSent(velocity)
	task.delay(1, function()
		if kaiju:GetAttribute(MoonRules.LeapAttribute) == velocity then
			kaiju:SetAttribute(MoonRules.LeapAttribute, nil)
		end
	end)
end

local function rootOf(kaiju: Model): BasePart?
	local humanoid = kaiju:FindFirstChildOfClass("Humanoid")
	local root = kaiju:FindFirstChild("HumanoidRootPart")
	return if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then root else nil
end

local function isUp(kaiju: Model, root: BasePart): boolean
	local humanoid = kaiju:FindFirstChildOfClass("Humanoid") :: Humanoid
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { kaiju }
	params.RespectCanCollide = true
	local reach = root.Size.Y / 2 + humanoid.HipHeight + OFF_THE_GROUND
	return workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), params) == nil
end

-- A gunship has hit the kaiju, and its cable has gone with the shot.
function MoonService:Catch(ship: Model)
	if not self._isOn or self._cable or not CollectionService:HasTag(ship, VehicleContract.Tag) then
		return
	end
	local now = workspace:GetServerTimeNow()
	local kaiju = KaijuLocator.Character()
	local root = if kaiju then rootOf(kaiju) else nil
	local hook = ship:FindFirstChild("Fuselage")
	if
		now < self._restUntil
		or not kaiju
		or not root
		or not hook
		or not hook:IsA("BasePart")
		or (hook.Position - root.Position).Magnitude > MoonRules.CableReach
	then
		return
	end
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Parent, to.Parent = hook, root
	local rope = Instance.new("Beam")
	rope.Name = "Tether"
	rope.Attachment0, rope.Attachment1 = from, to
	rope.Width0, rope.Width1 = 1.5, 1.5
	rope.FaceCamera = true
	rope.LightEmission, rope.LightInfluence = 0.7, 0
	rope.Color = ColorSequence.new(CABLE)
	rope.Transparency = NumberSequence.new(0.05)
	rope.Parent = hook
	self._cable = {
		ship = ship,
		kaiju = kaiju,
		endsAt = now + MoonRules.CableSeconds,
		parts = { rope, from, to } :: { Instance },
	}
	kaiju:SetAttribute(MoonRules.TetheredAttribute, now + MoonRules.CableSeconds)
	if isUp(kaiju, root) then
		self:Send(kaiju, Vector3.new(0, -MoonRules.CableDrag, 0))
	end
end

-- The cable is gone: torn by a charge, run out, or with nobody left to hold it.
function MoonService:Snap()
	local cable = self._cable
	if not cable then
		return
	end
	self._cable = nil
	self._restUntil = workspace:GetServerTimeNow() + MoonRules.CableRest
	for _, part in cable.parts do
		part:Destroy()
	end
	cable.kaiju:SetAttribute(MoonRules.TetheredAttribute, nil)
end

function MoonService:_holdCable()
	local cable = self._cable
	if not cable then
		return
	end
	local root = rootOf(cable.kaiju)
	local health = cable.ship:GetAttribute(VehicleContract.Attribute.Health)
	if
		workspace:GetServerTimeNow() >= cable.endsAt
		or not root
		or not cable.kaiju:IsDescendantOf(workspace)
		or not cable.ship:IsDescendantOf(workspace)
		or (type(health) == "number" and health <= 0)
		or (cable.ship:GetPivot().Position - root.Position).Magnitude
			> MoonRules.CableReach * STRETCH
	then
		self:Snap()
	end
end

function MoonService:Start()
	if self._connection then
		return
	end
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._isOn and self._clock >= STEP_SECONDS then
			self._clock = 0
			self:_weigh()
			self:_holdCable()
		end
	end)
end

function MoonService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self:Snap()
end

return MoonService
