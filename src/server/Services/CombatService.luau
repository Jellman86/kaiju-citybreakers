--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CityState = require(ReplicatedStorage.Shared.World.CityState)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local ModularDestructibleContract = require(ReplicatedStorage.Shared.ModularDestructibleContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

type AbilityResult = Types.AbilityResult

type RateState = {
	tokens: number,
	lastRefill: number,
	lastHumanFire: number,
	lastBasicAttack: number,
	lastCharge: number,
	lastBeam: number,
	-- Rooted to the spot until a quake lands.
	plantedUntil: number,
}

-- One kaiju body and the player to credit for it, if a player is driving.
type KaijuBody = { character: Model, rootPart: BasePart, player: Player? }

type BeamSession = {
	token: number,
	sequence: number,
	direction: Vector3,
	endsAt: number,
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

-- A gunship on its usual circle is just inside this.
local QUAKE_ROCK_HEIGHT = 72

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

local function findVehicleId(part: BasePart): string?
	local candidate: Instance? = part
	while candidate and candidate ~= workspace do
		if candidate:IsA("Model") and CollectionService:HasTag(candidate, VehicleContract.Tag) then
			local id = candidate:GetAttribute(VehicleContract.Attribute.Id)
			return if typeof(id) == "string" and id ~= "" then id else nil
		end
		candidate = candidate.Parent
	end
	return nil
end

-- What EnemyService knows it by: a vehicle, or the rogue robot.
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
	self._nextBeamToken = 0

	return self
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
	for _, other in Players:GetPlayers() do
		if other ~= except then
			self._abilityEffectRemote:FireClient(other, {
				userId = userId,
				abilityId = result.abilityId,
				hit = result.hitCount > 0,
				origin = result.effectOrigin,
				target = result.effectTarget,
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

function CombatService:_damageHumansInBox(
	attackerCharacter: Model,
	hitboxCFrame: CFrame,
	hitboxSize: Vector3,
	damage: number
): number
	local overlapParams = OverlapParams.new()
	overlapParams.CollisionGroup = PlayerRole.CollisionGroup.KaijuDamageQuery
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = { attackerCharacter }

	local seen = {} :: { [Player]: boolean }
	local hitCount = 0
	for _, part in workspace:GetPartBoundsInBox(hitboxCFrame, hitboxSize, overlapParams) do
		local targetPlayer, humanoid = findPlayerCharacterFromPart(part)
		if
			targetPlayer
			and humanoid
			and not seen[targetPlayer]
			and PlayerRole.IsHuman(targetPlayer)
			and humanoid.Health > 0
		then
			seen[targetPlayer] = true
			humanoid:TakeDamage(damage)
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

local function getValidatedHumanAimDirection(rootPart: BasePart, requestedDirection: any): Vector3
	local fallback = rootPart.CFrame.LookVector
	local direction = MathValidation.NormalizeFiniteDirection(requestedDirection)
	if not direction then
		return fallback
	end
	if
		direction:Dot(fallback) < math.cos(math.rad(Config.Combat.HumanFireMaximumAimAngleDegrees))
	then
		return fallback
	end
	return direction
end

local function getValidatedKaijuHorizontalAimDirection(
	rootPart: BasePart,
	requestedDirection: any
): Vector3
	local rootForward = rootPart.CFrame.LookVector
	local fallback = Vector3.new(rootForward.X, 0, rootForward.Z)
	if fallback.Magnitude <= 0.001 then
		fallback = -Vector3.zAxis
	else
		fallback = fallback.Unit
	end
	local unit = MathValidation.NormalizeFiniteDirection(requestedDirection)
	if not unit then
		return fallback
	end

	local horizontalDirection = Vector3.new(unit.X, 0, unit.Z)
	if
		horizontalDirection.Magnitude <= 0.001
		or horizontalDirection.Unit:Dot(fallback) < math.cos(math.rad(75))
	then
		return fallback
	end
	return horizontalDirection.Unit
end

-- One blaster shot that landed; where it landed decides what it is worth.
function CombatService:_shootKaiju(player: Player, humanoid: Humanoid, hit: RaycastResult)
	local damage = Config.Combat.HumanFireDamage
	if self._weakSpotService then
		damage = self._weakSpotService:Strike(player, hit.Instance, humanoid, hit.Position, damage)
	end
	humanoid:TakeDamage(damage)
	if self._onKaijuDamaged then
		self._onKaijuDamaged(player, damage)
	end
end

function CombatService:_performHumanFire(player: Player, sequence: number, requestedDirection: any)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before firing")

	local now = os.clock()
	if not isReady(state.lastHumanFire, Config.Combat.HumanFireCooldownSeconds, now) then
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

	state.lastHumanFire = nextUse(state.lastHumanFire, Config.Combat.HumanFireCooldownSeconds, now)
	local direction = getValidatedHumanAimDirection(rootPart, requestedDirection)
	local head = character:FindFirstChild("Head")
	local origin = if head and head:IsA("BasePart")
		then head.Position
		else rootPart.Position + Vector3.new(0, Config.Combat.HumanFireOriginHeight, 0)
	local raycastParams = RaycastParams.new()
	raycastParams.CollisionGroup = PlayerRole.CollisionGroup.HumanWeaponQuery
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { character }
	raycastParams.IgnoreWater = true
	local result =
		workspace:Raycast(origin, direction * Config.Combat.HumanFireRange, raycastParams)
	local target = origin + direction * Config.Combat.HumanFireRange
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
			self:_shootKaiju(player, humanoid, result)
			hitCount = 1
		elseif KaijuLocator.AiFromPart(result.Instance) then
			local _, aiHumanoid = KaijuLocator.AiFromPart(result.Instance)
			if aiHumanoid then
				self:_shootKaiju(player, aiHumanoid, result)
				hitCount = 1
			end
		else
			local vehicleId = findTargetId(result.Instance)
			if
				vehicleId
				and findVehicleOwnerTeam(result.Instance) ~= PlayerRole.Human
				and self._enemyService:Damage(vehicleId, Config.Combat.HumanFireDamage)
			then
				hitCount = 1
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
	})
end

-- What the kaiju's chosen evolutions add to every attack.
function CombatService:_structureMultiplier(): number
	return if self._hasEvolution and self._hasEvolution("siege_shockwave") then 1.35 else 1
end

function CombatService:_vehicleMultiplier(): number
	return if self._hasEvolution and self._hasEvolution("mob_aa_pulse") then 2 else 1
end

-- Lands one smash in front of a kaiju. Returns what it hit and where.
function CombatService:_landSmash(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	forward: Vector3,
	humanDamage: number
): (number, Vector3)
	local overlapParams = OverlapParams.new()
	overlapParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	overlapParams.ExcludeInstances = { character }

	local attackCFrame = CFrame.lookAt(rootPart.Position, rootPart.Position + forward)
	local hitboxCFrame = attackCFrame * CFrame.new(0, 0, -Config.Combat.BasicAttackForwardOffset)
	local parts = workspace:GetPartBoundsInBox(
		hitboxCFrame,
		Config.Combat.BasicAttackHitboxSize,
		overlapParams
	)
	-- The blow lands on whatever stands closest, not in engine order.
	local reach = {} :: { [BasePart]: number }
	for _, part in parts do
		reach[part] = (part:GetClosestPointOnSurface(rootPart.Position) - rootPart.Position).Magnitude
	end
	table.sort(parts, function(a, b)
		return reach[a] < reach[b]
	end)
	local seen = {} :: { [Model]: boolean }
	local seenVehicles = {} :: { [string]: boolean }
	local hitCount = 0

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
			if self._enemyService:Damage(vehicleId, Config.Combat.BasicAttackHumanDamage) then
				hitCount += 1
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
					Config.Combat.BasicAttackDamage * smashMult * KaijuRoster.Of(character).smash,
					{
						attackType = "Smash",
						position = hitboxCFrame.Position,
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
	hitCount += self:_damageHumansInBox(
		character,
		hitboxCFrame,
		Config.Combat.BasicAttackHitboxSize,
		humanDamage
	)
	hitCount += self:_damageTurretsInBox(
		character,
		hitboxCFrame,
		Config.Combat.BasicAttackHitboxSize,
		Config.Combat.BasicAttackTurretDamage
	)
	return hitCount, hitboxCFrame.Position
end

function CombatService:_performBasicAttack(
	player: Player,
	sequence: number,
	requestedDirection: any
)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before performing an attack")

	local now = os.clock()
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

	local forward = getValidatedKaijuHorizontalAimDirection(rootPart, requestedDirection)
	local hitCount, struckAt =
		self:_landSmash(player, character, rootPart, forward, Config.Combat.BasicAttackHumanDamage)
	self:_sendResult(player, {
		accepted = true,
		abilityId = "basic",
		sequence = sequence,
		hitCount = hitCount,
		effectOrigin = rootPart.Position,
		effectTarget = struckAt,
	})
end

-- Launches a kaiju forward and breaks whatever it meets on the way.
function CombatService:_launchCharge(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	forward: Vector3,
	onImpact: (position: Vector3) -> ()
)
	local chargeThreatId = publishThreat(
		"Charge",
		rootPart.Position,
		forward,
		Config.Combat.ChargeImpactHitboxSize.X * 0.5,
		Config.StarterKaiju.ChargeSpeed * Config.Combat.ChargeDurationSeconds,
		Config.Combat.ChargeDurationSeconds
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
	overlapParams.MaxParts = Config.Combat.MaximumChargeStructures * 2
	local seen = {} :: { [Model]: boolean }
	local seenVehicles = {} :: { [string]: boolean }
	local seenChunks = {} :: { [BasePart]: boolean }
	local seenTurrets = {} :: { [string]: boolean }
	local impactCount = 0
	task.spawn(function()
		local endsAt = os.clock() + Config.Combat.ChargeDurationSeconds
		while os.clock() < endsAt and rootPart.Parent and self:_canAct(character) do
			local impactCFrame = rootPart.CFrame
				* CFrame.new(0, 0, -Config.Combat.ChargeImpactForwardOffset)
			local parts = workspace:GetPartBoundsInBox(
				impactCFrame,
				Config.Combat.ChargeImpactHitboxSize,
				overlapParams
			)
			self:_damageHumansInBox(
				character,
				impactCFrame,
				Config.Combat.ChargeImpactHitboxSize,
				Config.Combat.ChargeHumanDamage
			)
			for _, part in parts do
				if
					self._modularDestructionService
					and CollectionService:HasTag(part, ModularDestructibleContract.ChunkTag)
				then
					if
						not seenChunks[part]
						and impactCount < Config.Combat.MaximumChargeStructures
					then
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
						self._enemyService:Damage(
							vehicleId,
							Config.Combat.ChargeHumanDamage * self:_vehicleMultiplier()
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
							Config.Combat.ChargeImpactDamage * self:_structureMultiplier(),
							{
								attackType = "Charge",
								position = impactCFrame.Position,
							}
						)
					then
						impactCount += 1
						onImpact(part.Position)
						if impactCount >= Config.Combat.MaximumChargeStructures then
							break
						end
					end
				end
			end
			impactCount += self:_damageTurretsInBox(
				character,
				impactCFrame,
				Config.Combat.ChargeImpactHitboxSize,
				Config.Combat.ChargeTurretDamage,
				seenTurrets
			)
			if impactCount >= Config.Combat.MaximumChargeStructures then
				break
			end
			RunService.Heartbeat:Wait()
		end
	end)

	task.delay(Config.Combat.ChargeDurationSeconds, function()
		clearThreat(chargeThreatId)
		velocity:Destroy()
		attachment:Destroy()
	end)
end

function CombatService:_performCharge(player: Player, sequence: number, requestedDirection: any)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before performing a charge")

	local now = os.clock()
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
	local forward = getValidatedKaijuHorizontalAimDirection(rootPart, requestedDirection)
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

local function getValidatedBeamDirection(rootPart: BasePart, requestedDirection: any): Vector3
	local fallback = rootPart.CFrame.LookVector
	local direction = MathValidation.NormalizeFiniteDirection(requestedDirection)
	if not direction then
		return fallback
	end
	local horizontalDirection = Vector3.new(direction.X, 0, direction.Z)
	local horizontalForward = Vector3.new(fallback.X, 0, fallback.Z)
	if
		horizontalDirection.Magnitude < 0.1
		or horizontalForward.Magnitude < 0.1
		or horizontalDirection.Unit:Dot(horizontalForward.Unit) < math.cos(math.rad(75))
	then
		return fallback
	end

	local clampedY = math.clamp(direction.Y, -0.7, 0.7)
	local horizontalScale = math.sqrt(math.max(0, 1 - clampedY * clampedY))
	return horizontalDirection.Unit * horizontalScale + Vector3.new(0, clampedY, 0)
end

-- One beam sample. Returns hits, the mouth it left and the point it reached.
function CombatService:_castBeam(
	player: Player?,
	character: Model,
	rootPart: BasePart,
	requestedDirection: Vector3
): (number, Vector3, Vector3)
	local aimDirection = getValidatedBeamDirection(rootPart, requestedDirection)
	local head = character:FindFirstChild("Head")
	local origin = if head and head:IsA("BasePart")
		then head.Position
			+ Vector3.new(0, Config.Combat.BeamMouthVerticalOffset, 0)
			+ aimDirection * Config.Combat.BeamMouthForwardOffset
		else rootPart.Position + Vector3.new(0, Config.Combat.BeamOriginHeight, 0)
	local overbeam = self._hasEvolution and self._hasEvolution("siege_overbeam")
	local vehicleDmg = Config.Combat.BeamVehicleDamage * self:_vehicleMultiplier()
	local beamRange = Config.Combat.BeamRange * (if overbeam then 1.3 else 1.0)
	local beamTurretDmg = Config.Combat.BeamTurretDamage * (if overbeam then 1.3 else 1.0)
	-- The attack query cannot see terrain, so hills are found separately.
	local landParams = RaycastParams.new()
	landParams.FilterType = Enum.RaycastFilterType.Include
	landParams.FilterDescendantsInstances = { workspace.Terrain }
	landParams.IgnoreWater = true
	local land = workspace:Raycast(origin, aimDirection * beamRange, landParams)
	local reach = if land then land.Distance else beamRange
	local direction = aimDirection * reach
	local raycastParams = RaycastParams.new()
	raycastParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	raycastParams.FilterDescendantsInstances = { character }
	raycastParams.IgnoreWater = true

	local raycastResult =
		workspace:Spherecast(origin, Config.Combat.BeamCastRadius, direction, raycastParams)
	local target = origin + direction
	local hitCount = 0
	if raycastResult then
		target = raycastResult.Position
		if
			self._modularDestructionService
			and CollectionService:HasTag(
				raycastResult.Instance,
				ModularDestructibleContract.ChunkTag
			)
		then
			if
				self._modularDestructionService:DamageChunk(
					raycastResult.Instance,
					aimDirection,
					player
				)
			then
				hitCount += 1
			end
		end
		local structure = findDestructible(raycastResult.Instance)
		if
			structure
			and self._destructionService:Damage(player, structure, Config.Combat.BeamDamage, {
				attackType = "Beam",
				position = raycastResult.Position,
				normal = raycastResult.Normal,
			})
		then
			hitCount += 1
		end
		local vehicleId = findTargetId(raycastResult.Instance)
		if vehicleId and self._enemyService:Damage(vehicleId, vehicleDmg) then
			hitCount += 1
		end
	end

	-- A gun is only burned when nothing solid stopped the beam first. Both casts
	-- use the same radius, so their distances compare directly.
	local turretReach = if raycastResult then raycastResult.Distance else reach
	local turretModels = CollectionService:GetTagged(TurretContract.Tag)
	if #turretModels > 0 then
		local turretParams = RaycastParams.new()
		turretParams.FilterType = Enum.RaycastFilterType.Include
		turretParams.FilterDescendantsInstances = turretModels
		turretParams.IgnoreWater = true
		local turretResult =
			workspace:Spherecast(origin, Config.Combat.BeamCastRadius, direction, turretParams)
		if turretResult and turretResult.Distance <= turretReach then
			local turretId = findTurretId(turretResult.Instance)
			if turretId and self._turretService:Damage(turretId, beamTurretDmg) then
				hitCount += 1
				if (turretResult.Position - origin).Magnitude < (target - origin).Magnitude then
					target = turretResult.Position
				end
			end
		end
	end

	local characterRaycastParams = RaycastParams.new()
	characterRaycastParams.CollisionGroup = PlayerRole.CollisionGroup.HumanWeaponQuery
	characterRaycastParams.FilterType = Enum.RaycastFilterType.Exclude
	characterRaycastParams.FilterDescendantsInstances = { character }
	characterRaycastParams.IgnoreWater = true
	local characterResult = workspace:Spherecast(
		origin,
		Config.Combat.BeamHumanCastRadius,
		direction,
		characterRaycastParams
	)
	if characterResult then
		local targetPlayer, humanoid = findPlayerCharacterFromPart(characterResult.Instance)
		if
			targetPlayer
			and humanoid
			and PlayerRole.IsHuman(targetPlayer)
			and humanoid.Health > 0
		then
			humanoid:TakeDamage(Config.Combat.BeamHumanDamage)
			hitCount += 1
			if (characterResult.Position - origin).Magnitude < (target - origin).Magnitude then
				target = characterResult.Position
			end
		end
	end
	return hitCount, origin, target
end

function CombatService:_sampleBeam(player: Player, session: BeamSession): boolean
	if self._roundService:GetPhase() ~= "Active" then
		return false
	end
	local character, rootPart = self:_getLivingCharacter(player)
	if not character or not rootPart then
		return false
	end

	local hitCount, origin, target = self:_castBeam(player, character, rootPart, session.direction)
	self:_sendResult(player, {
		accepted = true,
		abilityId = "beamTick",
		sequence = session.sequence,
		hitCount = hitCount,
		effectOrigin = origin,
		effectTarget = target,
	})
	return true
end

function CombatService:_performBeam(player: Player, sequence: number, requestedDirection: any)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before performing a beam")

	local now = os.clock()
	local rejectionReason = nil :: string?
	if not isReady(state.lastBeam, Config.Combat.BeamCooldownSeconds, now) then
		rejectionReason = "cooldown"
	elseif self._roundService:GetPhase() ~= "Active" then
		rejectionReason = "round_inactive"
	end
	local character, rootPart = self:_getLivingCharacter(player)
	if not character or not rootPart then
		rejectionReason = "invalid_character"
	end
	if character and KaijuRoster.Of(character).special ~= "Beam" then
		rejectionReason = "wrong_kaiju"
	end
	if rejectionReason or not rootPart then
		self:_sendResult(player, {
			accepted = false,
			abilityId = "beam",
			sequence = sequence,
			hitCount = 0,
			reason = rejectionReason,
		})
		return
	end

	state.lastBeam = nextUse(state.lastBeam, Config.Combat.BeamCooldownSeconds, now)
	self._nextBeamToken += 1
	local session: BeamSession = {
		token = self._nextBeamToken,
		sequence = sequence,
		direction = getValidatedBeamDirection(rootPart, requestedDirection),
		endsAt = now + Config.Combat.BeamDurationSeconds,
	}
	local overbeam = self._hasEvolution and self._hasEvolution("siege_overbeam")
	local beamRange = Config.Combat.BeamRange * (if overbeam then 1.3 else 1.0)
	local beamThreatId = publishThreat(
		"Beam",
		rootPart.Position + Vector3.new(0, Config.Combat.BeamOriginHeight, 0),
		session.direction,
		Config.Combat.BeamCastRadius,
		beamRange,
		Config.Combat.BeamDurationSeconds
	)
	self._beamSessions[player] = session
	self:_sendResult(player, {
		accepted = true,
		abilityId = "beamStart",
		sequence = sequence,
		hitCount = 0,
	})

	task.spawn(function()
		while self._beamSessions[player] == session and os.clock() < session.endsAt do
			local _, liveRoot = self:_getLivingCharacter(player)
			if liveRoot then
				updateThreatAim(
					beamThreatId,
					liveRoot.Position + Vector3.new(0, Config.Combat.BeamOriginHeight, 0),
					session.direction
				)
			end
			if not self:_sampleBeam(player, session) then
				break
			end
			task.wait(Config.Combat.BeamSampleIntervalSeconds)
		end
		clearThreat(beamThreatId)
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

function CombatService:_updateBeamAim(player: Player, sequence: number, requestedDirection: any)
	local session = self._beamSessions[player]
	if not session or session.sequence ~= sequence or os.clock() >= session.endsAt then
		return
	end
	local _, rootPart = self:_getLivingCharacter(player)
	if rootPart then
		session.direction = getValidatedBeamDirection(rootPart, requestedDirection)
	end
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
	local vehicleDamage = ring.humanDamage * self:_vehicleMultiplier()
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
			and structures < Config.Combat.QuakeStructuresPerRing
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
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if vehicle:IsA("Model") and not seen[vehicle] and vehicle:IsDescendantOf(workspace) then
			local offset = vehicle:GetPivot().Position - origin
			-- The quake throws up rocks, so flying low is no protection from it.
			if offset.Magnitude <= radius and offset.Y < QUAKE_ROCK_HEIGHT then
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
		if body and root and humanoid and not seen[target] then
			if (root.Position - origin).Magnitude <= radius then
				seen[target] = true
				if groundBelow(root, Config.Combat.QuakeClearanceStuds, body) then
					humanoid:TakeDamage(ring.humanDamage)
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
			self:_landQuakeRing(player, character, origin, ring, reach, seen)
		end
		clearThreat(quakeThreatId)
	end)
end

function CombatService:_performQuake(player: Player, sequence: number)
	local state = self._rateStates[player]
	assert(state, "Rate state must exist before performing a quake")
	local now = os.clock()
	local character, rootPart = self:_getLivingCharacter(player)
	local reason = nil :: string?
	if not isReady(state.lastBeam, Config.Combat.QuakeCooldownSeconds, now) then
		reason = "cooldown"
	elseif self._roundService:GetPhase() ~= "Active" then
		reason = "round_inactive"
	elseif not character or not rootPart then
		reason = "invalid_character"
	elseif KaijuRoster.Of(character).special ~= "Quake" then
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
	state.lastBeam = nextUse(state.lastBeam, Config.Combat.QuakeCooldownSeconds, now)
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
	self:_broadcastEffect(nil, KaijuLocator.AiUserId, {
		accepted = true,
		abilityId = "basic",
		sequence = 0,
		hitCount = 1,
		effectOrigin = rootPart.Position,
		effectTarget = rootPart.Position + forward * Config.Combat.BasicAttackForwardOffset,
	})
	task.delay(Config.Combat.SmashWindupSeconds + Config.Combat.SmashStrikeSeconds, function()
		if self:_canAct(character) then
			self:_landSmash(nil, character, rootPart, forward, Config.AiKaiju.SmashHumanDamage)
		end
	end)
end

-- A warning, not an attack: it has chosen where to go next.
function CombatService:AiRoar(rootPart: BasePart)
	self:_broadcastEffect(nil, KaijuLocator.AiUserId, {
		accepted = true,
		abilityId = "roar",
		sequence = 0,
		hitCount = 0,
		effectOrigin = rootPart.Position,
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
	local beamRange = Config.Combat.BeamRange * (if overbeam then 1.3 else 1.0)
	local aiBeamThreatId = publishThreat(
		"Beam",
		rootPart.Position + Vector3.new(0, Config.Combat.BeamOriginHeight, 0),
		initialDir,
		Config.Combat.BeamCastRadius,
		beamRange,
		seconds
	)
	self:_broadcastEffect(
		nil,
		userId,
		{ accepted = true, abilityId = "beamStart", sequence = 0, hitCount = 0 }
	)
	if windupSeconds and windupSeconds > 0 then
		task.wait(windupSeconds)
	end
	local endsAt = os.clock() + seconds
	while os.clock() < endsAt and self:_canAct(character) do
		local direction = getDirection()
		if not direction then
			break
		end
		updateThreatAim(
			aiBeamThreatId,
			rootPart.Position + Vector3.new(0, Config.Combat.BeamOriginHeight, 0),
			direction
		)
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
end

function CombatService:_onAbilityRequest(player: Player, payload: any)
	if not self:_consumeRateToken(player) then
		return
	end

	if typeof(payload) ~= "table" then
		return
	end

	local abilityId = payload.abilityId
	local sequence = payload.sequence
	if
		(
			abilityId ~= "humanFire"
			and abilityId ~= "basic"
			and abilityId ~= "charge"
			and abilityId ~= "beam"
			and abilityId ~= "beamAim"
			and abilityId ~= "quake"
		)
		or typeof(sequence) ~= "number"
		or sequence % 1 ~= 0
		or sequence < 1
	then
		return
	end

	if abilityId == "humanFire" then
		self:_performHumanFire(player, sequence, payload.aimDirection)
	elseif abilityId == "basic" then
		self:_performBasicAttack(player, sequence, payload.aimDirection)
	elseif abilityId == "charge" then
		self:_performCharge(player, sequence, payload.aimDirection)
	elseif abilityId == "beamAim" then
		self:_updateBeamAim(player, sequence, payload.aimDirection)
	elseif abilityId == "quake" then
		self:_performQuake(player, sequence)
	else
		self:_performBeam(player, sequence, payload.aimDirection)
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
			humanoid:TakeDamage(Config.MixedScale.ContactDamage)

			local humanRoot = humanCharacter:FindFirstChild("HumanoidRootPart")
			if humanRoot and humanRoot:IsA("BasePart") and humanoid.Health > 0 then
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
function CombatService:_applyTrample()
	if self._roundService:GetPhase() ~= "Active" then
		return
	end
	for _, body in self:_kaijuBodies() do
		local character, rootPart, player = body.character, body.rootPart, body.player
		local velocity = rootPart.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		if velocity.Magnitude < 4 then
			continue
		end
		local overlapParams = OverlapParams.new()
		overlapParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
		overlapParams.FilterType = Enum.RaycastFilterType.Exclude
		overlapParams.FilterDescendantsInstances = { character }
		local crushed = 0
		local seen = {} :: { [Model]: boolean }
		for _, part in
			workspace:GetPartBoundsInBox(
				CFrame.new(rootPart.Position + velocity.Unit * 6),
				Config.Combat.TrampleSize,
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
						}
					)
				then
					crushed += 1
					if crushed >= Config.Combat.MaximumTramplesPerStep then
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
			self._trampleAccumulator += deltaTime
			if self._trampleAccumulator >= Config.Combat.TrampleIntervalSeconds then
				self._trampleAccumulator = 0
				self:_applyTrample()
			end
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
	clearThreat(nil)
	self._contactAccumulator = 0
end

return CombatService
