--!strict

-- A kaiju without a player. Gathers world facts cheaply, hands them to the pure
-- KaijuMind decision core, and carries out the resulting movement, positioning,
-- and telegraphed attacks through CombatService.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local HeartRules = require(ReplicatedStorage.Shared.HeartRules)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuMind = require(script.Parent.Parent.World.KaijuMind)
local KaijuNavigator = require(script.Parent.Parent.World.KaijuNavigator)
local KaijuRetreat = require(script.Parent.Parent.World.KaijuRetreat)
local KaijuRig = require(script.Parent.Parent.World.KaijuRig)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local KaijuSight = require(script.Parent.Parent.World.KaijuSight)
local KaijuSprint = require(ReplicatedStorage.Shared.KaijuSprint)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local Leap = require(ReplicatedStorage.Shared.Leap)
local LeapRules = require(ReplicatedStorage.Shared.LeapRules)
local LiftRules = require(ReplicatedStorage.Shared.LiftRules)
local LockRules = require(ReplicatedStorage.Shared.LockRules)
local LockTarget = require(ReplicatedStorage.Shared.LockTarget)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Refuges = require(script.Parent.Parent.World.Refuges)
local RetreatRules = require(ReplicatedStorage.Shared.RetreatRules)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local RoundLength = require(ReplicatedStorage.Shared.RoundLength)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local TauntRules = require(ReplicatedStorage.Shared.TauntRules)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TurretDefinitions = require(ReplicatedStorage.Shared.TurretDefinitions)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VolleyRules = require(ReplicatedStorage.Shared.VolleyRules)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)
local WildRules = require(ReplicatedStorage.Shared.WildRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

-- Somewhere to stand for a moment on the way, and for how much longer there is any point.
export type Errand = { id: string, center: Vector3, seconds: number }
type Structure = {
	id: string,
	model: Model,
	position: Vector3,
	radius: number,
	height: number,
	isCore: boolean,
	cityId: string?,
}

type Body = {
	model: Model,
	kind: KaijuRoster.Kind,
	humanoid: Humanoid,
	root: BasePart,
	idle: AnimationTrack?,
	walk: AnimationTrack?,
}

type TrackedPos = {
	position: Vector3,
	velocity: Vector3,
	at: number,
}

type ThreatHandle = {
	id: string,
	kind: "Turret" | "Vehicle" | "Commander",
	model: Model,
	root: BasePart?,
	obs: KaijuMind.ThreatObs,
}

type TownIndex = {
	position: Vector3,
	structures: { Structure },
}

local WALK_ANIMATION = "rbxassetid://507777826"
local IDLE_ANIMATION = "rbxassetid://507766388"

local STRIKE_REACH = 62
-- It has the other attacks to think about too, and no thumbs to slow it down.
local POWER_COOLDOWN_SCALE = 1.8
-- It throws this much of what a player would.
local AI_VOLLEY = 0.45
-- What flies is only worth it from here on in, as a share of how far it can throw.
local AI_AIR_REACH = 0.72
local ARRIVAL_RADIUS = 48
-- It leaps rather than walks when there is this far to go, and lands short by this much.
local WORTH_A_LEAP = 210
local LEAP_SHORT = 30
local LEAP_FACING = 0.6
-- It charges on its way out of a city when it is going this nearly straight ahead.
local CHARGE_FACING = 0.92
-- It fights a cable for this long before it thinks of tearing it.
local STRAIN_SECONDS = 1.6
local TURN_RATE_TRAVEL = math.rad(98)
local TURN_RATE_COMBAT = math.rad(140)
local TURN_DEADZONE = 0.015
local STUCK_SECONDS = 1.15
local STUCK_DISTANCE = 9
local BUCKET_SIZE = 240
local MAX_LOCAL_BUILDINGS = 28
local DEFENCE_SCAN_INTERVAL = 0.6
-- How long a commander far away stays worth looking for after a hit.
local CALL_OUT_MEMORY_SECONDS = 5
local WEAK_SPOT_SPIKE = 1.6
local HORIZONTAL = Vector3.new(1, 0, 1)

local settings = Config.AiKaiju

local AiKaijuService = {}
AiKaijuService.__index = AiKaijuService

local function flat(vector: Vector3): Vector3
	return vector * HORIZONTAL
end

local function bucketKey(x: number, z: number): string
	return `{math.floor(x / BUCKET_SIZE)}:{math.floor(z / BUCKET_SIZE)}`
end

local function isStanding(structure: Structure): boolean
	return structure.model.Parent ~= nil
		and structure.model:GetAttribute(DestructibleContract.Attribute.State) ~= "Collapsed"
end

local function isHostileModel(model: Instance): boolean
	if not model:IsA("Model") or not model:IsDescendantOf(workspace) then
		return false
	end
	if model:GetAttribute(TurretContract.Attribute.OwnerTeam) ~= PlayerRole.Human then
		return false
	end
	local health = model:GetAttribute(TurretContract.Attribute.Health)
		or model:GetAttribute(VehicleContract.Attribute.Health)
	return type(health) ~= "number" or health > 0
end

-- They come and go too fast to be worth turning round for, so they are not among the things
-- it makes up its mind about. It throws at them when it has something to throw, and swats
-- what comes too near.
local function isJet(model: Instance): boolean
	return model:GetAttribute(VehicleContract.Attribute.Archetype) == VehicleContract.Archetype.Jet
end

local function jetsNear(position: Vector3, reach: number): { Model }
	local near = {} :: { Model }
	for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
		if
			model:IsA("Model")
			and isJet(model)
			and flat(model:GetPivot().Position - position).Magnitude < reach
		then
			table.insert(near, model)
		end
	end
	return near
end

local function buildMindConfig(): KaijuMind.MindConfig
	local cfg = table.clone(Config.AiKaiju) :: any
	cfg.BeamRange = Config.Combat.BeamRange
	cfg.StrikeReach = STRIKE_REACH
	cfg.QuakeInnerRadius = Config.Combat.QuakeRings[2].radius
	cfg.QuakeOuterRadius = Config.Combat.QuakeRings[3].radius
	return cfg :: KaijuMind.MindConfig
end

function AiKaijuService.new(
	roundService: any,
	combatService: any,
	cityCoreService: any,
	onDefeated: () -> ()
)
	local self = setmetatable({}, AiKaijuService)
	self._roundService = roundService
	self._combatService = combatService
	self._cityCoreService = cityCoreService
	self._onDefeated = onDefeated
	self._navigators = {} :: { [string]: any }
	for _, region in WorldPlan.Regions do
		self._navigators[region.id] = KaijuNavigator.new(region)
	end
	self._template = nil :: Model?
	self._body = nil :: Body?
	self._mind = nil :: KaijuMind.Mind?
	-- Where it can go to be left alone, and the ways round each city, for this round's map.
	self._refuges = {} :: { Refuges.Refuge }
	self._sides = {} :: { [string]: { Vector3 } }
	self._connections = {} :: { RBXScriptConnection }
	self._diedConnection = nil :: RBXScriptConnection?
	self._structures = {} :: { [string]: Structure }
	self._structureBuckets = {} :: { [string]: { Structure } }
	self._coreStructureByCity = {} :: { [string]: Structure }
	self._townIndex = {} :: { TownIndex }
	self._path = {} :: { Vector3 }
	self._pathIndex = 1
	self._pathTarget = Vector3.zero
	self._pathAt = -math.huge
	self._thinkAccumulator = 0
	self._desiredMove = Vector3.zero
	self._moveDirection = Vector3.zero
	self._facing = nil :: Vector3?
	self._turnRate = TURN_RATE_TRAVEL
	self._busyUntil = 0
	self._beaming = false
	self._spawnedAt = 0
	self._raidsUntil = 0
	self._isGentle = false
	self._nextSmashAt = 0
	self._nextSpecialAt = 0
	self._nextPowerAt = 0
	self._nextLeapAt = 0
	self._nextCarAt = 0
	self._nextHeartAt = 0
	-- The cores it has decided to break the long way, by the id of their hearts.
	self._leftHearts = {} :: { [string]: boolean }
	self._grabService = nil :: any
	self._grabbedAt = -math.huge
	-- How long each thing round it has been this close, by its id.
	self._closeSince = {} :: { [string]: number }
	self._nextBroodAt = 0
	self._nextChargeAt = 0
	self._nextCommanderAt = 0
	self._lastHealth = 0
	self._staggeredUntil = 0
	self._slowedUntil = 0
	self._lastWeakSpotEvent = nil :: KaijuMind.WeakSpotEvent?
	self._pendingSources = {} :: { KaijuMind.DamageSourceObs }
	self._pendingRecordedDamage = 0
	self._lastShotSeq = {} :: { [string]: number }
	self._lastFiredAt = {} :: { [string]: number }
	self._trackedPos = {} :: { [string]: TrackedPos }
	self._threatHandles = {} :: { [string]: ThreatHandle }
	self._cityDefenceCache = {} :: { [string]: number }
	self._cityCommandersCache = {} :: { [string]: number }
	self._activeTurretCount = 0
	self._lastDefenceScanAt = -math.huge
	self._stuckPosition = Vector3.zero
	self._stuckAt = 0
	self._stuckCount = 0
	self._sidestepUntil = 0
	self._sidestep = Vector3.zero
	self._random = Random.new()
	self._generation = 0
	-- The places out in the country worth going to, and the one it has set off for.
	self._getErrands = function(): { Errand }
		return {}
	end
	self._errandTo = nil :: string?
	self._cableSince = nil :: number?
	-- What it has to roar about, and which cities it has roared at.
	self._temper = RoarRules.NewTemper()
	-- Who has made a fool of it, until when it minds, and when somebody else may.
	self._teasedBy = nil :: string?
	-- Until when it has eyes only for those who came to a lone commander's rescue.
	self._rescueUntil = nil :: number?
	self._teasedUntil = 0
	self._teaseAgainAt = 0
	self._leap = Leap.new(function() end)
	return self
end

function AiKaijuService:_createTemplate(): Model?
	if self._template then
		return self._template
	end
	for attempt = 1, 4 do
		local ok, result = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(
				Instance.new("HumanoidDescription"),
				Enum.HumanoidRigType.R15
			)
		end)
		if ok and result then
			result.Name = "Kaiju"
			self._template = result
			return result
		end
		warn(`[AiKaijuService] Rig attempt {attempt} failed: {result}`)
		task.wait(attempt * 2)
	end
	return nil
end

-- A still, anchored kaiju for display. Yields while the rig loads.
function AiKaijuService:CreateStatue(kindId: string, scale: number): Model?
	local template = self:_createTemplate()
	if not template then
		return nil
	end
	local statue = template:Clone()
	statue.Name = "KaijuStatue"
	statue:ScaleTo(Config.StarterKaiju.PrototypeScale)
	local root = statue:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		statue:Destroy()
		return nil
	end
	root.Anchored = true
	statue:PivotTo(CFrame.new(0, 900, 0))
	statue.Parent = workspace
	KaijuRig.Dress(statue, kindId)
	-- Let the joints pull every piece into place, then freeze that pose. Scaling
	-- plain parts is exact; scaling live joints is not.
	task.wait(0.5)
	for _, descendant in statue:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		elseif descendant:IsA("Highlight") then
			descendant:Destroy()
		end
	end
	local humanoid = statue:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:Destroy()
	end
	for _, descendant in statue:GetDescendants() do
		if descendant:IsA("JointInstance") or descendant:IsA("Constraint") then
			descendant:Destroy()
		end
	end
	statue:ScaleTo(scale)
	return statue
end

local function loadTrack(
	humanoid: Humanoid,
	assetId: string,
	priority: Enum.AnimationPriority
): AnimationTrack?
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = assetId
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(animation)
	end)
	if not ok then
		return nil
	end
	track.Looped = true
	track.Priority = priority
	return track
end

function AiKaijuService:_indexStructures()
	table.clear(self._structures)
	table.clear(self._structureBuckets)
	table.clear(self._coreStructureByCity)
	table.clear(self._townIndex)

	local plan = WorldPlan.Get()
	for _, town in plan.towns do
		table.insert(self._townIndex, {
			position = town.center,
			structures = {},
		})
	end

	for _, instance in CollectionService:GetTagged(DestructibleContract.Tag) do
		local id = instance:GetAttribute(DestructibleContract.Attribute.StructureId)
		if instance:IsA("Model") and type(id) == "string" then
			local bPlan = plan.buildingById[id]
			local size = if bPlan then bPlan.size else instance:GetExtentsSize()
			local pos = if bPlan then bPlan.cframe.Position else instance:GetPivot().Position
			local cityAttr = instance:GetAttribute("CityId")
			local cityId = if type(cityAttr) == "string" and cityAttr ~= ""
				then cityAttr
				elseif bPlan then bPlan.cityId
				else nil
			local isCore = instance:GetAttribute("CoreId") ~= nil
			local structure: Structure = {
				id = id,
				model = instance,
				position = pos,
				radius = math.max(size.X, size.Z) * 0.5,
				height = size.Y,
				isCore = isCore,
				cityId = cityId,
			}
			self._structures[id] = structure
			local key = bucketKey(pos.X, pos.Z)
			local list = self._structureBuckets[key]
			if not list then
				list = {}
				self._structureBuckets[key] = list
			end
			table.insert(list, structure)

			if isCore and cityId then
				self._coreStructureByCity[cityId] = structure
			else
				for _, entry in self._townIndex do
					if flat(pos - entry.position).Magnitude < 230 then
						table.insert(entry.structures, structure)
						break
					end
				end
			end
		end
	end
	-- Not something to knock down in passing, or to hide behind.
	for cityId in self._coreStructureByCity do
		local station = self._structures[WorldPlan.PowerStationId(cityId)]
		if station then
			station.isCore = true
		end
	end
end

-- Called by server wiring when a player damages the kaiju directly or from a turret.
function AiKaijuService:RecordPlayerDamage(player: Player, amount: number, sourceKind: string)
	local body = self._body
	if not body or amount <= 0 then
		return
	end
	local now = os.clock()
	local sourceId: string? = nil
	if sourceKind == "Turret" then
		local turretId = player:GetAttribute("ActiveTurretId")
		if type(turretId) == "string" and turretId ~= "" then
			sourceId = `turret:{turretId}`
		end
	else
		sourceId = `cmd:{player.UserId}`
		-- A hit on a weak spot does 2.5 times what this weapon does anywhere else.
		if
			sourceKind ~= "Airstrike"
			and amount >= WeaponContract.Equipped(player).damage * WEAK_SPOT_SPIKE
		then
			local character = player.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			local shooterPos = if root and root:IsA("BasePart") then root.Position else nil
			local spotId = "chest"
			if shooterPos then
				local toShooter = flat(shooterPos - body.root.Position)
				local look = flat(body.root.CFrame.LookVector)
				if
					toShooter.Magnitude > 0.5
					and look.Magnitude > 0.5
					and toShooter:Dot(look) < 0
				then
					spotId = "back"
				end
			end
			self._lastWeakSpotEvent = {
				spotId = spotId,
				shooterPosition = shooterPos,
				shooterId = sourceId,
				broken = false,
				at = now,
			}
		end
	end

	if sourceId then
		self:_creditDamage(sourceId, amount, now)
	end
end

function AiKaijuService:_creditDamage(sourceId: string, amount: number, now: number)
	self._pendingRecordedDamage += amount
	table.insert(self._pendingSources, { id = sourceId, amount = amount })
	self._lastFiredAt[sourceId] = now
end

-- A commander makes fun of it where it can see (TauntService). It goes for them for a while,
-- unless it has something better to do (KaijuMind).
function AiKaijuService:Tease(player: Player)
	local now = os.clock()
	if self._body and now >= self._teaseAgainAt then
		self._teasedBy = `cmd:{player.UserId}`
		self._teasedUntil = now + TauntRules.LureSeconds
		self._teaseAgainAt = self._teasedUntil + TauntRules.LureRestSeconds
	end
end

-- Blames the vehicle that fired, whoever owns it and whether or not it has a driver.
function AiKaijuService:RecordVehicleDamage(vehicleId: string, amount: number)
	if self._body and amount > 0 then
		self:_creditDamage(`veh:{vehicleId}`, amount, os.clock())
	end
end

function AiKaijuService:RecordOwnerDamage(ownerUserId: number, amount: number, sourceKind: string)
	if not self._body or amount <= 0 then
		return
	end
	local player = Players:GetPlayerByUserId(ownerUserId)
	if player then
		self:RecordPlayerDamage(player, amount, sourceKind)
	end
end

-- Bombs have blown it off its feet. It can do nothing until it is down again.
function AiKaijuService:Throw(velocity: Vector3, flight: number, isHard: boolean)
	local body = self._body
	if not body then
		return
	end
	self._desiredMove = Vector3.zero
	self._busyUntil = math.max(self._busyUntil, os.clock() + flight + 0.3)
	self._staggeredUntil = math.max(
		self._staggeredUntil,
		os.clock() + flight + (if isHard then LeapRules.DazedSeconds else 0)
	)
	self._leap:Throw(body.model, velocity)
end

-- Its own leap, or a cable pulling it back down.
function AiKaijuService:Leap(velocity: Vector3)
	if self._body then
		self._leap:Throw(self._body.model, velocity)
	end
end

function AiKaijuService:_leapTo(body: Body, target: Vector3, now: number)
	self._desiredMove = Vector3.zero
	local way = flat(target - body.root.Position)
	if way.Magnitude > 0.1 then
		self._facing = way.Unit
	end
	self._nextLeapAt = now + MoonRules.LeapCooldown * settings.LeapCooldownScale
	self._busyUntil = now + self._combatService:AiLeap(body.model, body.root, target) + 0.3
	self._stuckAt = self._busyUntil
	self._stuckPosition = body.root.Position
end

-- Whether it can get off the ground now. A young one keeps out of the domes.
function AiKaijuService:_canLeapTo(body: Body, target: Vector3, now: number): boolean
	return body.kind.leaps == true
		and now >= self._nextLeapAt
		and self._cableSince == nil
		and not (
			self._cityCoreService:IsKaijuYoung()
			and MoonRules.DomeAt(MoonRules.LeapTo(body.root.Position, target)) ~= nil
		)
end

-- A broken weak spot has put it on the ground.
function AiKaijuService:Floor(seconds: number)
	if not self._body then
		return
	end
	self._desiredMove = Vector3.zero
	self._busyUntil = math.max(self._busyUntil, os.clock() + seconds)
	self._staggeredUntil = math.max(self._staggeredUntil, os.clock() + seconds)
end

-- Something has knocked it off its stride: it can neither use its powers nor swing at what is
-- coming for so long.
function AiKaijuService:Stagger(seconds: number)
	self._staggeredUntil = math.max(self._staggeredUntil, os.clock() + seconds)
end

function AiKaijuService:RecordWeakSpotBroken(player: Player, bodyModel: Model)
	local body = self._body
	if not body or body.model ~= bodyModel then
		return
	end
	local now = os.clock()
	self._staggeredUntil = math.max(self._staggeredUntil, now + WeakSpotContract.StaggerSeconds)

	local spotId = "chest"
	local shell = bodyModel:FindFirstChild(KaijuRoster.ShellName)
	if shell then
		for _, id in { "chest", "back" } do
			local part = shell:FindFirstChild(`{WeakSpotContract.PartName}_{id}`)
			if part and part:GetAttribute(WeakSpotContract.Attribute.Broken) == true then
				spotId = id
				break
			end
		end
	end

	local shooterId: string? = `cmd:{player.UserId}`
	local vehicleId = player:GetAttribute(VehicleContract.PlayerAttribute)
	local turretId = player:GetAttribute("ActiveTurretId")
	if type(vehicleId) == "string" and vehicleId ~= "" then
		shooterId = `veh:{vehicleId}`
	elseif type(turretId) == "string" and turretId ~= "" then
		shooterId = `turret:{turretId}`
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local shooterPos = if root and root:IsA("BasePart") then root.Position else nil

	self._lastWeakSpotEvent = {
		spotId = spotId,
		shooterPosition = shooterPos,
		shooterId = shooterId,
		broken = true,
		at = now,
	}
end

function AiKaijuService:RecordSlowed()
	if not self._body then
		return
	end
	self._slowedUntil = os.clock() + UnitContract.GunshipSlowSeconds
end

-- Yields briefly the first time while the rig is prepared.
-- It waits `headStart` seconds before it moves, and keeps to the towns for `raid`.
function AiKaijuService:Spawn(
	maxHealth: number,
	kind: KaijuRoster.Kind,
	headStart: number?,
	raid: number?,
	isGentle: boolean?
)
	self:Despawn()
	self._generation += 1
	local generation = self._generation
	local template = self:_createTemplate()
	if not template or generation ~= self._generation then
		return
	end
	local model = template:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		warn("[AiKaijuService] The kaiju rig is incomplete")
		model:Destroy()
		return
	end
	-- It has to be on the threat marker and the map from across the island.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model:SetAttribute(PlayerRole.Attribute, PlayerRole.Kaiju)
	model:SetAttribute(KaijuRoster.CharacterAttribute, kind.id)
	model.Name = kind.name
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	root.Anchored = true
	model.Parent = workspace
	KaijuRig.Size(model, kind.id, 0)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = PlayerRole.CollisionGroup.Kaiju
		end
	end
	KaijuRig.Dress(model, kind.id)
	KaijuRig.AddContactHull(model, root)
	KaijuRig.PlaceAtSpawn(model, root, "KaijuSpawn")
	humanoid.MaxHealth = maxHealth
	humanoid.Health = maxHealth
	humanoid.WalkSpeed = settings.WalkSpeed * kind.speed
	humanoid.AutoRotate = false
	root.Anchored = false
	root:SetNetworkOwner(nil)
	CollectionService:AddTag(model, KaijuLocator.Tag)

	local body: Body = {
		model = model,
		kind = kind,
		humanoid = humanoid,
		root = root,
		idle = loadTrack(humanoid, IDLE_ANIMATION, Enum.AnimationPriority.Idle),
		walk = loadTrack(humanoid, WALK_ANIMATION, Enum.AnimationPriority.Movement),
	}
	if body.idle then
		body.idle:Play(0.3, 1, 0.35)
	end
	self._body = body
	self._diedConnection = humanoid.Died:Once(function()
		self._onDefeated()
		if body.walk then
			body.walk:Stop(0.4)
		end
		KaijuRig.Topple(model, root)
	end)

	self:_indexStructures()

	local now = os.clock()
	local seed = self._random:NextInteger(1, 2000000000)
	self._refuges = Refuges.For(WorldPlan, kind.lair)
	table.clear(self._sides)
	for _, core in self._cityCoreService:GetSnapshots() do
		local city = WorldPlan.CityById(core.cityId)
		self._sides[core.cityId] = if city then Refuges.Sides(WorldPlan, city) else nil
	end
	self._mind = KaijuMind.new(
		kind.id,
		-- What it does to everything around it, or along a line.
		if kind.power == "Quake" or kind.power == "Lift" then "Quake" else "Beam",
		buildMindConfig(),
		seed,
		KaijuRetreat.new(RetreatRules.For(kind.id, isGentle))
	)
	table.clear(self._path)
	table.clear(self._pendingSources)
	table.clear(self._lastFiredAt)
	table.clear(self._lastShotSeq)
	table.clear(self._trackedPos)
	table.clear(self._threatHandles)
	table.clear(self._cityDefenceCache)
	table.clear(self._cityCommandersCache)
	self._pendingRecordedDamage = 0
	self._lastWeakSpotEvent = nil
	self._staggeredUntil = 0
	self._slowedUntil = 0
	self._activeTurretCount = 0
	self._lastDefenceScanAt = -math.huge
	self._pathAt = -math.huge
	self._desiredMove = Vector3.zero
	self._moveDirection = Vector3.zero
	self._facing = nil
	self._turnRate = TURN_RATE_TRAVEL
	self._beaming = false
	self._spawnedAt = now
	self._raidsUntil = now + (headStart or 0) + (raid or 0)
	self._isGentle = isGentle == true
	self._busyUntil = now + settings.LandfallPauseSeconds + (headStart or 0)
	self._nextSmashAt = self._busyUntil
	self._nextSpecialAt = self._busyUntil + 10
	self._nextPowerAt = self._busyUntil + 16
	self._nextLeapAt = self._busyUntil + 12
	self._nextCarAt = self._busyUntil + 12
	table.clear(self._leftHearts)
	self._grabbedAt = -math.huge
	table.clear(self._closeSince)
	self._nextBroodAt = self._busyUntil + 40
	self._nextChargeAt = self._busyUntil + 6
	self._nextCommanderAt = self._busyUntil
	self._lastHealth = maxHealth
	self._stuckPosition = root.Position
	self._stuckAt = now
	self._stuckCount = 0
	self._sidestepUntil = 0
	self._temper = RoarRules.NewTemper()
	self._teasedBy = nil
	self._rescueUntil = nil
	self._teasedUntil = 0
	self._teaseAgainAt = 0
end

function AiKaijuService:Despawn()
	self._generation += 1
	self._mind = nil
	if self._diedConnection then
		self._diedConnection:Disconnect()
		self._diedConnection = nil
	end
	if self._body then
		self._body.model:Destroy()
		self._body = nil
	end
end

-- Tracks live velocity from position deltas so anchored CFrame-driven vehicles
-- can still be led accurately by Brontide's beam.
function AiKaijuService:_estimateVelocity(id: string, position: Vector3, now: number): Vector3
	local prev = self._trackedPos[id]
	if not prev then
		self._trackedPos[id] = { position = position, velocity = Vector3.zero, at = now }
		return Vector3.zero
	end
	local dt = now - prev.at
	if dt < 0.05 then
		return prev.velocity
	end
	local raw = (position - prev.position) / dt
	if raw.Magnitude > 130 then
		raw = Vector3.zero
	end
	local blended = prev.velocity:Lerp(raw, 0.55)
	prev.position = position
	prev.velocity = blended
	prev.at = now
	return blended
end

function AiKaijuService:_turretThreatStats(model: Model): (number, number, number, number)
	local archetype = model:GetAttribute(TurretContract.Attribute.Archetype)
	local tierAttr = model:GetAttribute(TurretContract.Attribute.Tier)
	local tier = if type(tierAttr) == "number" then math.clamp(math.floor(tierAttr), 1, 3) else 1
	local profile = TurretDefinitions.Get(archetype, tier)
	if not profile then
		return 15, 15, 250, tier
	end
	return TurretDefinitions.DamagePerSecond(profile), profile.KaijuDamage, profile.Range, tier
end

function AiKaijuService:_vehicleThreatStats(model: Model): (number, number, number, string, boolean)
	local unitAttr = model:GetAttribute(UnitContract.VehicleAttribute.Unit)
	local unit = UnitContract.Get(unitAttr)
	local archetype = model:GetAttribute(VehicleContract.Attribute.Archetype)
	-- The second is the unarmed one from a city's hub: it flies all the same.
	local isUnarmed = archetype == "ArcadeHeli"
	local isAirborne = isUnarmed or archetype == VehicleContract.Archetype.Helicopter
	local piloted = (tonumber(model:GetAttribute(VehicleContract.Attribute.DriverUserId)) or 0) > 0
	if unit then
		local burst = UnitContract.KaijuDamage(unit)
		local interval = math.max(0.15, unit.fireInterval)
		if piloted and unit.archetype == "Tank" then
			burst *= Config.Factories.TankDriverDamageMultiplier
			interval *= Config.Factories.TankDriverIntervalMultiplier
		end
		local dps = if burst > 0 then burst / interval else 0
		return dps, burst, unit.range, unit.id, isAirborne
	end
	-- Fallback if a vehicle lacks UnitKind.
	if isUnarmed then
		return 2, 1, 0, "Skylark", true
	end
	if isAirborne then
		return 10, 4, 210, "Gunship", true
	end
	return 12, 26, 240, "Tank", false
end

function AiKaijuService:_refreshCityDefences(now: number)
	if now - self._lastDefenceScanAt < DEFENCE_SCAN_INTERVAL then
		return
	end
	self._lastDefenceScanAt = now
	table.clear(self._cityDefenceCache)
	table.clear(self._cityCommandersCache)

	local activeTurrets = 0
	for _, instance in CollectionService:GetTagged(TurretContract.Tag) do
		if isHostileModel(instance) then
			local model = instance :: Model
			activeTurrets += 1
			local pos = model:GetPivot().Position
			local city = WorldPlan.CityAt(pos)
			if city then
				local dps, burst = self:_turretThreatStats(model)
				local piloted = (
					tonumber(model:GetAttribute(TurretContract.Attribute.PilotUserId)) or 0
				) > 0
				local power = (dps + burst * 0.4) * (if piloted then 1.35 else 1.0)
				self._cityDefenceCache[city.cityId] = (self._cityDefenceCache[city.cityId] or 0)
					+ power
			end
		end
	end
	self._activeTurretCount = activeTurrets

	for _, instance in CollectionService:GetTagged(VehicleContract.Tag) do
		if isHostileModel(instance) and not isJet(instance) then
			local model = instance :: Model
			local pos = model:GetPivot().Position
			local city = WorldPlan.CityAt(pos)
			if city then
				local dps, burst = self:_vehicleThreatStats(model)
				local power = dps + burst * 0.45
				self._cityDefenceCache[city.cityId] = (self._cityDefenceCache[city.cityId] or 0)
					+ power
			end
		end
	end

	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) then
			local character = player.Character
			local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
			if root and root:IsA("BasePart") then
				local city = WorldPlan.CityAt(root.Position)
				if city then
					self._cityCommandersCache[city.cityId] = (
						self._cityCommandersCache[city.cityId] or 0
					) + 1
				end
			end
		end
	end
end

function AiKaijuService:_gatherThreats(
	position: Vector3,
	now: number
): ({ KaijuMind.ThreatObs }, number)
	local threats = {} :: { KaijuMind.ThreatObs }
	table.clear(self._threatHandles)
	local scanRange = math.max(settings.TurretNoticeRange, 430)

	-- 1. Hostile turrets.
	for _, instance in CollectionService:GetTagged(TurretContract.Tag) do
		if not isHostileModel(instance) then
			continue
		end
		local model = instance :: Model
		local pos = model:GetPivot().Position
		local dist = flat(pos - position).Magnitude
		local dps, burst, range, tier = self:_turretThreatStats(model)
		-- The biggest cannons reach further than it usually looks.
		if dist > math.max(scanRange, range) then
			continue
		end
		local rawId = model:GetAttribute(TurretContract.Attribute.Id)
		local id = if type(rawId) == "string" and rawId ~= ""
			then `turret:{rawId}`
			else `turret:{model.Name}`

		local seq = tonumber(model:GetAttribute(TurretContract.Attribute.ShotSequence)) or 0
		local prevSeq = self._lastShotSeq[id]
		if prevSeq ~= nil and seq > prevSeq then
			local targetId = model:GetAttribute(TurretContract.Attribute.TargetEntityId)
			if targetId == "kaiju:ai" or targetId == "" or targetId == nil then
				self._lastFiredAt[id] = now
			end
		end
		self._lastShotSeq[id] = seq

		local health = tonumber(model:GetAttribute(TurretContract.Attribute.Health))
			or Config.Turrets.MaximumHealth
		local maxHealth = tonumber(model:GetAttribute(TurretContract.Attribute.MaxHealth))
			or Config.Turrets.MaximumHealth
		local piloted = (tonumber(model:GetAttribute(TurretContract.Attribute.PilotUserId)) or 0)
			> 0
		local archetype = model:GetAttribute(TurretContract.Attribute.Archetype)
		local subKind = if type(archetype) == "string" then archetype else "Turret"

		local supportId: string? = nil
		local supportPos: Vector3? = nil
		local supportRadius: number? = nil
		local supportAttr = model:GetAttribute(TurretContract.Attribute.SupportStructureId)
		if type(supportAttr) == "string" and supportAttr ~= "" then
			local structure = self._structures[supportAttr]
			if structure and isStanding(structure) then
				supportId = supportAttr
				supportPos = structure.position
				supportRadius = structure.radius
			end
		end

		local obs: KaijuMind.ThreatObs = {
			id = id,
			kind = "Turret",
			subKind = subKind,
			position = pos,
			velocity = Vector3.zero,
			radius = 8,
			health = health,
			maxHealth = maxHealth,
			dps = dps,
			burstDamage = burst,
			range = range,
			tier = tier,
			isPiloted = piloted,
			isAirborne = false,
			altitudeOffset = pos.Y - position.Y,
			supportStructureId = supportId,
			supportPosition = supportPos,
			supportRadius = supportRadius,
			recentlyFiredAtKaiju = (now - (self._lastFiredAt[id] or -math.huge)) < 2.4,
			hasSpawnShield = false,
			cityId = nil,
		}
		table.insert(threats, obs)
		self._threatHandles[id] = {
			id = id,
			kind = "Turret",
			model = model,
			root = model.PrimaryPart,
			obs = obs,
		}
	end

	-- 2. Hostile vehicles (tanks, siege tanks, gunships, scouts).
	for _, instance in CollectionService:GetTagged(VehicleContract.Tag) do
		if not isHostileModel(instance) or isJet(instance) then
			continue
		end
		local model = instance :: Model
		local pos = model:GetPivot().Position
		local dist = flat(pos - position).Magnitude
		if dist > scanRange then
			continue
		end
		local rawId = model:GetAttribute(VehicleContract.Attribute.Id)
		local id = if type(rawId) == "string" and rawId ~= ""
			then `veh:{rawId}`
			else `veh:{model.Name}`

		local seq = tonumber(model:GetAttribute(VehicleContract.Attribute.AttackSequence)) or 0
		local prevSeq = self._lastShotSeq[id]
		if prevSeq ~= nil and seq > prevSeq then
			local targetId = model:GetAttribute(VehicleContract.Attribute.TargetEntityId)
			if targetId == "kaiju:ai" or targetId == "" or targetId == nil then
				self._lastFiredAt[id] = now
			end
		end
		self._lastShotSeq[id] = seq

		local dps, burst, range, subKind, isAirborne = self:_vehicleThreatStats(model)
		local health = tonumber(model:GetAttribute(VehicleContract.Attribute.Health)) or 150
		local maxHealth = tonumber(model:GetAttribute(VehicleContract.Attribute.MaxHealth)) or 150
		local piloted = (tonumber(model:GetAttribute(VehicleContract.Attribute.DriverUserId)) or 0)
			> 0
		local velocity = self:_estimateVelocity(id, pos, now)

		local obs: KaijuMind.ThreatObs = {
			id = id,
			kind = "Vehicle",
			subKind = subKind,
			position = pos,
			velocity = velocity,
			radius = if subKind == "SiegeTank" then 11 else 8,
			health = health,
			maxHealth = maxHealth,
			dps = dps,
			burstDamage = burst,
			range = range,
			tier = 1,
			isPiloted = piloted,
			isAirborne = isAirborne,
			altitudeOffset = pos.Y - position.Y,
			supportStructureId = nil,
			supportPosition = nil,
			supportRadius = nil,
			recentlyFiredAtKaiju = (now - (self._lastFiredAt[id] or -math.huge)) < 2.6,
			hasSpawnShield = false,
			cityId = nil,
			pull = self:_pullOfRescuer(model, dist, isAirborne, now),
		}
		table.insert(threats, obs)
		self._threatHandles[id] = {
			id = id,
			kind = "Vehicle",
			model = model,
			root = model.PrimaryPart,
			obs = obs,
		}
	end

	-- 3. Commanders on foot (or count total human defenders for scaling).
	local commanderCount = 0
	local blasterDps = Config.Combat.HumanFireDamage
		/ math.max(0.1, Config.Combat.HumanFireCooldownSeconds)
	for _, player in Players:GetPlayers() do
		if not PlayerRole.IsHuman(player) then
			continue
		end
		commanderCount += 1
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			not character
			or not humanoid
			or humanoid.Health <= 0
			or not root
			or not root:IsA("BasePart")
			or not VehicleContract.IsOnFoot(player)
		then
			continue
		end
		local pos = root.Position
		local dist = flat(pos - position).Magnitude
		local id = `cmd:{player.UserId}`
		local near = dist <= settings.CommanderNoticeRange + 35
		local shotAt = now - (self._lastFiredAt[id] or -math.huge)
		local teases = id == self._teasedBy
			and now < self._teasedUntil
			and dist <= TauntRules.LureReach
		if
			not near
			and not teases
			and (dist > settings.CallOutRange or shotAt > CALL_OUT_MEMORY_SECONDS)
		then
			continue
		end
		local hasShield = character:FindFirstChildOfClass("ForceField") ~= nil
		local obs: KaijuMind.ThreatObs = {
			id = id,
			kind = "Commander",
			subKind = "Commander",
			position = pos,
			velocity = self:_estimateVelocity(id, pos, now),
			radius = 2,
			health = humanoid.Health,
			maxHealth = humanoid.MaxHealth,
			dps = blasterDps,
			burstDamage = Config.Combat.HumanFireDamage,
			range = Config.Combat.HumanFireRange,
			tier = 1,
			isPiloted = true,
			isAirborne = false,
			altitudeOffset = pos.Y - position.Y,
			supportStructureId = nil,
			supportPosition = nil,
			supportRadius = nil,
			recentlyFiredAtKaiju = (now - (self._lastFiredAt[id] or -math.huge)) < 2.2,
			hasSpawnShield = hasShield,
			cityId = nil,
			inSight = near or self:_canSee(character, pos),
			pull = if teases then TauntRules.LurePull else nil,
		}
		table.insert(threats, obs)
		self._threatHandles[id] = {
			id = id,
			kind = "Commander",
			model = character,
			root = root,
			obs = obs,
		}
	end

	return threats, commanderCount
end

-- One city, one commander, and free tanks on their way (LastStandRules): it turns on them for
-- a while from when the first is near. What flies it might never reach, so that does not count.
function AiKaijuService:_pullOfRescuer(
	model: Model,
	distance: number,
	isAirborne: boolean,
	now: number
): number?
	if
		isAirborne
		or distance > LastStandRules.LureReach
		or not LastStandRules.IsOnlyCity()
		or model:GetAttribute(LastStandRules.Attribute.SetOut) == nil
	then
		return nil
	end
	local till = self._rescueUntil or now + LastStandRules.LureSeconds
	self._rescueUntil = till
	return if now < till then TauntRules.LurePull else nil
end

-- Whether somebody or something far away can be seen from its mouth.
function AiKaijuService:_canSee(character: Model, position: Vector3): boolean
	local body = self._body
	return body ~= nil and KaijuSight.Sees(body.model, body.root, character, position)
end

-- Pulls only buildings in the 3x3 spatial buckets around the kaiju plus active cores.
function AiKaijuService:_gatherLocalBuildings(
	position: Vector3,
	cities: { KaijuMind.CityObs }
): { KaijuMind.BuildingObs }
	local bx = math.floor(position.X / BUCKET_SIZE)
	local bz = math.floor(position.Z / BUCKET_SIZE)
	local nearby = {} :: { { structure: Structure, dist: number } }
	local included = {} :: { [string]: boolean }

	for dx = -1, 1 do
		for dz = -1, 1 do
			local list = self._structureBuckets[`{bx + dx}:{bz + dz}`]
			if not list then
				continue
			end
			for _, structure in list do
				if isStanding(structure) then
					local dist = flat(structure.position - position).Magnitude
					if dist <= 340 then
						table.insert(nearby, { structure = structure, dist = dist })
					end
				end
			end
		end
	end

	table.sort(nearby, function(a, b)
		return a.dist < b.dist
	end)

	local result = {} :: { KaijuMind.BuildingObs }
	for index = 1, math.min(#nearby, MAX_LOCAL_BUILDINGS) do
		local s = nearby[index].structure
		included[s.id] = true
		table.insert(result, {
			id = s.id,
			position = s.position,
			radius = s.radius,
			height = s.height,
			isCore = s.isCore,
			cityId = s.cityId,
		})
	end

	-- Always include what is to be broken, so that its radius and height are exact.
	for _, city in cities do
		local core = if city.station
			then self._structures[city.station.structureId]
			elseif city.coreStructureId then self._structures[city.coreStructureId]
			else self._coreStructureByCity[city.cityId]
		if core and isStanding(core) and not included[core.id] then
			included[core.id] = true
			table.insert(result, {
				id = core.id,
				position = core.position,
				radius = core.radius,
				height = core.height,
				isCore = true,
				cityId = core.cityId,
			})
		end
	end
	return result
end

function AiKaijuService:_gatherCities(): { KaijuMind.CityObs }
	local cities = {} :: { KaijuMind.CityObs }
	for _, core in self._cityCoreService:GetSnapshots() do
		if core.position then
			local planCity = WorldPlan.CityById(core.cityId)
			-- With no core to break, whatever stands nearest to it.
			local ruinTarget = self._cityCoreService:GetRuinTarget(core.cityId)
			local ruinId = if ruinTarget
				then ruinTarget:GetAttribute(DestructibleContract.Attribute.StructureId)
				else nil
			local coreStructure = if type(ruinId) == "string"
				then self._structures[ruinId]
				else self._coreStructureByCity[core.cityId]
			local stationId = WorldPlan.PowerStationId(core.cityId)
			table.insert(cities, {
				cityId = core.cityId,
				position = if ruinTarget and coreStructure
					then coreStructure.position
					else core.position,
				center = if ruinTarget and planCity then planCity.center else nil,
				radius = if planCity then planCity.radius else 340,
				coreHealth = core.health,
				coreMaxHealth = core.maxHealth,
				coreState = core.state,
				perk = core.perk,
				coreStructureId = if coreStructure then coreStructure.id else nil,
				station = if core.power and self._structures[stationId]
					then {
						position = core.power.position,
						structureId = stationId,
						left = core.power.health / math.max(1, core.power.maxHealth),
					}
					else nil,
				middle = if planCity then planCity.center else nil,
				sides = self._sides[core.cityId],
				defencePower = self._cityDefenceCache[core.cityId] or 0,
				commanderCount = self._cityCommandersCache[core.cityId] or 0,
				isExpected = self._isGentle and core.ownerUserId ~= 0,
			})
		end
	end
	return cities
end

function AiKaijuService:_gatherTowns(): { KaijuMind.TownObs }
	local towns = {} :: { KaijuMind.TownObs }
	for _, entry in self._townIndex do
		local standing = 0
		for _, s in entry.structures do
			if isStanding(s) then
				standing += 1
				if standing >= 3 then
					break
				end
			end
		end
		table.insert(towns, {
			position = entry.position,
			standingBuildings = standing,
		})
	end
	return towns
end

-- Attributes any damage not already credited by player callbacks to the turrets
-- or vehicles that most likely fired it.
function AiKaijuService:_attributeUncreditedDamage(
	damageDelta: number,
	threats: { KaijuMind.ThreatObs },
	position: Vector3,
	sources: { KaijuMind.DamageSourceObs }
)
	local uncredited = damageDelta - self._pendingRecordedDamage
	if uncredited <= 1 then
		return
	end
	local weights = {} :: { { id: string, weight: number } }
	local totalWeight = 0
	for _, threat in threats do
		if threat.kind == "Commander" or threat.dps <= 0 then
			continue
		end
		local dist = flat(threat.position - position).Magnitude
		if dist <= math.max(threat.range, 200) * 1.15 then
			local w = (threat.burstDamage + threat.dps * 0.5) / (1 + dist / 220)
			if threat.recentlyFiredAtKaiju then
				w *= 3.5
			end
			totalWeight += w
			table.insert(weights, { id = threat.id, weight = w })
		end
	end
	if totalWeight <= 0 then
		return
	end
	for _, entry in weights do
		local share = uncredited * (entry.weight / totalWeight)
		if share >= 1 then
			table.insert(sources, { id = entry.id, amount = share })
		end
	end
end

function AiKaijuService:_directionTo(position: Vector3, target: Vector3, now: number): Vector3
	local direct = flat(target - position)
	if direct.Magnitude < 110 then
		return if direct.Magnitude > 0.5 then direct.Unit else Vector3.zero
	end
	if
		#self._path == 0
		or flat(target - self._pathTarget).Magnitude > 55
		or now - self._pathAt > 11
	then
		local navigator = self._navigators[WorldPlan.RegionAt(position.X).id]
		self._path = navigator:FindPath(position, target, function(building)
			local structure = self._structures[building.id]
			return structure ~= nil and isStanding(structure)
		end)
		self._pathIndex = 1
		self._pathTarget = target
		self._pathAt = now
	end
	while
		self._pathIndex < #self._path
		and flat(self._path[self._pathIndex] - position).Magnitude < ARRIVAL_RADIUS
	do
		self._pathIndex += 1
	end
	local waypoint = self._path[math.min(self._pathIndex + 1, #self._path)]
	local offset = flat(waypoint - position)
	return if offset.Magnitude > 0.5 then offset.Unit else Vector3.zero
end

function AiKaijuService:SetGrabService(grabService: any)
	self._grabService = grabService
end

function AiKaijuService:SetErrandProvider(getErrands: () -> { Errand })
	self._getErrands = getErrands
end

-- Bends its way round what it has noticed lying in the street.
function AiKaijuService:SetSteering(steer: (body: Body, way: Vector3, seconds: number) -> Vector3)
	self._steer = steer
end

-- What it would rather go to first, while it is only on its way somewhere.
function AiKaijuService:_errand(obs: KaijuMind.Observation, decision: KaijuMind.Decision): Errand?
	if decision.action ~= "Move" then
		return nil
	end
	local isTravelling = decision.mode == "Travel" or decision.mode == "TownRaid"
	local goal = decision.moveTarget or obs.position
	local chosen: Errand? = nil
	for _, errand in self._getErrands() do
		local isUnderWay = self._errandTo == errand.id
		-- Going round a gun does not put it off a place that it has already set out for.
		if not isTravelling and not (isUnderWay and decision.mode == "Flank") then
			continue
		end
		local toPlace = flat(errand.center - obs.position).Magnitude
		if toPlace < WildRules.KaijuRadius then
			return errand
		end
		local isWorthIt = WildRules.IsWorthIt({
			toPlace = toPlace,
			onwards = flat(goal - errand.center).Magnitude,
			direct = flat(goal - obs.position).Magnitude,
			speed = settings.WalkSpeed * Config.KaijuStride.OpenCountryMultiplier * 0.85,
			secondsAwake = errand.seconds,
			secondsLeft = obs.roundTimeLeft,
			healthShare = obs.health / math.max(obs.maxHealth, 1),
			underWay = isUnderWay,
		})
		if isWorthIt and (isUnderWay or not chosen) then
			chosen = errand
		end
	end
	if isTravelling or chosen then
		self._errandTo = if chosen then chosen.id else nil
	end
	return chosen
end

function AiKaijuService:_checkStuck(body: Body, now: number)
	local position = body.root.Position
	if flat(position - self._stuckPosition).Magnitude > STUCK_DISTANCE then
		self._stuckPosition = position
		self._stuckAt = now
		self._stuckCount = 0
		return
	end
	if now - self._stuckAt < STUCK_SECONDS then
		return
	end
	self._stuckAt = now
	self._stuckCount += 1
	table.clear(self._path)
	if self._stuckCount >= 9 then
		-- Nothing worked for ten seconds. Step over whatever this is.
		local direction = self._facing or body.root.CFrame.LookVector
		local horiz = flat(direction)
		local unit = if horiz.Magnitude > 0.01 then horiz.Unit else -Vector3.zAxis
		local ahead = position + unit * 60
		body.root.CFrame = CFrame.new(ahead + Vector3.new(0, 42, 0)) * body.root.CFrame.Rotation
		self._stuckCount = 0
	elseif self._stuckCount % 3 == 0 then
		local side = if self._random:NextNumber() < 0.5 then 1 else -1
		self._sidestep = flat(body.root.CFrame.RightVector) * side
		self._sidestepUntil = now + 1.35
	elseif now >= self._nextSmashAt then
		-- Usually it is a building in the way, and that is not a problem.
		self:_smash(body, self._facing or body.root.CFrame.LookVector, now, 1)
	end
end

-- Something is being driven at it, and its fist can get there in time.
function AiKaijuService:SwatAt(at: Vector3)
	local body, now = self._body, os.clock()
	if
		body
		and now >= self._nextSmashAt
		and now >= self._busyUntil
		and now >= self._staggeredUntil
	then
		self:_smash(body, at - body.root.Position, now, 1)
	end
end

function AiKaijuService:_smash(body: Body, direction: Vector3, now: number, cooldownScale: number)
	self._nextSmashAt = now
		+ settings.SmashIntervalSeconds * cooldownScale * self._random:NextNumber(0.9, 1.15)
	self._busyUntil = now + 0.58
	local forward = flat(direction)
	if forward.Magnitude > 0.01 then
		self._combatService:AiSmash(body.model, body.root, forward.Unit)
	end
end

-- Resolves a target's live world aim position and velocity for dynamic beam lead.
function AiKaijuService:_resolveLiveTarget(targetId: string?, now: number): (Vector3?, Vector3)
	if not targetId then
		return nil, Vector3.zero
	end
	local handle = self._threatHandles[targetId]
	if not handle then
		return nil, Vector3.zero
	end
	if handle.kind == "Commander" then
		local humanoid = handle.model:FindFirstChildOfClass("Humanoid")
		if not handle.root or not handle.root.Parent or not humanoid or humanoid.Health <= 0 then
			return nil, Vector3.zero
		end
		local pos = handle.root.Position
		return pos, self:_estimateVelocity(targetId, pos, now)
	end
	if not isHostileModel(handle.model) then
		return nil, Vector3.zero
	end
	local pos = handle.model:GetPivot().Position + Vector3.new(0, 6, 0)
	return pos, self:_estimateVelocity(targetId, pos, now)
end

-- Follows somebody it called out, slower than they walk.
function AiKaijuService:_chase(from: Vector3, to: Vector3, dt: number): Vector3
	local offset = to - from
	local step = settings.CallOutChaseSpeed * dt
	return if offset.Magnitude > step then from + offset.Unit * step else to
end

-- Turns on somebody far away who keeps hitting it, and lets them know.
function AiKaijuService:_callOutShooter(decision: KaijuMind.Decision, now: number)
	self._busyUntil = now + decision.callOutSeconds
	self._facing = decision.facing
	self._turnRate = TURN_RATE_COMBAT
	local handle = self._threatHandles[decision.calledOutId or ""]
	local player = if handle then Players:GetPlayerFromCharacter(handle.model) else nil
	if player then
		player:SetAttribute(
			KaijuLocator.CalledOutAttribute,
			workspace:GetServerTimeNow() + decision.callOutSeconds
		)
	end
end

function AiKaijuService:_answerWithRocks(body: Body, decision: KaijuMind.Decision, now: number)
	local aim = decision.aimPosition
	local sampledAt = os.clock()
	self._facing = decision.facing
	self._nextPowerAt = now + VolleyRules.Cooldown(body.kind.special) * POWER_COOLDOWN_SCALE
	self._busyUntil = now
		+ self._combatService:AiBarrage(body.model, body.root, AI_VOLLEY, function(): Vector3?
			local clock = os.clock()
			local position = self:_resolveLiveTarget(decision.aimTargetId, clock)
			aim = self:_chase(aim, position or aim, clock - sampledAt)
			sampledAt = clock
			return aim
		end)
end

function AiKaijuService:_beam(body: Body, decision: KaijuMind.Decision, now: number)
	self._nextSpecialAt = now + settings.BeamCooldownSeconds * decision.cooldownScale
	self._beaming = true
	self._turnRate = TURN_RATE_COMBAT
	local generation = self._generation
	local startedAt = now + settings.BeamWindupSeconds
	local head = body.model:FindFirstChild("Head")

	local sweepList = table.clone(decision.sweepTargetIds)
	if #sweepList == 0 and decision.aimTargetId then
		table.insert(sweepList, decision.aimTargetId)
	end
	local currentAimPos = decision.aimPosition
	-- At somebody it called out: from where they stood, no faster than they can run.
	local chasing = decision.mode == "CallOut"
	local currentBeamDir: Vector3? = nil
	local lastSampleAt = startedAt
	local aimErrorAngle =
		self._random:NextNumber(-decision.aimErrorRadians, decision.aimErrorRadians)
	local aimErrorPitch = self._random:NextNumber(
		-decision.aimErrorRadians,
		decision.aimErrorRadians
	) * 0.55

	task.spawn(function()
		self._combatService:AiBeam(body.model, body.root, function(): Vector3?
			if generation ~= self._generation then
				return nil
			end
			local sampleNow = os.clock()
			local sampleDt = math.clamp(sampleNow - lastSampleAt, 0.05, 0.5)
			lastSampleAt = sampleNow
			local mouth = if head and head:IsA("BasePart")
				then head.Position
				else body.root.Position

			-- Sweep smoothly across clustered vehicles/turrets if several were queued.
			local desiredPos = decision.aimPosition
			if #sweepList > 0 then
				local elapsed = math.max(0, sampleNow - startedAt)
				local slotDuration = math.max(0.85, decision.beamDurationSeconds / #sweepList)
				local slot = math.clamp(math.floor(elapsed / slotDuration) + 1, 1, #sweepList)
				local chosenPos: Vector3? = nil
				local chosenVel = Vector3.zero
				-- Skip ahead if the current target in the sweep was already destroyed.
				for offset = 0, #sweepList - 1 do
					local idx = ((slot - 1 + offset) % #sweepList) + 1
					local livePos, liveVel = self:_resolveLiveTarget(sweepList[idx], sampleNow)
					if livePos then
						chosenPos = livePos
						chosenVel = liveVel
						break
					end
				end
				if chosenPos then
					desiredPos = chosenPos + chosenVel * decision.aimLeadSeconds
				end
			end

			-- Reaction lag softens tracking so fast players can dodge the sweep.
			if chasing then
				currentAimPos = self:_chase(currentAimPos, desiredPos, sampleDt)
			else
				local alpha =
					math.clamp(sampleDt / math.max(0.12, decision.reactionLagSeconds), 0.15, 0.75)
				currentAimPos = currentAimPos:Lerp(desiredPos, alpha)
			end

			local rawOffset = currentAimPos - mouth
			if rawOffset.Magnitude < 1 then
				return body.root.CFrame.LookVector
			end
			local desiredDir = rawOffset.Unit
			-- Cap angular swing speed so the beam visibly rakes across targets.
			if currentBeamDir then
				local dot = math.clamp(currentBeamDir:Dot(desiredDir), -1, 1)
				local angle = math.acos(dot)
				local maxStep = settings.BeamSweepRate * sampleDt
				if angle > maxStep and angle > 1e-4 then
					local axis = currentBeamDir:Cross(desiredDir)
					if axis.Magnitude > 1e-4 then
						currentBeamDir = CFrame.fromAxisAngle(axis.Unit, maxStep)
							:VectorToWorldSpace(currentBeamDir).Unit
					else
						currentBeamDir = desiredDir
					end
				else
					currentBeamDir = desiredDir
				end
			else
				currentBeamDir = desiredDir
			end

			-- Keep the body turning with the beam so it stays inside the 75-degree cone.
			local toAimFlat = flat(currentBeamDir :: Vector3)
			if toAimFlat.Magnitude > 0.05 then
				self._facing = toAimFlat.Unit
			end

			local sweepWobble = math.sin((sampleNow - startedAt) * 2.1) * 0.03
			local drifted = (CFrame.Angles(0, aimErrorAngle + sweepWobble, 0) * CFrame.Angles(
				aimErrorPitch,
				0,
				0
			)):VectorToWorldSpace(currentBeamDir :: Vector3)
			return drifted.Unit
		end, decision.beamDurationSeconds, settings.BeamWindupSeconds)

		if generation == self._generation then
			self._beaming = false
			self._nextSmashAt = os.clock() + 0.5
		end
	end)
end

-- On whoever has the most company, out of reach of its hands or not. One thing alone
-- is only worth it if that is a commander on foot.
function AiKaijuService:_whirlpool(
	body: Body,
	threats: { KaijuMind.ThreatObs },
	now: number
): boolean
	local combat = Config.Combat
	local position = body.root.Position
	local best, most = nil :: KaijuMind.ThreatObs?, 1.5
	for _, threat in threats do
		if
			-- It reaches up as well as round.
			(threat.isAirborne and threat.altitudeOffset > combat.WhirlpoolAirReach * 0.6)
			or flat(threat.position - position).Magnitude > 240
		then
			continue
		end
		local worth = 0
		for _, other in threats do
			local offset = flat(other.position - threat.position)
			if offset.Magnitude < combat.WhirlpoolBurstRadius then
				worth += if other.kind == "Commander" then 1.6 else 1
			end
		end
		if worth > most then
			best, most = threat, worth
		end
	end
	if not best then
		return false
	end
	local aim = best.position + best.velocity * combat.WhirlpoolWindupSeconds
	local facing = flat(aim - position)
	if facing.Magnitude > 0.1 then
		self._facing = facing.Unit
	end
	self._nextPowerAt = now + combat.WhirlpoolCooldownSeconds * POWER_COOLDOWN_SCALE
	self._busyUntil = now + combat.WhirlpoolWindupSeconds + 0.6
	self._combatService:AiWhirlpool(body.model, body.root, aim)
	return true
end

-- Rocks or stars at whatever is in the air round it, if anything is. They turn after what
-- nobody sits in. Where a commander flies they only go to where that one was going, so
-- there is a way out.
function AiKaijuService:_throwAtFliers(body: Body, volley: VolleyRules.Volley, now: number): boolean
	local position = body.root.Position
	local reach = volley.range * AI_AIR_REACH
	local found = {} :: { Model }
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if
			vehicle:IsA("Model")
			and LockTarget.IsFair(vehicle)
			and LockTarget.Flies(vehicle)
			and (vehicle:GetPivot().Position - position).Magnitude < reach
		then
			table.insert(found, vehicle)
		end
	end
	table.sort(found, function(a, b)
		return (a:GetPivot().Position - position).Magnitude
			< (b:GetPivot().Position - position).Magnitude
	end)
	local first = found[1]
	if not first or not self:_canSee(first, first:GetPivot().Position) then
		return false
	end
	local empty = {} :: { Model }
	for _, vehicle in found do
		if #empty < LockRules.Weapons[volley.weapon].most and not LockTarget.IsCrewed(vehicle) then
			table.insert(empty, vehicle)
		end
	end
	local aim = first:GetPivot().Position
	local facing = flat(aim - position)
	if facing.Magnitude > 0.1 then
		self._facing = facing.Unit
	end
	self._nextPowerAt = now + volley.cooldown * POWER_COOLDOWN_SCALE
	self._busyUntil = now
		+ self._combatService:AiBarrage(body.model, body.root, AI_VOLLEY, function(): Vector3?
			for _, vehicle in found do
				if LockTarget.IsFair(vehicle) then
					aim = vehicle:GetPivot().Position
					break
				end
			end
			return aim
		end, function(): { Model }
			local fair = {} :: { Model }
			for _, vehicle in empty do
				if LockTarget.IsFair(vehicle) then
					table.insert(fair, vehicle)
				end
			end
			return fair
		end)
	return true
end

-- Its second special, whenever there is a good moment for it: the clap when it is
-- surrounded, a few rocks at a gun or a tank that is out of reach.
function AiKaijuService:_usePower(
	body: Body,
	threats: { KaijuMind.ThreatObs },
	now: number
): boolean
	local combat = Config.Combat
	local position = body.root.Position
	if body.kind.power == "Clap" then
		local near = 0
		for _, threat in threats do
			-- As the clap itself does: whatever flies only has to be over it.
			local offset = threat.position - position
			if threat.isAirborne and threat.altitudeOffset < combat.ClapAirReach * 0.9 then
				offset = flat(offset)
			end
			if offset.Magnitude < combat.ClapRadius * 0.85 then
				near += 1
			end
		end
		for _, jet in jetsNear(position, combat.ClapRadius) do
			if jet:GetPivot().Position.Y - position.Y < combat.ClapAirReach then
				near += 1
			end
		end
		if near < 2 then
			return false
		end
		self._nextPowerAt = now + combat.ClapCooldownSeconds * POWER_COOLDOWN_SCALE
		self._busyUntil = now + combat.ClapWindupSeconds + 0.4
		self._combatService:AiClap(body.model, body.root)
		return true
	end
	if body.kind.power == "Whirlpool" then
		return self:_whirlpool(body, threats, now)
	end
	local volley = VolleyRules.Of(body.kind.special)
	if not volley then
		return false
	elseif self:_throwAtFliers(body, volley, now) then
		return true
	end
	local furthest = volley.range * 0.85
	local best: KaijuMind.ThreatObs? = nil
	for _, threat in threats do
		local distance = (threat.position - position).Magnitude
		if
			not threat.isAirborne
			and threat.kind ~= "Commander"
			and distance > 80
			and distance < furthest
			and (not best or threat.dps > best.dps)
		then
			best = threat
		end
	end
	if not best then
		return false
	end
	local target = best
	if self._random:NextNumber() < 0.4 and self:_canLeapTo(body, target.position, now) then
		-- On top of it, or where it will have got to.
		self:_leapTo(body, target.position + flat(target.velocity) * 1.2, now)
		return true
	end
	local flight = (target.position - position).Magnitude / volley.speed
	local miss = volley.load.splash * 0.7
	local startedAt = os.clock()
	local function getAim(): Vector3?
		-- Where it will have got to, as far as anybody can tell from here.
		local ahead = math.min(os.clock() - startedAt + flight, 2.2)
		return target.position
			+ target.velocity * ahead
			+ Vector3.new(
				self._random:NextNumber(-miss, miss),
				0,
				self._random:NextNumber(-miss, miss)
			)
	end
	local facing = flat(target.position - position)
	if facing.Magnitude > 0.1 then
		self._facing = facing.Unit
	end
	self._nextPowerAt = now + volley.cooldown * POWER_COOLDOWN_SCALE
	self._busyUntil = now + self._combatService:AiBarrage(body.model, body.root, AI_VOLLEY, getAim)
	return true
end

-- Whoever is worst to have around and out of reach of its fists.
function AiKaijuService:_worstFarOff(
	position: Vector3,
	threats: { KaijuMind.ThreatObs }
): KaijuMind.ThreatObs?
	local best: KaijuMind.ThreatObs?, most = nil, 0
	for _, threat in threats do
		local distance = flat(threat.position - position).Magnitude
		if
			distance > CarryRules.AiNearest
			and distance < CarryRules.AiFurthest
			and not threat.hasSpawnShield
		then
			local worth = (10 + threat.dps) * (if threat.recentlyFiredAtKaiju then 2 else 1)
			if worth > most then
				best, most = threat, worth
			end
		end
	end
	return best
end

-- Whoever has stayed close to it for a while, in something or on foot. Somebody comes
-- before an empty tank.
function AiKaijuService:_tooClose(body: Body, now: number): GrabTarget.Thing?
	local root, feet = GrabTarget.Root(body.model)
	local close = {} :: { [string]: number }
	local best: GrabTarget.Thing?, bestSince = nil, math.huge
	if root then
		local scale = KaijuForm.Of(body.model).scale
		local clock = workspace:GetServerTimeNow()
		for _, thing in GrabTarget.Near(feet) do
			local since = GrabRules.CloseSince(
				self._closeSince[thing.id],
				flat(thing.position - feet).Magnitude,
				now
			)
			if not since then
				continue
			end
			close[thing.id] = since
			local rank = if thing.crewed then since - 1000 else since
			if
				rank < bestSince
				and GrabRules.AiWants(since, self._grabbedAt, now)
				and GrabRules.CanReach(feet, thing, scale, 0)
				and not GrabTarget.Problem(thing, body.model, clock)
			then
				best, bestSince = thing, rank
			end
		end
	end
	self._closeSince = close
	return best
end

-- Roars, reaches for where they are standing a moment later, holds up whoever is still
-- there and throws them at whoever is worst.
function AiKaijuService:_grab(body: Body, threats: { KaijuMind.ThreatObs }, now: number): boolean
	local grabService = self._grabService
	local thing = if grabService then self:_tooClose(body, now) else nil
	if not thing then
		return false
	end
	local id, spot = thing.id, thing.position
	local warn, hold = GrabRules.AiWarnSeconds, GrabRules.AiHoldSeconds
	self._grabbedAt = now
	self._busyUntil = now + warn + hold + 0.6
	local facing = flat(spot - body.root.Position)
	if facing.Magnitude > 0.1 then
		self._facing = facing.Unit
	end
	if thing.player then
		thing.player:SetAttribute(
			KaijuLocator.CalledOutAttribute,
			workspace:GetServerTimeNow() + warn
		)
	end
	self._combatService:AiReachFor(body.root, spot, warn)
	local worst = self:_worstFarOff(body.root.Position, threats)
	local generation = self._generation
	task.delay(warn, function()
		if generation ~= self._generation or self._body ~= body then
			return
		end
		local still = GrabTarget.Find(body.model, id)
		local problem: string? = "gone"
		if
			still
			and not GrabRules.AiMisses(spot, still.position)
			and self._roundService:GetPhase() == "Active"
		then
			problem = grabService:Take(nil, body.model, still, hold, function(): Vector3?
				if not worst then
					return nil
				end
				local live = self:_resolveLiveTarget(worst.id, os.clock())
				return live or worst.position
			end)
		end
		if problem then
			-- They got away. It stands there for a moment with nothing in its hand.
			self._busyUntil = os.clock() + 0.4
		end
	end)
	return true
end

-- Picks up a car, if it is standing in a street, and throws it at whoever is worst
-- to have around and out of reach of its fists.
function AiKaijuService:_throwCar(
	body: Body,
	threats: { KaijuMind.ThreatObs },
	now: number
): boolean
	local position = body.root.Position
	-- Nothing to throw or to throw at: look again in a moment.
	self._nextCarAt = now + 1.5
	local best = self:_worstFarOff(position, threats)
	if not best then
		return false
	end
	local target: KaijuMind.ThreatObs = best
	local feet = position - Vector3.new(0, body.root.Size.Y / 2 + body.humanoid.HipHeight, 0)
	local car = CarryRules.NearestKerb(WorldPlan.Get().streets, feet)
	-- It is the target that must not count as standing in the way of itself.
	local handle = self._threatHandles[target.id]
	if not car or not handle or not self:_canSee(handle.model, target.position) then
		return false
	end
	local flight = (target.position - position).Magnitude / CarryRules.Speed
	local miss = CarryRules.Splash * 0.6
	local error =
		Vector3.new(self._random:NextNumber(-miss, miss), 0, self._random:NextNumber(-miss, miss))
	local function getAim(): Vector3?
		local live, velocity = self:_resolveLiveTarget(target.id, os.clock())
		return (live or target.position) + velocity * math.min(flight, 1.6) + error
	end
	local facing = flat(target.position - position)
	if facing.Magnitude > 0.1 then
		self._facing = facing.Unit
	end
	self._nextCarAt = now
		+ CarryRules.AiCooldownSeconds
			* self._random:NextNumber(0.85, 1.3)
			* (if RoundTwist.Is(RoundTwist.GiantCars) then RoundTwist.GiantCarWait else 1)
	local kinds = CarryRules.CarsOn(WorldPlan.RegionAt(car.X).id)
	local kind = kinds[self._random:NextInteger(1, #kinds)]
	self._busyUntil = now + self._combatService:AiCar(body.model, body.root, car, kind, getAim)
	return true
end

-- Now and then it does what a player could: tears the heart out of a core that is nearly
-- broken and throws it at whatever is worst.
function AiKaijuService:_tearHeart(
	body: Body,
	threats: { KaijuMind.ThreatObs },
	now: number
): boolean
	self._nextHeartAt = now + 0.7
	local thing = GrabTarget.Heart(body.model)
	if not thing or self._leftHearts[thing.id] then
		return false
	elseif self._random:NextNumber() > HeartRules.AiChance then
		self._leftHearts[thing.id] = true
		return false
	end
	local target = self:_worstFarOff(body.root.Position, threats)
	local ahead = body.root.Position + body.root.CFrame.LookVector * 200
	local seconds = self._combatService:AiHeart(body.model, body.root, function(): Vector3?
		local live = if target then self:_resolveLiveTarget(target.id, os.clock()) else nil
		return live or (if target then target.position else ahead)
	end)
	if not seconds then
		return false
	end
	local facing = flat((if target then target.position else thing.position) - body.root.Position)
	if facing.Magnitude > 0.1 then
		self._facing = facing.Unit
	end
	self._busyUntil = now + seconds
	return true
end

function AiKaijuService:_charge(body: Body, direction: Vector3, now: number, cooldownScale: number)
	self._nextChargeAt = now + settings.ChargeCooldownSeconds * cooldownScale
	self._busyUntil = now + Config.Combat.ChargeDurationSeconds + 0.3
	self._desiredMove = Vector3.zero
	self._facing = direction
	self._stuckAt = now
	self._stuckPosition = body.root.Position
	self._combatService:AiCharge(body.model, body.root, direction)
end

-- What it is up to while it is away from the fight, where everybody can read it, and how far
-- it heals meanwhile (KaijuService).
function AiKaijuService:_showRetreat(body: Body, decision: KaijuMind.Decision)
	local model = body.model
	local stage = decision.retreat
	if model:GetAttribute(RetreatRules.Attribute) ~= stage then
		if stage == RetreatRules.Stage.Returning then
			RoarRules.Want(self._temper, "Back", os.clock())
		end
		model:SetAttribute(RetreatRules.Attribute, stage)
		-- Flat out, so that small things and tanks in its way go flying.
		model:SetAttribute(
			KaijuSprint.Attribute,
			if stage == RetreatRules.Stage.Running then true else nil
		)
		if not stage then
			-- Its pack comes up round it as it gets there.
			self._nextBroodAt = os.clock()
		end
	end
	local ceiling = if decision.healsUpTo then math.round(decision.healsUpTo * 100) / 100 else nil
	if model:GetAttribute(RetreatRules.CeilingAttribute) ~= ceiling then
		model:SetAttribute(RetreatRules.CeilingAttribute, ceiling)
	end
end

-- It has beaten a commander, and wants everybody to know.
function AiKaijuService:Gloat()
	if self._body then
		RoarRules.Want(self._temper, "Won", os.clock())
	end
end

-- Roars for all it is worth (RoarRules) if it has a reason to and nothing better to do with
-- its mouth. Says whether it did.
function AiKaijuService:_bellow(
	body: Body,
	cities: { KaijuMind.CityObs },
	stage: string?,
	now: number
): boolean
	local position = body.root.Position
	for _, city in cities do
		if city.coreHealth > 0 then
			local distance = flat((city.middle or city.position) - position).Magnitude
			RoarRules.Look(self._temper, city.cityId, distance, city.radius, now)
		end
	end
	local isFree = not self._beaming
		and now >= self._busyUntil
		and now >= self._staggeredUntil
		and not RetreatRules.IsPrey(stage)
	if not RoarRules.LetOut(self._temper, isFree, now) then
		return false
	end
	self._combatService:Bellow(nil, body.model, body.root)
	return true
end

-- For trying it out in Studio: hurt enough to have a reason, and off it goes.
function AiKaijuService:_forceRetreat()
	local body, mind = self._body, self._mind
	if body and mind and body.humanoid.Health > 0 then
		body.humanoid.Health =
			math.min(body.humanoid.Health, body.humanoid.MaxHealth * RetreatRules.TryHealth)
		mind:ForceRetreat()
	end
end

function AiKaijuService:_think(body: Body, now: number, dt: number)
	local mind = self._mind
	if not mind then
		return
	end
	local position = body.root.Position
	local health = body.humanoid.Health
	local damageDelta = math.max(0, self._lastHealth - health)
	self._lastHealth = health

	-- Its big attacks come back as much sooner in the last stand as a player's do.
	local sooner = dt * (1 / LastStandRules.Wait() - 1)
	if sooner > 0 then
		self._nextSpecialAt -= sooner
		self._nextPowerAt -= sooner
		self._nextLeapAt -= sooner
	end

	self:_refreshCityDefences(now)
	local threats, commanderCount = self:_gatherThreats(position, now)
	local cities = self:_gatherCities()
	local buildings = self:_gatherLocalBuildings(position, cities)
	local towns = self:_gatherTowns()

	local sources = table.clone(self._pendingSources)
	table.clear(self._pendingSources)
	self:_attributeUncreditedDamage(damageDelta, threats, position, sources)
	self._pendingRecordedDamage = 0

	local forward = flat(body.root.CFrame.LookVector)
	forward = if forward.Magnitude > 0.01 then forward.Unit else -Vector3.zAxis

	local obs: KaijuMind.Observation = {
		now = now,
		dt = dt,
		position = position,
		forward = forward,
		health = health,
		maxHealth = body.humanoid.MaxHealth,
		roundTimeLeft = math.max(0, RoundLength.For(#cities) - (now - self._spawnedAt)),
		isBusy = self._beaming or now < self._busyUntil,
		isStaggered = now < self._staggeredUntil,
		isSlowed = now < self._slowedUntil,
		weakSpotEvent = self._lastWeakSpotEvent,
		recentDamage = damageDelta,
		recentDamageSources = sources,
		commanderCount = commanderCount,
		activeTurretCount = self._activeTurretCount,
		cooldowns = {
			smashReadyAt = self._nextSmashAt,
			specialReadyAt = self._nextSpecialAt,
			chargeReadyAt = self._nextChargeAt,
			powerReadyAt = self._nextPowerAt,
			commanderReadyAt = self._nextCommanderAt,
		},
		cities = cities,
		towns = towns,
		isYoung = now < self._raidsUntil or self._cityCoreService:IsKaijuYoung(),
		threats = threats,
		buildings = buildings,
		refuges = self._refuges,
	}

	local decision = mind:Step(obs)
	self:_showRetreat(body, decision)
	-- Running, resting and on its way back it saves everything it has for when it is there.
	local isAway = decision.retreat ~= nil

	-- The real one says all that the warning would.
	if not self:_bellow(body, cities, decision.retreat, now) and decision.roar then
		self._combatService:AiRoar(body.root)
	end

	if now >= self._nextBroodAt and commanderCount > 0 and not self._beaming and not isAway then
		self._nextBroodAt = now + 9
		self._combatService:AiBrood(body.root)
	end

	if self._beaming or now < self._busyUntil then
		self._desiredMove = Vector3.zero
		self._stuckAt = now
		self._stuckPosition = position
		return
	end

	if MoonRules.IsTethered(body.model, workspace:GetServerTimeNow()) then
		self._cableSince = self._cableSince or now
		if now - self._cableSince > STRAIN_SECONDS and now >= self._nextChargeAt then
			self:_charge(body, decision.facing, now, decision.chargeCooldownScale)
			return
		end
	else
		self._cableSince = nil
	end

	if
		decision.mode ~= "CallOut"
		and not isAway
		and now >= self._staggeredUntil
		and (
			(now >= self._nextHeartAt and self:_tearHeart(body, threats, now))
			or (now >= self._nextPowerAt and self:_usePower(body, threats, now))
			or self:_grab(body, threats, now)
			or (now >= self._nextCarAt and self:_throwCar(body, threats, now))
		)
	then
		self._desiredMove = Vector3.zero
		self._stuckAt = now
		self._stuckPosition = position
		return
	end

	local pace = math.round(decision.paceScale * 10) / 10
	if body.humanoid:GetAttribute(KaijuLocator.PaceAttribute) ~= pace then
		body.humanoid:SetAttribute(KaijuLocator.PaceAttribute, pace)
	end

	self._turnRate = if decision.mode == "Travel" or decision.mode == "TownRaid"
		then TURN_RATE_TRAVEL
		else TURN_RATE_COMBAT

	if decision.action == "Quake" then
		local lifts = body.kind.power == "Lift"
		self._nextSpecialAt = now + settings.QuakeCooldownSeconds * decision.cooldownScale
		self._busyUntil = now
			+ (if lifts then LiftRules.Whole + 0.3 else Config.Combat.QuakeWindupSeconds + 0.7)
		self._nextSmashAt = self._busyUntil + 0.3
		self._desiredMove = Vector3.zero
		self._facing = decision.facing
		self._stuckAt = now
		self._stuckPosition = position
		if lifts then
			self._combatService:AiLift(body.model, body.root)
		else
			self._combatService:AiQuake(body.model, body.root)
		end
		return
	end

	if decision.action == "CallOut" or decision.action == "Barrage" then
		self._desiredMove = Vector3.zero
		self._stuckAt = now
		self._stuckPosition = position
		if decision.action == "CallOut" then
			self:_callOutShooter(decision, now)
		else
			self:_answerWithRocks(body, decision, now)
		end
		return
	end

	if decision.action == "Beam" then
		self._desiredMove = Vector3.zero
		self._facing = decision.facing
		self._stuckAt = now
		self._stuckPosition = position
		self:_beam(body, decision, now)
		return
	end

	if decision.action == "Charge" then
		local err = self._random:NextNumber(-decision.aimErrorRadians, decision.aimErrorRadians)
		local chargeDir = (CFrame.Angles(0, err, 0):VectorToWorldSpace(decision.facing))
			* HORIZONTAL
		chargeDir = if chargeDir.Magnitude > 0.01 then chargeDir.Unit else decision.facing
		self:_charge(body, chargeDir, now, decision.chargeCooldownScale)
		return
	end

	if decision.action == "Smash" then
		self._desiredMove = Vector3.zero
		self._facing = decision.facing
		self._stuckAt = now
		self._stuckPosition = position
		if decision.attackedCommander then
			-- It has had its answer, whether or not that hit anybody.
			self._teasedUntil = 0
			local mult = if commanderCount <= 1 then settings.SoloCommanderCooldownMultiplier else 1
			self._nextCommanderAt = now + settings.CommanderAttackCooldownSeconds * mult
		end
		self:_smash(body, decision.facing, now, decision.cooldownScale)
		return
	end

	if decision.action == "Hold" then
		self._desiredMove = Vector3.zero
		self._facing = decision.facing
		self._stuckAt = now
		self._stuckPosition = position
		return
	end

	local errand = self:_errand(obs, decision)
	if errand and flat(errand.center - position).Magnitude < WildRules.KaijuRadius * 0.4 then
		-- Home for a moment. It stands still for it, weak spots and all.
		self._desiredMove = Vector3.zero
		self._stuckAt = now
		self._stuckPosition = position
		return
	end

	-- Move action.
	if now < self._sidestepUntil then
		self._desiredMove = self._sidestep
		self._facing = self._sidestep
		return
	end

	local goal = if errand
		then errand.center
		elseif decision.usePathfinder then decision.moveTarget
		else nil
	if goal then
		local way = flat(goal - position)
		if
			way.Magnitude > WORTH_A_LEAP
			and now >= self._staggeredUntil
			and forward:Dot(way.Unit) > LEAP_FACING
			and self:_canLeapTo(body, goal, now)
		then
			self:_leapTo(body, goal - way.Unit * LEAP_SHORT, now)
			return
		end
	end

	local moveDir = decision.moveDirection
	if errand then
		moveDir = self:_directionTo(position, errand.center, now)
	elseif decision.usePathfinder and decision.moveTarget then
		moveDir = self:_directionTo(position, decision.moveTarget, now)
	end
	if self._steer then
		moveDir = self._steer(body, moveDir, dt)
	end
	-- On its way out of a city it goes through whatever is in front of it.
	if
		decision.mode == "Flee"
		and now >= self._nextChargeAt
		and now >= self._staggeredUntil
		and forward:Dot(moveDir) > CHARGE_FACING
		and WorldPlan.CityAt(position)
	then
		self:_charge(body, moveDir, now, 1)
		return
	end
	self._desiredMove = moveDir

	-- During long travel, face where the path is actually turning.
	if (errand or decision.usePathfinder) and moveDir.Magnitude > 0.1 then
		self._facing = moveDir
	else
		self._facing = decision.facing
	end

	-- Only check for getting wedged when trying to make travel progress;
	-- intentional strafing, cover, weak-spot guarding, and stagger are not stuck.
	local checkStuck = decision.mode ~= "Strafe"
		and decision.mode ~= "Cover"
		and decision.mode ~= "GuardWeakSpot"
		and not obs.isStaggered
	if checkStuck then
		self:_checkStuck(body, now)
	else
		self._stuckAt = now
		self._stuckPosition = position
	end
end

-- Runs every frame so turning and the walk cycle stay smooth between thoughts.
function AiKaijuService:_animate(body: Body, dt: number)
	local blend = math.clamp(dt * 10, 0, 1)
	if self._desiredMove.Magnitude < 0.05 then
		self._moveDirection = Vector3.zero
	elseif self._moveDirection.Magnitude < 0.05 then
		self._moveDirection = self._desiredMove
	else
		local nextMove = self._moveDirection:Lerp(self._desiredMove, blend)
		self._moveDirection = if nextMove.Magnitude > 0.05 then nextMove.Unit else Vector3.zero
	end
	body.humanoid:Move(self._moveDirection)

	local facing = self._facing
	if facing and facing.Magnitude > 0.01 then
		local look = flat(body.root.CFrame.LookVector)
		if look.Magnitude > 0.01 then
			local angle = math.atan2(
				look.Unit:Cross(facing.Unit).Y,
				math.clamp(look.Unit:Dot(facing.Unit), -1, 1)
			)
			if math.abs(angle) > TURN_DEADZONE then
				local maxStep = self._turnRate * dt
				local turn = math.clamp(angle, -maxStep, maxStep)
				body.root.CFrame *= CFrame.Angles(0, turn, 0)
			end
		end
	end

	local walk = body.walk
	if walk then
		local speed = flat(body.root.AssemblyLinearVelocity).Magnitude
		if speed > 4 then
			if not walk.IsPlaying then
				walk:Play(0.3)
			end
			-- Longer legs take fewer steps.
			walk:AdjustSpeed(
				math.clamp(speed / settings.WalkSpeed, 0.4, 1.8)
					* 0.5
					/ KaijuForm.Of(body.model).scale
			)
		elseif walk.IsPlaying then
			walk:Stop(0.35)
		end
	end
end

function AiKaijuService:Start()
	if RunService:IsStudio() then
		table.insert(
			self._connections,
			ServerStorage:GetAttributeChangedSignal(RetreatRules.TryAttribute):Connect(function()
				if ServerStorage:GetAttribute(RetreatRules.TryAttribute) then
					ServerStorage:SetAttribute(RetreatRules.TryAttribute, nil)
					self:_forceRetreat()
				end
			end)
		)
	end
	task.spawn(function()
		self:_createTemplate()
		for _, region in WorldPlan.Regions do
			self._navigators[region.id]:Prepare()
		end
	end)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			local body = self._body
			if not body or body.humanoid.Health <= 0 or not body.model.Parent then
				return
			end
			if self._roundService:GetPhase() ~= "Active" then
				return
			end
			self:_animate(body, dt)
			self._thinkAccumulator += dt
			if self._thinkAccumulator >= settings.ThinkIntervalSeconds then
				local elapsed = self._thinkAccumulator
				self._thinkAccumulator = 0
				self:_think(body, os.clock(), elapsed)
			end
		end)
	)
end

function AiKaijuService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self._leap:Destroy()
	self:Despawn()
	if self._template then
		self._template:Destroy()
		self._template = nil
	end
end

return AiKaijuService
