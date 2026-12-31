--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local CityDraft = require(ReplicatedStorage.Shared.CityDraft)
local CityPlay = require(ReplicatedStorage.Shared.CityPlay)
local CityRuin = require(ReplicatedStorage.Shared.CityRuin)
local Config = require(ReplicatedStorage.Shared.Config)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local FillRules = require(ReplicatedStorage.Shared.FillRules)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)
local SafeSpawn = require(script.Parent.Parent.World.SafeSpawn)
local StreamHold = require(script.Parent.Parent.World.StreamHold)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type CoreSnapshot = Types.CoreSnapshot
type PowerSnapshot = Types.PowerSnapshot
type DestructionState = Types.DestructionState
type CoreDestroyedCallback = (cityId: string, killerPlayer: Player?) -> ()
type CoreChangedCallback = () -> ()

-- A city that has to come down whole (CityRuin).
type Ruin = {
	buildings: { Model },
	-- Which ones a falling building damages.
	beside: { [Model]: { Model } },
	-- What they are all worth, and how much of each blow they feel.
	whole: number,
	center: Vector3,
	radius: number,
	-- Whether anything has changed since it was last added up.
	isStale: boolean,
	mendable: boolean,
	-- Where the last blow fell, and when.
	hitAt: Vector3,
	hitClock: number,
	-- The building the computer's kaiju and every pack go for.
	target: Model?,
	targetClock: number,
}

type CoreRecord = {
	cityId: string,
	displayName: string,
	coreId: string,
	coreDisplayName: string,
	perk: string,
	ownerUserId: number,
	state: string,
	health: number,
	maxHealth: number,
	linkedStructure: Model?,
	linkedStructureId: string?,
	beacon: Part?,
	-- What holds up its shield, for as long as that stands.
	station: Model?,
	active: boolean,
	lastRepairAt: number,
	aegisReadyAt: number,
	ruin: Ruin?,
	-- How much of the city has come down round a core that is losing (CityRuin.StageOf).
	stage: number,
	-- The same for its power station, which only cracks.
	stationStage: number,
	fellAt: number?,
	-- The health of what its crews look after when they last looked, and from when it has been
	-- quiet long enough for them to work on it (CrewPlate).
	crewSaw: number,
	crewCalmAt: number,
}

local REPAIR = EconomyContract.CoreRepair
local EVACUATE_COOLDOWN_SECONDS = 2
-- Long enough to see the city go before being asked where to next.
local WATCH_IT_FALL_SECONDS = 4.5
local AEGIS_COOLDOWN_SECONDS = 25
local AEGIS_HEAL_FRACTION = 0.15
-- The last blow says where the fighting is for this long.
local HIT_SECONDS = 12
local TARGET_SECONDS = 1
local PUBLISH_SECONDS = 0.2

local CityCoreService = {}
CityCoreService.__index = CityCoreService

local function findStructureById(structureId: string): Model?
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

local function createBeacon(parent: Instance, position: Vector3, cityName: string): Part
	local beacon = Instance.new("Part")
	beacon.Name = `CityCoreBeacon_{cityName}`
	beacon.Shape = Enum.PartType.Cylinder
	beacon.Size = Vector3.new(
		Config.CityCore.BeaconHeight,
		Config.CityCore.BeaconRadius,
		Config.CityCore.BeaconRadius
	)
	beacon.CFrame = CFrame.new(
		position + Vector3.new(0, Config.CityCore.BeaconHeight * 0.5 + 60, 0)
	) * CFrame.Angles(0, 0, math.rad(90))
	beacon.Color = Color3.fromRGB(64, 198, 255)
	beacon.Material = Enum.Material.Neon
	beacon.Transparency = 0.68
	beacon.Anchored = true
	beacon.CanCollide = false
	beacon.CanTouch = false
	beacon.CanQuery = false
	beacon.CastShadow = false
	beacon.Parent = parent

	return beacon
end

-- The city this player asked for in the lobby, or nothing.
local function wishOf(player: Player): string
	local wish = player:GetAttribute(LobbyContract.Attribute.City)
	return if type(wish) == "string" then wish else ""
end

-- What a building's health is now, and what it was built with.
local function healthOf(structure: Model): (number, number)
	local health = structure:GetAttribute(DestructibleContract.Attribute.CurrentHealth)
	local maxHealth = structure:GetAttribute(DestructibleContract.Attribute.MaxHealth)
	local whole = if type(maxHealth) == "number" then maxHealth else 1
	return if type(health) == "number" then health else whole, whole
end

local function isStanding(structure: Model): boolean
	return structure:GetAttribute(DestructibleContract.Attribute.State) ~= "Collapsed"
end

local function across(a: Vector3, b: Vector3): number
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end

-- Everything that stands in this city, and what stands beside what.
local function surveyCity(cityId: string, middle: Vector3): Ruin
	local plan = WorldPlan.Get()
	local city = WorldPlan.CityById(cityId)
	local buildings = {} :: { Model }
	local at, wide = {} :: { Vector3 }, {} :: { number }
	local whole = 0
	for _, instance in CollectionService:GetTagged(DestructibleContract.Tag) do
		if instance:IsA("Model") and instance:GetAttribute("HomeCityId") == cityId then
			local id = instance:GetAttribute(DestructibleContract.Attribute.StructureId)
			local building = if type(id) == "string" then plan.buildingById[id] else nil
			table.insert(buildings, instance)
			table.insert(at, instance:GetPivot().Position)
			table.insert(wide, if building then (building.size.X + building.size.Z) / 4 else 16)
			local _, maxHealth = healthOf(instance)
			whole += CityRuin.Weight(maxHealth)
		end
	end
	local beside = {} :: { [Model]: { Model } }
	for index, building in buildings do
		local near = {} :: { { model: Model, gap: number } }
		for other, candidate in buildings do
			local gap = across(at[index], at[other]) - wide[index] - wide[other]
			if other ~= index and gap < CityRuin.NeighbourReach then
				table.insert(near, { model = candidate, gap = gap })
			end
		end
		table.sort(near, function(a, b)
			return a.gap < b.gap
		end)
		local list = {}
		for place = 1, math.min(#near, CityRuin.Neighbours) do
			list[place] = near[place].model
		end
		beside[building] = list
	end
	return {
		buildings = buildings,
		beside = beside,
		whole = whole,
		center = if city then city.center else middle,
		radius = if city then city.radius else 340,
		isStale = true,
		mendable = false,
		hitAt = middle,
		hitClock = -math.huge,
		target = nil,
		targetClock = -math.huge,
	}
end

function CityCoreService.new(
	onCoreDestroyed: CoreDestroyedCallback,
	onCoreChanged: CoreChangedCallback,
	onStationDestroyed: CoreDestroyedCallback,
	-- One of the two has cracked: it lost a third of its health for the first time.
	onCracked: () -> ()
)
	local self = setmetatable({}, CityCoreService)
	self._onCoreDestroyed = onCoreDestroyed
	self._onCoreChanged = function()
		self:_shareCities()
		onCoreChanged()
	end
	self._onStationDestroyed = onStationDestroyed
	self._onCracked = onCracked
	self._cores = {} :: { [string]: CoreRecord }
	self._activeCityIds = {} :: { string }
	self._beaconFolder = nil :: Folder?
	self._isSoloAiCity = false
	-- How much of a blow each core feels this round (CoreShield).
	self._damageShare = 1
	self._armour = 1
	-- Whether the kaiju is still too weak for a city.
	self._isKaijuYoung = true
	self._economyService = nil :: any
	self._destructionService = nil :: any
	self._roundService = nil :: any
	self._releasePlayerControl = nil :: ((player: Player) -> ())?
	-- Anything else that stands in a city and goes down with it.
	self._onCityFalls = nil :: ((center: Vector3, radius: number) -> ())?
	-- And its guns, whoever built them, from where the last blow fell outwards.
	self._onGunsFall = nil :: ((cityId: string, from: Vector3) -> ())?
	self._quietly = nil :: ((run: () -> ()) -> ())?
	self._assignedCities = {} :: { [number]: string }
	self._lastEvacuateAt = {} :: { [Player]: number }
	self._rotation = math.random(0, 3)
	-- Whether this round is Total Destruction, and which round it is.
	self._isRuin = false
	self._roundToken = 0
	self._willPublish = false
	return self
end

function CityCoreService:SetEconomyService(economyService: any)
	self._economyService = economyService
end

function CityCoreService:SetCityFallsCallback(
	onCityFalls: (center: Vector3, radius: number) -> (),
	onGunsFall: (cityId: string, from: Vector3) -> ()
)
	self._onCityFalls = onCityFalls
	self._onGunsFall = onGunsFall
end

-- What the ripple of a falling building brings down is not to go off as well (PowerService).
function CityCoreService:SetQuietly(quietly: (run: () -> ()) -> ())
	self._quietly = quietly
end

function CityCoreService:SetDependencies(
	destructionService: any,
	roundService: any,
	releasePlayerControl: (player: Player) -> ()
)
	self._destructionService = destructionService
	self._roundService = roundService
	self._releasePlayerControl = releasePlayerControl
end

local function applySingleShield(character: Model, name: string, duration: number)
	local existing = character:FindFirstChild(name)
	if existing and existing:IsA("ForceField") then
		existing:Destroy()
	end
	local ff = Instance.new("ForceField")
	ff.Name = name
	ff.Parent = character
	task.delay(duration, function()
		if ff.Parent then
			ff:Destroy()
		end
	end)
end

function CityCoreService:_clearBeacons()
	for _, record in self._cores do
		if record.beacon then
			record.beacon:Destroy()
			record.beacon = nil
		end
	end
	if self._beaconFolder then
		self._beaconFolder:Destroy()
		self._beaconFolder = nil
	end
end

function CityCoreService:_ensureBeaconFolder(): Folder
	if self._beaconFolder and self._beaconFolder.Parent then
		return self._beaconFolder
	end
	local folder = Instance.new("Folder")
	folder.Name = "CityCoreBeacons"
	folder.Parent = workspace
	self._beaconFolder = folder
	return folder
end

local CORE_ATTRIBUTES = table.freeze({
	CityCoreContract.Attribute.CityId,
	CityCoreContract.Attribute.DisplayName,
	CityCoreContract.Attribute.CoreId,
	CityCoreContract.Attribute.OwnerUserId,
	CityCoreContract.Attribute.CorePerk,
	CityCoreContract.Attribute.CoreState,
})

function CityCoreService:_syncStructureAttributes(record: CoreRecord)
	local structure = record.linkedStructure
	if not structure then
		return
	end
	structure:AddTag(CityCoreContract.Tag)
	structure:SetAttribute(CityCoreContract.Attribute.CityId, record.cityId)
	structure:SetAttribute(CityCoreContract.Attribute.DisplayName, record.displayName)
	structure:SetAttribute(CityCoreContract.Attribute.CoreId, record.coreId)
	structure:SetAttribute(CityCoreContract.Attribute.OwnerUserId, record.ownerUserId)
	structure:SetAttribute(CityCoreContract.Attribute.CorePerk, record.perk)
	structure:SetAttribute(CityCoreContract.Attribute.CoreState, record.state)
end

function CityCoreService:_updateBeacon(record: CoreRecord)
	local beacon = record.beacon
	if not beacon then
		return
	end
	if record.state == CityCoreContract.State.Destroyed then
		beacon.Color = Color3.fromRGB(235, 72, 62)
		beacon.Transparency = 0.92
	elseif record.state == CityCoreContract.State.Damaged then
		beacon.Color = Color3.fromRGB(255, 178, 56)
		beacon.Transparency = 0.56
	else
		beacon.Color = Color3.fromRGB(64, 198, 255)
		beacon.Transparency = 0.68
	end
end

-- For whoever wants to build in one: see CityPlay.
function CityCoreService:_shareCities()
	for _, definition in CityCoreContract.CityOrder do
		local isIn = self._cores[definition.cityId] ~= nil
		CityPlay.Set(
			definition.cityId,
			if not isIn
				then nil
				elseif self:IsCityStanding(definition.cityId) then "Standing"
				else "Fallen"
		)
	end
end

function CityCoreService:IsCityStanding(cityId: string): boolean
	local record = self._cores[cityId]
	return record ~= nil and record.active and record.state ~= CityCoreContract.State.Destroyed
end

-- Whether the kaiju can get at what it came for: the shield is down, or in Total Destruction
-- no more than `ruinLeft` of the city is.
function CityCoreService:IsLaidOpen(cityId: string, ruinLeft: number): boolean
	local record = self._cores[cityId]
	if not record or not self:IsCityStanding(cityId) then
		return false
	elseif record.ruin then
		return record.maxHealth > 0 and record.health / record.maxHealth <= ruinLeft
	end
	-- It is forgotten as it falls (HandleStructureState).
	return record.station == nil and not self._isKaijuYoung
end

-- What there is to break in each city in play: its power station, and then its core.
function CityCoreService:GetObjectives(): { Model }
	local cores = {}
	for _, record in self._cores do
		if
			record.active
			and record.linkedStructure
			and record.state ~= CityCoreContract.State.Destroyed
		then
			table.insert(
				cores,
				self:GetRuinTarget(record.cityId) or record.station or record.linkedStructure
			)
		end
	end
	return cores
end

-- In Total Destruction, the building to go for in this city: the nearest one to the kaiju,
-- until that is down. Nil in a Core Attack.
function CityCoreService:GetRuinTarget(cityId: string): Model?
	local record = self._cores[cityId]
	local ruin = if record then record.ruin else nil
	if not ruin then
		return nil
	end
	local now = os.clock()
	local target = ruin.target
	if target and isStanding(target) and now - ruin.targetClock < TARGET_SECONDS then
		return target
	end
	ruin.targetClock = now
	local character = KaijuLocator.Character()
	local from = if character then character:GetPivot().Position else ruin.center
	local best, bestDistance = nil :: Model?, math.huge
	for _, building in ruin.buildings do
		if isStanding(building) then
			-- What it has begun on comes first, so that it does not dither between two.
			local distance = across(building:GetPivot().Position, from)
				- (if building == target then 45 else 0)
			if distance < bestDistance then
				best, bestDistance = building, distance
			end
		end
	end
	ruin.target = best
	return best
end

function CityCoreService:IsPerkActive(perkName: string): boolean
	for _, record in self._cores do
		if
			record.active
			and record.perk == perkName
			and record.state ~= CityCoreContract.State.Destroyed
		then
			return true
		end
	end
	return false
end

-- `armour` is what is left of every blow against a power station or a core (and, in Total
-- Destruction, a tower) on top of what the
-- number of cities makes of it (CityHelp). `fill` is what was voted for (FillRules).
function CityCoreService:ResetForRound(
	defenders: { Player },
	mapId: string,
	armour: number?,
	fill: string?
): { [string]: string }
	self:_clearBeacons()
	-- A city that sits this round out must not still look like a core in play.
	for _, record in self._cores do
		if record.linkedStructure then
			for _, name in CORE_ATTRIBUTES do
				record.linkedStructure:SetAttribute(name, nil)
			end
		end
	end
	table.clear(self._cores)
	table.clear(self._activeCityIds)
	table.clear(self._assignedCities)
	table.clear(self._lastEvacuateAt)
	self._rotation += 1
	self._roundToken += 1
	self._isRuin = GameMode.IsRuin()

	local assignedCities = {} :: { [string]: string }
	-- One city for each commander and one more (FillRules), or a few run by the computer for a
	-- lone kaiju.
	local order, wishes = {} :: { string }, {} :: { string }
	for _, definition in CityCoreContract.CitiesOf(mapId) do
		table.insert(order, definition.cityId)
	end
	for _, defender in defenders do
		table.insert(wishes, wishOf(defender))
	end
	local deal = CityDraft.Deal(
		order,
		wishes,
		if #defenders > 0
			then FillRules.Cities(#defenders, fill or FillRules.Default.id)
			else Config.Round.SoloAiCityCount,
		self._rotation,
		function(count)
			return math.random(count)
		end
	)
	self._isSoloAiCity = #defenders == 0
	self._isKaijuYoung = true
	if self._destructionService then
		self._destructionService:SetCitiesClosed(true)
	end
	local damageShare = CoreShield.DamageShare(
		#defenders,
		FillRules.SolidCities(#defenders, #deal.active)
	) * (armour or 1)
	self._damageShare = damageShare
	self._armour = armour or 1
	local otherShare = CoreShield.OtherShare(damageShare)

	for _, player in Players:GetPlayers() do
		player:SetAttribute("NeedsEvacuation", false)
		player:SetAttribute("AssignedCityId", "")
	end

	for _, cityId in deal.active do
		local def = CityCoreContract.GetDefinition(cityId)
		if not def then
			continue
		end
		local linked = findStructureById(def.fallbackStructureId)
		local owner = defenders[table.find(deal.assigned, cityId) or 0]
		local ownerUserId = if owner then owner.UserId else 0
		local maxHealth = Config.CityCore.DefaultMaxHealth
		if linked then
			local attrMax = linked:GetAttribute(DestructibleContract.Attribute.MaxHealth)
			if type(attrMax) == "number" and attrMax > 0 then
				maxHealth = attrMax
			end
		end
		local record: CoreRecord = {
			cityId = def.cityId,
			displayName = def.displayName,
			coreId = def.coreId,
			coreDisplayName = def.coreDisplayName,
			perk = def.perk,
			ownerUserId = ownerUserId,
			state = CityCoreContract.State.Intact,
			health = maxHealth,
			maxHealth = maxHealth,
			linkedStructure = linked,
			linkedStructureId = if linked then def.fallbackStructureId else nil,
			beacon = nil,
			station = findStructureById(WorldPlan.PowerStationId(cityId)),
			active = true,
			lastRepairAt = -math.huge,
			aegisReadyAt = 0,
			stage = 0,
			stationStage = 0,
			crewSaw = math.huge,
			crewCalmAt = -math.huge,
			ruin = if self._isRuin
				then surveyCity(cityId, if linked then linked:GetPivot().Position else Vector3.zero)
				else nil,
		}
		if record.ruin and self._destructionService then
			for _, building in record.ruin.buildings do
				local _, most = healthOf(building)
				self._destructionService:SetDamageShare(
					building,
					CityRuin.DamageShareOf(most, #deal.active, #record.ruin.buildings, armour)
				)
			end
		end
		if linked then
			if self._destructionService then
				if not record.ruin then
					self._destructionService:SetDamageShare(linked, damageShare, otherShare)
				end
				if record.station then
					if not record.ruin then
						self._destructionService:SetDamageShare(
							record.station,
							damageShare,
							otherShare
						)
					end
					record.station:SetAttribute(CoreShield.PoweredAttribute, true)
				end
			end
			linked:SetAttribute(CoreShield.PoweredAttribute, if record.station then true else nil)
			-- There is no core to point at in Total Destruction.
			if not record.ruin then
				record.beacon = createBeacon(
					self:_ensureBeaconFolder(),
					linked:GetPivot().Position,
					def.coreDisplayName
				)
			end
		end
		self._cores[def.cityId] = record
		table.insert(self._activeCityIds, def.cityId)
	end
	-- Once all of them are known: how much of a city has to go depends on how many there are.
	for _, cityId in self._activeCityIds do
		local record = self._cores[cityId]
		self:_measure(record)
		self:_syncStructureAttributes(record)
		self:_updateBeacon(record)
	end

	for index, defender in defenders do
		local cityId = deal.assigned[index]
		assignedCities[tostring(defender.UserId)] = cityId
		self._assignedCities[defender.UserId] = cityId
		defender:SetAttribute("AssignedCityId", cityId)
	end

	self._onCoreChanged()
	return assignedCities
end

function CityCoreService:IsKaijuYoung(): boolean
	return self._isKaijuYoung
end

-- The kaiju has evolved, so now it can take on a city.
function CityCoreService:HandleKaijuGrown()
	if not self._isKaijuYoung then
		return
	end
	self._isKaijuYoung = false
	if self._destructionService then
		self._destructionService:SetCitiesClosed(false)
	end
	for _, record in self._cores do
		if record.station then
			record.station:SetAttribute(CoreShield.PoweredAttribute, nil)
		end
		if record.ruin then
			-- From here on both are buildings like any other.
			record.station = nil
			if record.linkedStructure then
				record.linkedStructure:SetAttribute(CoreShield.PoweredAttribute, nil)
			end
		end
	end
	self._onCoreChanged()
end

-- Adds up what is left of a city that has to come down whole.
function CityCoreService:_measure(record: CoreRecord)
	local ruin = record.ruin
	if not ruin or not ruin.isStale or record.state == CityCoreContract.State.Destroyed then
		return
	end
	ruin.isStale = false
	ruin.mendable = false
	local lost = 0
	for _, building in ruin.buildings do
		local health, maxHealth = healthOf(building)
		if health < maxHealth then
			lost += CityRuin.Weight(maxHealth) * (1 - math.max(0, health) / maxHealth)
			ruin.mendable = ruin.mendable or isStanding(building)
		end
	end
	record.health, record.maxHealth =
		CityRuin.Left(ruin.whole, lost, #ruin.buildings, #self._activeCityIds)
end

-- A dozen buildings can be hit at once, and everybody is told once.
function CityCoreService:_publishSoon()
	if self._willPublish then
		return
	end
	self._willPublish = true
	task.delay(PUBLISH_SECONDS, function()
		self._willPublish = false
		self._onCoreChanged()
	end)
end

-- Gives something back to every building that is damaged and still stands.
function CityCoreService:_mendCity(record: CoreRecord, share: number)
	local ruin = record.ruin
	if not ruin or not self._destructionService then
		return
	end
	for _, building in ruin.buildings do
		local health, maxHealth = healthOf(building)
		if isStanding(building) and health < maxHealth then
			self._destructionService:Repair(building, maxHealth * share)
		end
	end
	ruin.isStale = true
	self:_measure(record)
end

function CityCoreService:_isFighting(token: number): boolean
	return self._roundToken == token
		and (not self._roundService or self._roundService:GetPhase() == "Active")
end

-- One that falls damages the ones beside it, and may take them with it. Where flattened
-- buildings explode, those do not: each blast would start another ripple, and each ripple
-- more blasts, until the whole city was gone.
function CityCoreService:_ripple(record: CoreRecord, player: Player?, fallen: Model)
	local ruin = record.ruin
	local token = self._roundToken
	local function spread()
		if not ruin or record.state == CityCoreContract.State.Destroyed then
			return
		end
		local from = fallen:GetPivot().Position
		for _, building in ruin.beside[fallen] or {} do
			if not self:_isFighting(token) then
				return
			end
			if isStanding(building) then
				local _, maxHealth = healthOf(building)
				local position = building:GetPivot().Position
				self._destructionService:Damage(
					player,
					building,
					maxHealth
						* CityRuin.NeighbourShare
						/ CityRuin.DamageShareOf(
							maxHealth,
							#self._activeCityIds,
							#ruin.buildings,
							self._armour
						),
					{
						attackType = "Smash",
						position = position:Lerp(from, 0.4),
						by = "Tower",
						isRipple = true,
						fallsStraight = true,
					}
				)
			end
		end
	end
	task.delay(CityRuin.RippleSeconds, function()
		local quietly = self._quietly
		if quietly then
			quietly(spread)
		else
			spread()
		end
	end)
end

-- What still stands of a city, but for its core and power station, nearest first.
local function standingIn(record: CoreRecord, from: Vector3): { Model }
	local list = {} :: { Model }
	local buildings = if record.ruin
		then record.ruin.buildings
		else CollectionService:GetTagged(DestructibleContract.Tag)
	for _, building in buildings do
		if
			building:IsA("Model")
			and building:GetAttribute("HomeCityId") == record.cityId
			and isStanding(building)
			and (
				record.ruin ~= nil
				or (building ~= record.linkedStructure and building ~= record.station)
			)
		then
			table.insert(list, building)
		end
	end
	table.sort(list, function(a, b)
		return across(a:GetPivot().Position, from) < across(b:GetPivot().Position, from)
	end)
	return list
end

-- These come down by themselves, one after another.
function CityCoreService:_topple(
	rest: { Model },
	delaySeconds: number,
	seconds: number,
	done: (() -> ())?
)
	local token = self._roundToken
	task.spawn(function()
		local startedAt = os.clock() + delaySeconds
		for index, building in rest do
			local due = startedAt + (index - 1) / #rest * seconds
			if due > os.clock() then
				task.wait(due - os.clock())
			end
			-- It goes on after the round is won, until everybody is back on the deck.
			local phase = if self._roundService then self._roundService:GetPhase() else "Active"
			if self._roundToken ~= token or (phase ~= "Active" and phase ~= "Results") then
				return
			end
			self._destructionService:Topple(building)
		end
		if done then
			done()
		end
	end)
end

-- The city is lost, and all that is left of it comes down, outwards from the last blow.
function CityCoreService:_bringDown(record: CoreRecord)
	if not self._destructionService then
		return
	end
	local ruin = record.ruin
	local city = WorldPlan.CityById(record.cityId)
	local middle = if record.linkedStructure
		then record.linkedStructure:GetPivot().Position
		elseif city then city.center
		else Vector3.zero
	local center = if ruin then ruin.center elseif city then city.center else middle
	local radius = if ruin then ruin.radius elseif city then city.radius else 340
	local from = if ruin then ruin.hitAt else middle
	if self._onGunsFall then
		self._onGunsFall(record.cityId, from)
	end
	self:_topple(standingIn(record, from), CityRuin.FallDelay, CityRuin.FallSeconds, function()
		if self._onCityFalls then
			self._onCityFalls(center, radius)
		end
	end)
end

-- A core that is losing takes what stands round it along. Nothing with a gun on it: those
-- are the kaiju's to break.
function CityCoreService:_crumble(record: CoreRecord)
	local stage = CityRuin.StageOf(record.health / math.max(1, record.maxHealth))
	local core = record.linkedStructure
	if stage <= record.stage or not core or not self._destructionService then
		return
	end
	local list = standingIn(record, core:GetPivot().Position)
	local holdsGun = {} :: { [any]: boolean }
	for _, gun in CollectionService:GetTagged(TurretContract.Tag) do
		local base = gun:GetAttribute(TurretContract.Attribute.SupportStructureId)
		if base then
			holdsGun[base] = true
		end
	end
	local wanted = 0
	for passed = record.stage + 1, stage do
		wanted += CityRuin.StageFalls(passed, #list)
	end
	record.stage = stage
	self._onCracked()
	local falling = {} :: { Model }
	for _, building in list do
		if #falling >= wanted then
			break
		elseif not holdsGun[building:GetAttribute(DestructibleContract.Attribute.StructureId)] then
			table.insert(falling, building)
		end
	end
	self:_topple(falling, 0, CityRuin.StageSeconds)
end

-- Its commanders watch it go before they are asked where to next.
function CityCoreService:_evacuateSoon(record: CoreRecord)
	local token = self._roundToken
	task.delay(WATCH_IT_FALL_SECONDS, function()
		if self:_isFighting(token) then
			self:_notifyEvacuationNeeded(record.cityId)
		end
	end)
end

function CityCoreService:_handleRuinBlow(
	player: Player?,
	structure: Model,
	newState: DestructionState
)
	local record = self._cores[tostring(structure:GetAttribute("HomeCityId"))]
	local ruin = if record then record.ruin else nil
	if not record or not ruin or record.state == CityCoreContract.State.Destroyed then
		return
	end
	ruin.isStale = true
	ruin.hitAt = structure:GetPivot().Position
	ruin.hitClock = os.clock()
	if newState == "Collapsed" then
		self:_ripple(record, player, structure)
	elseif
		self:IsPerkActive(CityCoreContract.Perk.AegisShield)
		and os.clock() >= record.aegisReadyAt
	then
		record.aegisReadyAt = os.clock() + AEGIS_COOLDOWN_SECONDS
		self:_mendCity(record, AEGIS_HEAL_FRACTION)
	end
	self:_measure(record)
	if record.health > 0 then
		record.state = CityCoreContract.State.Damaged
		self:_updateBeacon(record)
		self:_publishSoon()
		return
	end
	record.health = 0
	record.state = CityCoreContract.State.Destroyed
	record.fellAt = workspace:GetServerTimeNow()
	self:_syncStructureAttributes(record)
	self:_updateBeacon(record)
	self:_bringDown(record)
	self._onCoreDestroyed(record.cityId, player)
	self:_evacuateSoon(record)
	self._onCoreChanged()
end

-- Where to send people: to where it is being hit, or else to the middle of what stands.
function CityCoreService:_placeOf(record: CoreRecord): Vector3?
	local ruin = record.ruin
	if ruin and os.clock() - ruin.hitClock < HIT_SECONDS then
		return ruin.hitAt
	end
	return if record.linkedStructure then record.linkedStructure:GetPivot().Position else nil
end

function CityCoreService:_notifyEvacuationNeeded(collapsedCityId: string)
	local hasSurvivors = self:GetAliveCoreCount() > 0
	if not hasSurvivors then
		return
	end
	for _, player in Players:GetPlayers() do
		if
			PlayerRole.IsHuman(player)
			and self._assignedCities[player.UserId] == collapsedCityId
		then
			player:SetAttribute("NeedsEvacuation", true)
			-- Enough to start again with: their guns and factory are gone.
			if self._economyService then
				self._economyService:AwardPoints(player, EconomyContract.NewCityPoints)
			end
		end
	end
end

function CityCoreService:TryEvacuatePlayer(player: Player, targetCityId: string): boolean
	if
		not PlayerRole.IsHuman(player)
		or (self._roundService and self._roundService:GetPhase() ~= "Active")
		or player:GetAttribute("NeedsEvacuation") ~= true
	then
		return false
	end
	local now = os.clock()
	local lastEvac = self._lastEvacuateAt[player]
	if lastEvac ~= nil and (now - lastEvac) < EVACUATE_COOLDOWN_SECONDS then
		return false
	end
	local record = self._cores[targetCityId]
	if
		not record
		or not record.active
		or record.state == CityCoreContract.State.Destroyed
		or not record.linkedStructure
	then
		return false
	end
	self._lastEvacuateAt[player] = now
	self._assignedCities[player.UserId] = targetCityId
	player:SetAttribute("AssignedCityId", targetCityId)
	player:SetAttribute(RespawnRules.CityAttribute, nil)
	player:SetAttribute("NeedsEvacuation", false)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if
		not character
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
	then
		-- Out of the fight for now, so that is where they will come back.
		return true
	end
	if self._releasePlayerControl then
		self._releasePlayerControl(player)
	end
	humanoid.Sit = false
	-- Evacuees arrive at the refuge city's own cleared hub, never inside a wall.
	local hub = workspace:FindFirstChild(`HumanSpawn_{targetCityId}`, true)
	local safer = SafeSpawn.Find(targetCityId)
	root.CFrame = if safer
		then safer
		elseif hub and hub:IsA("BasePart") then CFrame.new(hub.Position + Vector3.new(0, 5, 0))
		else CFrame.new(record.linkedStructure:GetPivot().Position + Vector3.new(60, 8, 60))
	root.AssemblyLinearVelocity = Vector3.zero
	StreamHold.Begin(player, character, root)
	applySingleShield(character, "EvacuationShield", Config.Round.SpawnProtectionSeconds)
	return true
end

-- A commander who is down may come back in a teammate's city, to help there. Their own
-- stays theirs.
function CityCoreService:PickReturnCity(player: Player, cityId: string)
	if
		PlayerRole.IsHuman(player)
		and (not self._roundService or self._roundService:GetPhase() == "Active")
		and player:GetAttribute(RespawnRules.Attribute) ~= nil
		and self:IsCityStanding(cityId)
	then
		player:SetAttribute(
			RespawnRules.CityAttribute,
			if cityId == self._assignedCities[player.UserId] then nil else cityId
		)
	end
end

-- Where this commander comes back now. The choice is used up.
function CityCoreService:TakeReturnCity(player: Player): string
	local picked = player:GetAttribute(RespawnRules.CityAttribute)
	player:SetAttribute(RespawnRules.CityAttribute, nil)
	return if type(picked) == "string" and self:IsCityStanding(picked)
		then picked
		else tostring(player:GetAttribute("AssignedCityId") or "")
end

function CityCoreService:TryEmergencyRepair(player: Player, cityId: string): boolean
	if
		not PlayerRole.IsHuman(player)
		or not self._economyService
		or not VehicleContract.IsOnFoot(player)
		or (self._roundService and self._roundService:GetPhase() ~= "Active")
	then
		return false
	end
	if self._assignedCities[player.UserId] ~= cityId then
		return false
	end
	local record = self._cores[cityId]
	if
		not record
		or not record.active
		or record.state == CityCoreContract.State.Destroyed
		or not record.linkedStructure
	then
		return false
	end
	-- The station while it stands, because until then nothing can hurt the core.
	local target = record.station or record.linkedStructure
	local health, maxHealth = healthOf(target)
	local ruin = record.ruin
	self:_measure(record)
	if if ruin then not ruin.mendable else health >= maxHealth then
		return false
	end
	local middle = if ruin then ruin.center else target:GetPivot().Position
	local reach = if ruin then ruin.radius + CityRuin.RepairMargin else REPAIR.MaxDistance
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if
		not character
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or (if ruin then across(root.Position, middle) else (root.Position - middle).Magnitude)
			> reach
	then
		return false
	end
	local now = os.clock()
	if now - record.lastRepairAt < REPAIR.CooldownSeconds then
		return false
	end
	if not self._economyService:TrySpend(player, REPAIR.Cost) then
		return false
	end
	record.lastRepairAt = now
	if ruin then
		self:_mendCity(record, CityRuin.MendShare)
		self._onCoreChanged()
		return true
	end
	self:_mendWard(record, CoreShield.Mend(maxHealth, REPAIR.Fraction, self._damageShare))
	return true
end

-- Gives the power station some of its health back, or the core once that is down.
function CityCoreService:_mendWard(record: CoreRecord, repairAmount: number)
	if record.station then
		self._destructionService:Repair(record.station, repairAmount)
		self._onCoreChanged()
		return
	end
	if self._destructionService then
		self._destructionService:Repair(record.linkedStructure, repairAmount)
		local syncedHealth =
			record.linkedStructure:GetAttribute(DestructibleContract.Attribute.CurrentHealth)
		record.health = if type(syncedHealth) == "number"
			then math.min(record.maxHealth, syncedHealth)
			else math.min(record.maxHealth, record.health + repairAmount)
	else
		record.health = math.min(record.maxHealth, record.health + repairAmount)
		record.linkedStructure:SetAttribute(
			DestructibleContract.Attribute.CurrentHealth,
			record.health
		)
	end
	record.state = if record.health >= record.maxHealth
		then CityCoreContract.State.Intact
		else CityCoreContract.State.Damaged
	self:_syncStructureAttributes(record)
	self:_updateBeacon(record)
	self._onCoreChanged()
end

-- The city's own crews put `share` of its health back on the power station, or on the core
-- once that is down. Only once nothing has hit it for `calmSeconds`. To be asked often: it
-- sees a blow by the health there is left. Says whether they did anything.
function CityCoreService:CrewPlate(cityId: string, share: number, calmSeconds: number): boolean
	local record = self._cores[cityId]
	if
		not record
		or not record.active
		or record.state == CityCoreContract.State.Destroyed
		or not record.linkedStructure
		or not self._destructionService
	then
		return false
	end
	self:_measure(record)
	local ward = record.station or record.linkedStructure
	local health, maxHealth = healthOf(ward)
	if record.ruin then
		health, maxHealth = record.health, record.maxHealth
	end
	local now = os.clock()
	if health < record.crewSaw then
		record.crewCalmAt = now + calmSeconds
	end
	record.crewSaw = health
	if share <= 0 or health >= maxHealth or now < record.crewCalmAt then
		return false
	end
	if record.ruin then
		if not record.ruin.mendable then
			return false
		end
		-- As much less than a commander's own repair as it is anywhere else.
		self:_mendCity(record, CityRuin.MendShare * share / REPAIR.Fraction)
		record.crewSaw = record.health
		self:_publishSoon()
	else
		self:_mendWard(record, math.max(1, maxHealth * share))
		record.crewSaw = healthOf(ward)
	end
	return true
end

function CityCoreService:HandleStructureState(
	player: Player?,
	structure: Model,
	newState: DestructionState
)
	local structureId = structure:GetAttribute(DestructibleContract.Attribute.StructureId)
	if type(structureId) ~= "string" then
		return
	elseif self._isRuin then
		self:_handleRuinBlow(player, structure, newState)
		return
	end
	for _, record in self._cores do
		if record.station == structure then
			if newState == "Collapsed" then
				record.station = nil
				if record.linkedStructure then
					record.linkedStructure:SetAttribute(CoreShield.PoweredAttribute, nil)
				end
				self._onStationDestroyed(record.cityId, player)
			elseif newState == "Damaged" then
				local health, most = healthOf(structure)
				local stage = CityRuin.StageOf(health / math.max(1, most))
				if stage > record.stationStage then
					record.stationStage = stage
					self._onCracked()
				end
			end
			self._onCoreChanged()
			return
		end
		if record.active and record.linkedStructureId == structureId then
			local currentHealth =
				structure:GetAttribute(DestructibleContract.Attribute.CurrentHealth)
			if type(currentHealth) == "number" then
				record.health = math.max(0, currentHealth)
			end
			if newState == "Collapsed" and record.state ~= CityCoreContract.State.Destroyed then
				record.health = 0
				record.state = CityCoreContract.State.Destroyed
				record.fellAt = workspace:GetServerTimeNow()
				self:_syncStructureAttributes(record)
				self:_updateBeacon(record)
				self:_bringDown(record)
				self._onCoreDestroyed(record.cityId, player)
				self:_evacuateSoon(record)
				self._onCoreChanged()
			elseif newState == "Damaged" and record.state ~= CityCoreContract.State.Destroyed then
				-- Rechargeable Aegis Shield absorbs a portion of damage every
				-- 25s while the Aegis Shield Pylon city remains alive.
				if
					self:IsPerkActive(CityCoreContract.Perk.AegisShield)
					and os.clock() >= record.aegisReadyAt
				then
					record.aegisReadyAt = os.clock() + AEGIS_COOLDOWN_SECONDS
					local shieldRestore =
						CoreShield.Mend(record.maxHealth, AEGIS_HEAL_FRACTION, self._damageShare)
					if self._destructionService then
						self._destructionService:Repair(structure, shieldRestore)
					end
					local synced =
						structure:GetAttribute(DestructibleContract.Attribute.CurrentHealth)
					record.health = if type(synced) == "number"
						then math.min(record.maxHealth, synced)
						else math.min(record.maxHealth, record.health + shieldRestore)
				end
				record.state = if record.health >= record.maxHealth
					then CityCoreContract.State.Intact
					else CityCoreContract.State.Damaged
				self:_syncStructureAttributes(record)
				self:_updateBeacon(record)
				self:_crumble(record)
				self._onCoreChanged()
			end
			return
		end
	end
end

-- Called while a round snapshot is being built, so it must not publish one.
function CityCoreService:SyncCoreHealth()
	for _, record in self._cores do
		if record.ruin then
			self:_measure(record)
		elseif
			record.active
			and record.linkedStructure
			and record.state ~= CityCoreContract.State.Destroyed
		then
			local current =
				record.linkedStructure:GetAttribute(DestructibleContract.Attribute.CurrentHealth)
			if type(current) == "number" and current ~= record.health then
				record.health = math.max(0, current)
			end
		end
	end
end

-- Whoever commands it now, whether they started there or moved in.
function CityCoreService:HasCommander(cityId: string): boolean
	for _, assigned in self._assignedCities do
		if assigned == cityId then
			return true
		end
	end
	return false
end

-- Returns the city they leave without a commander, if it still stands.
function CityCoreService:HandleDefenderRemoved(player: Player): string?
	-- The city they were in, which after moving is not the one they started with.
	local left = self._assignedCities[player.UserId]
	self._assignedCities[player.UserId] = nil
	self._lastEvacuateAt[player] = nil
	for _, record in self._cores do
		if record.ownerUserId == player.UserId then
			record.ownerUserId = 0
			self:_syncStructureAttributes(record)
		end
	end
	self._onCoreChanged()
	local record = if left then self._cores[left] else nil
	if
		not record
		or not record.active
		or record.state == CityCoreContract.State.Destroyed
		or self:HasCommander(record.cityId)
	then
		return nil
	end
	return record.cityId
end

-- Gives a city to somebody who joins a round already under way: the one they asked
-- for, one the computer is running, or a share of somebody else's. Nil when none stands.
-- `asked` is the city they want, if any.
function CityCoreService:AddDefender(player: Player, asked: string?): string?
	local best: CoreRecord? = nil
	local bestScore = -math.huge
	local wish = asked or wishOf(player)
	self:SyncCoreHealth()
	for _, cityId in self._activeCityIds do
		local record = self._cores[cityId]
		if record and record.active and record.state ~= CityCoreContract.State.Destroyed then
			local score = record.health / math.max(1, record.maxHealth)
				+ (if self:HasCommander(cityId) then 0 else 10)
				+ (if cityId == wish then 20 else 0)
			if score > bestScore then
				best, bestScore = record, score
			end
		end
	end
	if not best then
		return nil
	end
	if best.ownerUserId == 0 then
		best.ownerUserId = player.UserId
		self:_syncStructureAttributes(best)
	end
	self._assignedCities[player.UserId] = best.cityId
	player:SetAttribute("AssignedCityId", best.cityId)
	player:SetAttribute("NeedsEvacuation", false)
	-- It is no longer one player against nothing but the computer.
	self._isSoloAiCity = false
	return best.cityId
end

function CityCoreService:IsCityInPlay(cityId: string): boolean
	return self._cores[cityId] ~= nil
end

function CityCoreService:IsSoloAiCity(): boolean
	return self._isSoloAiCity
end

function CityCoreService:GetActiveCityIds(): { string }
	return table.clone(self._activeCityIds)
end

function CityCoreService:GetActiveCityCount(): number
	return #self._activeCityIds
end

function CityCoreService:GetAliveCoreCount(): number
	local count = 0
	for _, record in self._cores do
		if record.active and record.state ~= CityCoreContract.State.Destroyed then
			count += 1
		end
	end
	return count
end

function CityCoreService:AreAllCoresDestroyed(): boolean
	if #self._activeCityIds == 0 then
		return false
	end
	return self:GetAliveCoreCount() == 0
end

function CityCoreService:GetSnapshots(): { CoreSnapshot }
	local snapshots = {} :: { CoreSnapshot }
	for _, cityId in self._activeCityIds do
		local record = self._cores[cityId]
		if record then
			local power: PowerSnapshot? = nil
			if record.station then
				local health, maxHealth = healthOf(record.station)
				power = {
					position = record.station:GetPivot().Position,
					health = health,
					maxHealth = maxHealth,
					locked = self._isKaijuYoung,
				}
			end
			table.insert(snapshots, {
				cityId = record.cityId,
				displayName = record.displayName,
				coreId = record.coreId,
				coreDisplayName = record.coreDisplayName,
				perk = record.perk,
				ownerUserId = record.ownerUserId,
				state = record.state,
				health = record.health,
				maxHealth = record.maxHealth,
				position = self:_placeOf(record),
				power = power,
				mendable = if record.ruin then record.ruin.mendable else nil,
				fellAt = record.fellAt,
				repairReadyAt = workspace:GetServerTimeNow()
					+ math.max(0, record.lastRepairAt + REPAIR.CooldownSeconds - os.clock()),
			})
		end
	end
	return snapshots
end

function CityCoreService:Start()
	-- Cores activate explicitly at round start via ResetForRound.
end

function CityCoreService:Stop()
	self._roundToken += 1
	self:_clearBeacons()
	table.clear(self._cores)
	table.clear(self._activeCityIds)
	table.clear(self._assignedCities)
	table.clear(self._lastEvacuateAt)
end

return CityCoreService
