--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local GunBody = require(script.Parent.Parent.World.GunBody)
local GunShape = require(ReplicatedStorage.Shared.World.GunShape)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local MissileFlight = require(ReplicatedStorage.Shared.MissileFlight)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LastBlow = require(script.Parent.Parent.World.LastBlow)
local PerceptionRules = require(ReplicatedStorage.Shared.PerceptionRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local SafeDescent = require(script.Parent.Parent.World.SafeDescent)
local ShellArc = require(ReplicatedStorage.Shared.ShellArc)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TurretDefinitions = require(ReplicatedStorage.Shared.TurretDefinitions)
local TurretPlacementRules = require(ReplicatedStorage.Shared.TurretPlacementRules)
local UnitTactics = require(script.Parent.Parent.World.UnitTactics)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type TurretProfile = TurretDefinitions.Profile

type RosterEntry = {
	player: Player,
	role: PlayerRole.Value,
	character: Model,
	humanoid: Humanoid,
	rootPart: BasePart,
}

type TargetEntry = {
	id: string,
	team: string,
	character: Model,
	humanoid: Humanoid?,
	rootPart: BasePart,
	userId: number,
	isYoung: boolean?,
	flies: boolean?,
}

-- One missile of a salvo: whom it is for, and where that is now.
type Aim = { id: string, at: Vector3 }

type TurretRecord = {
	model: Model,
	muzzle: BasePart,
	captureZone: BasePart?,
	profile: TurretProfile,
	lastShotAt: number,
	-- When its barrels were last told to turn, and since when they have been.
	readyAt: number,
	readySince: number,
	shotSequence: number,
	captureTeam: string,
	captureProgress: number,
	targetUserId: number,
	targetEntityId: string,
	targetAcquiredAt: number,
	-- How long whoever works it takes to lay on what it is aiming at.
	reactSeconds: number,
	-- Where it last saw the kaiju itself, and when.
	kaijuPlace: Vector3?,
	kaijuSeenAt: number,
	health: number,
	maxHealth: number,
	tier: number,
	ownerUserId: number,
	isRuntimePlaced: boolean,
	supportStructureId: string,
	upgradePrompt: ProximityPrompt?,
	upgradeConnection: RBXScriptConnection?,
	pilot: Player?,
	pilotLastInputAt: number,
	pilotLastAimDir: Vector3?,
	pilotAimPoint: Vector3?,
	stunnedUntil: number,
	pilotSequence: number,
	pilotPrompt: ProximityPrompt?,
	pilotPromptConnection: RBXScriptConnection?,
	restDirection: Vector3,
	seed: number,
	smoothedAimPosition: Vector3?,
	partStates: { [BasePart]: PartState },
	lastHitAt: number,
	-- What it stood on has come down, so it cannot be put up again.
	footingGone: boolean,
	-- Sees past the gun itself. Which that is never changes.
	sight: RaycastParams,
	-- When what its prompts offer is next gone over, if nothing happens to it first.
	promptsAt: number,
}

-- How each part was before the gun was wrecked.
type PartState = { transparency: number, canQuery: boolean, canCollide: boolean }

type ProjectileRecord = {
	id: string,
	sourceModel: Model,
	ownerTeam: PlayerRole.Value,
	ownerUserId: number,
	pointMultiplier: number,
	-- The commander who aimed it by hand, if one did.
	pilot: Player?,
	damageMultiplier: number,
	profile: TurretProfile,
	targetEntityId: string?,
	expectedDamage: number,
	position: Vector3,
	velocity: Vector3,
	expiresAt: number,
	-- How far its blast reaches.
	radius: number,
	missile: Missile?,
}

-- What makes a projectile a missile: it is steered all the way in.
type Missile = {
	launchedAt: number,
	-- Where it is being sent. A missile with a pilot follows their sights; one
	-- without follows its target.
	goal: Vector3?,
	-- Asked every step for where the sights are now; nil once nobody is aiming.
	follow: (() -> Vector3?)?,
	climb: Climb?,
	topSpeed: number?,
}

-- A missile sent straight up, to come down on its target from above.
type Climb = {
	-- The height at which it tips over, and whether it has.
	top: number,
	over: boolean,
	-- How much sky there is to cross in, and where round the target it lands.
	sky: number,
	scatter: Vector3,
}

-- Anybody may fire a missile through LaunchMissile: guns, commanders and units.
type MissileOrder = {
	id: string,
	source: Model,
	origin: Vector3,
	direction: Vector3,
	goal: Vector3?,
	follow: (() -> Vector3?)?,
	profile: TurretProfile,
	ownerTeam: PlayerRole.Value,
	ownerUserId: number,
	pilot: Player?,
	pointMultiplier: number?,
	damageMultiplier: number?,
	targetEntityId: string?,
	expectedDamage: number?,
	turretId: string?,
	sequence: number?,
	climb: Climb?,
	-- How fast it leaves, for one let go by something that is itself quick.
	speed: number?,
	-- How fast it gets, if that is not what every other does.
	topSpeed: number?,
}

local AI_CITY_TIER = 2
-- With nothing left to stand on, a wreck clears away at once.
local FALLEN_SECONDS = 4
local REPAIR = EconomyContract.TurretRepair
local SALVO_GAP_SECONDS = 0.17
-- How much of a flak shell reaches whoever is only near where it went off.
local BURST_SHARE = 0.6
-- Shots are looked at a few times a second. One that is late by less than this has
-- the lateness taken off the wait for the next, so guns fire as fast as they say.
local LATE_SECONDS = 0.2
-- With somebody at it, how long barrels keep turning after the trigger is let go.
local SPIN_HOLD_SECONDS = 0.5

local HAND_ROCKET: TurretProfile = {
	Id = "HandRocket",
	Tier = 1,
	Name = "Rocket launcher",
	Rounds = 1,
	Effect = "Rocket",
	AttackKind = "Projectile",
	FireIntervalSeconds = 0,
	TargetLockSeconds = 0,
	Range = (WeaponContract.Get("Launcher") :: any).range,
	HumanDamage = 0,
	KaijuDamage = (WeaponContract.Get("Launcher") :: any).damage,
	UnitDamage = WeaponContract.RocketUnitDamage,
	ProjectileSpeed = MissileFlight.TopSpeed,
	ProjectileLifetimeSeconds = MissileFlight.LifeSeconds,
	ImpactRadius = WeaponContract.RocketSplash,
}

-- Past this an idle gun is a speck, and stays as it is.
local SWEEP_SEEN = 1500
local PROMPT_SECONDS = 0.6

local TurretService = {}
TurretService.__index = TurretService

local function readNumber(model: Model, name: string, minimum: number): number?
	local value = model:GetAttribute(name)
	if type(value) ~= "number" or value ~= value or value < minimum then
		return nil
	end
	return value
end

local function setAttributeIfChanged(instance: Instance, name: string, value: any)
	if instance:GetAttribute(name) ~= value then
		instance:SetAttribute(name, value)
	end
end

-- Takes its next shot if it is due.
local function takeShot(record: TurretRecord, cadence: number, now: number): boolean
	local due = record.lastShotAt + record.profile.FireIntervalSeconds / cadence
	if now < due then
		return false
	end
	record.lastShotAt = if now - due < LATE_SECONDS then due else now
	return true
end

-- Whether its barrels are up to speed, or its hatches open. Told every time somebody
-- wants to fire it.
local function makeReady(record: TurretRecord, now: number): boolean
	if now - record.readyAt > SPIN_HOLD_SECONDS then
		record.readySince = now
	end
	record.readyAt = now
	setAttributeIfChanged(record.model, TurretContract.Attribute.Ready, true)
	return record.profile.Effect ~= "Minigun"
		or now - record.readySince >= record.profile.TargetLockSeconds
end

-- How far up a gun can see the sky, as far as its missiles would climb.
local function skyOver(record: TurretRecord): number
	local most = MissileFlight.Vertical.Climb + 40
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { record.model }
	local hit = workspace:Raycast(record.muzzle.Position, Vector3.new(0, most, 0), params)
	return if hit then hit.Distance - 40 else most - 40
end

-- Where anybody is looking on from: every player, or what they are watching, and the
-- computer's kaiju, which is what most of them are watching.
local function onlookers(): { Vector3 }
	local places = {} :: { Vector3 }
	for _, player in Players:GetPlayers() do
		local focus = player.ReplicationFocus
		local character = player.Character
		if focus and focus:IsA("BasePart") then
			table.insert(places, focus.Position)
		elseif character then
			table.insert(places, character:GetPivot().Position)
		end
	end
	local _, _, root = KaijuLocator.Ai()
	if root then
		table.insert(places, root.Position)
	end
	return places
end

local function isWatched(position: Vector3, places: { Vector3 }): boolean
	for _, place in places do
		if (place - position).Magnitude < SWEEP_SEEN then
			return true
		end
	end
	return false
end

local function getRoster(): { RosterEntry }
	local roster = {}
	for _, player in Players:GetPlayers() do
		local role = PlayerRole.Get(player)
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
		-- Spectators are not part of the fight, wherever they wander.
		if
			role
			and role ~= PlayerRole.Spectator
			and character
			and humanoid
			and humanoid.Health > 0
			and rootPart
			and rootPart:IsA("BasePart")
		then
			table.insert(roster, {
				player = player,
				role = role,
				character = character,
				humanoid = humanoid,
				rootPart = rootPart,
			})
		end
	end
	return roster
end

local function hasUnsafeUnanchoredPart(model: Model): boolean
	local rig = model:FindFirstChild(TurretContract.Rig.ModelName)
	local rigRoot = if rig then rig:FindFirstChild(TurretContract.Rig.RootName) else nil
	local yawMotor = if rig then rig:FindFirstChild(TurretContract.Rig.YawMotorName, true) else nil
	local pitchMotor = if rig
		then rig:FindFirstChild(TurretContract.Rig.PitchMotorName, true)
		else nil
	if rig then
		if
			not rigRoot
			or not rigRoot:IsA("BasePart")
			or not rigRoot.Anchored
			or not yawMotor
			or not yawMotor:IsA("Motor6D")
			or yawMotor.Part0 ~= rigRoot
			or not pitchMotor
			or not pitchMotor:IsA("Motor6D")
			or pitchMotor.Part0 ~= yawMotor.Part1
		then
			return true
		end
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and not descendant.Anchored then
			if not rigRoot or not rigRoot:IsA("BasePart") then
				return true
			end
			if descendant.AssemblyRootPart ~= rigRoot then
				return true
			end
		end
	end
	return false
end

function TurretService.new(effectRemote: RemoteEvent, roundService: any, enemyService: any)
	local self = setmetatable({}, TurretService)
	self._effectRemote = effectRemote
	self._roundService = roundService
	self._enemyService = enemyService
	self._records = {} :: { [Model]: TurretRecord }
	self._ids = {} :: { [string]: Model }
	self._projectiles = {} :: { [string]: ProjectileRecord }
	self._connections = {} :: { RBXScriptConnection }
	self._perceptionAccumulator = 0
	self._projectileAccumulator = 0
	self._steerAccumulator = 0
	self._nextHandRocket = 0
	-- What each commander with a rocket in the air last had under their sights.
	self._handSights = {} :: { [Player]: Vector3 }
	self._lastRoundPhase = roundService:GetPhase()
	self._nextTurretSeed = 0
	return self
end

function TurretService:_getTargets(roster: { RosterEntry }): { TargetEntry }
	local targets = {}
	for _, entry in roster do
		table.insert(targets, {
			id = `player:{entry.player.UserId}`,
			team = entry.role,
			character = entry.character,
			humanoid = entry.humanoid,
			rootPart = entry.rootPart,
			userId = entry.player.UserId,
		})
	end
	local aiModel, aiHumanoid, aiRoot = KaijuLocator.Ai()
	if aiModel and aiHumanoid and aiRoot and aiHumanoid.Health > 0 then
		table.insert(targets, {
			id = "kaiju:ai",
			team = PlayerRole.Kaiju,
			character = aiModel,
			humanoid = aiHumanoid,
			rootPart = aiRoot,
			userId = KaijuLocator.AiUserId,
		})
	end
	for _, entry in self._enemyService:GetTargets() do
		table.insert(targets, {
			id = entry.id,
			team = entry.team,
			character = entry.character,
			humanoid = nil,
			rootPart = entry.rootPart,
			userId = entry.userId,
			isYoung = entry.isYoung,
			flies = entry.flies,
		})
	end
	return targets
end

function TurretService:_setCaptureState(
	record: TurretRecord,
	ownerTeam: string,
	state: string,
	captureTeam: string,
	progress: number
)
	local model = record.model
	record.captureTeam = captureTeam
	record.captureProgress = progress
	setAttributeIfChanged(model, TurretContract.Attribute.OwnerTeam, ownerTeam)
	setAttributeIfChanged(model, TurretContract.Attribute.CaptureState, state)
	setAttributeIfChanged(model, TurretContract.Attribute.CaptureTeam, captureTeam)
	setAttributeIfChanged(model, TurretContract.Attribute.CaptureProgress, progress)
end

function TurretService:_clearTarget(record: TurretRecord, keepAimPose: boolean?)
	if record.targetEntityId ~= "" then
		self._effectRemote:FireAllClients({
			phase = "CancelLock",
			turretId = record.model:GetAttribute(TurretContract.Attribute.Id),
		})
	end
	record.targetUserId = 0
	record.targetEntityId = ""
	record.targetAcquiredAt = 0
	record.reactSeconds = 0
	if not record.pilot then
		setAttributeIfChanged(record.model, TurretContract.Attribute.Ready, false)
	end
	setAttributeIfChanged(record.model, TurretContract.Attribute.TargetUserId, 0)
	setAttributeIfChanged(record.model, TurretContract.Attribute.TargetEntityId, "")
	if not keepAimPose then
		record.smoothedAimPosition = nil
		setAttributeIfChanged(record.model, TurretContract.Attribute.AimActive, false)
	end
	setAttributeIfChanged(
		record.model,
		TurretContract.Attribute.TargetingState,
		TurretContract.TargetingState.Idle
	)
end

-- Every part of it as it stands, so a wreck can be put back as it was.
local function noteParts(record: TurretRecord)
	table.clear(record.partStates)
	for _, descendant in record.model:GetDescendants() do
		if descendant:IsA("BasePart") then
			record.partStates[descendant] = {
				transparency = descendant.Transparency,
				canQuery = descendant.CanQuery,
				canCollide = descendant.CanCollide,
			}
		end
	end
end

-- An upgrade is a new gun on the same spot.
local function setTier(record: TurretRecord, tier: number)
	local profile = TurretDefinitions.Get(record.profile.Id, tier)
	if tier == record.tier or not profile then
		return
	end
	record.tier = tier
	record.profile = profile
	record.lastShotAt = -math.huge
	GunBody.Dress(record.model, profile.Id, tier)
	noteParts(record)
	for _, prompt in { record.pilotPrompt, record.upgradePrompt } do
		(prompt :: ProximityPrompt).ObjectText = profile.Name
	end
end

local function standUp(record: TurretRecord)
	for part, state in record.partStates do
		if part.Parent then
			part.Transparency = state.transparency
			part.CanQuery = state.canQuery
			part.CanCollide = state.canCollide
		end
	end
end

function TurretService:_reset(record: TurretRecord)
	self:_clearTarget(record)
	self:_releasePilot(record, false)
	record.lastShotAt = -math.huge
	record.kaijuPlace = nil
	record.kaijuSeenAt = -math.huge
	record.shotSequence = 0
	record.stunnedUntil = 0
	setAttributeIfChanged(record.model, TurretContract.Attribute.StunnedUntil, 0)
	if not record.isRuntimePlaced then
		record.ownerUserId = 0
		setAttributeIfChanged(record.model, TurretContract.Attribute.OwnerUserId, 0)
	end
	record.lastHitAt = -math.huge
	record.footingGone = false
	standUp(record)
	setTier(record, 1)
	self:_setCaptureState(
		record,
		if record.isRuntimePlaced then PlayerRole.Human else TurretContract.NeutralTeam,
		if record.isRuntimePlaced then TurretContract.State.Owned else TurretContract.State.Neutral,
		if record.isRuntimePlaced then PlayerRole.Human else TurretContract.NeutralTeam,
		if record.isRuntimePlaced then 1 else 0
	)
	record.maxHealth = Config.Turrets.MaximumHealth
	record.health = record.maxHealth
	self:_syncTierVisuals(record)
	setAttributeIfChanged(record.model, TurretContract.Attribute.ShotSequence, 0)
	setAttributeIfChanged(record.model, TurretContract.Attribute.Health, record.health)
	setAttributeIfChanged(record.model, TurretContract.Attribute.MaxHealth, record.maxHealth)
	setAttributeIfChanged(record.model, TurretContract.Attribute.Tier, record.tier)
end

function TurretService:_syncTierVisuals(record: TurretRecord)
	setAttributeIfChanged(record.model, TurretContract.Attribute.Tier, record.tier)
	self:_syncPrompts(record)
end

-- What mending it would cost, while it is hurt enough to offer.
local function repairCost(record: TurretRecord): number?
	local left = record.health / record.maxHealth
	return if record.health > 0 and left < REPAIR.OfferBelow
		then EconomyContract.GetRepairCost(record.profile.Id, record.tier, left)
		else nil
end

local function isCalm(record: TurretRecord): boolean
	return os.clock() - record.lastHitAt >= REPAIR.CalmSeconds
end

local function canRebuild(record: TurretRecord): boolean
	if record.health > 0 or record.footingGone or not isCalm(record) then
		return false
	end
	local kaiju = KaijuLocator.Character()
	return kaiju == nil
		or (kaiju:GetPivot().Position - record.model:GetPivot().Position).Magnitude
			> REPAIR.KaijuDistance
end

local function offer(prompt: ProximityPrompt?, words: string?)
	if not prompt then
		return
	end
	if words and prompt.ActionText ~= words then
		prompt.ActionText = words
	end
	if prompt.Enabled ~= (words ~= nil) then
		prompt.Enabled = words ~= nil
	end
end

-- One prompt gets a commander on the gun, or puts its wreck up again. The other
-- mends it, and once there is nothing to mend, makes it better.
function TurretService:_syncPrompts(record: TurretRecord)
	local ours = record.health > 0
		and record.model:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human
	local main: string?, second: string? = nil, nil
	if ours then
		main = if record.pilot then "Take over" else "Use this gun"
		local mend = repairCost(record)
		local nextTier = record.tier + 1
		local upgrade = EconomyContract.GetUpgradeCost(record.profile.Id, nextTier)
		local better = TurretDefinitions.Get(record.profile.Id, nextTier)
		if mend then
			second = if isCalm(record) then `Repair ({mend})` else nil
		elseif upgrade and better then
			second = `Upgrade: {better.Name} ({upgrade})`
		end
	end
	local rebuild = canRebuild(record)
	if rebuild then
		main = `Rebuild ({EconomyContract.GetRebuildCost(record.profile.Id) or 0})`
	end
	setAttributeIfChanged(record.model, TurretContract.Attribute.CanRebuild, rebuild)
	offer(record.pilotPrompt, main)
	offer(record.upgradePrompt, second)
end

function TurretService:_releasePilot(record: TurretRecord, blownOut: boolean)
	local pilot = record.pilot
	record.pilot = nil
	record.pilotLastInputAt = -math.huge
	record.pilotLastAimDir = nil
	record.pilotAimPoint = nil
	setAttributeIfChanged(record.model, TurretContract.Attribute.PilotUserId, 0)
	setAttributeIfChanged(record.model, TurretContract.Attribute.Ready, false)
	if pilot then
		if
			pilot:GetAttribute("ActiveTurretId")
			== record.model:GetAttribute(TurretContract.Attribute.Id)
		then
			pilot:SetAttribute("ActiveTurretId", "")
		end
		SafeDescent.Begin(pilot.Character, blownOut)
	end
	self:_syncTierVisuals(record)
end

function TurretService:ReleasePlayerPilot(player: Player)
	for _, record in self._records do
		if record.pilot == player then
			self:_releasePilot(record, false)
		end
	end
end

function TurretService:TryPilot(turretId: string, player: Player): boolean
	local model = self._ids[turretId]
	local record = model and self._records[model]
	if
		not record
		or record.health <= 0
		or self._roundService:GetPhase() ~= "Active"
		or not PlayerRole.IsHuman(player)
		or model:GetAttribute(TurretContract.Attribute.OwnerTeam) ~= PlayerRole.Human
	then
		return false
	end
	local activeVehicle = player:GetAttribute(VehicleContract.PlayerAttribute)
	local activeMobility = player:GetAttribute("ActiveMobilityVehicleId")
	if
		(type(activeVehicle) == "string" and activeVehicle ~= "")
		or (type(activeMobility) == "string" and activeMobility ~= "")
	then
		return false
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if
		not character
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or (root.Position - model:GetPivot().Position).Magnitude > 30
	then
		return false
	end
	if record.pilot == player then
		return true
	end
	if record.pilot ~= nil then
		-- Anti-griefing: only the turret owner can reclaim an occupied seat.
		if record.ownerUserId == player.UserId then
			self:_releasePilot(record, false)
		else
			return false
		end
	end
	for _, other in self._records do
		if other ~= record and other.pilot == player then
			self:_releasePilot(other, false)
		end
	end
	record.pilot = player
	record.pilotLastInputAt = os.clock()
	record.pilotLastAimDir = nil
	record.pilotSequence = 0
	setAttributeIfChanged(model, TurretContract.Attribute.PilotUserId, player.UserId)
	player:SetAttribute("ActiveTurretId", turretId)
	self:_syncTierVisuals(record)
	return true
end

function TurretService:_isPilotValid(record: TurretRecord): boolean
	local pilot = record.pilot
	if not pilot or pilot.Parent ~= Players or not PlayerRole.IsHuman(pilot) then
		return false
	end
	if os.clock() - record.pilotLastInputAt > 30 then
		return false
	end
	local character = pilot.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if
		not character
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
	then
		return false
	end
	if (root.Position - record.model:GetPivot().Position).Magnitude > 36 then
		return false
	end
	return true
end

function TurretService:HandlePilotControl(player: Player, payload: any)
	if not PlayerRole.IsHuman(player) or type(payload) ~= "table" then
		return
	end
	local turretId = payload.turretId
	if type(turretId) ~= "string" then
		return
	end
	local model = self._ids[turretId]
	local record = model and self._records[model]
	if not record or record.pilot ~= player or record.health <= 0 then
		return
	end
	local action = payload.action
	if action == "pilotExit" then
		self:_releasePilot(record, false)
		return
	end
	if self._roundService:GetPhase() ~= "Active" then
		return
	end
	if not self:_isPilotValid(record) then
		self:_releasePilot(record, false)
		return
	end
	local dir = MathValidation.NormalizeFiniteDirection(payload.aimDirection)
	if not dir then
		return
	end
	local now = os.clock()
	-- Only refresh the 30s AFK handback timer when the pilot genuinely changes
	-- aim direction or fires, never on idle 10 Hz heartbeat packets.
	if
		action == "pilotFire"
		or not record.pilotLastAimDir
		or record.pilotLastAimDir:Dot(dir) < 0.9994
	then
		record.pilotLastAimDir = dir
		record.pilotLastInputAt = now
	end
	local aimPoint = payload.aimPoint
	record.pilotAimPoint = if MathValidation.IsFiniteVector3(aimPoint)
			and (aimPoint - record.muzzle.Position).Magnitude
				<= Config.Combat.AimQueryRange * 1.5
		then aimPoint
		else nil
	local targetPos = record.muzzle.Position + dir * record.profile.Range
	setAttributeIfChanged(record.model, TurretContract.Attribute.AimActive, true)
	setAttributeIfChanged(record.model, TurretContract.Attribute.AimTargetPosition, targetPos)
	if now < record.stunnedUntil then
		return
	end
	if action ~= "pilotFire" then
		if now - record.readyAt > SPIN_HOLD_SECONDS then
			setAttributeIfChanged(record.model, TurretContract.Attribute.Ready, false)
		end
		return
	end
	local isReady = makeReady(record, now)
	-- Manual piloting grants a modest 1.2x overclock cadence bonus.
	local perkCadence = if self._getCadenceMultiplier then self._getCadenceMultiplier() else 1.0
	if not isReady or not takeShot(record, perkCadence * 1.2, now) then
		return
	end
	record.shotSequence += 1
	setAttributeIfChanged(record.model, TurretContract.Attribute.ShotSequence, record.shotSequence)
	if record.profile.AttackKind == "Hitscan" then
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local filter: { Instance } = { record.model }
		if player.Character then
			table.insert(filter, player.Character)
		end
		params.FilterDescendantsInstances = filter
		local reach = dir * record.profile.Range
		local hit = workspace:Raycast(record.muzzle.Position, reach, params)
		hit = self._enemyService:FirstInPath(record.muzzle.Position, reach, hit) or hit
		local endPos = if hit then hit.Position else targetPos
		if hit then
			local kaiju = KaijuLocator.Character()
			local humanoid = kaiju
				and hit.Instance:IsDescendantOf(kaiju)
				and kaiju:FindFirstChildOfClass("Humanoid")
			local enemyId = EnemyContract.IdFromPart(hit.Instance, true)
			if enemyId then
				self._enemyService:Damage(
					enemyId,
					record.profile.UnitDamage or record.profile.KaijuDamage,
					player
				)
			end
			if humanoid and humanoid.Health > 0 then
				local dmg = record.profile.KaijuDamage
				if self._getKaijuDamageMultiplier then
					dmg *= self._getKaijuDamageMultiplier()
				end
				if self._weakSpotService then
					dmg = self._weakSpotService:Strike(
						player,
						hit.Instance,
						humanoid,
						hit.Position,
						dmg
					)
				end
				dmg = LastBlow.Strike(humanoid, dmg, "Gun", player)
				if self._onTurretDamagedKaiju then
					self._onTurretDamagedKaiju(
						player.UserId,
						dmg * EconomyContract.ManualPilotPointBonus,
						false,
						true
					)
				end
			end
			if record.profile.ImpactRadius > 0 then
				self:_burst(
					record,
					PlayerRole.Human,
					hit.Position,
					hit.Instance,
					player.UserId,
					player
				)
			end
		end
		self._effectRemote:FireAllClients({
			phase = "Hitscan",
			turretId = turretId,
			effect = record.profile.Effect,
			ownerTeam = PlayerRole.Human,
			origin = record.muzzle.Position,
			target = endPos,
			sequence = record.shotSequence,
		})
	else
		self:_launchProjectile(
			record,
			PlayerRole.Human,
			targetPos,
			now,
			player,
			EconomyContract.ManualPilotPointBonus
		)
	end
end

function TurretService:SetWeakSpotService(weakSpotService: any)
	self._weakSpotService = weakSpotService
end

function TurretService:SetCallbacks(
	callbacks: {
		onTurretCaptured: ((player: Player, turretId: string) -> ())?,
		onTurretDestroyed: ((turretId: string, model: Model, isNobodys: boolean) -> ())?,
		-- The third is true for a rocket fired from the shoulder.
		onTurretDamagedKaiju: ((
			ownerUserId: number,
			damage: number,
			byHand: boolean?,
			-- Whether somebody aimed it, from the hand or from the gun's seat.
			isAimed: boolean?
		) -> ())?,
		onMissilesSwatted: ((count: number) -> ())?,
		getKaijuDamageMultiplier: (() -> number)?,
		getCadenceMultiplier: (() -> number)?,
	}
)
	self._onTurretCaptured = callbacks.onTurretCaptured
	self._onTurretDestroyed = callbacks.onTurretDestroyed
	self._onTurretDamagedKaiju = callbacks.onTurretDamagedKaiju
	self._onMissilesSwatted = callbacks.onMissilesSwatted
	self._getKaijuDamageMultiplier = callbacks.getKaijuDamageMultiplier
	self._getCadenceMultiplier = callbacks.getCadenceMultiplier
end

function TurretService:_register(instance: Instance)
	if
		not instance:IsA("Model")
		or self._records[instance]
		or not instance:IsDescendantOf(workspace)
	then
		return
	end
	if self:GetRegisteredCount() >= Config.Turrets.MaximumActive then
		warn(`[TurretService] Turret cap reached; ignored {instance:GetFullName()}`)
		return
	end

	local turretId = instance:GetAttribute(TurretContract.Attribute.Id)
	local profile = TurretDefinitions.Get(instance:GetAttribute(TurretContract.Attribute.Archetype))
	local muzzle = instance:FindFirstChild("Muzzle", true)
	local captureZone = instance:FindFirstChild("CaptureZone", true)
	if
		type(turretId) ~= "string"
		or turretId == ""
		or self._ids[turretId]
		or not profile
		or not muzzle
		or not muzzle:IsA("BasePart")
		or not muzzle.Anchored
		or hasUnsafeUnanchoredPart(instance)
		or not readNumber(instance, TurretContract.Attribute.CaptureRadius, 1)
		or not readNumber(instance, TurretContract.Attribute.CaptureSeconds, 0.1)
	then
		warn(`[TurretService] Invalid or unsafe turret contract: {instance:GetFullName()}`)
		return
	end

	local isRuntimePlaced = instance:GetAttribute(TurretContract.Attribute.IsRuntimePlaced) == true
	local ownerAttr = instance:GetAttribute(TurretContract.Attribute.OwnerUserId)
	local supportAttr = instance:GetAttribute(TurretContract.Attribute.SupportStructureId)
	-- Prompts live at the middle of the emplacement; the muzzle can be thirty
	-- studs from anyone standing beside the gun.
	local promptAnchor = instance:FindFirstChild("PromptAnchor", true)
	if not promptAnchor then
		promptAnchor = Instance.new("Attachment")
		promptAnchor.Name = "PromptAnchor"
		promptAnchor.Parent = instance.PrimaryPart or captureZone or muzzle
		promptAnchor.WorldPosition = instance:GetPivot().Position + Vector3.new(0, 6, 0)
	end
	local displayName = profile.Name
	local upgradePrompt = Instance.new("ProximityPrompt")
	upgradePrompt.Style = Enum.ProximityPromptStyle.Custom
	upgradePrompt.Name = "UpgradeTurretPrompt"
	upgradePrompt.ObjectText = displayName
	upgradePrompt.KeyboardKeyCode = Enum.KeyCode.U
	upgradePrompt.GamepadKeyCode = Enum.KeyCode.ButtonY
	upgradePrompt.HoldDuration = 0
	upgradePrompt.MaxActivationDistance = 28
	upgradePrompt.RequiresLineOfSight = false
	upgradePrompt.Enabled = false
	upgradePrompt.Parent = promptAnchor

	local pilotPrompt = Instance.new("ProximityPrompt")
	pilotPrompt.Style = Enum.ProximityPromptStyle.Custom
	pilotPrompt.Name = "PilotTurretPrompt"
	pilotPrompt.ObjectText = displayName
	pilotPrompt.ActionText = "Use this gun"
	pilotPrompt.KeyboardKeyCode = Enum.KeyCode.E
	pilotPrompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	pilotPrompt.HoldDuration = 0
	pilotPrompt.MaxActivationDistance = 28
	pilotPrompt.RequiresLineOfSight = false
	pilotPrompt.Enabled = false
	pilotPrompt.Parent = promptAnchor

	self._nextTurretSeed += 1
	local rig = instance:FindFirstChild(TurretContract.Rig.ModelName)
	local rigRoot = if rig then rig:FindFirstChild(TurretContract.Rig.RootName) else nil
	local restDirection = if rigRoot and rigRoot:IsA("BasePart")
		then rigRoot.CFrame.LookVector
		else muzzle.CFrame.LookVector

	local sight = RaycastParams.new()
	sight.FilterType = Enum.RaycastFilterType.Exclude
	sight.FilterDescendantsInstances = { instance }
	sight.IgnoreWater = false
	local record: TurretRecord = {
		model = instance,
		muzzle = muzzle,
		captureZone = if captureZone and captureZone:IsA("BasePart") then captureZone else nil,
		profile = profile,
		lastShotAt = -math.huge,
		readyAt = -math.huge,
		readySince = 0,
		shotSequence = 0,
		captureTeam = TurretContract.NeutralTeam,
		captureProgress = 0,
		targetUserId = 0,
		targetEntityId = "",
		targetAcquiredAt = 0,
		reactSeconds = 0,
		kaijuPlace = nil,
		kaijuSeenAt = -math.huge,
		health = Config.Turrets.MaximumHealth,
		maxHealth = Config.Turrets.MaximumHealth,
		tier = 1,
		ownerUserId = if type(ownerAttr) == "number" then ownerAttr else 0,
		isRuntimePlaced = isRuntimePlaced,
		supportStructureId = if type(supportAttr) == "string" then supportAttr else "",
		upgradePrompt = upgradePrompt,
		upgradeConnection = nil,
		pilot = nil,
		pilotLastInputAt = -math.huge,
		pilotLastAimDir = nil,
		pilotAimPoint = nil,
		stunnedUntil = 0,
		pilotSequence = 0,
		pilotPrompt = pilotPrompt,
		pilotPromptConnection = nil,
		restDirection = restDirection,
		seed = self._nextTurretSeed,
		smoothedAimPosition = nil,
		partStates = {},
		lastHitAt = -math.huge,
		footingGone = false,
		sight = sight,
		promptsAt = 0,
	}
	noteParts(record)
	self._records[instance] = record
	self._ids[turretId] = instance
	record.upgradeConnection = upgradePrompt.Triggered:Connect(function(player)
		if not self._economyServiceRef then
			return
		elseif repairCost(record) then
			self:TryRepair(turretId, player, self._economyServiceRef)
		else
			self:TryUpgrade(turretId, player, self._economyServiceRef)
		end
	end)
	record.pilotPromptConnection = pilotPrompt.Triggered:Connect(function(player)
		if record.health > 0 then
			self:TryPilot(turretId, player)
		elseif self._economyServiceRef then
			self:TryRebuild(turretId, player, self._economyServiceRef)
		end
	end)
	self:_reset(record)
end

function TurretService:SetEconomyService(economyService: any)
	self._economyServiceRef = economyService
end

-- Whether this commander is on their feet beside the gun, and so may work on it.
function TurretService:_canWorkOn(record: TurretRecord, player: Player): boolean
	if
		self._roundService:GetPhase() ~= "Active"
		or not PlayerRole.IsHuman(player)
		or not VehicleContract.IsOnFoot(player)
	then
		return false
	end
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return humanoid ~= nil
		and humanoid.Health > 0
		and root ~= nil
		and root:IsA("BasePart")
		and (root.Position - record.model:GetPivot().Position).Magnitude <= 40
end

function TurretService:TryRepair(turretId: string, player: Player, economyService: any): boolean
	local model = self._ids[turretId]
	local record = model and self._records[model]
	if
		not record
		or model:GetAttribute(TurretContract.Attribute.OwnerTeam) ~= PlayerRole.Human
		or not self:_canWorkOn(record, player)
		or not isCalm(record)
	then
		return false
	end
	local cost = repairCost(record)
	if not cost or not economyService:TrySpend(player, cost) then
		return false
	end
	record.health = record.maxHealth
	setAttributeIfChanged(record.model, TurretContract.Attribute.Health, record.health)
	self:_syncPrompts(record)
	self._roundService:RecordFeat(player, "Mended")
	return true
end

-- Whether there is no room for one more gun of this commander's in that city.
function TurretService:_hasEnough(userId: number, position: Vector3): boolean
	return TurretPlacementRules.FullProblem(userId, position) ~= nil
end

-- Its commander wants it somewhere else. The less is left of it, the less it is worth.
function TurretService:TryTakeDown(turretId: string, player: Player, economyService: any): boolean
	local model = self._ids[turretId]
	local record = model and self._records[model]
	local character = player.Character
	if
		not record
		or not character
		or record.health <= 0
		or record.pilot
		or not TurretPlacementRules.CanTakeDown(player, model, character:GetPivot().Position)
	then
		return false
	end
	local refund = EconomyContract.GetTakeDownRefund(
		record.profile.Id,
		record.tier,
		record.health / record.maxHealth
	)
	model:Destroy()
	-- What it gives back is part of what it cost, and no reward that a round doubles.
	economyService:AwardPoints(player, (refund or 0) / RoundTwist.PointTimes())
	return true
end

-- A wreck back on its feet, as good as new but no better than that.
function TurretService:_rebuild(record: TurretRecord, ownerUserId: number)
	local model = record.model
	standUp(record)
	setTier(record, 1)
	record.stunnedUntil = 0
	record.maxHealth = Config.Turrets.MaximumHealth
	record.health = record.maxHealth
	record.ownerUserId = ownerUserId
	setAttributeIfChanged(model, TurretContract.Attribute.StunnedUntil, 0)
	setAttributeIfChanged(model, TurretContract.Attribute.OwnerUserId, ownerUserId)
	setAttributeIfChanged(model, TurretContract.Attribute.MaxHealth, record.maxHealth)
	setAttributeIfChanged(model, TurretContract.Attribute.Health, record.health)
	self:_setCaptureState(record, PlayerRole.Human, TurretContract.State.Owned, PlayerRole.Human, 1)
	self:_syncTierVisuals(record)
end

-- It belongs to whoever paid for it.
function TurretService:TryRebuild(turretId: string, player: Player, economyService: any): boolean
	local model = self._ids[turretId]
	local record = model and self._records[model]
	if not record or not self:_canWorkOn(record, player) or not canRebuild(record) then
		return false
	end
	if record.isRuntimePlaced and self:_hasEnough(player.UserId, model:GetPivot().Position) then
		return false
	end
	local cost = EconomyContract.GetRebuildCost(record.profile.Id)
	if not cost or not economyService:TrySpend(player, cost) then
		return false
	end
	self:_rebuild(record, player.UserId)
	self._roundService:RecordFeat(player, "Mended")
	return true
end

-- The city's own crews see to one gun: the wreck of one that was somebody's, or else the one
-- that is worst off. The same rules hold for them as for a commander with points: not while
-- it is being hit, and not under the kaiju's nose (canRebuild). Says what they did.
function TurretService:CrewWork(cityId: string, share: number): ("Rebuilt" | "Mended")?
	local wreck: TurretRecord?, worst: TurretRecord?, least = nil, nil, 1
	for model, record in self._records do
		local city = WorldPlan.CityAt(model:GetPivot().Position)
		if not city or city.cityId ~= cityId then
			continue
		elseif record.health <= 0 then
			local isTheirs = record.ownerUserId ~= 0
				or model:GetAttribute(TurretContract.Attribute.GuardsStation) == true
			if
				not wreck
				and isTheirs
				and canRebuild(record)
				and not (
					record.isRuntimePlaced
					and self:_hasEnough(record.ownerUserId, model:GetPivot().Position)
				)
			then
				wreck = record
			end
		elseif
			model:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human
			and isCalm(record)
			and record.health / record.maxHealth < least
		then
			worst, least = record, record.health / record.maxHealth
		end
	end
	if wreck then
		self:_rebuild(wreck, wreck.ownerUserId)
		return "Rebuilt"
	elseif worst then
		worst.health = math.min(worst.maxHealth, worst.health + worst.maxHealth * share)
		setAttributeIfChanged(worst.model, TurretContract.Attribute.Health, worst.health)
		self:_syncPrompts(worst)
		return "Mended"
	end
	return nil
end

-- The guns of a city that lie in ruins at this moment, for RaiseWreck.
function TurretService:WrecksOf(cityId: string): { Model }
	local wrecks = {} :: { Model }
	for model, record in self._records do
		if record.health <= 0 and not record.footingGone then
			local city = WorldPlan.CityAt(model:GetPivot().Position)
			if city and city.cityId == cityId then
				table.insert(wrecks, model)
			end
		end
	end
	return wrecks
end

-- One of them up again for nothing, whoever it belonged to. False while the kaiju is too near.
function TurretService:RaiseWreck(model: Model, isComputers: boolean): boolean
	local record = self._records[model]
	if
		not record
		or not canRebuild(record)
		or (
			record.isRuntimePlaced
			and self:_hasEnough(record.ownerUserId, model:GetPivot().Position)
		)
	then
		return false
	end
	self:_rebuild(record, record.ownerUserId)
	if isComputers then
		self:_raiseTo(record, AI_CITY_TIER)
	end
	return true
end

-- One gun of a city gets better: the poorest that still stands. Of those that came with it, or
-- with `any` whatever is there. Says whether there was one.
function TurretService:GrowCity(cityId: string, any: boolean?): boolean
	local function isThere(model: Model): boolean
		local city = if any then WorldPlan.CityAt(model:GetPivot().Position) else nil
		return if any
			then city ~= nil and city.cityId == cityId
			else model:GetAttribute("HomeCityId") == cityId
	end
	local poorest: TurretRecord? = nil
	for model, record in self._records do
		if
			record.health > 0
			and record.tier < EconomyContract.MaxTurretTier
			and (not poorest or record.tier < poorest.tier)
			and model:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human
			and isThere(model)
		then
			poorest = record
		end
	end
	if poorest then
		self:_raiseTo(poorest, poorest.tier + 1)
	end
	return poorest ~= nil
end

function TurretService:TryUpgrade(turretId: string, player: Player, economyService: any): boolean
	local model = self._ids[turretId]
	local record = model and self._records[model]
	if
		not record
		or record.health <= 0
		or model:GetAttribute(TurretContract.Attribute.OwnerTeam) ~= PlayerRole.Human
		or not self:_canWorkOn(record, player)
		-- Mended first: more armour is no way round that while it is being hit.
		or repairCost(record) ~= nil
	then
		return false
	end
	local nextTier = record.tier + 1
	if nextTier > EconomyContract.MaxTurretTier then
		return false
	end
	-- Host-safe rule: guests cannot override a host's Tier-3 choice.
	if nextTier == 3 and record.ownerUserId ~= 0 and record.ownerUserId ~= player.UserId then
		return false
	end
	local cost = EconomyContract.GetUpgradeCost(record.profile.Id, nextTier)
	if not cost or not economyService:TrySpend(player, cost) then
		return false
	end
	if record.ownerUserId == 0 then
		record.ownerUserId = player.UserId
		setAttributeIfChanged(record.model, TurretContract.Attribute.OwnerUserId, player.UserId)
	end
	self:_raiseTo(record, nextTier)
	self._roundService:RecordFeat(player, "Mended")
	return true
end

function TurretService:_raiseTo(record: TurretRecord, tier: number)
	local previousMax = record.maxHealth
	local stats = EconomyContract.TurretTiers[tier] or EconomyContract.TurretTiers[1]
	setTier(record, tier)
	record.maxHealth = math.round(Config.Turrets.MaximumHealth * stats.healthMultiplier)
	record.health = math.min(record.maxHealth, record.health + (record.maxHealth - previousMax))
	setAttributeIfChanged(record.model, TurretContract.Attribute.MaxHealth, record.maxHealth)
	setAttributeIfChanged(record.model, TurretContract.Attribute.Health, record.health)
	self:_syncTierVisuals(record)
end

function TurretService:HandleStructureCollapsed(structureId: string)
	if structureId == "" then
		return
	end
	local toDestroy = {} :: { string }
	local fallen = {} :: { Model }
	for _, record in self._records do
		if record.supportStructureId == structureId then
			record.footingGone = true
			if record.health <= 0 and record.isRuntimePlaced then
				table.insert(fallen, record.model)
			end
		end
		if record.health > 0 and record.supportStructureId == structureId then
			local id = record.model:GetAttribute(TurretContract.Attribute.Id)
			if type(id) == "string" then
				table.insert(toDestroy, id)
			end
		end
	end
	for _, id in toDestroy do
		self:Damage(id, math.huge)
	end
	for _, model in fallen do
		model:Destroy()
	end
end

function TurretService:_unregister(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local record = self._records[instance]
	if not record then
		return
	end
	self:_clearTarget(record)
	self:_releasePilot(record, false)
	if record.upgradeConnection then
		record.upgradeConnection:Disconnect()
		record.upgradeConnection = nil
	end
	if record.upgradePrompt then
		record.upgradePrompt:Destroy()
		record.upgradePrompt = nil
	end
	if record.pilotPromptConnection then
		record.pilotPromptConnection:Disconnect()
		record.pilotPromptConnection = nil
	end
	if record.pilotPrompt then
		record.pilotPrompt:Destroy()
		record.pilotPrompt = nil
	end
	local turretId = instance:GetAttribute(TurretContract.Attribute.Id)
	if type(turretId) == "string" then
		self._ids[turretId] = nil
	end
	self._records[instance] = nil
	for projectileId, projectile in self._projectiles do
		if projectile.sourceModel == instance then
			self._projectiles[projectileId] = nil
			self._effectRemote:FireAllClients({ phase = "Expire", projectileId = projectileId })
		end
	end
end

function TurretService:_updateCapture(record: TurretRecord, roster: { RosterEntry }, dt: number)
	if record.health <= 0 then
		return
	end
	local model = record.model
	local radius = readNumber(model, TurretContract.Attribute.CaptureRadius, 1)
	local captureSeconds = readNumber(model, TurretContract.Attribute.CaptureSeconds, 0.1)
	if not radius or not captureSeconds then
		return
	end

	local centre = if record.captureZone
		then record.captureZone.Position
		else model:GetPivot().Position
	-- A city's guns are for its own commander, as its factory is. Otherwise guns in
	-- cities that are not even in play are free points.
	local homeCity = model:GetAttribute("HomeCityId")
	local capturing = {} :: { Player }
	for _, entry in roster do
		local offset = entry.rootPart.Position - centre
		if
			entry.role == PlayerRole.Human
			and Vector2.new(offset.X, offset.Z).Magnitude <= radius
			and math.abs(offset.Y) <= Config.Turrets.MaximumCaptureVerticalDistance
			and (
				type(homeCity) ~= "string"
				or homeCity == ""
				or entry.player:GetAttribute("AssignedCityId") == homeCity
			)
		then
			table.insert(capturing, entry.player)
		end
	end
	local humanPresent = #capturing > 0

	local ownerTeam = model:GetAttribute(TurretContract.Attribute.OwnerTeam)
	if not TurretContract.IsTeam(ownerTeam) then
		ownerTeam = TurretContract.NeutralTeam
	end
	local activeTeam = if humanPresent then PlayerRole.Human else nil
	if not activeTeam then
		self:_setCaptureState(
			record,
			ownerTeam,
			if ownerTeam == TurretContract.NeutralTeam
				then TurretContract.State.Neutral
				else TurretContract.State.Owned,
			ownerTeam,
			if ownerTeam == TurretContract.NeutralTeam then 0 else 1
		)
		return
	end
	if activeTeam == ownerTeam then
		self:_setCaptureState(record, ownerTeam, TurretContract.State.Owned, ownerTeam, 1)
		return
	end

	if record.captureTeam ~= activeTeam then
		record.captureTeam = activeTeam
		record.captureProgress = 0
	end
	local progress = math.min(1, record.captureProgress + dt / captureSeconds)
	if progress >= 1 then
		self:_setCaptureState(record, activeTeam, TurretContract.State.Owned, activeTeam, 1)
		self:_syncTierVisuals(record)
		if self._onTurretCaptured then
			local turretId = record.model:GetAttribute(TurretContract.Attribute.Id)
			for _, captor in capturing do
				if record.ownerUserId == 0 then
					record.ownerUserId = captor.UserId
					setAttributeIfChanged(
						record.model,
						TurretContract.Attribute.OwnerUserId,
						record.ownerUserId
					)
				end
				self._onTurretCaptured(captor, if type(turretId) == "string" then turretId else "")
			end
		end
	else
		self:_setCaptureState(
			record,
			ownerTeam,
			TurretContract.State.Capturing,
			activeTeam,
			progress
		)
	end
end

function TurretService:_hasLineOfSight(record: TurretRecord, entry: TargetEntry): (boolean, Vector3)
	local targetPosition = entry.rootPart.Position
	local origin = record.muzzle.Position
	local raycastParams = record.sight
	local function sees(from: Vector3): boolean
		local result = workspace:Raycast(from, targetPosition - from, raycastParams)
		return result == nil or result.Instance:IsDescendantOf(entry.character)
	end
	if sees(origin) then
		return true, targetPosition
	end
	-- What a silo fires goes over the roofs, so it only has to see from up there.
	local lookout = Vector3.new(0, MissileFlight.Vertical.Climb, 0)
	local overRoofs = record.profile.Upright == true
		and workspace:Raycast(origin, lookout, raycastParams) == nil
		and sees(origin + lookout)
	return overRoofs, targetPosition
end

local function targetHealthOf(entry: TargetEntry): (number, number)
	if entry.humanoid then
		return entry.humanoid.Health, entry.humanoid.MaxHealth
	end
	local enemyHp = entry.character:GetAttribute(EnemyContract.Attribute.Health)
	local enemyMax = entry.character:GetAttribute(EnemyContract.Attribute.MaxHealth)
	if type(enemyHp) == "number" then
		return enemyHp, if type(enemyMax) == "number" then enemyMax else enemyHp
	end
	local vehicleHp = entry.character:GetAttribute(VehicleContract.Attribute.Health)
	local vehicleMax = entry.character:GetAttribute(VehicleContract.Attribute.MaxHealth)
	if type(vehicleHp) == "number" then
		return vehicleHp, if type(vehicleMax) == "number" then vehicleMax else vehicleHp
	end
	return 0, 0
end

local function nearestCoreDistance(position: Vector3): number?
	local plan = WorldPlan.Get()
	local nearest = math.huge
	for _, city in plan.cities do
		local dx = position.X - city.corePosition.X
		local dz = position.Z - city.corePosition.Z
		local d = math.sqrt(dx * dx + dz * dz)
		if d < nearest then
			nearest = d
		end
	end
	return if nearest < math.huge then nearest else nil
end

function TurretService:_computeAimPoint(
	record: TurretRecord,
	entry: TargetEntry,
	rawPosition: Vector3,
	validateObstruction: boolean
): Vector3
	if record.profile.AttackKind ~= "Projectile" or record.profile.ProjectileSpeed <= 0 then
		return rawPosition
	end
	local maxLead =
		math.min(Config.Turrets.MaxLeadSeconds, record.profile.ProjectileLifetimeSeconds * 0.85)
	local predicted = UnitTactics.PredictIntercept(
		record.muzzle.Position,
		rawPosition,
		entry.rootPart.AssemblyLinearVelocity,
		record.profile.ProjectileSpeed,
		maxLead
	)
	if validateObstruction then
		local offset = predicted - record.muzzle.Position
		if offset.Magnitude > 1 then
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { record.model, entry.character }
			params.IgnoreWater = true
			local hit = workspace:Raycast(record.muzzle.Position, offset, params)
			if hit and hit.Distance < offset.Magnitude * 0.78 then
				-- Leading straight into a corner; pull aim halfway back toward visible mass.
				return rawPosition:Lerp(predicted, 0.45)
			end
		end
	end
	return predicted
end

function TurretService:_smoothAim(record: TurretRecord, desired: Vector3): Vector3
	local previous = record.smoothedAimPosition
	if not previous then
		record.smoothedAimPosition = desired
		return desired
	end
	local blended = previous:Lerp(desired, Config.Turrets.AimLeadBlendRate)
	record.smoothedAimPosition = blended
	return blended
end

local function isTheKaiju(target: TargetEntry): boolean
	return target.team == PlayerRole.Kaiju and target.humanoid ~= nil
end

-- Whether nothing but the dark keeps this gun from the kaiju. Fliers and young it finds as ever.
function TurretService:_makesOut(record: TurretRecord, distance: number, now: number): boolean
	return RoundTwist.GunSees(
		distance,
		record.profile.Range,
		now - record.kaijuSeenAt,
		now - record.lastHitAt,
		function()
			local city = WorldPlan.CityAt(record.muzzle.Position)
			return city ~= nil and self._isAlarmed ~= nil and self._isAlarmed(city.cityId)
		end
	)
end

function TurretService:_findTarget(
	record: TurretRecord,
	ownerTeam: string,
	targets: { TargetEntry },
	incomingDamage: { [string]: number }
): (TargetEntry?, Vector3?, { UnitTactics.CombatTargetInfo })
	local byId: { [string]: TargetEntry } = {}
	local positionsById: { [string]: Vector3 } = {}
	local candidates: { UnitTactics.CombatTargetInfo } = {}
	local muzzlePos = record.muzzle.Position
	local now = os.clock()
	for _, entry in targets do
		if entry.team ~= ownerTeam then
			local distance = (entry.rootPart.Position - muzzlePos).Magnitude
			if
				distance <= record.profile.Range
				and (not isTheKaiju(entry) or self:_makesOut(record, distance, now))
			then
				local visible, targetPosition = self:_hasLineOfSight(record, entry)
				if visible then
					local hp, maxHp = targetHealthOf(entry)
					byId[entry.id] = entry
					positionsById[entry.id] = targetPosition
					table.insert(candidates, {
						id = entry.id,
						position = targetPosition,
						velocity = entry.rootPart.AssemblyLinearVelocity,
						distance = distance,
						health = hp,
						maxHealth = maxHp,
						incomingDamage = incomingDamage[entry.id] or 0,
						isKaiju = isTheKaiju(entry),
						distToCore = nearestCoreDistance(targetPosition),
						isYoung = entry.isYoung,
						flies = entry.flies,
					})
				end
			end
		end
	end
	if #candidates == 0 then
		return nil, nil, candidates
	end
	local chosenId = UnitTactics.SelectTurretTarget(
		muzzlePos,
		record.profile.Range,
		record.profile.ProjectileSpeed,
		record.targetEntityId,
		candidates,
		{
			stickinessBonus = Config.Turrets.TargetStickinessBonus,
			overkillPenalty = Config.Turrets.OverkillPenalty,
			first = record.profile.First,
		}
	)
	if not chosenId then
		return nil, nil, candidates
	end
	return byId[chosenId], positionsById[chosenId], candidates
end

-- A salvo at fliers is shared out: enough at each of them, and the others at the kaiju if
-- this gun has seen it lately. Nil when all of it goes the same way.
function TurretService:_shareOut(
	record: TurretRecord,
	inSight: { UnitTactics.CombatTargetInfo },
	incomingDamage: { [string]: number },
	now: number
): { Aim }?
	local profile = record.profile
	local places = {} :: { [string]: Vector3 }
	local fliers = {} :: { UnitTactics.CombatTargetInfo }
	local kaijuId: string? = nil
	for _, seen in inSight do
		places[seen.id] = seen.position
		if seen.flies and seen.health > (incomingDamage[seen.id] or 0) then
			table.insert(fliers, seen)
		elseif seen.isKaiju and now - record.kaijuSeenAt < Config.Turrets.KaijuMemorySeconds then
			kaijuId = seen.id
		end
	end
	if #fliers == 0 then
		return nil
	end
	table.sort(fliers, function(a, b)
		return a.distance < b.distance
	end)
	local left = {} :: { { id: string, health: number } }
	for _, flier in fliers do
		table.insert(left, {
			id = flier.id,
			health = flier.health - (incomingDamage[flier.id] or 0),
		})
	end
	local aims = {} :: { Aim }
	for _, id in
		UnitTactics.ShareSalvo(profile.Rounds, profile.KaijuDamage / profile.Rounds, left, kaijuId)
	do
		table.insert(aims, { id = id, at = places[id] })
	end
	return aims
end

function TurretService:_acquireTarget(
	record: TurretRecord,
	target: TargetEntry,
	targetPosition: Vector3,
	now: number
)
	record.targetUserId = target.userId
	record.targetEntityId = target.id
	record.targetAcquiredAt = now
	-- Its own crew needs a moment for a kaiju that has only just come into view.
	record.reactSeconds = if isTheKaiju(target)
		then PerceptionRules.GunReaction(
			(targetPosition - record.muzzle.Position).Magnitude,
			record.profile.Range,
			now - record.lastShotAt,
			now - record.lastHitAt,
			Config.Perception
		) / (if KaijuGrowth.Has(KaijuLocator.Character(), KaijuGrowth.Quiet)
			then KaijuGrowth.QuietShare
			else 1)
		else 0
	setAttributeIfChanged(record.model, TurretContract.Attribute.TargetUserId, target.userId)
	setAttributeIfChanged(
		record.model,
		TurretContract.Attribute.TargetEntityId,
		record.targetEntityId
	)
	setAttributeIfChanged(record.model, TurretContract.Attribute.AimActive, true)
	setAttributeIfChanged(record.model, TurretContract.Attribute.AimTargetPosition, targetPosition)
	setAttributeIfChanged(
		record.model,
		TurretContract.Attribute.TargetingState,
		TurretContract.TargetingState.Locking
	)
	self._effectRemote:FireAllClients({
		phase = "Lock",
		turretId = record.model:GetAttribute(TurretContract.Attribute.Id),
		effect = record.profile.Effect,
		ownerTeam = record.model:GetAttribute(TurretContract.Attribute.OwnerTeam),
		origin = record.muzzle.Position,
		targetUserId = target.userId,
		targetPosition = targetPosition,
		lockSeconds = math.max(record.profile.TargetLockSeconds, record.reactSeconds),
	})
end

function TurretService:_damageTarget(
	target: TargetEntry,
	amount: number,
	ownerUserId: number?,
	pointMultiplier: number?,
	aimed: { pilot: Player, part: Instance, position: Vector3 }?,
	byHand: boolean?,
	-- With what, if that is not a gun firing by itself, and whoever aimed it (FinishRules).
	kind: string?,
	pilot: Player?
)
	if target.humanoid then
		local finalAmount = amount
		if target.team == PlayerRole.Kaiju and self._getKaijuDamageMultiplier then
			finalAmount = amount * self._getKaijuDamageMultiplier()
		end
		if target.team == PlayerRole.Kaiju and aimed and self._weakSpotService then
			finalAmount = self._weakSpotService:Strike(
				aimed.pilot,
				aimed.part,
				target.humanoid,
				aimed.position,
				finalAmount
			)
		end
		if target.team == PlayerRole.Kaiju then
			finalAmount = LastBlow.Strike(target.humanoid, finalAmount, kind or "Guns", pilot)
		else
			target.humanoid:TakeDamage(finalAmount)
		end
		if
			target.team == PlayerRole.Kaiju
			and ownerUserId
			and ownerUserId > 0
			and self._onTurretDamagedKaiju
		then
			self._onTurretDamagedKaiju(
				ownerUserId,
				finalAmount * (pointMultiplier or 1.0),
				byHand,
				pilot ~= nil
			)
		end
	else
		self._enemyService:Damage(
			target.id,
			amount,
			if ownerUserId and ownerUserId > 0 then Players:GetPlayerByUserId(ownerUserId) else nil
		)
	end
end

-- From a blast to whoever it might catch. A kaiju is caught at its feet, not only
-- near its middle.
local function gapTo(entry: TargetEntry, position: Vector3): number
	local distance = (entry.rootPart.Position - position).Magnitude
	local hull = entry.character:FindFirstChild("KaijuContactHull")
	if hull and hull:IsA("BasePart") then
		return math.min(distance, (hull:GetClosestPointOnSurface(position) - position).Magnitude)
	end
	return distance
end

-- What one shot of this does to somebody.
local function damageTo(target: TargetEntry, profile: TurretProfile): number
	if target.team == PlayerRole.Human then
		return profile.HumanDamage
	elseif target.isYoung and profile.PackDamage then
		return profile.PackDamage
	elseif not target.humanoid and profile.UnitDamage then
		return profile.UnitDamage
	end
	return profile.KaijuDamage
end

-- A flak shell going off: everybody near whatever it hit gets some of it.
function TurretService:_burst(
	record: TurretRecord,
	ownerTeam: string,
	position: Vector3,
	struck: Instance,
	ownerUserId: number,
	pilot: Player?
)
	local radius = record.profile.ImpactRadius
	for _, entry in self:_getTargets(getRoster()) do
		if
			entry.team ~= ownerTeam
			and struck ~= entry.character
			and not struck:IsDescendantOf(entry.character)
		then
			local distance = gapTo(entry, position)
			if distance <= radius then
				self:_damageTarget(
					entry,
					damageTo(entry, record.profile) * BURST_SHARE,
					ownerUserId,
					nil,
					nil,
					nil,
					if pilot then "Gun" else nil,
					pilot
				)
			end
		end
	end
end

function TurretService:_resolveHitscan(
	record: TurretRecord,
	ownerTeam: PlayerRole.Value,
	target: TargetEntry,
	targetPosition: Vector3
)
	self:_damageTarget(target, damageTo(target, record.profile), record.ownerUserId)
	if record.profile.ImpactRadius > 0 then
		self:_burst(record, ownerTeam, targetPosition, target.character, record.ownerUserId)
	end
	self._effectRemote:FireAllClients({
		phase = "Hitscan",
		turretId = record.model:GetAttribute(TurretContract.Attribute.Id),
		effect = record.profile.Effect,
		ownerTeam = ownerTeam,
		origin = record.muzzle.Position,
		target = targetPosition,
		sequence = record.shotSequence,
	})
end

function TurretService:_launchProjectile(
	record: TurretRecord,
	ownerTeam: PlayerRole.Value,
	targetPosition: Vector3,
	now: number,
	pilot: Player?,
	pointMultiplier: number?,
	targetEntityId: string?,
	expectedDamage: number?,
	aims: { Aim }?
): boolean
	if self:GetActiveProjectileCount() >= Config.Turrets.MaximumActiveProjectiles then
		warn("[TurretService] Projectile cap reached; launch skipped")
		return false
	end
	local origin = record.muzzle.Position
	local offset = targetPosition - origin
	if offset.Magnitude < 0.1 then
		return false
	end
	local turretId = record.model:GetAttribute(TurretContract.Attribute.Id) :: string
	local projectileId = `{turretId}:{record.shotSequence}`
	local profile = record.profile
	local ownerUserId = if pilot then pilot.UserId else record.ownerUserId
	local expected = expectedDamage or profile.KaijuDamage
	local shape = GunShape.Get(profile.Id, record.tier)
	if profile.Effect == "Rocket" then
		local sequence = record.shotSequence
		local vertical = MissileFlight.Vertical
		local room = if profile.Upright then skyOver(record) else 0
		local upward = room >= vertical.LeastRoom
		local count = profile.Rounds
		for index = 1, count do
			local aim = if aims then aims[index] else nil
			local function launch()
				if record.health <= 0 or self._roundService:GetPhase() ~= "Active" then
					return
				end
				self:LaunchMissile({
					id = `{projectileId}:{index}`,
					source = record.model,
					-- Each out of a cell of its own, where there are cells.
					origin = if upward and shape
						then record.muzzle.CFrame:PointToWorldSpace(
							shape.tips[((sequence - 1) * count + index - 1) % #shape.tips + 1]
						)
						else origin,
					-- A gun with somebody at it fires where they are looking. One left
					-- to itself lobs them.
					direction = if upward
						then MissileFlight.UpwardDirection(index / count)
						else MissileFlight.LaunchDirection(
							offset,
							if index % 2 == 1 then -1 else 1,
							if pilot then 0.05 else 0.34
						),
					goal = if pilot
						then record.pilotAimPoint or targetPosition
						elseif aim then aim.at
						else targetPosition,
					follow = if pilot
						then function(): Vector3?
							return if record.pilot == pilot then record.pilotAimPoint else nil
						end
						else nil,
					profile = profile,
					ownerTeam = ownerTeam,
					ownerUserId = ownerUserId,
					pilot = pilot,
					pointMultiplier = pointMultiplier,
					damageMultiplier = 1 / count,
					targetEntityId = if aim then aim.id else targetEntityId,
					expectedDamage = expected / count,
					turretId = turretId,
					sequence = sequence,
					climb = if upward
						then {
							top = origin.Y + math.min(room, vertical.Climb),
							over = false,
							sky = vertical.Cross * room / vertical.Climb,
							scatter = MissileFlight.Scatter(index / count),
						}
						else nil,
				})
			end
			if index == 1 then
				launch()
			else
				task.delay(SALVO_GAP_SECONDS * (index - 1), launch)
			end
		end
		return true
	end
	local velocity = ShellArc.Launch(origin, targetPosition, profile.ProjectileSpeed)
	-- It starts at the end of the barrel, unless something is in the way of that.
	local tip = if shape then shape.tips[1].Magnitude else 0
	local out = tip / math.max(velocity.Magnitude, 1)
	local mouth = ShellArc.At(origin, velocity, out)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { record.model }
	if not workspace:Raycast(origin, mouth - origin, params) then
		origin = mouth
		velocity += ShellArc.Gravity * out
	end
	self._projectiles[projectileId] = {
		id = projectileId,
		sourceModel = record.model,
		ownerTeam = ownerTeam,
		ownerUserId = ownerUserId,
		pilot = pilot,
		pointMultiplier = pointMultiplier or 1.0,
		damageMultiplier = 1,
		radius = profile.ImpactRadius,
		profile = profile,
		targetEntityId = targetEntityId,
		expectedDamage = expected,
		position = origin,
		velocity = velocity,
		expiresAt = now + profile.ProjectileLifetimeSeconds,
		missile = nil,
	}
	self._effectRemote:FireAllClients({
		phase = "Launch",
		projectileId = projectileId,
		turretId = turretId,
		effect = profile.Effect,
		ownerTeam = ownerTeam,
		origin = origin,
		velocity = velocity,
		lifetime = profile.ProjectileLifetimeSeconds,
		sequence = record.shotSequence,
	})
	return true
end

function TurretService:LaunchMissile(order: MissileOrder): boolean
	if self:GetActiveProjectileCount() >= Config.Turrets.MaximumActiveProjectiles then
		return false
	end
	local now = os.clock()
	local velocity = order.direction
		* (
			order.speed
			or if order.climb then MissileFlight.Vertical.PopSpeed else MissileFlight.LaunchSpeed
		)
	local life = if order.climb
		then MissileFlight.Vertical.LifeSeconds
		else MissileFlight.LifeSeconds
	self._projectiles[order.id] = {
		id = order.id,
		sourceModel = order.source,
		ownerTeam = order.ownerTeam,
		ownerUserId = order.ownerUserId,
		pilot = order.pilot,
		pointMultiplier = order.pointMultiplier or 1.0,
		damageMultiplier = order.damageMultiplier or 1.0,
		radius = order.profile.ImpactRadius,
		profile = order.profile,
		targetEntityId = order.targetEntityId,
		expectedDamage = order.expectedDamage or 0,
		position = order.origin,
		velocity = velocity,
		expiresAt = now + life,
		missile = {
			launchedAt = now,
			goal = order.goal,
			follow = order.follow,
			climb = order.climb,
			topSpeed = order.topSpeed,
		},
	}
	self._effectRemote:FireAllClients({
		phase = "Launch",
		projectileId = order.id,
		turretId = order.turretId,
		effect = "Rocket",
		cold = order.climb ~= nil,
		ownerTeam = order.ownerTeam,
		origin = order.origin,
		velocity = velocity,
		lifetime = life,
		sequence = order.sequence or 0,
	})
	return true
end

-- A commander's own launcher, fired from the shoulder and steered by their sights.
function TurretService:LaunchHandRocket(
	player: Player,
	character: Model,
	origin: Vector3,
	direction: Vector3,
	weapon: WeaponContract.Weapon
)
	self._nextHandRocket += 1
	self._handSights[player] = nil
	self:LaunchMissile({
		id = `hand:{player.UserId}:{self._nextHandRocket}`,
		source = character,
		origin = origin + direction * 3 + Vector3.yAxis,
		direction = direction,
		goal = origin + direction * weapon.range,
		follow = function(): Vector3?
			return if player.Character == character then self._handSights[player] else nil
		end,
		profile = HAND_ROCKET,
		ownerTeam = PlayerRole.Human,
		ownerUserId = player.UserId,
		pilot = player,
	})
end

function TurretService:GuideHandRockets(player: Player, aimPoint: any)
	local character = player.Character
	if
		not character
		or not MathValidation.IsFiniteVector3(aimPoint)
		or (aimPoint - character:GetPivot().Position).Magnitude
			> Config.Combat.AimQueryRange * 1.5
	then
		return
	end
	self._handSights[player] = aimPoint
end

-- Knocks every missile near a point out of the air. Returns how many.
function TurretService:SwatMissiles(center: Vector3, radius: number): number
	local swatted = {} :: { ProjectileRecord }
	for _, projectile in self._projectiles do
		if projectile.missile and (projectile.position - center).Magnitude <= radius then
			table.insert(swatted, projectile)
		end
	end
	for _, projectile in swatted do
		self:_finishProjectile(projectile, "Fizzle", projectile.position, nil)
	end
	if #swatted > 0 and self._onMissilesSwatted then
		self._onMissilesSwatted(#swatted)
	end
	return #swatted
end

-- A gun that has been stunned neither turns nor fires, whoever is at it.
function TurretService:Stun(turretId: string, seconds: number)
	local model = self._ids[turretId]
	local record = model and self._records[model]
	if not record or record.health <= 0 then
		return
	end
	record.stunnedUntil = math.max(record.stunnedUntil, os.clock() + seconds)
	self:_clearTarget(record)
	setAttributeIfChanged(
		record.model,
		TurretContract.Attribute.StunnedUntil,
		workspace:GetServerTimeNow() + record.stunnedUntil - os.clock()
	)
end

function TurretService:_tryFire(
	record: TurretRecord,
	targets: { TargetEntry },
	incomingDamage: { [string]: number },
	places: { Vector3 },
	now: number
)
	if record.pilot and not self:_isPilotValid(record) then
		self:_releasePilot(record, false)
	end
	if record.health <= 0 then
		self:_clearTarget(record)
		if record.pilot then
			self:_releasePilot(record, true)
		end
		return
	end
	local model = record.model
	local ownerTeam = model:GetAttribute(TurretContract.Attribute.OwnerTeam)
	local state = model:GetAttribute(TurretContract.Attribute.CaptureState)
	if
		(ownerTeam ~= PlayerRole.Human and ownerTeam ~= PlayerRole.Kaiju)
		or state ~= TurretContract.State.Owned
	then
		self:_clearTarget(record)
		if record.pilot then
			self:_releasePilot(record, false)
		end
		return
	end
	if record.pilot or now < record.stunnedUntil then
		return
	end
	local target, targetPosition, inSight =
		self:_findTarget(record, ownerTeam, targets, incomingDamage)
	if not target or not targetPosition then
		-- Owned idle guns sweep the horizon smoothly and return to rest, never snapping.
		self:_clearTarget(record, true)
		-- Nobody is near enough to see it look about, on this map or another.
		if not isWatched(record.muzzle.Position, places) then
			return
		end
		local idleActive, idleTarget = UnitTactics.ComputeTurretIdleAim(
			record.muzzle.Position,
			record.restDirection,
			record.seed,
			now,
			-- It looks where it last saw the kaiju itself, for a while.
			if now - record.kaijuSeenAt < Config.Turrets.KaijuMemorySeconds
				then record.kaijuPlace
				else nil,
			{
				scanIntervalSeconds = Config.Turrets.IdleScanIntervalSeconds,
				scanAngleDegrees = Config.Turrets.IdleScanAngleDegrees,
				restFraction = Config.Turrets.IdleRestFraction,
			}
		)
		if idleActive then
			local smoothIdle = self:_smoothAim(record, idleTarget)
			setAttributeIfChanged(model, TurretContract.Attribute.AimActive, true)
			setAttributeIfChanged(model, TurretContract.Attribute.AimTargetPosition, smoothIdle)
		else
			record.smoothedAimPosition = nil
			setAttributeIfChanged(model, TurretContract.Attribute.AimActive, false)
		end
		return
	end
	if isTheKaiju(target) then
		record.kaijuPlace = targetPosition
		record.kaijuSeenAt = now
	end
	local desiredAim = self:_computeAimPoint(record, target, targetPosition, false)
	local smoothedAim = self:_smoothAim(record, desiredAim)
	if target.id ~= record.targetEntityId then
		self:_acquireTarget(record, target, smoothedAim, now)
		return
	end
	setAttributeIfChanged(record.model, TurretContract.Attribute.AimActive, true)
	setAttributeIfChanged(record.model, TurretContract.Attribute.AimTargetPosition, smoothedAim)
	-- Barrels that are already turning go straight from one target to the next.
	local isReady = makeReady(record, now)
	if
		if record.profile.Effect == "Minigun"
			then not isReady
			else now - record.targetAcquiredAt < record.profile.TargetLockSeconds
	then
		return
	elseif now - record.targetAcquiredAt < record.reactSeconds then
		return
	end
	setAttributeIfChanged(
		model,
		TurretContract.Attribute.TargetingState,
		TurretContract.TargetingState.Tracking
	)
	-- Hold slow shells if in-flight shots are already lethal to a non-kaiju target.
	local hp = targetHealthOf(target)
	if
		record.profile.AttackKind == "Projectile"
		and (target.team ~= PlayerRole.Kaiju or not target.humanoid)
		and hp > 0
		and (incomingDamage[target.id] or 0) >= hp
	then
		return
	end

	local perkCadence = if self._getCadenceMultiplier then self._getCadenceMultiplier() else 1.0
	if not takeShot(record, perkCadence, now) then
		return
	end

	record.shotSequence += 1
	local fired = true
	if record.profile.AttackKind == "Hitscan" then
		self:_resolveHitscan(record, ownerTeam, target, targetPosition)
	else
		local leadPoint = self:_computeAimPoint(record, target, targetPosition, true)
		local expectedDamage = damageTo(target, record.profile)
		local aims = if target.flies and record.profile.Effect == "Rocket"
			then self:_shareOut(record, inSight, incomingDamage, now)
			else nil
		fired = self:_launchProjectile(
			record,
			ownerTeam,
			leadPoint,
			now,
			nil,
			nil,
			target.id,
			expectedDamage,
			aims
		)
		if fired and aims then
			for _, aim in aims do
				incomingDamage[aim.id] = (incomingDamage[aim.id] or 0) + expectedDamage / #aims
			end
		elseif fired then
			incomingDamage[target.id] = (incomingDamage[target.id] or 0) + expectedDamage
		end
	end
	if fired then
		setAttributeIfChanged(model, TurretContract.Attribute.ShotSequence, record.shotSequence)
	else
		record.shotSequence -= 1
	end
end

function TurretService:_splashHasLineOfSight(
	projectile: ProjectileRecord,
	entry: TargetEntry,
	position: Vector3
): boolean
	local offset = entry.rootPart.Position - position
	if offset.Magnitude < 0.1 then
		return true
	end
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { projectile.sourceModel }
	raycastParams.IgnoreWater = false
	local origin = position + offset.Unit * 0.25
	local result = workspace:Raycast(origin, entry.rootPart.Position - origin, raycastParams)
	return result == nil or result.Instance:IsDescendantOf(entry.character)
end

-- What it goes down as if it finishes the kaiju. A missile from a gunship is not one of the
-- city's guns, whoever is flying it.
local function blowKind(projectile: ProjectileRecord): string?
	if projectile.profile == HAND_ROCKET then
		return "Shot"
	elseif CollectionService:HasTag(projectile.sourceModel, VehicleContract.Tag) then
		return if projectile.pilot then "Drive" else "Units"
	end
	return if projectile.pilot then "Gun" else nil
end

function TurretService:_applyProjectileDamage(
	projectile: ProjectileRecord,
	position: Vector3,
	directHit: Instance?
)
	local targets = self:_getTargets(getRoster())
	for _, entry in targets do
		if entry.team ~= projectile.ownerTeam then
			local direct = directHit ~= nil and directHit:IsDescendantOf(entry.character)
			local distance = gapTo(entry, position)
			if
				(direct or distance <= projectile.radius)
				and (direct or self:_splashHasLineOfSight(projectile, entry, position))
			then
				local baseDamage = damageTo(entry, projectile.profile)
				local scale = if direct or projectile.radius <= 0
					then 1
					else math.max(0.35, 1 - 0.65 * distance / projectile.radius)
				self:_damageTarget(
					entry,
					baseDamage * scale * projectile.damageMultiplier,
					projectile.ownerUserId,
					projectile.pointMultiplier,
					if direct
							and projectile.pilot
							and directHit
						then { pilot = projectile.pilot, part = directHit, position = position }
						else nil,
					projectile.profile == HAND_ROCKET,
					blowKind(projectile),
					projectile.pilot
				)
			end
		end
	end
end

function TurretService:_finishProjectile(
	projectile: ProjectileRecord,
	phase: string,
	position: Vector3,
	directHit: Instance?
)
	self._projectiles[projectile.id] = nil
	if phase == "Impact" then
		self:_applyProjectileDamage(projectile, position, directHit)
	end
	self._effectRemote:FireAllClients({
		phase = phase,
		projectileId = projectile.id,
		effect = projectile.profile.Effect,
		ownerTeam = projectile.ownerTeam,
		position = position,
		radius = projectile.radius,
	})
end

-- Turns a missile for this step. Returns the target it is chasing, if it has one.
function TurretService:_steerMissile(
	projectile: ProjectileRecord,
	missile: Missile,
	targetsById: { [string]: TargetEntry },
	dt: number,
	now: number
): TargetEntry?
	local target = nil :: TargetEntry?
	if missile.follow then
		missile.goal = missile.follow() or missile.goal
	elseif projectile.targetEntityId then
		target = targetsById[projectile.targetEntityId]
		if target then
			-- Ahead of it, not at it, or it always arrives behind.
			local distance = (target.rootPart.Position - projectile.position).Magnitude
			missile.goal = target.rootPart.Position
				+ target.rootPart.AssemblyLinearVelocity
					* math.min(distance / MissileFlight.TopSpeed, 0.9)
		end
	end
	local goal = missile.goal
	local climb = missile.climb
	if climb and goal then
		goal += climb.scatter
		if not climb.over and projectile.position.Y >= climb.top then
			climb.over = true
		end
		goal = if climb.over
			then MissileFlight.Overhead(projectile.position, goal, climb.sky)
			else projectile.position + projectile.velocity
	end
	local vertical = MissileFlight.Vertical
	if climb and now - missile.launchedAt < vertical.PopSeconds then
		projectile.velocity = MissileFlight.Coast(projectile.velocity, dt)
		return target
	end
	projectile.velocity = MissileFlight.Steer(
		projectile.position,
		projectile.velocity,
		now - missile.launchedAt,
		goal,
		dt,
		if climb then vertical.TurnDegreesPerSecond else nil,
		if climb then vertical.Acceleration else nil,
		missile.topSpeed
	)
	return target
end

function TurretService:_stepProjectiles(dt: number, now: number)
	local targetsById = {} :: { [string]: TargetEntry }
	for _, projectile in self._projectiles do
		if projectile.missile then
			for _, entry in self:_getTargets(getRoster()) do
				targetsById[entry.id] = entry
			end
			break
		end
	end
	-- Finishing one takes it off the list, so walk a copy.
	for _, projectile in table.clone(self._projectiles) do
		local missile = projectile.missile
		if now >= projectile.expiresAt then
			self:_finishProjectile(
				projectile,
				if missile then "Fizzle" else "Expire",
				projectile.position,
				nil
			)
			continue
		end
		local target = if missile
			then self:_steerMissile(projectile, missile, targetsById, dt, now)
			else nil
		local displacement = projectile.velocity * dt
		if not missile then
			displacement += ShellArc.Gravity * (dt * dt / 2)
			projectile.velocity += ShellArc.Gravity * dt
		end
		local raycastParams = RaycastParams.new()
		raycastParams.FilterType = Enum.RaycastFilterType.Exclude
		raycastParams.FilterDescendantsInstances = { projectile.sourceModel }
		raycastParams.IgnoreWater = false
		local from = projectile.position
		local to = from + displacement
		local goal = if missile then missile.goal else nil
		if goal and missile and missile.climb then
			goal += missile.climb.scatter
		end
		local reachesGoal = false
		if goal and missile and not target then
			local gap = MissileFlight.Closest(from, to, goal)
			if gap <= 5 then
				-- It is where the sights are. Go the last few studs in one step, so it
				-- hits what they are on rather than going off just short of it.
				reachesGoal = true
				local last = goal - from
				displacement = if last.Magnitude > 0.1
					then last.Unit * (last.Magnitude + 7)
					else displacement
			end
		end
		local result = workspace:Raycast(from, displacement, raycastParams)
		if result then
			self:_finishProjectile(projectile, "Impact", result.Position, result.Instance)
		elseif reachesGoal and goal then
			self:_finishProjectile(projectile, "Impact", goal, nil)
		elseif target and not target.humanoid then
			local gap, along = MissileFlight.Closest(from, to, target.rootPart.Position)
			if gap <= MissileFlight.FuseRadius then
				self:_finishProjectile(projectile, "Impact", from:Lerp(to, along), nil)
			else
				projectile.position = to
			end
		else
			projectile.position = to
		end
	end
	self:_sendSteering(dt)
end

-- Where every missile is and which way it is going, for the clients that draw them.
function TurretService:_sendSteering(dt: number)
	self._steerAccumulator += dt
	if self._steerAccumulator < MissileFlight.SteerIntervalSeconds then
		return
	end
	self._steerAccumulator = 0
	local missiles = {}
	for id, projectile in self._projectiles do
		if projectile.missile then
			table.insert(missiles, {
				id = id,
				position = projectile.position,
				velocity = projectile.velocity,
			})
		end
	end
	if #missiles > 0 then
		self._effectRemote:FireAllClients({ phase = "Steer", missiles = missiles })
	end
end

function TurretService:_cancelAllProjectiles()
	for projectileId in self._projectiles do
		self._effectRemote:FireAllClients({ phase = "Expire", projectileId = projectileId })
	end
	table.clear(self._projectiles)
end

function TurretService:_handleRoundPhase(phase: string)
	if phase == self._lastRoundPhase then
		return
	end
	self._lastRoundPhase = phase
	if phase ~= "Active" then
		self:_cancelAllProjectiles()
		for _, record in self._records do
			self:_clearTarget(record)
			if record.pilot then
				self:_releasePilot(record, false)
			end
		end
	end
	if phase == "Countdown" then
		self:ClearRound()
	end
end

-- Every gun back to how the round found it, and the built ones gone.
function TurretService:ClearRound()
	local built = {} :: { Model }
	for model, record in self._records do
		if record.isRuntimePlaced then
			table.insert(built, model)
		else
			self:_reset(record)
		end
	end
	for _, model in built do
		model:Destroy()
	end
end

-- What a gun with nobody at it knows of the kaiju, as the units show it.
local function awarenessOf(record: TurretRecord, now: number): (PerceptionRules.State, number)
	if record.pilot or record.kaijuSeenAt ~= now then
		return "Patrol", 0
	end
	local elapsed = now - record.targetAcquiredAt
	if elapsed >= record.reactSeconds then
		return "Alert", 1
	end
	return "Curious",
		math.min(0.9, PerceptionRules.Rounded(0.2 + 0.8 * elapsed / record.reactSeconds))
end

function TurretService:_stepPerception(dt: number, now: number)
	local roster = getRoster()
	local targets = self:_getTargets(roster)
	local incomingDamage: { [string]: number } = {}
	for _, projectile in self._projectiles do
		local tid = projectile.targetEntityId
		if tid and tid ~= "" then
			incomingDamage[tid] = (incomingDamage[tid] or 0) + projectile.expectedDamage
		end
	end
	local isPlayers = KaijuLocator.Ai() == nil
	local places = onlookers()
	local alert, noticing = 0, 0
	for _, record in self._records do
		self:_updateCapture(record, roster, dt)
		self:_tryFire(record, targets, incomingDamage, places, now)
		local state, awareness = awarenessOf(record, now)
		if state == "Alert" then
			alert += 1
		else
			noticing = math.max(noticing, awareness)
		end
		-- Only a player who is the kaiju has any use for the mark.
		if isPlayers then
			setAttributeIfChanged(record.model, PerceptionRules.Attribute.Awareness, awareness)
			setAttributeIfChanged(record.model, PerceptionRules.Attribute.State, state)
		end
		-- A gun is safe to work on again some time after the last hit. Everything else that
		-- changes what is offered says so itself.
		if now >= record.promptsAt then
			record.promptsAt = now + PROMPT_SECONDS
			self:_syncPrompts(record)
		end
	end
	if self._reportWatchers then
		self._reportWatchers(alert, noticing)
	end
end

-- Told how many guns have the kaiju in their sights, and how near the next is to it.
function TurretService:SetWatcherReport(report: (alert: number, noticing: number) -> ())
	self._reportWatchers = report
end

function TurretService:Start()
	for _, instance in CollectionService:GetTagged(TurretContract.Tag) do
		self:_register(instance)
	end
	table.insert(
		self._connections,
		CollectionService:GetInstanceAddedSignal(TurretContract.Tag):Connect(function(instance)
			self:_register(instance)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._handSights[player] = nil
			self:ReleasePlayerPilot(player)
		end)
	)
	table.insert(
		self._connections,
		CollectionService:GetInstanceRemovedSignal(TurretContract.Tag):Connect(function(instance)
			self:_unregister(instance)
		end)
	)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			local now = os.clock()
			local phase = self._roundService:GetPhase()
			self:_handleRoundPhase(phase)
			if phase ~= "Active" then
				self._perceptionAccumulator = 0
				self._projectileAccumulator = 0
				return
			end

			self._perceptionAccumulator += dt
			if self._perceptionAccumulator >= Config.Turrets.SampleIntervalSeconds then
				local sampleDt = self._perceptionAccumulator
				self._perceptionAccumulator = 0
				self:_stepPerception(sampleDt, now)
			end

			if next(self._projectiles) == nil then
				self._projectileAccumulator = 0
				return
			end
			self._projectileAccumulator += dt
			local fixedDt = Config.Turrets.ProjectileSampleIntervalSeconds
			local steps = 0
			while self._projectileAccumulator >= fixedDt and steps < 4 do
				self._projectileAccumulator -= fixedDt
				self:_stepProjectiles(fixedDt, now)
				steps += 1
			end
		end)
	)
	print(`[TurretService] Registered {self:GetRegisteredCount()} capturable turrets`)
end

function TurretService:GetRegisteredCount(): number
	local count = 0
	for _ in self._records do
		count += 1
	end
	return count
end

function TurretService:GetActiveProjectileCount(): number
	local count = 0
	for _ in self._projectiles do
		count += 1
	end
	return count
end

-- Whether a city's power station or core is being hit.
function TurretService:SetAlarmProvider(isAlarmed: (cityId: string) -> boolean)
	self._isAlarmed = isAlarmed
end

function TurretService:SetKaijuYoungProvider(isKaijuYoung: () -> boolean)
	self._isKaijuYoung = isKaijuYoung
end

-- Its city is lost, and every gun in it goes with the buildings, whoever put it there: the
-- nearest to `from` first. Nobody can put one up again there, so that whoever built them starts
-- afresh in the next city.
function TurretService:FallWithCity(cityId: string, from: Vector3, delay: number, seconds: number)
	local falling = {} :: { { record: TurretRecord, distance: number } }
	for model, record in self._records do
		local position = model:GetPivot().Position
		local city = WorldPlan.CityAt(position)
		if model:GetAttribute("HomeCityId") == cityId or (city and city.cityId == cityId) then
			record.footingGone = true
			self:_syncPrompts(record)
			if record.health > 0 then
				table.insert(falling, { record = record, distance = (position - from).Magnitude })
			end
		end
	end
	table.sort(falling, function(a, b)
		return a.distance < b.distance
	end)
	for index, each in falling do
		local record = each.record
		task.delay(delay + (index - 1) / #falling * seconds, function()
			-- Unless a new round has begun, or it is gone already.
			if self._records[record.model] == record and record.footingGone then
				self:_takeHealth(record, record.health, true)
			end
		end)
	end
end

-- From the kaiju or its pack: nobody else hurts a gun.
function TurretService:Damage(turretId: string, amount: number): boolean
	local model = self._ids[turretId]
	local record = model and self._records[model]
	if not record or record.health <= 0 or amount <= 0 or amount ~= amount then
		return false
	end
	if self._isKaijuYoung and self._isKaijuYoung() then
		amount *= EconomyContract.YoungKaijuGunDamage
	end
	self:_takeHealth(record, amount, false)
	return true
end

-- `isNobodys` is when it goes down by itself.
function TurretService:_takeHealth(record: TurretRecord, amount: number, isNobodys: boolean)
	if record.health <= 0 then
		return
	end
	record.health = math.max(0, record.health - amount)
	record.lastHitAt = os.clock()
	setAttributeIfChanged(record.model, TurretContract.Attribute.Health, record.health)
	if record.health > 0 then
		return
	end

	self:_clearTarget(record)
	self:_releasePilot(record, true)
	self:_setCaptureState(
		record,
		TurretContract.NeutralTeam,
		TurretContract.State.Destroyed,
		TurretContract.NeutralTeam,
		0
	)
	self:_syncTierVisuals(record)
	if self._onTurretDestroyed then
		local turretId = record.model:GetAttribute(TurretContract.Attribute.Id)
		self._onTurretDestroyed(tostring(turretId), record.model, isNobodys)
	end
	for part in record.partStates do
		if part.Parent then
			-- Clients leave a wreck in its place, until somebody rebuilds it.
			part.CanQuery = false
			part.CanCollide = false
			part.Transparency = 1
		end
	end
	for projectileId, projectile in self._projectiles do
		if projectile.sourceModel == record.model then
			self._projectiles[projectileId] = nil
			self._effectRemote:FireAllClients({ phase = "Expire", projectileId = projectileId })
		end
	end
	if record.isRuntimePlaced then
		-- The wreck of a built gun clears away if nobody puts it up again, which
		-- frees its spot and its place in the island's limit.
		local wreckedAt = record.lastHitAt
		local stays = if record.footingGone then FALLEN_SECONDS else REPAIR.WreckSeconds
		task.delay(stays, function()
			if record.health <= 0 and record.lastHitAt == wreckedAt then
				record.model:Destroy()
			end
		end)
	end
end

-- The guns beside a power station run off it, and shoot from the first second.
function TurretService:ManStationGuards(isInPlay: (cityId: string) -> boolean)
	for model, record in self._records do
		local cityId = model:GetAttribute("HomeCityId")
		if
			model:GetAttribute(TurretContract.Attribute.GuardsStation) == true
			and type(cityId) == "string"
			and isInPlay(cityId)
		then
			self:_setCaptureState(
				record,
				PlayerRole.Human,
				TurretContract.State.Owned,
				PlayerRole.Human,
				1
			)
			self:_syncTierVisuals(record)
		end
	end
end

-- The two guns of a city's airbase go with it.
function TurretService:ManAirbaseGuns(cityId: string)
	for model, record in self._records do
		if
			record.health > 0
			and model:GetAttribute(TurretContract.Attribute.GuardsAirbase) == true
			and model:GetAttribute("HomeCityId") == cityId
		then
			self:_setCaptureState(
				record,
				PlayerRole.Human,
				TurretContract.State.Owned,
				PlayerRole.Human,
				1
			)
			self:_syncTierVisuals(record)
		end
	end
end

-- `asTheyAre` is for a city whose commander walked away from it and may be back.
function TurretService:ActivateForAiDefence(
	isDefended: (cityId: string) -> boolean,
	asTheyAre: boolean?
)
	for _, record in self._records do
		local cityId = record.model:GetAttribute("HomeCityId")
		if record.health > 0 and type(cityId) == "string" and isDefended(cityId) then
			self:_setCaptureState(
				record,
				PlayerRole.Human,
				TurretContract.State.Owned,
				PlayerRole.Human,
				1
			)
			local attribute = TurretContract.Attribute
			local isGuard = record.model:GetAttribute(attribute.GuardsStation)
				or record.model:GetAttribute(attribute.GuardsAirbase)
			if not asTheyAre and not isGuard then
				-- Nobody is there to build it more guns, so the ones it has are better.
				self:_raiseTo(record, math.max(record.tier, AI_CITY_TIER))
			end
		end
	end
end

function TurretService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:_cancelAllProjectiles()
	table.clear(self._records)
	table.clear(self._ids)
end

return TurretService
