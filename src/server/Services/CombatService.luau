--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AirReach = require(ReplicatedStorage.Shared.AirReach)
local BeamAim = require(ReplicatedStorage.Shared.BeamAim)
local BlowRules = require(ReplicatedStorage.Shared.BlowRules)
local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local CityState = require(ReplicatedStorage.Shared.World.CityState)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local KaijuSprint = require(ReplicatedStorage.Shared.KaijuSprint)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local HeartRules = require(ReplicatedStorage.Shared.HeartRules)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local LiftRules = require(ReplicatedStorage.Shared.LiftRules)
local LockRules = require(ReplicatedStorage.Shared.LockRules)
local LockTarget = require(ReplicatedStorage.Shared.LockTarget)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local ModularDestructibleContract = require(ReplicatedStorage.Shared.ModularDestructibleContract)
local MineRules = require(ReplicatedStorage.Shared.MineRules)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local ShoveRules = require(ReplicatedStorage.Shared.ShoveRules)
local TimberRules = require(ReplicatedStorage.Shared.TimberRules)
local TauntRules = require(ReplicatedStorage.Shared.TauntRules)
local TreasureRules = require(ReplicatedStorage.Shared.TreasureRules)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VolleyRules = require(ReplicatedStorage.Shared.VolleyRules)

local LastBlow = require(script.Parent.Parent.World.LastBlow)
local Launch = require(script.Parent.Parent.World.Launch)
local VehicleShove = require(script.Parent.Parent.World.VehicleShove)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)
local Whirlpool = require(ReplicatedStorage.Shared.Whirlpool)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type AbilityResult = Types.AbilityResult

type RateState = {
	tokens: number,
	lastRefill: number,
	lastHumanFire: number,
	lastBasicAttack: number,
	lastCharge: number,
	lastBeam: number,
	lastLeap: number,
	lastPower: number,
	lastCar: number,
	lastSlam: number,
	lastRoar: number,
	-- How many blows in a row, and when the last one was.
	chain: BlowRules.Chain,
	-- How long that hand rests after what it last took.
	carWait: number,
	-- Rooted to the spot until a quake lands.
	plantedUntil: number,
}

-- What the evolution called Power does for its special attack.
local POWER_TIMES = 1.3
-- Through how many things one shot goes, at the most.
local MOST_PIERCED = 24

-- How high the box of its trampling feet starts over the ground, at the size that Config
-- measures by.
local ANKLE_HEIGHT = 10

-- One kaiju body and the player to credit for it, if a player is driving.
type KaijuBody = { character: Model, rootPart: BasePart, player: Player? }

-- What a blow does to each kind of thing its `reaches` says yes to.
type Blast = {
	radius: number,
	reaches: (position: Vector3) -> boolean,
	-- The same for whatever is flying, and how much of a whole gunship it takes.
	reachesFliers: AirReach.Reaches,
	flierShare: number,
	damage: number,
	structures: number,
	turretDamage: number,
	vehicleDamage: number,
	humanDamage: number,
	stunSeconds: number,
	-- One of LaunchRules.Kinds: how it throws somebody on foot.
	launch: string,
}

-- What something thrown does where it comes down.
type Load = VolleyRules.Load & { isWaste: boolean? }

-- A car in a kaiju's hand, or a lump of a building.
type Carried = {
	kind: string,
	readyAt: number,
	-- The throw has been asked for and waits until it is all the way up.
	isLetGo: boolean?,
	-- The heart of the last city: the round is over once it is out of the hand.
	isLast: boolean?,
}

type BeamSession = {
	sequence: number,
	-- Where the player wants it, and where it has swung to so far.
	aimPoint: Vector3,
	direction: Vector3,
	firesAt: number,
	endsAt: number,
	-- What the sights have taken hold of (LockRules), looked over here.
	locks: { Model },
}

-- Where something was seen last, and how fast it was going.
type Motion = { at: number, position: Vector3, velocity: Vector3 }

-- Something thrown, worked out before it leaves the hand.
type Throw = {
	origin: Vector3,
	velocity: Vector3,
	target: Vector3,
	seconds: number,
	-- What it follows on its way, and where that was going as it was thrown. Neither if
	-- there is a wall in the way.
	lock: Model?,
	lead: Vector3?,
	-- How far it may turn after it.
	bend: number?,
}

export type KaijuThreat = {
	id: number,
	kind: "Quake" | "Charge" | "Beam",
	origin: Vector3,
	direction: Vector3,
	radius: number,
	range: number,
	startedAt: number,
	endsAt: number,
}

local COOLDOWN_GRACE_SECONDS = 0.08
-- A leap that has not landed this long after it should have is stuck on something.
-- How often a leaping kaiju looks for what it flies into: every eight studs or so.
local LEAP_SWAT_SECONDS = 0.05
local LEAP_GRACE_SECONDS = 2.5
local CAR: Load = {
	splash = CarryRules.Splash,
	damage = CarryRules.Damage,
	structures = CarryRules.Structures,
	turretDamage = CarryRules.TurretDamage,
	vehicleDamage = CarryRules.VehicleDamage,
	humanDamage = CarryRules.HumanDamage,
}
-- The same from the arm of a kaiju that has grown a stronger one.
local function strengthen(load: Load): Load
	local arm = KaijuGrowth.StrongArm
	return {
		splash = load.splash * arm.splash,
		damage = load.damage * arm.damage,
		structures = math.max(load.structures, arm.structures),
		turretDamage = load.turretDamage * arm.damage,
		vehicleDamage = load.vehicleDamage * arm.damage,
		humanDamage = load.humanDamage,
	}
end
local STRONG_CAR = strengthen(CAR)
-- And in a round of GIANT CARS, whoever throws it.
local function enlarge(load: Load): Load
	local giant = RoundTwist.GiantCar
	return {
		splash = load.splash * giant.splash,
		damage = load.damage * giant.damage,
		structures = math.max(load.structures, giant.structures),
		turretDamage = load.turretDamage * giant.damage,
		vehicleDamage = load.vehicleDamage * giant.damage,
		humanDamage = load.humanDamage,
	}
end
local STRONG_LUMP = strengthen(GrabRules.Loads.Building)
local BLAST: Load = {
	splash = KaijuGrowth.Blast.splash,
	damage = KaijuGrowth.Blast.damage,
	structures = KaijuGrowth.Blast.structures,
	turretDamage = KaijuGrowth.Blast.turretDamage,
	vehicleDamage = KaijuGrowth.Blast.vehicleDamage,
	humanDamage = KaijuGrowth.Blast.humanDamage,
	isWaste = true,
}
local STOMP: Load = {
	splash = KaijuGrowth.Stomp.splash,
	damage = KaijuGrowth.Stomp.damage,
	structures = KaijuGrowth.Stomp.structures,
	turretDamage = KaijuGrowth.Stomp.turretDamage,
	vehicleDamage = KaijuGrowth.Stomp.vehicleDamage,
	humanDamage = KaijuGrowth.Stomp.humanDamage,
}
local HEART: Load = HeartRules.Load
-- What takes both hands, so a car in them is let go of.
local NEEDS_HANDS = {
	basic = true,
	charge = true,
	beam = true,
	quake = true,
	power = true,
	barrage = true,
	leap = true,
}
-- What it cannot do while it is on the ground.
local KAIJU_ONLY = {
	basic = true,
	charge = true,
	beam = true,
	quake = true,
	power = true,
	barrage = true,
	leap = true,
	brood = true,
	carGrab = true,
	carThrow = true,
	grab = true,
	[RoarRules.Ability] = true,
}
local HOLD_TICK = 0.25
-- Nothing thrown lands sooner than this, or nobody would see it go.
local LEAST_FLIGHT = 0.45
-- How often to look where every vehicle is going, and a jump that is not driving.
local MOTION_SECONDS = 0.2
local MOTION_JUMP = 60

-- A gunship on its usual circle is just inside this.
-- How far off a gunship the sights can be for a rock still to be thrown at it.
local FLIER_AIM_RADIANS = math.rad(8)

local CombatService = {}
CombatService.__index = CombatService

-- Server-only snapshot of the kaiju's current telegraphed special so units can
-- react after a human-like delay without extra replication traffic.
local activeThreat: KaijuThreat? = nil
local nextThreatId = 0

local function publishThreat(
	kind: "Quake" | "Charge" | "Beam",
	origin: Vector3,
	direction: Vector3,
	radius: number,
	range: number,
	duration: number
): number
	nextThreatId += 1
	local now = os.clock()
	activeThreat = {
		id = nextThreatId,
		kind = kind,
		origin = origin,
		direction = direction,
		radius = radius,
		range = range,
		startedAt = now,
		endsAt = now + duration,
	}
	return nextThreatId
end

local function updateThreatAim(threatId: number, origin: Vector3, direction: Vector3)
	local current = activeThreat
	if current and current.id == threatId then
		current.origin = origin
		current.direction = direction
	end
end

local function clearThreat(threatId: number?)
	if threatId == nil or (activeThreat and activeThreat.id == threatId) then
		activeThreat = nil
	end
end

function CombatService.GetActiveThreat(): KaijuThreat?
	local current = activeThreat
	if current and os.clock() > current.endsAt then
		activeThreat = nil
		return nil
	end
	return current
end

local function findDestructible(part: BasePart): Model?
	local candidate: Instance? = part
	while candidate and candidate ~= workspace do
		if
			candidate:IsA("Model")
			and CollectionService:HasTag(candidate, DestructibleContract.Tag)
		then
			return candidate
		end
		candidate = candidate.Parent
	end
	return nil
end

local function findVehicle(part: BasePart): Model?
	local candidate: Instance? = part
	while candidate and candidate ~= workspace do
		if candidate:IsA("Model") and CollectionService:HasTag(candidate, VehicleContract.Tag) then
			return candidate
		end
		candidate = candidate.Parent
	end
	return nil
end

local function findVehicleId(part: BasePart): string?
	local vehicle = findVehicle(part)
	-- What it has in its own fist is not in its way.
	if vehicle and vehicle:GetAttribute(GrabRules.Attribute.HeldBy) ~= nil then
		return nil
	end
	local id = if vehicle then vehicle:GetAttribute(VehicleContract.Attribute.Id) else nil
	return if type(id) == "string" and id ~= "" then id else nil
end

-- What EnemyService knows it by: a vehicle, or the rogue robot.
local function isFlier(model: Model): boolean
	return VehicleContract.Flies(model:GetAttribute(VehicleContract.Attribute.Archetype))
end

-- A jet is never where a slide would put it: it flies on, once it has got itself straight.
-- One good hit brings down an aircraft with nobody in it.
local function frailty(model: Model): number
	return if LockTarget.IsJet(model) then LockRules.JetFrailty else 1
end

local function slides(model: Model): boolean
	return model:GetAttribute(VehicleContract.Attribute.Archetype) ~= VehicleContract.Archetype.Jet
end

-- The same of something EnemyService lists as a target.
local function isFlyingTarget(target: any): boolean
	local model = if target.rootPart then target.rootPart:FindFirstAncestorOfClass("Model") else nil
	return model ~= nil and isFlier(model)
end

-- Whether a vehicle is in a kaiju's fist.
local function isInFist(part: BasePart): boolean
	local vehicle = findVehicle(part)
	return vehicle ~= nil and vehicle:GetAttribute(GrabRules.Attribute.HeldBy) ~= nil
end

local function findTargetId(part: BasePart): string?
	return findVehicleId(part) or EnemyContract.IdFromPart(part)
end

local function findVehicleOwnerTeam(part: BasePart): string?
	local candidate: Instance? = part
	while candidate and candidate ~= workspace do
		if candidate:IsA("Model") and CollectionService:HasTag(candidate, VehicleContract.Tag) then
			local ownerTeam = candidate:GetAttribute(VehicleContract.Attribute.OwnerTeam)
			return if typeof(ownerTeam) == "string" then ownerTeam else nil
		end
		candidate = candidate.Parent
	end
	return nil
end

local function findTurretId(part: BasePart): string?
	local candidate: Instance? = part
	while candidate and candidate ~= workspace do
		if candidate:IsA("Model") and CollectionService:HasTag(candidate, TurretContract.Tag) then
			local id = candidate:GetAttribute(TurretContract.Attribute.Id)
			return if typeof(id) == "string" and id ~= "" then id else nil
		end
		candidate = candidate.Parent
	end
	return nil
end

function CombatService.new(
	abilityRequestRemote: RemoteEvent,
	abilityResultRemote: RemoteEvent,
	abilityEffectRemote: RemoteEvent,
	destructionService: any,
	roundService: any,
	enemyService: any,
	turretService: any,
	onKaijuDamaged: ((attacker: Player, amount: number) -> ())?,
	hasEvolution: ((evolutionId: string) -> boolean)?,
	modularDestructionService: any?,
	weakSpotService: any?
)
	local self = setmetatable({}, CombatService)

	self._abilityRequestRemote = abilityRequestRemote
	self._abilityResultRemote = abilityResultRemote
	self._abilityEffectRemote = abilityEffectRemote
	self._destructionService = destructionService
	self._roundService = roundService
	self._enemyService = enemyService
	self._turretService = turretService
	self._onKaijuDamaged = onKaijuDamaged
	self._hasEvolution = hasEvolution
	self._modularDestructionService = modularDestructionService
	self._weakSpotService = weakSpotService
	self._rateStates = {} :: { [Player]: RateState }
	self._lastContactDamage = {} :: { [Player]: number }
	self._contactAccumulator = 0
	self._trampleAccumulator = 0
	self._connections = {} :: { RBXScriptConnection }
	self._beamSessions = {} :: { [Player]: BeamSession }
	-- While something falls that no kaiju threw.
	self._isNobodys = false
	self._carried = setmetatable({} :: { [Model]: Carried }, { __mode = "k" }) :: any
	-- When a kaiju was last seen off the ground, and when it last ran into each vehicle.
	self._airborneAt = setmetatable({} :: { [Model]: number }, { __mode = "k" })
	self._rammedAt = setmetatable({} :: { [Model]: number }, { __mode = "k" })
	self._aiChain = BlowRules.New()
	self._nextPulseAt = 0
	self._flierHitAt = setmetatable({} :: { [Model]: number }, { __mode = "k" })
	self._motionAt = 0
	self._motions = setmetatable({} :: { [Model]: Motion }, { __mode = "k" })
	self._callBrood = nil :: ((player: Player?) -> string?)?
	self._onBroodOrder = nil :: ((player: Player, order: any) -> ())?
	self._airstrikeService = nil :: any
	self._roarService = nil :: any
	self._tauntService = nil :: any
	self._rampageService = nil :: any
	self._grabService = nil :: any
	self._getKaijuDamageMultiplier = nil :: (() -> number)?
	self._onKaijuSlowed = nil :: (() -> ())?
	self._fireFistAt = -math.huge
	self._onNoise = nil :: ((position: Vector3, reach: number) -> ())?

	return self
end

-- Asks for hatchlings. Returns why not, or nil when they are on their way.
function CombatService:SetBroodCallback(callBrood: (player: Player?) -> string?)
	self._callBrood = callBrood
end

-- The kaiju's player has told its young what to go for.
function CombatService:SetBroodOrderCallback(onOrder: (player: Player, order: any) -> ())
	self._onBroodOrder = onOrder
end

-- The kaiju's player has pressed the button to run, or let go of it.
function CombatService:SetSprintCallback(onSprint: (player: Player, wants: boolean) -> ())
	self._onSprint = onSprint
end

-- How much of a shot from a commander on foot the kaiju feels.
function CombatService:SetKaijuDamageMultiplierProvider(provider: () -> number)
	self._getKaijuDamageMultiplier = provider
end

-- A commander's shot has held the kaiju up.
function CombatService:SetKaijuSlowedCallback(onKaijuSlowed: () -> ())
	self._onKaijuSlowed = onKaijuSlowed
end

-- Told of everything loud that is not a building coming down: how far it carries.
function CombatService:SetNoiseCallback(onNoise: (position: Vector3, reach: number) -> ())
	self._onNoise = onNoise
end

function CombatService:_noise(position: Vector3, reach: number)
	if self._onNoise then
		self._onNoise(position, reach)
	end
end

function CombatService:SetRampageService(rampageService: any)
	self._rampageService = rampageService
end

-- What a roar does to everything round it.
function CombatService:SetRoarService(roarService: any)
	self._roarService = roarService
end

-- Commanders who make fun of the kaiju.
function CombatService:SetTauntService(tauntService: any)
	self._tauntService = tauntService
end

-- Told when a kaiju does something that shakes its whole body.
function CombatService:SetShakeCallback(onShake: (kaiju: Model) -> ())
	self._onShake = onShake
end

-- Told when something comes down on the street, or an attack shakes it, and which places
-- that reaches: nothing that lies there is left alone.
function CombatService:SetGroundCallback(onGround: (reaches: (at: Vector3) -> boolean) -> ())
	self._onGround = onGround
end

function CombatService:_shakesGround(center: Vector3, radius: number)
	if self._onGround then
		self._onGround(function(at)
			return MineRules.IsShaken(center, radius, at)
		end)
	end
end

function CombatService:_shakes(kaiju: Model)
	if self._onShake then
		self._onShake(kaiju)
	end
end

function CombatService:SetGrabService(grabService: any)
	self._grabService = grabService
end

function CombatService:SetMoonService(moonService: any)
	self._moonService = moonService
end

function CombatService:SetAirstrikeService(airstrikeService: any)
	self._airstrikeService = airstrikeService
end

function CombatService:_sendResult(player: Player, result: AbilityResult)
	self._abilityResultRemote:FireClient(player, result)
	if not result.accepted then
		return
	end
	-- Everyone else draws the same attack; the attacker already has.
	self:_broadcastEffect(player, player.UserId, result)
end

function CombatService:_broadcastEffect(except: Player?, userId: number, result: AbilityResult)
	if self._weakSpotService then
		self._weakSpotService:NoteAttack(userId)
	end
	if self._rampageService then
		self._rampageService:NoteAttack(userId, result)
	end
	for _, other in Players:GetPlayers() do
		if other ~= except then
			self._abilityEffectRemote:FireClient(other, {
				userId = userId,
				abilityId = result.abilityId,
				hit = result.hitCount > 0,
				origin = result.effectOrigin,
				target = result.effectTarget,
				velocity = result.effectVelocity,
				seconds = result.effectSeconds,
				lock = result.effectLock,
				lead = result.effectLead,
				weapon = result.weapon,
				chain = result.effectChain,
			})
		end
	end
end

-- Every living kaiju body this round, whether a player or the computer runs it.
function CombatService:_kaijuBodies(): { KaijuBody }
	local bodies = {} :: { KaijuBody }
	for _, player in Players:GetPlayers() do
		local character, rootPart = self:_getLivingCharacter(player)
		if character and rootPart then
			table.insert(bodies, { character = character, rootPart = rootPart, player = player })
		end
	end
	local model, humanoid, root = KaijuLocator.Ai()
	if model and humanoid and root and humanoid.Health > 0 then
		table.insert(bodies, { character = model, rootPart = root, player = nil })
	end
	return bodies
end

-- The big attacks come back much sooner while the last stand lasts.
local function inStand(cooldown: number): number
	return cooldown * LastStandRules.Wait()
end

-- Both big attacks of a player's kaiju are ready again.
function CombatService:Recharge(player: Player)
	local state = self._rateStates[player]
	local character = player.Character
	if not state or not character then
		return
	end
	local combat, kind, now = Config.Combat, KaijuRoster.Of(character), os.clock()
	state.lastBeam =
		RampageRules.Recharged(state.lastBeam, inStand(VolleyRules.Cooldown(kind.special)), now)
	state.lastLeap = RampageRules.Recharged(state.lastLeap, inStand(MoonRules.LeapCooldown), now)
	state.lastPower = RampageRules.Recharged(
		state.lastPower,
		inStand(
			if kind.power == "Quake"
				then combat.QuakeCooldownSeconds
				elseif kind.power == "Whirlpool" then combat.WhirlpoolCooldownSeconds
				elseif kind.power == "Lift" then combat.LiftCooldownSeconds
				else combat.ClapCooldownSeconds
		),
		now
	)
	player:SetAttribute(RampageRules.ReadyAttribute, workspace:GetServerTimeNow())
end

function CombatService:_consumeRateToken(player: Player): boolean
	local now = os.clock()
	local state = self._rateStates[player]
	if not state then
		state = {
			tokens = Config.Combat.AbilityRequestRatePerSecond,
			lastRefill = now,
			lastHumanFire = -math.huge,
			lastBasicAttack = -math.huge,
			lastCharge = -math.huge,
			lastBeam = -math.huge,
			lastLeap = -math.huge,
			lastPower = -math.huge,
			lastCar = -math.huge,
			lastSlam = -math.huge,
			lastRoar = -math.huge,
			chain = BlowRules.New(),
			carWait = CarryRules.CooldownSeconds,
			plantedUntil = -math.huge,
		}
		self._rateStates[player] = state
	end

	local elapsed = now - state.lastRefill
	state.tokens = math.min(
		Config.Combat.AbilityRequestRatePerSecond,
		state.tokens + elapsed * Config.Combat.AbilityRequestRatePerSecond
	)
	state.lastRefill = now

	if state.tokens < 1 then
		return false
	end

	state.tokens -= 1
	return true
end

function CombatService:_getLivingCharacterForRole(
	player: Player,
	role: PlayerRole.Value
): (Model?, BasePart?, Humanoid?)
	if PlayerRole.Get(player) ~= role then
		return nil, nil
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if
		not character
		or not humanoid
		or humanoid.Health <= 0
		or not rootPart
		or not rootPart:IsA("BasePart")
	then
		return nil, nil, nil
	end

	return character, rootPart, humanoid
end

function CombatService:_getLivingCharacter(player: Player): (Model?, BasePart?)
	local character, rootPart = self:_getLivingCharacterForRole(player, PlayerRole.Kaiju)
	return character, rootPart
end

-- Requests from an honest client arrive a little early or late as the network
-- breathes. An early one is accepted, but it is recorded at the time it was due,
-- so nobody can attack faster than the cooldown for more than a moment.
local function isReady(last: number, cooldown: number, now: number): boolean
	return now - last >= cooldown - COOLDOWN_GRACE_SECONDS
end

local function nextUse(last: number, cooldown: number, now: number): number
	return math.max(now, last + cooldown)
end

local function findPlayerCharacterFromPart(part: BasePart): (Player?, Humanoid?, Model?)
	local candidate: Instance? = part
	while candidate and candidate ~= workspace do
		if candidate:IsA("Model") then
			local player = Players:GetPlayerFromCharacter(candidate)
			local humanoid = candidate:FindFirstChildOfClass("Humanoid")
			if player and humanoid then
				return player, humanoid, candidate
			end
		end
		candidate = candidate.Parent
	end
	return nil, nil, nil
end

-- Goes on through buildings and rocks until it comes to something that can be hurt.
local function pierce(origin: Vector3, reach: Vector3, params: RaycastParams): RaycastResult?
	local passed = table.clone(params.FilterDescendantsInstances)
	for _ = 1, MOST_PIERCED do
		local hit = workspace:Raycast(origin, reach, params)
		if
			not hit
			or findPlayerCharacterFromPart(hit.Instance)
			or KaijuLocator.AiFromPart(hit.Instance)
			or findVehicleId(hit.Instance)
			or EnemyContract.IdFromPart(hit.Instance, true)
		then
			return hit
		end
		table.insert(passed, hit.Instance)
		params.FilterDescendantsInstances = passed
	end
	return nil
end

function CombatService:_damageHumansInBox(
	attackerCharacter: Model,
	hitboxCFrame: CFrame,
	hitboxSize: Vector3,
	damage: number,
	launch: string
): number
	local attacker = attackerCharacter:GetPivot()
	local overlapParams = OverlapParams.new()
	overlapParams.CollisionGroup = PlayerRole.CollisionGroup.KaijuDamageQuery
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { attackerCharacter }

	local seen = {} :: { [Player]: boolean }
	local hitCount = 0
	for _, part in workspace:GetPartBoundsInBox(hitboxCFrame, hitboxSize, overlapParams) do
		local targetPlayer, humanoid, body = findPlayerCharacterFromPart(part)
		if
			targetPlayer
			and humanoid
			and body
			and not seen[targetPlayer]
			and PlayerRole.IsHuman(targetPlayer)
			and humanoid.Health > 0
			-- It does not reach its own back.
			and not ClimbRules.IsOn(body)
		then
			seen[targetPlayer] = true
			Launch.Strike(body, humanoid, damage, attacker.Position, launch, attacker.LookVector)
			hitCount += 1
		end
	end
	return hitCount
end

function CombatService:_damageTurretsInBox(
	attackerCharacter: Model,
	hitboxCFrame: CFrame,
	hitboxSize: Vector3,
	damage: number,
	alreadyHit: { [string]: boolean }?
): number
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { attackerCharacter }
	-- A charge keeps the list between samples; a single blow needs its own.
	local seen = alreadyHit or {} :: { [string]: boolean }
	local hitCount = 0
	for _, part in workspace:GetPartBoundsInBox(hitboxCFrame, hitboxSize, overlapParams) do
		local turretId = findTurretId(part)
		if turretId and not seen[turretId] then
			seen[turretId] = true
			if self._turretService:Damage(turretId, damage) then
				hitCount += 1
			end
		end
	end
	return hitCount
end

-- Any direction is fair: the body turns to its sights as it attacks, and the
-- server may not have heard about the turn yet. What limits an attack is its
-- reach and its cooldown, and those are checked here.
local function aimOr(fallback: Vector3, requested: any): Vector3
	return MathValidation.NormalizeFiniteDirection(requested) or fallback
end

local function levelAim(rootPart: BasePart, requested: any): Vector3
	local direction = aimOr(rootPart.CFrame.LookVector, requested) * Vector3.new(1, 0, 1)
	if direction.Magnitude <= 0.05 then
		direction = rootPart.CFrame.LookVector * Vector3.new(1, 0, 1)
	end
	return if direction.Magnitude > 0.001 then direction.Unit else -Vector3.zAxis
end

-- What the player's sights are on, or nil if that cannot be true.
local function validAimPoint(rootPart: BasePart, requested: any): Vector3?
	if typeof(requested) ~= "Vector3" or not MathValidation.IsFiniteVector3(requested) then
		return nil
	end
	return if (requested - rootPart.Position).Magnitude
			<= Config.Combat.AimQueryRange * 1.5
		then requested
		else nil
end

-- Where everything that drives or flies is going, for whoever throws something at it.
function CombatService:_watchVehicles(now: number)
	if now - self._motionAt < MOTION_SECONDS then
		return
	end
	self._motionAt = now
	for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
		if not model:IsA("Model") or not model:IsDescendantOf(workspace) then
			continue
		end
		local position = model:GetPivot().Position
		local before = self._motions[model]
		local moved = if before then position - before.position else Vector3.zero
		self._motions[model] = {
			at = now,
			position = position,
			velocity = if before and moved.Magnitude < MOTION_JUMP
				then moved / math.max(0.01, now - before.at)
				else Vector3.zero,
		}
	end
end

-- What the player says the sights have hold of, looked over: the right kind of thing,
-- near enough, and in front. Whoever is in one of them is told.
function CombatService:_checkLocks(
	character: Model,
	rootPart: BasePart,
	aimPoint: Vector3,
	requested: any,
	weapon: LockRules.Weapon
): { Model }
	local locks = {} :: { Model }
	if type(requested) ~= "table" then
		return locks
	end
	local range = LockTarget.Range(character, weapon) * LockRules.RangeSlack
	local clock = workspace:GetServerTimeNow()
	for index = 1, LockRules.Weapons[weapon].most do
		local lock = requested[index]
		if not LockTarget.IsFair(lock) or table.find(locks, lock) then
			continue
		end
		local at = lock:GetPivot().Position
		if
			(at - rootPart.Position).Magnitude <= range
			and LockRules.IsAhead(rootPart.Position, aimPoint, at)
		then
			table.insert(locks, lock)
			local warned = lock:GetAttribute(LockRules.WarnAttribute)
			if type(warned) ~= "number" or warned < clock + 0.5 then
				lock:SetAttribute(LockRules.WarnAttribute, clock + 1.5)
			end
		end
	end
	return locks
end

-- One blaster shot that landed; where it landed decides what it is worth.
function CombatService:_shootKaiju(
	player: Player,
	humanoid: Humanoid,
	hit: RaycastResult,
	damage: number
)
	if self._getKaijuDamageMultiplier then
		damage *= self._getKaijuDamageMultiplier()
	end
	if ClimbRules.IsOn(player.Character) then
		damage *= ClimbRules.DamageTimes
	end
	if self._weakSpotService then
		damage = self._weakSpotService:Strike(player, hit.Instance, humanoid, hit.Position, damage)
	end
	damage = LastBlow.Strike(humanoid, damage, "Shot", player)
	if self._onKaijuDamaged then
		self._onKaijuDamaged(player, damage)
	end
	if self._onKaijuSlowed and WeaponContract.Equipped(player).slows then
		self._onKaijuSlowed()
	end
end

function CombatService:_performHumanFire(
	player: Player,
	sequence: number,
	requestedDirection: any,
	requestedPoint: any
)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before firing")

	local now = os.clock()
	local weapon = WeaponContract.Equipped(player)
	-- The wait belongs to the last shot, so changing weapons does not skip it.
	if now < state.lastHumanFire - COOLDOWN_GRACE_SECONDS then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "humanFire",
			sequence = sequence,
			hitCount = 0,
			reason = "cooldown",
		})
		return
	end
	if self._roundService:GetPhase() ~= "Active" then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "humanFire",
			sequence = sequence,
			hitCount = 0,
			reason = "round_inactive",
		})
		return
	end

	local activeVehicle = player:GetAttribute("ActiveVehicleId")
	local activeTurret = player:GetAttribute("ActiveTurretId")
	local activeMobility = player:GetAttribute("ActiveMobilityVehicleId")
	if
		(type(activeVehicle) == "string" and activeVehicle ~= "")
		or (type(activeTurret) == "string" and activeTurret ~= "")
		or (type(activeMobility) == "string" and activeMobility ~= "")
	then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "humanFire",
			sequence = sequence,
			hitCount = 0,
			reason = "piloting",
		})
		return
	end

	local character, rootPart = self:_getLivingCharacterForRole(player, PlayerRole.Human)
	if not character or not rootPart then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "humanFire",
			sequence = sequence,
			hitCount = 0,
			reason = "invalid_character",
		})
		return
	end

	-- For a commander this is when the next shot is due, not when the last one was.
	state.lastHumanFire = math.max(now, state.lastHumanFire) + weapon.cooldown
	local direction = aimOr(rootPart.CFrame.LookVector, requestedDirection)
	local head = character:FindFirstChild("Head")
	local origin = if head and head:IsA("BasePart")
		then head.Position
		else rootPart.Position + Vector3.new(0, Config.Combat.HumanFireOriginHeight, 0)
	if weapon.kind == "Laser" then
		local airstrikes = self._airstrikeService
		if airstrikes then
			airstrikes:Paint(player, character, origin, direction, weapon.range)
		end
		return
	end
	if weapon.kind == "Rocket" then
		self._turretService:LaunchHandRocket(player, character, origin, direction, weapon)
		self._turretService:GuideHandRockets(player, requestedPoint)
		self:_sendResult(player, {
			accepted = true,
			abilityId = "humanFire",
			sequence = sequence,
			hitCount = 0,
			effectOrigin = origin,
			effectTarget = origin + direction * weapon.range,
			weapon = weapon.id,
		})
		return
	end
	local raycastParams = RaycastParams.new()
	raycastParams.CollisionGroup = PlayerRole.CollisionGroup.HumanWeaponQuery
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { character }
	raycastParams.IgnoreWater = true
	local target = origin + direction * weapon.range
	local result = if weapon.pierces
		then pierce(origin, direction * weapon.range, raycastParams)
		else workspace:Raycast(origin, direction * weapon.range, raycastParams)
	local chain: { Vector3 }? = nil
	local hitCount = 0
	if result then
		target = result.Position
		local targetPlayer, humanoid = findPlayerCharacterFromPart(result.Instance)
		if
			targetPlayer
			and humanoid
			and PlayerRole.IsKaiju(targetPlayer)
			and humanoid.Health > 0
		then
			self:_shootKaiju(player, humanoid, result, weapon.damage)
			hitCount = 1
		elseif KaijuLocator.AiFromPart(result.Instance) then
			local _, aiHumanoid = KaijuLocator.AiFromPart(result.Instance)
			if aiHumanoid then
				self:_shootKaiju(player, aiHumanoid, result, weapon.damage)
				hitCount = 1
			end
		else
			local vehicleId = findVehicleId(result.Instance)
				or EnemyContract.IdFromPart(result.Instance, true)
			if
				vehicleId
				and findVehicleOwnerTeam(result.Instance) ~= PlayerRole.Human
				and self._enemyService:Damage(vehicleId, weapon.damage, player)
			then
				hitCount = 1
				chain = self:_jumpOn(player, weapon, vehicleId, target)
			end
		end
	end

	self:_sendResult(player, {
		accepted = true,
		abilityId = "humanFire",
		sequence = sequence,
		hitCount = hitCount,
		effectOrigin = origin,
		effectTarget = target,
		weapon = weapon.id,
		effectChain = chain,
	})
end

-- Lightning goes on from what it struck to the next nearest of the pack, and the next.
-- Returns where it went, if it went anywhere.
function CombatService:_jumpOn(
	player: Player,
	weapon: WeaponContract.Definition,
	first: string,
	at: Vector3
): { Vector3 }?
	local jump = weapon.chain
	if not jump then
		return nil
	end
	local struck = { [first] = true }
	local went = {} :: { Vector3 }
	local damage = weapon.damage
	for _ = 1, jump.count do
		local best: any = nil
		local shortest = jump.reach
		for _, target in self._enemyService:GetTargets() do
			local away = if target.isYoung
					and target.rootPart
					and not struck[target.id]
				then (target.rootPart.Position - at).Magnitude
				else math.huge
			if away < shortest then
				best, shortest = target, away
			end
		end
		if not best then
			break
		end
		struck[best.id] = true
		at = best.rootPart.Position
		damage *= jump.share
		self._enemyService:Damage(best.id, damage, player)
		table.insert(went, at)
	end
	return if #went > 0 then went else nil
end

-- What a commander's own machine does to the kaiju, wherever it hits.
function CombatService:HelperShot(player: Player, damage: number)
	local kaiju = KaijuLocator.Character()
	local humanoid = kaiju and kaiju:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return
	end
	if self._getKaijuDamageMultiplier then
		damage *= self._getKaijuDamageMultiplier()
	end
	damage = LastBlow.Strike(humanoid, damage, "Helper", player)
	if self._onKaijuDamaged then
		self._onKaijuDamaged(player, damage)
	end
end

function CombatService:_chooseWeapon(player: Player, requested: any)
	local weapon = WeaponContract.Get(requested)
	if weapon and PlayerRole.IsHuman(player) and WeaponContract.Owns(player, weapon.id) then
		player:SetAttribute(WeaponContract.EquippedAttribute, weapon.id)
	end
end

-- More than 1 while the kaiju is on a rampage.
function CombatService:_rage(): number
	return if self._rampageService then self._rampageService:GetStrength() else 1
end

function CombatService:_has(growth: string): boolean
	return self._hasEvolution ~= nil and self._hasEvolution(growth) == true
end

-- What the kaiju's chosen evolutions add to every attack.
function CombatService:_structureMultiplier(): number
	return self:_rage() * (if self:_has(KaijuGrowth.Smash) then 1.35 else 1)
end

function CombatService:_vehicleMultiplier(): number
	return self:_rage() * (if self:_has(KaijuGrowth.Pulse) then 2 else 1)
end

-- A gunship goes down to two direct hits of a special, whatever its tier. The beam
-- has to stay on it, or come back to it, for the second.
function CombatService:_hitVehicle(model: Model, amount: number, restSeconds: number): boolean
	local id = model:GetAttribute(VehicleContract.Attribute.Id)
	if type(id) ~= "string" then
		return false
	end
	if isFlier(model) then
		local now = os.clock()
		if now - (self._flierHitAt[model] or -math.huge) < restSeconds then
			return false
		end
		if restSeconds > 0 then
			self._flierHitAt[model] = now
		end
		local most = tonumber(model:GetAttribute(VehicleContract.Attribute.MaxHealth)) or 0
		amount = math.max(amount, most * Config.Combat.FlierHitShare * frailty(model))
	end
	return self._enemyService:Damage(id, amount) == true
end

-- One blow of an area attack on something flying. It takes a share of a whole one and
-- never more: what the same blow does to a tank would finish a gunship outright.
function CombatService:_swatFlier(model: Model, id: string, share: number): boolean
	local most = tonumber(model:GetAttribute(VehicleContract.Attribute.MaxHealth)) or 0
	if self:_vehicleMultiplier() >= 2 then
		share *= Config.Combat.FlierPulseScale
	end
	return self._enemyService:Damage(id, most * share * frailty(model)) == true
end

-- A vehicle that a blow has touched, whichever part of it that was.
function CombatService:_hitTouched(
	part: BasePart,
	id: string,
	amount: number,
	flierShare: number
): boolean
	local model = findVehicle(part)
	if model and isFlier(model) then
		return self:_swatFlier(model, id, flierShare)
	end
	return self._enemyService:Damage(id, amount * self:_vehicleMultiplier()) == true
end

-- An area attack on everything that flies over it. Each one it reaches goes into
-- `struck`, both itself and its id: whatever else the attack does must leave those
-- alone, or a gunship low enough to touch would be hit twice.
function CombatService:_hitFliers(
	reaches: AirReach.Reaches,
	share: number,
	struck: { [any]: boolean },
	stunSeconds: number?
): number
	local hitCount = 0
	for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
		if
			not model:IsA("Model")
			or struck[model]
			or not isFlier(model)
			or model:GetAttribute(VehicleContract.Attribute.OwnerTeam) == PlayerRole.Kaiju
			or not model:IsDescendantOf(workspace)
			or not reaches(model:GetPivot().Position)
		then
			continue
		end
		local id = model:GetAttribute(VehicleContract.Attribute.Id)
		if type(id) ~= "string" or struck[id] then
			continue
		end
		struck[model], struck[id] = true, true
		if self:_swatFlier(model, id, share) then
			hitCount += 1
			if stunSeconds then
				self._enemyService:Stun(id, stunSeconds)
			end
		end
	end
	return hitCount
end

-- What Focused Power does to a special's damage.
function CombatService:_specialMultiplier(): number
	return (if self:_has(KaijuGrowth.Power) then POWER_TIMES else 1)
		* (
			if TreasureRules.Has(KaijuLocator.Character(), "StarHeart")
				then TreasureRules.StarHeartTimes
				else 1
		)
end

-- With Seismic Smash the ground splits and the blow runs on along it, one burst after
-- another. Counts what the first of them hits.
function CombatService:_crack(
	player: Player?,
	character: Model,
	from: Vector3,
	forward: Vector3,
	seen: { [Model]: boolean },
	struck: { [any]: boolean }
): number
	local crack = KaijuGrowth.Crack
	for index = 1, crack.bursts - 1 do
		task.delay(index * crack.seconds, function()
			if self._roundService:GetPhase() == "Active" then
				self:_shake(player, character, from + forward * index * crack.step, seen, struck)
			end
		end)
	end
	return self:_shake(player, character, from, seen, struck)
end

function CombatService:_shake(
	player: Player?,
	character: Model,
	center: Vector3,
	seen: { [Model]: boolean },
	-- What the fists themselves have hit out of the air.
	struck: { [any]: boolean }
): number
	local overlapParams = OverlapParams.new()
	overlapParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	overlapParams.ExcludeInstances = { character }
	overlapParams.MaxParts = 160
	local radius, share = KaijuGrowth.Crack.radius, KaijuGrowth.Crack.share
	local hitCount, shaken = 0, 0
	for _, part in workspace:GetPartBoundsInRadius(center, radius, overlapParams) do
		local structure = findDestructible(part)
		if structure and not seen[structure] and shaken < KaijuGrowth.Crack.structures then
			seen[structure] = true
			shaken += 1
			if
				self._destructionService:Damage(
					player,
					structure,
					Config.Combat.BasicAttackDamage * share * self:_structureMultiplier(),
					{ attackType = "Smash", position = part.Position, by = "Fists" }
				)
			then
				hitCount += 1
			end
		end
	end
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		if
			turret:IsA("Model")
			and not struck[turret]
			and (turret:GetPivot().Position - center).Magnitude <= radius
		then
			struck[turret] = true
			local id = turret:GetAttribute(TurretContract.Attribute.Id)
			if
				type(id) == "string"
				and self._turretService:Damage(id, Config.Combat.BasicAttackTurretDamage * share)
			then
				hitCount += 1
			end
		end
	end
	hitCount += self:_hitFliers(
		AirReach.Ring(center, radius, Config.Combat.SmashAirReach * KaijuForm.Of(character).scale),
		Config.Combat.ShockFlierShare,
		struck
	)
	for _, target in self._enemyService:GetTargets() do
		if
			target.team == PlayerRole.Human
			and target.rootPart
			and not struck[target.id]
			and not isFlyingTarget(target)
			and (target.rootPart.Position - center).Magnitude <= radius
		then
			struck[target.id] = true
			if
				self._enemyService:Damage(
					target.id,
					Config.Combat.BasicAttackHumanDamage * share * self:_vehicleMultiplier()
				)
			then
				hitCount += 1
			end
		end
	end
	return hitCount
end

-- With Skybreaker Pulse lightning leaps to the nearest vehicle by itself, so a
-- gunship cannot hang overhead for nothing.
function CombatService:_pulse(now: number)
	if
		now < self._nextPulseAt
		or not self:_has(KaijuGrowth.Pulse)
		or self._roundService:GetPhase() ~= "Active"
	then
		return
	end
	self._nextPulseAt = now + 0.3
	for _, body in self:_kaijuBodies() do
		local from = body.rootPart.Position
			+ Vector3.new(0, 34 * KaijuForm.Of(body.character).scale, 0)
		local nearest, best = nil :: any, KaijuGrowth.PulseRange
		for _, target in self._enemyService:GetTargets() do
			if
				target.team == PlayerRole.Human
				and target.rootPart
				and target.parked ~= true
				and not isInFist(target.rootPart)
			then
				local distance = (target.rootPart.Position - from).Magnitude
				if distance < best then
					nearest, best = target, distance
				end
			end
		end
		if nearest and self._enemyService:Damage(nearest.id, KaijuGrowth.PulseDamage) then
			self._nextPulseAt = now + KaijuGrowth.PulseSeconds
			local result = {
				accepted = true,
				abilityId = "pulse",
				sequence = 1,
				hitCount = 1,
				effectOrigin = from,
				effectTarget = nearest.rootPart.Position,
			}
			if body.player then
				self:_sendResult(body.player, result)
			else
				self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
			end
		end
	end
end

-- Lands one smash in front of a kaiju. Returns what it hit and where.
function CombatService:_landSmash(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	forward: Vector3,
	humanDamage: number,
	blow: BlowRules.Blow?
): (number, Vector3)
	local finish = if blow == "Finish" then BlowRules.Finish else nil
	local harder = if finish then finish.Times else 1
	local overlapParams = OverlapParams.new()
	overlapParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	overlapParams.ExcludeInstances = { character }

	local attackCFrame = CFrame.lookAt(rootPart.Position, rootPart.Position + forward)
	local scale = KaijuForm.Of(character).scale
	local hitboxSize = Config.Combat.BasicAttackHitboxSize
		* scale
		* (if finish then finish.Reach else 1)
	local hitboxCFrame = attackCFrame
		* CFrame.new(0, 0, -Config.Combat.BasicAttackForwardOffset * scale)
	local parts = workspace:GetPartBoundsInBox(hitboxCFrame, hitboxSize, overlapParams)
	-- The blow lands on whatever stands closest, not in engine order.
	local reach = {} :: { [BasePart]: number }
	for _, part in parts do
		reach[part] = (part:GetClosestPointOnSurface(rootPart.Position) - rootPart.Position).Magnitude
	end
	table.sort(parts, function(a, b)
		return reach[a] < reach[b]
	end)
	local seen = {} :: { [Model]: boolean }
	local seenVehicles = {} :: { [any]: boolean }
	local hitCount = 0
	-- Counted at the end: a gunship overhead does not save the building in front.
	local fliersHit = self:_hitFliers(
		AirReach.Box(hitboxCFrame, hitboxSize, Config.Combat.SmashAirReach * scale),
		Config.Combat.SmashFlierShare,
		seenVehicles
	)

	for _, part in parts do
		if
			self._modularDestructionService
			and CollectionService:HasTag(part, ModularDestructibleContract.ChunkTag)
		then
			if self._modularDestructionService:DamageChunk(part, forward, player) then
				hitCount += 1
			end
			continue
		end
		local vehicleId = findTargetId(part)
		if vehicleId and not seenVehicles[vehicleId] then
			seenVehicles[vehicleId] = true
			if
				self:_hitTouched(
					part,
					vehicleId,
					Config.Combat.BasicAttackHumanDamage * harder,
					Config.Combat.SmashFlierShare
				)
			then
				hitCount += 1
			end
			local vehicle = if finish then findVehicle(part) else nil
			if finish and vehicle then
				VehicleShove.Push(vehicle, forward, finish.Slide, finish.SlideSeconds)
			end
		end
		local structure = findDestructible(part)
		if structure and not seen[structure] then
			seen[structure] = true
			local smashMult = self:_structureMultiplier()
			if
				self._destructionService:Damage(
					player,
					structure,
					Config.Combat.BasicAttackDamage
						* harder
						* smashMult
						* KaijuRoster.Of(character).smash,
					{
						attackType = "Smash",
						position = hitboxCFrame.Position,
						isPlain = true,
					}
				)
			then
				hitCount += 1
				if hitCount >= Config.Combat.MaximumStructuresPerAttack then
					break
				end
			end
		end
	end
	hitCount += self:_damageHumansInBox(character, hitboxCFrame, hitboxSize, humanDamage, "Smash")
	hitCount += self:_damageTurretsInBox(
		character,
		hitboxCFrame,
		hitboxSize,
		Config.Combat.BasicAttackTurretDamage * (if finish then finish.TurretTimes else 1)
	)
	hitCount += fliersHit
	if self:_has(KaijuGrowth.Smash) then
		hitCount += self:_crack(
			player,
			character,
			hitboxCFrame.Position,
			forward,
			seen,
			seenVehicles
		)
	end
	local now = os.clock()
	if
		hitCount > 0
		and now - self._fireFistAt > TreasureRules.FireFistSeconds
		and TreasureRules.Has(character, "FireFists")
	then
		self._fireFistAt = now
		self:Blast(player, character, hitboxCFrame.Position)
	end
	return hitCount, hitboxCFrame.Position
end

-- Whether the beam is coming out. A blow already swinging as it was called for still
-- lands while it gathers.
function CombatService:_isBeaming(player: Player, now: number): boolean
	local session = self._beamSessions[player]
	return session ~= nil and now >= session.firesAt and now < session.endsAt
end

-- A fist that meets a torpedo sends it back where it came from.
function CombatService:_hitBack(rootPart: BasePart, forward: Vector3)
	if self._airstrikeService then
		self._airstrikeService:Swat(rootPart.Position, 0, forward)
	end
end

function CombatService:_performBasicAttack(
	player: Player,
	sequence: number,
	requestedDirection: any
)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before performing an attack")

	local now = os.clock()
	if self:_isBeaming(player, now) then
		self:_refuse(player, "basic", sequence, "busy")
		return
	end
	if not isReady(state.lastBasicAttack, Config.Combat.BasicAttackCooldownSeconds, now) then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "basic",
			sequence = sequence,
			hitCount = 0,
			reason = "cooldown",
		})
		return
	end

	if self._roundService:GetPhase() ~= "Active" then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "basic",
			sequence = sequence,
			hitCount = 0,
			reason = "round_inactive",
		})
		return
	end

	local character, rootPart = self:_getLivingCharacter(player)
	if not character or not rootPart then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "basic",
			sequence = sequence,
			hitCount = 0,
			reason = "invalid_character",
		})
		return
	end

	state.lastBasicAttack =
		nextUse(state.lastBasicAttack, Config.Combat.BasicAttackCooldownSeconds, now)

	local forward = levelAim(rootPart, requestedDirection)
	self:_hitBack(rootPart, forward)
	local chain, blow = BlowRules.Next(state.chain, now, BlowRules.ChainGrace)
	state.chain = chain
	local hitCount, struckAt = self:_landSmash(
		player,
		character,
		rootPart,
		forward,
		Config.Combat.BasicAttackHumanDamage,
		blow
	)
	self:_sendResult(player, {
		accepted = true,
		abilityId = "basic",
		sequence = sequence,
		hitCount = hitCount,
		effectOrigin = rootPart.Position,
		effectTarget = struckAt,
		weapon = blow,
	})
end

-- The end of a jump, with both fists. Its own device brought it down; that it was up there
-- at all is what the server has seen for itself.
function CombatService:_performSlam(player: Player, sequence: number)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before performing a slam")
	local slam, now = BlowRules.Slam, os.clock()
	local character, rootPart = self:_getLivingCharacter(player)
	local reason = nil :: string?
	if self:_isBeaming(player, now) or now < state.plantedUntil then
		reason = "busy"
	elseif not isReady(state.lastSlam, slam.CooldownSeconds, now) then
		reason = "cooldown"
	elseif self._roundService:GetPhase() ~= "Active" then
		reason = "round_inactive"
	elseif not character or not rootPart then
		reason = "invalid_character"
	elseif now - (self._airborneAt[character] or -math.huge) > slam.RememberSeconds then
		reason = "grounded"
	end
	if reason or not character or not rootPart then
		self:_refuse(player, "slam", sequence, reason or "invalid_character")
		return
	end
	state.lastSlam = nextUse(state.lastSlam, slam.CooldownSeconds, now)
	self._airborneAt[character] = nil
	local origin = rootPart.Position - Vector3.new(0, rootPart.Size.Y, 0)
	local hitCount = self:_landQuakeRing(
		player,
		character,
		origin,
		slam.Ring,
		slam.FlierShare,
		KaijuForm.Of(character).scale / KaijuForm.Stature,
		{}
	)
	self:_sendResult(player, {
		accepted = true,
		abilityId = "slam",
		sequence = sequence,
		hitCount = hitCount,
		effectOrigin = origin,
		effectTarget = origin,
	})
	self:_shove(character, "Slam", origin)
end

-- Launches a kaiju forward and breaks whatever it meets on the way.
function CombatService:_launchCharge(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	forward: Vector3,
	onImpact: (position: Vector3) -> ()
)
	-- All of that weight at once is more than a cable can hold.
	if self._moonService then
		self._moonService:Snap()
	end
	local scale = KaijuForm.Of(character).scale
	local hitboxSize = Config.Combat.ChargeImpactHitboxSize * scale
	local seconds = Config.Combat.ChargeDurationSeconds
	local blow, most = 1, Config.Combat.MaximumChargeStructures
	if self:_has(KaijuGrowth.Bulldozer) then
		seconds *= KaijuGrowth.Bulldoze.seconds
		blow, most = KaijuGrowth.Bulldoze.damage, KaijuGrowth.Bulldoze.structures
	end
	local chargeThreatId = publishThreat(
		"Charge",
		rootPart.Position,
		forward,
		hitboxSize.X * 0.5,
		Config.StarterKaiju.ChargeSpeed * seconds,
		seconds
	)
	rootPart.CFrame = CFrame.lookAt(rootPart.Position, rootPart.Position + forward)
	local attachment = Instance.new("Attachment")
	attachment.Name = "ChargeAttachment"
	attachment.Parent = rootPart

	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "ChargeVelocity"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.MaxForce = math.huge
	local speed = Config.StarterKaiju.ChargeSpeed * KaijuRoster.Of(character).chargeSpeed
	velocity.VectorVelocity =
		Vector3.new(forward.X * speed, Config.Combat.ChargeVerticalVelocity, forward.Z * speed)
	velocity.Parent = rootPart

	local overlapParams = OverlapParams.new()
	overlapParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	overlapParams.ExcludeInstances = { character }
	overlapParams.MaxParts = most * 2
	local seen = {} :: { [Model]: boolean }
	local seenVehicles = {} :: { [any]: boolean }
	local seenChunks = {} :: { [BasePart]: boolean }
	local seenTurrets = {} :: { [string]: boolean }
	local impactCount = 0
	task.spawn(function()
		local endsAt = os.clock() + seconds
		while os.clock() < endsAt and rootPart.Parent and self:_canAct(character) do
			local impactCFrame = rootPart.CFrame
				* CFrame.new(0, 0, -Config.Combat.ChargeImpactForwardOffset * scale)
			local parts = workspace:GetPartBoundsInBox(impactCFrame, hitboxSize, overlapParams)
			self:_damageHumansInBox(
				character,
				impactCFrame,
				hitboxSize,
				Config.Combat.ChargeHumanDamage,
				"Charge"
			)
			-- It goes through these, so they do not count towards what stops it.
			self:_hitFliers(
				AirReach.Box(impactCFrame, hitboxSize, Config.Combat.SmashAirReach * scale),
				Config.Combat.ChargeFlierShare,
				seenVehicles
			)
			for _, part in parts do
				if
					self._modularDestructionService
					and CollectionService:HasTag(part, ModularDestructibleContract.ChunkTag)
				then
					if not seenChunks[part] and impactCount < most then
						seenChunks[part] = true
						if self._modularDestructionService:DamageChunk(part, forward, player) then
							impactCount += 1
							onImpact(part.Position)
						end
					end
					continue
				end
				local vehicleId = findTargetId(part)
				if vehicleId and not seenVehicles[vehicleId] then
					seenVehicles[vehicleId] = true
					if
						self:_hitTouched(
							part,
							vehicleId,
							Config.Combat.ChargeHumanDamage,
							Config.Combat.ChargeFlierShare
						)
					then
						impactCount += 1
					end
				end
				local structure = findDestructible(part)
				if structure and not seen[structure] then
					seen[structure] = true
					if
						self._destructionService:Damage(
							player,
							structure,
							Config.Combat.ChargeImpactDamage * blow * self:_structureMultiplier(),
							{
								attackType = "Charge",
								position = impactCFrame.Position,
							}
						)
					then
						impactCount += 1
						onImpact(part.Position)
						if impactCount >= most then
							break
						end
					end
				end
			end
			impactCount += self:_damageTurretsInBox(
				character,
				impactCFrame,
				hitboxSize,
				Config.Combat.ChargeTurretDamage * blow,
				seenTurrets
			)
			if impactCount >= most then
				break
			end
			RunService.Heartbeat:Wait()
		end
	end)

	task.delay(seconds, function()
		clearThreat(chargeThreatId)
		velocity:Destroy()
		attachment:Destroy()
	end)
end

function CombatService:_performCharge(player: Player, sequence: number, requestedDirection: any)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before performing a charge")

	local now = os.clock()
	if self:_isBeaming(player, now) then
		self:_refuse(player, "charge", sequence, "busy")
		return
	end
	if
		not isReady(state.lastCharge, Config.Combat.ChargeCooldownSeconds, now)
		or now < state.plantedUntil
	then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "charge",
			sequence = sequence,
			hitCount = 0,
			reason = "cooldown",
		})
		return
	end

	if self._roundService:GetPhase() ~= "Active" then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "charge",
			sequence = sequence,
			hitCount = 0,
			reason = "round_inactive",
		})
		return
	end

	local character, rootPart = self:_getLivingCharacter(player)
	if not character or not rootPart then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "charge",
			sequence = sequence,
			hitCount = 0,
			reason = "invalid_character",
		})
		return
	end

	state.lastCharge = nextUse(state.lastCharge, Config.Combat.ChargeCooldownSeconds, now)
	local forward = levelAim(rootPart, requestedDirection)
	self:_launchCharge(player, character, rootPart, forward, function(position)
		self:_sendResult(player, {
			accepted = true,
			abilityId = "chargeImpact",
			sequence = sequence,
			hitCount = 1,
			effectTarget = position,
		})
	end)
	self:_sendResult(
		player,
		{ accepted = true, abilityId = "charge", sequence = sequence, hitCount = 0 }
	)
end

-- One beam sample along `aimDirection`. Returns hits, the mouth it left and the
-- point it reached.
function CombatService:_castBeam(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	aimDirection: Vector3
): (number, Vector3, Vector3)
	local combat = Config.Combat
	local origin = BeamAim.Mouth(character) or BeamAim.Throat(character, rootPart)
	local power = self:_specialMultiplier()
	local splash = combat.BeamSplashRadius * power
	local range = combat.BeamRange * power
	-- The attack query cannot see terrain, so hills are found separately.
	local landParams = RaycastParams.new()
	landParams.FilterType = Enum.RaycastFilterType.Include
	landParams.FilterDescendantsInstances = { workspace.Terrain }
	landParams.IgnoreWater = true
	local land = workspace:Raycast(origin, aimDirection * range, landParams)
	local reach = if land then land.Distance else range
	local solidParams = RaycastParams.new()
	solidParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	solidParams.FilterType = Enum.RaycastFilterType.Exclude
	solidParams.FilterDescendantsInstances = { character }
	solidParams.IgnoreWater = true
	-- A thin ray first, so the beam lands exactly under the sights. A fatter one
	-- then forgives a near miss.
	local solid = workspace:Raycast(origin, aimDirection * reach, solidParams)
		or workspace:Spherecast(origin, combat.BeamCastRadius, aimDirection * reach, solidParams)
	if solid then
		reach = math.min(reach, solid.Distance)
	end
	local target = origin + aimDirection * reach
	local hitCount = 0
	local function count(did: boolean?)
		if did then
			hitCount += 1
		end
	end

	if solid then
		target = solid.Position
		if
			self._modularDestructionService
			and CollectionService:HasTag(solid.Instance, ModularDestructibleContract.ChunkTag)
		then
			count(self._modularDestructionService:DamageChunk(solid.Instance, aimDirection, player))
		end
		local struck = findDestructible(solid.Instance)
		if struck then
			count(self._destructionService:Damage(player, struck, combat.BeamDamage * power, {
				attackType = "Beam",
				position = solid.Position,
				normal = solid.Normal,
			}))
		end
		-- Whatever stands next to it is caught in the blast.
		local nearParams = OverlapParams.new()
		nearParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
		nearParams.ExcludeInstances = { character }
		nearParams.MaxParts = 24
		local seen = {} :: { [Model]: boolean }
		if struck then
			seen[struck] = true
		end
		local scorched = 0
		for _, part in workspace:GetPartBoundsInRadius(target, splash, nearParams) do
			local structure = findDestructible(part)
			if structure and not seen[structure] and scorched < combat.BeamSplashStructures then
				seen[structure] = true
				scorched += 1
				count(
					self._destructionService:Damage(
						player,
						structure,
						combat.BeamDamage * power * combat.BeamSplashShare,
						{ attackType = "Beam", position = part.Position }
					)
				)
			end
		end
	end

	-- Units, guns and people: anything along the beam up to where it stopped, and
	-- anything close to where it landed.
	local function touches(position: Vector3, extra: number): boolean
		local offset = position - origin
		local along = offset:Dot(aimDirection)
		if (position - target).Magnitude <= splash then
			return true
		end
		return along > 0
			and along <= reach + 4
			and (offset - aimDirection * along).Magnitude <= combat.BeamUnitCastRadius + extra
	end
	local vehicleDamage = combat.BeamVehicleDamage * power * self:_vehicleMultiplier()
	for _, tag in { VehicleContract.Tag, EnemyContract.Tag } do
		for _, model in CollectionService:GetTagged(tag) do
			local body = if model:IsA("Model") then model.PrimaryPart else nil
			if not body then
				continue
			end
			if isFlier(model) then
				-- As big as it looks: the beam has only to clip it.
				if touches(body.Position, 9) then
					count(self:_hitVehicle(model, vehicleDamage, combat.FlierBeamRestSeconds))
				end
			elseif touches(body.Position, 2) then
				local id = findTargetId(body)
				count(id ~= nil and self._enemyService:Damage(id, vehicleDamage))
			end
		end
	end
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		if turret:IsA("Model") and turret:IsDescendantOf(workspace) then
			local id = turret:GetAttribute(TurretContract.Attribute.Id)
			if type(id) == "string" and touches(turret:GetPivot().Position, 3) then
				count(self._turretService:Damage(id, combat.BeamTurretDamage * power))
			end
		end
	end
	for _, other in Players:GetPlayers() do
		local body, root, humanoid = self:_getLivingCharacterForRole(other, PlayerRole.Human)
		if body and root and humanoid and touches(root.Position, -2) then
			-- Straight along the beam, wherever in it they were standing.
			local from = root.Position - aimDirection * 10
			Launch.Strike(body, humanoid, combat.BeamHumanDamage, from, "Beam", aimDirection)
			hitCount += 1
		end
	end
	return hitCount, origin, target
end

function CombatService:_refuse(player: Player, abilityId: string, sequence: number, reason: string?)
	self:_sendResult(player, {
		accepted = false,
		abilityId = abilityId,
		sequence = sequence,
		hitCount = 0,
		reason = reason,
	})
end

function CombatService:_performBeam(
	player: Player,
	sequence: number,
	requestedPoint: any,
	requestedLocks: any
)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before performing a beam")
	local combat = Config.Combat
	local now = os.clock()
	local character, rootPart = self:_getLivingCharacter(player)
	local reason = nil :: string?
	if not isReady(state.lastBeam, inStand(combat.BeamCooldownSeconds), now) then
		reason = "cooldown"
	elseif self._roundService:GetPhase() ~= "Active" then
		reason = "round_inactive"
	elseif not character or not rootPart then
		reason = "invalid_character"
	elseif KaijuRoster.Of(character).special ~= "Beam" then
		reason = "wrong_kaiju"
	end
	if reason or not character or not rootPart then
		self:_refuse(player, "beam", sequence, reason)
		return
	end

	state.lastBeam = nextUse(state.lastBeam, inStand(combat.BeamCooldownSeconds), now)
	local mouth = BeamAim.Mouth(character) or rootPart.Position
	local forward = rootPart.CFrame.LookVector
	local aimPoint = validAimPoint(rootPart, requestedPoint) or mouth + forward * 200
	local offset = aimPoint - mouth
	local session: BeamSession = {
		sequence = sequence,
		aimPoint = aimPoint,
		direction = BeamAim.Within(
			rootPart.CFrame,
			if offset.Magnitude > 1 then offset.Unit else forward
		),
		firesAt = now + combat.BeamWindupSeconds,
		endsAt = now + combat.BeamWindupSeconds + combat.BeamDurationSeconds,
		locks = self:_checkLocks(character, rootPart, aimPoint, requestedLocks, "Beam"),
	}
	local overbeam = self._hasEvolution and self._hasEvolution("siege_overbeam")
	local threatId = publishThreat(
		"Beam",
		mouth,
		session.direction,
		combat.BeamUnitCastRadius,
		combat.BeamRange * (if overbeam then combat.OverbeamRangeScale else 1),
		combat.BeamWindupSeconds + combat.BeamDurationSeconds
	)
	self._beamSessions[player] = session
	self:_sendResult(player, {
		accepted = true,
		abilityId = "beamStart",
		sequence = sequence,
		hitCount = 0,
		effectSeconds = combat.BeamWindupSeconds,
	})

	task.spawn(function()
		local sampledAt = -math.huge
		while self._beamSessions[player] == session and os.clock() < session.endsAt do
			local dt = RunService.Heartbeat:Wait()
			local body, root = self:_getLivingCharacter(player)
			if self._roundService:GetPhase() ~= "Active" or not body or not root then
				break
			end
			local from = BeamAim.Mouth(body) or root.Position
			local lock = session.locks[1]
			local isLocked = lock ~= nil and LockTarget.IsFair(lock)
			local wanted = (if isLocked then lock:GetPivot().Position else session.aimPoint) - from
			local direction = BeamAim.Within(
				root.CFrame,
				if wanted.Magnitude > 1 then wanted.Unit else session.direction
			)
			local clock = os.clock()
			if clock < session.firesAt then
				-- Nothing is coming out yet, so it can still be pointed anywhere.
				session.direction = direction
				continue
			end
			session.direction = BeamAim.Swing(
				session.direction,
				direction,
				dt,
				if isLocked then LockTarget.BeamChase(lock) else nil
			)
			updateThreatAim(threatId, from, session.direction)
			if clock - sampledAt >= combat.BeamSampleIntervalSeconds then
				sampledAt = clock
				local hitCount, origin, target =
					self:_castBeam(player, body, root, session.direction)
				self:_sendResult(player, {
					accepted = true,
					abilityId = "beamTick",
					sequence = sequence,
					hitCount = hitCount,
					effectOrigin = origin,
					effectTarget = target,
				})
			end
		end
		clearThreat(threatId)
		if self._beamSessions[player] == session then
			self._beamSessions[player] = nil
			self:_sendResult(player, {
				accepted = true,
				abilityId = "beamEnd",
				sequence = sequence,
				hitCount = 0,
			})
		end
	end)
end

function CombatService:_updateBeamAim(
	player: Player,
	sequence: number,
	requestedPoint: any,
	requestedLocks: any
)
	local session = self._beamSessions[player]
	local character, rootPart = self:_getLivingCharacter(player)
	if session and character and rootPart and session.sequence == sequence then
		session.aimPoint = validAimPoint(rootPart, requestedPoint) or session.aimPoint
		local volley = VolleyRules.Of(KaijuRoster.Of(character).special)
		session.locks = self:_checkLocks(
			character,
			rootPart,
			session.aimPoint,
			requestedLocks,
			if volley then volley.weapon else "Beam"
		)
	end
end

-- One blow to everything round a point: missiles, buildings, guns, units and
-- anybody on foot, who is thrown away from the middle.
function CombatService:_landBlast(
	player: Player?,
	character: Model,
	center: Vector3,
	blast: Blast
): number
	local hitCount = self._turretService:SwatMissiles(center, blast.radius)
	local struck = {} :: { [any]: boolean }
	hitCount += self:_hitFliers(blast.reachesFliers, blast.flierShare, struck, blast.stunSeconds)
	local overlapParams = OverlapParams.new()
	overlapParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	overlapParams.ExcludeInstances = { character }
	local seen = {} :: { [Model]: boolean }
	local shaken = 0
	for _, part in workspace:GetPartBoundsInRadius(center, blast.radius * 0.6, overlapParams) do
		local structure = findDestructible(part)
		if structure and not seen[structure] and shaken < blast.structures then
			seen[structure] = true
			shaken += 1
			if
				self._destructionService:Damage(player, structure, blast.damage, {
					attackType = "Smash",
					position = part.Position,
				})
			then
				hitCount += 1
			end
		end
	end
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		if turret:IsA("Model") and blast.reaches(turret:GetPivot().Position) then
			local id = turret:GetAttribute(TurretContract.Attribute.Id)
			if type(id) == "string" and self._turretService:Damage(id, blast.turretDamage) then
				self._turretService:Stun(id, blast.stunSeconds)
				hitCount += 1
			end
		end
	end
	for _, target in self._enemyService:GetTargets() do
		if
			target.team == PlayerRole.Human
			and target.rootPart
			and not struck[target.id]
			and blast.reaches(target.rootPart.Position)
		then
			if
				self._enemyService:Damage(
					target.id,
					blast.vehicleDamage * self:_vehicleMultiplier()
				)
			then
				self._enemyService:Stun(target.id, blast.stunSeconds)
				hitCount += 1
			end
		end
	end
	for _, other in Players:GetPlayers() do
		local body, root, humanoid = self:_getLivingCharacterForRole(other, PlayerRole.Human)
		if
			body
			and root
			and humanoid
			-- What throws off whoever is on its back is ClimbService, and once is enough.
			and not ClimbRules.IsOn(body)
			and blast.reaches(root.Position)
		then
			Launch.Strike(body, humanoid, blast.humanDamage, center, blast.launch)
			hitCount += 1
		end
	end
	return hitCount
end

-- The wave of air that goes out after every big area attack, whichever kaiju made it. It
-- hardly hurts, and it clears the street: commanders are flung, vehicles slide away, and
-- shells on their way in go off in the air (ShoveRules).
-- With `isByItself` nobody has done anything: it makes room round the kaiju, and neither throws
-- off whoever hangs on to it nor sends a strike back, which its player would be paid for.
function CombatService:_shove(
	character: Model,
	power: string,
	center: Vector3,
	isByItself: boolean?
)
	-- The whirlpool is out in front somewhere. The rest come from under its feet.
	if power ~= "Whirlpool" and not isByItself then
		self:_shakes(character)
	end
	if not isByItself then
		self:_swat(center, ShoveRules.Radius(power))
	end
	self:_shakesGround(center, ShoveRules.Radius(power) * MineRules.ShakeShare)
	self:PushAway(center, power, false)
	self:_tell(Players:GetPlayerFromCharacter(character), {
		abilityId = "shove",
		hitCount = 0,
		effectOrigin = center,
		weapon = power,
	})
end

-- What is on its way in goes off in the air: missiles, and what a strike has let go.
function CombatService:_swat(center: Vector3, radius: number)
	self._turretService:SwatMissiles(center, radius)
	if self._airstrikeService then
		self._airstrikeService:Swat(center, radius)
	end
end

-- Moves everything that is not bolted down. `isOwn` is one of the commanders' own torpedoes,
-- which nobody has to thank the kaiju for.
function CombatService:PushAway(center: Vector3, power: string, isOwn: boolean)
	for _, target in self._enemyService:GetTargets() do
		local model = target.character
		if
			target.team ~= PlayerRole.Human
			or not model
			or not CollectionService:HasTag(model, VehicleContract.Tag)
			-- The one in its own fist stays there, and one in the air is on its way already.
			or GrabTarget.IsTaken(model)
		then
			continue
		end
		local at = model:GetPivot().Position
		local strength = ShoveRules.Strength(power, center, at)
		if strength then
			self._enemyService:Stun(target.id, ShoveRules.Stun(power))
			if slides(model) then
				VehicleShove.Push(
					model,
					ShoveRules.Way(center, at),
					ShoveRules.Slide * strength,
					ShoveRules.SlideSeconds
				)
			end
		end
	end
	for _, other in Players:GetPlayers() do
		local body, root, humanoid = self:_getLivingCharacterForRole(other, PlayerRole.Human)
		if
			body
			and root
			and humanoid
			and not ClimbRules.IsOn(body)
			and ShoveRules.Strength(power, center, root.Position)
			-- The blow itself has thrown them already.
			and not body:GetAttribute(LaunchRules.TumbleAttribute)
		then
			Launch.Strike(
				body,
				humanoid,
				-- It never finishes anybody: that is for the blow to do.
				math.min(
					if isOwn then ShoveRules.OwnDamage else ShoveRules.Damage,
					math.max(0, humanoid.Health - 1)
				),
				center,
				"Shove",
				nil,
				isOwn
			)
		end
	end
end

-- The thunderclap: hardly any damage, but every gun and unit near it stops dead
-- for a few seconds and anybody on foot is thrown back.
function CombatService:_landClap(player: Player?, character: Model, rootPart: BasePart): number
	local combat = Config.Combat
	local center = rootPart.Position
	return self:_landBlast(player, character, center, {
		radius = combat.ClapRadius,
		reaches = function(position)
			return (position - center).Magnitude <= combat.ClapRadius
		end,
		reachesFliers = AirReach.Ring(center, combat.ClapRadius, combat.ClapAirReach),
		flierShare = combat.ClapFlierShare,
		damage = combat.ClapDamage,
		structures = combat.ClapStructures,
		turretDamage = combat.ClapTurretDamage,
		vehicleDamage = combat.ClapVehicleDamage,
		humanDamage = combat.ClapHumanDamage,
		stunSeconds = combat.ClapStunSeconds,
		launch = "Clap",
	})
end

-- Maelgrim's whirlpool from wind-up to burst. While it turns it holds units where
-- they are and swallows missiles; commanders on foot are dragged by their own
-- device (WhirlpoolVisual), and what the burst does to them is decided here.
function CombatService:_launchWhirlpool(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	aimPoint: Vector3,
	announce: (result: any) -> ()
)
	local combat = Config.Combat
	local center = Whirlpool.Center(rootPart.Position, aimPoint)
	local overIt = AirReach.Ring(center, combat.WhirlpoolBurstRadius, combat.WhirlpoolAirReach)
	local threatId = publishThreat(
		"Quake",
		center,
		rootPart.CFrame.LookVector,
		combat.WhirlpoolRadius,
		combat.WhirlpoolRadius,
		combat.WhirlpoolWindupSeconds + combat.WhirlpoolSeconds
	)
	announce({
		abilityId = "whirlpool",
		hitCount = 0,
		effectOrigin = rootPart.Position,
		effectTarget = center,
	})
	task.delay(combat.WhirlpoolWindupSeconds, function()
		local burstsAt = os.clock() + combat.WhirlpoolSeconds
		while os.clock() < burstsAt and self:_canAct(character) do
			self:_swat(center, combat.WhirlpoolRadius)
			for _, target in self._enemyService:GetTargets() do
				if
					target.team == PlayerRole.Human
					and target.rootPart
					and (
						Whirlpool.Reaches(
							center,
							target.rootPart.Position,
							combat.WhirlpoolBurstRadius
						) or (isFlyingTarget(target) and overIt(target.rootPart.Position))
					)
				then
					self._enemyService:Stun(target.id, HOLD_TICK * 2)
				end
			end
			task.wait(HOLD_TICK)
		end
		clearThreat(threatId)
		if not self:_canAct(character) then
			return
		end
		local power = self:_specialMultiplier()
		local hitCount = self:_landBlast(player, character, center, {
			radius = combat.WhirlpoolBurstRadius,
			reaches = function(position)
				return Whirlpool.Reaches(center, position, combat.WhirlpoolBurstRadius)
			end,
			reachesFliers = overIt,
			flierShare = combat.WhirlpoolFlierShare,
			damage = combat.WhirlpoolDamage * power * self:_structureMultiplier(),
			structures = combat.WhirlpoolStructures,
			turretDamage = combat.WhirlpoolTurretDamage * power,
			vehicleDamage = combat.WhirlpoolVehicleDamage * power,
			humanDamage = combat.WhirlpoolHumanDamage,
			stunSeconds = combat.WhirlpoolStunSeconds,
			launch = "Whirlpool",
		})
		self:_shove(character, "Whirlpool", center)
		announce({ abilityId = "whirlpoolHit", hitCount = hitCount, effectOrigin = center })
	end)
end

-- Perigon's lift from wind-up to slam. Nothing really leaves the ground: the devices
-- draw it (LiftVisual), and here whatever would be hanging in the air is held.
function CombatService:_launchLift(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	announce: (result: any) -> ()
)
	local combat = Config.Combat
	local center = rootPart.Position
	local overIt = AirReach.Ring(center, combat.LiftRadius, combat.LiftAirReach)
	local function reaches(position: Vector3): boolean
		return (position - center).Magnitude <= combat.LiftRadius
	end
	local threatId = publishThreat(
		"Quake",
		center,
		rootPart.CFrame.LookVector,
		combat.LiftRadius,
		combat.LiftRadius,
		combat.LiftWindupSeconds + combat.LiftSeconds
	)
	announce({ abilityId = "lift", hitCount = 0, effectOrigin = center, effectTarget = center })
	task.delay(combat.LiftWindupSeconds, function()
		local dropsAt = os.clock() + combat.LiftSeconds
		while os.clock() < dropsAt and self:_canAct(character) do
			self:_swat(center, combat.LiftRadius)
			for _, target in self._enemyService:GetTargets() do
				if
					target.team == PlayerRole.Human
					and target.rootPart
					and (
						reaches(target.rootPart.Position)
						or (isFlyingTarget(target) and overIt(target.rootPart.Position))
					)
				then
					self._enemyService:Stun(target.id, HOLD_TICK * 2)
				end
			end
			task.wait(math.min(HOLD_TICK, math.max(0, dropsAt - os.clock())))
		end
		clearThreat(threatId)
		if not self:_canAct(character) then
			return
		end
		local power = self:_specialMultiplier()
		local hitCount = self:_landBlast(player, character, center, {
			radius = combat.LiftRadius,
			reaches = reaches,
			reachesFliers = overIt,
			flierShare = combat.LiftFlierShare,
			damage = combat.LiftDamage * power * self:_structureMultiplier(),
			structures = combat.LiftStructures,
			turretDamage = combat.LiftTurretDamage * power,
			vehicleDamage = combat.LiftVehicleDamage * power,
			humanDamage = combat.LiftHumanDamage,
			stunSeconds = combat.LiftStunSeconds,
			launch = "Lift",
		})
		self:_shove(character, "Lift", center)
		announce({ abilityId = "liftHit", hitCount = hitCount, effectOrigin = center })
	end)
end

-- Where a rock or a car thrown at `aimPoint` would come down, worked out before it
-- leaves so every client can draw the very same throw.
local function planThrow(
	character: Model,
	origin: Vector3,
	aimPoint: Vector3,
	speed: number,
	range: number,
	-- Bursts there in the air instead of flying on to whatever is behind.
	burstsAtAim: boolean,
	-- What is being thrown, if it is there to be hit.
	thrown: Model?,
	-- Something that is not a rock or a car: how hard it falls, how long it flies on.
	gravity: number?,
	overrun: number?
): Throw
	local combat = Config.Combat
	local offset = aimPoint - origin
	if offset.Magnitude > range then
		offset = offset.Unit * range
	end
	local flight = math.clamp(offset.Magnitude / speed, LEAST_FLIGHT, 3)
	local fall = Vector3.new(0, -(gravity or combat.BoulderGravity), 0)
	local velocity = offset / flight - fall * flight * 0.5
	local params = RaycastParams.new()
	params.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character, thrown :: any }
	local landParams = RaycastParams.new()
	landParams.FilterType = Enum.RaycastFilterType.Include
	landParams.FilterDescendantsInstances = { workspace.Terrain }
	landParams.IgnoreWater = false
	local from = origin
	local step = 0.05
	local elapsed = 0
	while elapsed < (if burstsAtAim then flight else flight + (overrun or 2)) do
		elapsed += step
		local to = origin + velocity * elapsed + fall * elapsed * elapsed * 0.5
		local hit = workspace:Raycast(from, to - from, params)
			or workspace:Raycast(from, to - from, landParams)
		if hit then
			local share = hit.Distance / math.max(0.01, (to - from).Magnitude)
			return {
				origin = origin,
				velocity = velocity,
				target = hit.Position,
				seconds = elapsed - step + step * share,
			}
		end
		from = to
	end
	return { origin = origin, velocity = velocity, target = from, seconds = elapsed }
end

-- The same at something the sights have hold of: ahead of it, by as far as it will have
-- gone, and after it if it turns (LockRules.Follow).
function CombatService:_planLocked(
	character: Model,
	origin: Vector3,
	lock: Model,
	speed: number,
	range: number,
	thrown: Model?,
	gravity: number?,
	weapon: LockRules.Weapon?
): Throw
	local motion = self._motions[lock]
	local lead = if motion then motion.velocity else Vector3.zero
	local at = lock:GetPivot().Position
	local ahead = at
	for _ = 1, 3 do
		ahead = at + lead * math.clamp((ahead - origin).Magnitude / speed, LEAST_FLIGHT, 3)
	end
	local throw = planThrow(character, origin, ahead, speed, range, true, thrown, gravity)
	-- Short of that, something stood in the way.
	if throw.seconds >= math.clamp((ahead - origin).Magnitude / speed, LEAST_FLIGHT, 3) - 0.01 then
		throw.lock, throw.lead = lock, lead
		throw.bend = LockRules.Weapons[weapon or "Throw"].bend
	end
	return throw
end

-- Where it comes down in the end.
local function landingOf(throw: Throw): Vector3
	local lock, lead = throw.lock, throw.lead
	if lock and lead and LockTarget.IsFair(lock) then
		return throw.target
			+ LockRules.Follow(
				throw.target,
				lead,
				lock:GetPivot().Position,
				0,
				1,
				throw.bend or LockRules.Weapons.Throw.bend
			)
	end
	return throw.target
end

function CombatService:_landThrow(
	player: Player?,
	character: Model,
	position: Vector3,
	load: Load,
	-- What it goes down as, if this is the end of the last city (FinishRules).
	by: string?
): number
	local hitCount = 0
	-- Heard where it lands, so a car thrown over the rooftops sends them the wrong way.
	self:_noise(position, Config.Perception.HearHit + load.splash * 3)
	self:_shakesGround(position, load.splash + MineRules.ThrowSlack)
	local overlapParams = OverlapParams.new()
	overlapParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	overlapParams.ExcludeInstances = { character }
	local seen = {} :: { [Model]: boolean }
	local broken, chunks = 0, 0
	local power = self:_specialMultiplier()
	local damage = load.damage * power * self:_structureMultiplier()
	for _, part in workspace:GetPartBoundsInRadius(position, load.splash, overlapParams) do
		if CollectionService:HasTag(part, ModularDestructibleContract.ChunkTag) then
			if self._modularDestructionService and chunks < 3 then
				chunks += 1
				local push = part.Position - position
				if
					self._modularDestructionService:DamageChunk(
						part,
						if push.Magnitude > 0.1 then push.Unit else Vector3.yAxis,
						player
					)
				then
					hitCount += 1
				end
			end
			continue
		end
		local structure = findDestructible(part)
		if structure and not seen[structure] and broken < load.structures then
			seen[structure] = true
			broken += 1
			if
				self._destructionService:Damage(player, structure, damage, {
					attackType = "Smash",
					position = position,
					by = if self._isNobodys then "Rock" else by,
					isWaste = load.isWaste,
					-- What one falling house sets off falls where it stands.
					fallsStraight = load.isWaste,
				})
			then
				hitCount += 1
			end
		end
	end
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		if
			turret:IsA("Model")
			and (turret:GetPivot().Position - position).Magnitude <= load.splash
		then
			local id = turret:GetAttribute(TurretContract.Attribute.Id)
			if
				type(id) == "string"
				and self._turretService:Damage(id, load.turretDamage * power)
			then
				hitCount += 1
			end
		end
	end
	for _, target in self._enemyService:GetTargets() do
		if
			target.team ~= PlayerRole.Kaiju
			and target.rootPart
			and (target.rootPart.Position - position).Magnitude <= load.splash
		then
			local amount = load.vehicleDamage * power * self:_vehicleMultiplier()
			local model = target.rootPart:FindFirstAncestorOfClass("Model")
			local hit = if model and isFlier(model)
				then self:_hitVehicle(model, amount, 0)
				else self._enemyService:Damage(target.id, amount)
			if hit then
				hitCount += 1
			end
		end
	end
	for _, other in Players:GetPlayers() do
		local body, root, humanoid = self:_getLivingCharacterForRole(other, PlayerRole.Human)
		if
			body
			and root
			and humanoid
			and not ClimbRules.IsOn(body)
			and (root.Position - position).Magnitude <= load.splash
		then
			Launch.Strike(
				body,
				humanoid,
				load.humanDamage,
				position,
				"Boulder",
				nil,
				self._isNobodys
			)
			hitCount += 1
		end
	end
	return hitCount
end

-- Brontide's second special from wind-up to blow. `announce` tells everyone.
function CombatService:_launchClap(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	announce: (result: any) -> ()
)
	local combat = Config.Combat
	local threatId = publishThreat(
		"Quake",
		rootPart.Position,
		rootPart.CFrame.LookVector,
		combat.ClapRadius,
		combat.ClapRadius,
		combat.ClapWindupSeconds
	)
	announce({ abilityId = "clap", hitCount = 0, effectOrigin = rootPart.Position })
	task.delay(combat.ClapWindupSeconds, function()
		clearThreat(threatId)
		if self:_canAct(character) then
			local hitCount = self:_landClap(player, character, rootPart)
			self:_shove(character, "Clap", rootPart.Position)
			announce({ abilityId = "clapHit", hitCount = hitCount })
		end
	end)
end

function CombatService:_shots(volley: VolleyRules.Volley): number
	return VolleyRules.Count(
		volley,
		self._hasEvolution ~= nil and self._hasEvolution(KaijuGrowth.Power) == true
	)
end

-- The gunship nearest the line from the hands through the sights, if any is close
-- enough to it to be what is being aimed at.
function CombatService:_flierAimedAt(
	origin: Vector3,
	aim: Vector3,
	range: number,
	except: Model?
): Model?
	local line = aim - origin
	if line.Magnitude < 1 then
		return nil
	end
	local direction = line.Unit
	local found, best = nil :: Model?, FLIER_AIM_RADIANS
	for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
		if
			model:IsA("Model")
			and model ~= except
			and isFlier(model)
			and model:IsDescendantOf(workspace)
		then
			local offset = model:GetPivot().Position - origin
			if offset.Magnitude > 1 and offset.Magnitude < range then
				local off = math.acos(math.clamp(offset.Unit:Dot(direction), -1, 1))
				if off < best then
					found, best = model, off
				end
			end
		end
	end
	return found
end

-- Tecton's rocks or Perigon's stars, one after another (VolleyRules). `getAim` is asked
-- for each of them, so they can be walked along a street like the beam.
function CombatService:_launchBarrage(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	volley: VolleyRules.Volley,
	shots: number,
	getAim: () -> Vector3?,
	announce: (result: any) -> (),
	-- What a player's sights have hold of. The computer throws at what it looks at.
	getLocks: (() -> { Model })?
)
	local range = volley.range * (if self:_has(KaijuGrowth.Power) then POWER_TIMES else 1)
	local first = getAim() or rootPart.Position + rootPart.CFrame.LookVector * 160
	local toward = first - rootPart.Position
	local threatId = publishThreat(
		"Beam",
		rootPart.Position,
		if toward.Magnitude > 1 then toward.Unit else rootPart.CFrame.LookVector,
		volley.load.splash,
		range,
		VolleyRules.Seconds(volley, shots)
	)
	announce({
		abilityId = "barrageLift",
		hitCount = 0,
		effectOrigin = rootPart.Position,
		effectSeconds = shots,
		weapon = volley.weapon,
	})
	task.delay(volley.windup, function()
		local random = Random.new()
		-- Where the gunship being thrown at was, to throw ahead of it.
		local flier, flierAt, flierSeenAt = nil :: Model?, Vector3.zero, 0
		local shares = {} :: { [Model]: number }
		for index = 1, shots do
			local aim = getAim()
			if not aim or not self:_canAct(character) then
				break
			end
			local scale = KaijuForm.Of(character).scale
			local hand = (rootPart.CFrame * CFrame.new(VolleyRules.From(volley, index) * scale)).Position
			local throw: Throw
			local lock = if getLocks then LockRules.Next(getLocks(), shares) else nil
			if lock then
				shares[lock] = (shares[lock] or 0) + 1
				throw = self:_planLocked(
					character,
					hand,
					lock,
					volley.speed,
					range * 1.1,
					nil,
					volley.gravity,
					volley.weapon
				)
			else
				local spread = if index == 1 then 0 else volley.spread
				local scattered = aim
					+ Vector3.new(
						random:NextNumber(-spread, spread),
						random:NextNumber(-spread, spread) * 0.5,
						random:NextNumber(-spread, spread)
					)
				local hands = rootPart.Position + Vector3.new(0, 34 * scale, 0)
				local aimed = self:_flierAimedAt(hands, aim, range)
				if aimed then
					local now = os.clock()
					local at = aimed:GetPivot().Position
					local speed = if aimed == flier and now > flierSeenAt
						then (at - flierAt) / (now - flierSeenAt)
						else Vector3.zero
					flier, flierAt, flierSeenAt = aimed, at, now
					local ahead = math.max(LEAST_FLIGHT, (at - hands).Magnitude / volley.speed)
					scattered = at + speed * ahead
				end
				throw = planThrow(
					character,
					hand,
					scattered,
					volley.speed,
					range,
					aimed ~= nil,
					nil,
					volley.gravity,
					volley.overrun
				)
			end
			announce({
				abilityId = "boulder",
				hitCount = 0,
				effectOrigin = throw.origin,
				effectTarget = throw.target,
				effectVelocity = throw.velocity,
				effectSeconds = throw.seconds,
				effectLock = throw.lock,
				effectLead = throw.lead,
				weapon = volley.weapon,
			})
			task.delay(throw.seconds, function()
				-- A rock already in the air lands even if its thrower has fallen.
				if self._roundService:GetPhase() == "Active" then
					local hitCount =
						self:_landThrow(player, character, landingOf(throw), volley.load)
					announce({ abilityId = "boulderHit", hitCount = hitCount })
				end
			end)
			task.wait(volley.interval)
		end
		clearThreat(threatId)
		announce({ abilityId = "barrageEnd", hitCount = 0 })
	end)
end

function CombatService:_performBarrage(
	player: Player,
	sequence: number,
	requestedPoint: any,
	requestedLocks: any
)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before throwing rocks")
	local now = os.clock()
	local character, rootPart = self:_getLivingCharacter(player)
	local volley = if character then VolleyRules.Of(KaijuRoster.Of(character).special) else nil
	local reason = nil :: string?
	if
		(volley and not isReady(state.lastBeam, inStand(volley.cooldown), now))
		or now < state.plantedUntil
	then
		reason = "cooldown"
	elseif self._roundService:GetPhase() ~= "Active" then
		reason = "round_inactive"
	elseif not character or not rootPart then
		reason = "invalid_character"
	elseif not volley then
		reason = "wrong_kaiju"
	end
	if reason or not character or not rootPart or not volley then
		self:_refuse(player, "barrage", sequence, reason)
		return
	end
	state.lastBeam = nextUse(state.lastBeam, inStand(volley.cooldown), now)
	state.plantedUntil = now + volley.windup - 0.15
	local shots = self:_shots(volley)
	-- The same kind of session as the beam: it says where the sights are, and that
	-- the arms are busy.
	local aimPoint = validAimPoint(rootPart, requestedPoint)
		or rootPart.Position + rootPart.CFrame.LookVector * 160
	local session: BeamSession = {
		sequence = sequence,
		aimPoint = aimPoint,
		direction = rootPart.CFrame.LookVector,
		firesAt = now + volley.windup,
		endsAt = now + VolleyRules.Seconds(volley, shots),
		locks = self:_checkLocks(character, rootPart, aimPoint, requestedLocks, volley.weapon),
	}
	self._beamSessions[player] = session
	self:_launchBarrage(player, character, rootPart, volley, shots, function(): Vector3?
		return if self._beamSessions[player] == session then session.aimPoint else nil
	end, function(result)
		result.accepted = true
		result.sequence = sequence
		if result.abilityId == "barrageEnd" and self._beamSessions[player] == session then
			self._beamSessions[player] = nil
		end
		self:_sendResult(player, result)
	end, function(): { Model }
		local fair = {} :: { Model }
		for _, lock in session.locks do
			if LockTarget.IsFair(lock) then
				table.insert(fair, lock)
			end
		end
		return fair
	end)
end

local function feetOf(character: Model, rootPart: BasePart): Vector3
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local hips = if humanoid then humanoid.HipHeight else 0
	return rootPart.Position - Vector3.new(0, rootPart.Size.Y / 2 + hips, 0)
end

-- Where something thrown out of the hand comes down: `thrown` is the thing itself, unless
-- it is only drawn.
function CombatService:PlanCarried(
	character: Model,
	rootPart: BasePart,
	aimPoint: Vector3,
	thrown: Model?,
	lock: Model?
): Throw
	local hands = (rootPart.CFrame * CFrame.new(CarryRules.Hand * KaijuForm.Of(character).scale)).Position
	if lock and lock ~= thrown then
		return self:_planLocked(
			character,
			hands,
			lock,
			CarryRules.Speed,
			CarryRules.Range * 1.1,
			thrown
		)
	end
	local aimed = self:_flierAimedAt(hands, aimPoint, CarryRules.Range, thrown)
	return planThrow(
		character,
		hands,
		if aimed then aimed:GetPivot().Position else aimPoint,
		CarryRules.Speed,
		CarryRules.Range,
		aimed ~= nil,
		thrown
	)
end

-- What something bigger than a car does there (GrabService).
function CombatService:LandCarried(
	player: Player?,
	character: Model,
	position: Vector3,
	kind: string
)
	local load = GrabRules.Loads[kind] or CAR
	local hitCount = self:_landThrow(
		player,
		character,
		position,
		if self:_has(KaijuGrowth.Arm) then strengthen(load) else load,
		"Throw"
	)
	self:_tell(player, { abilityId = "grabHit", hitCount = hitCount, effectTarget = position })
end

-- What lies under a tall building that has just come down along `line` (TimberService).
-- Only what is wrecked is counted, and commanders who were sent flying. With
-- `sparesHouses` nothing that stands is hurt.
function CombatService:Crush(
	player: Player?,
	line: TimberRules.Line,
	sparesHouses: boolean
): TimberRules.Crushed
	local harm = TimberRules.Harm
	local crushed: TimberRules.Crushed = { gun = 0, vehicle = 0, commander = 0, building = 0 }
	local middle = line.foot + line.way * line.height / 2
	self:_noise(middle, Config.Perception.HearFall)
	if self._onGround then
		self._onGround(function(at)
			return TimberRules.Along(line, at) ~= nil
		end)
	end

	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		if not turret:IsA("Model") or not TimberRules.Along(line, turret:GetPivot().Position) then
			continue
		end
		local id = turret:GetAttribute(TurretContract.Attribute.Id)
		if type(id) == "string" and self._turretService:Damage(id, harm.gun) then
			local left = turret:GetAttribute(TurretContract.Attribute.Health)
			crushed.gun += if type(left) == "number" and left <= 0 then 1 else 0
		end
	end

	for _, target in self._enemyService:GetTargets() do
		local root = target.rootPart
		if
			target.team == PlayerRole.Kaiju
			or not root
			or isInFist(root)
			or not TimberRules.Along(line, root.Position)
		then
			continue
		end
		local model = findVehicle(root)
		if model and isFlier(model) then
			self:_hitVehicle(model, harm.vehicle, 0)
		else
			self._enemyService:Damage(target.id, harm.vehicle)
		end
		local left = if model then model:GetAttribute(VehicleContract.Attribute.Health) else nil
		crushed.vehicle += if type(left) == "number" and left <= 0 then 1 else 0
	end

	for _, other in Players:GetPlayers() do
		local body, root, humanoid = self:_getLivingCharacterForRole(other, PlayerRole.Human)
		if
			not body
			or not root
			or not humanoid
			or ClimbRules.IsOn(body)
			-- In its hand, or on their way through the air already.
			or GrabTarget.IsTaken(body)
			or body:GetAttribute(LaunchRules.TumbleAttribute)
		then
			continue
		end
		local along = TimberRules.Along(line, root.Position)
		if
			along
			and Launch.Strike(
				body,
				humanoid,
				-- It never finishes anybody.
				math.min(harm.commander, math.max(0, humanoid.Health - 1)),
				-- Out to the side they are on, and on ahead.
				line.foot + line.way * (along - 12),
				"Shove"
			)
		then
			crushed.commander += 1
		end
	end

	if sparesHouses then
		return crushed
	end
	local overlapParams = OverlapParams.new()
	overlapParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	local lying = CFrame.lookAlong(middle + Vector3.new(0, line.thick / 2, 0), line.way)
	local far = {} :: { [Model]: number }
	local houses = {} :: { Model }
	for _, part in
		workspace:GetPartBoundsInBox(
			lying,
			Vector3.new(line.half * 2, line.thick, line.height),
			overlapParams
		)
	do
		local structure = findDestructible(part)
		if
			structure
			and not far[structure]
			and RampageRules.GivesWay(
				structure:GetAttribute(DestructibleContract.Attribute.StructureId)
			)
		then
			far[structure] = (structure:GetPivot().Position - line.foot):Dot(line.way)
			table.insert(houses, structure)
		end
	end
	table.sort(houses, function(a, b)
		return far[a] < far[b]
	end)
	for index = 1, math.min(harm.buildings, #houses) do
		local house = houses[index]
		self._destructionService:Damage(player, house, harm.building, {
			attackType = "Smash",
			position = house:GetPivot().Position:Lerp(line.foot, 0.3),
			by = "Tower",
			-- It adds to the chain, and it is no food.
			isWaste = true,
			fallsStraight = true,
		})
		crushed.building += if house:GetAttribute(DestructibleContract.Attribute.State)
				== "Collapsed"
			then 1
			else 0
	end
	return crushed
end

-- A car, from the hand to wherever it comes down. The blow is worked out here
-- and drawn everywhere.
function CombatService:_throwCar(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	kind: string,
	aimPoint: Vector3,
	announce: (result: any) -> (),
	lock: Model?
)
	local throw = self:PlanCarried(character, rootPart, aimPoint, nil, lock)
	announce({
		abilityId = "carThrow",
		hitCount = 0,
		effectOrigin = throw.origin,
		effectTarget = throw.target,
		effectVelocity = throw.velocity,
		effectSeconds = throw.seconds,
		effectLock = throw.lock,
		effectLead = throw.lead,
		weapon = kind,
	})
	task.delay(throw.seconds, function()
		if self._roundService:GetPhase() == "Active" then
			local isStrong = self:_has(KaijuGrowth.Arm)
			local load = if kind == GrabRules.Kind.Heart
				then HEART
				elseif kind == GrabRules.Rubble then (if isStrong
					then STRONG_LUMP
					else GrabRules.Loads.Building)
				else (if isStrong then STRONG_CAR else CAR)
			local isCar = kind ~= GrabRules.Rubble and kind ~= GrabRules.Kind.Heart
			if isCar and RoundTwist.Is(RoundTwist.GiantCars) then
				-- With a strong arm it is as wide as that makes it, and no wider.
				load = enlarge(CAR)
				if isStrong then
					load.damage *= KaijuGrowth.StrongArm.damage
				end
			end
			local hitCount = self:_landThrow(
				player,
				character,
				landingOf(throw),
				load,
				if isCar then "Car" else "Throw"
			)
			announce({ abilityId = "carHit", hitCount = hitCount, weapon = kind })
			if kind == GrabRules.Kind.Heart then
				self._roundService:LandHeart()
			end
		end
	end)
end

function CombatService:Tell(player: Player?, result: any)
	self:_tell(player, result)
end

-- Tells everybody about something the kaiju did without being asked to.
function CombatService:_tell(player: Player?, result: any)
	result.accepted = true
	result.sequence = 1
	if player then
		self:_sendResult(player, result)
	else
		self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
	end
end

-- Chain Reaction: something it flattened goes off (PowerService).
function CombatService:Blast(player: Player?, character: Model, position: Vector3)
	self:_tell(player, { abilityId = "blast", hitCount = 0, effectTarget = position })
	self:_landThrow(player, character, position, BLAST, "Tower")
end

-- A star rock comes down as hard as that, but it is nobody's doing: what it breaks pays
-- the kaiju nothing.
function CombatService:RockFall(character: Model, position: Vector3)
	self._isNobodys = true
	local ok, problem = pcall(function()
		self:Blast(nil, character, position)
	end)
	self._isNobodys = false
	if not ok then
		warn(`[CombatService] {problem}`)
	end
end

function CombatService:IsNobodys(): boolean
	return self._isNobodys
end

-- Meteor Stomp: it has come down from a long way up.
function CombatService:Stomp(player: Player?, character: Model, position: Vector3)
	self:_shakes(character)
	self:_tell(player, {
		abilityId = "leapLand",
		hitCount = self:_landThrow(player, character, position, STOMP),
		effectOrigin = position,
		effectTarget = position,
	})
end

-- Second Wind: a roar that throws everything back, and stops every gun near it.
function CombatService:SecondWind(player: Player?, character: Model, rootPart: BasePart)
	self:_noise(rootPart.Position, Config.Perception.HearRoar)
	self:_shakes(character)
	self:_tell(player, {
		abilityId = "secondWind",
		hitCount = self:_landClap(player, character, rootPart),
		effectOrigin = rootPart.Position,
	})
end

-- Puts down whatever it has: a car or a lump, which are only drawn, or something real.
function CombatService:_emptyHand(player: Player, character: Model?)
	if self._grabService then
		self._grabService:LetGo(character)
	end
	local carried = if character then self._carried[character] else nil
	if character and carried then
		self._carried[character] = nil
		self:_broadcastEffect(player, player.UserId, {
			accepted = true,
			abilityId = "carDrop",
			sequence = 0,
			hitCount = 0,
		})
		if carried.isLast then
			self._roundService:LandHeart()
		end
	end
end

-- Whatever this kaiju has in its hand is gone, and everybody is told: whoever plays it too,
-- because this time it was not their doing. A throw that was still to come finds something
-- else in the hand, or nothing, and is off.
function CombatService:DropCarried(character: Model)
	if self._grabService then
		self._grabService:LetGo(character)
	end
	local carried = self._carried[character]
	if not carried then
		return
	end
	self._carried[character] = nil
	if carried.isLast then
		-- It goes out where it falls, and that is that.
		self._roundService:LandHeart()
	end
	local result: AbilityResult = {
		accepted = true,
		abilityId = "carDrop",
		sequence = 0,
		hitCount = 0,
	}
	local owner = Players:GetPlayerFromCharacter(character)
	if owner then
		self:_sendResult(owner, result)
	else
		self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
	end
end

-- The round is over. A kaiju that has won holds a heart up until everybody has seen it.
function CombatService:ClearHands(keepsHearts: boolean?)
	for character, carried in table.clone(self._carried) do
		if not (keepsHearts and carried.kind == GrabRules.Kind.Heart) then
			self:DropCarried(character)
		end
	end
end

-- Why it cannot pick anything up now, whatever it is. A heart does not wait for the hand to
-- have rested: the core would be gone by then.
function CombatService:_handProblem(
	player: Player,
	state: RateState,
	character: Model?,
	now: number,
	isHeart: boolean?
): string?
	if self._roundService:GetPhase() ~= "Active" then
		return "round_inactive"
	elseif not character then
		return "invalid_character"
	elseif
		self._carried[character]
		or (self._grabService and self._grabService:IsHolding(character))
		or self._beamSessions[player]
		or now < state.plantedUntil
	then
		return "busy"
	elseif not isHeart and not isReady(state.lastCar, self:_handWait(state), now) then
		return "cooldown"
	end
	return nil
end

function CombatService:_handWait(state: RateState): number
	return state.carWait * (if self:_has(KaijuGrowth.Arm) then KaijuGrowth.StrongArm.wait else 1)
end

-- It has something: the arm is busy lifting, and rests for `wait` seconds after this.
function CombatService:_spendHand(state: RateState, wait: number, now: number)
	state.lastCar = nextUse(state.lastCar, self:_handWait(state), now)
	state.carWait = wait
	state.plantedUntil = now + CarryRules.LiftSeconds - 0.15
end

function CombatService:_performGrab(
	player: Player,
	sequence: number,
	requestedCar: any,
	requestedKind: any
)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before picking up a car")
	local now = os.clock()
	local character, rootPart = self:_getLivingCharacter(player)
	local reason = self:_handProblem(player, state, character, now)
	if
		not reason
		and character
		and rootPart
		and (
			not CarryRules.IsCar(requestedKind, WorldPlan.RegionAt(rootPart.Position.X).id)
			or not MathValidation.IsFiniteVector3(requestedCar)
			or not CarryRules.CanReach(feetOf(character, rootPart), requestedCar)
			or not CarryRules.IsOnAnyStreet(WorldPlan.Get().streets, requestedCar)
		)
	then
		reason = "no_car"
	end
	if reason or not character or not rootPart then
		self:_refuse(player, "carGrab", sequence, reason)
		return
	end
	self:_spendHand(state, CarryRules.CooldownSeconds, now)
	self._carried[character] = {
		kind = requestedKind,
		readyAt = now + CarryRules.LiftSeconds - COOLDOWN_GRACE_SECONDS * 2,
	}
	self:_sendResult(player, {
		accepted = true,
		abilityId = "carLift",
		sequence = sequence,
		hitCount = 0,
		effectOrigin = requestedCar,
		weapon = requestedKind,
	})
end

-- One ordinary smash of the building in front, with a piece of it left in the hand. False
-- if it did not feel a thing: there is nothing to be had out of a shield, or out of a
-- city that is still too strong.
function CombatService:_tearLump(
	player: Player,
	character: Model,
	rootPart: BasePart,
	thing: GrabTarget.Thing
): boolean
	local part = thing.part
	if part and CollectionService:HasTag(part, ModularDestructibleContract.ChunkTag) then
		local push = levelAim(rootPart, thing.position - rootPart.Position)
		return self._modularDestructionService ~= nil
			and self._modularDestructionService:DamageChunk(part, push, player)
	end
	local attribute = DestructibleContract.Attribute.CurrentHealth
	local before = thing.model:GetAttribute(attribute)
	self._destructionService:Damage(
		player,
		thing.model,
		Config.Combat.BasicAttackDamage
			* self:_structureMultiplier()
			* KaijuRoster.Of(character).smash,
		{ attackType = "Smash", position = thing.position, isPlain = true }
	)
	local after = thing.model:GetAttribute(attribute)
	return type(before) == "number" and (type(after) ~= "number" or after < before)
end

-- The core comes down here and now, with everything that goes with that, and its heart is
-- in the fist. False if it still stands.
function CombatService:_breakCore(player: Player?, thing: GrabTarget.Thing): boolean
	self._destructionService:Damage(player, thing.model, 1e6, {
		attackType = "Smash",
		position = thing.position,
		by = "Heart",
	})
	return thing.model:GetAttribute(DestructibleContract.Attribute.State) == "Collapsed"
end

-- The same for the last city there is, which stands until its heart has landed. The round is
-- decided there and then (RoundService.HoldWin). False if it is not the last.
function CombatService:_holdLast(player: Player?, thing: GrabTarget.Thing): boolean
	local isLast = self._roundService:HoldWin(function()
		self:_breakCore(if player and player.Parent == Players then player else nil, thing)
	end)
	if isLast then
		self._destructionService:Spare(thing.model)
	end
	return isLast
end

function CombatService:_ripHeart(
	player: Player,
	character: Model,
	sequence: number,
	thing: GrabTarget.Thing,
	state: RateState,
	now: number
)
	if self._roundService:IsWinHeld() then
		-- It is out already, and on its way.
		self:_refuse(player, "grab", sequence, "gone")
		return
	end
	local isLast = self:_holdLast(player, thing)
	if not isLast and not self:_breakCore(player, thing) then
		self:_refuse(player, "grab", sequence, "too_strong")
		return
	end
	self:_spendHand(state, CarryRules.CooldownSeconds, now)
	local carried: Carried = {
		kind = GrabRules.Kind.Heart,
		readyAt = now + CarryRules.LiftSeconds - COOLDOWN_GRACE_SECONDS * 2,
		isLast = isLast,
	}
	self._carried[character] = carried
	self:_noise(thing.position, Config.Perception.HearRoar)
	self:_sendResult(player, {
		accepted = true,
		abilityId = "carLift",
		sequence = sequence,
		hitCount = 1,
		effectOrigin = thing.position,
		weapon = GrabRules.Kind.Heart,
	})
	task.delay(if isLast then HeartRules.LastHoldSeconds else HeartRules.HoldSeconds, function()
		if self._carried[character] == carried and player.Parent == Players then
			self:_performThrow(player, sequence, nil, nil)
		end
	end)
end

-- Anything but a car. The request only names it (GrabRules.Parse); what that is, where it
-- is and whether it may be taken is all looked up here.
function CombatService:_performGrabThing(player: Player, sequence: number, id: any)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before picking anything up")
	local now = os.clock()
	local character, rootPart = self:_getLivingCharacter(player)
	local named = GrabRules.Parse(id)
	local isHeart = named ~= nil and named.what == "Heart"
	local reason = self:_handProblem(player, state, character, now, isHeart)
	if reason or not character or not rootPart then
		self:_refuse(player, "grab", sequence, reason or "invalid_character")
		return
	end
	local thing = GrabTarget.Find(character, id)
	if not thing or not self._grabService then
		self:_refuse(player, "grab", sequence, "gone")
		return
	end
	if thing.kind == GrabRules.Kind.Heart then
		self:_ripHeart(player, character, sequence, thing, state, now)
		return
	elseif thing.kind ~= GrabRules.Kind.Building then
		reason = self._grabService:Take(player, character, thing, GrabRules.HoldFor(thing.crewed))
		if reason then
			self:_refuse(player, "grab", sequence, reason)
		else
			self:_spendHand(state, GrabRules.Cooldown(thing.kind, thing.crewed), now)
		end
		return
	elseif not self:_tearLump(player, character, rootPart, thing) then
		self:_refuse(player, "grab", sequence, "too_strong")
		return
	end
	self:_spendHand(state, GrabRules.Cooldown(thing.kind), now)
	local carried: Carried = {
		kind = GrabRules.Rubble,
		readyAt = now + CarryRules.LiftSeconds - COOLDOWN_GRACE_SECONDS * 2,
	}
	self._carried[character] = carried
	self:_sendResult(player, {
		accepted = true,
		abilityId = "carLift",
		sequence = sequence,
		hitCount = 1,
		effectOrigin = thing.position,
		weapon = GrabRules.Rubble,
	})
	task.delay(GrabRules.EmptyHoldSeconds, function()
		if self._carried[character] == carried and player.Parent == Players then
			self:_performThrow(player, sequence, nil, nil)
		end
	end)
end

function CombatService:_performThrow(
	player: Player,
	sequence: number,
	requestedPoint: any,
	requestedLocks: any
)
	local character, rootPart = self:_getLivingCharacter(player)
	local aimPoint = if rootPart then validAimPoint(rootPart, requestedPoint) else nil
	local lock = if character
			and rootPart
			and aimPoint
		then self:_checkLocks(character, rootPart, aimPoint, requestedLocks, "Throw")[1]
		else nil
	if
		character
		and rootPart
		and self._grabService
		and self._grabService:Throw(character, aimPoint, lock)
	then
		return
	end
	local carried: Carried? = if character then self._carried[character] else nil
	local now = os.clock()
	if
		carried
		and carried.kind == GrabRules.Kind.Heart
		and self._roundService:GetPhase() ~= "Active"
	then
		-- That was the last city. It holds the heart up until everybody has gone.
		return
	end
	if character and carried and now < carried.readyAt and not carried.isLetGo then
		-- The message that picked it up came late, so this one looks early. It is
		-- thrown as soon as it could have been.
		carried.isLetGo = true
		task.delay(carried.readyAt - now + 0.02, function()
			if self._carried[character] == carried then
				self:_performThrow(player, sequence, requestedPoint, requestedLocks)
			end
		end)
		return
	end
	if
		not character
		or not rootPart
		or not carried
		or now < carried.readyAt
		or self._roundService:GetPhase() ~= "Active"
	then
		-- Whoever is refused puts it down on their own screen, so everybody has to.
		self:_emptyHand(player, character)
		self:_refuse(player, "carThrow", sequence, if carried then "busy" else "no_car")
		return
	end
	self._carried[character] = nil
	self:_throwCar(
		player,
		character,
		rootPart,
		carried.kind,
		aimPoint or rootPart.Position + rootPart.CFrame.LookVector * 160,
		function(result)
			result.accepted = true
			result.sequence = sequence
			self:_sendResult(player, result)
		end,
		lock
	)
end

-- The second special of whichever kaiju has one that is not a quake.
function CombatService:_performPower(player: Player, sequence: number, requestedPoint: any)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before using a power")
	local combat = Config.Combat
	local now = os.clock()
	local character, rootPart = self:_getLivingCharacter(player)
	if not character or not rootPart then
		self:_refuse(player, "power", sequence, "invalid_character")
		return
	elseif self:_isBeaming(player, now) then
		self:_refuse(player, "power", sequence, "busy")
		return
	end
	local power = KaijuRoster.Of(character).power
	if power == "Quake" then
		self:_refuse(player, "power", sequence, "wrong_kaiju")
		return
	end
	local cooldown, planted = combat.ClapCooldownSeconds, combat.ClapWindupSeconds
	if power == "Whirlpool" then
		cooldown, planted = combat.WhirlpoolCooldownSeconds, combat.WhirlpoolWindupSeconds
	elseif power == "Lift" then
		cooldown, planted = combat.LiftCooldownSeconds, LiftRules.Whole
	end
	if not isReady(state.lastPower, inStand(cooldown), now) or now < state.plantedUntil then
		self:_refuse(player, "power", sequence, "cooldown")
		return
	elseif self._roundService:GetPhase() ~= "Active" then
		self:_refuse(player, "power", sequence, "round_inactive")
		return
	end
	state.lastPower = nextUse(state.lastPower, inStand(cooldown), now)
	state.plantedUntil = now + planted - 0.15
	local function announce(result: any)
		result.accepted = true
		result.sequence = sequence
		self:_sendResult(player, result)
	end
	if power == "Lift" then
		self:_launchLift(player, character, rootPart, announce)
	elseif power == "Whirlpool" then
		local aimPoint = validAimPoint(rootPart, requestedPoint)
			or rootPart.Position + rootPart.CFrame.LookVector * 120
		self:_launchWhirlpool(player, character, rootPart, aimPoint, announce)
	else
		self:_launchClap(player, character, rootPart, announce)
	end
end

function CombatService:_performBrood(player: Player, sequence: number)
	local character, rootPart = self:_getLivingCharacter(player)
	local reason = if self._roundService:GetPhase() ~= "Active"
		then "round_inactive"
		elseif not character or not rootPart then "invalid_character"
		elseif self._callBrood then self._callBrood(player)
		else "unavailable"
	if reason or not rootPart then
		self:_refuse(player, "brood", sequence, reason)
		return
	end
	self:_noise(rootPart.Position, Config.Perception.HearGun)
	self:_sendResult(player, {
		accepted = true,
		abilityId = "brood",
		sequence = sequence,
		hitCount = 0,
		effectOrigin = rootPart.Position,
	})
end

local function groundBelow(root: BasePart, reach: number, character: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = false
	return workspace:Raycast(root.Position, Vector3.new(0, -reach, 0), params) ~= nil
end

-- One ring of a quake. `seen` carries over between rings, so each thing is hit
-- once, by the first and strongest ring that reaches it.
function CombatService:_landQuakeRing(
	player: Player?,
	character: Model,
	origin: Vector3,
	ring: any,
	-- How much of a whole gunship it takes.
	flierShare: number,
	reach: number,
	seen: { [any]: boolean }
): number
	local radius = ring.radius * reach
	local overlapParams = OverlapParams.new()
	overlapParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	overlapParams.ExcludeInstances = { character }
	local parts = workspace:GetPartBoundsInRadius(origin, radius, overlapParams)
	local distances = {} :: { [BasePart]: number }
	for _, part in parts do
		distances[part] = (part:GetClosestPointOnSurface(origin) - origin).Magnitude
	end
	table.sort(parts, function(a, b)
		return distances[a] < distances[b]
	end)

	local hitCount, structures, chunks = 0, 0, 0
	local smash = KaijuRoster.Of(character).smash
	local damage = ring.damage * smash * self:_structureMultiplier()
	local vehicleDamage = ring.vehicleDamage * self:_vehicleMultiplier()
	for _, part in parts do
		if CollectionService:HasTag(part, ModularDestructibleContract.ChunkTag) then
			if
				self._modularDestructionService
				and not seen[part]
				and chunks < Config.Combat.QuakeChunksPerRing
			then
				seen[part] = true
				chunks += 1
				local away = (part.Position - origin) * Vector3.new(1, 0, 1)
				local push = if away.Magnitude > 0.1 then away.Unit else Vector3.zAxis
				if self._modularDestructionService:DamageChunk(part, push, player) then
					hitCount += 1
				end
			end
			continue
		end
		local structure = findDestructible(part)
		if
			structure
			and not seen[structure]
			and structures < (ring.structures or Config.Combat.QuakeStructuresPerRing)
		then
			seen[structure] = true
			structures += 1
			if
				self._destructionService:Damage(player, structure, damage, {
					attackType = "Smash",
					position = part:GetClosestPointOnSurface(origin),
				})
			then
				hitCount += 1
			end
		end
	end

	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		if turret:IsA("Model") and not seen[turret] and turret:IsDescendantOf(workspace) then
			if (turret:GetPivot().Position - origin).Magnitude <= radius then
				seen[turret] = true
				local id = turret:GetAttribute(TurretContract.Attribute.Id)
				if type(id) == "string" and self._turretService:Damage(id, ring.turretDamage) then
					hitCount += 1
				end
			end
		end
	end
	-- It throws up burning rock, so being off the ground is no protection from it.
	hitCount += self:_hitFliers(
		AirReach.Ring(origin, radius, Config.Combat.QuakeAirReach),
		flierShare,
		seen
	)
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if
			vehicle:IsA("Model")
			and not seen[vehicle]
			and not isFlier(vehicle)
			and vehicle:IsDescendantOf(workspace)
		then
			if (vehicle:GetPivot().Position - origin).Magnitude <= radius then
				seen[vehicle] = true
				local id = vehicle:GetAttribute(VehicleContract.Attribute.Id)
				if type(id) == "string" and self._enemyService:Damage(id, vehicleDamage) then
					hitCount += 1
				end
			end
		end
	end
	for _, enemy in CollectionService:GetTagged(EnemyContract.Tag) do
		if enemy:IsA("Model") and not seen[enemy] and enemy:IsDescendantOf(workspace) then
			if (enemy:GetPivot().Position - origin).Magnitude <= radius then
				seen[enemy] = true
				local id = enemy:GetAttribute(EnemyContract.Attribute.Id)
				if type(id) == "string" and self._enemyService:Damage(id, ring.humanDamage) then
					hitCount += 1
				end
			end
		end
	end
	for _, target in Players:GetPlayers() do
		local body, root, humanoid = self:_getLivingCharacterForRole(target, PlayerRole.Human)
		if body and root and humanoid and not seen[target] and not ClimbRules.IsOn(body) then
			if (root.Position - origin).Magnitude <= radius then
				seen[target] = true
				if groundBelow(root, Config.Combat.QuakeClearanceStuds, body) then
					Launch.Strike(body, humanoid, ring.humanDamage, origin, "Quake")
					hitCount += 1
				end
			end
		end
	end
	return hitCount
end

-- Waits out the wind-up, then sends the rings through the ground. The kaiju can
-- be stopped by being brought down before its fists land.
function CombatService:_launchQuake(player: Player?, character: Model, rootPart: BasePart)
	-- It lands where the warning was drawn, wherever the kaiju has got to since.
	local origin = rootPart.Position - Vector3.new(0, rootPart.Size.Y, 0)
	local overbeam = self._hasEvolution and self._hasEvolution("siege_overbeam")
	local reach = if overbeam then 1.2 else 1
	local outerRing = Config.Combat.QuakeRings[#Config.Combat.QuakeRings]
	local quakeRadius = (if outerRing then outerRing.radius else 104) * reach
	local quakeDuration = Config.Combat.QuakeWindupSeconds
		+ Config.Combat.QuakeRingIntervalSeconds * math.max(0, #Config.Combat.QuakeRings - 1)
		+ 0.2
	local quakeThreatId = publishThreat(
		"Quake",
		origin,
		rootPart.CFrame.LookVector,
		quakeRadius,
		quakeRadius,
		quakeDuration
	)
	task.delay(Config.Combat.QuakeWindupSeconds, function()
		local seen = {} :: { [any]: boolean }
		for index, ring in Config.Combat.QuakeRings do
			if index > 1 then
				task.wait(Config.Combat.QuakeRingIntervalSeconds)
			end
			if not self:_canAct(character) then
				clearThreat(quakeThreatId)
				return
			end
			self:_landQuakeRing(
				player,
				character,
				origin,
				ring,
				Config.Combat.QuakeFlierShares[index],
				reach,
				seen
			)
		end
		-- Last, so that whoever the rings themselves reach is thrown up by those.
		self:_shove(character, "Quake", origin)
		clearThreat(quakeThreatId)
	end)
end

-- Meteor Leap, from the crouch to the blow. Where it is going is told to everybody
-- first, but the blow lands wherever the kaiju does: a tower in the way or a cable
-- round it can end the leap early. Returns how long it takes.
function CombatService:_launchLeap(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	aimPoint: Vector3,
	announce: (result: any) -> ()
): number
	local start = feetOf(character, rootPart)
	local flat = WorldPlan.KeepInside(MoonRules.LeapTo(start, aimPoint, rootPart.CFrame.LookVector))
	-- The height is the server's to find, never the aim's.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local planned = WorldPlan.BaseHeight(flat.X, flat.Z)
	local ground = workspace:Raycast(
		Vector3.new(flat.X, planned + 260, flat.Z),
		Vector3.new(0, -700, 0),
		params
	)
	local target = if ground then ground.Position else Vector3.new(flat.X, planned, flat.Z)
	local load = MoonRules.Landing
	local _, airborne = MoonRules.Leap(start, target, workspace.Gravity)
	local whole = MoonRules.LeapWindup + airborne
	local threatId =
		publishThreat("Quake", target, rootPart.CFrame.LookVector, load.splash, load.splash, whole)
	announce({
		abilityId = "leap",
		hitCount = 0,
		effectOrigin = start,
		effectTarget = target,
		effectSeconds = whole,
	})
	local function isFree(): boolean
		return self:_canAct(character)
			and not MoonRules.IsTethered(character, workspace:GetServerTimeNow())
	end
	task.delay(MoonRules.LeapWindup, function()
		if not isFree() then
			clearThreat(threatId)
			return
		end
		local velocity, flight =
			MoonRules.Leap(feetOf(character, rootPart), target, workspace.Gravity)
		self._moonService:Send(character, velocity)
		self:_shakes(character)
		local struck = {} :: { [any]: boolean }
		local swatsAt = 0
		local function swat()
			if os.clock() < swatsAt or not rootPart.Parent then
				return
			end
			swatsAt = os.clock() + LEAP_SWAT_SECONDS
			local middle = rootPart.Position
			self:_hitFliers(function(position)
				return (position - middle).Magnitude <= MoonRules.SwatReach
			end, MoonRules.SwatShare, struck)
		end
		local rising = os.clock() + flight * 0.4
		while os.clock() < rising and isFree() do
			swat()
			task.wait()
		end
		local givesUpAt = rising + flight * 0.6 + LEAP_GRACE_SECONDS
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local reach = rootPart.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 0) + 6
		while isFree() and os.clock() < givesUpAt and not groundBelow(rootPart, reach, character) do
			swat()
			task.wait()
		end
		clearThreat(threatId)
		if isFree() and os.clock() < givesUpAt then
			local at = feetOf(character, rootPart)
			announce({
				abilityId = "leapLand",
				hitCount = self:_landThrow(player, character, at, load),
				effectOrigin = at,
				effectTarget = at,
			})
		end
	end)
	return whole
end

function CombatService:_performLeap(player: Player, sequence: number, requestedPoint: any)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before leaping")
	local now = os.clock()
	local character, rootPart = self:_getLivingCharacter(player)
	local reason = nil :: string?
	if self:_isBeaming(player, now) then
		reason = "busy"
	elseif
		not isReady(state.lastLeap, inStand(MoonRules.LeapCooldown), now)
		or now < state.plantedUntil
	then
		reason = "cooldown"
	elseif self._roundService:GetPhase() ~= "Active" then
		reason = "round_inactive"
	elseif not character or not rootPart then
		reason = "invalid_character"
	elseif not KaijuRoster.Of(character).leaps then
		reason = "wrong_kaiju"
	elseif MoonRules.IsTethered(character, workspace:GetServerTimeNow()) then
		reason = "cabled"
	end
	if reason or not character or not rootPart then
		self:_refuse(player, "leap", sequence, reason)
		return
	end
	state.lastLeap = nextUse(state.lastLeap, inStand(MoonRules.LeapCooldown), now)
	state.plantedUntil = now + MoonRules.LeapWindup - 0.15
	local aimPoint = validAimPoint(rootPart, requestedPoint)
		or rootPart.Position + rootPart.CFrame.LookVector * 200
	self:_launchLeap(player, character, rootPart, aimPoint, function(result)
		result.accepted = true
		result.sequence = sequence
		self:_sendResult(player, result)
	end)
end

-- Returns how long it will be busy.
function CombatService:AiLeap(character: Model, rootPart: BasePart, aimPoint: Vector3): number
	return self:_launchLeap(nil, character, rootPart, aimPoint, function(result)
		result.accepted = true
		result.sequence = 0
		self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
	end)
end

function CombatService:_performQuake(player: Player, sequence: number)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before performing a quake")
	local now = os.clock()
	local character, rootPart = self:_getLivingCharacter(player)
	local reason = nil :: string?
	if self:_isBeaming(player, now) then
		reason = "busy"
	elseif
		not isReady(state.lastPower, inStand(Config.Combat.QuakeCooldownSeconds), now)
		or now < state.plantedUntil
	then
		reason = "cooldown"
	elseif self._roundService:GetPhase() ~= "Active" then
		reason = "round_inactive"
	elseif not character or not rootPart then
		reason = "invalid_character"
	elseif KaijuRoster.Of(character).power ~= "Quake" then
		reason = "wrong_kaiju"
	end
	if reason or not character or not rootPart then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "quake",
			sequence = sequence,
			hitCount = 0,
			reason = reason,
		})
		return
	end
	state.lastPower = nextUse(state.lastPower, inStand(Config.Combat.QuakeCooldownSeconds), now)
	-- A little short, so a charge pressed as the fists land is not lost to lag.
	state.plantedUntil = now + Config.Combat.QuakeWindupSeconds - 0.15
	self:_sendResult(player, {
		accepted = true,
		abilityId = "quake",
		sequence = sequence,
		hitCount = 0,
		effectOrigin = rootPart.Position,
	})
	self:_launchQuake(player, character, rootPart)
end

-- The computer-run kaiju fights with exactly these attacks. They share the
-- player's hitboxes and damage, but announce themselves first: clients see the
-- wind-up before the blow lands, so a commander can get out of the way.
function CombatService:AiSmash(character: Model, rootPart: BasePart, forward: Vector3)
	local chain, blow = BlowRules.Next(self._aiChain, os.clock(), BlowRules.ChainGrace)
	self._aiChain = chain
	self:_broadcastEffect(nil, KaijuLocator.AiUserId, {
		accepted = true,
		abilityId = "basic",
		sequence = 0,
		hitCount = 1,
		effectOrigin = rootPart.Position,
		effectTarget = rootPart.Position + forward * Config.Combat.BasicAttackForwardOffset,
		weapon = blow,
	})
	task.delay(Config.Combat.SmashWindupSeconds + Config.Combat.SmashStrikeSeconds, function()
		if self:_canAct(character) then
			self:_hitBack(rootPart, forward)
			self:_landSmash(
				nil,
				character,
				rootPart,
				forward,
				Config.AiKaiju.SmashHumanDamage,
				blow
			)
		end
	end)
end

-- It is about to reach for this spot: everybody sees where, and whoever stands there has
-- time to leave.
function CombatService:AiReachFor(rootPart: BasePart, at: Vector3, seconds: number)
	self:_noise(rootPart.Position, Config.Perception.HearRoar)
	self:_broadcastEffect(nil, KaijuLocator.AiUserId, {
		accepted = true,
		abilityId = "grabWarn",
		sequence = 0,
		hitCount = 0,
		effectOrigin = rootPart.Position,
		effectTarget = at,
		effectSeconds = seconds,
	})
end

-- A warning, not an attack: it has chosen where to go next.
function CombatService:AiRoar(rootPart: BasePart)
	self:_noise(rootPart.Position, Config.Perception.HearRoar)
	self:_broadcastEffect(nil, KaijuLocator.AiUserId, {
		accepted = true,
		abilityId = "roar",
		sequence = 0,
		hitCount = 0,
		effectOrigin = rootPart.Position,
	})
end

-- The real thing (RoarRules), from the kaiju of a player or the computer's.
function CombatService:Bellow(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	sequence: number?
)
	if not self._roarService or not self:_canAct(character) then
		return
	end
	-- Before anybody hears it, so that only those who saw it coming flinch.
	local isVictory = self._roarService:Roar(character, rootPart)
	self:_noise(rootPart.Position, Config.Perception.HearRoar)
	local result = {
		accepted = true,
		abilityId = RoarRules.Ability,
		-- Without one it was not asked for, and its own player has yet to see it.
		sequence = sequence or 0,
		hitCount = 0,
		effectOrigin = rootPart.Position,
		weapon = if isVictory then RoarRules.Victory else nil,
	}
	if player then
		self:_sendResult(player, result)
	else
		self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
	end
end

function CombatService:_performRoar(player: Player, sequence: number)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before a roar")
	local now = os.clock()
	local character, rootPart = self:_getLivingCharacter(player)
	if not isReady(state.lastRoar, RoarRules.CooldownSeconds, now) then
		self:_refuse(player, RoarRules.Ability, sequence, "cooldown")
	elseif self._roundService:GetPhase() ~= "Active" then
		self:_refuse(player, RoarRules.Ability, sequence, "round_inactive")
	elseif not character or not rootPart or not self:_canAct(character) then
		self:_refuse(player, RoarRules.Ability, sequence, "invalid_character")
	else
		state.lastRoar = nextUse(state.lastRoar, RoarRules.CooldownSeconds, now)
		self:Bellow(player, character, rootPart, sequence)
	end
end

-- It has had enough of whoever is on its back: a stamp that shakes all of it.
function CombatService:AiShakeOff(character: Model)
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if rootPart and rootPart:IsA("BasePart") and self:_canAct(character) then
		self:_shove(character, "Slam", rootPart.Position - Vector3.new(0, rootPart.Size.Y, 0))
	end
end

-- Thrown by a strike, it has come down again. What was under it is flat, the street is clear
-- round it, and it is ready to hit back.
function CombatService:CrashLand(character: Model)
	local player = Players:GetPlayerFromCharacter(character)
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not rootPart or not rootPart:IsA("BasePart") or not self:_canAct(character) then
		return
	end
	local feet = feetOf(character, rootPart)
	local hits = self:_landQuakeRing(
		player,
		character,
		feet,
		BlowRules.Crash,
		0,
		KaijuForm.Of(character).scale / KaijuForm.Stature,
		{}
	)
	self:_tell(player, {
		abilityId = "leapLand",
		hitCount = hits,
		effectOrigin = feet,
		effectTarget = feet,
	})
	self:GetUp(character)
end

-- On its feet again, and angry about it: a wave of air clears the ones who stood round it,
-- and its player has both big attacks ready.
function CombatService:GetUp(character: Model)
	local player = Players:GetPlayerFromCharacter(character)
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if
		not player
		or not rootPart
		or not rootPart:IsA("BasePart")
		or not self:_canAct(character)
	then
		return
	end
	self:Recharge(player)
	self:_shove(character, "Slam", feetOf(character, rootPart), true)
end

-- Its own player's device throws it; the others only have to see it flail.
function CombatService:ShowThrown(character: Model, flight: number)
	local owner = Players:GetPlayerFromCharacter(character)
	if self._grabService then
		self._grabService:LetGo(character)
	end
	self:_broadcastEffect(owner, if owner then owner.UserId else KaijuLocator.AiUserId, {
		accepted = true,
		abilityId = "thrown",
		sequence = 0,
		hitCount = 0,
		effectSeconds = flight,
	})
end

-- A broken weak spot has put the kaiju on the ground: everybody sees it go down.
function CombatService:ShowFall(character: Model)
	local owner = Players:GetPlayerFromCharacter(character)
	self:DropCarried(character)
	self:_broadcastEffect(owner, if owner then owner.UserId else KaijuLocator.AiUserId, {
		accepted = true,
		abilityId = "fall",
		sequence = 0,
		hitCount = 0,
	})
end

function CombatService:AiCharge(character: Model, rootPart: BasePart, forward: Vector3)
	local userId = KaijuLocator.AiUserId
	self:_broadcastEffect(
		nil,
		userId,
		{ accepted = true, abilityId = "charge", sequence = 0, hitCount = 0 }
	)
	self:_launchCharge(nil, character, rootPart, forward, function(position)
		self:_broadcastEffect(nil, userId, {
			accepted = true,
			abilityId = "chargeImpact",
			sequence = 0,
			hitCount = 1,
			effectTarget = position,
		})
	end)
end

function CombatService:AiQuake(character: Model, rootPart: BasePart)
	self:_broadcastEffect(nil, KaijuLocator.AiUserId, {
		accepted = true,
		abilityId = "quake",
		sequence = 0,
		hitCount = 0,
		effectOrigin = rootPart.Position,
	})
	self:_launchQuake(nil, character, rootPart)
end

-- Yields for the whole beam. The direction is asked for on every sample so the
-- beam can follow what it is burning. An optional wind-up warns players before
-- the first damage sample fires.
function CombatService:AiBrood(rootPart: BasePart)
	if self._callBrood and self._callBrood(nil) == nil then
		self:_broadcastEffect(nil, KaijuLocator.AiUserId, {
			accepted = true,
			abilityId = "brood",
			sequence = 0,
			hitCount = 0,
			effectOrigin = rootPart.Position,
		})
	end
end

function CombatService:AiClap(character: Model, rootPart: BasePart)
	self:_launchClap(nil, character, rootPart, function(result)
		result.accepted = true
		result.sequence = 0
		self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
	end)
end

function CombatService:AiWhirlpool(character: Model, rootPart: BasePart, aimPoint: Vector3)
	self:_launchWhirlpool(nil, character, rootPart, aimPoint, function(result)
		result.accepted = true
		result.sequence = 0
		self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
	end)
end

function CombatService:AiLift(character: Model, rootPart: BasePart)
	self:_launchLift(nil, character, rootPart, function(result)
		result.accepted = true
		result.sequence = 0
		self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
	end)
end

-- Returns how long it will be busy throwing.
function CombatService:AiBarrage(
	character: Model,
	rootPart: BasePart,
	-- How many of what a player would throw.
	share: number,
	getAim: () -> Vector3?,
	getLocks: (() -> { Model })?
): number
	local volley = VolleyRules.Of(KaijuRoster.Of(character).special) or VolleyRules.Rocks
	local shots = math.max(1, math.round(volley.shots * share))
	self:_launchBarrage(nil, character, rootPart, volley, shots, getAim, function(result)
		result.accepted = true
		result.sequence = 0
		self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
	end, getLocks)
	return VolleyRules.Seconds(volley, shots)
end

-- Picks a car up at `from`, holds it up for all to see, then throws it at whatever
-- `getAim` says by then. Returns how long that takes.
function CombatService:AiCar(
	character: Model,
	rootPart: BasePart,
	from: Vector3,
	kind: string,
	getAim: () -> Vector3?
): number
	local function announce(result: any)
		result.accepted = true
		result.sequence = 0
		self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
	end
	local seconds = CarryRules.LiftSeconds + CarryRules.AiHoldSeconds
	local toward = (getAim() or from) - rootPart.Position
	local threatId = publishThreat(
		"Beam",
		rootPart.Position,
		if toward.Magnitude > 1 then toward.Unit else rootPart.CFrame.LookVector,
		CarryRules.Splash,
		CarryRules.Range,
		seconds + 0.6
	)
	local carried: Carried = { kind = kind, readyAt = os.clock() + seconds }
	self._carried[character] = carried
	announce({ abilityId = "carLift", hitCount = 0, effectOrigin = from, weapon = kind })
	task.delay(seconds, function()
		clearThreat(threatId)
		if self._carried[character] ~= carried then
			return
		end
		local aim = getAim()
		if aim and self:_canAct(character) then
			self._carried[character] = nil
			self:_throwCar(nil, character, rootPart, kind, aim, announce)
		else
			self:DropCarried(character)
		end
	end)
	return seconds + 0.4
end

-- The computer's kaiju tears the heart out of the core it is standing at, if it can, holds
-- it up and throws it. Returns how long that takes, or nil if there is none to be had.
function CombatService:AiHeart(
	character: Model,
	rootPart: BasePart,
	getAim: () -> Vector3?
): number?
	local thing = if self:_canAct(character) then GrabTarget.Heart(character) else nil
	if not thing or self._roundService:IsWinHeld() then
		return nil
	end
	local isLast = self:_holdLast(nil, thing)
	if not isLast and not self:_breakCore(nil, thing) then
		return nil
	end
	local function announce(result: any)
		result.accepted = true
		result.sequence = 0
		self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
	end
	local seconds = CarryRules.LiftSeconds + HeartRules.AiHoldSeconds
	local carried: Carried = {
		kind = GrabRules.Kind.Heart,
		readyAt = os.clock() + seconds,
		isLast = isLast,
	}
	self._carried[character] = carried
	announce({
		abilityId = "carLift",
		hitCount = 1,
		effectOrigin = thing.position,
		weapon = GrabRules.Kind.Heart,
	})
	task.delay(seconds, function()
		-- Once the round is over ClearHands decides.
		if self._carried[character] ~= carried or self._roundService:GetPhase() ~= "Active" then
			return
		end
		local aim = getAim()
		if aim and self:_canAct(character) then
			self._carried[character] = nil
			self:_throwCar(nil, character, rootPart, GrabRules.Kind.Heart, aim, announce)
		else
			self:DropCarried(character)
		end
	end)
	return seconds + 0.4
end

function CombatService:AiBeam(
	character: Model,
	rootPart: BasePart,
	getDirection: () -> Vector3?,
	seconds: number,
	windupSeconds: number?
)
	local userId = KaijuLocator.AiUserId
	local initialDir = getDirection() or rootPart.CFrame.LookVector
	local overbeam = self._hasEvolution and self._hasEvolution("siege_overbeam")
	local beamRange = Config.Combat.BeamRange
		* (if overbeam then Config.Combat.OverbeamRangeScale else 1)
	local aiBeamThreatId = publishThreat(
		"Beam",
		BeamAim.Throat(character, rootPart),
		initialDir,
		Config.Combat.BeamCastRadius,
		beamRange,
		seconds
	)
	self:_broadcastEffect(nil, userId, {
		accepted = true,
		abilityId = "beamStart",
		sequence = 0,
		hitCount = 0,
		effectSeconds = windupSeconds or 0,
	})
	if windupSeconds and windupSeconds > 0 then
		task.wait(windupSeconds)
	end
	local endsAt = os.clock() + seconds
	local swung = BeamAim.Within(rootPart.CFrame, initialDir)
	while os.clock() < endsAt and self:_canAct(character) do
		local wanted = getDirection()
		if not wanted then
			break
		end
		-- As heavy to swing as a player's.
		local direction = BeamAim.Swing(
			swung,
			BeamAim.Within(rootPart.CFrame, wanted),
			Config.Combat.BeamSampleIntervalSeconds
		)
		swung = direction
		updateThreatAim(aiBeamThreatId, BeamAim.Throat(character, rootPart), direction)
		local hitCount, origin, target = self:_castBeam(nil, character, rootPart, direction)
		self:_broadcastEffect(nil, userId, {
			accepted = true,
			abilityId = "beamTick",
			sequence = 0,
			hitCount = hitCount,
			effectOrigin = origin,
			effectTarget = target,
		})
		task.wait(Config.Combat.BeamSampleIntervalSeconds)
	end
	clearThreat(aiBeamThreatId)
	self:_broadcastEffect(
		nil,
		userId,
		{ accepted = true, abilityId = "beamEnd", sequence = 0, hitCount = 0 }
	)
end

function CombatService:_canAct(character: Model): boolean
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return self._roundService:GetPhase() == "Active"
		and character:IsDescendantOf(workspace)
		and humanoid ~= nil
		and humanoid.Health > 0
		and not WeakSpotContract.IsDown(character, workspace:GetServerTimeNow())
end

function CombatService:_onAbilityRequest(player: Player, payload: any)
	-- Never held back with the attacks: a lost one would leave it running.
	if type(payload) == "table" and payload.abilityId == "sprint" then
		if self._onSprint then
			self._onSprint(player, payload.on == true)
		end
		return
	end
	if not self:_consumeRateToken(player) then
		return
	end

	if typeof(payload) ~= "table" then
		return
	end

	local abilityId = payload.abilityId
	if abilityId == "broodOrder" then
		if self._onBroodOrder then
			self._onBroodOrder(player, payload.order)
		end
		return
	end
	local sequence = payload.sequence
	if typeof(sequence) ~= "number" or sequence % 1 ~= 0 or sequence < 1 then
		return
	end
	if
		KAIJU_ONLY[abilityId]
		and player.Character
		and WeakSpotContract.IsDown(player.Character, workspace:GetServerTimeNow())
	then
		return
	end
	if self._tauntService then
		if abilityId == TauntRules.Ability then
			self._tauntService:Request(player)
			return
		elseif abilityId ~= "guide" then
			-- Whatever else they are up to, the joke is over.
			self._tauntService:End(player)
		end
	end
	if NEEDS_HANDS[abilityId] then
		self:_emptyHand(player, player.Character)
	end
	if abilityId == "humanFire" then
		self:_performHumanFire(player, sequence, payload.aimDirection, payload.aimPoint)
	elseif abilityId == "weapon" then
		self:_chooseWeapon(player, payload.weapon)
	elseif abilityId == "basic" then
		self:_performBasicAttack(player, sequence, payload.aimDirection)
	elseif abilityId == "slam" then
		self:_performSlam(player, sequence)
	elseif abilityId == "charge" then
		self:_performCharge(player, sequence, payload.aimDirection)
	elseif abilityId == "beam" then
		self:_performBeam(player, sequence, payload.aimPoint, payload.locks)
	elseif abilityId == "beamAim" then
		self:_updateBeamAim(player, sequence, payload.aimPoint, payload.locks)
	elseif abilityId == "quake" then
		self:_performQuake(player, sequence)
	elseif abilityId == "power" then
		self:_performPower(player, sequence, payload.aimPoint)
	elseif abilityId == "barrage" then
		self:_performBarrage(player, sequence, payload.aimPoint, payload.locks)
	elseif abilityId == "leap" then
		self:_performLeap(player, sequence, payload.aimPoint)
	elseif abilityId == "brood" then
		self:_performBrood(player, sequence)
	elseif abilityId == "carGrab" then
		self:_performGrab(player, sequence, payload.car, payload.kind)
	elseif abilityId == "grab" then
		self:_performGrabThing(player, sequence, payload.id)
	elseif abilityId == "carThrow" then
		self:_performThrow(player, sequence, payload.aimPoint, payload.locks)
	elseif abilityId == RoarRules.Ability then
		self:_performRoar(player, sequence)
	elseif abilityId == "guide" then
		self._turretService:GuideHandRockets(player, payload.aimPoint)
	end
end

function CombatService:_applyContactDamage()
	if self._roundService:GetPhase() ~= "Active" then
		return
	end

	for _, body in self:_kaijuBodies() do
		local character, rootPart = body.character, body.rootPart
		local hull = character:FindFirstChild("KaijuContactHull")
		if not hull or not hull:IsA("BasePart") then
			continue
		end

		local overlapParams = OverlapParams.new()
		overlapParams.CollisionGroup = PlayerRole.CollisionGroup.KaijuDamageQuery
		overlapParams.FilterType = Enum.RaycastFilterType.Exclude
		overlapParams.FilterDescendantsInstances = { character }
		local querySize = hull.Size + Config.MixedScale.ContactQueryPadding
		local seen = {} :: { [Player]: boolean }
		for _, part in workspace:GetPartBoundsInBox(hull.CFrame, querySize, overlapParams) do
			local humanPlayer, humanoid, humanCharacter = findPlayerCharacterFromPart(part)
			if
				not humanPlayer
				or not humanoid
				or not humanCharacter
				or seen[humanPlayer]
				or not PlayerRole.IsHuman(humanPlayer)
				or humanoid.Health <= 0
				-- Its feet do not get anybody who is on its back, or flying past it.
				or ClimbRules.IsOn(humanCharacter)
				or humanCharacter:GetAttribute(LaunchRules.FlungAttribute) ~= nil
			then
				continue
			end
			seen[humanPlayer] = true
			local now = os.clock()
			if
				now - (self._lastContactDamage[humanPlayer] or -math.huge)
				< Config.MixedScale.ContactDamageCooldownSeconds
			then
				continue
			end
			self._lastContactDamage[humanPlayer] = now
			-- Walking, it nudges them aside. Running, it sends them flying.
			local runs = character:GetAttribute(KaijuSprint.Attribute) == true
			Launch.Strike(
				humanCharacter,
				humanoid,
				Config.MixedScale.ContactDamage,
				rootPart.Position,
				if runs then "Ram" else "Kick",
				rootPart.CFrame.LookVector
			)
			if runs then
				continue
			end

			local humanRoot = humanCharacter:FindFirstChild("HumanoidRootPart")
			if
				humanRoot
				and humanRoot:IsA("BasePart")
				and humanoid.Health > 0
				-- As good as knocked out, and on their way (Launch).
				and humanCharacter:GetAttribute(LaunchRules.FlungAttribute) == nil
			then
				local away = humanRoot.Position - rootPart.Position
				local horizontalAway = Vector3.new(away.X, 0, away.Z)
				if horizontalAway.Magnitude < 0.01 then
					horizontalAway =
						Vector3.new(rootPart.CFrame.LookVector.X, 0, rootPart.CFrame.LookVector.Z)
				end
				local velocity = horizontalAway.Unit
						* Config.MixedScale.ContactKnockbackHorizontalSpeed
					+ Vector3.new(0, Config.MixedScale.ContactKnockbackVerticalSpeed, 0)
				if velocity.Magnitude > Config.MixedScale.MaximumContactVelocity then
					velocity = velocity.Unit * Config.MixedScale.MaximumContactVelocity
				end
				humanRoot.AssemblyLinearVelocity = velocity
			end
		end
	end
end

-- Low-rise buildings crumble under a walking kaiju. The server finds them, so a
-- client can never nominate what it stepped on.
-- On a rampage nothing in the way holds a kaiju up. A wall it is leaning on has stopped it
-- already, so then it is the way it faces that counts.
function CombatService:_stomp(body: KaijuBody, velocity: Vector3)
	local character, rootPart, player = body.character, body.rootPart, body.player
	local rage = Config.Rampage
	local facing = rootPart.CFrame.LookVector * Vector3.new(1, 0, 1)
	local ahead = if velocity.Magnitude > 4 then velocity.Unit else aimOr(Vector3.zAxis, facing)
	local size = rage.StompSize * KaijuForm.Of(character).scale
	local place = CFrame.lookAlong(rootPart.Position + ahead * 8, ahead)
	local overlapParams = OverlapParams.new()
	overlapParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { character }
	local stomped = 0
	local seen = {} :: { [any]: boolean }
	for _, part in workspace:GetPartBoundsInBox(place, size, overlapParams) do
		if stomped >= rage.StompsPerStep then
			break
		elseif
			self._modularDestructionService
			and CollectionService:HasTag(part, ModularDestructibleContract.ChunkTag)
		then
			if self._modularDestructionService:DamageChunk(part, ahead, player) then
				stomped += 1
			end
			continue
		end
		local vehicleId = findTargetId(part)
		if vehicleId and not seen[vehicleId] then
			seen[vehicleId] = true
			self:_hitTouched(
				part,
				vehicleId,
				rage.StompVehicleDamage,
				Config.Combat.ChargeFlierShare
			)
		end
		local structure = findDestructible(part)
		if
			structure
			and not seen[structure]
			and RampageRules.GivesWay(
				structure:GetAttribute(DestructibleContract.Attribute.StructureId)
			)
		then
			seen[structure] = true
			if
				self._destructionService:Damage(player, structure, rage.StompDamage, {
					attackType = "Charge",
					position = part.Position,
					by = "Fists",
					isWaste = true,
				})
			then
				stomped += 1
			end
		end
	end
	self:_damageTurretsInBox(character, place, size, rage.StompTurretDamage)
end

-- A running kaiju does not go round a tank. Whatever is in front of it slides off to the
-- side with its crew seeing stars.
function CombatService:_ram(body: KaijuBody, way: Vector3)
	local ram, now = BlowRules.Ram, os.clock()
	local from, scale = body.rootPart.Position, KaijuForm.Of(body.character).scale
	for _, target in self._enemyService:GetTargets() do
		local model = target.character
		if
			target.team ~= PlayerRole.Human
			or not model
			or not CollectionService:HasTag(model, VehicleContract.Tag)
			or isFlier(model)
			or GrabTarget.IsTaken(model)
			or now - (self._rammedAt[model] or -math.huge) < ram.RestSeconds
		then
			continue
		end
		local at = model:GetPivot().Position
		local push = BlowRules.Rammed(at - from, way, scale)
		if not push then
			continue
		end
		self._rammedAt[model] = now
		self._enemyService:Stun(target.id, ram.StunSeconds)
		VehicleShove.Push(model, push, ram.Slide, ram.SlideSeconds)
		self._enemyService:Damage(target.id, ram.Damage * self:_vehicleMultiplier())
		local result = {
			accepted = true,
			abilityId = "ram",
			sequence = 0,
			hitCount = 1,
			effectOrigin = from,
			effectTarget = at,
		}
		if body.player then
			self:_sendResult(body.player, result)
		else
			self:_broadcastEffect(nil, KaijuLocator.AiUserId, result)
		end
	end
end

function CombatService:_applyTrample()
	if self._roundService:GetPhase() ~= "Active" then
		return
	end
	for _, body in self:_kaijuBodies() do
		local character, rootPart, player = body.character, body.rootPart, body.player
		local velocity = rootPart.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		local legs = rootPart.Position.Y - feetOf(character, rootPart).Y
		if player and not groundBelow(rootPart, legs + BlowRules.Slam.Clearance, character) then
			self._airborneAt[character] = os.clock()
		end
		local runs = character:GetAttribute(KaijuSprint.Attribute) == true
			and velocity.Magnitude > KaijuSprint.Moving
		if runs then
			self:_ram(body, velocity.Unit)
		end
		if self._rampageService and self._rampageService:IsRaging() then
			self:_stomp(body, velocity)
			continue
		elseif velocity.Magnitude < 4 then
			continue
		end
		local overlapParams = OverlapParams.new()
		overlapParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
		overlapParams.FilterType = Enum.RaycastFilterType.Exclude
		overlapParams.FilterDescendantsInstances = { character }
		local scale = KaijuForm.Of(character).scale
		local crushed = 0
		local seen = {} :: { [Model]: boolean }
		for _, part in
			workspace:GetPartBoundsInBox(
				-- However tall it is, whatever stands no higher than its ankles goes down.
				CFrame.new(
					rootPart.Position
						+ velocity.Unit * 6
						- Vector3.new(0, ANKLE_HEIGHT * (scale - 1), 0)
				),
				Config.Combat.TrampleSize
					* scale
					* (
						if runs
							then Vector3.new(BlowRules.Ram.Wider, 1, BlowRules.Ram.Wider)
							else Vector3.one
					),
				overlapParams
			)
		do
			local structure = findDestructible(part)
			if
				structure
				and not seen[structure]
				and structure:GetAttribute(CityState.CrushableAttribute) == true
			then
				seen[structure] = true
				if
					self._destructionService:Damage(
						player,
						structure,
						Config.Combat.TrampleDamage,
						{
							attackType = "Charge",
							position = part.Position,
							normal = Vector3.yAxis,
							by = "Fists",
						}
					)
				then
					crushed += 1
					if
						crushed
						>= (
							if runs
								then BlowRules.Ram.Tramples
								else Config.Combat.MaximumTramplesPerStep
						)
					then
						break
					end
				end
			end
		end
	end
end

function CombatService:Start()
	table.insert(
		self._connections,
		self._abilityRequestRemote.OnServerEvent:Connect(function(player, payload)
			self:_onAbilityRequest(player, payload)
		end)
	)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(deltaTime)
			self:_pulse(os.clock())
			self._trampleAccumulator += deltaTime
			if self._trampleAccumulator >= Config.Combat.TrampleIntervalSeconds then
				self._trampleAccumulator = 0
				self:_applyTrample()
			end
			self:_watchVehicles(os.clock())
			self._contactAccumulator += deltaTime
			if self._contactAccumulator < Config.MixedScale.ContactQueryIntervalSeconds then
				return
			end
			self._contactAccumulator %= Config.MixedScale.ContactQueryIntervalSeconds
			self:_applyContactDamage()
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._rateStates[player] = nil
			self._lastContactDamage[player] = nil
			self._beamSessions[player] = nil
		end)
	)
end

function CombatService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._rateStates)
	table.clear(self._lastContactDamage)
	table.clear(self._beamSessions)
	table.clear(self._carried)
	clearThreat(nil)
	self._contactAccumulator = 0
end

return CombatService
