--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local CityHelp = require(ReplicatedStorage.Shared.CityHelp)
local CombatService = require(script.Parent.CombatService)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local FactoryConsole = require(script.Parent.Parent.World.FactoryConsole)
local FactoryContract = require(ReplicatedStorage.Shared.FactoryContract)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MissileFlight = require(ReplicatedStorage.Shared.MissileFlight)
local FreeBody = require(script.Parent.Parent.World.FreeBody)
local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LastBlow = require(script.Parent.Parent.World.LastBlow)
local KaijuIntel = require(ReplicatedStorage.Shared.KaijuIntel)
local PerceptionRules = require(ReplicatedStorage.Shared.PerceptionRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RateLimiter = require(ReplicatedStorage.Shared.RateLimiter)
local RetreatRules = require(ReplicatedStorage.Shared.RetreatRules)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local RoadNavigator = require(script.Parent.Parent.World.RoadNavigator)
local SafeDescent = require(script.Parent.Parent.World.SafeDescent)
local ShellArc = require(ReplicatedStorage.Shared.ShellArc)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local UnitPilot = require(script.Parent.Parent.World.UnitPilot)
local UnitSenses = require(script.Parent.Parent.World.UnitSenses)
local UnitTactics = require(script.Parent.Parent.World.UnitTactics)
local VehicleAim = require(ReplicatedStorage.Shared.VehicleAim)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VehicleDrive = require(ReplicatedStorage.Shared.VehicleDrive)
local VehicleKit = require(script.Parent.Parent.World.VehicleKit)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)
local WorksRules = require(ReplicatedStorage.Shared.WorksRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

-- How big a shell's burst looks. Its damage is only ever a direct hit.
local SHELL_BURST_STUDS = 13
-- Nearer than this to the turret, the sights are on the tank itself.
local SIGHTS_TOO_NEAR = 24
-- A driver reaches further than the crew opens fire at, by this much.
local SIGHTS_REACH = 1.6
local HORIZONTAL = Vector3.new(1, 0, 1)
-- How far outside its city each kind of unit goes to meet the kaiju on Defend.
local TANK_DEFENCE_REACH = 380
local GUNSHIP_DEFENCE_REACH = 1000
local SCOUT_CLEARANCE = 105
-- How far round its circle a scout aims ahead of itself.
local SCOUT_ORBIT_STEP = 0.35
local GUNSHIP_CLEARANCE = 48
local GUNSHIP_ORBIT = 95
-- Aircraft of the last stand come up from behind the houses, side by side.
local MARCH_LIFT = 60
local MARCH_ASIDE = 45
-- How far from the middle of the city that is, as a share of the way to its edge.
local MARCH_BEHIND = 0.6
-- How far short of a spot a gunship stops to look at it.
local GUNSHIP_LOOK_FROM = 90
-- Tanks this near the one with the best view of the kaiju are in the same fight.
local SAME_FIGHT_STUDS = 160
-- Buildings stand a little way outside a city's own circle.
local PLACE_MARGIN = 60
local FIELD_REPORT_SECONDS = 1
local CORE_SCAN_SECONDS = 0.5
local SQUAD_SLOT_SECONDS = 0.55
local MAX_SLOT_PROBES = 8
local AI_REINFORCE_SECONDS = 1.0
local SCREEN_SECONDS = 2
local REPAIR_SECONDS = 1
-- Further than this and the world around a unit has to be sent to its new driver.
local STREAM_DISTANCE = 220
-- How long the free tank waits for its commander where they start.
local PARKED_SECONDS = 150
-- How often a driver the server disagrees with is put back.
local VEHICLE_RESET_SECONDS = 0.25
-- Just inside the sea wall, as for the transports.

type VehicleArchetype = "Tank" | "Helicopter"

-- `rides` is somebody who will take it out themselves. Nobody paid for a `free` one, and a
-- `sent` one is the city's own idea (CityHelp).
type Order = {
	unit: UnitContract.Definition,
	buyer: Player?,
	rides: boolean?,
	free: boolean?,
	sent: boolean?,
}
type Making = { order: Order, readyAt: number }

type FactoryRecord = {
	model: Model,
	id: string,
	initialOwnerTeam: string,
	ownerTeam: string,
	state: string,
	spawnInterval: number,
	captureRadius: number,
	captureSeconds: number,
	captureProgress: number,
	captureTeam: string,
	spawnSequence: number,
	nextSpawnAt: number,
	cityId: string,
	shop: Configuration,
	tier: number,
	-- Run by the city itself, in a round where nobody chose to defend.
	automatic: boolean,
	-- Working from the ruins, after its commander paid to start again.
	depot: boolean,
	automaticSince: number,
	orders: { Order },
	-- What is on the line now.
	making: Making?,
	linkedStructure: Model?,
	captureZone: BasePart?,
	tankSpawn: BasePart?,
	helicopterSpawn: BasePart?,
	groundRoute: { BasePart },
	-- The two places in the yard where its commander can deal with it.
	console: Vector3,
	station: Vector3,
}

type VehicleRecord = {
	id: string,
	factoryId: string,
	model: Model,
	rootPart: BasePart,
	aimPart: BasePart?,
	barrelPart: BasePart?,
	driverSeat: VehicleSeat?,
	driverPrompt: ProximityPrompt?,
	driver: Player?,
	driverPromptConnection: RBXScriptConnection?,
	occupantConnection: RBXScriptConnection?,
	controlAimDirection: Vector3,
	controlAimPoint: Vector3?,
	lastMissileAt: number,
	missileSequence: number,
	stunnedUntil: number,
	-- Backing away from a roar until then, and from where it came.
	flinchUntil: number,
	flinchFrom: Vector3,
	controlSequence: number,
	lastControlRequestAt: number,
	-- How far the driver's word is still good for, and when it last was not.
	allowance: VehicleDrive.Allowance,
	resetAt: number,
	lastFireRequestAt: number,
	archetype: VehicleArchetype,
	unit: UnitContract.Definition,
	ownerUserId: number,
	cityId: string,
	pilot: UnitPilot.Pilot,
	searchGoal: Vector3?,
	ownerTeam: string,
	health: number,
	maxHealth: number,
	route: { BasePart },
	routeIndex: number,
	lastShotAt: number,
	attackSequence: number,
	targetEntityId: string,
	targetLastSeenAt: number,
	lastKnownTargetPosition: Vector3?,
	cachedTarget: CombatTarget?,
	orderIndex: number,
	nextThinkAt: number,
	slotPosition: Vector3?,
	shotsSinceRelocate: number,
	-- Parked with a clear shot, and until when it is moving off after being hit.
	holding: boolean,
	scootUntil: number,
	-- Running from a kaiju that is coming for it, and where to.
	fleeUntil: number,
	fleePlannedAt: number,
	fleeGoal: Vector3?,
	-- Its place on the side of the city the kaiju is coming from.
	screenSlot: Vector3?,
	lostLosSince: number,
	preservationState: UnitTactics.PreservationState,
	preservationChangedAt: number,
	fallbackGoal: Vector3?,
	dodgeMemory: UnitTactics.DodgeMemory,
	dodgeActive: boolean,
	dodgeGoal: Vector3?,
	dodgeClimb: number,
	rallyStartedAt: number?,
	shouldRally: boolean,
	rallyPoint: Vector3?,
	gunshipPass: UnitTactics.GunshipPassState,
	gunshipPlan: UnitTactics.GunshipFlightPlan?,
	scoutVisited: { [string]: number },
	scoutSearchId: string?,
	lastDamagedAt: number,
	-- What it knows about the kaiju.
	lookout: UnitSenses.Lookout,
	-- On patrol: which way round its route it goes, and until when it stands and looks.
	patrolStep: number,
	patrolPauseUntil: number,
	-- One of the last stand's, which nobody ordered: it takes nobody's place in the shop.
	isExtra: boolean,
	-- Until then it goes for the kaiju wherever that is, whatever it was told before.
	marchUntil: number,
	-- Until then it stands where it is, unless there is something to do (Grant).
	parkedUntil: number,
}

type Callbacks = {
	getKaijuDamageMultiplier: () -> number,
	onKaijuDamaged: (
		player: Player,
		damage: number,
		vehicleId: string,
		pointShare: number?
	) -> (),
	-- `ship` is the gunship that did it. A siege shell slows it just as well.
	onKaijuSlowed: (ship: Model?) -> (),
	onVehicleDestroyed: (model: Model) -> (),
}

type ProjectileRecord = {
	id: string,
	sourceId: string,
	sourceModel: Model,
	position: Vector3,
	velocity: Vector3,
	damage: number,
	-- Of that, what a kaiju feels (UnitContract).
	kaijuShare: number,
	kind: string,
	burst: number,
	-- From a siege tank: a direct hit checks even a kaiju's stride.
	heavy: boolean,
	-- From a jet (FireBullet), which is gone again too soon to slow anything down.
	isPassing: boolean?,
	ownerTeam: string,
	ownerUserId: number,
	sourceCharacter: Model?,
	targetEntityId: string?,
	expiresAt: number,
}

type CombatTarget = {
	player: Player?,
	character: Model,
	humanoid: Humanoid?,
	rootPart: BasePart,
	distance: number,
	entityId: string,
	team: string,
	isYoung: boolean?,
	flies: boolean?,
	velocity: Vector3?,
}

local GUNSHIP_MISSILE = {
	Id = "GunshipMissile",
	Effect = "Rocket",
	AttackKind = "Projectile",
	FireIntervalSeconds = 0,
	TargetLockSeconds = 0,
	Range = 420,
	HumanDamage = 0,
	KaijuDamage = Config.Factories.GunshipMissileDamage,
	UnitDamage = Config.Factories.GunshipMissileUnitDamage,
	ProjectileSpeed = MissileFlight.TopSpeed,
	ProjectileLifetimeSeconds = MissileFlight.LifeSeconds,
	ImpactRadius = Config.Factories.GunshipMissileSplash,
}
local CREW_MISSILE = table.clone(GUNSHIP_MISSILE)
CREW_MISSILE.KaijuDamage = Config.Factories.GunshipCrewMissileDamage

local FactoryService = {}
FactoryService.__index = FactoryService

local function dictionaryCount(dictionary: { [any]: any }): number
	local count = 0
	for _ in dictionary do
		count += 1
	end
	return count
end

local function setAttributeIfChanged(instance: Instance, name: string, value: any)
	if instance:GetAttribute(name) ~= value then
		instance:SetAttribute(name, value)
	end
end

local function readNumber(
	instance: Instance,
	name: string,
	fallback: number,
	minimum: number
): number
	local value = instance:GetAttribute(name)
	if typeof(value) == "number" and value == value and value >= minimum then
		return value
	end
	return fallback
end

local isFiniteNumber = MathValidation.IsFiniteNumber
local normalizedDirection = MathValidation.NormalizeFiniteDirection

local function findNamedPart(model: Model, name: string): BasePart?
	local candidate = model:FindFirstChild(name, true)
	return if candidate and candidate:IsA("BasePart") then candidate else nil
end

local function collectRoute(model: Model, folderName: string): { BasePart }
	local folder = model:FindFirstChild(folderName, true)
	local route = {} :: { BasePart }
	if not folder then
		return route
	end
	for _, child in folder:GetChildren() do
		if
			child:IsA("BasePart")
			and string.find(child.Name, FactoryContract.Authoring.NodePrefix, 1, true) == 1
		then
			table.insert(route, child)
		end
	end
	table.sort(route, function(a, b)
		return a.Name < b.Name
	end)
	return route
end

local function hideAuthoringMarker(marker: BasePart?)
	if not marker then
		return
	end
	marker.Transparency = 1
	marker.CanCollide = false
	marker.CanTouch = false
	marker.CanQuery = false
	for _, descendant in marker:GetDescendants() do
		if descendant:IsA("BillboardGui") then
			descendant.Enabled = false
		end
	end
end

local function findLinkedStructure(structureId: string): Model?
	if structureId == "" then
		return nil
	end
	for _, instance in CollectionService:GetTagged(DestructibleContract.Tag) do
		if
			instance:IsA("Model")
			and instance:GetAttribute(DestructibleContract.Attribute.StructureId) == structureId
		then
			return instance
		end
	end
	return nil
end

local function isHostileToPlayer(ownerTeam: string, role: string): boolean
	return ownerTeam == FactoryContract.Team.Neutral
		or ownerTeam == FactoryContract.Team.Enemy
		or ownerTeam ~= role
end

local function getLivingPlayerTargets(
	origin: Vector3,
	range: number,
	ownerTeam: string
): { CombatTarget }
	local targets = {} :: { CombatTarget }
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local role = PlayerRole.Get(player)
		if
			role
			and role ~= PlayerRole.Spectator
			and isHostileToPlayer(ownerTeam, role)
			and character
			and humanoid
			and humanoid.Health > 0
			and rootPart
			and rootPart:IsA("BasePart")
		then
			local distance = (rootPart.Position - origin).Magnitude
			if distance <= range then
				table.insert(targets, {
					player = player,
					character = character,
					humanoid = humanoid,
					rootPart = rootPart,
					distance = distance,
					entityId = `player:{player.UserId}`,
					team = role,
				})
			end
		end
	end
	local aiModel, aiHumanoid, aiRoot = KaijuLocator.Ai()
	if
		aiModel
		and aiHumanoid
		and aiRoot
		and aiHumanoid.Health > 0
		and isHostileToPlayer(ownerTeam, PlayerRole.Kaiju)
	then
		local distance = (aiRoot.Position - origin).Magnitude
		if distance <= range then
			table.insert(targets, {
				player = nil,
				character = aiModel,
				humanoid = aiHumanoid,
				rootPart = aiRoot,
				distance = distance,
				entityId = "kaiju:ai",
				team = PlayerRole.Kaiju,
			})
		end
	end
	table.sort(targets, function(a, b)
		return a.distance < b.distance
	end)
	return targets
end

local function findStringAttributeFromAncestor(part: BasePart, attributeName: string): string?
	local candidate: Instance? = part
	while candidate and candidate ~= workspace do
		local value = candidate:GetAttribute(attributeName)
		if type(value) == "string" and value ~= "" then
			return value
		end
		candidate = candidate.Parent
	end
	return nil
end

-- Who a shell counts for: the commander who aimed it, or whoever owns the tank.
local function creditFor(projectile: ProjectileRecord): Player?
	local driver = if projectile.sourceCharacter
		then Players:GetPlayerFromCharacter(projectile.sourceCharacter)
		else nil
	return driver or Players:GetPlayerByUserId(projectile.ownerUserId)
end

local function findPlayerFromPart(part: BasePart): (Player?, Humanoid?)
	local candidate: Instance? = part
	while candidate and candidate ~= workspace do
		if candidate:IsA("Model") then
			local player = Players:GetPlayerFromCharacter(candidate)
			local humanoid = candidate:FindFirstChildOfClass("Humanoid")
			if player and humanoid then
				return player, humanoid
			end
		end
		candidate = candidate.Parent
	end
	return nil, nil
end

function FactoryService.new(
	roundService: any,
	enemyService: any,
	vehicleControlRemote: RemoteEvent,
	effectRemote: RemoteEvent,
	unitActionRemote: RemoteEvent,
	economyService: any,
	intelService: any
)
	local self = setmetatable({}, FactoryService)
	self._roundService = roundService
	self._enemyService = enemyService
	self._vehicleControlRemote = vehicleControlRemote
	-- Shells are drawn by the same client code that draws the guns' shells.
	self._effectRemote = effectRemote
	self._unitActionRemote = unitActionRemote
	self._economyService = economyService
	self._intelService = intelService
	self._rateLimiter = RateLimiter.new()
	self._nextFieldReportAt = 0
	-- What the cities do for their commanders this round, and how many units more than usual
	-- the ones the computer runs may have by now (CityHelpService).
	self._help = nil :: CityHelp.Help?
	self._extraRoom = 0
	local shopFolder = Instance.new("Folder")
	shopFolder.Name = UnitContract.ShopsName
	shopFolder.Parent = ReplicatedStorage
	self._shopFolder = shopFolder
	local bodies = Instance.new("Folder")
	bodies.Name = WorksRules.BodiesName
	bodies.Parent = ReplicatedStorage
	self._bodies = bodies
	self._random = Random.new()
	self._factories = {} :: { [Model]: FactoryRecord }
	self._factoryIds = {} :: { [string]: Model }
	-- How many commanders have started this round in the yard of each.
	self._vehicles = {} :: { [string]: VehicleRecord }
	self._projectiles = {} :: { [string]: ProjectileRecord }
	self._listed = nil :: { any }?
	self._connections = {} :: { RBXScriptConnection }
	self._heartbeat = nil :: RBXScriptConnection?
	self._accumulator = 0
	self._lastRoundPhase = roundService:GetPhase()
	self._runtimeFolder = nil :: Folder?
	self._callbacks = nil :: Callbacks?
	self._weakSpotService = nil :: any
	self._launchMissile = nil :: ((order: any) -> boolean)?
	self._getCores = nil :: (() -> { any })?
	self._getToughness = nil :: (() -> number)?
	self._nextVehicleOrderIndex = 0
	self._coreStatuses = {} :: { UnitTactics.AiCityStatus }
	self._coreStatusByCity = {} :: { [string]: UnitTactics.AiCityStatus }
	self._nextCoreScanAt = 0
	self._nextScreenAt = 0
	self._nextRepairAt = 0
	self._squadSlots = {} :: { [string]: Vector3 }
	self._squadSlotsDirty = true
	self._nextSquadSlotsAt = 0
	self._aiReinforce = {} :: {
		[string]: { targetCityId: string?, sendUnits: { [string]: boolean } },
	}
	self._nextAiReinforceAt = 0
	self._squadFocusCounts = {} :: { [string]: number }
	self._incomingDamage = {} :: { [string]: number }
	self._senses = UnitSenses.new()
	-- The attack going on now, wherever it is.
	self._fight = nil :: PerceptionRules.Fight?
	-- The city whose power station or core was hit last, and when.
	self._alarm = nil :: { cityId: string, at: number }?
	self._coreShares = {} :: { [string]: number }
	return self
end

-- The cores in play, as the round snapshot describes them.
function FactoryService:SetCoreProvider(provider: () -> { any })
	self._getCores = provider
end

function FactoryService:SetWeakSpotService(weakSpotService: any)
	self._weakSpotService = weakSpotService
end

function FactoryService:SetCallbacks(callbacks: Callbacks)
	self._callbacks = callbacks
end

function FactoryService:_hurtKaiju(
	humanoid: Humanoid,
	projectile: ProjectileRecord,
	-- Nil when it only burst nearby.
	result: RaycastResult?
)
	local callbacks: Callbacks? = self._callbacks
	local damage = projectile.damage
		* projectile.kaijuShare
		* (if result then 1 else Config.Factories.TankSplashShare)
		* (if callbacks then callbacks.getKaijuDamageMultiplier() else 1)
	-- A shell fired by a commander at the wheel counts for that commander.
	local driver = if projectile.sourceCharacter
		then Players:GetPlayerFromCharacter(projectile.sourceCharacter)
		else nil
	if driver and result and self._weakSpotService then
		damage =
			self._weakSpotService:Strike(driver, result.Instance, humanoid, result.Position, damage)
	end
	damage = LastBlow.Strike(humanoid, damage, if driver then "Drive" else "Units", driver)
	if not callbacks then
		return
	end
	if
		(projectile.kind == VehicleContract.Attack.HelicopterBullet and not projectile.isPassing)
		or (projectile.heavy and result)
	then
		callbacks.onKaijuSlowed(
			if projectile.kind == VehicleContract.Attack.HelicopterBullet
				then projectile.sourceModel
				else nil
		)
	end
	if driver then
		callbacks.onKaijuDamaged(driver, damage, projectile.sourceId)
	elseif projectile.ownerUserId > 0 then
		local owner = Players:GetPlayerByUserId(projectile.ownerUserId)
		if owner then
			callbacks.onKaijuDamaged(
				owner,
				damage,
				projectile.sourceId,
				UnitContract.DamagePointShare
			)
		end
	end
end

function FactoryService:_ensureRuntimeFolder(): Folder
	if self._runtimeFolder and self._runtimeFolder.Parent then
		return self._runtimeFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = FactoryContract.RuntimeFolderName
	local world = workspace:FindFirstChild(Config.Prototype.WorldName)
	folder.Parent = world or workspace
	self._runtimeFolder = folder
	return folder
end

function FactoryService:_setFactoryState(record: FactoryRecord, state: string)
	record.state = state
	setAttributeIfChanged(record.model, FactoryContract.Attribute.State, state)
end

function FactoryService:_setTier(record: FactoryRecord, tier: number)
	record.tier = tier
end

function FactoryService:_resetFactory(record: FactoryRecord)
	record.ownerTeam = record.initialOwnerTeam
	record.captureProgress = 0
	record.captureTeam = FactoryContract.Team.Neutral
	record.spawnSequence = 0
	record.nextSpawnAt = os.clock() + 2
	record.automatic = false
	record.depot = false
	record.making = nil
	table.clear(record.orders)
	self:_setTier(record, 1)
	setAttributeIfChanged(record.model, FactoryContract.Attribute.OwnerTeam, record.ownerTeam)
	setAttributeIfChanged(record.model, FactoryContract.Attribute.CaptureTeam, record.captureTeam)
	setAttributeIfChanged(record.model, FactoryContract.Attribute.CaptureProgress, 0)
	setAttributeIfChanged(record.model, FactoryContract.Attribute.SpawnSequence, 0)
	self:_setFactoryState(record, FactoryContract.State.Operational)
	self:_publishShop(record)
end

function FactoryService:_register(instance: Instance)
	if not instance:IsA("Model") or self._factories[instance] then
		return
	end
	if dictionaryCount(self._factoryIds) >= Config.Factories.MaximumActiveFactories then
		warn("[FactoryService] Factory cap reached; registration skipped")
		return
	end
	local id = instance:GetAttribute(FactoryContract.Attribute.Id)
	local ownerTeam = instance:GetAttribute(FactoryContract.Attribute.OwnerTeam)
	if
		type(id) ~= "string"
		or id == ""
		or self._factoryIds[id] ~= nil
		or not FactoryContract.IsTeam(ownerTeam)
	then
		warn(`[FactoryService] Rejected malformed or duplicate factory {instance:GetFullName()}`)
		return
	end
	local linkedStructureId = instance:GetAttribute(FactoryContract.Attribute.LinkedStructureId)
	local cityId = tostring(instance:GetAttribute("HomeCityId") or "")
	local shop = Instance.new("Configuration")
	shop.Name = cityId
	-- The model's own middle is dragged off by its route markers, which run to the
	-- edge of the city.
	local yard = findNamedPart(instance, FactoryContract.Authoring.CaptureZoneName)
	shop:SetAttribute(
		UnitContract.ShopAttribute.Position,
		if yard then yard.Position else instance:GetPivot().Position
	)
	shop.Parent = self._shopFolder
	local consoleAt, stationAt = FactoryConsole.Build(instance, yard, cityId)
	shop:SetAttribute(UnitContract.ShopAttribute.Console, consoleAt)
	shop:SetAttribute(UnitContract.ShopAttribute.Station, stationAt)
	local record: FactoryRecord = {
		model = instance,
		id = id,
		initialOwnerTeam = ownerTeam,
		ownerTeam = ownerTeam,
		state = FactoryContract.State.Operational,
		spawnInterval = readNumber(
			instance,
			FactoryContract.Attribute.SpawnInterval,
			Config.Factories.DefaultSpawnIntervalSeconds,
			Config.Factories.MinimumSpawnIntervalSeconds
		),
		captureRadius = readNumber(
			instance,
			FactoryContract.Attribute.CaptureRadius,
			Config.Factories.DefaultCaptureRadius,
			1
		),
		captureSeconds = readNumber(
			instance,
			FactoryContract.Attribute.CaptureSeconds,
			Config.Factories.DefaultCaptureSeconds,
			0.5
		),
		captureProgress = 0,
		captureTeam = FactoryContract.Team.Neutral,
		spawnSequence = 0,
		nextSpawnAt = os.clock() + 2,
		cityId = cityId,
		shop = shop,
		tier = 1,
		automatic = false,
		depot = false,
		automaticSince = 0,
		orders = {},
		making = nil,
		linkedStructure = if type(linkedStructureId) == "string"
			then findLinkedStructure(linkedStructureId)
			else nil,
		captureZone = findNamedPart(instance, FactoryContract.Authoring.CaptureZoneName),
		tankSpawn = findNamedPart(instance, FactoryContract.Authoring.TankSpawnName),
		helicopterSpawn = findNamedPart(instance, FactoryContract.Authoring.HelicopterSpawnName),
		groundRoute = collectRoute(instance, FactoryContract.Authoring.GroundRouteName),
		console = consoleAt,
		station = stationAt,
	}
	self._factories[instance] = record
	self._factoryIds[id] = instance
	if record.captureZone then
		record.captureZone.CanCollide = false
		record.captureZone.CanTouch = false
		record.captureZone.CanQuery = false
	end
	hideAuthoringMarker(record.tankSpawn)
	hideAuthoringMarker(record.helicopterSpawn)
	for _, node in record.groundRoute do
		hideAuthoringMarker(node)
	end
	self:_resetFactory(record)
end

function FactoryService:_unregister(instance: Instance)
	if not instance:IsA("Model") then
		return
	end
	local record = self._factories[instance]
	if not record then
		return
	end
	self._factories[instance] = nil
	self._factoryIds[record.id] = nil
	record.shop:Destroy()
end

function FactoryService:_syncDriverPrompt(record: VehicleRecord)
	if record.driverPrompt then
		record.driverPrompt.Enabled = record.health > 0
			and record.ownerTeam == FactoryContract.Team.Human
			and record.driver == nil
	end
end

function FactoryService:_releaseDriver(record: VehicleRecord, moveBesideTank: boolean)
	local driver = record.driver
	if driver then
		self._senses:SetDriven(record.lookout, false, os.clock())
	end
	record.driver = nil
	record.controlAimPoint = nil
	setAttributeIfChanged(record.model, VehicleContract.Attribute.DriverUserId, 0)
	setAttributeIfChanged(
		record.model,
		VehicleContract.Attribute.State,
		if record.health > 0
			then VehicleContract.State.Advancing
			else VehicleContract.State.Defeated
	)
	self:_syncDriverPrompt(record)
	if not driver then
		return
	end
	if driver:GetAttribute(VehicleContract.PlayerAttribute) == record.id then
		driver:SetAttribute(VehicleContract.PlayerAttribute, "")
		driver:SetAttribute(VehicleContract.PlayerKindAttribute, "")
	end
	local character = driver.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	-- Until the weld is gone, moving them moves nothing: they hang on to what stands there.
	local weld = if record.driverSeat then record.driverSeat:FindFirstChild("SeatWeld") else nil
	if weld then
		weld:Destroy()
	end
	if humanoid and humanoid.Sit then
		humanoid.Sit = false
	end
	if record.driverSeat then
		record.driverSeat.Disabled = true
	end
	if moveBesideTank and character then
		local rootPart = character:FindFirstChild("HumanoidRootPart")
		if rootPart and rootPart:IsA("BasePart") then
			task.defer(function()
				if rootPart.Parent and record.model.Parent then
					local pivot = record.model:GetPivot()
					local params = RaycastParams.new()
					params.FilterType = Enum.RaycastFilterType.Exclude
					params.FilterDescendantsInstances = { record.model, character }
					params.IgnoreWater = true
					local candidates = {
						pivot.RightVector * 10,
						-pivot.RightVector * 10,
						-pivot.LookVector * 11,
					}
					local exitPos = pivot.Position + Vector3.new(0, 11, 0)
					for _, offset in candidates do
						local origin = pivot.Position + Vector3.new(0, 4, 0)
						local hit = workspace:Raycast(origin, offset, params)
						if not hit then
							exitPos = origin + offset
							break
						end
					end
					rootPart.CFrame = CFrame.new(exitPos, exitPos + pivot.LookVector * 20)
					SafeDescent.Begin(character, false)
				end
			end)
		end
	elseif character and record.health <= 0 then
		-- Blown out of it. The shield cannot wait for the rest, which can only see how high up
		-- they are once the wreck is out of the way (Damage).
		SafeDescent.Shield(character)
		task.defer(SafeDescent.Begin, character, true)
	end
end

function FactoryService:_releasePlayerFromOtherVehicle(player: Player, except: VehicleRecord)
	for _, vehicle in self._vehicles do
		if vehicle ~= except and vehicle.driver == player then
			self:_releaseDriver(vehicle, false)
		end
	end
end

function FactoryService:ReleasePlayer(player: Player)
	for _, vehicle in self._vehicles do
		if vehicle.driver == player then
			self:_releaseDriver(vehicle, false)
		end
	end
end

-- `fromStation` puts them in it wherever it is; otherwise they have to be beside it.
function FactoryService:_assignDriver(record: VehicleRecord, player: Player, fromStation: boolean?)
	if
		record.driver
		or record.health <= 0
		or self._roundService:GetPhase() ~= "Active"
		or record.ownerTeam ~= FactoryContract.Team.Human
		or not PlayerRole.IsHuman(player)
		or not record.driverSeat
		or record.driverSeat.Occupant ~= nil
	then
		return
	end
	local activeTurret = player:GetAttribute("ActiveTurretId")
	local activeMobility = player:GetAttribute("ActiveMobilityVehicleId")
	if
		(type(activeTurret) == "string" and activeTurret ~= "")
		or (type(activeMobility) == "string" and activeMobility ~= "")
	then
		return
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
		-- They were waiting for it when the kaiju got to them.
		or not FreeBody.Is(character, rootPart)
		or (
			not fromStation
			and (rootPart.Position - record.driverSeat.Position).Magnitude
				> Config.Factories.TankDriverEntryDistance + 2
		)
	then
		return
	end

	self:_releasePlayerFromOtherVehicle(player, record)
	record.driver = player
	record.parkedUntil = -math.huge
	self._senses:SetDriven(record.lookout, true, os.clock())
	record.controlAimDirection = record.model:GetPivot().LookVector
	record.controlAimPoint = nil
	record.controlSequence = 0
	record.allowance = VehicleDrive.NewAllowance(os.clock())
	record.resetAt = -math.huge
	record.lastControlRequestAt = -math.huge
	record.lastFireRequestAt = -math.huge
	setAttributeIfChanged(record.model, VehicleContract.Attribute.DriverUserId, player.UserId)
	setAttributeIfChanged(
		record.model,
		VehicleContract.Attribute.State,
		VehicleContract.State.PlayerControlled
	)
	setAttributeIfChanged(record.model, VehicleContract.Attribute.TargetUserId, 0)
	setAttributeIfChanged(record.model, VehicleContract.Attribute.TargetEntityId, "")
	player:SetAttribute(VehicleContract.PlayerKindAttribute, record.unit.id)
	player:SetAttribute(VehicleContract.PlayerAttribute, record.id)
	self:_syncDriverPrompt(record)
	record.driverSeat.Disabled = false
	if fromStation then
		rootPart.CFrame = record.driverSeat.CFrame + Vector3.new(0, 2, 0)
	end
	record.driverSeat:Sit(humanoid)
	task.defer(function()
		if
			record.driver == player
			and record.driverSeat
			and record.driverSeat.Occupant ~= humanoid
		then
			self:_releaseDriver(record, false)
		end
	end)
end

function FactoryService:_disconnectVehicle(record: VehicleRecord)
	self:_releaseDriver(record, false)
	if record.driverPromptConnection then
		record.driverPromptConnection:Disconnect()
		record.driverPromptConnection = nil
	end
	if record.occupantConnection then
		record.occupantConnection:Disconnect()
		record.occupantConnection = nil
	end
end

function FactoryService:_captureNearbyTurrets(record: FactoryRecord, ownerTeam: string)
	for _, instance in CollectionService:GetTagged(TurretContract.Tag) do
		if
			instance:IsA("Model")
			and instance:GetAttribute(TurretContract.Attribute.FactoryId) == record.id
			and (instance:GetAttribute(TurretContract.Attribute.Health) or 0) > 0
		then
			instance:SetAttribute(TurretContract.Attribute.OwnerTeam, ownerTeam)
			instance:SetAttribute(TurretContract.Attribute.CaptureState, TurretContract.State.Owned)
			instance:SetAttribute(TurretContract.Attribute.CaptureTeam, ownerTeam)
			instance:SetAttribute(TurretContract.Attribute.CaptureProgress, 1)
		end
	end
end

function FactoryService:_transferVehicles(record: FactoryRecord, ownerTeam: string)
	for _, vehicle in self._vehicles do
		if vehicle.factoryId == record.id and vehicle.health > 0 then
			if ownerTeam ~= FactoryContract.Team.Human and vehicle.driver then
				self:_releaseDriver(vehicle, true)
			end
			vehicle.ownerTeam = ownerTeam
			setAttributeIfChanged(vehicle.model, VehicleContract.Attribute.OwnerTeam, ownerTeam)
			setAttributeIfChanged(vehicle.model, VehicleContract.Attribute.TargetUserId, 0)
			setAttributeIfChanged(vehicle.model, VehicleContract.Attribute.TargetEntityId, "")
			vehicle.targetEntityId = ""
			self:_syncDriverPrompt(vehicle)
		end
	end
	for _, projectile in self._projectiles do
		if
			projectile.sourceModel:GetAttribute(VehicleContract.Attribute.FactoryId) == record.id
		then
			projectile.ownerTeam = ownerTeam
		end
	end
end

-- The commanders of its city have it now.
function FactoryService:_take(record: FactoryRecord)
	record.ownerTeam = FactoryContract.Team.Human
	record.captureProgress = 0
	record.captureTeam = FactoryContract.Team.Neutral
	setAttributeIfChanged(record.model, FactoryContract.Attribute.OwnerTeam, record.ownerTeam)
	setAttributeIfChanged(record.model, FactoryContract.Attribute.CaptureTeam, record.captureTeam)
	setAttributeIfChanged(record.model, FactoryContract.Attribute.CaptureProgress, 0)
	self:_setFactoryState(record, FactoryContract.State.Captured)
	self:_captureNearbyTurrets(record, record.ownerTeam)
	self:_transferVehicles(record, record.ownerTeam)
end

-- And for that they get a tank, which goes straight on the line.
function FactoryService:_takeFor(record: FactoryRecord, captor: Player)
	self:_take(record)
	record.nextSpawnAt = os.clock() + 0.75
	table.insert(record.orders, {
		unit = UnitContract.Units.Tank,
		buyer = captor,
		free = true,
	})
end

-- At the start of a round, for a commander of the city: its factory, as if they had just stood
-- in its yard. Nothing happens if somebody has it, or if it lies in ruins. The tank that comes
-- with it is ready, and stands with the other vehicles where they start (WorldPlan.Row). If
-- nobody wants it, it goes and guards the city after a while.
function FactoryService:Grant(player: Player)
	local cityId = player:GetAttribute("AssignedCityId")
	if not PlayerRole.IsHuman(player) or type(cityId) ~= "string" or cityId == "" then
		return
	end
	for _, record in self._factories do
		if
			record.cityId == cityId
			and record.ownerTeam ~= FactoryContract.Team.Human
			and record.state ~= FactoryContract.State.Destroyed
		then
			self:_take(record)
			local row = WorldPlan.Row
			local place = UnitPilot.Seat((WorldPlan.CityById(cityId) :: any).hub * row.Tank)
				+ Vector3.new(0, row.Paving, 0)
			local tank = self:_spawnVehicle(record, UnitContract.Units.Tank, player, place)
			if tank then
				tank.parkedUntil = os.clock() + PARKED_SECONDS
			end
			self:_publishShop(record)
		end
	end
end

function FactoryService:_updateCapture(record: FactoryRecord, dt: number)
	if
		record.state == FactoryContract.State.Destroyed
		or record.ownerTeam == FactoryContract.Team.Human
	then
		return
	end
	local origin = if record.captureZone
		then record.captureZone.Position
		else record.model:GetPivot().Position
	local captor: Player? = nil
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			PlayerRole.IsHuman(player)
			-- A factory only takes orders from its own city's commanders.
			and (record.cityId == "" or player:GetAttribute("AssignedCityId") == record.cityId)
			and humanoid
			and humanoid.Health > 0
			and rootPart
			and rootPart:IsA("BasePart")
			and (Vector3.new(rootPart.Position.X, 0, rootPart.Position.Z) - Vector3.new(
				origin.X,
				0,
				origin.Z
			)).Magnitude <= record.captureRadius
			and math.abs(rootPart.Position.Y - origin.Y)
				<= Config.Factories.MaximumCaptureVerticalDistance
		then
			captor = player
			break
		end
	end
	if not captor then
		record.captureProgress = math.max(0, record.captureProgress - dt / record.captureSeconds)
		if record.captureProgress == 0 then
			record.captureTeam = FactoryContract.Team.Neutral
			self:_setFactoryState(record, FactoryContract.State.Operational)
		end
	else
		if record.captureTeam ~= FactoryContract.Team.Human then
			record.captureTeam = FactoryContract.Team.Human
			record.captureProgress = 0
		end
		record.captureProgress = math.min(1, record.captureProgress + dt / record.captureSeconds)
		self:_setFactoryState(record, FactoryContract.State.Capturing)
		if record.captureProgress >= 1 then
			self:_takeFor(record, captor)
		end
	end
	setAttributeIfChanged(record.model, FactoryContract.Attribute.CaptureTeam, record.captureTeam)
	setAttributeIfChanged(
		record.model,
		FactoryContract.Attribute.CaptureProgress,
		record.captureProgress
	)
end

-- What the last stand sends for nothing does not keep a commander from buying their own. The
-- computer has no such trouble, and builds nothing more while it has plenty.
local function takesRoom(record: FactoryRecord, vehicle: VehicleRecord): boolean
	return record.automatic or not vehicle.isExtra
end

-- Units alive or on order, in all and of one kind.
function FactoryService:_countUnits(record: FactoryRecord, unitId: string?): (number, number)
	local total, ofKind = 0, 0
	for _, vehicle in self._vehicles do
		if vehicle.factoryId == record.id and vehicle.health > 0 and takesRoom(record, vehicle) then
			total += 1
			if vehicle.unit.id == unitId then
				ofKind += 1
			end
		end
	end
	for _, order in record.orders do
		total += 1
		if order.unit.id == unitId then
			ofKind += 1
		end
	end
	if record.making then
		total += 1
		if record.making.order.unit.id == unitId then
			ofKind += 1
		end
	end
	return total, ofKind
end

local function isFree(vehicle: VehicleRecord): boolean
	return vehicle.health > 0 and vehicle.driver == nil and vehicle.driverSeat ~= nil
end

-- Whoever is waiting to be put into something that is not finished yet.
local function ridersOf(record: FactoryRecord): { [Player]: boolean }
	local riders = {} :: { [Player]: boolean }
	local making = record.making
	if making and making.order.rides and making.order.buyer then
		riders[making.order.buyer] = true
	end
	for _, order in record.orders do
		if order.rides and order.buyer then
			riders[order.buyer] = true
		end
	end
	return riders
end

-- Copies what the shop needs to know to where every client can read it.
function FactoryService:_publishShop(record: FactoryRecord)
	local shop, attribute = record.shop, UnitContract.ShopAttribute
	setAttributeIfChanged(shop, attribute.Tier, record.tier)
	setAttributeIfChanged(
		shop,
		attribute.Open,
		record.state == FactoryContract.State.Captured and not record.automatic
	)
	setAttributeIfChanged(
		shop,
		attribute.Destroyed,
		record.state == FactoryContract.State.Destroyed
	)
	-- Once through the units and the orders, for everything on the shelf.
	local total, ofKind, free = 0, {} :: { [string]: number }, {} :: { [string]: number }
	local function add(unitId: string)
		total += 1
		ofKind[unitId] = (ofKind[unitId] or 0) + 1
	end
	for _, vehicle in self._vehicles do
		if vehicle.factoryId == record.id and vehicle.health > 0 then
			if takesRoom(record, vehicle) then
				add(vehicle.unit.id)
			end
			if isFree(vehicle) then
				free[vehicle.unit.id] = (free[vehicle.unit.id] or 0) + 1
			end
		end
	end
	for _, order in record.orders do
		add(order.unit.id)
	end
	if record.making then
		add(record.making.order.unit.id)
	end
	setAttributeIfChanged(shop, attribute.Units, total)
	for _, unitId in UnitContract.Shelf do
		setAttributeIfChanged(shop, attribute.CountPrefix .. unitId, ofKind[unitId] or 0)
		setAttributeIfChanged(shop, attribute.FreePrefix .. unitId, free[unitId] or 0)
	end
	setAttributeIfChanged(shop, WorksRules.Attribute.Waiting, #record.orders)
	local riders = {}
	for rider in ridersOf(record) do
		table.insert(riders, rider.UserId)
	end
	setAttributeIfChanged(shop, WorksRules.Attribute.Riders, WorksRules.RiderList(riders))
	setAttributeIfChanged(
		shop,
		WorksRules.Attribute.Making,
		if record.making then record.making.order.unit.id else nil
	)
end

-- What the finished machine looks like, so that every device can draw it on the line.
function FactoryService:_publishBody(unit: UnitContract.Definition)
	local mapId = MapRoster.InPlay().id
	local name = `{mapId}_{unit.id}`
	if self._bodies:FindFirstChild(name) then
		return
	end
	local model = VehicleKit.Build(unit, mapId).model
	for _, thing in model:GetDescendants() do
		if thing:IsA("BasePart") then
			thing.CanCollide = false
			thing.CanTouch = false
			thing.CanQuery = false
			thing.Anchored = true
		end
		if thing:IsA("Seat") or thing:IsA("VehicleSeat") or thing:IsA("ProximityPrompt") then
			thing:Destroy()
		end
	end
	model.Name = name
	model.Parent = self._bodies
end

-- Puts the first order on the line.
function FactoryService:_begin(record: FactoryRecord, now: number)
	local order = table.remove(record.orders, 1) :: Order
	local seconds = WorksRules.Seconds(order.unit.id, record.tier)
	record.making = { order = order, readyAt = now + seconds }
	self:_publishBody(order.unit)
	local shop, attribute = record.shop, WorksRules.Attribute
	local clock = workspace:GetServerTimeNow()
	shop:SetAttribute(attribute.From, clock)
	shop:SetAttribute(attribute.By, clock + seconds)
	shop:SetAttribute(
		attribute.Rider,
		if order.rides and order.buyer then order.buyer.UserId else nil
	)
	-- Last, since this is what everybody waits for.
	shop:SetAttribute(attribute.Making, order.unit.id)
end

-- It is built: out it goes, with whoever is waiting for it in the seat.
function FactoryService:_finish(record: FactoryRecord, now: number)
	local making = record.making :: Making
	record.making = nil
	record.nextSpawnAt = math.max(record.nextSpawnAt, now + WorksRules.ClearSeconds)
	local order = making.order
	local vehicle = self:_spawnVehicle(record, order.unit, order.buyer)
	self:_publishShop(record)
	local buyer = order.buyer
	if vehicle and order.sent and buyer and buyer.Parent then
		buyer:SetAttribute(
			CityHelp.SentAttribute,
			CityHelp.Sent(order.unit.id, workspace:GetServerTimeNow())
		)
	end
	if not vehicle or not order.rides or not buyer or not VehicleContract.IsOnFoot(buyer) then
		return
	end
	local character = buyer.Character
	local at = if character then character:GetPivot().Position else nil
	if at and (at - record.station).Magnitude < WorksRules.RiderReach then
		self:_assignDriver(vehicle, buyer, true)
	end
end

-- What the cities still standing add to the health of a new vehicle.
function FactoryService:SetToughnessProvider(provider: () -> number)
	self._getToughness = provider
end

function FactoryService:_spawnVehicle(
	record: FactoryRecord,
	unit: UnitContract.Definition,
	owner: Player?,
	place: CFrame?
): VehicleRecord?
	-- The commanders' always: the last stand has them from a factory nobody has taken too.
	local ownerTeam = FactoryContract.Team.Human
	local archetype = unit.archetype
	local spawn = if archetype == VehicleContract.Archetype.Tank
		then record.tankSpawn
		else record.helicopterSpawn
	if not spawn then
		warn(`[FactoryService] {record.id} has no {archetype} spawn marker`)
		return nil
	end
	local build = VehicleKit.Build(unit, MapRoster.InPlay().id)
	local model, rootPart = build.model, build.root
	local driverSeat, driverPrompt = build.driverSeat, build.driverPrompt
	record.spawnSequence += 1
	local id = `{record.id}:{string.lower(unit.id)}:{record.spawnSequence}`
	model.Name = `{unit.id}_{record.spawnSequence}`
	model.Parent = self:_ensureRuntimeFolder()
	model:PivotTo(place or spawn.CFrame)
	local maximumHealth = math.round(
		unit.health
			* UnitContract.TierHealth[record.tier]
			* (if self._getToughness then self._getToughness() else 1)
	)
	local ownerUserId = if owner then owner.UserId else 0
	model:SetAttribute(UnitContract.VehicleAttribute.Unit, unit.id)
	model:SetAttribute(UnitContract.VehicleAttribute.Owner, ownerUserId)
	model:SetAttribute(VehicleContract.Attribute.Id, id)
	model:SetAttribute(VehicleContract.Attribute.FactoryId, record.id)
	model:SetAttribute(VehicleContract.Attribute.OwnerTeam, ownerTeam)
	model:SetAttribute(VehicleContract.Attribute.Archetype, archetype)
	model:SetAttribute(VehicleContract.Attribute.State, VehicleContract.State.Advancing)
	model:SetAttribute(VehicleContract.Attribute.Health, maximumHealth)
	model:SetAttribute(VehicleContract.Attribute.MaxHealth, maximumHealth)
	model:SetAttribute(VehicleContract.Attribute.TargetUserId, 0)
	model:SetAttribute(VehicleContract.Attribute.TargetEntityId, "")
	model:SetAttribute(VehicleContract.Attribute.AttackSequence, 0)
	model:SetAttribute(VehicleContract.Attribute.DriverUserId, 0)
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(model, VehicleContract.Tag)
	self._nextVehicleOrderIndex += 1
	local orderIndex = self._nextVehicleOrderIndex
	local now = os.clock()
	local isTank = archetype == VehicleContract.Archetype.Tank
	local isScout = unit.range <= 0
	local lookout = self._senses:Add(id, {
		model = model,
		root = rootPart,
		eye = Vector3.new(0, if isTank then 5.7 else -1, 0),
		sight = unit.sight,
		halfAngle = if isScout
			then Config.Perception.ScoutHalfAngleDegrees
			else Config.Perception.HalfAngleDegrees,
		radio = if isScout then Config.Perception.ScoutRadioStuds else Config.Perception.RadioStuds,
		seed = orderIndex,
	}, now)
	local vehicleRecord: VehicleRecord = {
		id = id,
		factoryId = record.id,
		model = model,
		rootPart = rootPart,
		aimPart = build.aimPart,
		barrelPart = build.barrelPart,
		driverSeat = driverSeat,
		driverPrompt = driverPrompt,
		driver = nil,
		driverPromptConnection = nil,
		occupantConnection = nil,
		controlAimDirection = model:GetPivot().LookVector,
		controlAimPoint = nil,
		lastMissileAt = -math.huge,
		missileSequence = 0,
		stunnedUntil = 0,
		flinchUntil = 0,
		flinchFrom = Vector3.zero,
		controlSequence = 0,
		lastControlRequestAt = -math.huge,
		allowance = VehicleDrive.NewAllowance(now),
		resetAt = -math.huge,
		lastFireRequestAt = -math.huge,
		archetype = archetype,
		unit = unit,
		ownerUserId = ownerUserId,
		cityId = record.cityId,
		pilot = UnitPilot.new(model, unit.speed, record.spawnSequence),
		searchGoal = nil,
		ownerTeam = ownerTeam,
		health = maximumHealth,
		maxHealth = maximumHealth,
		route = if isTank then record.groundRoute else {},
		-- Every tank starts at another junction and every other one goes the other way.
		routeIndex = 1 + (orderIndex * 3) % math.max(#record.groundRoute, 1),
		lastShotAt = -math.huge,
		attackSequence = 0,
		targetEntityId = "",
		targetLastSeenAt = -math.huge,
		lastKnownTargetPosition = nil,
		cachedTarget = nil,
		orderIndex = orderIndex,
		nextThinkAt = now
			+ self._random:NextNumber(0.05, Config.Factories.DecisionIntervalMaxSeconds),
		slotPosition = nil,
		shotsSinceRelocate = 0,
		holding = false,
		scootUntil = -math.huge,
		fleeUntil = -math.huge,
		fleePlannedAt = -math.huge,
		fleeGoal = nil,
		screenSlot = nil,
		lostLosSince = 0,
		preservationState = "Fighting",
		preservationChangedAt = 0,
		fallbackGoal = nil,
		dodgeMemory = {
			threatId = 0,
			willReact = false,
			reactAt = 0,
			dodgeUntil = 0,
			dodgeGoal = nil,
			climbBoost = 0,
		},
		dodgeActive = false,
		dodgeGoal = nil,
		dodgeClimb = 0,
		rallyStartedAt = nil,
		shouldRally = false,
		rallyPoint = nil,
		gunshipPass = {
			phase = "Approach",
			phaseStartedAt = 0,
			passAngle = orderIndex * 2.15,
			passClearance = GUNSHIP_CLEARANCE,
			passIndex = 0,
			side = if orderIndex % 2 == 0 then 1 else -1,
		},
		gunshipPlan = nil,
		scoutVisited = {},
		scoutSearchId = nil,
		lastDamagedAt = -math.huge,
		lookout = lookout,
		patrolStep = if orderIndex % 2 == 0 then 1 else -1,
		patrolPauseUntil = -math.huge,
		isExtra = false,
		marchUntil = -math.huge,
		parkedUntil = -math.huge,
	}
	self._vehicles[id] = vehicleRecord
	self._squadSlotsDirty = true
	if driverPrompt then
		vehicleRecord.driverPromptConnection = driverPrompt.Triggered:Connect(function(player)
			self:_assignDriver(vehicleRecord, player)
		end)
	end
	if driverSeat then
		vehicleRecord.occupantConnection = driverSeat
			:GetPropertyChangedSignal("Occupant")
			:Connect(function()
				local driver = vehicleRecord.driver
				if not driver then
					local occupant = driverSeat.Occupant
					if occupant then
						local weld = driverSeat:FindFirstChild("SeatWeld")
						if weld then
							weld:Destroy()
						end
						task.defer(function()
							if occupant.Parent then
								occupant.Sit = false
							end
						end)
					end
					driverSeat.Disabled = true
					return
				end
				local character = driver.Character
				local humanoid = if character
					then character:FindFirstChildOfClass("Humanoid")
					else nil
				if not humanoid or driverSeat.Occupant ~= humanoid then
					self:_releaseDriver(vehicleRecord, false)
				end
			end)
	end
	self:_syncDriverPrompt(vehicleRecord)
	setAttributeIfChanged(
		record.model,
		FactoryContract.Attribute.SpawnSequence,
		record.spawnSequence
	)
	return vehicleRecord
end

-- A city with no commander runs its own factory, one unit short of what a
-- commander could field, choosing units to match what the kaiju is doing. Its
-- one scout does not take the place of something that can shoot.
local AUTOMATIC_CAPACITY = { 3, 5, 6 }
local AUTOMATIC_TIER_SECONDS = 110
local FLEE_SAFE_SHARE = 1.65

function FactoryService:_runAutomatically(record: FactoryRecord, now: number)
	local elapsed = math.max(0, now - record.automaticSince)
	local tier =
		math.clamp(1 + math.floor(elapsed / AUTOMATIC_TIER_SECONDS), 1, UnitContract.MaxTier)
	self:_setTier(record, tier)
	local units, scouts = self:_countUnits(record, "Scout")
	local total = units - scouts
	local capacity = AUTOMATIC_CAPACITY[tier] + self._extraRoom
	if now < record.nextSpawnAt or total >= capacity then
		return
	end
	local secondsToNextTier = if tier < UnitContract.MaxTier
		then math.max(0, tier * AUTOMATIC_TIER_SECONDS - elapsed)
		else 0
	local choice = self:_chooseUnit(record, total, capacity, 1, secondsToNextTier)
	if choice == "Save" or choice == "None" then
		-- Re-check shortly so the siege tank rolls out the moment tier 3 unlocks.
		record.nextSpawnAt = now + 2
		return
	end
	local unit = UnitContract.Get(choice)
	if not unit then
		record.nextSpawnAt = now + record.spawnInterval
		return
	end
	-- Heavy siege tanks take a touch longer to roll out; light scouts deploy faster.
	local cadenceScale = if choice == "SiegeTank"
		then 1.25
		elseif choice == "Scout" then 0.75
		else 1.0
	record.nextSpawnAt = now + record.spawnInterval * cadenceScale
	table.insert(record.orders, { unit = unit })
end

-- What this city could do with most against what the kaiju is up to: a unit, or `Save` or
-- `None`.
function FactoryService:_chooseUnit(
	record: FactoryRecord,
	total: number,
	capacity: number,
	mostScouts: number,
	secondsToNextTier: number
): string
	local counts: { [string]: number } = {}
	local limits: { [string]: number } = {}
	for _, unitId in UnitContract.Shelf do
		local _, ofKind = self:_countUnits(record, unitId)
		counts[unitId] = ofKind
		local def = UnitContract.Get(unitId)
		limits[unitId] = if unitId == "Scout" then mostScouts elseif def then def.limit else 1
	end

	local lastSeen, spotted, kaijuVelocity = self._intelService:GetTracking()
	local city = WorldPlan.CityById(record.cityId)
	local ownCore = self._coreStatusByCity[record.cityId]
	local kaijuDistToCity: number? = nil
	local kaijuDistToCore: number? = nil
	if lastSeen and city then
		kaijuDistToCity = ((lastSeen - city.center) * HORIZONTAL).Magnitude
		kaijuDistToCore = ((lastSeen - self:_objectiveOf(city)) * HORIZONTAL).Magnitude
	end
	local anyCoreUnderAttack = false
	for _, status in self._coreStatuses do
		if status.standing then
			if status.coreHealthFraction < 0.92 then
				anyCoreUnderAttack = true
				break
			elseif lastSeen then
				local d = ((lastSeen - status.center) * HORIZONTAL).Magnitude
				if d <= status.radius + 220 then
					anyCoreUnderAttack = true
					break
				end
			end
		end
	end
	return UnitTactics.DecideAiFactoryBuild({
		tier = record.tier,
		totalUnits = total,
		capacity = capacity,
		counts = counts,
		limits = limits,
		kaijuSpotted = spotted,
		kaijuDistToCity = kaijuDistToCity,
		kaijuDistToCore = kaijuDistToCore,
		kaijuSpeed = (kaijuVelocity * HORIZONTAL).Magnitude,
		anyCoreUnderAttack = anyCoreUnderAttack,
		ownCoreHealthFraction = if ownCore then ownCore.coreHealthFraction else 1,
		secondsToNextTier = secondsToNextTier,
	}, {
		fastKaijuSpeed = Config.Factories.AiFastKaijuSpeed,
		coreThreatDistance = Config.Factories.AiCoreThreatDistance,
		saveWindowSeconds = Config.Factories.AiSaveWindowSeconds,
	})
end

-- Which of a city's commanders gets what it sends: whoever has the fewest units.
function FactoryService:_neediest(record: FactoryRecord): Player?
	local best: Player?, fewest = nil, math.huge
	for _, player in Players:GetPlayers() do
		if
			PlayerRole.IsHuman(player)
			and player:GetAttribute("AssignedCityId") == record.cityId
		then
			local own = 0
			for _, vehicle in self._vehicles do
				if vehicle.ownerUserId == player.UserId and vehicle.health > 0 then
					own += 1
				end
			end
			if own < fewest then
				best, fewest = player, own
			end
		end
	end
	return best
end

-- The line has nothing to do, so the city builds its commander something for nothing. An
-- order of theirs comes next, whatever is on the line.
function FactoryService:_sendHelp(record: FactoryRecord, help: CityHelp.Help, now: number)
	if now < record.nextSpawnAt + help.UnitSeconds then
		return
	end
	local total = self:_countUnits(record)
	local capacity = UnitContract.Capacity[record.tier]
	local player = if CityHelp.HasRoom(total, capacity) then self:_neediest(record) else nil
	-- No scouts: they would take the place of something that can shoot.
	local unit = if player
		then UnitContract.Get(self:_chooseUnit(record, total, capacity, 0, 0))
		else nil
	if unit then
		table.insert(record.orders, { unit = unit, buyer = player, free = true, sent = true })
		self:_begin(record, now)
	end
end

-- For the last stand --------------------------------------------------------------------

local function isMarching(record: VehicleRecord, now: number): boolean
	return record.health > 0 and record.driver == nil and now < record.marchUntil
end

-- Units of any kind that are alive.
function FactoryService:CountAlive(): number
	local alive = 0
	for _, record in self._vehicles do
		if record.health > 0 then
			alive += 1
		end
	end
	return alive
end

-- Everything on the map that fights and has nobody to answer to belongs to that city now, and
-- goes for the kaiju. What a commander owns stays under their orders.
function FactoryService:MarchAll(cityId: string, seconds: number)
	local now = os.clock()
	local home: FactoryRecord? = nil
	for _, factory in self._factories do
		if factory.cityId == cityId then
			home = factory
		end
	end
	for _, record in self._vehicles do
		if
			record.health <= 0
			or record.driver
			or record.unit.range <= 0
			or Players:GetPlayerByUserId(record.ownerUserId)
		then
			continue
		end
		record.marchUntil = now + seconds
		if home and record.cityId ~= cityId then
			record.cityId = cityId
			record.route = if record.archetype == VehicleContract.Archetype.Tank
				then home.groundRoute
				else {}
			record.routeIndex = 1
		end
	end
end

-- Whether something stands between that place and the kaiju, and between it and the camera of
-- whoever plays the kaiju and looks that way.
function FactoryService:_isHidden(place: Vector3, kaiju: Vector3): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore = {} :: { Instance }
	if self._runtimeFolder then
		table.insert(ignore, self._runtimeFolder)
	end
	local body = KaijuLocator.Character()
	if body then
		table.insert(ignore, body)
	end
	params.FilterDescendantsInstances = ignore
	params.IgnoreWater = true
	local way = (place - kaiju) * HORIZONTAL
	local back = if way.Magnitude > 1 then way.Unit * -70 else Vector3.zero
	for _, eye in { kaiju + Vector3.new(0, 20, 0), kaiju + back + Vector3.new(0, 55, 0) } do
		if not workspace:Raycast(eye, place - eye, params) then
			return false
		end
	end
	return true
end

-- Where one of the first wave sets out: behind a building or a hill close by, or else from the
-- nearest road that is far enough away, on the city's side. `lift` is how high up.
function FactoryService:_placeNear(
	city: WorldPlan.CityPlan,
	kaiju: Vector3,
	commanders: { Vector3 },
	taken: { Vector3 },
	lift: number
): Vector3?
	local near = LastStandRules.Near
	local up = Vector3.new(0, lift, 0)
	local place = LastStandRules.SetOutNear(
		RoadNavigator.NodesNear(kaiju, near.least, near.most, 48),
		kaiju,
		city.center,
		commanders,
		taken,
		function(street: Vector3): boolean
			return self:_isHidden(street + up + Vector3.new(0, 8, 0), kaiju)
		end
	)
	if place then
		return place
	end
	local roads = {} :: { Vector3 }
	for _, road in
		RoadNavigator.NodesNear(
			kaiju,
			LastStandRules.ClearOfKaiju,
			LastStandRules.FarthestRoad,
			math.huge
		)
	do
		if ((road - kaiju) * HORIZONTAL):Dot((city.center - kaiju) * HORIZONTAL) > 0 then
			table.insert(roads, road)
		end
	end
	return LastStandRules.SetOut(roads, kaiju, commanders, taken)
end

-- One more, for nothing, out to meet the kaiju. A tank sets out from a street on that side of
-- the city, where nobody sees it appear, and an aircraft comes up from behind the houses. One
-- of the first wave starts nearer (_placeNear). It works from a factory in ruins as well: these
-- come from all over the island. Returns where it set out.
function FactoryService:March(
	cityId: string,
	unitId: string,
	kaiju: Vector3,
	commanders: { Vector3 },
	seconds: number,
	isFirstWave: boolean
): Vector3?
	local unit, city = UnitContract.Get(unitId), WorldPlan.CityById(cityId)
	local home: FactoryRecord? = nil
	for _, factory in self._factories do
		if factory.cityId == cityId then
			home = factory
		end
	end
	if not unit or not city or not home then
		return nil
	end
	local taken = {} :: { Vector3 }
	for _, record in self._vehicles do
		if record.health > 0 then
			table.insert(taken, record.rootPart.Position)
		end
	end
	local isTank = unit.archetype == VehicleContract.Archetype.Tank
	local lift = if isTank then Config.Factories.TankDriverGroundClearance else MARCH_LIFT
	local street = if isFirstWave
		then self:_placeNear(city, kaiju, commanders, taken, lift)
		else nil
	if not street and isTank then
		street = LastStandRules.SetOut(
			RoadNavigator.NodesNear(city.center, 0, city.radius + PLACE_MARGIN, math.huge),
			kaiju,
			commanders,
			taken
		)
	end
	local at: Vector3? = nil
	if street then
		at = street + Vector3.new(0, lift, 0)
	elseif not isTank then
		local away = (city.center - kaiju) * HORIZONTAL
		local out = if away.Magnitude > 1 then away.Unit else Vector3.zAxis
		at = city.center
			+ out * city.radius * MARCH_BEHIND
			+ out:Cross(Vector3.yAxis) * (home.spawnSequence % 3 - 1) * MARCH_ASIDE
			+ Vector3.new(0, lift, 0)
	end
	local place = if at then CFrame.lookAt(at, Vector3.new(kaiju.X, at.Y, kaiju.Z)) else nil
	local record = self:_spawnVehicle(home, unit, self:_neediest(home), place)
	if not record then
		return nil
	end
	local now = os.clock()
	record.isExtra = true
	record.marchUntil = now + seconds
	record.model:SetAttribute(LastStandRules.Attribute.SetOut, workspace:GetServerTimeNow())
	self._senses:Tell(record.lookout, kaiju, now)
	return record.rootPart.Position
end

-- Says where the kaiju is to all who are looking for it.
function FactoryService:TellMarchers(kaiju: Vector3)
	local now = os.clock()
	for _, record in self._vehicles do
		if isMarching(record, now) then
			self._senses:Tell(record.lookout, kaiju, now)
		end
	end
end

-- Where the first of them is who still has further to go than `near`.
function FactoryService:MarchersAt(kaiju: Vector3, near: number): Vector3?
	local now = os.clock()
	local first: Vector3?, least = nil, math.huge
	for _, record in self._vehicles do
		if isMarching(record, now) then
			local at = record.rootPart.Position
			local distance = ((at - kaiju) * HORIZONTAL).Magnitude
			if distance > near and distance < least then
				first, least = at, distance
			end
		end
	end
	return first
end

function FactoryService:SetHelp(help: CityHelp.Help?, extraRoom: number)
	self._help, self._extraRoom = help, extraRoom
end

-- A commander who moves into a city the computer was running takes its factory on,
-- at the tier it had reached.
function FactoryService:_handOver()
	for _, player in Players:GetPlayers() do
		if not PlayerRole.IsHuman(player) then
			continue
		end
		local cityId = player:GetAttribute("AssignedCityId")
		for _, record in self._factories do
			if record.automatic and record.cityId == cityId then
				record.automatic = false
			end
		end
	end
end

function FactoryService:_deploy(record: FactoryRecord, now: number)
	if
		record.state ~= FactoryContract.State.Captured
		or record.ownerTeam ~= FactoryContract.Team.Human
	then
		return
	end
	if record.making then
		if now >= record.making.readyAt then
			self:_finish(record, now)
		end
		return
	end
	if record.automatic then
		-- It sets its own pace, and what it chooses goes straight on the line.
		if #record.orders == 0 then
			self:_runAutomatically(record, now)
		end
		if #record.orders > 0 then
			self:_begin(record, now)
		end
	elseif #record.orders > 0 then
		if now >= record.nextSpawnAt then
			self:_begin(record, now)
		end
	elseif self._help then
		self:_sendHelp(record, self._help, now)
	end
end

-- The factory that takes this player's orders, if they hold it. Asked for
-- `fallen`, it is the one the kaiju has flattened instead.
function FactoryService:_factoryFor(player: Player, fallen: boolean?): FactoryRecord?
	local cityId = player:GetAttribute("AssignedCityId")
	if type(cityId) ~= "string" or cityId == "" or not PlayerRole.IsHuman(player) then
		return nil
	end
	for _, record in self._factories do
		if
			record.cityId == cityId
			and (
				if fallen
					then record.state == FactoryContract.State.Destroyed
					else record.state == FactoryContract.State.Captured
						and record.ownerTeam == FactoryContract.Team.Human
			)
		then
			return record
		end
	end
	return nil
end

function FactoryService:_openDepot(player: Player)
	local record = self:_factoryFor(player, true)
	if
		not record
		or UnitContract.DepotProblem(self._economyService:GetPoints(player)) ~= nil
		or not self._economyService:TrySpend(player, UnitContract.DepotCost)
	then
		return
	end
	record.depot = true
	record.automatic = false
	record.ownerTeam = FactoryContract.Team.Human
	record.nextSpawnAt = os.clock() + UnitContract.DepotSeconds
	setAttributeIfChanged(record.model, FactoryContract.Attribute.OwnerTeam, record.ownerTeam)
	self:_setTier(record, 1)
	self:_setFactoryState(record, FactoryContract.State.Captured)
	self:_publishShop(record)
end

function FactoryService:_handleUnitAction(player: Player, payload: any)
	if
		type(payload) ~= "table"
		or self._roundService:GetPhase() ~= "Active"
		or not PlayerRole.IsHuman(player)
		or not self._rateLimiter:Allow(player, "unitAction", 0.12)
	then
		return
	end
	if payload.action == UnitContract.Action.Order then
		if
			payload.order == UnitContract.Order.Defend
			or payload.order == UnitContract.Order.Strike
		then
			player:SetAttribute(UnitContract.OrderAttribute, payload.order)
		end
		return
	elseif payload.action == UnitContract.Action.Depot then
		local ruins = self:_factoryFor(player, true)
		if ruins and self:_isAtConsole(player, ruins) then
			self:_openDepot(player)
		end
		return
	end
	local record = self:_factoryFor(player)
	if not record or not self:_isAtConsole(player, record) then
		return
	end
	local points = self._economyService:GetPoints(player)
	if payload.action == UnitContract.Action.Upgrade then
		if UnitContract.UpgradeProblem(record.tier, points) == nil then
			if self._economyService:TrySpend(player, UnitContract.UpgradeCost[record.tier + 1]) then
				self:_setTier(record, record.tier + 1)
			end
		end
	elseif payload.action == UnitContract.Action.Buy then
		local unit = UnitContract.Get(payload.unit)
		if not unit then
			return
		end
		local total, ofKind = self:_countUnits(record, unit.id)
		local problem = UnitContract.BuyProblem(
			unit,
			{ tier = record.tier, units = total, ofKind = ofKind },
			points
		)
		if problem == nil and self._economyService:TrySpend(player, unit.cost) then
			table.insert(record.orders, { unit = unit, buyer = player })
			self:_publishShop(record)
		end
	elseif payload.action == UnitContract.Action.Ride then
		self:_ride(player, record, UnitContract.Get(payload.unit), payload.onlyFree == true)
	elseif payload.action == UnitContract.Action.Weapon then
		local weapon = WeaponContract.Get(payload.weapon)
		if
			weapon
			and (
				WeaponContract.Owns(player, weapon.id)
				or not weapon.isTreasure and self._economyService:TrySpend(player, weapon.cost)
			)
		then
			if weapon.id ~= WeaponContract.Default then
				player:SetAttribute(WeaponContract.OwnedPrefix .. weapon.id, true)
			end
			player:SetAttribute(WeaponContract.EquippedAttribute, weapon.id)
		end
	end
end

-- Buying is done standing in the yard, not from across the island.
function FactoryService:_isAtConsole(player: Player, record: FactoryRecord): boolean
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	-- A fallen commander's body often lies in the yard, but it cannot shop.
	if
		not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or not VehicleContract.IsOnFoot(player)
	then
		return false
	end
	local reach = UnitContract.ConsoleReach + UnitContract.ConsoleGrace
	return (root.Position - record.console).Magnitude <= reach
		or (root.Position - record.station).Magnitude <= reach
end

-- Puts a commander into a unit: the nearest of theirs that is free at once, or a new one
-- as soon as it is built, if they can pay for it.
function FactoryService:_ride(
	player: Player,
	record: FactoryRecord,
	unit: UnitContract.Definition?,
	onlyFree: boolean
)
	if not unit or not table.find(UnitContract.Rides, unit.id) then
		return
	end
	local chosen: VehicleRecord? = nil
	local nearest = math.huge
	for _, vehicle in self._vehicles do
		if vehicle.factoryId == record.id and vehicle.unit.id == unit.id and isFree(vehicle) then
			local distance = (vehicle.rootPart.Position - record.station).Magnitude
			if distance < nearest then
				chosen, nearest = vehicle, distance
			end
		end
	end
	if not chosen and onlyFree then
		-- They were told it was free, so they have not agreed to pay for one.
		return
	end
	if not chosen and ridersOf(record)[player] then
		-- Theirs is on its way, and they have only the one pair of hands.
		return
	end
	if not chosen then
		local total, ofKind = self:_countUnits(record, unit.id)
		local problem = UnitContract.BuyProblem(
			unit,
			{ tier = record.tier, units = total, ofKind = ofKind },
			self._economyService:GetPoints(player)
		)
		if problem == nil and self._economyService:TrySpend(player, unit.cost) then
			-- Somebody is standing there waiting for this one.
			table.insert(record.orders, 1, { unit = unit, buyer = player, rides = true })
			self:_publishShop(record)
		end
		return
	end
	local vehicle = chosen :: VehicleRecord
	if nearest <= STREAM_DISTANCE then
		self:_assignDriver(vehicle, player, true)
		return
	end
	-- It is out in the field, and so is the ground it stands on.
	task.spawn(function()
		pcall(player.RequestStreamAroundAsync, player, vehicle.rootPart.Position, 3)
		if self:_isAtConsole(player, record) then
			self:_assignDriver(vehicle, player, true)
		end
	end)
end

-- A factory that falls takes its unfinished orders with it, but not the money.
function FactoryService:_refundOrders(record: FactoryRecord)
	if record.making then
		table.insert(record.orders, record.making.order)
		record.making = nil
	end
	for _, order in record.orders do
		if order.buyer and not order.free then
			self._economyService:AwardPoints(order.buyer, order.unit.cost)
		end
	end
	table.clear(record.orders)
end

-- Robots and hatchlings, listed once in a step: every unit with nothing to shoot at asks.
function FactoryService:_hostiles(): { any }
	local listed = self._listed
	if not listed then
		local found = {} :: { any }
		for _, entry in self._enemyService:GetTargets() do
			if entry.team ~= PlayerRole.Human then
				table.insert(found, entry)
			end
		end
		self._listed = found
		return found
	end
	return listed
end

function FactoryService:_getVehicleTargets(record: VehicleRecord, range: number): { CombatTarget }
	local targets = getLivingPlayerTargets(record.rootPart.Position, range, record.ownerTeam)
	if record.ownerTeam == FactoryContract.Team.Human then
		for _, entry in self:_hostiles() do
			-- One that fell since the list was made is no target.
			if not entry.character.Parent then
				continue
			end
			local distance = (entry.rootPart.Position - record.rootPart.Position).Magnitude
			if distance <= range then
				table.insert(targets, {
					player = nil,
					character = entry.character,
					humanoid = nil,
					rootPart = entry.rootPart,
					distance = distance,
					entityId = entry.id,
					team = entry.team,
					isYoung = entry.isYoung,
					flies = entry.flies,
					velocity = entry.velocity,
				})
			end
		end
	end
	table.sort(targets, function(a, b)
		return a.distance < b.distance
	end)
	return targets
end

function FactoryService:_hasVehicleLineOfSight(record: VehicleRecord, target: CombatTarget): boolean
	local origin = record.rootPart.Position
		+ (
			if record.archetype == VehicleContract.Archetype.Tank
				then Vector3.new(0, 5.7, 0)
				else Vector3.new(0, -1, 0)
		)
	local offset = target.rootPart.Position - origin
	if offset.Magnitude < 0.1 then
		return true
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { record.model }
	params.IgnoreWater = false
	local result = workspace:Raycast(origin, offset, params)
	return result == nil or result.Instance:IsDescendantOf(target.character)
end

local function isTheKaiju(target: CombatTarget): boolean
	return target.team == PlayerRole.Kaiju and target.humanoid ~= nil
end

-- Whether its crew can see this for themselves. The kaiju they have to have noticed
-- first; robots and hatchlings only have to be in view.
function FactoryService:_canSee(record: VehicleRecord, target: CombatTarget): boolean
	if isTheKaiju(target) then
		local mind = record.lookout.mind
		return mind.state == "Alert" and mind.isVisible
	end
	return self:_hasVehicleLineOfSight(record, target)
end

local function combatTargetHealth(target: CombatTarget): (number, number)
	if target.humanoid then
		return target.humanoid.Health, target.humanoid.MaxHealth
	end
	local enemyHp = target.character:GetAttribute(EnemyContract.Attribute.Health)
	local enemyMax = target.character:GetAttribute(EnemyContract.Attribute.MaxHealth)
	if type(enemyHp) == "number" then
		return enemyHp, if type(enemyMax) == "number" then enemyMax else enemyHp
	end
	return 0, 0
end

function FactoryService:_nearestCoreDistance(position: Vector3): number?
	local nearest = math.huge
	for _, status in self._coreStatuses do
		if status.standing then
			local d = ((position - status.center) * HORIZONTAL).Magnitude
			if d < nearest then
				nearest = d
			end
		end
	end
	return if nearest < math.huge then nearest else nil
end

function FactoryService:_selectVehicleTarget(
	record: VehicleRecord,
	range: number,
	now: number
): CombatTarget?
	local byId: { [string]: CombatTarget } = {}
	local candidates: { UnitTactics.CombatTargetInfo } = {}
	for _, target in self:_getVehicleTargets(record, range) do
		if self:_canSee(record, target) then
			local hp, maxHp = combatTargetHealth(target)
			byId[target.entityId] = target
			table.insert(candidates, {
				id = target.entityId,
				position = target.rootPart.Position,
				velocity = target.rootPart.AssemblyLinearVelocity,
				distance = target.distance,
				health = hp,
				maxHealth = maxHp,
				incomingDamage = self._incomingDamage[target.entityId] or 0,
				isKaiju = isTheKaiju(target),
				distToCore = self:_nearestCoreDistance(target.rootPart.Position),
				isYoung = target.isYoung,
				flies = target.flies,
			})
		end
	end
	local projectileSpeed = if record.archetype == VehicleContract.Archetype.Tank
		then Config.Factories.TankProjectileSpeed
		else Config.Factories.HelicopterProjectileSpeed
	local chosenId = UnitTactics.SelectVehicleTarget(
		record.rootPart.Position,
		range,
		projectileSpeed,
		record.targetEntityId,
		self._squadFocusCounts,
		candidates,
		{
			stickinessBonus = 0.18,
			focusBonus = Config.Factories.SquadFocusBonus,
			overkillPenalty = 0.72,
			-- Whatever flies is a gunship's business, and it is theirs.
			first = if record.unit.id == UnitContract.Units.Gunship.id then "Fliers" else nil,
		}
	)
	local best = if chosenId then byId[chosenId] else nil
	if best then
		record.targetEntityId = best.entityId
		record.targetLastSeenAt = now
		record.lastKnownTargetPosition = best.rootPart.Position
		record.lostLosSince = 0
	elseif record.lostLosSince == 0 then
		record.lostLosSince = now
	end
	return best
end

function FactoryService:_orderFor(record: VehicleRecord): string
	if os.clock() < record.marchUntil then
		return UnitContract.Order.Strike
	end
	local owner = if record.ownerUserId > 0
		then Players:GetPlayerByUserId(record.ownerUserId)
		else nil
	return if owner
			and owner:GetAttribute(UnitContract.OrderAttribute) == UnitContract.Order.Strike
		then UnitContract.Order.Strike
		else UnitContract.Order.Defend
end

function FactoryService:_refreshCoreStatuses(now: number)
	if now < self._nextCoreScanAt then
		return
	end
	self._nextCoreScanAt = now + CORE_SCAN_SECONDS
	table.clear(self._coreStatuses)
	table.clear(self._coreStatusByCity)

	local shares = self._coreShares
	local coreHealthByCity: { [string]: { frac: number, standing: boolean, objective: Vector3? } } =
		{}
	for _, core in if self._getCores then self._getCores() else {} do
		-- The station's while it stands, because that is what is being hit.
		local target = core.power or core
		coreHealthByCity[core.cityId] = {
			frac = if target.maxHealth > 0
				then math.clamp(target.health / target.maxHealth, 0, 1)
				else 1,
			objective = target.position,
			standing = core.state ~= CityCoreContract.State.Destroyed,
		}
	end

	for _, city in WorldPlan.CitiesOf(MapRoster.InPlay().id) do
		local info = coreHealthByCity[city.cityId]
		local status: UnitTactics.AiCityStatus = {
			cityId = city.cityId,
			center = city.center,
			radius = city.radius,
			coreHealthFraction = if info then info.frac else 1,
			objective = if info then info.objective else nil,
			standing = if info then info.standing else true,
		}
		table.insert(self._coreStatuses, status)
		self._coreStatusByCity[city.cityId] = status
		local before = shares[city.cityId]
		shares[city.cityId] = status.coreHealthFraction
		if before and status.standing and status.coreHealthFraction < before - 0.0005 then
			self:_raiseAlarm(status, now)
		end
	end
end

-- What a city is there for is being hit, so all of its units hear of it, wherever they
-- are. In Total Destruction that is the whole city, and they come once much of it is gone.
function FactoryService:_raiseAlarm(status: UnitTactics.AiCityStatus, now: number)
	-- Its guns hear of the first blow in either game: in a NIGHT RAID that is what they wait for.
	self._alarm = { cityId = status.cityId, at = now }
	local fight = self._fight
	local place = status.objective or status.center
	if GameMode.IsRuin() then
		if status.coreHealthFraction > Config.Perception.RuinAlarmShare then
			return
		end
		if fight and fight.placeId == status.cityId then
			place = fight.position
		end
	end
	self._fight = PerceptionRules.NoteFight(fight, status.cityId, place, now, Config.Perception)
	for _, record in self._vehicles do
		if record.health > 0 and record.cityId == status.cityId then
			self._senses:Tell(record.lookout, place, now)
		end
	end
end

-- Whether what this city is there for was hit a moment ago.
function FactoryService:IsAlarmed(cityId: string): boolean
	local alarm: { cityId: string, at: number }? = self._alarm
	return alarm ~= nil
		and alarm.cityId == cityId
		and os.clock() - alarm.at < Config.Perception.FightGapSeconds
end

-- The city or town on this map that somewhere is part of.
local function placeAt(position: Vector3): WorldPlan.CityPlan?
	local mapId = MapRoster.InPlay().id
	for _, city in WorldPlan.CitiesOf(mapId) do
		if ((city.center - position) * HORIZONTAL).Magnitude < city.radius + PLACE_MARGIN then
			return city
		end
	end
	for _, town in WorldPlan.Get().towns do
		if
			town.region == mapId
			and ((town.center - position) * HORIZONTAL).Magnitude < town.radius + PLACE_MARGIN
		then
			return town
		end
	end
	return nil
end

function FactoryService:_noteFight(position: Vector3, now: number)
	local place = placeAt(position)
	if place then
		self._fight =
			PerceptionRules.NoteFight(self._fight, place.cityId, position, now, Config.Perception)
	end
end

-- Something loud has happened there: a building hit or down, a gun smashed, a roar.
function FactoryService:Hear(position: Vector3, reach: number)
	self._senses:Noise(position, reach)
	self:_noteFight(position, os.clock())
end

-- What there is to defend in a city right now.
function FactoryService:_objectiveOf(city: WorldPlan.CityPlan): Vector3
	local status = self._coreStatusByCity[city.cityId]
	return if status and status.objective then status.objective else city.corePosition
end

-- What there is to help: every city, and the town that is being attacked, if it is one.
function FactoryService:_placesToHelp(fight: PerceptionRules.Fight): { UnitTactics.AiCityStatus }
	local places = table.clone(self._coreStatuses)
	if not self._coreStatusByCity[fight.placeId] then
		local town = placeAt(fight.position)
		if town and town.cityId == fight.placeId then
			table.insert(places, {
				cityId = town.cityId,
				center = town.center,
				radius = town.radius,
				coreHealthFraction = 1,
				standing = true,
			})
		end
	end
	return places
end

-- Once an attack has lasted, the nearest cities the computer runs send a unit or two
-- between them to where it was last seen. The rest stay at home.
function FactoryService:_refreshAiReinforcement(now: number)
	if now < self._nextAiReinforceAt then
		return
	end
	self._nextAiReinforceAt = now + AI_REINFORCE_SECONDS
	local before = self._aiReinforce
	self._aiReinforce = {}
	local fight: PerceptionRules.Fight? = self._fight
	if not fight or not PerceptionRules.NeedsHelp(fight, now, Config.Perception) then
		return
	end

	local factories = {} :: { FactoryRecord }
	for _, factory in self._factories do
		if
			factory.automatic
			and factory.state == FactoryContract.State.Captured
			and factory.ownerTeam == FactoryContract.Team.Human
		then
			table.insert(factories, factory)
		end
	end
	table.sort(factories, function(a, b)
		return (a.console - fight.position).Magnitude < (b.console - fight.position).Magnitude
	end)
	local places = self:_placesToHelp(fight)
	local left = Config.Perception.HelpMost
	for _, factory in factories do
		if left <= 0 then
			break
		end
		local wasSent = before[factory.cityId]
		local function isOut(vehicle: VehicleRecord): boolean
			return wasSent ~= nil and wasSent.sendUnits[vehicle.id] == true
		end
		local combatUnits: { VehicleRecord } = {}
		for _, vehicle in self._vehicles do
			if
				vehicle.factoryId == factory.id
				and vehicle.health > 0
				and vehicle.driver == nil
				and vehicle.unit.range > 0
			then
				table.insert(combatUnits, vehicle)
			end
		end
		-- The last of these go first: whoever is on the way already, then gunships, then
		-- the newest tank.
		table.sort(combatUnits, function(a, b)
			if isOut(a) ~= isOut(b) then
				return isOut(b)
			end
			local aGround = a.archetype == VehicleContract.Archetype.Tank
			local bGround = b.archetype == VehicleContract.Archetype.Tank
			if aGround ~= bGround then
				return aGround
			end
			return a.orderIndex < b.orderIndex
		end)
		local unitIds = table.create(#combatUnits) :: { string }
		for index, vehicle in combatUnits do
			unitIds[index] = vehicle.id
		end
		local targetCity, sendUnits = UnitTactics.DecideAiCityReinforcement(
			factory.cityId,
			places,
			fight.position,
			true,
			unitIds,
			Config.Factories.AiHomeGuardCount,
			Config.Factories.AiNeighbourThreatMargin,
			left
		)
		self._aiReinforce[factory.cityId] = {
			targetCityId = targetCity,
			sendUnits = sendUnits,
		}
		for id in sendUnits do
			left -= 1
			self._senses:Tell(self._vehicles[id].lookout, fight.position, now)
		end
	end
end

local function isOpenGround(position: Vector3): boolean
	return WorldPlan.IsOpenCountry(position, 0)
end

function FactoryService:_refreshSquadSlots(kaijuPos: Vector3, now: number)
	local minInterval = if self._squadSlotsDirty then 0.25 else SQUAD_SLOT_SECONDS
	if now - self._nextSquadSlotsAt < minInterval then
		return
	end
	self._nextSquadSlotsAt = now
	self._squadSlotsDirty = false

	local slotUnits: { UnitTactics.SlotUnit } = {}
	local anchorSum = Vector3.zero
	local anchorCount = 0
	for _, record in self._vehicles do
		if
			record.health > 0
			and record.driver == nil
			and record.archetype == VehicleContract.Archetype.Tank
			and record.unit.range > 0
			and record.preservationState == "Fighting"
			and not record.dodgeActive
		then
			local goal = if self:_isInvestigating(record)
				then nil
				else self:_kaijuGoal(record, TANK_DEFENCE_REACH)
			if goal and ((goal - kaijuPos) * HORIZONTAL).Magnitude < SAME_FIGHT_STUDS then
				table.insert(slotUnits, {
					id = record.id,
					position = record.rootPart.Position,
					range = record.unit.range,
					isSiege = record.unit.id == "SiegeTank",
					-- A parked tank's place is where it stands, so the others spread round it.
					currentSlot = if record.holding
						then record.rootPart.Position
						else record.slotPosition,
					slotBlind = not record.holding
						and record.lostLosSince > 0
						and now - record.lostLosSince > 1.5
						and record.slotPosition ~= nil
						and ((record.slotPosition - record.rootPart.Position) * HORIZONTAL).Magnitude
							< 30,
					shotsFired = if record.holding then 0 else record.shotsSinceRelocate,
					orderIndex = record.orderIndex,
				})
				local city = WorldPlan.CityById(record.cityId)
				if city then
					anchorSum += self:_objectiveOf(city)
					anchorCount += 1
				end
			end
		end
	end
	if #slotUnits == 0 then
		return
	end

	local anchorPos = if anchorCount > 0 then anchorSum / anchorCount else slotUnits[1].position
	-- The junctions the squad can reach soonest, not the ones on the far side.
	local shortestRange = math.huge
	for _, unit in slotUnits do
		shortestRange = math.min(shortestRange, unit.range)
	end
	local roadPoints = RoadNavigator.NodesNear(kaijuPos, 135, shortestRange * 0.96, 48)
	local reachOf: { [Vector3]: number } = {}
	for _, point in roadPoints do
		local nearest = math.huge
		for _, unit in slotUnits do
			nearest = math.min(nearest, ((unit.position - point) * HORIZONTAL).Magnitude)
		end
		reachOf[point] = nearest
	end
	table.sort(roadPoints, function(a, b)
		return reachOf[a] < reachOf[b]
	end)
	local candidates: { UnitTactics.SlotCandidate } = {}
	local kaijuBody = KaijuLocator.Character()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local filter: { Instance } = {}
	if self._runtimeFolder then
		table.insert(filter, self._runtimeFolder)
	end
	if kaijuBody then
		table.insert(filter, kaijuBody)
	end
	params.FilterDescendantsInstances = filter
	params.IgnoreWater = true

	-- Cap LOS probes to keep server raycast budget light on iPad/server.
	local losOriginTarget = kaijuPos + Vector3.new(0, 14, 0)
	for index = 1, math.min(#roadPoints, MAX_SLOT_PROBES) do
		local point = roadPoints[index]
		local probeFrom = point + Vector3.new(0, 6, 0)
		local hit = workspace:Raycast(probeFrom, losOriginTarget - probeFrom, params)
		table.insert(candidates, {
			position = point,
			hasLineOfSight = hit == nil,
			roadReachable = true,
		})
	end

	local assigned = UnitTactics.AssignSquadSlots(kaijuPos, anchorPos, slotUnits, candidates, {
		minSeparation = Config.Factories.SlotMinimumSeparation,
		beamCorridorRadians = Config.Factories.SlotBeamCorridorRadians,
		tankMinShare = Config.Factories.TankStandoffMinShare,
		tankMaxShare = Config.Factories.TankStandoffMaxShare,
		siegeMinShare = Config.Factories.SiegeStandoffMinShare,
		siegeMaxShare = Config.Factories.SiegeStandoffMaxShare,
		relocateShots = Config.Factories.SlotRelocateShots,
		isOpenGround = isOpenGround,
	})
	self._squadSlots = assigned
	for id, slotPos in assigned do
		local record = self._vehicles[id]
		if record then
			local shifted = not record.slotPosition
				or ((slotPos - record.slotPosition) * HORIZONTAL).Magnitude > 24
			if record.holding then
				slotPos = record.rootPart.Position
			end
			record.slotPosition = slotPos
			if shifted and record.shotsSinceRelocate >= Config.Factories.SlotRelocateShots then
				record.shotsSinceRelocate = 0
			end
		end
	end
end

-- Units belong to their commander, so they move house with them after an
-- evacuation.
function FactoryService:_followOwner(record: VehicleRecord)
	local owner = if record.ownerUserId > 0
		then Players:GetPlayerByUserId(record.ownerUserId)
		else nil
	local cityId = if owner then owner:GetAttribute("AssignedCityId") else nil
	if type(cityId) ~= "string" or cityId == "" or cityId == record.cityId then
		return
	end
	for _, factory in self._factories do
		if factory.cityId == cityId then
			record.cityId = cityId
			record.route = if record.archetype == VehicleContract.Archetype.Tank
				then factory.groundRoute
				else {}
			record.routeIndex = 1
			return
		end
	end
end

function FactoryService:_updateDodge(
	record: VehicleRecord,
	threat: CombatService.KaijuThreat?,
	now: number
)
	local isAir = record.archetype == VehicleContract.Archetype.Helicopter
	local active, goal, climb, memory = UnitTactics.EvaluateDodge(
		record.rootPart.Position,
		record.unit.id,
		isAir,
		threat,
		record.dodgeMemory,
		now,
		self._random:NextNumber(),
		self._random:NextNumber(),
		self._random:NextNumber(),
		{
			delayMin = Config.Factories.DodgeDelayMinSeconds,
			delayMax = Config.Factories.DodgeDelayMaxSeconds,
			failChance = Config.Factories.DodgeFailChance,
			duration = Config.Factories.DodgeDurationSeconds,
			breakAwayClimb = Config.Factories.GunshipBreakAwayClimb,
		}
	)
	record.dodgeMemory = memory
	record.dodgeActive = active
	record.dodgeGoal = goal
	record.dodgeClimb = climb
end

function FactoryService:_updatePreservation(record: VehicleRecord, kaijuPos: Vector3?, now: number)
	local city = WorldPlan.CityById(record.cityId)
	local cityPos = if city then city.center else record.rootPart.Position
	local corePos = if city then self:_objectiveOf(city) else cityPos
	local coreStatus = self._coreStatusByCity[record.cityId]
	local decision = UnitTactics.DecidePreservation({
		state = record.preservationState,
		stateChangedAt = record.preservationChangedAt,
		healthFraction = if record.maxHealth > 0 then record.health / record.maxHealth else 1,
		unitPos = record.rootPart.Position,
		cityPos = cityPos,
		corePos = corePos,
		coreHealthFraction = if coreStatus then coreStatus.coreHealthFraction else 1,
		kaijuPos = kaijuPos,
		range = math.max(record.unit.range, 200),
		now = now,
	}, {
		enterHealthFraction = Config.Factories.RetreatEnterHealthFraction,
		exitHealthFraction = Config.Factories.RetreatExitHealthFraction,
		minHoldSeconds = Config.Factories.RetreatMinHoldSeconds,
		followCommitDistance = Config.Factories.RetreatFollowCommitDistance,
		followReleaseDistance = Config.Factories.RetreatFollowReleaseDistance,
		coreDangerDistance = Config.Factories.CoreDangerDistance,
		coreSafeDistance = Config.Factories.CoreSafeDistance,
		coreDangerHealthFraction = Config.Factories.CoreDangerHealthFraction,
	})
	if decision.changed then
		record.preservationState = decision.state
		record.preservationChangedAt = now
		self._squadSlotsDirty = true
	end
	record.fallbackGoal = if decision.fallbackGoal
		then self:_repairPoint(record, kaijuPos) or decision.fallbackGoal
		else nil
end

-- The yard of the factory that looks after this unit, unless the kaiju is there.
function FactoryService:_repairPoint(record: VehicleRecord, kaijuPos: Vector3?): Vector3?
	for _, factory in self._factories do
		if
			factory.cityId == record.cityId
			and factory.state == FactoryContract.State.Captured
			and factory.ownerTeam == record.ownerTeam
		then
			local yard = if record.archetype == VehicleContract.Archetype.Tank
				then factory.tankSpawn
				else factory.helicopterSpawn
			if
				yard
				and (
					not kaijuPos
					or ((yard.Position - kaijuPos) * HORIZONTAL).Magnitude
						> Config.Factories.RepairKaijuDistance
				)
			then
				return yard.Position
			end
		end
	end
	return nil
end

-- Mends whatever has made it back to its own factory and is not being shot at,
-- including a tank somebody drove there.
function FactoryService:_repairUnits(now: number)
	if now < self._nextRepairAt then
		return
	end
	self._nextRepairAt = now + REPAIR_SECONDS
	for _, record in self._vehicles do
		local mending = false
		if
			record.health > 0
			and record.health < record.maxHealth
			and now - record.lastDamagedAt > Config.Factories.RepairDelaySeconds
		then
			local yard = self:_repairPoint(record, nil)
			if
				yard
				and ((yard - record.rootPart.Position) * HORIZONTAL).Magnitude
					< Config.Factories.RepairRadius
			then
				mending = true
				record.health = math.min(
					record.maxHealth,
					record.health + record.maxHealth * Config.Factories.RepairShare * REPAIR_SECONDS
				)
				setAttributeIfChanged(
					record.model,
					VehicleContract.Attribute.Health,
					math.round(record.health)
				)
			end
		end
		setAttributeIfChanged(
			record.model,
			VehicleContract.Attribute.Duty,
			if mending
				then VehicleContract.Duty.Repairing
				elseif now < record.fleeUntil then VehicleContract.Duty.Fleeing
				elseif record.preservationState ~= "Fighting" then VehicleContract.Duty.Retreating
				else ""
		)
	end
end

-- Breaks away from a kaiju that is running at this tank, along streets it can
-- reach first. The crew keep shooting over the back. Returns true while fleeing.
function FactoryService:_flee(
	record: VehicleRecord,
	others: { Model },
	dt: number,
	now: number,
	thinking: boolean
): boolean
	local mind = record.lookout.mind
	local kaijuPos, velocity = mind.place, mind.heading
	if not kaijuPos or mind.state ~= "Alert" then
		record.fleeUntil = -math.huge
		return false
	end
	local position = record.rootPart.Position
	local settings = Config.Factories
	local reverseDistance = if record.unit.id == "SiegeTank"
		then settings.SiegeReverseDistance
		else settings.TankReverseDistance
	-- Always further than where the hunt begins, or the tank turns round and is
	-- hunted again at once.
	local safeDistance = math.max(settings.FleeSafeDistance, reverseDistance * FLEE_SAFE_SHARE)
	if now < record.fleeUntil and ((position - kaijuPos) * HORIZONTAL).Magnitude > safeDistance then
		record.fleeUntil = -math.huge
		self._squadSlotsDirty = true
	end
	if
		thinking
		and now - record.fleePlannedAt >= settings.FleeReplanSeconds
		and UnitTactics.IsHunted(position, kaijuPos, velocity, reverseDistance)
	then
		record.fleePlannedAt = now
		local route = UnitTactics.FindEscapeRoute(
			RoadNavigator.Graph(),
			RoadNavigator.Exits(position),
			kaijuPos,
			(velocity * HORIZONTAL).Magnitude,
			record.unit.speed,
			self:_repairPoint(record, kaijuPos)
		)
		if route then
			UnitPilot.SetRoute(record.pilot, route, now)
			record.fleeGoal = route[#route]
			record.fleeUntil = now + settings.FleeSeconds
			record.holding = false
			record.slotPosition = nil
			record.shotsSinceRelocate = 0
		end
	end
	local goal = record.fleeGoal
	if now >= record.fleeUntil or not goal then
		return false
	end
	if UnitPilot.Drive(record.pilot, goal, 10, others, dt, now) then
		record.fleeUntil = -math.huge
		self._squadSlotsDirty = true
	end
	return true
end

-- Tanks that know of the kaiju, but too far from their city to go after it, form up on
-- the side it is on.
function FactoryService:_refreshScreens(now: number)
	if now < self._nextScreenAt then
		return
	end
	self._nextScreenAt = now + SCREEN_SECONDS
	local waiting = {} :: { [string]: { UnitTactics.ScreenUnit } }
	local lastSeen = {} :: { [string]: { place: Vector3, at: number } }
	for _, record in self._vehicles do
		local mind = record.lookout.mind
		local place = mind.place
		if
			record.archetype == VehicleContract.Archetype.Tank
			and record.health > 0
			and not record.driver
			and record.preservationState == "Fighting"
			and mind.state ~= "Patrol"
			and place
			and not self:_kaijuGoal(record, TANK_DEFENCE_REACH)
		then
			local at = math.max(mind.seenAt, mind.stateAt)
			local latest = lastSeen[record.cityId]
			if not latest or at > latest.at then
				lastSeen[record.cityId] = { place = place, at = at }
			end
			local units = waiting[record.cityId] or {}
			waiting[record.cityId] = units
			table.insert(units, {
				id = record.id,
				position = record.rootPart.Position,
				isSiege = record.unit.id == "SiegeTank",
				orderIndex = record.orderIndex,
				currentSlot = record.screenSlot,
			})
		else
			record.screenSlot = nil
		end
	end
	for cityId, units in waiting do
		local city = WorldPlan.CityById(cityId)
		if city then
			local slots = UnitTactics.AssignScreenSlots(
				city.center,
				city.radius,
				lastSeen[cityId].place,
				units,
				RoadNavigator.NodesNear(city.center, 0, city.radius + 60, math.huge),
				Config.Factories.SlotMinimumSeparation
			)
			for _, unit in units do
				self._vehicles[unit.id].screenSlot = slots[unit.id]
			end
		end
	end
end

function FactoryService:_collectScoutSettlements(): { UnitTactics.SearchSettlement }
	local mapId = MapRoster.InPlay().id
	local settlements: { UnitTactics.SearchSettlement } = {}
	for _, city in WorldPlan.CitiesOf(mapId) do
		local status = self._coreStatusByCity[city.cityId]
		table.insert(settlements, {
			id = city.cityId,
			position = city.center,
			isCity = true,
			isStanding = if status then status.standing else true,
		})
	end
	for _, town in WorldPlan.Get().towns do
		if town.region ~= mapId then
			continue
		end
		table.insert(settlements, {
			id = town.cityId,
			position = town.center,
			isCity = false,
			isStanding = true,
		})
	end
	return settlements
end

-- Last sighting, whether it is in view, which way it was going and how long ago. A
-- commander's scout is told what is on the commander's map, as finding the kaiju is what
-- they built it for. A city's own goes by what it has seen or heard itself.
function FactoryService:_scoutReport(
	record: VehicleRecord,
	now: number
): (Vector3?, boolean, Vector3, number)
	if record.ownerUserId > 0 then
		return self._intelService:GetTracking()
	end
	local mind = record.lookout.mind
	return mind.place, mind.state == "Alert", mind.heading, math.max(0, now - mind.seenAt)
end

function FactoryService:_steerScout(
	record: VehicleRecord,
	ignore: { Instance },
	dt: number,
	now: number,
	thinking: boolean
)
	local position: Vector3 = record.rootPart.Position
	local lastSeen, spotted, kaijuVelocity, seenAgo = self:_scoutReport(record, now)
	local hurtRecently = (now - record.lastDamagedAt) < Config.Factories.ScoutHurtMemorySeconds

	if record.dodgeActive and record.dodgeGoal then
		UnitPilot.FlyTo(
			record.pilot,
			record.dodgeGoal,
			SCOUT_CLEARANCE + record.dodgeClimb,
			nil,
			ignore,
			dt
		)
		return
	end
	if record.preservationState ~= "Fighting" and record.fallbackGoal then
		UnitPilot.FlyTo(record.pilot, record.fallbackGoal, SCOUT_CLEARANCE + 24, nil, ignore, dt)
		return
	end

	-- Count sibling scouts so orbits and search targets split cleanly.
	local scoutIndex, totalScouts = 1, 0
	local otherGoals: { Vector3 } = {}
	for _, other in self._vehicles do
		if other.health > 0 and other.unit.id == "Scout" then
			totalScouts += 1
			if other.orderIndex < record.orderIndex then
				scoutIndex += 1
			end
			if other ~= record and other.searchGoal then
				table.insert(otherGoals, other.searchGoal)
			end
		end
	end

	local orbit = UnitTactics.ComputeScoutOrbit(
		record.unit.sight,
		scoutIndex,
		totalScouts,
		hurtRecently,
		SCOUT_CLEARANCE,
		{
			standoffShare = Config.Factories.ScoutStandoffShare,
			hurtStandoffShare = Config.Factories.ScoutHurtStandoffShare,
			searchGoalSpacing = Config.Factories.ScoutSearchGoalSpacing,
		}
	)

	if lastSeen and spotted then
		record.searchGoal = nil
		record.scoutSearchId = nil
		table.clear(record.scoutVisited)
		-- Join the circle at the nearest point and follow it round: cutting across to a set
		-- place on it would fly the scout straight over the kaiju. Every other one goes the
		-- opposite way, so a pair does not stay together.
		local offset = (position - lastSeen) * HORIZONTAL
		local bearing = if offset.Magnitude > 1
			then math.atan2(offset.Z, offset.X)
			else orbit.bearingOffset
		if math.abs(offset.Magnitude - orbit.radius) < orbit.radius * 0.25 then
			bearing += SCOUT_ORBIT_STEP * (if scoutIndex % 2 == 0 then -1 else 1)
		end
		local standPos = lastSeen
			+ Vector3.new(math.cos(bearing), 0, math.sin(bearing)) * orbit.radius
		UnitPilot.FlyTo(record.pilot, standPos, orbit.clearance, lastSeen, ignore, dt)
		return
	end

	if lastSeen then
		local arrived = record.searchGoal ~= nil
			and ((record.searchGoal - position) * HORIZONTAL).Magnitude < 165
		if arrived and record.scoutSearchId then
			record.scoutVisited[record.scoutSearchId] = now
		end
		record.lookout.hasArrived = arrived
		if not record.searchGoal or arrived or thinking then
			if not record.searchGoal or arrived then
				local goal, goalId = UnitTactics.ChooseScoutSearchGoal(
					position,
					lastSeen,
					kaijuVelocity,
					seenAgo,
					self:_collectScoutSettlements(),
					otherGoals,
					record.scoutVisited,
					now,
					{ searchGoalSpacing = Config.Factories.ScoutSearchGoalSpacing }
				)
				record.searchGoal = goal
				record.scoutSearchId = goalId
			end
		end
		if record.searchGoal then
			UnitPilot.FlyTo(record.pilot, record.searchGoal, orbit.clearance, nil, ignore, dt)
			return
		end
	end

	record.searchGoal = nil
	record.scoutSearchId = nil
	local city = WorldPlan.CityById(record.cityId)
	UnitPilot.Fly(record.pilot, {
		center = if city then city.center else position,
		radius = orbit.radius * 0.65,
		clearance = orbit.clearance,
	}, ignore, dt)
end

-- Where this unit believes the kaiju is, if it is its business to go there: near its own
-- city, on the way to help another, or under orders to attack. With those orders and
-- nothing seen yet, it sets out for the last sighting on its commander's map.
function FactoryService:_kaijuGoal(record: VehicleRecord, reach: number): Vector3?
	local mind = record.lookout.mind
	local place = if mind.state == "Patrol" then nil else mind.place
	local isStrike = self:_orderFor(record) == UnitContract.Order.Strike
	if place then
		local reinforce = self._aiReinforce[record.cityId]
		if isStrike or (reinforce and reinforce.sendUnits[record.id]) then
			return place
		end
		-- Told to defend, nobody runs after a kaiju that has had enough.
		local kaiju = KaijuLocator.Character()
		if kaiju and RetreatRules.IsPrey(kaiju:GetAttribute(RetreatRules.Attribute)) then
			reach = math.min(reach, TANK_DEFENCE_REACH)
		end
		local city = WorldPlan.CityById(record.cityId)
		if city and ((place - city.center) * HORIZONTAL).Magnitude < city.radius + reach then
			return place
		end
	end
	if isStrike then
		local lastSeen = self._intelService:Get()
		return lastSeen
	end
	return nil
end

-- It has a place to look at, but has not found the kaiju there yet.
function FactoryService:_isInvestigating(record: VehicleRecord): boolean
	local state = record.lookout.mind.state
	return state == "Curious" or state == "Searching"
end

function FactoryService:_spotToLookAt(record: VehicleRecord, goal: Vector3): Vector3
	return PerceptionRules.SearchSpot(record.lookout.mind, record.orderIndex, Config.Perception)
		or goal
end

-- Where the ones who are fighting the kaiju see it, by whoever saw it last.
function FactoryService:_frontLine(): Vector3?
	local place: Vector3? = nil
	local seenAt = -math.huge
	local hasStrikers = false
	for _, record in self._vehicles do
		if record.health > 0 and record.driver == nil then
			local mind = record.lookout.mind
			if mind.state == "Alert" and mind.place and mind.seenAt > seenAt then
				place, seenAt = mind.place, mind.seenAt
			end
			hasStrikers = hasStrikers or self:_orderFor(record) == UnitContract.Order.Strike
		end
	end
	if not place and hasStrikers then
		place = self._intelService:Get()
	end
	return place
end

function FactoryService:_steerGunship(
	record: VehicleRecord,
	target: CombatTarget?,
	ignore: { Instance },
	dt: number,
	now: number,
	thinking: boolean
)
	if record.dodgeActive and record.dodgeGoal then
		UnitPilot.FlyTo(
			record.pilot,
			record.dodgeGoal,
			record.gunshipPass.passClearance + record.dodgeClimb,
			nil,
			ignore,
			dt
		)
		return
	end
	if record.preservationState ~= "Fighting" and record.fallbackGoal then
		UnitPilot.FlyTo(
			record.pilot,
			record.fallbackGoal,
			GUNSHIP_CLEARANCE + 24,
			if target then target.rootPart.Position else nil,
			ignore,
			dt
		)
		return
	end

	local goal = self:_kaijuGoal(record, GUNSHIP_DEFENCE_REACH)
	if goal and self:_isInvestigating(record) then
		record.gunshipPlan = nil
		local position: Vector3 = record.rootPart.Position
		local spot = self:_spotToLookAt(record, goal)
		local offset = (position - spot) * HORIZONTAL
		-- Stops in the air to stare at something it is not sure of yet.
		local isStaring = record.lookout.mind.isVisible
		UnitPilot.FlyTo(
			record.pilot,
			if isStaring or offset.Magnitude < GUNSHIP_LOOK_FROM
				then position
				else spot + offset.Unit * GUNSHIP_LOOK_FROM,
			GUNSHIP_CLEARANCE + (record.orderIndex % 3) * 10,
			spot,
			ignore,
			dt
		)
		record.lookout.hasArrived = offset.Magnitude < Config.Perception.AircraftArrival
		return
	end
	if goal then
		if thinking or not record.gunshipPlan then
			local plan, nextState = UnitTactics.StepGunshipPass(
				record.rootPart.Position,
				goal,
				record.unit.range,
				record.orderIndex,
				record.gunshipPass,
				now,
				self._random:NextNumber(),
				self._random:NextNumber(),
				{
					passSeconds = Config.Factories.GunshipPassSeconds,
					breakAwaySeconds = Config.Factories.GunshipBreakAwaySeconds,
					clearanceMin = Config.Factories.GunshipClearanceMin,
					clearanceMax = Config.Factories.GunshipClearanceMax,
					breakAwayClimb = Config.Factories.GunshipBreakAwayClimb,
				}
			)
			record.gunshipPass = nextState
			record.gunshipPlan = plan
		end
		local activePlan = record.gunshipPlan :: UnitTactics.GunshipFlightPlan
		local face = if target then target.rootPart.Position else activePlan.face
		local leg = UnitTactics.SkirtPoint(
			record.rootPart.Position,
			activePlan.goal,
			goal,
			Config.Factories.GunshipKeepOut
		)
		UnitPilot.FlyTo(record.pilot, leg, activePlan.clearance, face, ignore, dt)
		return
	end

	record.gunshipPlan = nil
	local city = WorldPlan.CityById(record.cityId)
	local flight: UnitPilot.Flight = {
		center = if city then city.center else record.rootPart.Position,
		-- Each on a circle of its own.
		radius = if city
			then city.radius * (0.45 + 0.17 * (record.orderIndex % 3))
			else GUNSHIP_ORBIT,
		clearance = GUNSHIP_CLEARANCE + (record.orderIndex % 3) * 10,
		face = if target then target.rootPart.Position else nil,
	}
	UnitPilot.Fly(record.pilot, flight, ignore, dt)
end

function FactoryService:_collectStrikeAllyPositions(record: VehicleRecord): { Vector3 }
	local allies: { Vector3 } = {}
	for _, other in self._vehicles do
		if
			other ~= record
			and other.health > 0
			and other.driver == nil
			and other.archetype == VehicleContract.Archetype.Tank
			and other.ownerUserId == record.ownerUserId
			and other.preservationState == "Fighting"
			and self:_orderFor(other) == UnitContract.Order.Strike
		then
			table.insert(allies, other.rootPart.Position)
		end
	end
	return allies
end

-- Drives over to look at a spot, and stops to stare at anything it is not sure of yet.
function FactoryService:_tankLooks(
	record: VehicleRecord,
	spot: Vector3,
	others: { Model },
	dt: number,
	now: number
)
	record.holding = false
	record.slotPosition = nil
	record.shouldRally = false
	if record.lookout.mind.isVisible then
		UnitPilot.Face(record.pilot, spot, others, dt)
		return
	end
	-- It may not be able to get any nearer than the end of the street.
	record.lookout.hasArrived =
		UnitPilot.Drive(record.pilot, spot, Config.Perception.TankArrival, others, dt, now)
	if record.lookout.hasArrived then
		UnitPilot.Face(record.pilot, spot, others, dt)
	end
end

function FactoryService:_steerTank(
	record: VehicleRecord,
	target: CombatTarget?,
	others: { Model },
	dt: number,
	now: number,
	thinking: boolean
)
	if record.dodgeActive and record.dodgeGoal then
		UnitPilot.Drive(record.pilot, record.dodgeGoal, 14, others, dt, now)
		return
	end
	if self:_flee(record, others, dt, now, thinking) then
		return
	end

	local goal = self:_kaijuGoal(record, TANK_DEFENCE_REACH)
	if not goal and now < record.parkedUntil then
		-- It waits there for its commander, for as long as there is nothing to shoot at.
		return
	end
	if record.preservationState ~= "Fighting" and record.fallbackGoal then
		-- All the way into the yard, not only back to town: that is where it is mended.
		-- Several may be in there at once, so anywhere inside will do.
		local parked = UnitPilot.Drive(
			record.pilot,
			record.fallbackGoal,
			Config.Factories.RepairRadius * 0.6,
			others,
			dt,
			now
		)
		if parked and goal then
			UnitPilot.Face(record.pilot, goal, others, dt)
		end
		return
	end

	if goal and self:_isInvestigating(record) then
		self:_tankLooks(record, self:_spotToLookAt(record, goal), others, dt, now)
		return
	end

	if goal then
		local isSiege = record.unit.id == "SiegeTank"
		if thinking then
			local hasLos = target ~= nil and target.team == PlayerRole.Kaiju
			record.holding = now >= record.scootUntil
				and UnitTactics.ShouldHoldAndFire(
					record.rootPart.Position,
					goal,
					record.unit.range,
					isSiege,
					hasLos,
					record.holding,
					{
						tankMaxShare = Config.Factories.TankStandoffMaxShare,
						siegeMaxShare = Config.Factories.SiegeStandoffMaxShare,
					}
				)
			-- Shoot and scoot, but only when something is shooting back.
			if
				record.holding
				and record.shotsSinceRelocate >= Config.Factories.SlotRelocateShots
				and now - record.lastDamagedAt < Config.Factories.TankUnderFireSeconds
				-- With the kaiju on a core, every shot counts more than the tank does.
				and (self:_nearestCoreDistance(goal) or math.huge)
					> Config.Factories.LastStandDistance
			then
				record.holding = false
				record.scootUntil = now + Config.Factories.TankScootSeconds
			end
			local lostSeconds = if not hasLos and record.lostLosSince > 0
				then now - record.lostLosSince
				else 0
			if
				not record.holding
				and UnitTactics.ShouldRelocateSlot(
					record.rootPart.Position,
					record.slotPosition,
					goal,
					record.unit.range,
					isSiege,
					record.shotsSinceRelocate,
					hasLos,
					lostSeconds,
					{
						relocateShots = Config.Factories.SlotRelocateShots,
						tankReverseDistance = Config.Factories.TankReverseDistance,
						siegeReverseDistance = Config.Factories.SiegeReverseDistance,
					}
				)
			then
				self._squadSlotsDirty = true
			end

			if self:_orderFor(record) == UnitContract.Order.Strike then
				local allies = self:_collectStrikeAllyPositions(record)
				local shouldRally, rallyPoint = UnitTactics.DecideStrikeRally(
					record.rootPart.Position,
					goal,
					allies,
					record.rallyStartedAt,
					now,
					{
						maxWaitSeconds = Config.Factories.StrikeRallyMaxWaitSeconds,
						rallyDistance = Config.Factories.StrikeRallyDistance,
						rallyRadius = Config.Factories.StrikeRallyRadius,
					}
				)
				record.shouldRally = shouldRally
				record.rallyPoint = rallyPoint
				-- One wait per advance: clearing this here would start another at once.
				if shouldRally and not record.rallyStartedAt then
					record.rallyStartedAt = now
				end
			else
				record.shouldRally = false
				record.rallyStartedAt = nil
			end
		end

		local slotPos = if record.holding
			then record.rootPart.Position
			else record.slotPosition or goal
		local move = UnitTactics.DecideTankMovement(
			record.rootPart.Position,
			slotPos,
			goal,
			isSiege,
			record.shouldRally and not record.holding,
			record.rallyPoint,
			{
				tankReverseDistance = Config.Factories.TankReverseDistance,
				siegeReverseDistance = Config.Factories.SiegeReverseDistance,
			}
		)
		if move.mode == "Reverse" then
			UnitPilot.Reverse(record.pilot, move.destination, goal, others, dt)
		elseif move.mode == "Hold" then
			UnitPilot.Face(record.pilot, goal, others, dt)
		elseif move.mode == "Rally" then
			if UnitPilot.Drive(record.pilot, move.destination, 28, others, dt, now) then
				UnitPilot.Face(record.pilot, goal, others, dt)
			end
		else
			UnitPilot.Drive(record.pilot, move.destination, 16, others, dt, now)
		end
		return
	end

	record.shouldRally = false
	record.rallyStartedAt = nil
	record.holding = false
	local screenSlot = record.screenSlot
	if screenSlot then
		local place = record.lookout.mind.place
		if UnitPilot.Drive(record.pilot, screenSlot, 18, others, dt, now) and place then
			UnitPilot.Face(record.pilot, place, others, dt)
		end
		return
	end
	-- On patrol round the city, with a stop at each junction to look about.
	local node = record.route[record.routeIndex]
	if not node or now < record.patrolPauseUntil then
		return
	end
	if
		UnitPilot.Drive(
			record.pilot,
			node.Position,
			Config.Factories.RouteArrivalDistance * 3,
			others,
			dt,
			now
		)
	then
		record.routeIndex = (record.routeIndex - 1 + record.patrolStep) % #record.route + 1
		record.patrolPauseUntil = now
			+ self._random:NextNumber(
				Config.Perception.PatrolPauseMinSeconds,
				Config.Perception.PatrolPauseMaxSeconds
			)
	end
end

function FactoryService:_setVehicleAim(record: VehicleRecord, targetPosition: Vector3)
	setAttributeIfChanged(record.model, VehicleContract.Attribute.AimTargetPosition, targetPosition)
	local turret = record.aimPart
	-- An aircraft points its whole body, which is the pilot's job.
	if not turret or record.archetype ~= VehicleContract.Archetype.Tank then
		return
	end
	local offset = targetPosition - turret.Position
	local barrel = record.barrelPart
	if not barrel or offset.Magnitude <= 0.01 then
		return
	end
	local turretFrame, barrelFrame = VehicleAim.Pose(
		turret.Position,
		turret.Size,
		barrel.Size,
		VehicleAim.Direction(turret.Position, targetPosition)
	)
	turret.CFrame = turretFrame
	barrel.CFrame = barrelFrame
end

-- What a tank's driver has their sights on. The shell goes to that very spot, not
-- merely off in its direction.
function FactoryService:_drivenAim(record: VehicleRecord): Vector3
	local from, point = record.rootPart.Position, record.controlAimPoint
	local reach = record.unit.range * SIGHTS_REACH
	local distance = if point then (point - from).Magnitude else 0
	return if point
			and distance > SIGHTS_TOO_NEAR
			and distance <= reach
		then point
		else from + record.controlAimDirection * reach
end

function FactoryService:_showBullet(
	from: { id: string, model: Model, ownerTeam: string },
	origin: Vector3,
	path: Vector3,
	sourceCharacter: Model?,
	rounds: number?
)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	-- The pilot sits in front of the gun.
	params.FilterDescendantsInstances = { from.model, sourceCharacter :: any }
	local hit = workspace:Raycast(origin, path, params)
	if from.ownerTeam == FactoryContract.Team.Human then
		hit = self._enemyService:FirstInPath(origin, path, hit) or hit
	end
	self._effectRemote:FireAllClients({
		phase = "Hitscan",
		effect = "Chain",
		vehicleId = from.id,
		ownerTeam = from.ownerTeam,
		origin = origin,
		target = if hit then hit.Position else origin + path,
		-- One at a time, or a burst when there is no number.
		rounds = rounds,
	})
end

-- One round from the nose of a jet that a commander flies (JetService). It hits and pays like
-- what they fire from a gunship. Says whether it was fired.
function FactoryService:FireBullet(shot: {
	id: string,
	sourceId: string,
	source: Model,
	pilot: Player,
	origin: Vector3,
	velocity: Vector3,
	life: number,
	damage: number,
	kaijuShare: number,
}): boolean
	if dictionaryCount(self._projectiles) >= Config.Factories.MaximumActiveProjectiles then
		return false
	end
	local character = shot.pilot.Character
	self:_showBullet(
		{ id = shot.sourceId, model = shot.source, ownerTeam = FactoryContract.Team.Human },
		shot.origin,
		shot.velocity * shot.life,
		character,
		1
	)
	self._projectiles[shot.id] = {
		id = shot.id,
		sourceId = shot.sourceId,
		sourceModel = shot.source,
		position = shot.origin,
		velocity = shot.velocity,
		damage = shot.damage,
		kaijuShare = shot.kaijuShare,
		kind = VehicleContract.Attack.HelicopterBullet,
		burst = 0,
		heavy = false,
		isPassing = true,
		ownerTeam = FactoryContract.Team.Human,
		ownerUserId = shot.pilot.UserId,
		sourceCharacter = character,
		targetEntityId = nil,
		expiresAt = os.clock() + shot.life,
	}
	return true
end

function FactoryService:_launchProjectileAt(
	record: VehicleRecord,
	targetPosition: Vector3,
	now: number,
	sourceCharacter: Model?,
	targetEntityId: string?
)
	if dictionaryCount(self._projectiles) >= Config.Factories.MaximumActiveProjectiles then
		return
	end
	local isTank = record.archetype == VehicleContract.Archetype.Tank
	local origin = if isTank and record.barrelPart
		then record.barrelPart.Position
			+ record.barrelPart.CFrame.LookVector * (record.barrelPart.Size.Z * 0.5)
		else record.rootPart.Position + Vector3.new(0, -1, 0)
	local speed = if isTank
		then Config.Factories.TankProjectileSpeed
		else Config.Factories.HelicopterProjectileSpeed
	local offset = targetPosition - origin
	if offset.Magnitude < 1 then
		return
	end
	local kind = if isTank
		then VehicleContract.Attack.CannonShell
		else VehicleContract.Attack.HelicopterBullet
	record.attackSequence += 1
	local id = `{record.id}:shot:{record.attackSequence}`
	record.lastShotAt = now
	setAttributeIfChanged(record.model, VehicleContract.Attribute.AttackKind, kind)
	setAttributeIfChanged(
		record.model,
		VehicleContract.Attribute.AttackSequence,
		record.attackSequence
	)
	local velocity = if isTank
		then ShellArc.Shoot(origin, targetPosition, speed)
		else offset.Unit * speed
	local lifetime = if isTank
		then Config.Factories.TankProjectileLifetimeSeconds
		else Config.Factories.HelicopterProjectileLifetimeSeconds
	if isTank then
		self._effectRemote:FireAllClients({
			phase = "Launch",
			projectileId = id,
			effect = "CannonShell",
			ownerTeam = record.ownerTeam,
			origin = origin,
			velocity = velocity,
			lifetime = lifetime,
		})
	else
		self:_showBullet(record, origin, velocity * lifetime, sourceCharacter)
	end
	local damage = record.unit.damage
		* (
			if not sourceCharacter
				then 1
				elseif isTank then Config.Factories.TankDriverDamageMultiplier
				else Config.Factories.GunshipDamageMultiplier
		)
	self._projectiles[id] = {
		id = id,
		sourceId = record.id,
		sourceModel = record.model,
		position = origin,
		velocity = velocity,
		-- A commander's own aim is worth more than the crew's.
		damage = damage,
		kaijuShare = UnitContract.KaijuShare[record.unit.tier] or 1,
		kind = kind,
		burst = SHELL_BURST_STUDS * record.unit.scale ^ 2,
		heavy = isTank and record.unit.id == "SiegeTank",
		ownerTeam = record.ownerTeam,
		ownerUserId = record.ownerUserId,
		sourceCharacter = sourceCharacter,
		targetEntityId = targetEntityId,
		expiresAt = now + lifetime,
	}
	if targetEntityId and targetEntityId ~= "" then
		self._incomingDamage[targetEntityId] = (self._incomingDamage[targetEntityId] or 0) + damage
	end
end

function FactoryService:_launchProjectile(record: VehicleRecord, target: CombatTarget, now: number)
	local isTank = record.archetype == VehicleContract.Archetype.Tank
	local origin = if isTank and record.barrelPart
		then record.barrelPart.Position
			+ record.barrelPart.CFrame.LookVector * (record.barrelPart.Size.Z * 0.5)
		else record.rootPart.Position + Vector3.new(0, -1, 0)
	local speed = if isTank
		then Config.Factories.TankProjectileSpeed
		else Config.Factories.HelicopterProjectileSpeed
	local targetPosition = UnitTactics.PredictIntercept(
		origin,
		target.rootPart.Position,
		(if isTank then nil else target.velocity) or target.rootPart.AssemblyLinearVelocity,
		speed,
		Config.Factories.VehicleMaximumLeadSeconds
	)
	if target.isYoung and not isTank then
		-- A crew hits something that small when it is close, and mostly misses far off.
		local off = (targetPosition - origin).Magnitude
			* math.tan(math.rad(Config.Factories.GunshipCrewSpreadDegrees))
		targetPosition += self._random:NextUnitVector() * off * self._random:NextNumber()
	end
	self:_setVehicleAim(record, targetPosition)
	self:_launchProjectileAt(record, targetPosition, now, nil, target.entityId)
	record.shotsSinceRelocate += 1
end

-- Flown by hand: goes where the pilot pushes, whatever way it is facing, with
-- enough weight to feel like tonnes of helicopter.
-- Takes the driver's word for where their vehicle is, as far as it can be true.
function FactoryService:_adoptPose(record: VehicleRecord, player: Player, pose: any, now: number)
	if now < record.stunnedUntil then
		-- Standing still earns it no headstart for afterwards.
		record.allowance = VehicleDrive.NewAllowance(now)
		return
	end
	if not MathValidation.IsFiniteCFrame(pose) then
		return
	end
	local claimed = pose :: CFrame
	local current = record.model:GetPivot()
	local accepted = VehicleDrive.Check(
		{
			kind = if record.archetype == VehicleContract.Archetype.Helicopter
				then "Gunship"
				else "Tank",
			speed = record.unit.speed,
		},
		record.allowance,
		current.Position,
		claimed.Position,
		now,
		VehicleDrive.Params({ record.model, player.Character :: any })
	)
	if accepted then
		record.model:PivotTo(
			CFrame.new(accepted) * CFrame.Angles(0, VehicleDrive.YawOf(claimed.LookVector), 0)
		)
	elseif now - record.resetAt > VEHICLE_RESET_SECONDS then
		record.resetAt = now
		-- Changes even when it is sent back to the same place twice.
		record.model:SetAttribute(
			VehicleDrive.ResetAttribute,
			current + Vector3.new(0, (now % 1) * 0.01, 0)
		)
	end
end

function FactoryService:SetMissileLauncher(launch: (order: any) -> boolean)
	self._launchMissile = launch
end

-- A pair from under the stub wings, if they are loaded. They fly to wherever
-- `follow` says for as long as it says anything.
function FactoryService:_launchPair(
	record: VehicleRecord,
	now: number,
	reload: number,
	goal: Vector3,
	follow: () -> Vector3?,
	pilot: Player?
)
	if
		record.archetype ~= VehicleContract.Archetype.Helicopter
		or not self._launchMissile
		or now - record.lastMissileAt < reload
	then
		return
	end
	record.lastMissileAt = now
	local frame = record.model:GetPivot()
	for _, side in { -1, 1 } do
		record.missileSequence += 1
		self._launchMissile({
			id = `{record.id}:missile:{record.missileSequence}`,
			source = record.model,
			origin = (frame * CFrame.new(side * 6, -2.5, -4)).Position,
			direction = MissileFlight.LaunchDirection(goal - frame.Position, side, 0.07),
			goal = goal,
			follow = follow,
			profile = if pilot then GUNSHIP_MISSILE else CREW_MISSILE,
			ownerTeam = if pilot then PlayerRole.Human else record.ownerTeam,
			ownerUserId = if pilot then pilot.UserId else record.ownerUserId,
			pilot = pilot,
		})
	end
end

-- Steered by the pilot's sights.
function FactoryService:_fireMissiles(record: VehicleRecord, player: Player, now: number)
	self:_launchPair(
		record,
		now,
		Config.Factories.GunshipMissileSeconds,
		record.controlAimPoint
			or record.rootPart.Position + record.controlAimDirection * record.unit.range,
		function(): Vector3?
			return if record.driver == player then record.controlAimPoint else nil
		end,
		player
	)
end

-- With nobody at the stick, the crew sends a pair after a kaiju now and then.
function FactoryService:_crewMissiles(record: VehicleRecord, target: CombatTarget, now: number)
	if target.team ~= PlayerRole.Kaiju or not target.humanoid then
		return
	end
	local root, humanoid = target.rootPart, target.humanoid
	self:_launchPair(
		record,
		now,
		Config.Factories.GunshipCrewMissileSeconds,
		root.Position,
		function(): Vector3?
			return if root.Parent and humanoid.Health > 0 then root.Position else nil
		end
	)
end

function FactoryService:_stepDrivenTank(record: VehicleRecord, now: number)
	local driver = record.driver
	local character = driver and driver.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local seat = record.driverSeat
	if
		not driver
		or not PlayerRole.IsHuman(driver)
		or not humanoid
		or humanoid.Health <= 0
		or not seat
		or seat.Occupant ~= humanoid
	then
		self:_releaseDriver(record, false)
		return
	end
	if now < record.stunnedUntil then
		return
	end
	-- The driver's device moves it (see VehicleDrive); here it only takes aim.
	if record.archetype == VehicleContract.Archetype.Helicopter then
		setAttributeIfChanged(
			record.model,
			VehicleContract.Attribute.AimTargetPosition,
			record.controlAimPoint
				or record.rootPart.Position + record.controlAimDirection * record.unit.range
		)
	else
		self:_setVehicleAim(record, self:_drivenAim(record))
	end
	setAttributeIfChanged(
		record.model,
		VehicleContract.Attribute.State,
		VehicleContract.State.PlayerControlled
	)
end

function FactoryService:_handleVehicleControl(player: Player, payload: any)
	if type(payload) ~= "table" or self._roundService:GetPhase() ~= "Active" then
		return
	end
	local action = payload.action
	local vehicleId = payload.vehicleId
	local sequence = payload.sequence
	if
		type(action) ~= "string"
		or type(vehicleId) ~= "string"
		or #vehicleId > 128
		or not isFiniteNumber(sequence)
		or sequence % 1 ~= 0
		or sequence < 1
	then
		return
	end
	local record = self._vehicles[vehicleId]
	if
		not record
		or record.driver ~= player
		or record.health <= 0
		or record.ownerTeam ~= FactoryContract.Team.Human
		or sequence <= record.controlSequence
		or sequence > record.controlSequence + 64
		or player:GetAttribute(VehicleContract.PlayerAttribute) ~= record.id
	then
		return
	end
	if action == VehicleContract.ControlAction.Exit then
		record.controlSequence = sequence
		-- Nobody climbs out of a kaiju's fist, or in mid-throw. They wriggle (GrabService).
		if not GrabTarget.IsTaken(record.model) then
			self:_releaseDriver(record, true)
		end
		return
	end
	local aimDirection = normalizedDirection(payload.aimDirection)
	if not aimDirection then
		return
	end
	local now = os.clock()
	local aimPoint = payload.aimPoint
	if
		MathValidation.IsFiniteVector3(aimPoint)
		and (aimPoint - record.rootPart.Position).Magnitude <= Config.Combat.AimQueryRange * 1.5
	then
		record.controlAimPoint = aimPoint
	end
	if action == VehicleContract.ControlAction.Input then
		if
			now - record.lastControlRequestAt
			< Config.Factories.VehicleControlMinimumIntervalSeconds
		then
			return
		end
		self:_adoptPose(record, player, payload.pose, now)
		record.controlAimDirection = aimDirection
		record.lastControlRequestAt = now
		record.controlSequence = sequence
		return
	end
	if now < record.stunnedUntil then
		return
	end
	if action == VehicleContract.ControlAction.Missile then
		record.controlSequence = sequence
		record.controlAimDirection = aimDirection
		self:_fireMissiles(record, player, now)
		return
	end
	if action == VehicleContract.ControlAction.Fire then
		if
			now - record.lastFireRequestAt
			< Config.Factories.VehicleFireRequestMinimumIntervalSeconds
		then
			return
		end
		record.lastFireRequestAt = now
		record.controlSequence = sequence
		if
			now - record.lastShotAt
			>= record.unit.fireInterval * Config.Factories.TankDriverIntervalMultiplier
		then
			record.controlAimDirection = aimDirection
			local targetPosition = self:_drivenAim(record)
			self:_setVehicleAim(record, targetPosition)
			self:_launchProjectileAt(record, targetPosition, now, player.Character)
		end
	end
end

local function isTargetStillValid(target: CombatTarget?, origin: Vector3, range: number): boolean
	if not target or not target.rootPart.Parent or not target.character.Parent then
		return false
	end
	if target.humanoid and target.humanoid.Health <= 0 then
		return false
	end
	return (target.rootPart.Position - origin).Magnitude <= range
end

-- Away from what frightened it, still facing it, and not a shot meanwhile.
function FactoryService:_backAway(
	record: VehicleRecord,
	field: { ground: { Model }, ignore: { Instance } },
	dt: number
)
	local from = record.flinchFrom
	local goal = RoarRules.BackTo(from, record.rootPart.Position)
	if record.archetype == VehicleContract.Archetype.Tank then
		UnitPilot.Reverse(record.pilot, goal, from, field.ground, dt)
	else
		UnitPilot.FlyTo(
			record.pilot,
			goal,
			if record.unit.range <= 0
				then SCOUT_CLEARANCE
				else GUNSHIP_CLEARANCE + (record.orderIndex % 3) * 10,
			from,
			field.ignore,
			dt
		)
	end
end

function FactoryService:_stepVehicle(
	record: VehicleRecord,
	field: { ground: { Model }, ignore: { Instance } },
	threat: CombatService.KaijuThreat?,
	dt: number,
	now: number
)
	if record.health <= 0 or not record.model.Parent then
		return
	end
	if record.driver then
		self:_stepDrivenTank(record, now)
		return
	end
	if now < record.stunnedUntil then
		return
	end
	if now < record.flinchUntil then
		self:_backAway(record, field, dt)
		return
	end
	self:_followOwner(record)
	self._senses:Look(record.lookout, now)
	local mind = record.lookout.mind
	if mind.state == "Alert" and mind.isVisible and mind.place then
		self:_noteFight(mind.place, now)
	end
	-- Dodge evaluation is pure math (zero raycasts), so running it at 10 Hz gives
	-- crisp human-like 0.4..0.8 s reaction timing. Nobody dodges what they have not seen
	-- coming.
	self:_updateDodge(record, if mind.state == "Patrol" then nil else threat, now)

	local thinking = now >= record.nextThinkAt
	if thinking then
		record.nextThinkAt = now
			+ self._random:NextNumber(
				Config.Factories.DecisionIntervalMinSeconds,
				Config.Factories.DecisionIntervalMaxSeconds
			)
		self:_updatePreservation(record, if mind.state == "Patrol" then nil else mind.place, now)
	end

	if record.unit.range <= 0 then
		self:_steerScout(record, field.ignore, dt, now, thinking)
		return
	end

	local target = record.cachedTarget
	if
		thinking
		or not isTargetStillValid(target, record.rootPart.Position, record.unit.range)
		or (target and isTheKaiju(target) and not self:_canSee(record, target))
	then
		target = self:_selectVehicleTarget(record, record.unit.range, now)
		record.cachedTarget = target
	end

	if record.archetype == VehicleContract.Archetype.Tank then
		self:_steerTank(record, target, field.ground, dt, now, thinking)
	else
		self:_steerGunship(record, target, field.ignore, dt, now, thinking)
	end
	if target then
		setAttributeIfChanged(
			record.model,
			VehicleContract.Attribute.State,
			VehicleContract.State.Engaging
		)
		setAttributeIfChanged(
			record.model,
			VehicleContract.Attribute.TargetUserId,
			if target.player then target.player.UserId else 0
		)
		setAttributeIfChanged(
			record.model,
			VehicleContract.Attribute.TargetEntityId,
			target.entityId
		)
		self:_setVehicleAim(record, target.rootPart.Position)
		if now - record.lastShotAt >= record.unit.fireInterval then
			self:_launchProjectile(record, target, now)
		end
		self:_crewMissiles(record, target, now)
	else
		setAttributeIfChanged(
			record.model,
			VehicleContract.Attribute.State,
			VehicleContract.State.Advancing
		)
		if now - record.targetLastSeenAt > Config.Factories.VehicleTargetMemorySeconds then
			record.targetEntityId = ""
			record.lastKnownTargetPosition = nil
			setAttributeIfChanged(record.model, VehicleContract.Attribute.TargetUserId, 0)
			setAttributeIfChanged(record.model, VehicleContract.Attribute.TargetEntityId, "")
		end
	end
end

function FactoryService:_finishProjectile(
	id: string,
	projectile: ProjectileRecord,
	result: RaycastResult?
)
	self._projectiles[id] = nil
	if projectile.kind == VehicleContract.Attack.CannonShell then
		self._effectRemote:FireAllClients({
			phase = if result then "Impact" else "Expire",
			projectileId = id,
			effect = "CannonShell",
			position = if result then result.Position else projectile.position,
			radius = projectile.burst,
		})
	end
	if not result then
		return
	end
	local hit = result.Instance
	local player, humanoid = findPlayerFromPart(hit)
	local role = if player then PlayerRole.Get(player) else nil
	if
		player
		and humanoid
		and role
		and isHostileToPlayer(projectile.ownerTeam, role)
		and humanoid.Health > 0
	then
		if role == PlayerRole.Kaiju then
			self:_hurtKaiju(humanoid, projectile, result)
		else
			humanoid:TakeDamage(projectile.damage)
		end
		return
	end
	local _, aiHumanoid = KaijuLocator.AiFromPart(hit)
	if aiHumanoid and isHostileToPlayer(projectile.ownerTeam, PlayerRole.Kaiju) then
		self:_hurtKaiju(aiHumanoid, projectile, result)
		return
	end
	local enemyId = findStringAttributeFromAncestor(hit, EnemyContract.Attribute.Id)
	if enemyId and projectile.ownerTeam == FactoryContract.Team.Human then
		self._enemyService:Damage(enemyId, projectile.damage, creditFor(projectile))
	elseif projectile.kind == VehicleContract.Attack.CannonShell then
		self:_splash(projectile, result.Position)
	end
end

-- A shell that lands beside something still counts for part of a hit.
function FactoryService:_splash(projectile: ProjectileRecord, position: Vector3)
	if projectile.ownerTeam ~= FactoryContract.Team.Human then
		return
	end
	local kaiju = KaijuLocator.Character()
	local humanoid = if kaiju then kaiju:FindFirstChildOfClass("Humanoid") else nil
	if kaiju and humanoid and humanoid.Health > 0 then
		local hull = kaiju:FindFirstChild("KaijuContactHull")
		local nearest = if hull and hull:IsA("BasePart")
			then hull:GetClosestPointOnSurface(position)
			else kaiju:GetPivot().Position
		if (nearest - position).Magnitude <= projectile.burst then
			self:_hurtKaiju(humanoid, projectile, nil)
		end
	end
	for _, target in self._enemyService:GetTargets() do
		if
			target.team ~= FactoryContract.Team.Human
			and (target.rootPart.Position - position).Magnitude <= projectile.burst
		then
			self._enemyService:Damage(
				target.id,
				projectile.damage * Config.Factories.TankSplashShare,
				creditFor(projectile)
			)
		end
	end
end

function FactoryService:_stepProjectiles(dt: number, now: number)
	for id, projectile in self._projectiles do
		if now >= projectile.expiresAt or not projectile.sourceModel.Parent then
			self:_finishProjectile(id, projectile, nil)
			continue
		end
		local displacement = projectile.velocity * dt
		if projectile.kind == VehicleContract.Attack.CannonShell then
			displacement += ShellArc.Gravity * (dt * dt / 2)
			projectile.velocity += ShellArc.Gravity * dt
		end
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local filter = { projectile.sourceModel }
		if projectile.sourceCharacter then
			table.insert(filter, projectile.sourceCharacter)
		end
		params.FilterDescendantsInstances = filter
		params.IgnoreWater = false
		local result = workspace:Raycast(projectile.position, displacement, params)
		if
			projectile.kind == VehicleContract.Attack.HelicopterBullet
			and projectile.ownerTeam == FactoryContract.Team.Human
		then
			result = self._enemyService:FirstInPath(projectile.position, displacement, result)
				or result
		end
		if result then
			self:_finishProjectile(id, projectile, result)
		else
			projectile.position += displacement
		end
	end
end

function FactoryService:GetTargets(): { any }
	local targets = {}
	for _, record in self._vehicles do
		if record.health > 0 and record.model:IsDescendantOf(workspace) then
			table.insert(targets, {
				id = record.id,
				team = record.ownerTeam,
				character = record.model,
				rootPart = record.rootPart,
				userId = 0,
			})
		end
	end
	return targets
end

function FactoryService:GetRegisteredFactoryCount(): number
	return dictionaryCount(self._factories)
end

function FactoryService:GetActiveVehicleCount(): number
	return dictionaryCount(self._vehicles)
end

function FactoryService:GetActiveProjectileCount(): number
	return dictionaryCount(self._projectiles)
end

function FactoryService:Stun(vehicleId: string, seconds: number)
	local record = self._vehicles[vehicleId]
	if not record or record.health <= 0 then
		return
	end
	record.stunnedUntil = math.max(record.stunnedUntil, os.clock() + seconds)
	setAttributeIfChanged(
		record.model,
		VehicleContract.Attribute.StunnedUntil,
		workspace:GetServerTimeNow() + record.stunnedUntil - os.clock()
	)
end

-- A kaiju has roared there. Whatever the computer drives and has its eyes on it holds its fire
-- and backs away. Somebody at the wheel makes up their own mind.
function FactoryService:Flinch(from: Vector3, reach: number, seconds: number)
	local now = os.clock()
	for _, record in self._vehicles do
		if
			record.health > 0
			and not record.driver
			and record.ownerTeam == FactoryContract.Team.Human
			and record.lookout.mind.isVisible
			and RoarRules.IsInReach(from, record.rootPart.Position, reach)
			-- The one in its fist is not going anywhere.
			and not GrabTarget.IsTaken(record.model)
		then
			record.flinchUntil = now + seconds
			record.flinchFrom = from
		end
	end
end

function FactoryService:Damage(
	vehicleId: string,
	amount: number,
	_attacker: Player?,
	bitAt: Vector3?
): boolean
	local record = self._vehicles[vehicleId]
	if not record or record.health <= 0 or amount <= 0 or amount ~= amount then
		return false
	end
	record.health = math.max(0, record.health - amount)
	record.lastDamagedAt = os.clock()
	record.parkedUntil = -math.huge
	if bitAt then
		self._senses:Tell(record.lookout, bitAt, record.lastDamagedAt)
	else
		self._senses:Hit(record.lookout, record.lastDamagedAt)
	end
	setAttributeIfChanged(record.model, VehicleContract.Attribute.Health, record.health)
	if record.health <= 0 then
		self._senses:Remove(vehicleId)
		self._senses:Noise(record.rootPart.Position, Config.Perception.HearWreck)
		self:_disconnectVehicle(record)
		if record.ownerTeam == FactoryContract.Team.Human and self._callbacks then
			self._callbacks.onVehicleDestroyed(record.model)
		end
		setAttributeIfChanged(
			record.model,
			VehicleContract.Attribute.State,
			VehicleContract.State.Defeated
		)
		CollectionService:RemoveTag(record.model, VehicleContract.Tag)
		-- Clients bring it down and blow it up; see VehicleCrash.
		for _, descendant in record.model:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.CanQuery = false
			end
		end
		task.delay(VehicleContract.WreckSeconds, function()
			if self._vehicles[vehicleId] == record then
				self._vehicles[vehicleId] = nil
				record.model:Destroy()
			end
		end)
	end
	return true
end

function FactoryService:_clearRuntime()
	for id in self._projectiles do
		self._effectRemote:FireAllClients({ phase = "Expire", projectileId = id })
	end
	table.clear(self._projectiles)
	table.clear(self._squadSlots)
	table.clear(self._aiReinforce)
	table.clear(self._squadFocusCounts)
	table.clear(self._incomingDamage)
	table.clear(self._coreShares)
	self._fight = nil
	self._alarm = nil
	self._senses:Clear()
	self._intelService:ReportWatchers("Units", 0, 0)
	self._squadSlotsDirty = true
	for id, record in self._vehicles do
		self._vehicles[id] = nil
		self:_disconnectVehicle(record)
		record.model:Destroy()
	end
	if self._runtimeFolder then
		self._runtimeFolder:Destroy()
		self._runtimeFolder = nil
	end
end

-- Tells every map where the units are, near or far.
function FactoryService:_reportField()
	local intel = KaijuIntel.Folder()
	local units = if intel then intel:FindFirstChild(KaijuIntel.UnitsName) else nil
	if not units then
		return
	end
	local seen = {} :: { [string]: boolean }
	for _, record in self._vehicles do
		if record.health > 0 then
			local key = string.gsub(record.id, "%W", "_")
			local position = record.rootPart.Position
			seen[key] = true
			units:SetAttribute(
				key,
				`{record.unit.id}|{record.ownerUserId}|{math.round(position.X)}|{math.round(
					position.Z
				)}`
			)
		end
	end
	for key in units:GetAttributes() do
		if not seen[key] then
			units:SetAttribute(key, nil)
		end
	end
end

-- Units that can report the kaiju, for the intel service.
function FactoryService:GetLookouts(): { { name: string, position: Vector3, sight: number } }
	local lookouts = {}
	for _, record in self._vehicles do
		if record.health > 0 and record.ownerTeam == FactoryContract.Team.Human then
			table.insert(lookouts, {
				name = UnitContract.Label(record.unit, MapRoster.InPlay().id),
				position = record.rootPart.Position,
				sight = record.unit.sight,
			})
		end
	end
	return lookouts
end

function FactoryService:_step(dt: number, now: number)
	self._listed = nil
	local threat = CombatService.GetActiveThreat()
	self._senses:Begin(threat, now)
	self:_refreshCoreStatuses(now)
	self:_refreshAiReinforcement(now)
	self:_handOver()
	for _, record in self._factories do
		if
			not record.depot
			and record.linkedStructure
			and record.linkedStructure:GetAttribute(DestructibleContract.Attribute.State)
				== "Collapsed"
		then
			self:_refundOrders(record)
			self:_setFactoryState(record, FactoryContract.State.Destroyed)
		else
			self:_updateCapture(record, dt)
			self:_deploy(record, now)
		end
		self:_publishShop(record)
	end

	table.clear(self._squadFocusCounts)
	table.clear(self._incomingDamage)
	for _, projectile in self._projectiles do
		local tid = projectile.targetEntityId
		if tid and tid ~= "" then
			self._incomingDamage[tid] = (self._incomingDamage[tid] or 0) + projectile.damage
		end
	end

	local field = { ground = {} :: { Model }, ignore = {} :: { Instance } }
	if self._runtimeFolder then
		table.insert(field.ignore, self._runtimeFolder)
	end
	local kaiju = KaijuLocator.Character()
	if kaiju then
		table.insert(field.ignore, kaiju)
	end
	for _, record in self._vehicles do
		if record.health > 0 then
			if record.targetEntityId ~= "" then
				self._squadFocusCounts[record.targetEntityId] = (
					self._squadFocusCounts[record.targetEntityId] or 0
				) + 1
			end
			if record.archetype == VehicleContract.Archetype.Tank then
				table.insert(field.ground, record.model)
			end
		end
	end

	local front = self:_frontLine()
	if front then
		self:_refreshSquadSlots(front, now)
	end
	self:_refreshScreens(now)
	self:_repairUnits(now)
	for _, record in self._vehicles do
		self:_stepVehicle(record, field, threat, dt, now)
	end
	self._intelService:ReportWatchers("Units", self._senses:Count())
	if now >= self._nextFieldReportAt then
		self._nextFieldReportAt = now + FIELD_REPORT_SECONDS
		self:_reportField()
	end
	self:_stepProjectiles(dt, now)
end

function FactoryService:Start()
	self._enemyService:RegisterTargetProvider("FactoryVehicles", self)
	for _, player in Players:GetPlayers() do
		player:SetAttribute(VehicleContract.PlayerAttribute, "")
	end
	local staleRuntime = workspace:FindFirstChild(FactoryContract.RuntimeFolderName, true)
	if staleRuntime and staleRuntime:IsA("Folder") then
		staleRuntime:Destroy()
	end
	for _, instance in CollectionService:GetTagged(FactoryContract.Tag) do
		self:_register(instance)
	end
	table.insert(
		self._connections,
		CollectionService:GetInstanceAddedSignal(FactoryContract.Tag):Connect(function(instance)
			self:_register(instance)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerAdded:Connect(function(player)
			player:SetAttribute(VehicleContract.PlayerAttribute, "")
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._rateLimiter:ClearPlayer(player)
			for _, vehicle in self._vehicles do
				if vehicle.driver == player then
					self:_releaseDriver(vehicle, false)
				end
			end
		end)
	)
	table.insert(
		self._connections,
		self._vehicleControlRemote.OnServerEvent:Connect(function(player, payload)
			self:_handleVehicleControl(player, payload)
		end)
	)
	table.insert(
		self._connections,
		self._unitActionRemote.OnServerEvent:Connect(function(player, payload)
			self:_handleUnitAction(player, payload)
		end)
	)
	table.insert(
		self._connections,
		CollectionService:GetInstanceRemovedSignal(FactoryContract.Tag):Connect(function(instance)
			self:_unregister(instance)
		end)
	)
	self._heartbeat = RunService.Heartbeat:Connect(function(dt)
		local phase = self._roundService:GetPhase()
		if phase ~= self._lastRoundPhase then
			self._lastRoundPhase = phase
			if phase ~= "Active" then
				for _, vehicle in self._vehicles do
					if vehicle.driver then
						self:_releaseDriver(vehicle, false)
					end
				end
			end
			if phase == "Countdown" then
				self:ClearRound()
			end
		end
		if phase ~= "Active" then
			self._accumulator = 0
			return
		end
		self._accumulator += dt
		if self._accumulator < Config.Factories.SampleIntervalSeconds then
			return
		end
		local sampleDt = self._accumulator
		self._accumulator = 0
		self:_step(sampleDt, os.clock())
	end)
end

-- Takes the last round's units off the island and gives every factory back.
function FactoryService:ClearRound()
	self:_clearRuntime()
	self:_reportField()
	for _, player in Players:GetPlayers() do
		player:SetAttribute(UnitContract.OrderAttribute, UnitContract.Order.Defend)
		player:SetAttribute(WeaponContract.EquippedAttribute, WeaponContract.Default)
		for _, weapon in WeaponContract.Order do
			player:SetAttribute(WeaponContract.OwnedPrefix .. weapon.id, nil)
		end
	end
	self:SetHelp(nil, 0)
	for _, record in self._factories do
		self:_resetFactory(record)
	end
end

function FactoryService:ActivateForAiDefence(isDefended: (cityId: string) -> boolean)
	for _, record in self._factories do
		if record.state == FactoryContract.State.Destroyed or not isDefended(record.cityId) then
			continue
		end
		if record.ownerTeam == FactoryContract.Team.Human then
			-- Its commander has left; the factory carries on without orders.
			if not record.automatic then
				record.making = nil
				table.clear(record.orders)
				record.automatic = true
				record.automaticSince = os.clock()
				record.nextSpawnAt = os.clock() + 1.5
			end
		else
			self:_take(record)
			record.automatic = true
			record.automaticSince = os.clock()
			record.nextSpawnAt = os.clock() + 1.5
		end
	end
end

function FactoryService:Stop()
	if self._heartbeat then
		self._heartbeat:Disconnect()
		self._heartbeat = nil
	end
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self._enemyService:UnregisterTargetProvider("FactoryVehicles")
	self:_clearRuntime()
	table.clear(self._factories)
	table.clear(self._factoryIds)
end

return FactoryService
