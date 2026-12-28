--!strict

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local CityState = require(ReplicatedStorage.Shared.World.CityState)
local Config = require(ReplicatedStorage.Shared.Config)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local LastBlow = require(script.Parent.Parent.World.LastBlow)
local LastMinute = require(ReplicatedStorage.Shared.LastMinute)
local LocalizedDamage = require(ReplicatedStorage.Shared.LocalizedDamage)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local Types = require(ReplicatedStorage.Shared.Types)

type Components = DestructibleContract.Components
type DestructionEvent = Types.DestructionEvent
type DestructionState = Types.DestructionState
type StructureDamageContext = Types.StructureDamageContext
type SurfaceProfile = LocalizedDamage.SurfaceProfile
type StateCallback = (player: Player?, structure: Model, state: DestructionState) -> ()
-- Which way something that is about to come down goes over, if it does.
type Feller = (structure: Model, player: Player?) -> Vector3?

type StructureRecord = {
	structure: Model,
	structureId: string,
	maxHealth: number,
	materialProfile: string,
	components: Components,
	state: DestructionState,
	sequence: number,
	impactSequence: number,
	damageZoneState: string,
	surfaceProfile: SurfaceProfile,
	-- How much of each blow it feels.
	damageShare: number,
	otherShare: number,
	-- A round is about this one: a core, a power station, or a city that has to come down.
	isObjective: boolean,
	-- Its heart is out, and it stands until that has landed: nothing else touches it.
	isSpared: boolean,
	-- The city or town it stands in.
	homeId: string,
}

local DestructionService = {}
DestructionService.__index = DestructionService

local isFinitePositiveNumber = MathValidation.IsFinitePositiveNumber
local isFiniteVector3 = MathValidation.IsFiniteVector3

local function configureCollisionGroup(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

local function configureVisuals(components: Components)
	for _, variant in
		{
			components.intactVisual,
			components.damagedVisual,
			components.collapsedVisual,
		}
	do
		for _, descendant in variant:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.CanCollide = false
				descendant.CanTouch = false
				descendant.CanQuery = false
			end
		end
	end
end

local function setCollisionProxyActive(proxy: BasePart, active: boolean)
	proxy.Transparency = 1
	proxy.Anchored = true
	proxy.CanCollide = active
	proxy.CanTouch = false
	-- Queryable so buildings block turret sight lines and support rooftop guns.
	proxy.CanQuery = active
	proxy.CastShadow = false
end

function DestructionService.new(destructionStateRemote: RemoteEvent, onStateChanged: StateCallback)
	local self = setmetatable({}, DestructionService)

	self._destructionStateRemote = destructionStateRemote
	self._onStateChanged = onStateChanged
	self._records = {} :: { [Model]: StructureRecord }
	self._recordsById = {} :: { [string]: StructureRecord }
	self._connections = {} :: { RBXScriptConnection }
	self._citiesClosed = false
	self._feller = nil :: Feller?

	return self
end

function DestructionService:SetFeller(feller: Feller)
	self._feller = feller
end

function DestructionService:_configureCollisionGroups()
	configureCollisionGroup(DestructibleContract.DamageHitboxCollisionGroup)
	configureCollisionGroup(DestructibleContract.AttackQueryCollisionGroup)
	configureCollisionGroup("ModularChunk")

	PhysicsService:CollisionGroupSetCollidable(
		DestructibleContract.AttackQueryCollisionGroup,
		"Default",
		false
	)
	PhysicsService:CollisionGroupSetCollidable(
		DestructibleContract.AttackQueryCollisionGroup,
		DestructibleContract.DamageHitboxCollisionGroup,
		true
	)
	PhysicsService:CollisionGroupSetCollidable(
		DestructibleContract.AttackQueryCollisionGroup,
		"ModularChunk",
		true
	)
	PhysicsService:CollisionGroupSetCollidable(
		DestructibleContract.DamageHitboxCollisionGroup,
		"Default",
		false
	)
	PhysicsService:CollisionGroupSetCollidable(
		DestructibleContract.DamageHitboxCollisionGroup,
		DestructibleContract.DamageHitboxCollisionGroup,
		false
	)
	PhysicsService:CollisionGroupSetCollidable("ModularChunk", "Default", true)
	PhysicsService:CollisionGroupSetCollidable("ModularChunk", "ModularChunk", false)
end

function DestructionService:_applyCollisionState(record: StructureRecord, state: DestructionState)
	setCollisionProxyActive(record.components.intactCollision, state ~= "Collapsed")
	setCollisionProxyActive(record.components.collapsedCollision, state == "Collapsed")
	record.components.damageHitbox.CanQuery = state ~= "Collapsed"
end

function DestructionService:_setState(
	record: StructureRecord,
	state: DestructionState,
	player: Player?,
	way: Vector3?
): boolean
	local changed = record.state ~= state
	if changed then
		record.sequence += 1
	end
	record.state = state

	self:_applyCollisionState(record, state)
	record.structure:SetAttribute(DestructibleContract.Attribute.State, state)
	record.structure:SetAttribute(DestructibleContract.Attribute.StateSequence, record.sequence)
	local blueprintId = record.structure:GetAttribute(CityState.BlueprintAttribute)
	if type(blueprintId) == "string" then
		CityState.GetFolder()
			:SetAttribute(blueprintId, if state == "Collapsed" then way or true else nil)
	end

	if changed and player then
		self._onStateChanged(player, record.structure, state)
	end
	return changed
end

function DestructionService:_register(tagged: Instance)
	if not tagged:IsA("Model") or self._records[tagged] then
		return
	end

	local components, validationError = DestructibleContract.Validate(tagged)
	if not components then
		warn(`[DestructionService] Ignoring invalid destructible: {validationError}`)
		return
	end

	local structureId = tagged:GetAttribute(DestructibleContract.Attribute.StructureId) :: string
	if self._recordsById[structureId] then
		warn(`[DestructionService] Duplicate StructureId ignored: {structureId}`)
		return
	end

	local maxHealth = tagged:GetAttribute(DestructibleContract.Attribute.MaxHealth) :: number
	local materialProfile =
		tagged:GetAttribute(DestructibleContract.Attribute.MaterialProfile) :: string
	local surfaceProfile = LocalizedDamage.NormalizeSurfaceProfile(
		tagged:GetAttribute(DestructibleContract.Attribute.DamageSurfaceProfile)
	)
	local record: StructureRecord = {
		structure = tagged,
		structureId = structureId,
		maxHealth = maxHealth,
		materialProfile = materialProfile,
		components = components,
		state = "Intact",
		sequence = 0,
		impactSequence = 0,
		damageZoneState = LocalizedDamage.EmptyState,
		surfaceProfile = surfaceProfile,
		damageShare = 1,
		otherShare = 1,
		isObjective = false,
		isSpared = false,
		homeId = tostring(tagged:GetAttribute("HomeCityId")),
	}

	configureVisuals(components)
	components.damageHitbox.Transparency = 1
	components.damageHitbox.Anchored = true
	components.damageHitbox.CanCollide = false
	components.damageHitbox.CanTouch = false
	components.damageHitbox.CanQuery = true
	components.damageHitbox.CastShadow = false
	components.damageHitbox.CollisionGroup = DestructibleContract.DamageHitboxCollisionGroup

	self._records[tagged] = record
	self._recordsById[structureId] = record
	tagged:SetAttribute(DestructibleContract.Attribute.CurrentHealth, maxHealth)
	tagged:SetAttribute(DestructibleContract.Attribute.ImpactSequence, 0)
	tagged:SetAttribute(DestructibleContract.Attribute.DamageZoneState, LocalizedDamage.EmptyState)
	tagged:SetAttribute(DestructibleContract.Attribute.DamageSurfaceProfile, surfaceProfile)
	self:_setState(record, "Intact", nil)
end

function DestructionService:_unregister(tagged: Instance)
	if not tagged:IsA("Model") then
		return
	end

	local record = self._records[tagged]
	if not record then
		return
	end

	self._records[tagged] = nil
	if self._recordsById[record.structureId] == record then
		self._recordsById[record.structureId] = nil
	end
end

function DestructionService:Start()
	self:_configureCollisionGroups()

	table.insert(
		self._connections,
		CollectionService:GetInstanceAddedSignal(DestructibleContract.Tag)
			:Connect(function(instance)
				self:_register(instance)
			end)
	)
	table.insert(
		self._connections,
		CollectionService:GetInstanceRemovedSignal(DestructibleContract.Tag)
			:Connect(function(instance)
				self:_unregister(instance)
			end)
	)

	for _, tagged in CollectionService:GetTagged(DestructibleContract.Tag) do
		self:_register(tagged)
	end
end

function DestructionService:Damage(
	player: Player?,
	structure: Model,
	amount: number,
	context: StructureDamageContext
): boolean
	local record = self._records[structure]
	if
		not record
		or not isFinitePositiveNumber(amount)
		or typeof(context) ~= "table"
		or not LocalizedDamage.IsAttackType(context.attackType)
		or not isFiniteVector3(context.position)
		or (context.normal ~= nil and not isFiniteVector3(context.normal))
	then
		return false
	end

	local currentState = record.state
	if currentState == "Collapsed" or (record.isSpared and context.by ~= "Heart") then
		return false
	end

	local currentHealth = structure:GetAttribute(DestructibleContract.Attribute.CurrentHealth)
	if not isFinitePositiveNumber(currentHealth) then
		warn(`Invalid CurrentHealth on registered destructible {structure:GetFullName()}`)
		return false
	end

	-- A blow on a shield lands, and does nothing. So does one on a city while the kaiju
	-- is too weak for it.
	if CoreShield.Holds(structure:GetAttribute(CoreShield.PoweredAttribute)) then
		local hits = structure:GetAttribute(CoreShield.HitsAttribute)
		structure:SetAttribute(
			CoreShield.HitsAttribute,
			(if type(hits) == "number" then hits else 0) + 1
		)
		return true
	elseif self._citiesClosed and CityCoreContract.GetDefinition(record.homeId) then
		return true
	end

	local share = (if context.isPlain then record.damageShare else record.otherShare)
		* LastMinute.BlowTimes(record.isObjective, context.isRipple == true)
	local nextHealth = math.max(0, math.min(record.maxHealth, currentHealth - amount * share))
	local nextState: DestructionState = if nextHealth <= 0 then "Collapsed" else "Damaged"
	local zoneIndex = LocalizedDamage.ResolveImpactZone(
		record.components.damageHitbox,
		record.surfaceProfile,
		context.position
	)
	local impactPosition, impactNormal = LocalizedDamage.ResolveZoneFrame(
		record.components.damageHitbox,
		record.surfaceProfile,
		zoneIndex
	)
	local nextZoneState = LocalizedDamage.ApplyImpact(
		record.damageZoneState,
		zoneIndex,
		context.attackType,
		Config.Destruction.MaximumPersistentMarksPerStructure
	)
	record.damageZoneState = nextZoneState
	record.impactSequence += 1

	structure:SetAttribute(DestructibleContract.Attribute.CurrentHealth, nextHealth)
	structure:SetAttribute(DestructibleContract.Attribute.DamageZoneState, record.damageZoneState)
	structure:SetAttribute(DestructibleContract.Attribute.ImpactSequence, record.impactSequence)
	local way: Vector3? = nil
	if nextState == "Collapsed" and self._feller and not self._isToppling then
		way = if context.fallsStraight then nil else self._feller(structure, player)
	end
	local stateChanged = self:_setState(record, nextState, nil, way)

	local payload: DestructionEvent = {
		structureId = record.structureId,
		state = nextState,
		stateSequence = record.sequence,
		impactSequence = record.impactSequence,
		position = impactPosition,
		normal = impactNormal,
		attackType = context.attackType,
		zoneIndex = zoneIndex,
		zoneState = record.damageZoneState,
		materialProfile = record.materialProfile,
	}
	self._destructionStateRemote:FireAllClients(payload)

	-- Invoke state callbacks after firing the Damage payload so re-entrant
	-- Repair calls (e.g. Aegis Shield) always emit strictly newer sequences.
	if stateChanged or nextState == "Damaged" then
		LastBlow.NoteCity(context.by or (if context.isPlain then "Fists" else "Power"), player)
		self._isWaste = context.isWaste == true
		self._onStateChanged(player, record.structure, nextState)
		self._isWaste = false
	end

	return true
end

-- Brings something down whatever it can still take, and nobody's doing.
function DestructionService:Topple(structure: Model): boolean
	local record = self._records[structure]
	if not record then
		return false
	end
	self._isToppling = true
	local ok, fell = pcall(function()
		return self:Damage(nil, structure, 1e6, {
			attackType = "Smash",
			position = record.components.damageHitbox.Position,
		})
	end)
	self._isToppling = false
	if not ok then
		warn(`[DestructionService] {fell}`)
	end
	return ok and fell
end

-- Whether what is falling this moment is nobody's doing, and so feeds nobody.
function DestructionService:IsToppling(): boolean
	return self._isToppling == true
end

-- Whether what is falling this moment is being walked through on a rampage, or blown up by
-- its neighbour. That is no food either, but it does count.
function DestructionService:IsWaste(): boolean
	return self._isWaste == true
end

-- Whether nothing in a city can be hurt. The towns always can.
function DestructionService:SetCitiesClosed(closed: boolean)
	self._citiesClosed = closed
end

-- Until it is next reset, only its own heart brings it down.
function DestructionService:Spare(structure: Model)
	local record = self._records[structure]
	if record then
		record.isSpared = true
	end
end

-- Makes something tougher until it is next reset: against plain blows, and if it is given
-- against everything else. Only what a round is about is, and that feels the last minute.
function DestructionService:SetDamageShare(structure: Model, share: number, other: number?)
	local record = self._records[structure]
	if record then
		record.damageShare = share
		record.otherShare = other or share
		record.isObjective = true
	end
end

function DestructionService:Repair(structure: Model, amount: number): boolean
	local record = self._records[structure]
	if
		not record
		or not isFinitePositiveNumber(amount)
		or record.state == "Collapsed"
		or record.isSpared
	then
		return false
	end
	local currentHealth = structure:GetAttribute(DestructibleContract.Attribute.CurrentHealth)
	if not isFinitePositiveNumber(currentHealth) or currentHealth >= record.maxHealth then
		return false
	end
	local nextHealth = math.min(record.maxHealth, currentHealth + amount)
	local nextState: DestructionState = if nextHealth >= record.maxHealth
		then "Intact"
		else "Damaged"
	structure:SetAttribute(DestructibleContract.Attribute.CurrentHealth, nextHealth)
	local stateChanged = self:_setState(record, nextState, nil)
	if stateChanged then
		local payload: DestructionEvent = {
			structureId = record.structureId,
			state = nextState,
			stateSequence = record.sequence,
			impactSequence = record.impactSequence,
			position = record.components.damageHitbox.Position,
			normal = Vector3.yAxis,
			attackType = "Smash",
			zoneIndex = 1,
			zoneState = record.damageZoneState,
			materialProfile = record.materialProfile,
		}
		self._destructionStateRemote:FireAllClients(payload)
	end
	return true
end

function DestructionService:Reset(structure: Model): boolean
	local record = self._records[structure]
	if not record then
		return false
	end

	structure:SetAttribute(DestructibleContract.Attribute.CurrentHealth, record.maxHealth)
	structure:SetAttribute(CoreShield.PoweredAttribute, nil)
	structure:SetAttribute(CoreShield.HitsAttribute, nil)
	record.damageShare = 1
	record.otherShare = 1
	record.isObjective = false
	record.isSpared = false
	record.damageZoneState = LocalizedDamage.EmptyState
	structure:SetAttribute(
		DestructibleContract.Attribute.DamageZoneState,
		LocalizedDamage.EmptyState
	)
	self:_setState(record, "Intact", nil)
	return true
end

function DestructionService:ResetAll(): number
	local count = 0
	for structure in self._records do
		if self:Reset(structure) then
			count += 1
		end
	end
	return count
end

function DestructionService:GetRegisteredCount(): number
	local count = 0
	for _ in self._records do
		count += 1
	end
	return count
end

function DestructionService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._records)
	table.clear(self._recordsById)
end

return DestructionService
