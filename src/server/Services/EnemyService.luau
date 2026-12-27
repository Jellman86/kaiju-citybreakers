--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local PathfindingService = game:GetService("PathfindingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local PerceptionRules = require(ReplicatedStorage.Shared.PerceptionRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)
local UnitSenses = require(script.Parent.Parent.World.UnitSenses)
local UnitTactics = require(script.Parent.Parent.World.UnitTactics)

export type Target = {
	id: string,
	team: string,
	character: Model,
	rootPart: BasePart,
	userId: number,
	-- Left standing empty: nothing that aims for itself should waste a shot on it.
	parked: boolean?,
	-- One of the kaiju's young, and whether it is one of those that fly.
	isYoung: boolean?,
	flies: boolean?,
	-- How fast it is going, for things that are moved by hand and so have no speed as
	-- far as the engine knows.
	velocity: Vector3?,
}

export type TargetProvider = {
	GetTargets: (self: any) -> { Target },
	Damage: (
		self: any,
		enemyId: string,
		amount: number,
		attacker: Player?,
		bitAt: Vector3?
	) -> boolean,
	-- Stops it dead for a while. Not everything can be.
	Stun: ((self: any, enemyId: string, seconds: number) -> ())?,
}

type SensedTarget = {
	player: Player,
	character: Model,
	rootPart: BasePart,
	distance: number,
	position: Vector3,
	velocity: Vector3,
	hasLineOfSight: boolean,
}

type EnemyRecord = {
	id: string,
	model: Model,
	rootPart: BasePart,
	health: number,
	state: string,
	targetUserId: number,
	stateEndsAt: number,
	lastAttackAt: number,
	pendingAttack: string,
	attackSequence: number,
	enraged: boolean,
	staggerDamage: number,
	lastStaggerAt: number,
	rootGroundOffset: number,
	spawnPosition: Vector3,
	patrolIndex: number,
	patrolTarget: Vector3,
	lastKnownTargetPosition: Vector3,
	lastKnownTargetVelocity: Vector3,
	targetMemoryEndsAt: number,
	searchStep: number,
	flankSide: number,
	flankSwitchAt: number,
	nextAttackReadyAt: number,
	backoffUntil: number,
	-- Running from a roar until then, and where to.
	flinchUntil: number,
	flinchTo: Vector3,
	random: Random,
	pathWaypoints: { PathWaypoint },
	pathIndex: number,
	lastPathAt: number,
	lastPathTarget: Vector3,
	forcePathRecompute: boolean,
	pathBlockedConnection: RBXScriptConnection?,
	lastProgressAt: number,
	lastProgressPosition: Vector3,
	-- What it knows about the kaiju. Commanders it simply sees or hears.
	lookout: UnitSenses.Lookout,
}

local PATROL_DIRECTIONS = table.freeze({
	Vector3.new(1, 0, 0),
	Vector3.new(0.35, 0, 0.94),
	Vector3.new(-0.8, 0, 0.6),
	Vector3.new(-0.7, 0, -0.72),
	Vector3.new(0.45, 0, -0.9),
})

-- They are small and quick, so a near miss is a hit.
local BULLET_RADIUS = 1.5

local EnemyService = {}
EnemyService.__index = EnemyService

local function setAttributeIfChanged(instance: Instance, name: string, value: any)
	if instance:GetAttribute(name) ~= value then
		instance:SetAttribute(name, value)
	end
end

local function getRoot(model: Model): BasePart?
	local named = model:FindFirstChild("EnemyRoot", true)
	if named and named:IsA("BasePart") then
		return named
	end
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	return model:FindFirstChildWhichIsA("BasePart", true)
end

local function prepareActor(model: Model): BasePart?
	local rootPart = getRoot(model)
	if not rootPart then
		return nil
	end
	model.PrimaryPart = rootPart
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("LuaSourceContainer") then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			if descendant.Name == "AuthoringLabelHost" then
				descendant:Destroy()
			else
				descendant.Anchored = descendant == rootPart
				descendant.CanCollide = false
				descendant.CanTouch = false
				descendant.CanQuery = true
				-- The group every attack looks for. Without it nothing could hurt it.
				descendant.CollisionGroup = DestructibleContract.DamageHitboxCollisionGroup
				descendant.Massless = descendant ~= rootPart
			end
		end
	end
	return rootPart
end

local function livingCharacter(player: Player): (Model?, BasePart?)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if character and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return character, root
	end
	return nil, nil
end

function EnemyService.new(roundService: any)
	local self = setmetatable({}, EnemyService)
	self._roundService = roundService
	self._records = {} :: { [string]: EnemyRecord }
	self._heartbeat = nil :: RBXScriptConnection?
	self._templateSource = nil :: Model?
	self._accumulator = 0
	self._lastRoundPhase = roundService:GetPhase()
	self._targetProviders = {} :: { [string]: TargetProvider }
	-- What a bullet can meet, worked out once a frame however many are in the air.
	self._bullets = nil :: { params: RaycastParams, isEmpty: boolean }?
	self._senses = UnitSenses.new()
	self._reportWatchers = nil :: ((alert: number, noticing: number) -> ())?
	return self
end

function EnemyService:RegisterTargetProvider(name: string, provider: TargetProvider)
	assert(name ~= "", "Target provider name cannot be empty")
	assert(self._targetProviders[name] == nil, `Target provider {name} is already registered`)
	self._targetProviders[name] = provider
end

function EnemyService:UnregisterTargetProvider(name: string)
	self._targetProviders[name] = nil
end

-- Something loud has happened there.
function EnemyService:Hear(position: Vector3, reach: number)
	self._senses:Noise(position, reach)
end

-- Told how many robots have seen the kaiju, and how near the next is to it.
function EnemyService:SetWatcherReport(report: (alert: number, noticing: number) -> ())
	self._reportWatchers = report
end

function EnemyService:_setState(record: EnemyRecord, state: string, stateEndsAt: number)
	record.state = state
	record.stateEndsAt = stateEndsAt
	setAttributeIfChanged(record.model, EnemyContract.Attribute.State, state)
	local highlight = record.model:FindFirstChild("AttackTelegraph")
	if highlight and highlight:IsA("Highlight") then
		highlight.Enabled = state == EnemyContract.State.Telegraphing
		highlight.FillColor = if record.pendingAttack == EnemyContract.Attack.Lunge
			then Color3.fromRGB(255, 55, 120)
			else Color3.fromRGB(255, 76, 48)
	end
end

function EnemyService:_setAttack(record: EnemyRecord, attackKind: string)
	record.pendingAttack = attackKind
	setAttributeIfChanged(record.model, EnemyContract.Attribute.AttackKind, attackKind)
end

function EnemyService:_clearPath(record: EnemyRecord)
	if record.pathBlockedConnection then
		record.pathBlockedConnection:Disconnect()
		record.pathBlockedConnection = nil
	end
	table.clear(record.pathWaypoints)
	record.pathIndex = 1
	record.forcePathRecompute = true
end

function EnemyService:ClearRound()
	for _, record in self._records do
		self:_clearPath(record)
		record.model:Destroy()
	end
	table.clear(self._records)
	self._senses:Clear()
	if self._reportWatchers then
		self._reportWatchers(0, 0)
	end
	local world = workspace:FindFirstChild(Config.Prototype.WorldName)
	local folder = if world then world:FindFirstChild(EnemyContract.RuntimeFolderName) else nil
	if folder then
		folder:Destroy()
	end
end

function EnemyService:_spawnActors()
	self:ClearRound()
	local world = workspace:FindFirstChild(Config.Prototype.WorldName)
	if not world then
		return
	end
	local templateFolder = world:FindFirstChild(EnemyContract.TemplateFolderName)
	local template = if templateFolder then templateFolder:FindFirstChildWhichIsA("Model") else nil
	if not self._templateSource and template then
		self._templateSource = template:Clone()
		self._templateSource.Parent = nil
	end
	local templateSource = self._templateSource
	if not templateSource or not templateFolder then
		warn("[EnemyService] No editable enemy template is present; enemy spawn skipped")
		return
	end
	local runtimeFolder = Instance.new("Folder")
	runtimeFolder.Name = EnemyContract.RuntimeFolderName
	runtimeFolder.Parent = world

	local spawns = CollectionService:GetTagged(EnemyContract.SpawnTag)
	local spawned = 0
	for _, spawn in spawns do
		if spawned >= Config.Enemies.MaximumActive then
			break
		end
		if
			not spawn:IsA("BasePart")
			or not spawn:IsDescendantOf(world)
			or WorldPlan.RegionAt(spawn.Position.X).id ~= MapRoster.InPlay().id
		then
			continue
		end
		spawn.Transparency = 1
		local label = spawn:FindFirstChild("MarkerLabel")
		if label and label:IsA("BillboardGui") then
			label.Enabled = false
		end
		local model = templateSource:Clone()
		model.Name = `RogueKaiju{spawned + 1}`
		model.Parent = runtimeFolder
		local rootPart = prepareActor(model)
		if not rootPart then
			model:Destroy()
			continue
		end
		model:PivotTo(spawn.CFrame * CFrame.new(0, rootPart.Size.Y * 0.5, 0))
		local id = `rogue_kaiju_{spawned + 1}`
		local spawnPosition = rootPart.Position
		model:SetAttribute(EnemyContract.Attribute.Id, id)
		model:SetAttribute(EnemyContract.Attribute.Team, EnemyContract.RogueTeam)
		model:SetAttribute(EnemyContract.Attribute.Health, Config.Enemies.MaximumHealth)
		model:SetAttribute(EnemyContract.Attribute.MaxHealth, Config.Enemies.MaximumHealth)
		model:SetAttribute(EnemyContract.Attribute.TargetUserId, 0)
		model:SetAttribute(EnemyContract.Attribute.TargetPosition, spawnPosition)
		model:SetAttribute(EnemyContract.Attribute.AttackKind, EnemyContract.Attack.None)
		model:SetAttribute(EnemyContract.Attribute.AttackSequence, 0)
		model:SetAttribute(EnemyContract.Attribute.Enraged, false)
		CollectionService:AddTag(model, EnemyContract.Tag)
		local highlight = Instance.new("Highlight")
		highlight.Name = "AttackTelegraph"
		highlight.Adornee = model
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.FillColor = Color3.fromRGB(255, 76, 48)
		highlight.FillTransparency = 0.42
		highlight.OutlineColor = Color3.fromRGB(255, 225, 148)
		highlight.OutlineTransparency = 0.08
		highlight.Enabled = false
		highlight.Parent = model
		self._records[id] = {
			id = id,
			model = model,
			rootPart = rootPart,
			health = Config.Enemies.MaximumHealth,
			state = EnemyContract.State.Idle,
			targetUserId = 0,
			stateEndsAt = 0,
			lastAttackAt = -math.huge,
			pendingAttack = EnemyContract.Attack.None,
			attackSequence = 0,
			enraged = false,
			staggerDamage = 0,
			lastStaggerAt = -math.huge,
			rootGroundOffset = math.max(1, rootPart.Size.Y * 0.5),
			spawnPosition = spawnPosition,
			patrolIndex = 0,
			patrolTarget = spawnPosition,
			lastKnownTargetPosition = spawnPosition,
			lastKnownTargetVelocity = Vector3.zero,
			targetMemoryEndsAt = 0,
			searchStep = 0,
			flankSide = if spawned % 2 == 0 then 1 else -1,
			flankSwitchAt = os.clock() + Config.Enemies.FlankSwitchSeconds,
			nextAttackReadyAt = 0,
			backoffUntil = 0,
			flinchUntil = 0,
			flinchTo = spawnPosition,
			random = Random.new(1009 + spawned * 37),
			pathWaypoints = {},
			pathIndex = 1,
			lastPathAt = -math.huge,
			lastPathTarget = spawnPosition,
			forcePathRecompute = true,
			pathBlockedConnection = nil,
			lastProgressAt = os.clock(),
			lastProgressPosition = spawnPosition,
			lookout = self._senses:Add(id, {
				model = model,
				root = rootPart,
				eye = Vector3.yAxis * math.max(1, rootPart.Size.Y * 0.5),
				sight = Config.Enemies.PerceptionRange,
				halfAngle = Config.Enemies.SightFieldOfViewDegrees * 0.5,
				radio = 0,
				seed = spawned + 1,
			}, os.clock()),
		}
		self:_setState(self._records[id], EnemyContract.State.Idle, 0)
		spawned += 1
	end
	for _, descendant in templateFolder:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Transparency = 1
			descendant.CanQuery = false
		elseif descendant:IsA("BillboardGui") then
			descendant.Enabled = false
		end
	end
	print(`[EnemyService] Spawned {spawned} articulated rogue kaiju`)
end

function EnemyService:_hasLineOfSight(
	record: EnemyRecord,
	character: Model,
	root: BasePart
): boolean
	local origin = record.rootPart.Position + Vector3.yAxis * record.rootGroundOffset
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { record.model }
	raycastParams.IgnoreWater = true
	local result = workspace:Raycast(origin, root.Position - origin, raycastParams)
	return result == nil or result.Instance:IsDescendantOf(character)
end

function EnemyService:_canSense(
	record: EnemyRecord,
	character: Model,
	root: BasePart,
	distance: number
): boolean
	-- The kaiju it has to have noticed first, as every other unit does.
	if character == KaijuLocator.Character() then
		local mind = record.lookout.mind
		return mind.state == "Alert" and mind.isVisible
	end
	if distance <= Config.Enemies.HearingRange then
		return true
	end
	local horizontal = Vector3.new(
		root.Position.X - record.rootPart.Position.X,
		0,
		root.Position.Z - record.rootPart.Position.Z
	)
	if horizontal.Magnitude < 0.01 then
		return true
	end
	local forward = record.rootPart.CFrame.LookVector
	forward = Vector3.new(forward.X, 0, forward.Z)
	if forward.Magnitude < 0.01 then
		forward = Vector3.new(0, 0, -1)
	end
	local minimumDot = math.cos(math.rad(Config.Enemies.SightFieldOfViewDegrees * 0.5))
	if forward.Unit:Dot(horizontal.Unit) < minimumDot then
		return false
	end
	return self:_hasLineOfSight(record, character, root)
end

function EnemyService:_selectTarget(record: EnemyRecord): SensedTarget?
	local selected = nil :: SensedTarget?
	local selectedScore = math.huge
	for _, player in Players:GetPlayers() do
		local character, root = livingCharacter(player)
		if character and root and not PlayerRole.IsSpectator(player) then
			local distance = (root.Position - record.rootPart.Position).Magnitude
			if
				distance <= Config.Enemies.PerceptionRange
				and self:_canSense(record, character, root, distance)
			then
				local hasLos = self:_hasLineOfSight(record, character, root)
				local score = distance
				if not hasLos then
					score *= 1.35
				end
				if player.UserId == record.targetUserId then
					score *= Config.Enemies.CurrentTargetScoreMultiplier
				end
				if score < selectedScore then
					selectedScore = score
					selected = {
						player = player,
						character = character,
						rootPart = root,
						distance = distance,
						position = root.Position,
						velocity = root.AssemblyLinearVelocity,
						hasLineOfSight = hasLos,
					}
				end
			end
		end
	end
	return selected
end

function EnemyService:_groundedPosition(record: EnemyRecord, position: Vector3): Vector3
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { record.model }
	raycastParams.IgnoreWater = false
	local origin = position + Vector3.yAxis * Config.Enemies.GroundProbeHeight
	local result = workspace:Raycast(
		origin,
		-Vector3.yAxis * Config.Enemies.GroundProbeDistance,
		raycastParams
	)
	if result then
		return Vector3.new(position.X, result.Position.Y + record.rootGroundOffset, position.Z)
	end
	return position
end

function EnemyService:_recomputePath(record: EnemyRecord, targetPosition: Vector3, now: number)
	if record.pathBlockedConnection then
		record.pathBlockedConnection:Disconnect()
		record.pathBlockedConnection = nil
	end
	record.lastPathAt = now
	record.lastPathTarget = targetPosition
	record.forcePathRecompute = false
	local path = PathfindingService:CreatePath({
		AgentRadius = Config.Enemies.PathAgentRadius,
		AgentHeight = Config.Enemies.PathAgentHeight,
		AgentCanJump = false,
		AgentCanClimb = false,
		WaypointSpacing = Config.Enemies.PathWaypointSpacing,
	})
	local succeeded = pcall(function()
		path:ComputeAsync(record.rootPart.Position, targetPosition)
	end)
	if succeeded and path.Status == Enum.PathStatus.Success then
		record.pathWaypoints = path:GetWaypoints()
		record.pathIndex = math.min(2, #record.pathWaypoints)
		-- Another search may have finished while this one was waiting.
		if record.pathBlockedConnection then
			record.pathBlockedConnection:Disconnect()
		end
		record.pathBlockedConnection = path.Blocked:Connect(function(blockedWaypointIndex)
			if blockedWaypointIndex >= record.pathIndex then
				record.forcePathRecompute = true
			end
		end)
	else
		record.pathWaypoints = {}
		record.pathIndex = 1
	end
end

function EnemyService:_moveToward(record: EnemyRecord, targetPosition: Vector3, dt: number)
	local now = os.clock()
	local targetMoved = (targetPosition - record.lastPathTarget).Magnitude
	local sincePath = now - record.lastPathAt
	-- However urgent, never faster than this: a target it cannot reach would
	-- otherwise have it searching for a path on every step.
	if
		sincePath >= Config.Enemies.PathMinimumSeconds
		and (
			record.forcePathRecompute
			or sincePath >= Config.Enemies.PathRecomputeSeconds
			or targetMoved >= Config.Enemies.PathTargetMovementThreshold
			or record.pathIndex > #record.pathWaypoints
		)
	then
		self:_recomputePath(record, targetPosition, now)
	end

	local movementTarget = targetPosition
	local waypoint = record.pathWaypoints[record.pathIndex]
	if waypoint then
		movementTarget = waypoint.Position
		if (movementTarget - record.rootPart.Position).Magnitude <= 5 then
			record.pathIndex += 1
			waypoint = record.pathWaypoints[record.pathIndex]
			if waypoint then
				movementTarget = waypoint.Position
			end
		end
	end
	local offset = movementTarget - record.rootPart.Position
	local horizontal = Vector3.new(offset.X, 0, offset.Z)
	if horizontal.Magnitude < 0.1 then
		return
	end
	local speed = Config.Enemies.MoveSpeed
	if record.enraged then
		speed *= Config.Enemies.EnragedMoveSpeedMultiplier
	end
	local step = math.min(horizontal.Magnitude, speed * dt)
	local position = record.rootPart.Position + horizontal.Unit * step
	position = self:_groundedPosition(record, position)
	record.model:PivotTo(CFrame.lookAt(position, position + horizontal.Unit))

	if now - record.lastProgressAt >= Config.Enemies.StuckSampleSeconds then
		local progress = (record.rootPart.Position - record.lastProgressPosition).Magnitude
		if progress < Config.Enemies.StuckDistanceThreshold then
			record.forcePathRecompute = true
		end
		record.lastProgressAt = now
		record.lastProgressPosition = record.rootPart.Position
	end
end

function EnemyService:_beginAttack(record: EnemyRecord, attackKind: string, now: number)
	self:_setAttack(record, attackKind)
	local telegraphSeconds = if attackKind == EnemyContract.Attack.Lunge
		then Config.Enemies.LungeTelegraphSeconds
		else Config.Enemies.AttackTelegraphSeconds
	self:_setState(record, EnemyContract.State.Telegraphing, now + telegraphSeconds)
end

function EnemyService:_resolveAttack(record: EnemyRecord, now: number)
	local player = Players:GetPlayerByUserId(record.targetUserId)
	local character = nil :: Model?
	local root = nil :: BasePart?
	if player then
		character, root = livingCharacter(player)
	end
	local attackKind = record.pendingAttack
	local recovery = Config.Enemies.AttackRecoverySeconds
	if attackKind == EnemyContract.Attack.Lunge then
		recovery = Config.Enemies.LungeRecoverySeconds
		if root then
			local offset = root.Position - record.rootPart.Position
			local horizontal = Vector3.new(offset.X, 0, offset.Z)
			if horizontal.Magnitude > 0.1 then
				local distance = math.min(Config.Enemies.LungeDistance, horizontal.Magnitude)
				local position = record.rootPart.Position + horizontal.Unit * distance
				position = self:_groundedPosition(record, position)
				record.model:PivotTo(CFrame.lookAt(position, position + horizontal.Unit))
			end
		end
	end
	if character and root then
		local damage = if attackKind == EnemyContract.Attack.Lunge
			then Config.Enemies.LungeDamage
			else Config.Enemies.AttackDamage
		local range = if attackKind == EnemyContract.Attack.Lunge
			then Config.Enemies.AttackRange * 1.45
			else Config.Enemies.AttackRange * 1.25
		if
			(root.Position - record.rootPart.Position).Magnitude <= range
			and self:_hasLineOfSight(record, character, root)
		then
			local humanoid = character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid:TakeDamage(damage)
			end
		end
	end
	record.lastAttackAt = now
	record.attackSequence += 1
	setAttributeIfChanged(
		record.model,
		EnemyContract.Attribute.AttackSequence,
		record.attackSequence
	)
	self:_setAttack(record, EnemyContract.Attack.None)
	if record.enraged then
		recovery *= Config.Enemies.EnragedRecoveryMultiplier
	end
	if record.health / Config.Enemies.MaximumHealth <= Config.Enemies.BackoffHealthFraction then
		record.backoffUntil = now + recovery + Config.Enemies.BackoffDurationSeconds
	end
	self:_setState(record, EnemyContract.State.Recovering, now + recovery)
end

function EnemyService:_facePosition(record: EnemyRecord, targetPosition: Vector3)
	local offset = targetPosition - record.rootPart.Position
	local horizontal = Vector3.new(offset.X, 0, offset.Z)
	if horizontal.Magnitude > 0.1 then
		record.model:PivotTo(
			CFrame.lookAt(record.rootPart.Position, record.rootPart.Position + horizontal.Unit)
		)
	end
end

function EnemyService:_advancePatrol(record: EnemyRecord)
	record.patrolIndex = record.patrolIndex % #PATROL_DIRECTIONS + 1
	record.patrolTarget = record.spawnPosition
		+ PATROL_DIRECTIONS[record.patrolIndex] * Config.Enemies.PatrolRadius
	record.forcePathRecompute = true
	setAttributeIfChanged(record.model, EnemyContract.Attribute.TargetPosition, record.patrolTarget)
end

function EnemyService:_stepRecord(record: EnemyRecord, dt: number, now: number)
	if record.health <= 0 then
		return
	end
	if record.state == EnemyContract.State.Staggered then
		if now < record.stateEndsAt then
			return
		end
		-- Briefly create space after a stagger instead of walking straight back into punches.
		record.backoffUntil = now + Config.Enemies.BackoffDurationSeconds
		self:_setState(record, EnemyContract.State.Investigating, 0)
	end
	if now < record.flinchUntil then
		self:_moveToward(record, record.flinchTo, dt)
		return
	end
	if record.state == EnemyContract.State.Telegraphing then
		self:_facePosition(record, record.lastKnownTargetPosition)
		if now >= record.stateEndsAt then
			self:_resolveAttack(record, now)
		end
		return
	end
	if record.state == EnemyContract.State.Recovering and now < record.stateEndsAt then
		return
	end

	if self._senses:HasKaiju() then
		self._senses:Look(record.lookout, now)
	end
	local sensed = self:_selectTarget(record)
	if sensed then
		record.targetUserId = sensed.player.UserId
		record.lastKnownTargetPosition = sensed.position
		record.lastKnownTargetVelocity = sensed.velocity
		record.targetMemoryEndsAt = now + Config.Enemies.TargetMemorySeconds
		record.searchStep = 0
		setAttributeIfChanged(
			record.model,
			EnemyContract.Attribute.TargetUserId,
			record.targetUserId
		)
		setAttributeIfChanged(record.model, EnemyContract.Attribute.TargetPosition, sensed.position)
	end

	local hasMemory = record.targetUserId ~= 0 and now <= record.targetMemoryEndsAt
	local decision = UnitTactics.DecideRogueAction({
		position = record.rootPart.Position,
		healthFraction = record.health / Config.Enemies.MaximumHealth,
		enraged = record.enraged,
		flankSide = record.flankSide,
		flankSwitchAt = record.flankSwitchAt,
		nextAttackReadyAt = record.nextAttackReadyAt,
		backoffUntil = record.backoffUntil,
		attackRange = Config.Enemies.AttackRange,
		lungeRange = Config.Enemies.LungeRange,
		targetPos = if sensed then sensed.position else nil,
		hasLineOfSight = if sensed then sensed.hasLineOfSight else false,
		distance = if sensed then sensed.distance else nil,
		lastKnownPos = if hasMemory then record.lastKnownTargetPosition else nil,
		lastKnownVel = if hasMemory then record.lastKnownTargetVelocity else nil,
		searchStep = record.searchStep,
		now = now,
		jitterRoll = record.random:NextNumber(),
	}, {
		flankAngleDegrees = Config.Enemies.FlankAngleDegrees,
		flankSwitchSeconds = Config.Enemies.FlankSwitchSeconds,
		attackJitterMin = Config.Enemies.AttackJitterMinSeconds,
		attackJitterMax = Config.Enemies.AttackJitterMaxSeconds,
		backoffHealthFraction = Config.Enemies.BackoffHealthFraction,
		backoffDistance = Config.Enemies.BackoffDistance,
		searchSweepDistance = Config.Enemies.SearchSweepDistance,
		searchSweepCount = Config.Enemies.SearchSweepCount,
		arrivalDistance = Config.Enemies.PatrolArrivalDistance,
	})

	record.flankSide = decision.nextFlankSide
	record.flankSwitchAt = decision.nextFlankSwitchAt
	record.nextAttackReadyAt = decision.nextAttackReadyAt
	record.searchStep = decision.nextSearchStep

	if decision.action == "Swipe" then
		self:_facePosition(record, record.lastKnownTargetPosition)
		self:_beginAttack(record, EnemyContract.Attack.Swipe, now)
		return
	elseif decision.action == "Lunge" then
		self:_facePosition(record, record.lastKnownTargetPosition)
		self:_beginAttack(record, EnemyContract.Attack.Lunge, now)
		return
	elseif (decision.action == "Backoff" or decision.action == "Search") and decision.moveGoal then
		setAttributeIfChanged(
			record.model,
			EnemyContract.Attribute.TargetPosition,
			decision.moveGoal
		)
		self:_setState(record, EnemyContract.State.Investigating, 0)
		self:_moveToward(record, decision.moveGoal, dt)
		return
	elseif (decision.action == "Flank" or decision.action == "Chase") and decision.moveGoal then
		self:_setState(record, EnemyContract.State.Chasing, 0)
		self:_moveToward(record, decision.moveGoal, dt)
		return
	end

	if record.targetUserId ~= 0 then
		record.targetUserId = 0
		record.targetMemoryEndsAt = 0
		record.searchStep = 0
		setAttributeIfChanged(record.model, EnemyContract.Attribute.TargetUserId, 0)
		self:_advancePatrol(record)
	end
	-- Something was seen or heard, and it goes to look, but not out of its own ground.
	local mind = record.lookout.mind
	local spot = PerceptionRules.SearchSpot(mind, 1, Config.Perception)
	if
		spot
		and mind.state ~= "Patrol"
		and (spot - record.spawnPosition).Magnitude < Config.Enemies.InvestigateStuds
	then
		self:_setState(record, EnemyContract.State.Investigating, 0)
		record.lookout.hasArrived = (spot - record.rootPart.Position).Magnitude
			< Config.Perception.TankArrival
		if mind.isVisible or record.lookout.hasArrived then
			self:_facePosition(record, spot)
		else
			self:_moveToward(record, spot, dt)
		end
		return
	end
	if record.state == EnemyContract.State.Idle and now < record.stateEndsAt then
		return
	end
	if record.patrolIndex == 0 then
		self:_advancePatrol(record)
	end
	if
		(record.patrolTarget - record.rootPart.Position).Magnitude
		<= Config.Enemies.PatrolArrivalDistance
	then
		self:_setState(record, EnemyContract.State.Idle, now + Config.Enemies.PatrolPauseSeconds)
		self:_advancePatrol(record)
		return
	end
	self:_setState(record, EnemyContract.State.Patrolling, 0)
	self:_moveToward(record, record.patrolTarget, dt)
end

function EnemyService:GetRogueTargets(): { Target }
	local targets = {} :: { Target }
	for _, record in self._records do
		if record.health > 0 and record.model:IsDescendantOf(workspace) then
			table.insert(targets, {
				id = record.id,
				team = EnemyContract.RogueTeam,
				character = record.model,
				rootPart = record.rootPart,
				userId = 0,
			})
		end
	end
	return targets
end

function EnemyService:GetTargets(): { Target }
	local targets = self:GetRogueTargets()
	for _, provider in self._targetProviders do
		for _, target in provider:GetTargets() do
			table.insert(targets, target)
		end
	end
	return targets
end

-- The robot or hatchling a commander's bullet meets before it gets to `stop`, if there
-- is one. Their bodies are only there for attacks, so an ordinary ray goes through them.
function EnemyService:FirstInPath(
	origin: Vector3,
	travel: Vector3,
	stop: RaycastResult?
): RaycastResult?
	local bullets = self._bullets
	if not bullets then
		local bodies = {} :: { Instance }
		for _, target in self:GetTargets() do
			if target.team ~= PlayerRole.Human then
				table.insert(bodies, target.character)
			end
		end
		local params = RaycastParams.new()
		params.CollisionGroup = PlayerRole.CollisionGroup.HumanWeaponQuery
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = bodies
		bullets = { params = params, isEmpty = #bodies == 0 }
		self._bullets = bullets
	end
	if bullets.isEmpty then
		return nil
	end
	local met = workspace:Spherecast(origin, BULLET_RADIUS, travel, bullets.params)
	return if met and (not stop or met.Distance < stop.Distance) then met else nil
end

function EnemyService:Stun(enemyId: string, seconds: number)
	for _, provider in self._targetProviders do
		if provider.Stun then
			provider:Stun(enemyId, seconds)
		end
	end
end

-- A kaiju has roared. Every robot that sees it drops what it was about to do and backs off.
function EnemyService:Flinch(character: Model, root: BasePart, reach: number, seconds: number)
	local now = os.clock()
	for _, record in self._records do
		if
			record.health > 0
			and record.state ~= EnemyContract.State.Staggered
			and RoarRules.IsInReach(root.Position, record.rootPart.Position, reach)
			and self:_hasLineOfSight(record, character, root)
		then
			record.flinchUntil = now + seconds
			record.flinchTo = RoarRules.BackTo(root.Position, record.rootPart.Position)
			record.forcePathRecompute = true
			self:_setAttack(record, EnemyContract.Attack.None)
			self:_setState(record, EnemyContract.State.Investigating, 0)
		end
	end
end

-- Runs when a rogue robot goes down, with whichever commander did it, if one did.
function EnemyService:SetDefeatedCallback(onDefeated: (model: Model, attacker: Player?) -> ())
	self._onDefeated = onDefeated
end

-- `bitAt` is where one of the kaiju's young was that did it.
function EnemyService:Damage(
	enemyId: string,
	amount: number,
	attacker: Player?,
	bitAt: Vector3?
): boolean
	local record = self._records[enemyId]
	if amount <= 0 or amount ~= amount then
		return false
	end
	if not record then
		for _, provider in self._targetProviders do
			if provider:Damage(enemyId, amount, attacker, bitAt) then
				return true
			end
		end
		return false
	end
	if record.health <= 0 then
		return false
	end
	local now = os.clock()
	record.health = math.max(0, record.health - amount)
	record.staggerDamage += amount
	if bitAt then
		self._senses:Tell(record.lookout, bitAt, now)
	elseif attacker == nil or PlayerRole.IsKaiju(attacker) then
		self._senses:Hit(record.lookout, now)
	end
	setAttributeIfChanged(record.model, EnemyContract.Attribute.Health, record.health)
	local enraged = record.health > 0
		and record.health / Config.Enemies.MaximumHealth <= Config.Enemies.EnragedHealthFraction
	if enraged ~= record.enraged then
		record.enraged = enraged
		setAttributeIfChanged(record.model, EnemyContract.Attribute.Enraged, enraged)
	end
	if record.health <= 0 then
		self._senses:Remove(enemyId)
		self:_clearPath(record)
		self:_setAttack(record, EnemyContract.Attack.None)
		self:_setState(record, EnemyContract.State.Defeated, 0)
		CollectionService:RemoveTag(record.model, EnemyContract.Tag)
		if self._onDefeated then
			self._onDefeated(record.model, attacker)
		end
		for _, descendant in record.model:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.Transparency = math.max(descendant.Transparency, 0.65)
				descendant.CanQuery = false
			end
		end
	elseif
		record.staggerDamage >= Config.Enemies.StaggerDamageThreshold
		and now - record.lastStaggerAt >= Config.Enemies.StaggerCooldownSeconds
	then
		record.staggerDamage = 0
		record.lastStaggerAt = now
		self:_setAttack(record, EnemyContract.Attack.None)
		self:_setState(record, EnemyContract.State.Staggered, now + Config.Enemies.StaggerSeconds)
	end
	return true
end

function EnemyService:Start()
	self._heartbeat = RunService.Heartbeat:Connect(function(dt)
		self._bullets = nil
		local phase = self._roundService:GetPhase()
		if phase ~= self._lastRoundPhase then
			self._lastRoundPhase = phase
			if phase == "Active" then
				-- Not before: until the draw is over, the map can still change.
				self:_spawnActors()
			end
		end
		if phase ~= "Active" then
			self._accumulator = 0
			return
		end
		self._accumulator += dt
		if self._accumulator < Config.Enemies.SampleIntervalSeconds then
			return
		end
		local sampleDt = self._accumulator
		self._accumulator = 0
		local now = os.clock()
		-- Robots leave the computer's own kaiju alone, as they always have.
		if KaijuLocator.Ai() == nil then
			self._senses:Begin(nil, now)
		end
		for _, record in self._records do
			self:_stepRecord(record, sampleDt, now)
		end
		if self._reportWatchers then
			self._reportWatchers(self._senses:Count())
		end
	end)
end

function EnemyService:Stop()
	if self._heartbeat then
		self._heartbeat:Disconnect()
		self._heartbeat = nil
	end
	self:ClearRound()
	if self._templateSource then
		self._templateSource:Destroy()
		self._templateSource = nil
	end
end

return EnemyService
