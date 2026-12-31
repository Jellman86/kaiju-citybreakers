--!strict

-- Pure tactical and strategic brain for the computer-run kaiju.
-- Takes a plain snapshot of the world and returns a single decision table; uses
-- no Roblox services so it can be exercised directly outside Studio.

export type Special = "Beam" | "Quake"
export type Phase = "Confident" | "Angry" | "Desperate"
export type ActionKind =
	"Move"
	| "Smash"
	| "Charge"
	| "Beam"
	| "Quake"
	| "Barrage"
	| "CallOut"
	| "Roar"
	| "Hold"
export type TacticMode =
	"Travel"
	| "TownRaid"
	| "Rampage"
	| "CoreAssault"
	| "EngageThreat"
	| "ToppleSupport"
	| "Strafe"
	| "Cover"
	| "Flank"
	| "GuardWeakSpot"
	| "Feint"
	| "CallOut"
	| "Flee"
	| "Rest"
	| "Return"

export type FocusKind = "Building" | "Turret" | "Vehicle" | "Commander" | "Core" | "Travel"

export type MindConfig = {
	WalkSpeed: number,
	ThinkIntervalSeconds: number,
	SmashIntervalSeconds: number,
	BeamCooldownSeconds: number,
	QuakeCooldownSeconds: number,
	BeamSeconds: number,
	BeamWindupSeconds: number,
	BeamSweepRate: number,
	BeamMaxLeadSeconds: number,
	BeamReactionLagSeconds: number,
	BeamAimErrorRadians: number,
	ChargeAimErrorRadians: number,
	ChargeCooldownSeconds: number,
	TurretNoticeRange: number,
	CommanderNoticeRange: number,
	CallOutRange: number,
	CallOutGrudge: number,
	CallOutSeconds: number,
	CallOutCooldownSeconds: number,
	CommanderAttackCooldownSeconds: number,
	SoloCommanderCooldownMultiplier: number,
	RampageSeconds: number,
	RampageStops: number,
	TownRampageSeconds: number,
	MaxCityRampageSeconds: number,
	HurrySeconds: number,
	PhaseAngryHealthFraction: number,
	PhaseDesperateHealthFraction: number,
	PhaseHysteresisFraction: number,
	AngryCooldownMultiplier: number,
	DesperateCooldownMultiplier: number,
	SoloDifficultyScale: number,
	MaxDifficultyScale: number,
	ThreatDpsWeight: number,
	ThreatBurstWeight: number,
	ThreatDamageMemoryWeight: number,
	DamageMemoryHalfLifeSeconds: number,
	ThreatPilotedMultiplier: number,
	ThreatLowHealthMultiplier: number,
	ThreatDistanceScale: number,
	FocusCommitSeconds: number,
	FocusStickinessMultiplier: number,
	FocusPreemptRatio: number,
	FinishCoreHealthFraction: number,
	CoreFinishScore: number,
	CoreBaseScore: number,
	CoreUrgencyPerSecond: number,
	RampageBuildingScore: number,
	TravelBaseScore: number,
	CityDistancePenalty: number,
	CityDefencePenalty: number,
	CityCommanderPenalty: number,
	CityDamagedCoreWeight: number,
	CityFinishCoreBonus: number,
	CityAbandonedPenalty: number,
	CityScoreRandomness: number,
	RetreatWindowSeconds: number,
	RetreatDamageFraction: number,
	PressureDamageFraction: number,
	PressureThreatBoost: number,
	HuntPaceBoost: number,
	HeavyCrossfireDps: number,
	AbandonedCityCooldownSeconds: number,
	AbandonCooldownSeconds: number,
	FlankDurationSeconds: number,
	CoverMinBuildingHeight: number,
	CoverDurationSeconds: number,
	CoverCooldownSeconds: number,
	QuakeImmediateThreshold: number,
	QuakeMaxHoldSeconds: number,
	StrafeFlipSeconds: number,
	FeintCooldownSeconds: number,
	FeintDurationSeconds: number,
	WeakSpotReactionCooldownSeconds: number,
	WeakSpotGuardSeconds: number,
	-- Combat reach constants passed in from Config.Combat (optional defaults).
	BeamRange: number?,
	StrikeReach: number?,
	QuakeInnerRadius: number?,
	QuakeOuterRadius: number?,
}

export type CityObs = {
	cityId: string,
	position: Vector3,
	-- The middle of it, where `position` is one building out of many.
	center: Vector3?,
	radius: number,
	coreHealth: number,
	coreMaxHealth: number,
	coreState: string,
	perk: string,
	coreStructureId: string?,
	-- The power station that still holds up its shield, if any: that goes first.
	station: { position: Vector3, structureId: string, left: number? }?,
	-- The middle of its streets, which the core may stand some way from, and places just
	-- outside them to come in from (Refuges).
	middle: Vector3?,
	sides: { Vector3 }?,
	defencePower: number,
	commanderCount: number,
	-- Somebody who has never seen a kaiju is waiting for it here.
	isExpected: boolean?,
}

export type TownObs = {
	position: Vector3,
	standingBuildings: number,
}

export type ThreatObs = {
	id: string,
	kind: "Turret" | "Vehicle" | "Commander",
	subKind: string,
	position: Vector3,
	velocity: Vector3,
	radius: number,
	health: number,
	maxHealth: number,
	dps: number,
	burstDamage: number,
	range: number,
	tier: number,
	isPiloted: boolean,
	isAirborne: boolean,
	altitudeOffset: number,
	supportStructureId: string?,
	supportPosition: Vector3?,
	supportRadius: number?,
	recentlyFiredAtKaiju: boolean,
	hasSpawnShield: boolean,
	cityId: string?,
	-- Whether anything stands between it and a commander far away.
	inSight: boolean?,
	-- A commander who has just made a fool of it: how much it wants them for that, against
	-- the scores of everything else here.
	pull: number?,
}

export type BuildingObs = {
	id: string,
	position: Vector3,
	radius: number,
	height: number,
	isCore: boolean,
	cityId: string?,
}

export type WeakSpotEvent = {
	spotId: string,
	shooterPosition: Vector3?,
	shooterId: string?,
	broken: boolean,
	at: number,
}

export type DamageSourceObs = {
	id: string,
	amount: number,
}

export type CooldownsObs = {
	smashReadyAt: number,
	specialReadyAt: number,
	chargeReadyAt: number,
	commanderReadyAt: number,
	-- Its thrown rocks, for a kaiju without a beam.
	powerReadyAt: number?,
}

export type Observation = {
	now: number,
	dt: number,
	position: Vector3,
	forward: Vector3,
	health: number,
	maxHealth: number,
	roundTimeLeft: number?,
	isBusy: boolean,
	isStaggered: boolean,
	isSlowed: boolean,
	weakSpotEvent: WeakSpotEvent?,
	recentDamage: number,
	recentDamageSources: { DamageSourceObs }?,
	commanderCount: number,
	activeTurretCount: number,
	cooldowns: CooldownsObs,
	cities: { CityObs },
	towns: { TownObs }?,
	-- Not evolved yet, so nothing it does gets through to a power station.
	isYoung: boolean?,
	threats: { ThreatObs },
	buildings: { BuildingObs },
	-- Where it could go to be left alone (Refuges).
	refuges: { { id: string, kind: string, position: Vector3 } }?,
}

export type Decision = {
	action: ActionKind,
	mode: TacticMode,
	phase: Phase,
	phaseChanged: boolean,
	roar: boolean,
	moveTarget: Vector3?,
	moveDirection: Vector3,
	usePathfinder: boolean,
	facing: Vector3,
	aimPosition: Vector3,
	aimTargetId: string?,
	sweepTargetIds: { string },
	focusKind: FocusKind,
	focusId: string?,
	targetCityId: string?,
	cooldownScale: number,
	chargeCooldownScale: number,
	-- Walking speed for this move. Above 1 while it runs down whoever is hurting it.
	paceScale: number,
	aimErrorRadians: number,
	aimLeadSeconds: number,
	reactionLagSeconds: number,
	beamDurationSeconds: number,
	attackedCommander: boolean,
	-- Set while it stares somebody down, with how long they have.
	calledOutId: string?,
	callOutSeconds: number,
	-- "Running", "Resting" or "Returning" while it has had enough (KaijuRetreat), and the
	-- share of its health that it does not heal past meanwhile.
	retreat: string?,
	healsUpTo: number?,
}

type CallOut = {
	id: string,
	position: Vector3,
	answerBy: number,
}

type Candidate = {
	id: string,
	kind: FocusKind,
	mode: TacticMode,
	position: Vector3,
	aimPosition: Vector3,
	radius: number,
	altitudeOffset: number,
	score: number,
	threat: ThreatObs?,
	isCore: boolean,
}

type DamageEntry = {
	at: number,
	amount: number,
}

local HORIZONTAL = Vector3.new(1, 0, 1)
local DEFAULT_FORWARD = Vector3.new(0, 0, -1)
local DEFAULT_STRIKE_REACH = 40
local DEFAULT_BEAM_RANGE = 480
local DEFAULT_QUAKE_INNER = 74
local DEFAULT_QUAKE_OUTER = 104
-- How far above its own middle it can hit things: a little less than CombatService
-- does, so that it never swings at a gunship hovering just out of reach. Attacks go
-- further up for whatever is flying than for a gun on a roof; see AirReach.
-- As good as another map away.
local LEFT_TOWN_COST = 20000
-- And past the guns of a city it is not strong enough for.
local PAST_GUNS_COST = 6000
local GUN_REACH = 260
-- How much of its mind a far-off gun gets while there is a town to be eaten.
local FEEDING_CALM = 0.3
local FEEDING_REACH = 150
-- How much more it wants the guns that it has come back for.
local GRUDGE_PULL = 1.8
local QUAKE_CEILING, QUAKE_AIR_CEILING = 66, 118
local SMASH_CEILING, SMASH_AIR_CEILING = 35, 50
local CHARGE_CEILING = 25
local PATHFIND_THRESHOLD = 110
-- How much of holding a city is its core, and the rest its power station.
local CORE_PART = 0.6
local RAMPAGE_BUILDING_RANGE = 190
local CITY_ANNOUNCE_DISTANCE = 330

local function isUnder(threat: ThreatObs, ceiling: number, airCeiling: number): boolean
	return threat.altitudeOffset < (if threat.isAirborne then airCeiling else ceiling)
end

local function focusUnder(focus: any, ceiling: number, airCeiling: number): boolean
	if focus.threat then
		return isUnder(focus.threat, ceiling, airCeiling)
	end
	return focus.altitudeOffset < ceiling
end

local KaijuMind = {}
KaijuMind.__index = KaijuMind

export type Mind = typeof(setmetatable(
	{} :: {
		_kindId: string,
		_special: Special,
		_cfg: MindConfig,
		_rngState: number,
		_phase: Phase,
		_roaredAngry: boolean,
		_roaredDesperate: boolean,
		_phaseRoarReadyAt: number,
		_damageWindow: { DamageEntry },
		_sourceMemory: { [string]: number },
		_targetCityId: string?,
		_cityStage: "Town" | "Rampage" | "Core",
		_visitedTown: boolean,
		_townTargetPos: Vector3?,
		-- The last town it gave up on.
		_leftTown: Vector3?,
		_townDeadline: number?,
		_rampagePoints: { Vector3 },
		_rampageIndex: number,
		_rampageDeadline: number?,
		_cityStartedAt: number,
		_coreStageStartedAt: number?,
		_abandonedCities: { [string]: number },
		_abandonCooldownUntil: number,
		_announcedCities: { [string]: boolean },
		_announcedTown: boolean,
		_flankAngle: number,
		_flankUntil: number,
		_flankWaypoint: Vector3?,
		_coverUntil: number,
		_coverPosition: Vector3?,
		_coverCooldownUntil: number,
		_guardUntil: number,
		_guardFacing: Vector3,
		_guardMove: Vector3,
		_lastWeakSpotEventAt: number,
		_weakSpotReactReadyAt: number,
		_wasStaggered: boolean,
		_postStaggerUntil: number,
		_focusId: string?,
		_focusCommitUntil: number,
		_quakeWaitingSince: number?,
		_strafeSign: number,
		_nextStrafeFlipAt: number,
		_feintUntil: number,
		_feintSign: number,
		_feintCooldownUntil: number,
		_weaveSign: number,
		_nextWeaveFlipAt: number,
		_callOut: CallOut?,
		_nextCallOutAt: number,
		-- Runs from a fight that is lost and comes back to it. None, and it never does.
		_retreat: any,
		-- What was done to it since KaijuRetreat last had a look, which it does not have in the
		-- middle of an attack.
		_missed: { lost: number, hurt: { DamageSourceObs }, wasBusy: boolean },
		_blowAt: { id: string, by: number }?,
		_nextBlowAt: number,
		-- The guns it has come back for.
		_grudge: { [string]: boolean },
	},
	KaijuMind
))

local function isFinite(value: number): boolean
	return value == value and value > -math.huge and value < math.huge
end

local function finiteNumber(value: number?, fallback: number): number
	if type(value) == "number" and isFinite(value) then
		return value
	end
	return fallback
end

local function finiteVector(value: Vector3?, fallback: Vector3): Vector3
	if
		typeof(value) == "Vector3"
		and isFinite(value.X)
		and isFinite(value.Y)
		and isFinite(value.Z)
	then
		return value
	end
	return fallback
end

local function flat(v: Vector3): Vector3
	return v * HORIZONTAL
end

local function safeUnitFlat(v: Vector3, fallback: Vector3): Vector3
	local f = Vector3.new(v.X, 0, v.Z)
	local mag = f.Magnitude
	if not isFinite(mag) or mag < 1e-4 then
		return fallback
	end
	return f / mag
end

local function rotateY(v: Vector3, radians: number): Vector3
	local c = math.cos(radians)
	local s = math.sin(radians)
	return Vector3.new(v.X * c - v.Z * s, 0, v.X * s + v.Z * c)
end

-- Pure deterministic LCG so simulations reproduce identically in Roblox and Lune.
function KaijuMind:_nextRandom(minVal: number?, maxVal: number?): number
	self._rngState = (self._rngState * 48271) % 2147483647
	local u = self._rngState / 2147483647
	local lo = minVal or 0
	local hi = maxVal or 1
	return lo + (hi - lo) * u
end

-- `retreat` is a KaijuRetreat, or nothing for one that stays until the end.
function KaijuMind.new(
	kindId: string,
	special: Special,
	config: MindConfig,
	seed: number?,
	retreat: any?
): Mind
	local initialSeed = math.floor(math.abs(finiteNumber(seed, 13371))) % 2147483646
	if initialSeed <= 0 then
		initialSeed = 13371
	end
	local self = setmetatable({
		_kindId = kindId,
		_special = special,
		_cfg = config,
		_rngState = initialSeed,
		_phase = "Confident" :: Phase,
		_roaredAngry = false,
		_roaredDesperate = false,
		_phaseRoarReadyAt = -math.huge,
		_damageWindow = {} :: { DamageEntry },
		_sourceMemory = {} :: { [string]: number },
		_targetCityId = nil :: string?,
		_cityStage = "Rampage" :: "Town" | "Rampage" | "Core",
		_visitedTown = false,
		_townTargetPos = nil :: Vector3?,
		_leftTown = nil :: Vector3?,
		_townDeadline = nil :: number?,
		_rampagePoints = {} :: { Vector3 },
		_rampageIndex = 1,
		_rampageDeadline = nil :: number?,
		_cityStartedAt = 0,
		_coreStageStartedAt = nil :: number?,
		_abandonedCities = {} :: { [string]: number },
		_abandonCooldownUntil = 0,
		_announcedCities = {} :: { [string]: boolean },
		_announcedTown = false,
		_flankAngle = 0,
		_flankUntil = 0,
		_flankWaypoint = nil :: Vector3?,
		_coverUntil = 0,
		_coverPosition = nil :: Vector3?,
		_coverCooldownUntil = 0,
		_guardUntil = 0,
		_guardFacing = DEFAULT_FORWARD,
		_guardMove = Vector3.zero,
		_lastWeakSpotEventAt = -math.huge,
		_weakSpotReactReadyAt = 0,
		_wasStaggered = false,
		_postStaggerUntil = 0,
		_focusId = nil :: string?,
		_focusCommitUntil = 0,
		_quakeWaitingSince = nil :: number?,
		_strafeSign = 1,
		_nextStrafeFlipAt = 0,
		_feintUntil = 0,
		_feintSign = 1,
		_feintCooldownUntil = 0,
		_weaveSign = 1,
		_nextWeaveFlipAt = 0,
		_callOut = nil :: CallOut?,
		_nextCallOutAt = 0,
		_retreat = retreat,
		_missed = { lost = 0, hurt = {} :: { DamageSourceObs }, wasBusy = false },
		_blowAt = nil :: { id: string, by: number }?,
		_nextBlowAt = 0,
		_grudge = {} :: { [string]: boolean },
	}, KaijuMind)
	-- Warm up the generator once so small seeds diverge immediately.
	for _ = 1, 5 do
		self:_nextRandom()
	end
	self._strafeSign = if self:_nextRandom() < 0.5 then 1 else -1
	self._weaveSign = -self._strafeSign
	return self
end

function KaijuMind:GetPhase(): Phase
	return self._phase
end

function KaijuMind:GetTargetCityId(): string?
	return self._targetCityId
end

function KaijuMind:GetFocusId(): string?
	return self._focusId
end

-- For trying it out: it has had enough at the next look.
function KaijuMind:ForceRetreat()
	if self._retreat then
		self._retreat:Force()
	end
end

function KaijuMind:_computeDifficultyScale(obs: Observation): number
	local cfg = self._cfg
	local commanders = math.max(0, math.floor(finiteNumber(obs.commanderCount, 1)))
	local turrets = math.max(0, math.floor(finiteNumber(obs.activeTurretCount, 0)))
	local base: number
	if commanders <= 0 then
		-- Solo AI-defended city: steady mid-range pace.
		base = 0.9
	elseif commanders == 1 then
		-- Lone human defender: start forgiving so a beginner has a fair fight.
		base = cfg.SoloDifficultyScale
	elseif commanders == 2 then
		base = 0.94
	elseif commanders == 3 then
		base = 1.05
	else
		base = cfg.MaxDifficultyScale
	end
	local turretBoost = math.clamp((turrets - 4) * 0.015, -0.04, 0.12)
	-- Keep a lone beginner with few turrets gentle.
	if commanders == 1 and turrets <= 3 then
		turretBoost = math.min(turretBoost, 0)
	end
	return math.clamp(base + turretBoost, cfg.SoloDifficultyScale, cfg.MaxDifficultyScale)
end

function KaijuMind:_updateDamageHistory(
	obs: Observation,
	now: number,
	dt: number,
	maxHealth: number
): number
	local cfg = self._cfg
	local recent = math.max(0, finiteNumber(obs.recentDamage, 0))
	if recent > 0 then
		table.insert(self._damageWindow, { at = now, amount = recent })
	end
	local cutoff = now - cfg.RetreatWindowSeconds
	local kept = 0
	local total = 0
	for index = 1, #self._damageWindow do
		local entry = self._damageWindow[index]
		if entry.at >= cutoff then
			kept += 1
			self._damageWindow[kept] = entry
			total += entry.amount
		end
	end
	for index = #self._damageWindow, kept + 1, -1 do
		self._damageWindow[index] = nil
	end

	local halfLife = math.max(0.5, cfg.DamageMemoryHalfLifeSeconds)
	local decay = math.exp(-dt * 0.693147 / halfLife)
	for id, value in self._sourceMemory do
		local nextVal = value * decay
		if nextVal < 0.5 then
			self._sourceMemory[id] = nil
		else
			self._sourceMemory[id] = nextVal
		end
	end
	if obs.recentDamageSources then
		for _, source in obs.recentDamageSources do
			local amount = finiteNumber(source.amount, 0)
			if type(source.id) == "string" and source.id ~= "" and amount > 0 then
				self._sourceMemory[source.id] = (self._sourceMemory[source.id] or 0) + amount
			end
		end
	end

	return if maxHealth > 0 then total / maxHealth else 0
end

function KaijuMind:_updatePhase(healthFraction: number, now: number): (boolean, boolean)
	local cfg = self._cfg
	local prevPhase = self._phase
	local phaseChanged = false
	local shouldRoar = false

	-- Hysteresis upward when healed by a core collapse, without roaring.
	if self._phase == "Desperate" then
		if healthFraction >= cfg.PhaseDesperateHealthFraction + cfg.PhaseHysteresisFraction then
			self._phase = "Angry"
			self._roaredDesperate = false
		end
	elseif self._phase == "Angry" then
		if healthFraction >= cfg.PhaseAngryHealthFraction + cfg.PhaseHysteresisFraction then
			self._phase = "Confident"
			self._roaredAngry = false
		end
	end

	-- Downward phase escalations roar so commanders immediately read the shift.
	if healthFraction <= cfg.PhaseDesperateHealthFraction then
		if self._phase ~= "Desperate" then
			self._phase = "Desperate"
			phaseChanged = true
			if not self._roaredDesperate and now >= self._phaseRoarReadyAt then
				self._roaredDesperate = true
				self._phaseRoarReadyAt = now + 6
				shouldRoar = true
			end
		end
	elseif healthFraction <= cfg.PhaseAngryHealthFraction then
		if self._phase == "Confident" then
			self._phase = "Angry"
			phaseChanged = true
			if not self._roaredAngry and now >= self._phaseRoarReadyAt then
				self._roaredAngry = true
				self._phaseRoarReadyAt = now + 6
				shouldRoar = true
			end
		end
	end

	if self._phase ~= prevPhase then
		phaseChanged = true
	end
	return phaseChanged, shouldRoar
end

function KaijuMind:_findCity(cities: { CityObs }, cityId: string?): CityObs?
	if not cityId then
		return nil
	end
	for _, city in cities do
		if city.cityId == cityId and city.coreState ~= "Destroyed" then
			return city
		end
	end
	return nil
end

function KaijuMind:_aliveCities(cities: { CityObs }): { CityObs }
	local alive = {} :: { CityObs }
	for _, city in cities do
		if city.coreState ~= "Destroyed" then
			table.insert(alive, city)
		end
	end
	return alive
end

-- What is left of the round for the city it is at, if every other one is to get its share.
function KaijuMind:_timeForThis(obs: Observation): number?
	local left = obs.roundTimeLeft
	if left == nil then
		return nil
	end
	local others = math.max(0, #self:_aliveCities(obs.cities) - 1)
	return left - others * self._cfg.HurrySeconds
end

-- Whether it has to get on: with several cities to break, long before the last minutes.
function KaijuMind:_isHurried(obs: Observation): boolean
	local left = self:_timeForThis(obs)
	return left ~= nil and left < self._cfg.HurrySeconds
end

-- More than guns, distance and chance come to between them.
local EXPECTED_BONUS = 250

function KaijuMind:_scoreCity(
	city: CityObs,
	position: Vector3,
	aliveCount: number,
	activeTurretCount: number,
	isFirstCity: boolean,
	now: number
): number
	local cfg = self._cfg
	local dist = flat(city.position - position).Magnitude
	local maxHp = math.max(1, finiteNumber(city.coreMaxHealth, 600))
	local hp = math.clamp(finiteNumber(city.coreHealth, maxHp), 0, maxHp)
	local ratio = hp / maxHp

	local score = 100
	-- Distance matters less from the central volcano so the opening city varies.
	local distScale = if isFirstCity then 0.35 else 1.0
	score -= dist * cfg.CityDistancePenalty * distScale
	score -= finiteNumber(city.defencePower, 0) * cfg.CityDefencePenalty
	score -= finiteNumber(city.commanderCount, 0) * cfg.CityCommanderPenalty
	score += (1 - ratio) * cfg.CityDamagedCoreWeight
	if ratio <= cfg.FinishCoreHealthFraction then
		score += cfg.CityFinishCoreBonus
	end

	-- Subtle strategic preference for high-leverage global perks.
	if city.perk == "AegisShield" and aliveCount > 1 then
		score += 18
	elseif city.perk == "TurretOvercharge" and activeTurretCount >= 4 then
		score += 14
	end

	local abandonedUntil = self._abandonedCities[city.cityId] or 0
	if abandonedUntil > now and aliveCount > 1 and ratio > cfg.FinishCoreHealthFraction then
		score -= cfg.CityAbandonedPenalty
	end

	if city.isExpected then
		score += EXPECTED_BONUS
	end

	local spread = if isFirstCity then cfg.CityScoreRandomness * 2.2 else cfg.CityScoreRandomness
	score += self:_nextRandom(-spread, spread)
	return score
end

-- Whether the way from one place to another leads within reach of a city's guns.
local function passesBy(from: Vector3, to: Vector3, city: CityObs): boolean
	local way = flat(to - from)
	local middle = flat((city.center or city.position) - from)
	local along = math.clamp(middle:Dot(way) / math.max(1, way:Dot(way)), 0, 1)
	return (middle - way * along).Magnitude < finiteNumber(city.radius, 320) + GUN_REACH
end

function KaijuMind:_planCity(obs: Observation, city: CityObs, position: Vector3, now: number)
	local cfg = self._cfg
	self._targetCityId = city.cityId
	self._cityStartedAt = now
	self._coreStageStartedAt = nil
	self._townTargetPos = nil
	self._townDeadline = nil
	table.clear(self._rampagePoints)
	self._rampageIndex = 1
	self._rampageDeadline = nil

	local maxHp = math.max(1, finiteNumber(city.coreMaxHealth, 600))
	local coreRatio = math.clamp(finiteNumber(city.coreHealth, maxHp), 0, maxHp) / maxHp

	local startPos = position
	-- Visit one town along the route on the opening march if not a long detour.
	if
		(obs.isYoung or not self._visitedTown)
		and coreRatio > cfg.FinishCoreHealthFraction
		and obs.towns
	then
		self._visitedTown = true
		local directDist = flat(city.position - position).Magnitude
		local bestTown: Vector3? = nil
		-- Until it has evolved there is nothing to be had in a city, however far a town is.
		local bestTrip = if obs.isYoung then math.huge else directDist * 1.4
		for _, town in obs.towns do
			if town.standingBuildings > 0 then
				-- And then the nearest one is best, wherever it wants to go afterwards.
				local trip = flat(town.position - position).Magnitude
						* (if obs.isYoung then 2 else 1)
					+ flat(city.position - town.position).Magnitude
				-- Back to one it gave up on only if there is no other.
				if town.position == self._leftTown then
					trip += LEFT_TOWN_COST
				end
				if obs.isYoung and passesBy(position, town.position, city) then
					trip += PAST_GUNS_COST
				end
				if trip < bestTrip then
					bestTown = town.position
					bestTrip = trip
				end
			end
		end
		if bestTown then
			self._townTargetPos = bestTown
			self._cityStage = "Town"
			startPos = bestTown
		end
	end

	-- Determine rampage stops: skip rampage when core is already near collapse
	-- or when time is running short.
	local stopCount = cfg.RampageStops
	if coreRatio <= cfg.FinishCoreHealthFraction then
		stopCount = 0
	elseif self._phase == "Desperate" or self:_isHurried(obs) then
		stopCount = math.min(stopCount, 1)
	elseif self._phase == "Angry" then
		stopCount = math.min(stopCount, 2)
	end

	local middle = city.center or city.position
	local approach = safeUnitFlat(startPos - middle, DEFAULT_FORWARD)
	self._flankAngle = math.atan2(approach.Z, approach.X)
	local radius = math.max(120, finiteNumber(city.radius, 320))
	for stop = 1, stopCount do
		local frac = if stopCount > 1 then (stop - 1) / (stopCount - 1) else 0
		local reach = radius * (0.76 - 0.46 * frac)
		local swing = math.rad(self:_nextRandom(-46, 46))
		local stopDir = rotateY(approach, swing)
		table.insert(self._rampagePoints, middle + stopDir * reach)
	end

	if self._townTargetPos then
		self._cityStage = "Town"
	elseif #self._rampagePoints > 0 then
		self._cityStage = "Rampage"
	else
		self._cityStage = "Core"
		self._coreStageStartedAt = now
	end
end

function KaijuMind:_selectBestCity(obs: Observation, position: Vector3, now: number): CityObs?
	local alive = self:_aliveCities(obs.cities)
	if #alive == 0 then
		self._targetCityId = nil
		return nil
	end
	local isFirst = not self._visitedTown and self._targetCityId == nil
	local best: CityObs = alive[1]
	local bestScore = -math.huge
	for _, city in alive do
		local score = self:_scoreCity(city, position, #alive, obs.activeTurretCount, isFirst, now)
		if score > bestScore then
			best = city
			bestScore = score
		end
	end
	self:_planCity(obs, best, position, now)
	return best
end

-- At a core that has not got long.
function KaijuMind:_isFinishing(city: CityObs, position: Vector3): boolean
	local maxHealth = math.max(1, finiteNumber(city.coreMaxHealth, 600))
	return finiteNumber(city.coreHealth, maxHealth) / maxHealth
			<= self._cfg.FinishCoreHealthFraction
		and flat(city.position - position).Magnitude < 110
end

function KaijuMind:_findCoverPoint(
	obs: Observation,
	position: Vector3,
	threatDir: Vector3
): Vector3?
	local cfg = self._cfg
	local bestPos: Vector3? = nil
	local bestScore = -math.huge
	for _, building in obs.buildings do
		if
			building.isCore
			or building.height < cfg.CoverMinBuildingHeight
			or building.radius < 12
		then
			continue
		end
		local toB = flat(building.position - position)
		local dist = toB.Magnitude
		if dist < 24 or dist > 180 then
			continue
		end
		-- Shelter point sits on the far side of the building away from incoming fire.
		local shelter = building.position - threatDir * (building.radius + 26)
		local shelterDist = flat(shelter - position).Magnitude
		if shelterDist > 185 then
			continue
		end
		-- Prefer tall, wide buildings close by that sit roughly across the fire line.
		local align = math.abs(safeUnitFlat(toB, threatDir):Dot(threatDir))
		local score = building.height * 0.7
			+ building.radius * 1.1
			- shelterDist * 0.65
			+ (1 - align) * 20
		if score > bestScore then
			bestScore = score
			bestPos = shelter
		end
	end
	return bestPos
end

function KaijuMind:_handleWeakSpotReaction(
	obs: Observation,
	position: Vector3,
	forward: Vector3,
	healthFraction: number,
	now: number
)
	local cfg = self._cfg
	local event = obs.weakSpotEvent
	if not event or event.at <= self._lastWeakSpotEventAt then
		return
	end
	self._lastWeakSpotEventAt = event.at
	if now < self._weakSpotReactReadyAt then
		return
	end
	self._weakSpotReactReadyAt = now + cfg.WeakSpotReactionCooldownSeconds

	local shooterPos = event.shooterPosition
	local toShooter = if shooterPos then safeUnitFlat(shooterPos - position, forward) else forward
	local shooterDist = if shooterPos then flat(shooterPos - position).Magnitude else 120

	-- Guard (turn armoured side to shooter) when broken/staggered, hurt, or shooter
	-- cannot be counter-attacked right now; otherwise retaliate hard.
	local shooterOnCooldown = type(event.shooterId) == "string"
		and string.sub(event.shooterId, 1, 4) == "cmd:"
		and now < obs.cooldowns.commanderReadyAt
	local preferGuard = event.broken
		or shooterOnCooldown
		or healthFraction < 0.48
		or (self._special == "Quake" and shooterDist > 115)
		or (
			self._special == "Beam"
			and now < obs.cooldowns.specialReadyAt - 1.5
			and shooterDist > 90
		)

	if preferGuard then
		local sideSign = if forward:Cross(toShooter).Y >= 0 then -1 else 1
		local guardAngle = math.rad(82) * sideSign
		self._guardFacing = safeUnitFlat(rotateY(toShooter, guardAngle), forward)
		self._guardMove =
			safeUnitFlat(rotateY(toShooter, math.rad(100) * sideSign), self._guardFacing)
		self._guardUntil = now + cfg.WeakSpotGuardSeconds
	elseif type(event.shooterId) == "string" and event.shooterId ~= "" then
		-- Retaliation surge: boost memory so the threat scorer snaps onto the shooter.
		self._sourceMemory[event.shooterId] = (self._sourceMemory[event.shooterId] or 0) + 140
		self._focusCommitUntil = math.min(self._focusCommitUntil, now)
	end
end

function KaijuMind:_localCrossfireStats(
	obs: Observation,
	position: Vector3
): (number, number, Vector3, number)
	local totalDps = 0
	local groundVehicleDps = 0
	local activeCount = 0
	local fireDirSum = Vector3.zero
	for _, threat in obs.threats do
		if threat.health <= 0 or threat.hasSpawnShield then
			continue
		end
		local offset = flat(threat.position - position)
		local dist = offset.Magnitude
		local effectiveRange = math.max(threat.range, 120)
		-- One rifle a long way off is not a crossfire to run from.
		if threat.kind == "Commander" and dist > self._cfg.CommanderNoticeRange + 35 then
			continue
		end
		if dist <= effectiveRange * 1.15 and (threat.dps > 0 or threat.recentlyFiredAtKaiju) then
			local weight = threat.dps * (if threat.isPiloted then 1.4 else 1.0)
			if threat.recentlyFiredAtKaiju then
				weight *= 1.35
			end
			if weight > 1 then
				totalDps += weight
				if
					threat.kind == "Vehicle"
					and not threat.isAirborne
					and dist <= self._cfg.TurretNoticeRange
				then
					groundVehicleDps += weight
				end
				activeCount += 1
				fireDirSum += safeUnitFlat(offset, DEFAULT_FORWARD) * weight
			end
		end
	end
	local threatDir = safeUnitFlat(fireDirSum, DEFAULT_FORWARD)
	return totalDps, activeCount, threatDir, groundVehicleDps
end

function KaijuMind:_checkAbandonOrCover(
	obs: Observation,
	targetCity: CityObs,
	position: Vector3,
	recentDamageFraction: number,
	retreatToleranceMult: number,
	now: number
): boolean
	local cfg = self._cfg
	if now < self._abandonCooldownUntil then
		return false
	end
	-- Never abandon a nearly dead core or retreat in the closing minute of a round.
	local coreMax = math.max(1, finiteNumber(targetCity.coreMaxHealth, 600))
	local coreRatio = math.clamp(finiteNumber(targetCity.coreHealth, coreMax), 0, coreMax) / coreMax
	if coreRatio <= cfg.FinishCoreHealthFraction then
		return false
	end
	if obs.roundTimeLeft ~= nil and obs.roundTimeLeft < 60 then
		return false
	end

	local alive = self:_aliveCities(obs.cities)
	if self._phase == "Desperate" and #alive <= 1 then
		return false
	end

	local localDps, activeShooters, threatDir, groundVehicleDps =
		self:_localCrossfireStats(obs, position)
	local threshold = cfg.RetreatDamageFraction * retreatToleranceMult
	local heavyLoss = recentDamageFraction >= threshold
	local killbox = localDps >= cfg.HeavyCrossfireDps
		and activeShooters >= 2
		and recentDamageFraction >= threshold * 0.55

	if not (heavyLoss or killbox) then
		return false
	end
	-- Leaving works against turrets, which stay put. Tanks follow and keep
	-- shooting, so when they do most of the damage it turns and fights them.
	if groundVehicleDps > localDps * 0.5 then
		return false
	end

	-- Option A: switch to a softer or already damaged city if another stands, and there is time
	-- for the detour.
	if #alive > 1 and not self:_isHurried(obs) then
		local bestAlt: CityObs? = nil
		local bestAltScore = -math.huge
		for _, city in alive do
			if city.cityId == targetCity.cityId then
				continue
			end
			local altMax = math.max(1, finiteNumber(city.coreMaxHealth, 600))
			local altRatio = math.clamp(finiteNumber(city.coreHealth, altMax), 0, altMax) / altMax
			local abandonedUntil = self._abandonedCities[city.cityId] or 0
			local softer = city.defencePower < targetCity.defencePower * 0.82
				or altRatio <= cfg.FinishCoreHealthFraction
				or (heavyLoss and city.defencePower <= targetCity.defencePower)
				or (activeShooters >= 2 and city.defencePower <= targetCity.defencePower)
			if softer and (abandonedUntil <= now or altRatio <= cfg.FinishCoreHealthFraction) then
				local score =
					self:_scoreCity(city, position, #alive, obs.activeTurretCount, false, now)
				if score > bestAltScore then
					bestAltScore = score
					bestAlt = city
				end
			end
		end
		if bestAlt then
			self._abandonedCities[targetCity.cityId] = now + cfg.AbandonedCityCooldownSeconds
			self._abandonCooldownUntil = now + cfg.AbandonCooldownSeconds
			self._focusId = nil
			self._focusCommitUntil = 0
			self._coverUntil = 0
			self._flankUntil = 0
			self._leftTown = self._townTargetPos
			self:_planCity(obs, bestAlt, position, now)
			return true
		end
	end

	-- Option B: break line of sight behind a tall building and swing to a flank.
	self._abandonCooldownUntil = now + cfg.AbandonCooldownSeconds
	self._focusId = nil
	self._focusCommitUntil = 0
	local turnSign = if self:_nextRandom() < 0.5 then 1 else -1
	self._flankAngle += math.rad(105) * turnSign
	local radius = math.max(140, finiteNumber(targetCity.radius, 320))
	local flankDir = Vector3.new(math.cos(self._flankAngle), 0, math.sin(self._flankAngle))
	self._flankWaypoint = (targetCity.center or targetCity.position) + flankDir * (radius * 0.68)
	self._flankUntil = now + cfg.FlankDurationSeconds

	if now >= self._coverCooldownUntil then
		local coverPos = self:_findCoverPoint(obs, position, threatDir)
		if coverPos then
			self._coverPosition = coverPos
			self._coverUntil = now + cfg.CoverDurationSeconds
			self._coverCooldownUntil = now + cfg.CoverCooldownSeconds
		end
	end
	return false
end

function KaijuMind:_advanceCityStage(
	obs: Observation,
	city: CityObs,
	position: Vector3,
	now: number
): (Vector3, boolean)
	local cfg = self._cfg
	local roar = false
	local coreMax = math.max(1, finiteNumber(city.coreMaxHealth, 600))
	local coreRatio = math.clamp(finiteNumber(city.coreHealth, coreMax), 0, coreMax) / coreMax

	-- Always rush a nearly dead core.
	if coreRatio <= cfg.FinishCoreHealthFraction then
		self._cityStage = "Core"
		self._coreStageStartedAt = self._coreStageStartedAt or now
	end

	-- Cap total rampage time in one city so a round never stalls.
	if
		self._cityStage == "Rampage"
		and not obs.isYoung
		and (
			now - self._cityStartedAt >= cfg.MaxCityRampageSeconds
			or (obs.roundTimeLeft ~= nil and obs.roundTimeLeft < 70)
		)
	then
		self._cityStage = "Core"
		self._coreStageStartedAt = self._coreStageStartedAt or now
	end

	if self._cityStage == "Town" and self._townTargetPos then
		local townPos = self._townTargetPos
		local dist = flat(townPos - position).Magnitude
		if dist < CITY_ANNOUNCE_DISTANCE and not self._announcedTown then
			self._announcedTown = true
			roar = true
		end
		if dist < 210 and not self._townDeadline then
			self._townDeadline = now + cfg.TownRampageSeconds
		end
		local hasStanding = false
		for _, b in obs.buildings do
			if not b.isCore and flat(b.position - townPos).Magnitude < RAMPAGE_BUILDING_RANGE then
				hasStanding = true
				break
			end
		end
		-- One that has yet to evolve stays longer, and moves on only to the next town.
		local extra = if obs.isYoung then cfg.TownRampageSeconds else 0
		local timedOut = self._townDeadline ~= nil and now >= self._townDeadline + extra
		if timedOut or (dist < 160 and not hasStanding) then
			self._townTargetPos = nil
			if obs.isYoung then
				self._leftTown = townPos
				self:_planCity(obs, city, position, now)
				if self._townTargetPos then
					return self._townTargetPos, roar
				end
			end
			-- The towns were not the city. Its time there starts now.
			self._cityStartedAt = now
			if #self._rampagePoints > 0 then
				self._cityStage = "Rampage"
			else
				self._cityStage = "Core"
				self._coreStageStartedAt = now
			end
		else
			return townPos, roar
		end
	end

	if self._cityStage == "Rampage" then
		while self._rampageIndex <= #self._rampagePoints do
			local stopPos = self._rampagePoints[self._rampageIndex]
			local dist = flat(stopPos - position).Magnitude
			if dist < CITY_ANNOUNCE_DISTANCE and not self._announcedCities[city.cityId] then
				self._announcedCities[city.cityId] = true
				roar = true
			end
			if dist < 230 and not self._rampageDeadline then
				local scale = if self._phase == "Desperate"
					then 0.55
					elseif self._phase == "Angry" then 0.78
					else 1.0
				self._rampageDeadline = now + cfg.RampageSeconds * scale
			end
			local hasStanding = false
			for _, b in obs.buildings do
				if
					not b.isCore
					and flat(b.position - stopPos).Magnitude < RAMPAGE_BUILDING_RANGE
				then
					hasStanding = true
					break
				end
			end
			local timedOut = self._rampageDeadline ~= nil and now >= self._rampageDeadline
			if timedOut or (dist < 150 and not hasStanding) then
				self._rampageIndex += 1
				self._rampageDeadline = nil
			else
				return stopPos, roar
			end
		end
		if obs.isYoung then
			-- Every town is gone and it still has not evolved: once more round the city.
			self:_planCity(obs, city, position, now)
			local again = self._townTargetPos or self._rampagePoints[1]
			if again then
				return again, roar
			end
		end
		self._cityStage = "Core"
		self._coreStageStartedAt = self._coreStageStartedAt or now
	end

	-- Core stage.
	if
		flat(city.position - position).Magnitude < CITY_ANNOUNCE_DISTANCE
		and not self._announcedCities[city.cityId]
	then
		self._announcedCities[city.cityId] = true
		roar = true
	end
	self._coreStageStartedAt = self._coreStageStartedAt or now
	return if city.station then city.station.position else city.position, roar
end

function KaijuMind:_buildCandidates(
	obs: Observation,
	targetCity: CityObs?,
	stagePos: Vector3?,
	position: Vector3,
	aggressionMult: number,
	recentDamageFraction: number,
	now: number
): { Candidate }
	local cfg = self._cfg
	local candidates = {} :: { Candidate }
	-- Each unit in a group looks harmless alone. How fast health is dropping says
	-- how dangerous they are together.
	local pressureMult = 1
		+ cfg.PressureThreatBoost
			* math.clamp(recentDamageFraction / cfg.PressureDamageFraction, 0, 1)
	local beamRange = (cfg.BeamRange or DEFAULT_BEAM_RANGE) * 0.82
	local specialSoon = (obs.cooldowns.specialReadyAt - now) <= 2.5

	local targetCoreRatio = 1.0
	if targetCity then
		local maxHp = math.max(1, finiteNumber(targetCity.coreMaxHealth, 600))
		targetCoreRatio = math.clamp(finiteNumber(targetCity.coreHealth, maxHp), 0, maxHp) / maxHp
	end
	local finishingCore = targetCoreRatio <= cfg.FinishCoreHealthFraction
	local timeCrunch = obs.roundTimeLeft ~= nil and obs.roundTimeLeft < 75

	-- 1. Score hostile threats (turrets, vehicles, commanders).
	for _, threat in obs.threats do
		if threat.health <= 0 or threat.hasSpawnShield then
			continue
		end
		local offset = flat(threat.position - position)
		local dist = offset.Magnitude
		if
			threat.kind == "Commander"
			and now < obs.cooldowns.commanderReadyAt
			-- It may still walk up to whoever makes a fool of it.
			and not (threat.pull and dist > (cfg.StrikeReach or DEFAULT_STRIKE_REACH))
		then
			continue
		end
		local memory = self._sourceMemory[threat.id] or 0
		local maxNotice = if threat.pull
			then math.huge
			elseif threat.kind == "Commander" then cfg.CommanderNoticeRange
			elseif memory > 15 then math.max(cfg.TurretNoticeRange, 420)
			else cfg.TurretNoticeRange
		if dist > maxNotice then
			continue
		end

		local dps = math.max(0, finiteNumber(threat.dps, 0))
		local burst = math.max(0, finiteNumber(threat.burstDamage, 0))
		local danger = dps * cfg.ThreatDpsWeight + burst * cfg.ThreatBurstWeight
		-- Scouts have 0 damage; keep a tiny floor only at close range so real
		-- weapons always dominate them.
		if danger <= 0.1 then
			danger = if dist < 95 then 2.0 else 0.4
		end
		danger += memory * cfg.ThreatDamageMemoryWeight

		if threat.recentlyFiredAtKaiju then
			danger *= 1.25
		end
		if threat.isPiloted then
			danger *= cfg.ThreatPilotedMultiplier
		end
		if threat.maxHealth > 0 and (threat.health / threat.maxHealth) < 0.45 then
			danger *= cfg.ThreatLowHealthMultiplier
		end
		if obs.isSlowed and threat.subKind == "Gunship" then
			danger *= 1.38
		end

		local distFactor = 1 / (1 + dist / math.max(40, cfg.ThreatDistanceScale))
		local airborne = threat.isAirborne or threat.altitudeOffset > 30
		local reach = 1.0
		if airborne then
			if self._special == "Beam" then
				if dist <= beamRange then
					reach = if specialSoon then 1.08 else 0.42
				else
					reach = 0.22
				end
			else
				-- Tecton's quake throws rocks up to its ceiling; anything
				-- higher is ignored directly unless it sits on a destructible roof.
				if
					isUnder(threat, QUAKE_CEILING, QUAKE_AIR_CEILING)
					and dist <= 135
					and specialSoon
				then
					reach = 0.85
				else
					reach = 0.08
				end
			end
		end

		if threat.kind ~= "Commander" and (threat.recentlyFiredAtKaiju or memory > 0) then
			danger *= pressureMult
		end

		local score = danger
			* distFactor
			* reach
			* aggressionMult
			* (if self._grudge[threat.id] then GRUDGE_PULL else 1)

		-- Commander fairness cap: threat when close, but never pulls the boss
		-- off a nearly dead core or a siege tank shelling it.
		if threat.kind == "Commander" then
			local soloCap = if obs.commanderCount <= 1 then 52 else 74
			score =
				math.min(score + (1 - dist / math.max(1, cfg.CommanderNoticeRange)) * 22, soloCap)
		end

		if obs.isYoung and dist > FEEDING_REACH and threat.kind ~= "Commander" then
			score *= FEEDING_CALM
		end
		if finishingCore and dist > 75 and memory < 90 then
			score *= 0.5
		elseif timeCrunch and dist > 95 then
			score *= 0.65
		end
		if threat.pull then
			score = math.max(score, threat.pull)
		end

		local aimY = if threat.kind == "Commander" then 0 else 6
		table.insert(candidates, {
			id = threat.id,
			kind = threat.kind,
			mode = "EngageThreat",
			position = threat.position,
			aimPosition = threat.position + Vector3.new(0, aimY, 0),
			radius = math.max(0, threat.radius),
			altitudeOffset = threat.altitudeOffset,
			score = score,
			threat = threat,
			isCore = false,
		})

		-- Rooftop turret with a standing support building: knock the building
		-- down to collapse the turret, especially valuable for Tecton.
		if
			threat.kind == "Turret"
			and threat.altitudeOffset > 28
			and threat.supportStructureId
			and threat.supportPosition
		then
			local supportDist = flat(threat.supportPosition - position).Magnitude
			local supportDistFactor = 1 / (1 + supportDist / math.max(40, cfg.ThreatDistanceScale))
			local supportBonus = if self._special == "Quake" or not specialSoon then 1.05 else 0.72
			local supportScore = danger * supportDistFactor * supportBonus * aggressionMult
			if finishingCore then
				supportScore *= 0.55
			end
			table.insert(candidates, {
				id = `support:{threat.supportStructureId}`,
				kind = "Building",
				mode = "ToppleSupport",
				position = threat.supportPosition,
				aimPosition = threat.supportPosition + Vector3.new(0, 18, 0),
				radius = math.max(12, threat.supportRadius or 20),
				altitudeOffset = 0,
				score = supportScore,
				threat = nil,
				isCore = false,
			})
		end
	end

	-- 2. Primary objective candidate (Core, Rampage building, or Travel).
	if targetCity and stagePos then
		if self._cityStage == "Core" then
			local coreStructure: BuildingObs? = nil
			local station = targetCity.station
			local wantedId = if station then station.structureId else targetCity.coreStructureId
			local middle = if station then station.position else targetCity.position
			for _, b in obs.buildings do
				if
					(wantedId and b.id == wantedId)
					or (b.isCore and flat(b.position - middle).Magnitude < 70)
				then
					coreStructure = b
					break
				end
			end
			local corePos = if coreStructure then coreStructure.position else middle
			local coreRadius = if coreStructure then coreStructure.radius else 22
			local coreHeight = if coreStructure then coreStructure.height else 60
			local patience = if self._coreStageStartedAt
				then math.min(60, (now - self._coreStageStartedAt) * cfg.CoreUrgencyPerSecond)
				else 0
			local coreScore = if finishingCore
				then cfg.CoreFinishScore + patience
				else cfg.CoreBaseScore + patience
			if timeCrunch then
				coreScore += 35
			end
			table.insert(candidates, {
				id = `{if station then "station" else "core"}:{targetCity.cityId}`,
				kind = "Core",
				mode = "CoreAssault",
				position = corePos,
				aimPosition = corePos + Vector3.new(0, math.min(coreHeight * 0.6, 60), 0),
				radius = coreRadius,
				altitudeOffset = 0,
				score = coreScore,
				threat = nil,
				isCore = true,
			})
		else
			-- Town raid or city rampage stop: smash nearby standing buildings.
			local distToStop = flat(stagePos - position).Magnitude
			local victim: BuildingObs? = nil
			if distToStop < 240 then
				local bestMetric = math.huge
				for _, b in obs.buildings do
					if not b.isCore then
						local fromStop = flat(b.position - stagePos).Magnitude
						if fromStop < RAMPAGE_BUILDING_RANGE then
							local metric = flat(b.position - position).Magnitude + fromStop * 0.4
							if metric < bestMetric then
								bestMetric = metric
								victim = b
							end
						end
					end
				end
			end
			if victim then
				local nearBonus = if flat(victim.position - position).Magnitude < 65 then 10 else 0
				table.insert(candidates, {
					id = `building:{victim.id}`,
					kind = "Building",
					mode = if self._cityStage == "Town" then "TownRaid" else "Rampage",
					position = victim.position,
					aimPosition = victim.position
						+ Vector3.new(0, math.min(victim.height * 0.6, 60), 0),
					radius = victim.radius,
					altitudeOffset = 0,
					score = cfg.RampageBuildingScore + nearBonus,
					threat = nil,
					isCore = false,
				})
			else
				table.insert(candidates, {
					id = `travel:{targetCity.cityId}:{self._cityStage}:{self._rampageIndex}`,
					kind = "Travel",
					mode = "Travel",
					position = stagePos,
					aimPosition = stagePos,
					radius = 0,
					altitudeOffset = 0,
					score = cfg.TravelBaseScore,
					threat = nil,
					isCore = false,
				})
			end
		end
	end

	return candidates
end

function KaijuMind:_selectFocus(candidates: { Candidate }, now: number): Candidate?
	if #candidates == 0 then
		self._focusId = nil
		return nil
	end
	local cfg = self._cfg
	local current: Candidate? = nil
	local best: Candidate = candidates[1]
	local bestScore = -math.huge

	for _, candidate in candidates do
		local effective = candidate.score
		if self._focusId and candidate.id == self._focusId then
			current = candidate
			effective *= cfg.FocusStickinessMultiplier
		end
		if effective > bestScore then
			bestScore = effective
			best = candidate
		end
	end

	if current and best.id ~= current.id then
		local committed = now < self._focusCommitUntil
		local currentSticky = current.score * cfg.FocusStickinessMultiplier
		if committed and not best.isCore and best.score < currentSticky * cfg.FocusPreemptRatio then
			return current
		end
	end

	if best.id ~= self._focusId then
		self._focusId = best.id
		self._focusCommitUntil = now + cfg.FocusCommitSeconds
	end
	return best
end

function KaijuMind:_evaluateQuake(
	obs: Observation,
	focus: Candidate,
	position: Vector3
): (number, Vector3?)
	local cfg = self._cfg
	local inner = cfg.QuakeInnerRadius or DEFAULT_QUAKE_INNER
	local outer = cfg.QuakeOuterRadius or DEFAULT_QUAKE_OUTER
	local value = 0
	local clusterSum = Vector3.zero
	local clusterWeight = 0

	for _, threat in obs.threats do
		if
			threat.health <= 0
			or threat.hasSpawnShield
			or not isUnder(threat, QUAKE_CEILING, QUAKE_AIR_CEILING)
		then
			continue
		end
		local dist = flat(threat.position - position).Magnitude - threat.radius
		local weight = if threat.isPiloted or threat.burstDamage >= 40 then 1.55 else 1.05
		if threat.subKind == "Scout" then
			weight = 0.25
		end
		if dist <= inner then
			value += weight * 1.15
			clusterSum += threat.position * weight
			clusterWeight += weight
		elseif dist <= outer then
			value += weight * 0.6
			clusterSum += threat.position * (weight * 0.7)
			clusterWeight += weight * 0.7
		elseif dist <= outer + 55 then
			-- Nearby threats Tecton can wade into while holding quake.
			clusterSum += threat.position * (weight * 0.5)
			clusterWeight += weight * 0.5
		end
	end

	if focus.isCore and (flat(focus.position - position).Magnitude - focus.radius) <= inner then
		value += 2.3
	end

	local bBonus = 0
	for _, b in obs.buildings do
		local dist = flat(b.position - position).Magnitude - b.radius
		if dist <= inner then
			bBonus += if b.isCore then 1.2 else 0.35
		end
	end
	value += math.min(bBonus, 1.4)

	local centroid: Vector3? = nil
	if clusterWeight > 0 then
		centroid = clusterSum / clusterWeight
	end
	return value, centroid
end

function KaijuMind:_findBeamPlan(
	obs: Observation,
	focus: Candidate,
	position: Vector3,
	forward: Vector3
): (Vector3?, string?, { string })
	local cfg = self._cfg
	local beamMax = (cfg.BeamRange or DEFAULT_BEAM_RANGE) * 0.78
	local primaryPos: Vector3? = nil
	local primaryId: string? = nil

	local focusOffset = flat(focus.position - position)
	local focusGap = focusOffset.Magnitude - focus.radius
	if
		focus.kind ~= "Travel"
		and focus.kind ~= "Commander"
		and focusGap >= 45
		and focusGap <= beamMax
	then
		primaryPos = focus.aimPosition
		primaryId = if focus.threat then focus.threat.id else nil
	else
		-- Look for an opportunistic high-value or airborne target in beam range.
		local bestThreat: ThreatObs? = nil
		local bestScore = 24
		for _, threat in obs.threats do
			if threat.health <= 0 or threat.hasSpawnShield or threat.kind == "Commander" then
				continue
			end
			local dist = flat(threat.position - position).Magnitude
			if dist >= 45 and dist <= beamMax then
				local s = threat.dps + threat.burstDamage * 0.5
				if threat.isAirborne then
					s *= 1.35
				end
				if threat.isPiloted then
					s *= 1.35
				end
				if s > bestScore then
					bestScore = s
					bestThreat = threat
				end
			end
		end
		if bestThreat then
			primaryPos = bestThreat.position + Vector3.new(0, 6, 0)
			primaryId = bestThreat.id
		end
	end

	if not primaryPos then
		return nil, nil, {}
	end

	-- Collect nearby threats within a +/-42 degree sweep arc, ordered by azimuth.
	local primaryDir = safeUnitFlat(primaryPos - position, forward)
	type SweepEntry = { id: string, angle: number }
	local entries = {} :: { SweepEntry }
	for _, threat in obs.threats do
		if threat.health <= 0 or threat.hasSpawnShield or threat.kind == "Commander" then
			continue
		end
		local offset = flat(threat.position - position)
		local dist = offset.Magnitude
		if dist >= 35 and dist <= beamMax then
			local dir = safeUnitFlat(offset, primaryDir)
			local dot = math.clamp(primaryDir:Dot(dir), -1, 1)
			local angle = math.atan2(primaryDir:Cross(dir).Y, dot)
			if math.abs(angle) <= math.rad(42) then
				table.insert(entries, { id = threat.id, angle = angle })
			end
		end
	end
	table.sort(entries, function(a, b)
		return a.angle < b.angle
	end)
	local sweepIds = {} :: { string }
	for index = 1, math.min(#entries, 3) do
		table.insert(sweepIds, entries[index].id)
	end

	return primaryPos, primaryId, sweepIds
end

function KaijuMind:_countChargeLineTargets(
	obs: Observation,
	position: Vector3,
	direction: Vector3
): number
	local count = 0
	for _, threat in obs.threats do
		if
			threat.health <= 0
			or threat.hasSpawnShield
			or threat.kind == "Commander"
			or not isUnder(threat, CHARGE_CEILING, SMASH_AIR_CEILING)
		then
			continue
		end
		local offset = flat(threat.position - position)
		local along = offset:Dot(direction)
		if along > 20 and along < 210 then
			local lateral = (offset - direction * along).Magnitude
			if lateral <= 28 + threat.radius then
				count += 1
			end
		end
	end
	return count
end

-- Whoever has hurt it most from out of its reach, if it could answer them now.
function KaijuMind:_findDistantShooter(obs: Observation, position: Vector3, now: number): ThreatObs?
	local cfg = self._cfg
	if now < self._nextCallOutAt then
		return nil
	end
	local readyAt = if self._special == "Beam"
		then obs.cooldowns.specialReadyAt
		else obs.cooldowns.powerReadyAt or math.huge
	if readyAt > now then
		return nil
	end
	local worst: ThreatObs? = nil
	local grudge = cfg.CallOutGrudge
	for _, threat in obs.threats do
		if
			threat.kind ~= "Commander"
			or threat.health <= 0
			or threat.hasSpawnShield
			or threat.inSight == false
		then
			continue
		end
		local distance = flat(threat.position - position).Magnitude
		local memory = self._sourceMemory[threat.id] or 0
		if
			distance > cfg.CommanderNoticeRange
			and distance <= cfg.CallOutRange
			and memory >= grudge
		then
			worst = threat
			grudge = memory
		end
	end
	return worst
end

-- What KaijuRetreat has to know, from what everything else here is decided by.
function KaijuMind:_viewForRetreat(
	obs: Observation,
	targetCity: CityObs?,
	position: Vector3,
	healthFraction: number
): any
	local function describe(city: CityObs): any
		local coreMax = math.max(1, finiteNumber(city.coreMaxHealth, 600))
		local core = math.clamp(finiteNumber(city.coreHealth, coreMax), 0, coreMax) / coreMax
		local station = if city.station
			then math.clamp(finiteNumber(city.station.left, 1), 0, 1)
			else 0
		return {
			id = city.cityId,
			center = city.middle or city.center or city.position,
			radius = finiteNumber(city.radius, 320),
			-- In Total Destruction there is only the one number for all of it.
			left = if city.center then core else core * CORE_PART + station * (1 - CORE_PART),
			isFinishing = core <= self._cfg.FinishCoreHealthFraction,
			hasStation = city.station ~= nil,
			sides = city.sides,
		}
	end
	local cities = {}
	for _, city in self:_aliveCities(obs.cities) do
		table.insert(cities, describe(city))
	end
	local fire = Vector3.zero
	for _, threat in obs.threats do
		if threat.recentlyFiredAtKaiju and threat.health > 0 then
			fire += safeUnitFlat(threat.position - position, Vector3.zero) * math.max(1, threat.dps)
		end
	end
	return {
		now = finiteNumber(obs.now, 0),
		position = position,
		health = healthFraction,
		lost = self._missed.lost / math.max(1, finiteNumber(obs.maxHealth, 1)),
		timeLeft = self:_timeForThis(obs),
		isYoung = obs.isYoung == true,
		isHeld = self._missed.wasBusy or obs.isStaggered,
		city = if targetCity then describe(targetCity) else nil,
		cities = cities,
		refuges = obs.refuges or {},
		fire = fire,
		hurt = self._missed.hurt,
		placeOf = function(id: string): Vector3?
			for _, threat in obs.threats do
				if threat.id == id then
					return threat.position
				end
			end
			return nil
		end,
	}
end

-- Whoever has just hurt it and is near enough to be hit back, for one blow in a while.
function KaijuMind:_findPest(obs: Observation, position: Vector3, now: number): ThreatObs?
	local reach = (self._cfg.StrikeReach or DEFAULT_STRIKE_REACH)
	local nearest: ThreatObs? = nil
	local shortest = math.huge
	local marked = self._blowAt
	for _, threat in obs.threats do
		local gap = flat(threat.position - position).Magnitude - threat.radius
		if
			threat.health <= 0
			or threat.hasSpawnShield
			or gap > reach
			or not (threat.recentlyFiredAtKaiju or (self._sourceMemory[threat.id] or 0) > 0)
			or not isUnder(threat, SMASH_CEILING, SMASH_AIR_CEILING)
			or (threat.kind == "Commander" and now < obs.cooldowns.commanderReadyAt)
		then
			continue
		end
		if marked and marked.id == threat.id then
			return threat
		end
		if gap < shortest then
			nearest, shortest = threat, gap
		end
	end
	return nearest
end

-- It is back, from another side and with something else in mind than the last time.
function KaijuMind:_comeBack(obs: Observation, plan: any, now: number)
	local city = self:_findCity(obs.cities, plan.cityId)
	if not city then
		return
	end
	self._visitedTown = true
	self:_planCity(obs, city, plan.from, now)
	self._announcedCities[city.cityId] = nil
	self._abandonedCities[city.cityId] = nil
	self._abandonCooldownUntil = now + self._cfg.AbandonCooldownSeconds
	table.clear(self._grudge)
	if plan.aim == "Guns" then
		table.clear(self._rampagePoints)
		for _, gun in plan.guns do
			self._grudge[gun.id] = true
			table.insert(self._rampagePoints, gun.position)
		end
		self._cityStage = "Rampage"
		self._coreStageStartedAt = nil
	elseif plan.aim == "Power" then
		-- Straight there: the station is what that stage goes for while it stands.
		self._cityStage = "Core"
		self._coreStageStartedAt = now
	end
end

-- Runs, rests or walks back, and hits out once at whoever comes too near meanwhile.
function KaijuMind:_followOrder(
	obs: Observation,
	order: any,
	position: Vector3,
	forward: Vector3,
	now: number,
	phaseRoar: boolean,
	buildDecision: any
): Decision
	local mode: TacticMode = if order.stage == "Running"
		then "Flee"
		elseif order.stage == "Resting" then "Rest"
		else "Return"
	local roar = phaseRoar or order.roar
	local function stand(
		action: ActionKind,
		facing: Vector3,
		at: Vector3,
		pest: ThreatObs?
	): Decision
		return buildDecision(
			action,
			mode,
			nil,
			Vector3.zero,
			false,
			facing,
			at,
			if pest then pest.id else nil,
			{},
			if pest then pest.kind else "Travel",
			nil,
			roar,
			0,
			action == "Smash" and pest ~= nil and pest.kind == "Commander"
		)
	end

	local rules = self._retreat:Rules()
	local pest = if now >= self._nextBlowAt then self:_findPest(obs, position, now) else nil
	local blow = self._blowAt
	if pest and (not blow or blow.id ~= pest.id) then
		-- Turning to somebody else does not give it any longer.
		blow = { id = pest.id, by = if blow then blow.by else now + rules.BlowSeconds }
		self._blowAt = blow
	end
	if blow and (not pest or now > blow.by) then
		self._blowAt = nil
		self._nextBlowAt = now + rules.BlowRest
		pest = nil
	end
	if pest then
		local towards = safeUnitFlat(pest.position - position, forward)
		if forward:Dot(towards) > 0.78 and now >= obs.cooldowns.smashReadyAt then
			self._blowAt = nil
			self._nextBlowAt = now + rules.BlowRest
			return stand("Smash", towards, pest.position, pest)
		end
		return stand("Hold", towards, pest.position, pest)
	end

	local goal: Vector3? = order.goal
	if not goal then
		return stand("Hold", forward, position + forward * 40, nil)
	end
	local offset = flat(goal - position)
	local dir = safeUnitFlat(offset, forward)
	local decision = buildDecision(
		"Move",
		mode,
		goal,
		dir,
		offset.Magnitude > PATHFIND_THRESHOLD,
		dir,
		goal,
		nil,
		{},
		"Travel",
		nil,
		roar,
		0,
		false
	)
	decision.paceScale = order.pace
	return decision
end

function KaijuMind:Step(obs: Observation): Decision
	local cfg = self._cfg
	local now = finiteNumber(obs.now, 0)
	local dt = math.clamp(finiteNumber(obs.dt, cfg.ThinkIntervalSeconds), 0.01, 2.0)
	local position = finiteVector(obs.position, Vector3.zero)
	local forward = safeUnitFlat(finiteVector(obs.forward, DEFAULT_FORWARD), DEFAULT_FORWARD)
	local maxHealth = math.max(1, finiteNumber(obs.maxHealth, 2400))
	local health = math.clamp(finiteNumber(obs.health, maxHealth), 0, maxHealth)
	local healthFraction = health / maxHealth
	local strikeReach = cfg.StrikeReach or DEFAULT_STRIKE_REACH

	-- Track stagger recovery for a sharp post-stagger counter.
	if self._wasStaggered and not obs.isStaggered then
		self._postStaggerUntil = now + 2.5
	end
	self._wasStaggered = obs.isStaggered

	local difficultyScale = self:_computeDifficultyScale(obs)
	local recentDamageFraction = self:_updateDamageHistory(obs, now, dt, maxHealth)
	local phaseChanged, phaseRoar = self:_updatePhase(healthFraction, now)

	local phaseCooldownMult = if self._phase == "Desperate"
		then cfg.DesperateCooldownMultiplier
		elseif self._phase == "Angry" then cfg.AngryCooldownMultiplier
		else 1.0
	local aggressionMult = if self._phase == "Desperate"
		then 1.45
		elseif self._phase == "Angry" then 1.2
		else 1.0
	local retreatToleranceMult = if self._phase == "Desperate"
		then 1.65
		elseif self._phase == "Angry" then 1.25
		else 1.0

	-- How fast it runs at whoever is hurting it: a walk at no pressure.
	local huntPace = 1
		+ cfg.HuntPaceBoost
			* math.clamp(recentDamageFraction / cfg.PressureDamageFraction, 0, 1)
	local running = huntPace >= 1 + cfg.HuntPaceBoost * 0.6

	local cooldownScale = math.clamp(phaseCooldownMult / difficultyScale, 0.58, 1.45)
	local beamError = cfg.BeamAimErrorRadians / difficultyScale
	local chargeError = cfg.ChargeAimErrorRadians / difficultyScale
	local aimLeadSeconds = cfg.BeamMaxLeadSeconds * math.clamp(difficultyScale, 0.65, 1.15)
	local reactionLag = cfg.BeamReactionLagSeconds / difficultyScale

	self:_handleWeakSpotReaction(obs, position, forward, healthFraction, now)

	-- Keep strafe and armoured-weave directions cycling smoothly.
	if now >= self._nextStrafeFlipAt then
		self._strafeSign = -self._strafeSign
		self._nextStrafeFlipAt = now + cfg.StrafeFlipSeconds * self:_nextRandom(0.8, 1.25)
	end
	if now >= self._nextWeaveFlipAt then
		self._weaveSign = -self._weaveSign
		self._nextWeaveFlipAt = now + 2.6 * self:_nextRandom(0.8, 1.25)
	end

	local function buildDecision(
		action: ActionKind,
		mode: TacticMode,
		moveTarget: Vector3?,
		moveDir: Vector3,
		usePathfinder: boolean,
		facing: Vector3,
		aimPos: Vector3,
		aimTargetId: string?,
		sweepIds: { string },
		focusKind: FocusKind,
		focusId: string?,
		roar: boolean,
		aimError: number,
		attackedCommander: boolean
	): Decision
		local safeFacing = safeUnitFlat(facing, forward)
		local safeMove = if moveDir.Magnitude > 1e-4 and isFinite(moveDir.Magnitude)
			then flat(moveDir).Unit
			else Vector3.zero
		return {
			action = action,
			mode = mode,
			phase = self._phase,
			phaseChanged = phaseChanged,
			roar = roar,
			moveTarget = moveTarget,
			moveDirection = safeMove,
			usePathfinder = usePathfinder,
			facing = safeFacing,
			aimPosition = finiteVector(aimPos, position + safeFacing * 40),
			aimTargetId = aimTargetId,
			sweepTargetIds = sweepIds,
			focusKind = focusKind,
			focusId = focusId,
			targetCityId = self._targetCityId,
			cooldownScale = cooldownScale,
			chargeCooldownScale = cooldownScale / huntPace,
			paceScale = if action == "Move"
					and (focusKind == "Vehicle" or focusKind == "Turret")
				then huntPace
				else 1,
			aimErrorRadians = aimError,
			aimLeadSeconds = aimLeadSeconds,
			reactionLagSeconds = reactionLag,
			beamDurationSeconds = cfg.BeamSeconds,
			attackedCommander = attackedCommander,
			calledOutId = nil,
			callOutSeconds = 0,
			retreat = if self._retreat then self._retreat:Stage() else nil,
			healsUpTo = if self._retreat then self._retreat:Ceiling() else nil,
		}
	end

	-- Being staggered takes its mind off whoever it was staring at.
	if obs.isStaggered then
		self._callOut = nil
	end

	local missed = self._missed
	missed.lost += math.max(0, finiteNumber(obs.recentDamage, 0))
	for _, source in obs.recentDamageSources or {} do
		if finiteNumber(source.amount, 0) > 0 then
			table.insert(missed.hurt, source)
		end
	end
	missed.wasBusy = missed.wasBusy or obs.isBusy

	-- While executing a wind-up, charge, or beam, hold still and let it finish.
	if obs.isBusy then
		return buildDecision(
			"Hold",
			"Travel",
			nil,
			Vector3.zero,
			false,
			forward,
			position + forward * 50,
			nil,
			{},
			"Travel",
			self._focusId,
			phaseRoar,
			beamError,
			false
		)
	end

	-- It has stared somebody down. Now it answers, at the place they were in.
	local callOut = self._callOut
	if callOut then
		self._callOut = nil
		if now <= callOut.answerBy then
			local toward = safeUnitFlat(callOut.position - position, forward)
			return buildDecision(
				if self._special == "Beam" then "Beam" else "Barrage",
				"CallOut",
				nil,
				Vector3.zero,
				false,
				toward,
				callOut.position,
				callOut.id,
				{ callOut.id },
				"Commander",
				self._focusId,
				phaseRoar,
				0,
				false
			)
		end
	end

	-- 1. Ensure we have an active living target city.
	local targetCity = self:_findCity(obs.cities, self._targetCityId)
	if not targetCity then
		targetCity = self:_selectBestCity(obs, position, now)
	end

	-- A fight that is lost is one to run from, and to come back to.
	local retreat = self._retreat
	if retreat then
		local order, plan =
			retreat:Step(self:_viewForRetreat(obs, targetCity, position, healthFraction))
		self._missed = { lost = 0, hurt = {}, wasBusy = false }
		if plan then
			self:_comeBack(obs, plan, now)
			targetCity = self:_findCity(obs.cities, self._targetCityId)
		end
		if order then
			if order.roar then
				-- Whatever it was in the middle of is off.
				self._focusId, self._callOut, self._blowAt = nil, nil, nil
				self._focusCommitUntil, self._coverUntil = 0, 0
				self._flankUntil, self._guardUntil = 0, 0
				self._feintUntil, self._quakeWaitingSince = 0, nil
			end
			return self:_followOrder(obs, order, position, forward, now, phaseRoar, buildDecision)
		end
	end

	-- 2. Check for abandoning a losing fight (city switch, cover, or flank).
	local switchedCity = false
	if targetCity then
		switchedCity = self:_checkAbandonOrCover(
			obs,
			targetCity,
			position,
			recentDamageFraction,
			retreatToleranceMult,
			now
		)
		if switchedCity then
			targetCity = self:_findCity(obs.cities, self._targetCityId)
		end
	end

	local stagePos: Vector3? = nil
	local stageRoar = false
	if targetCity then
		stagePos, stageRoar = self:_advanceCityStage(obs, targetCity, position, now)
	end
	local roar = phaseRoar or stageRoar or switchedCity

	-- Never while it is about to break a core: that is what they should worry about.
	local shooter = if not (targetCity and self:_isFinishing(targetCity, position))
		then self:_findDistantShooter(obs, position, now)
		else nil
	if shooter then
		local seconds = cfg.CallOutSeconds / math.min(1, difficultyScale)
		self._callOut = {
			id = shooter.id,
			position = shooter.position,
			answerBy = now + seconds + 2,
		}
		self._nextCallOutAt = now + cfg.CallOutCooldownSeconds / math.min(1, difficultyScale)
		local decision = buildDecision(
			"CallOut",
			"CallOut",
			nil,
			Vector3.zero,
			false,
			safeUnitFlat(shooter.position - position, forward),
			shooter.position,
			shooter.id,
			{},
			"Commander",
			self._focusId,
			true,
			0,
			false
		)
		decision.calledOutId = shooter.id
		decision.callOutSeconds = seconds
		return decision
	end

	-- 3. Weak-spot guard maneuver: turn the weak spot away briefly.
	if now < self._guardUntil then
		return buildDecision(
			"Move",
			"GuardWeakSpot",
			nil,
			self._guardMove,
			false,
			self._guardFacing,
			position + self._guardFacing * 50,
			nil,
			{},
			"Travel",
			self._focusId,
			roar,
			beamError,
			false
		)
	end

	-- 4. Tall-building cover under heavy shelling (never overrides a nearly dead core).
	if now < self._coverUntil and self._coverPosition then
		local offset = flat(self._coverPosition - position)
		if offset.Magnitude > 16 then
			local dir = safeUnitFlat(offset, forward)
			return buildDecision(
				"Move",
				"Cover",
				self._coverPosition,
				dir,
				offset.Magnitude > PATHFIND_THRESHOLD,
				dir,
				self._coverPosition,
				nil,
				{},
				"Travel",
				self._focusId,
				roar,
				beamError,
				false
			)
		end
		-- Hold behind the building until the brief shelter window ends.
		return buildDecision(
			"Hold",
			"Cover",
			nil,
			Vector3.zero,
			false,
			forward,
			position + forward * 40,
			nil,
			{},
			"Travel",
			self._focusId,
			roar,
			beamError,
			false
		)
	end

	-- 5. Tactical flank swing around a defended city.
	if now < self._flankUntil and self._flankWaypoint then
		local offset = flat(self._flankWaypoint - position)
		if offset.Magnitude > 55 then
			local dir = safeUnitFlat(offset, forward)
			-- Brontide can burst-charge out of a crossfire during a flank.
			if
				self._special == "Beam"
				and now >= obs.cooldowns.chargeReadyAt
				and recentDamageFraction >= cfg.RetreatDamageFraction * 0.7
				and forward:Dot(dir) > 0.78
			then
				return buildDecision(
					"Charge",
					"Flank",
					nil,
					Vector3.zero,
					false,
					dir,
					position + dir * 120,
					nil,
					{},
					"Travel",
					self._focusId,
					roar,
					chargeError,
					false
				)
			end
			return buildDecision(
				"Move",
				"Flank",
				self._flankWaypoint,
				dir,
				offset.Magnitude > PATHFIND_THRESHOLD,
				dir,
				self._flankWaypoint,
				nil,
				{},
				"Travel",
				self._focusId,
				roar,
				beamError,
				false
			)
		else
			self._flankUntil = 0
		end
	end

	-- 6. Score all threats and objectives with commitment hysteresis.
	local candidates = self:_buildCandidates(
		obs,
		targetCity,
		stagePos,
		position,
		aggressionMult,
		recentDamageFraction,
		now
	)
	local focus = self:_selectFocus(candidates, now)
	if not focus then
		return buildDecision(
			"Hold",
			"Travel",
			nil,
			Vector3.zero,
			false,
			forward,
			position + forward * 40,
			nil,
			{},
			"Travel",
			nil,
			roar,
			beamError,
			false
		)
	end

	local offset = flat(focus.position - position)
	local dist = offset.Magnitude
	local gap = dist - focus.radius
	local towards = safeUnitFlat(offset, forward)
	local aligned = forward:Dot(towards) > 0.78

	-- 7. Tecton Quake: wait patiently for a cluster, but never forever.
	if self._special == "Quake" and now >= obs.cooldowns.specialReadyAt then
		local quakeValue, clusterCenter = self:_evaluateQuake(obs, focus, position)
		local immediateNeed = cfg.QuakeImmediateThreshold
			* (if self._phase == "Desperate" or now < self._postStaggerUntil then 0.75 else 1.0)
		if quakeValue >= immediateNeed then
			self._quakeWaitingSince = nil
			return buildDecision(
				"Quake",
				focus.mode,
				nil,
				Vector3.zero,
				false,
				towards,
				focus.aimPosition,
				if focus.threat then focus.threat.id else nil,
				{},
				focus.kind,
				focus.id,
				roar,
				0,
				false
			)
		elseif quakeValue >= 0.8 then
			self._quakeWaitingSince = self._quakeWaitingSince or now
			local maxHold = cfg.QuakeMaxHoldSeconds
				* (if self._phase == "Desperate" then 0.6 else 1.0)
			if now - self._quakeWaitingSince >= maxHold then
				self._quakeWaitingSince = nil
				return buildDecision(
					"Quake",
					focus.mode,
					nil,
					Vector3.zero,
					false,
					towards,
					focus.aimPosition,
					if focus.threat then focus.threat.id else nil,
					{},
					focus.kind,
					focus.id,
					roar,
					0,
					false
				)
			end
			-- Wade deeper into the cluster while holding the quake.
			if clusterCenter and flat(clusterCenter - position).Magnitude > 18 then
				local wadeDir = safeUnitFlat(clusterCenter - position, towards)
				return buildDecision(
					"Move",
					"EngageThreat",
					clusterCenter,
					wadeDir,
					false,
					wadeDir,
					clusterCenter,
					nil,
					{},
					focus.kind,
					focus.id,
					roar,
					0,
					false
				)
			end
		else
			self._quakeWaitingSince = nil
		end
	else
		self._quakeWaitingSince = nil
	end

	-- 8. Brontide Beam: lead moving targets and sweep across clusters.
	if self._special == "Beam" and now >= obs.cooldowns.specialReadyAt then
		local beamPos, beamId, sweepIds = self:_findBeamPlan(obs, focus, position, forward)
		if beamPos then
			local beamDir = safeUnitFlat(beamPos - position, forward)
			if forward:Dot(beamDir) > 0.72 then
				return buildDecision(
					"Beam",
					focus.mode,
					nil,
					Vector3.zero,
					false,
					beamDir,
					beamPos,
					beamId,
					sweepIds,
					focus.kind,
					focus.id,
					roar,
					beamError,
					false
				)
			else
				-- Turn smoothly to line up the beam while strafing slightly.
				local tangent = rotateY(beamDir, math.rad(90) * self._strafeSign)
				return buildDecision(
					"Move",
					"Strafe",
					nil,
					tangent,
					false,
					beamDir,
					beamPos,
					beamId,
					sweepIds,
					focus.kind,
					focus.id,
					roar,
					beamError,
					false
				)
			end
		end
	end

	-- 9. Close-quarters Smash + active strafing/angling between blows.
	if
		focus.kind ~= "Travel"
		and gap <= strikeReach
		and focusUnder(focus, SMASH_CEILING, SMASH_AIR_CEILING)
	then
		if aligned and now >= obs.cooldowns.smashReadyAt then
			return buildDecision(
				"Smash",
				focus.mode,
				nil,
				Vector3.zero,
				false,
				towards,
				focus.aimPosition,
				if focus.threat then focus.threat.id else nil,
				{},
				focus.kind,
				focus.id,
				roar,
				0,
				focus.kind == "Commander"
			)
		end

		-- Circle around the target instead of standing still during cooldown.
		local tangent = rotateY(towards, math.rad(90) * self._strafeSign)
		local desiredGap = strikeReach * 0.65
		local radialPush = math.clamp((gap - desiredGap) / 20, -0.5, 0.5)
		local strafeDir = safeUnitFlat(tangent + towards * radialPush, tangent)
		local strafeFacing = towards
		-- Tecton angles its armoured flank slightly between smashes under fire.
		if
			self._special == "Quake"
			and (obs.cooldowns.smashReadyAt - now) > 0.45
			and recentDamageFraction > 0.02
		then
			strafeFacing = safeUnitFlat(rotateY(towards, math.rad(36) * self._strafeSign), towards)
		end
		return buildDecision(
			"Move",
			"Strafe",
			nil,
			strafeDir,
			false,
			strafeFacing,
			focus.aimPosition,
			if focus.threat then focus.threat.id else nil,
			{},
			focus.kind,
			focus.id,
			roar,
			0,
			false
		)
	end

	-- 10. Charge: close gaps or plough through lines of tanks/turrets.
	if
		aligned
		and now >= obs.cooldowns.chargeReadyAt
		and focus.kind ~= "Commander"
		and focus.kind ~= "Travel"
		and focusUnder(focus, CHARGE_CEILING, SMASH_AIR_CEILING)
	then
		local lineCount = self:_countChargeLineTargets(obs, position, towards)
		local goodGap = gap > 68 and gap < 215
		local goodLine = lineCount >= 2 and gap > 36 and gap < 215
		if goodGap or goodLine then
			return buildDecision(
				"Charge",
				focus.mode,
				nil,
				Vector3.zero,
				false,
				towards,
				focus.aimPosition,
				if focus.threat then focus.threat.id else nil,
				{},
				focus.kind,
				focus.id,
				roar,
				chargeError,
				false
			)
		end
	end

	-- 11. Brontide kiting when Beam is almost ready against a mid-range threat.
	if
		self._special == "Beam"
		and focus.threat ~= nil
		and focus.kind ~= "Commander"
		and (obs.cooldowns.specialReadyAt - now) <= 2.2
		and gap >= 55
		and gap <= 170
	then
		local tangent = rotateY(towards, math.rad(90) * self._strafeSign)
		local away = if gap < 95 then -towards * 0.45 else Vector3.zero
		local kiteDir = safeUnitFlat(tangent + away, tangent)
		return buildDecision(
			"Move",
			"Strafe",
			nil,
			kiteDir,
			false,
			towards,
			focus.aimPosition,
			focus.threat.id,
			{},
			focus.kind,
			focus.id,
			roar,
			beamError,
			false
		)
	end

	-- 12. Occasional approach feint (readable, on a long cooldown).
	if
		now >= self._feintCooldownUntil
		and self._phase ~= "Desperate"
		and focus.threat ~= nil
		and focus.threat.isPiloted
		and gap >= 90
		and gap <= 190
	then
		self._feintCooldownUntil = now + cfg.FeintCooldownSeconds
		self._feintUntil = now + cfg.FeintDurationSeconds
		self._feintSign = if self:_nextRandom() < 0.5 then 1 else -1
	end
	if now < self._feintUntil and gap > 55 then
		local feintDir = safeUnitFlat(rotateY(towards, math.rad(42) * self._feintSign), towards)
		return buildDecision(
			"Move",
			"Feint",
			nil,
			feintDir,
			false,
			feintDir,
			focus.aimPosition,
			if focus.threat then focus.threat.id else nil,
			{},
			focus.kind,
			focus.id,
			roar,
			chargeError,
			false
		)
	end

	-- 13. Standard closing march with personality-specific angling.
	local usePathfinder = dist > PATHFIND_THRESHOLD
	local moveDir = towards
	local moveFacing = towards
	-- Weaving spoils aim on the way in, but it also loses the race to a tank that
	-- is backing off, so it runs straight once it is running.
	if not usePathfinder and not running and focus.kind ~= "Travel" and gap > strikeReach then
		if self._special == "Quake" and recentDamageFraction > 0.025 then
			-- Tecton weaves and shows its armoured shoulder while wading through fire.
			moveDir = safeUnitFlat(rotateY(towards, math.rad(24) * self._weaveSign), towards)
			moveFacing = safeUnitFlat(rotateY(towards, math.rad(38) * self._weaveSign), towards)
		elseif self._special == "Beam" and focus.threat ~= nil and gap > 65 then
			-- Brontide sidesteps slightly on approach so slow cannon shells miss.
			moveDir = safeUnitFlat(rotateY(towards, math.rad(20) * self._strafeSign), towards)
			moveFacing = towards
		end
	end

	return buildDecision(
		"Move",
		focus.mode,
		focus.position,
		moveDir,
		usePathfinder,
		moveFacing,
		focus.aimPosition,
		if focus.threat then focus.threat.id else nil,
		{},
		focus.kind,
		focus.id,
		roar,
		beamError,
		false
	)
end

return table.freeze(KaijuMind)
