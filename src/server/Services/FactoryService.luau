--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local FactoryContract = require(ReplicatedStorage.Shared.FactoryContract)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local PropKit = require(ReplicatedStorage.Shared.World.PropKit)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

-- How big a shell's burst looks. Its damage is only ever a direct hit.
local SHELL_BURST_STUDS = 11

type VehicleArchetype = "Tank" | "Helicopter"

type FactoryRecord = {
	model: Model,
	id: string,
	initialOwnerTeam: string,
	ownerTeam: string,
	state: string,
	spawnProfile: string,
	spawnInterval: number,
	captureRadius: number,
	captureSeconds: number,
	captureProgress: number,
	captureTeam: string,
	spawnSequence: number,
	nextSpawnAt: number,
	linkedStructure: Model?,
	captureZone: BasePart?,
	tankSpawn: BasePart?,
	helicopterSpawn: BasePart?,
	groundRoute: { BasePart },
	airRoute: { BasePart },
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
	controlThrottle: number,
	controlSteer: number,
	controlAimDirection: Vector3,
	controlSequence: number,
	lastControlAt: number,
	lastControlRequestAt: number,
	lastFireRequestAt: number,
	archetype: VehicleArchetype,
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
	lastProgressPosition: Vector3,
	lastProgressAt: number,
}

type Callbacks = {
	getKaijuDamageMultiplier: () -> number,
	onKaijuDamaged: (player: Player, damage: number) -> (),
	onVehicleDestroyed: () -> (),
}

type ProjectileRecord = {
	id: string,
	sourceModel: Model,
	position: Vector3,
	velocity: Vector3,
	damage: number,
	kind: string,
	ownerTeam: string,
	sourceCharacter: Model?,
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
}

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

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = true
	part.CastShadow = true
	part.Parent = parent
	return part
end

-- Swaps in a generated mesh when it has loaded; otherwise the plain part stays.
local function meshPart(parent: Instance, prop: string, name: string, scale: number): MeshPart?
	local part = PropKit.Clone(prop, scale)
	if part then
		part.Name = name
		part.CanQuery = true
		part.CastShadow = true
		part.Parent = parent
	end
	return part
end

local TANK_SCALE = 1.65
local HELICOPTER_SCALE = 1.7

local function makeVehicleProxy(archetype: VehicleArchetype): (
	Model,
	BasePart,
	BasePart?,
	BasePart?,
	VehicleSeat?,
	ProximityPrompt?
)
	local model = Instance.new("Model")
	model.Name = `{archetype}Proxy`
	local root = makePart(
		model,
		"VehicleRoot",
		Vector3.new(1, 1, 1),
		Color3.new(),
		Enum.Material.SmoothPlastic
	)
	root.Transparency = 1
	local aimPart: BasePart? = nil
	local barrelPart: BasePart? = nil
	local driverSeat: VehicleSeat? = nil
	local driverPrompt: ProximityPrompt? = nil
	if archetype == VehicleContract.Archetype.Tank then
		local hull = makePart(
			model,
			"Hull",
			Vector3.new(12, 4, 18),
			Color3.fromRGB(63, 83, 55),
			Enum.Material.Metal
		)
		hull.CFrame = CFrame.new(0, 2.5, 0)
		local tracksLeft = makePart(
			model,
			"LeftTrack",
			Vector3.new(3, 3, 20),
			Color3.fromRGB(32, 35, 32),
			Enum.Material.DiamondPlate
		)
		tracksLeft.CFrame = CFrame.new(-6, 1.5, 0)
		local tracksRight = tracksLeft:Clone()
		tracksRight.Name = "RightTrack"
		tracksRight.CFrame = CFrame.new(6, 1.5, 0)
		tracksRight.Parent = model
		local turret = makePart(
			model,
			"Turret",
			Vector3.new(7, 3, 8),
			Color3.fromRGB(72, 94, 61),
			Enum.Material.Metal
		)
		turret.CFrame = CFrame.new(0, 5.5, 0)
		local barrel = makePart(
			model,
			VehicleContract.Authoring.BarrelName,
			Vector3.new(1.4, 1.4, 12),
			Color3.fromRGB(48, 58, 45),
			Enum.Material.Metal
		)
		barrel.CFrame = CFrame.new(0, 5.7, -8)
		aimPart = turret
		barrelPart = barrel
		local hullMesh = meshPart(model, "TankHull", "Hull", TANK_SCALE)
		local turretMesh = meshPart(model, "TankTurret", "Turret", TANK_SCALE)
		local barrelMesh =
			meshPart(model, "TankBarrel", VehicleContract.Authoring.BarrelName, TANK_SCALE)
		if hullMesh and turretMesh and barrelMesh then
			hullMesh.CFrame = CFrame.new(0, hullMesh.Size.Y / 2, 0)
			turretMesh.CFrame = CFrame.new(0, hullMesh.Size.Y + turretMesh.Size.Y * 0.36, 0.6)
			barrelMesh.CFrame = turretMesh.CFrame
				* CFrame.new(0, 0, -(turretMesh.Size.Z + barrelMesh.Size.Z) / 2 + 1)
			for _, plain in { hull, tracksLeft, tracksRight, turret, barrel } do
				plain:Destroy()
			end
			aimPart = turretMesh
			barrelPart = barrelMesh
		end

		local seat = Instance.new("VehicleSeat")
		seat.Name = VehicleContract.Authoring.DriverSeatName
		seat.Size = Vector3.new(3.5, 1, 3.5)
		seat.CFrame = CFrame.new(0, 6.2, 3.1)
		seat.Transparency = 1
		seat.Anchored = true
		seat.CanCollide = false
		seat.CanTouch = false
		seat.CanQuery = false
		seat.CastShadow = false
		seat.HeadsUpDisplay = false
		seat.Disabled = true
		seat.Parent = model
		driverSeat = seat

		local prompt = Instance.new("ProximityPrompt")
		prompt.Style = Enum.ProximityPromptStyle.Custom
		prompt.Name = VehicleContract.Authoring.DriverPromptName
		prompt.ActionText = "Drive Tank"
		prompt.ObjectText = "Allied Tank"
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = Config.Factories.TankDriverEntryDistance
		prompt.RequiresLineOfSight = false
		prompt.Enabled = false
		prompt.Parent = seat
		driverPrompt = prompt
	else
		local body = makePart(
			model,
			"Fuselage",
			Vector3.new(8, 6, 17),
			Color3.fromRGB(54, 67, 75),
			Enum.Material.Metal
		)
		body.CFrame = CFrame.new(0, 0, 0)
		local tail = makePart(
			model,
			"Tail",
			Vector3.new(2.5, 2.5, 14),
			Color3.fromRGB(47, 58, 65),
			Enum.Material.Metal
		)
		tail.CFrame = CFrame.new(0, 1, 14)
		local rotor = makePart(
			model,
			"Rotor",
			Vector3.new(28, 0.35, 2),
			Color3.fromRGB(28, 31, 34),
			Enum.Material.Metal
		)
		rotor.CFrame = CFrame.new(0, 5, 0)
		local skids = makePart(
			model,
			"Skids",
			Vector3.new(10, 0.5, 12),
			Color3.fromRGB(28, 31, 34),
			Enum.Material.Metal
		)
		skids.CFrame = CFrame.new(0, -4, 1)
		aimPart = body
		local bodyMesh = meshPart(model, "HeliBody", "Fuselage", HELICOPTER_SCALE)
		if bodyMesh then
			body:Destroy()
			tail:Destroy()
			skids:Destroy()
			bodyMesh.CFrame = CFrame.new(0, -1, 0)
			rotor.CFrame = CFrame.new(0, bodyMesh.Size.Y / 2 - 0.4, -1)
			aimPart = bodyMesh
		end
		local crossRotor = rotor:Clone()
		crossRotor.CFrame = rotor.CFrame * CFrame.Angles(0, math.pi / 2, 0)
		crossRotor.Parent = model
	end
	model.PrimaryPart = root
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = DestructibleContract.DamageHitboxCollisionGroup
		end
	end
	return model, root, aimPart, barrelPart, driverSeat, driverPrompt
end

function FactoryService.new(
	roundService: any,
	enemyService: any,
	vehicleControlRemote: RemoteEvent,
	effectRemote: RemoteEvent
)
	local self = setmetatable({}, FactoryService)
	self._roundService = roundService
	self._enemyService = enemyService
	self._vehicleControlRemote = vehicleControlRemote
	-- Shells are drawn by the same client code that draws the guns' shells.
	self._effectRemote = effectRemote
	self._factories = {} :: { [Model]: FactoryRecord }
	self._factoryIds = {} :: { [string]: Model }
	self._vehicles = {} :: { [string]: VehicleRecord }
	self._projectiles = {} :: { [string]: ProjectileRecord }
	self._connections = {} :: { RBXScriptConnection }
	self._heartbeat = nil :: RBXScriptConnection?
	self._accumulator = 0
	self._lastRoundPhase = roundService:GetPhase()
	self._runtimeFolder = nil :: Folder?
	self._callbacks = nil :: Callbacks?
	return self
end

function FactoryService:SetCallbacks(callbacks: Callbacks)
	self._callbacks = callbacks
end

function FactoryService:_hurtKaiju(humanoid: Humanoid, projectile: ProjectileRecord)
	local callbacks: Callbacks? = self._callbacks
	local damage = projectile.damage
		* (if callbacks then callbacks.getKaijuDamageMultiplier() else 1)
	humanoid:TakeDamage(damage)
	-- A shell fired by a commander at the wheel counts for that commander.
	local driver = if projectile.sourceCharacter
		then Players:GetPlayerFromCharacter(projectile.sourceCharacter)
		else nil
	if callbacks and driver then
		callbacks.onKaijuDamaged(driver, damage)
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

function FactoryService:_resetFactory(record: FactoryRecord)
	record.ownerTeam = record.initialOwnerTeam
	record.captureProgress = 0
	record.captureTeam = FactoryContract.Team.Neutral
	record.spawnSequence = 0
	record.nextSpawnAt = os.clock() + 2
	setAttributeIfChanged(record.model, FactoryContract.Attribute.OwnerTeam, record.ownerTeam)
	setAttributeIfChanged(record.model, FactoryContract.Attribute.CaptureTeam, record.captureTeam)
	setAttributeIfChanged(record.model, FactoryContract.Attribute.CaptureProgress, 0)
	setAttributeIfChanged(record.model, FactoryContract.Attribute.SpawnSequence, 0)
	self:_setFactoryState(record, FactoryContract.State.Operational)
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
	local spawnProfile = instance:GetAttribute(FactoryContract.Attribute.SpawnProfile)
	if
		type(id) ~= "string"
		or id == ""
		or self._factoryIds[id] ~= nil
		or not FactoryContract.IsTeam(ownerTeam)
		or not FactoryContract.IsSpawnProfile(spawnProfile)
	then
		warn(`[FactoryService] Rejected malformed or duplicate factory {instance:GetFullName()}`)
		return
	end
	local linkedStructureId = instance:GetAttribute(FactoryContract.Attribute.LinkedStructureId)
	local record: FactoryRecord = {
		model = instance,
		id = id,
		initialOwnerTeam = ownerTeam,
		ownerTeam = ownerTeam,
		state = FactoryContract.State.Operational,
		spawnProfile = spawnProfile,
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
		linkedStructure = if type(linkedStructureId) == "string"
			then findLinkedStructure(linkedStructureId)
			else nil,
		captureZone = findNamedPart(instance, FactoryContract.Authoring.CaptureZoneName),
		tankSpawn = findNamedPart(instance, FactoryContract.Authoring.TankSpawnName),
		helicopterSpawn = findNamedPart(instance, FactoryContract.Authoring.HelicopterSpawnName),
		groundRoute = collectRoute(instance, FactoryContract.Authoring.GroundRouteName),
		airRoute = collectRoute(instance, FactoryContract.Authoring.AirRouteName),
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
	for _, node in record.airRoute do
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
end

function FactoryService:_syncDriverPrompt(record: VehicleRecord)
	if record.driverPrompt then
		record.driverPrompt.Enabled = record.health > 0
			and record.archetype == VehicleContract.Archetype.Tank
			and record.ownerTeam == FactoryContract.Team.Human
			and record.driver == nil
	end
end

function FactoryService:_releaseDriver(record: VehicleRecord, moveBesideTank: boolean)
	local driver = record.driver
	record.driver = nil
	record.controlThrottle = 0
	record.controlSteer = 0
	record.lastControlAt = -math.huge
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
	end
	local character = driver.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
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
				end
			end)
		end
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

function FactoryService:_assignDriver(record: VehicleRecord, player: Player)
	if
		record.driver
		or record.health <= 0
		or self._roundService:GetPhase() ~= "Active"
		or record.ownerTeam ~= FactoryContract.Team.Human
		or record.archetype ~= VehicleContract.Archetype.Tank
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
		or (rootPart.Position - record.driverSeat.Position).Magnitude
			> Config.Factories.TankDriverEntryDistance + 2
	then
		return
	end

	self:_releasePlayerFromOtherVehicle(player, record)
	record.driver = player
	record.controlThrottle = 0
	record.controlSteer = 0
	record.controlAimDirection = record.model:GetPivot().LookVector
	record.controlSequence = 0
	record.lastControlAt = os.clock()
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
	player:SetAttribute(VehicleContract.PlayerAttribute, record.id)
	self:_syncDriverPrompt(record)
	record.driverSeat.Disabled = false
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
	local humanPresent = false
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			PlayerRole.IsHuman(player)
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
			humanPresent = true
			break
		end
	end
	if not humanPresent then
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
			record.ownerTeam = FactoryContract.Team.Human
			record.captureProgress = 0
			record.captureTeam = FactoryContract.Team.Neutral
			setAttributeIfChanged(
				record.model,
				FactoryContract.Attribute.OwnerTeam,
				record.ownerTeam
			)
			self:_setFactoryState(record, FactoryContract.State.Captured)
			record.nextSpawnAt = os.clock() + 0.75
			self:_captureNearbyTurrets(record, record.ownerTeam)
			self:_transferVehicles(record, record.ownerTeam)
		end
	end
	setAttributeIfChanged(record.model, FactoryContract.Attribute.CaptureTeam, record.captureTeam)
	setAttributeIfChanged(
		record.model,
		FactoryContract.Attribute.CaptureProgress,
		record.captureProgress
	)
end

function FactoryService:_countFactoryVehicles(
	factoryId: string,
	archetype: VehicleArchetype
): number
	local count = 0
	for _, vehicle in self._vehicles do
		if
			vehicle.factoryId == factoryId
			and vehicle.archetype == archetype
			and vehicle.health > 0
		then
			count += 1
		end
	end
	return count
end

function FactoryService:_spawnVehicle(record: FactoryRecord, archetype: VehicleArchetype): boolean
	local maximum = if archetype == VehicleContract.Archetype.Tank
		then Config.Factories.MaximumTanksPerFactory
		else Config.Factories.MaximumHelicoptersPerFactory
	if self:_countFactoryVehicles(record.id, archetype) >= maximum then
		return false
	end
	local spawn = if archetype == VehicleContract.Archetype.Tank
		then record.tankSpawn
		else record.helicopterSpawn
	if not spawn then
		warn(`[FactoryService] {record.id} has no {archetype} spawn marker`)
		return false
	end
	local model, rootPart, aimPart, barrelPart, driverSeat, driverPrompt =
		makeVehicleProxy(archetype)
	record.spawnSequence += 1
	local id = `{record.id}:{string.lower(archetype)}:{record.spawnSequence}`
	model.Name = `{archetype}_{record.spawnSequence}`
	model.Parent = self:_ensureRuntimeFolder()
	model:PivotTo(spawn.CFrame)
	local maximumHealth = if archetype == VehicleContract.Archetype.Tank
		then Config.Factories.TankHealth
		else Config.Factories.HelicopterHealth
	model:SetAttribute(VehicleContract.Attribute.Id, id)
	model:SetAttribute(VehicleContract.Attribute.FactoryId, record.id)
	model:SetAttribute(VehicleContract.Attribute.OwnerTeam, record.ownerTeam)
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
	local vehicleRecord: VehicleRecord = {
		id = id,
		factoryId = record.id,
		model = model,
		rootPart = rootPart,
		aimPart = aimPart,
		barrelPart = barrelPart,
		driverSeat = driverSeat,
		driverPrompt = driverPrompt,
		driver = nil,
		driverPromptConnection = nil,
		occupantConnection = nil,
		controlThrottle = 0,
		controlSteer = 0,
		controlAimDirection = model:GetPivot().LookVector,
		controlSequence = 0,
		lastControlAt = -math.huge,
		lastControlRequestAt = -math.huge,
		lastFireRequestAt = -math.huge,
		archetype = archetype,
		ownerTeam = record.ownerTeam,
		health = maximumHealth,
		maxHealth = maximumHealth,
		route = if archetype == VehicleContract.Archetype.Tank
			then record.groundRoute
			else record.airRoute,
		routeIndex = 1,
		lastShotAt = -math.huge,
		attackSequence = 0,
		targetEntityId = "",
		targetLastSeenAt = -math.huge,
		lastKnownTargetPosition = nil,
		lastProgressPosition = spawn.Position,
		lastProgressAt = os.clock(),
	}
	self._vehicles[id] = vehicleRecord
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
	return true
end

function FactoryService:_trySpawn(record: FactoryRecord, now: number)
	if
		record.state ~= FactoryContract.State.Captured
		or record.ownerTeam ~= FactoryContract.Team.Human
		or now < record.nextSpawnAt
	then
		return
	end
	record.nextSpawnAt = now + record.spawnInterval
	local archetype: VehicleArchetype
	if record.spawnProfile == FactoryContract.SpawnProfile.Tank then
		archetype = VehicleContract.Archetype.Tank
	elseif record.spawnProfile == FactoryContract.SpawnProfile.Helicopter then
		archetype = VehicleContract.Archetype.Helicopter
	else
		archetype = if record.spawnSequence % 3 == 2
			then VehicleContract.Archetype.Helicopter
			else VehicleContract.Archetype.Tank
	end
	self:_spawnVehicle(record, archetype)
end

function FactoryService:_getVehicleTargets(record: VehicleRecord, range: number): { CombatTarget }
	local targets = getLivingPlayerTargets(record.rootPart.Position, range, record.ownerTeam)
	if record.ownerTeam == FactoryContract.Team.Human then
		for _, entry in self._enemyService:GetRogueTargets() do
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

function FactoryService:_selectVehicleTarget(
	record: VehicleRecord,
	range: number,
	now: number
): CombatTarget?
	local best = nil :: CombatTarget?
	local bestScore = math.huge
	for _, target in self:_getVehicleTargets(record, range) do
		if self:_hasVehicleLineOfSight(record, target) then
			local score = target.distance
			if target.entityId == record.targetEntityId then
				score *= Config.Factories.VehicleCurrentTargetScoreMultiplier
			end
			if score < bestScore then
				best = target
				bestScore = score
			end
		end
	end
	if best then
		record.targetEntityId = best.entityId
		record.targetLastSeenAt = now
		record.lastKnownTargetPosition = best.rootPart.Position
	end
	return best
end

function FactoryService:_moveVehicle(record: VehicleRecord, dt: number, now: number)
	if #record.route == 0 then
		return
	end
	local node = record.route[record.routeIndex]
	if not node or not node.Parent then
		record.routeIndex = record.routeIndex % #record.route + 1
		return
	end
	local current = record.model:GetPivot()
	local target = node.Position
	if record.archetype == VehicleContract.Archetype.Tank then
		target = Vector3.new(target.X, current.Position.Y, target.Z)
	end
	local offset = target - current.Position
	if offset.Magnitude <= Config.Factories.RouteArrivalDistance then
		record.routeIndex = record.routeIndex % #record.route + 1
		record.lastProgressPosition = current.Position
		record.lastProgressAt = now
		return
	end
	if
		(current.Position - record.lastProgressPosition).Magnitude
		>= Config.Factories.VehicleStuckDistance
	then
		record.lastProgressPosition = current.Position
		record.lastProgressAt = now
	elseif now - record.lastProgressAt >= Config.Factories.VehicleStuckSeconds then
		record.routeIndex = record.routeIndex % #record.route + 1
		record.lastProgressPosition = current.Position
		record.lastProgressAt = now
		return
	end
	local speed = if record.archetype == VehicleContract.Archetype.Tank
		then Config.Factories.TankMoveSpeed
		else Config.Factories.HelicopterMoveSpeed
	local distance = math.min(offset.Magnitude, speed * dt)
	local nextPosition = current.Position + offset.Unit * distance
	local flatDirection = Vector3.new(offset.X, 0, offset.Z)
	local lookDirection = if flatDirection.Magnitude > 0.01
		then flatDirection.Unit
		else current.LookVector
	record.model:PivotTo(CFrame.lookAt(nextPosition, nextPosition + lookDirection))
end

function FactoryService:_setVehicleAim(record: VehicleRecord, targetPosition: Vector3)
	setAttributeIfChanged(record.model, VehicleContract.Attribute.AimTargetPosition, targetPosition)
	local turret = record.aimPart
	if not turret then
		return
	end
	local flatOffset =
		Vector3.new(targetPosition.X - turret.Position.X, 0, targetPosition.Z - turret.Position.Z)
	if flatOffset.Magnitude > 0.01 then
		turret.CFrame = CFrame.lookAt(turret.Position, turret.Position + flatOffset.Unit)
	end
	local barrel = record.barrelPart
	if not barrel then
		return
	end
	local origin = turret.Position
	local offset = targetPosition - origin
	if offset.Magnitude <= 0.01 then
		return
	end
	local direction = offset.Unit
	local reach = barrel.Size.Z * 0.5 + turret.Size.Z * 0.5 - (turret.Size.Z * 0.12 + 1.2)
	local barrelCenter = origin + direction * reach
	barrel.CFrame = CFrame.lookAt(barrelCenter, barrelCenter + direction)
end

function FactoryService:_launchProjectileAt(
	record: VehicleRecord,
	targetPosition: Vector3,
	now: number,
	sourceCharacter: Model?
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
	local velocity = offset.Unit * speed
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
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { record.model }
		local hit = workspace:Raycast(origin, velocity * lifetime, params)
		self._effectRemote:FireAllClients({
			phase = "Hitscan",
			effect = "Bullet",
			ownerTeam = record.ownerTeam,
			origin = origin,
			target = if hit then hit.Position else origin + velocity * lifetime,
		})
	end
	self._projectiles[id] = {
		id = id,
		sourceModel = record.model,
		position = origin,
		velocity = velocity,
		damage = if isTank then Config.Factories.TankDamage else Config.Factories.HelicopterDamage,
		kind = kind,
		ownerTeam = record.ownerTeam,
		sourceCharacter = sourceCharacter,
		expiresAt = now + lifetime,
	}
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
	local targetPosition = target.rootPart.Position
	local travelSeconds = math.clamp(
		(targetPosition - origin).Magnitude / speed,
		0,
		Config.Factories.VehicleMaximumLeadSeconds
	)
	targetPosition += target.rootPart.AssemblyLinearVelocity * travelSeconds
	self:_setVehicleAim(record, targetPosition)
	self:_launchProjectileAt(record, targetPosition, now, nil)
end

function FactoryService:_stepDrivenTank(record: VehicleRecord, dt: number, now: number)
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

	local throttle = if now - record.lastControlAt
			<= Config.Factories.VehicleControlTimeoutSeconds
		then record.controlThrottle
		else 0
	local steer = if now - record.lastControlAt
			<= Config.Factories.VehicleControlTimeoutSeconds
		then record.controlSteer
		else 0
	local current = record.model:GetPivot()
	local reverseSteering = if throttle < -0.05 then -1 else 1
	local yaw = math.rad(Config.Factories.TankPlayerTurnSpeedDegrees)
		* -steer
		* reverseSteering
		* dt
	local rotated = current * CFrame.Angles(0, yaw, 0)
	local moveSpeed = Config.Factories.TankPlayerMoveSpeed
		* (if throttle < 0 then Config.Factories.TankPlayerReverseSpeedMultiplier else 1)
	local displacement = rotated.LookVector * throttle * moveSpeed * dt
	local candidatePosition = current.Position + displacement

	local filter = { record.model }
	if character then
		table.insert(filter, character)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = filter
	params.IgnoreWater = false
	if displacement.Magnitude > 0.01 then
		local obstacleOrigin = current.Position
			+ Vector3.new(0, Config.Factories.TankDriverObstacleProbeHeight, 0)
		local obstacle = workspace:Raycast(
			obstacleOrigin,
			displacement.Unit
				* (displacement.Magnitude + Config.Factories.TankDriverObstaclePadding),
			params
		)
		if obstacle and obstacle.Normal.Y < 0.7 then
			candidatePosition = current.Position
		end
	end
	local groundOrigin = candidatePosition
		+ Vector3.new(0, Config.Factories.TankDriverGroundProbeHeight, 0)
	local ground = workspace:Raycast(
		groundOrigin,
		Vector3.new(0, -Config.Factories.TankDriverGroundProbeDistance, 0),
		params
	)
	if ground and ground.Material ~= Enum.Material.Water then
		candidatePosition = Vector3.new(
			candidatePosition.X,
			ground.Position.Y + Config.Factories.TankDriverGroundClearance,
			candidatePosition.Z
		)
	else
		candidatePosition = current.Position
	end

	record.model:PivotTo(CFrame.lookAt(candidatePosition, candidatePosition + rotated.LookVector))
	self:_setVehicleAim(
		record,
		record.rootPart.Position + record.controlAimDirection * Config.Factories.TankAttackRange
	)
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
		or record.archetype ~= VehicleContract.Archetype.Tank
		or sequence <= record.controlSequence
		or sequence > record.controlSequence + 64
		or player:GetAttribute(VehicleContract.PlayerAttribute) ~= record.id
	then
		return
	end
	if action == VehicleContract.ControlAction.Exit then
		record.controlSequence = sequence
		self:_releaseDriver(record, true)
		return
	end
	local aimDirection = normalizedDirection(payload.aimDirection)
	if not aimDirection then
		return
	end
	local now = os.clock()
	if action == VehicleContract.ControlAction.Input then
		if
			not isFiniteNumber(payload.throttle)
			or not isFiniteNumber(payload.steer)
			or now - record.lastControlRequestAt
				< Config.Factories.VehicleControlMinimumIntervalSeconds
		then
			return
		end
		record.controlThrottle = math.clamp(payload.throttle, -1, 1)
		record.controlSteer = math.clamp(payload.steer, -1, 1)
		record.controlAimDirection = aimDirection
		record.lastControlAt = now
		record.lastControlRequestAt = now
		record.controlSequence = sequence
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
		if now - record.lastShotAt >= Config.Factories.TankPlayerFireIntervalSeconds then
			record.controlAimDirection = aimDirection
			local targetPosition = record.rootPart.Position
				+ aimDirection * Config.Factories.TankAttackRange
			self:_setVehicleAim(record, targetPosition)
			self:_launchProjectileAt(record, targetPosition, now, player.Character)
		end
	end
end

function FactoryService:_stepVehicle(record: VehicleRecord, dt: number, now: number)
	if record.health <= 0 or not record.model.Parent then
		return
	end
	if record.driver then
		self:_stepDrivenTank(record, dt, now)
		return
	end
	local attackRange = if record.archetype == VehicleContract.Archetype.Tank
		then Config.Factories.TankAttackRange
		else Config.Factories.HelicopterAttackRange
	local target = self:_selectVehicleTarget(
		record,
		math.min(attackRange, Config.Factories.VehicleDetectionRange),
		now
	)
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
		local interval = if record.archetype == VehicleContract.Archetype.Tank
			then Config.Factories.TankFireIntervalSeconds
			else Config.Factories.HelicopterFireIntervalSeconds
		if now - record.lastShotAt >= interval then
			self:_launchProjectile(record, target, now)
		end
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
		self:_moveVehicle(record, dt, now)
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
			radius = SHELL_BURST_STUDS,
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
			self:_hurtKaiju(humanoid, projectile)
		else
			humanoid:TakeDamage(projectile.damage)
		end
		return
	end
	local _, aiHumanoid = KaijuLocator.AiFromPart(hit)
	if aiHumanoid and isHostileToPlayer(projectile.ownerTeam, PlayerRole.Kaiju) then
		self:_hurtKaiju(aiHumanoid, projectile)
		return
	end
	local enemyId = findStringAttributeFromAncestor(hit, EnemyContract.Attribute.Id)
	if enemyId and projectile.ownerTeam == FactoryContract.Team.Human then
		self._enemyService:Damage(enemyId, projectile.damage)
	end
end

function FactoryService:_stepProjectiles(dt: number, now: number)
	for id, projectile in self._projectiles do
		if now >= projectile.expiresAt or not projectile.sourceModel.Parent then
			self:_finishProjectile(id, projectile, nil)
			continue
		end
		local displacement = projectile.velocity * dt
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local filter = { projectile.sourceModel }
		if projectile.sourceCharacter then
			table.insert(filter, projectile.sourceCharacter)
		end
		params.FilterDescendantsInstances = filter
		params.IgnoreWater = false
		local result = workspace:Raycast(projectile.position, displacement, params)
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

function FactoryService:Damage(vehicleId: string, amount: number): boolean
	local record = self._vehicles[vehicleId]
	if not record or record.health <= 0 or amount <= 0 or amount ~= amount then
		return false
	end
	record.health = math.max(0, record.health - amount)
	setAttributeIfChanged(record.model, VehicleContract.Attribute.Health, record.health)
	if record.health <= 0 then
		self:_disconnectVehicle(record)
		if record.ownerTeam == FactoryContract.Team.Human and self._callbacks then
			self._callbacks.onVehicleDestroyed()
		end
		setAttributeIfChanged(
			record.model,
			VehicleContract.Attribute.State,
			VehicleContract.State.Defeated
		)
		CollectionService:RemoveTag(record.model, VehicleContract.Tag)
		for _, descendant in record.model:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.CanQuery = false
				descendant.Transparency = math.max(descendant.Transparency, 0.55)
			end
		end
		task.delay(4, function()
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

function FactoryService:_step(dt: number, now: number)
	for _, record in self._factories do
		if
			record.linkedStructure
			and record.linkedStructure:GetAttribute(DestructibleContract.Attribute.State)
				== "Collapsed"
		then
			self:_setFactoryState(record, FactoryContract.State.Destroyed)
		else
			self:_updateCapture(record, dt)
			self:_trySpawn(record, now)
		end
	end
	for _, record in self._vehicles do
		self:_stepVehicle(record, dt, now)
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
				self:_clearRuntime()
				for _, record in self._factories do
					self:_resetFactory(record)
				end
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

function FactoryService:ActivateAllForAiDefence()
	for _, record in self._factories do
		if
			record.state ~= FactoryContract.State.Destroyed
			and record.ownerTeam ~= FactoryContract.Team.Human
		then
			record.ownerTeam = FactoryContract.Team.Human
			record.captureProgress = 0
			record.captureTeam = FactoryContract.Team.Neutral
			setAttributeIfChanged(
				record.model,
				FactoryContract.Attribute.OwnerTeam,
				record.ownerTeam
			)
			self:_setFactoryState(record, FactoryContract.State.Captured)
			record.nextSpawnAt = os.clock() + 1.5
			self:_captureNearbyTurrets(record, record.ownerTeam)
			self:_transferVehicles(record, record.ownerTeam)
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
