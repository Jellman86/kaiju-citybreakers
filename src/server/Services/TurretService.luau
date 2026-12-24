--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local KaijuIntel = require(ReplicatedStorage.Shared.KaijuIntel)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local SafeDescent = require(script.Parent.Parent.World.SafeDescent)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TurretDefinitions = require(ReplicatedStorage.Shared.TurretDefinitions)
local UnitTactics = require(script.Parent.Parent.World.UnitTactics)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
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
}

type TurretRecord = {
	model: Model,
	muzzle: BasePart,
	captureZone: BasePart?,
	profile: TurretProfile,
	lastShotAt: number,
	shotSequence: number,
	captureTeam: string,
	captureProgress: number,
	targetUserId: number,
	targetEntityId: string,
	targetAcquiredAt: number,
	health: number,
	maxHealth: number,
	tier: number,
	ownerUserId: number,
	isRuntimePlaced: boolean,
	supportStructureId: string,
	crestPart: Part?,
	upgradePrompt: ProximityPrompt?,
	upgradeConnection: RBXScriptConnection?,
	pilot: Player?,
	pilotLastInputAt: number,
	pilotLastAimDir: Vector3?,
	pilotSequence: number,
	pilotPrompt: ProximityPrompt?,
	pilotPromptConnection: RBXScriptConnection?,
	restDirection: Vector3,
	seed: number,
	smoothedAimPosition: Vector3?,
	partStates: { [BasePart]: { transparency: number, canQuery: boolean } },
}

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
}

local TEAM_COLORS = table.freeze({
	Neutral = Color3.fromRGB(145, 150, 160),
	Human = Color3.fromRGB(65, 171, 255),
	Kaiju = Color3.fromRGB(255, 111, 62),
	Contested = Color3.fromRGB(255, 210, 68),
})

local WRECK_SECONDS = 4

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
		})
	end
	return targets
end

function TurretService:_setPresentation(record: TurretRecord, state: string, team: string)
	local zone = record.captureZone
	if not zone then
		return
	end
	local colorKey = if state == TurretContract.State.Contested then "Contested" else team
	local color = TEAM_COLORS[colorKey] or TEAM_COLORS.Neutral
	local capturing = state == TurretContract.State.Capturing
	local ring = zone:FindFirstChild("CaptureRing")
	if ring and ring:IsA("CylinderHandleAdornment") then
		ring.Color3 = color
		ring.Transparency = if capturing then 0.1 else 0.45
		return
	end
	zone.Color = color
	zone.Transparency = if capturing then 0.48 else 0.72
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
	local presentationTeam = if state == TurretContract.State.Capturing
		then captureTeam
		else ownerTeam
	self:_setPresentation(record, state, presentationTeam)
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

function TurretService:_reset(record: TurretRecord)
	self:_clearTarget(record)
	self:_releasePilot(record, false)
	record.lastShotAt = -math.huge
	record.shotSequence = 0
	if not record.isRuntimePlaced then
		record.ownerUserId = 0
		setAttributeIfChanged(record.model, TurretContract.Attribute.OwnerUserId, 0)
	end
	for part, state in record.partStates do
		if part.Parent then
			part.Transparency = state.transparency
			part.CanQuery = state.canQuery
		end
	end
	self:_setCaptureState(
		record,
		if record.isRuntimePlaced then PlayerRole.Human else TurretContract.NeutralTeam,
		if record.isRuntimePlaced then TurretContract.State.Owned else TurretContract.State.Neutral,
		if record.isRuntimePlaced then PlayerRole.Human else TurretContract.NeutralTeam,
		if record.isRuntimePlaced then 1 else 0
	)
	record.tier = 1
	record.maxHealth = Config.Turrets.MaximumHealth
	record.health = record.maxHealth
	self:_syncTierVisuals(record)
	setAttributeIfChanged(record.model, TurretContract.Attribute.ShotSequence, 0)
	setAttributeIfChanged(record.model, TurretContract.Attribute.Health, record.health)
	setAttributeIfChanged(record.model, TurretContract.Attribute.MaxHealth, record.maxHealth)
	setAttributeIfChanged(record.model, TurretContract.Attribute.Tier, record.tier)
end

function TurretService:_syncTierVisuals(record: TurretRecord)
	local stats = EconomyContract.TurretTiers[record.tier] or EconomyContract.TurretTiers[1]
	setAttributeIfChanged(record.model, TurretContract.Attribute.Tier, record.tier)
	if stats.crestColor and record.health > 0 then
		if not record.crestPart or not record.crestPart.Parent then
			local crest = Instance.new("Part")
			crest.Name = "TurretTierCrest"
			crest.Shape = Enum.PartType.Cylinder
			crest.Size = Vector3.new(0.6, 11, 11)
			crest.Material = Enum.Material.Neon
			crest.Transparency = 0.35
			crest.Anchored = true
			crest.CanCollide = false
			crest.CanTouch = false
			crest.CanQuery = false
			crest.CastShadow = false
			local pivot = record.model:GetPivot()
			crest.CFrame = CFrame.new(pivot.Position + Vector3.new(0, -1.8, 0))
				* CFrame.Angles(0, 0, math.rad(90))
			crest.Parent = record.model
			record.crestPart = crest
		end
		if record.crestPart then
			record.crestPart.Color = stats.crestColor
			record.crestPart.Transparency = if record.tier >= 3 then 0.2 else 0.45
		end
	elseif record.crestPart then
		record.crestPart:Destroy()
		record.crestPart = nil
	end
	if record.upgradePrompt then
		local nextTier = record.tier + 1
		local cost = EconomyContract.GetUpgradeCost(nextTier)
		local ownerTeam = record.model:GetAttribute(TurretContract.Attribute.OwnerTeam)
		local show = record.health > 0 and ownerTeam == PlayerRole.Human and cost ~= nil
		record.upgradePrompt.Enabled = show
		if show and cost then
			record.upgradePrompt.ActionText = `Upgrade T{nextTier} ({cost} pts)`
		end
	end
	if record.pilotPrompt then
		local ownerTeam = record.model:GetAttribute(TurretContract.Attribute.OwnerTeam)
		local show = record.health > 0 and ownerTeam == PlayerRole.Human
		record.pilotPrompt.Enabled = show
		if show then
			record.pilotPrompt.ActionText = if record.pilot then "Take it back" else "Man the gun"
		end
	end
end

function TurretService:_releasePilot(record: TurretRecord, blownOut: boolean)
	local pilot = record.pilot
	record.pilot = nil
	record.pilotLastInputAt = -math.huge
	record.pilotLastAimDir = nil
	setAttributeIfChanged(record.model, TurretContract.Attribute.PilotUserId, 0)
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
	local targetPos = record.muzzle.Position + dir * record.profile.Range
	setAttributeIfChanged(record.model, TurretContract.Attribute.AimActive, true)
	setAttributeIfChanged(record.model, TurretContract.Attribute.AimTargetPosition, targetPos)
	if action ~= "pilotFire" then
		return
	end
	local tierStats = EconomyContract.TurretTiers[record.tier] or EconomyContract.TurretTiers[1]
	-- Manual piloting grants a modest 1.2x overclock cadence bonus.
	local perkCadence = if self._getCadenceMultiplier then self._getCadenceMultiplier() else 1.0
	local fireInterval = record.profile.FireIntervalSeconds
		/ (tierStats.cadenceMultiplier * perkCadence * 1.2)
	if now - record.lastShotAt < fireInterval then
		return
	end
	record.lastShotAt = now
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
		local hit = workspace:Raycast(record.muzzle.Position, dir * record.profile.Range, params)
		local endPos = if hit then hit.Position else targetPos
		if hit then
			local kaiju = KaijuLocator.Character()
			local humanoid = kaiju
				and hit.Instance:IsDescendantOf(kaiju)
				and kaiju:FindFirstChildOfClass("Humanoid")
			local enemyId = EnemyContract.IdFromPart(hit.Instance)
			if enemyId then
				self._enemyService:Damage(
					enemyId,
					record.profile.KaijuDamage * tierStats.damageMultiplier
				)
			end
			if humanoid and humanoid.Health > 0 then
				local dmg = record.profile.KaijuDamage * tierStats.damageMultiplier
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
				humanoid:TakeDamage(dmg)
				if self._onTurretDamagedKaiju then
					self._onTurretDamagedKaiju(
						player.UserId,
						dmg * EconomyContract.ManualPilotPointBonus
					)
				end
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

function TurretService:SetCallbacks(callbacks: {
	onTurretCaptured: ((player: Player, turretId: string) -> ())?,
	onTurretDestroyed: ((turretId: string, model: Model) -> ())?,
	onTurretDamagedKaiju: ((ownerUserId: number, damage: number) -> ())?,
	getKaijuDamageMultiplier: (() -> number)?,
	getCadenceMultiplier: (() -> number)?,
})
	self._onTurretCaptured = callbacks.onTurretCaptured
	self._onTurretDestroyed = callbacks.onTurretDestroyed
	self._onTurretDamagedKaiju = callbacks.onTurretDamagedKaiju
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

	-- Clients turn the barrels, which needs every part of the gun at once.
	instance.ModelStreamingMode = Enum.ModelStreamingMode.Atomic

	local partStates = {} :: { [BasePart]: { transparency: number, canQuery: boolean } }
	for _, descendant in instance:GetDescendants() do
		if descendant:IsA("BasePart") then
			partStates[descendant] = {
				transparency = descendant.Transparency,
				canQuery = descendant.CanQuery,
			}
		end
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
	local displayName = string.gsub(profile.Id, "(%l)(%u)", "%1 %2")
	local upgradePrompt = Instance.new("ProximityPrompt")
	upgradePrompt.Style = Enum.ProximityPromptStyle.Custom
	upgradePrompt.Name = "UpgradeTurretPrompt"
	upgradePrompt.ObjectText = displayName
	upgradePrompt.ActionText = "Upgrade T2 (120 pts)"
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
	pilotPrompt.ActionText = "Man the gun"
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

	local record: TurretRecord = {
		model = instance,
		muzzle = muzzle,
		captureZone = if captureZone and captureZone:IsA("BasePart") then captureZone else nil,
		profile = profile,
		lastShotAt = -math.huge,
		shotSequence = 0,
		captureTeam = TurretContract.NeutralTeam,
		captureProgress = 0,
		targetUserId = 0,
		targetEntityId = "",
		targetAcquiredAt = 0,
		health = Config.Turrets.MaximumHealth,
		maxHealth = Config.Turrets.MaximumHealth,
		tier = 1,
		ownerUserId = if type(ownerAttr) == "number" then ownerAttr else 0,
		isRuntimePlaced = isRuntimePlaced,
		supportStructureId = if type(supportAttr) == "string" then supportAttr else "",
		crestPart = nil,
		upgradePrompt = upgradePrompt,
		upgradeConnection = nil,
		pilot = nil,
		pilotLastInputAt = -math.huge,
		pilotLastAimDir = nil,
		pilotSequence = 0,
		pilotPrompt = pilotPrompt,
		pilotPromptConnection = nil,
		restDirection = restDirection,
		seed = self._nextTurretSeed,
		smoothedAimPosition = nil,
		partStates = partStates,
	}
	self._records[instance] = record
	self._ids[turretId] = instance
	record.upgradeConnection = upgradePrompt.Triggered:Connect(function(player)
		if self._economyServiceRef then
			self:TryUpgrade(turretId, player, self._economyServiceRef)
		end
	end)
	record.pilotPromptConnection = pilotPrompt.Triggered:Connect(function(player)
		self:TryPilot(turretId, player)
	end)
	self:_reset(record)
end

function TurretService:SetEconomyService(economyService: any)
	self._economyServiceRef = economyService
end

function TurretService:TryUpgrade(turretId: string, player: Player, economyService: any): boolean
	local model = self._ids[turretId]
	local record = model and self._records[model]
	if
		not record
		or record.health <= 0
		or not PlayerRole.IsHuman(player)
		or model:GetAttribute(TurretContract.Attribute.OwnerTeam) ~= PlayerRole.Human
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
		or (root.Position - model:GetPivot().Position).Magnitude > 40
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
	local cost = EconomyContract.GetUpgradeCost(nextTier)
	if not cost or not economyService:TrySpend(player, cost) then
		return false
	end
	if record.ownerUserId == 0 then
		record.ownerUserId = player.UserId
		setAttributeIfChanged(record.model, TurretContract.Attribute.OwnerUserId, player.UserId)
	end
	local previousMax = record.maxHealth
	local stats = EconomyContract.TurretTiers[nextTier] or EconomyContract.TurretTiers[1]
	record.tier = nextTier
	record.maxHealth = math.round(Config.Turrets.MaximumHealth * stats.healthMultiplier)
	record.health = math.min(record.maxHealth, record.health + (record.maxHealth - previousMax))
	setAttributeIfChanged(record.model, TurretContract.Attribute.MaxHealth, record.maxHealth)
	setAttributeIfChanged(record.model, TurretContract.Attribute.Health, record.health)
	self:_syncTierVisuals(record)
	return true
end

function TurretService:HandleStructureCollapsed(structureId: string)
	if structureId == "" then
		return
	end
	local toDestroy = {} :: { string }
	for _, record in self._records do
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
	if record.crestPart then
		record.crestPart:Destroy()
		record.crestPart = nil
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
	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { record.model }
	raycastParams.IgnoreWater = false
	local result = workspace:Raycast(origin, targetPosition - origin, raycastParams)
	return result == nil or result.Instance:IsDescendantOf(entry.character), targetPosition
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

function TurretService:_findTarget(
	record: TurretRecord,
	ownerTeam: string,
	targets: { TargetEntry },
	incomingDamage: { [string]: number }
): (TargetEntry?, Vector3?)
	local byId: { [string]: TargetEntry } = {}
	local positionsById: { [string]: Vector3 } = {}
	local candidates: { UnitTactics.CombatTargetInfo } = {}
	local muzzlePos = record.muzzle.Position
	for _, entry in targets do
		if entry.team ~= ownerTeam then
			local distance = (entry.rootPart.Position - muzzlePos).Magnitude
			if distance <= record.profile.Range then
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
						isKaiju = entry.team == PlayerRole.Kaiju,
						distToCore = nearestCoreDistance(targetPosition),
					})
				end
			end
		end
	end
	if #candidates == 0 then
		return nil, nil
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
		}
	)
	if not chosenId then
		return nil, nil
	end
	return byId[chosenId], positionsById[chosenId]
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
		lockSeconds = record.profile.TargetLockSeconds,
	})
end

function TurretService:_damageTarget(
	target: TargetEntry,
	amount: number,
	ownerUserId: number?,
	pointMultiplier: number?,
	aimed: { pilot: Player, part: Instance, position: Vector3 }?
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
		target.humanoid:TakeDamage(finalAmount)
		if
			target.team == PlayerRole.Kaiju
			and ownerUserId
			and ownerUserId > 0
			and self._onTurretDamagedKaiju
		then
			self._onTurretDamagedKaiju(ownerUserId, finalAmount * (pointMultiplier or 1.0))
		end
	else
		self._enemyService:Damage(target.id, amount)
	end
end

function TurretService:_resolveHitscan(
	record: TurretRecord,
	ownerTeam: PlayerRole.Value,
	target: TargetEntry,
	targetPosition: Vector3
)
	local tierStats = EconomyContract.TurretTiers[record.tier] or EconomyContract.TurretTiers[1]
	local damage = (
		if target.team == PlayerRole.Human
			then record.profile.HumanDamage
			else record.profile.KaijuDamage
	) * tierStats.damageMultiplier
	self:_damageTarget(target, damage, record.ownerUserId)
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
	expectedDamage: number?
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
	local velocity = offset.Unit * record.profile.ProjectileSpeed
	local tierStats = EconomyContract.TurretTiers[record.tier] or EconomyContract.TurretTiers[1]
	self._projectiles[projectileId] = {
		id = projectileId,
		sourceModel = record.model,
		ownerTeam = ownerTeam,
		ownerUserId = if pilot then pilot.UserId else record.ownerUserId,
		pilot = pilot,
		pointMultiplier = pointMultiplier or 1.0,
		damageMultiplier = tierStats.damageMultiplier,
		profile = record.profile,
		targetEntityId = targetEntityId,
		expectedDamage = expectedDamage
			or (record.profile.KaijuDamage * tierStats.damageMultiplier),
		position = origin,
		velocity = velocity,
		expiresAt = now + record.profile.ProjectileLifetimeSeconds,
	}
	self._effectRemote:FireAllClients({
		phase = "Launch",
		projectileId = projectileId,
		turretId = turretId,
		effect = record.profile.Effect,
		ownerTeam = ownerTeam,
		origin = origin,
		velocity = velocity,
		lifetime = record.profile.ProjectileLifetimeSeconds,
		sequence = record.shotSequence,
	})
	return true
end

function TurretService:_tryFire(
	record: TurretRecord,
	targets: { TargetEntry },
	incomingDamage: { [string]: number },
	lastSeenKaiju: Vector3?,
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
	if record.pilot then
		return
	end
	local target, targetPosition = self:_findTarget(record, ownerTeam, targets, incomingDamage)
	if not target or not targetPosition then
		-- Owned idle guns sweep the horizon smoothly and return to rest, never snapping.
		self:_clearTarget(record, true)
		local idleActive, idleTarget = UnitTactics.ComputeTurretIdleAim(
			record.muzzle.Position,
			record.restDirection,
			record.seed,
			now,
			lastSeenKaiju,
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
	local desiredAim = self:_computeAimPoint(record, target, targetPosition, false)
	local smoothedAim = self:_smoothAim(record, desiredAim)
	if target.id ~= record.targetEntityId then
		self:_acquireTarget(record, target, smoothedAim, now)
		return
	end
	setAttributeIfChanged(record.model, TurretContract.Attribute.AimActive, true)
	setAttributeIfChanged(record.model, TurretContract.Attribute.AimTargetPosition, smoothedAim)
	if now - record.targetAcquiredAt < record.profile.TargetLockSeconds then
		return
	end
	setAttributeIfChanged(
		model,
		TurretContract.Attribute.TargetingState,
		TurretContract.TargetingState.Tracking
	)
	local tierStats = EconomyContract.TurretTiers[record.tier] or EconomyContract.TurretTiers[1]
	local perkCadence = if self._getCadenceMultiplier then self._getCadenceMultiplier() else 1.0
	local fireInterval = record.profile.FireIntervalSeconds
		/ (tierStats.cadenceMultiplier * perkCadence)
	if now - record.lastShotAt < fireInterval then
		return
	end

	-- Hold slow shells if in-flight shots are already lethal to a non-kaiju target.
	local hp = targetHealthOf(target)
	if
		record.profile.AttackKind == "Projectile"
		and target.team ~= PlayerRole.Kaiju
		and hp > 0
		and (incomingDamage[target.id] or 0) >= hp
	then
		return
	end

	record.shotSequence += 1
	local fired = true
	if record.profile.AttackKind == "Hitscan" then
		self:_resolveHitscan(record, ownerTeam, target, targetPosition)
	else
		local leadPoint = self:_computeAimPoint(record, target, targetPosition, true)
		local expectedDamage = (
			if target.team == PlayerRole.Human
				then record.profile.HumanDamage
				else record.profile.KaijuDamage
		) * tierStats.damageMultiplier
		fired = self:_launchProjectile(
			record,
			ownerTeam,
			leadPoint,
			now,
			nil,
			nil,
			target.id,
			expectedDamage
		)
		if fired then
			incomingDamage[target.id] = (incomingDamage[target.id] or 0) + expectedDamage
		end
	end
	if fired then
		record.lastShotAt = now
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

function TurretService:_applyProjectileDamage(
	projectile: ProjectileRecord,
	position: Vector3,
	directHit: Instance?
)
	local targets = self:_getTargets(getRoster())
	for _, entry in targets do
		if entry.team ~= projectile.ownerTeam then
			local direct = directHit ~= nil and directHit:IsDescendantOf(entry.character)
			local distance = (entry.rootPart.Position - position).Magnitude
			if
				(direct or distance <= projectile.profile.ImpactRadius)
				and (direct or self:_splashHasLineOfSight(projectile, entry, position))
			then
				local baseDamage = if entry.team == PlayerRole.Human
					then projectile.profile.HumanDamage
					else projectile.profile.KaijuDamage
				local scale = if direct or projectile.profile.ImpactRadius <= 0
					then 1
					else math.max(0.35, 1 - 0.65 * distance / projectile.profile.ImpactRadius)
				self:_damageTarget(
					entry,
					baseDamage * scale * projectile.damageMultiplier,
					projectile.ownerUserId,
					projectile.pointMultiplier,
					if direct
							and projectile.pilot
							and directHit
						then { pilot = projectile.pilot, part = directHit, position = position }
						else nil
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
		radius = projectile.profile.ImpactRadius,
	})
end

function TurretService:_stepProjectiles(dt: number, now: number)
	for _, projectile in self._projectiles do
		if now >= projectile.expiresAt then
			self:_finishProjectile(projectile, "Expire", projectile.position, nil)
			continue
		end
		local displacement = projectile.velocity * dt
		local raycastParams = RaycastParams.new()
		raycastParams.FilterType = Enum.RaycastFilterType.Exclude
		raycastParams.FilterDescendantsInstances = { projectile.sourceModel }
		raycastParams.IgnoreWater = false
		local result = workspace:Raycast(projectile.position, displacement, raycastParams)
		if result then
			self:_finishProjectile(projectile, "Impact", result.Position, result.Instance)
		else
			projectile.position += displacement
		end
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
		local runtimeToRemove = {} :: { Model }
		for model, record in self._records do
			if record.isRuntimePlaced then
				table.insert(runtimeToRemove, model)
			else
				self:_reset(record)
			end
		end
		for _, model in runtimeToRemove do
			model:Destroy()
		end
	end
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
	local intel = KaijuIntel.Read()
	local lastSeenKaiju = if intel then intel.position else nil
	for _, record in self._records do
		self:_updateCapture(record, roster, dt)
		self:_tryFire(record, targets, incomingDamage, lastSeenKaiju, now)
	end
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

function TurretService:Damage(turretId: string, amount: number): boolean
	local model = self._ids[turretId]
	local record = model and self._records[model]
	if not record or record.health <= 0 or amount <= 0 or amount ~= amount then
		return false
	end
	record.health = math.max(0, record.health - amount)
	setAttributeIfChanged(record.model, TurretContract.Attribute.Health, record.health)
	if record.health > 0 then
		return true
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
		self._onTurretDestroyed(turretId, record.model)
	end
	for part in record.partStates do
		if part.Parent then
			part.CanQuery = false
			part.Transparency = math.max(part.Transparency, 0.68)
		end
	end
	for projectileId, projectile in self._projectiles do
		if projectile.sourceModel == record.model then
			self._projectiles[projectileId] = nil
			self._effectRemote:FireAllClients({ phase = "Expire", projectileId = projectileId })
		end
	end
	if record.isRuntimePlaced then
		-- The wreck of a built gun clears away, which frees its spot and its
		-- place in the island's limit.
		task.delay(WRECK_SECONDS, function()
			record.model:Destroy()
		end)
	end
	return true
end

function TurretService:ActivateForAiDefence(isDefended: (cityId: string) -> boolean)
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
			self:_syncTierVisuals(record)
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
