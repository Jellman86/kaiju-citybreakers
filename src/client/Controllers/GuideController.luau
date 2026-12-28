--!strict

-- The "what do I do now" card: one goal at a time, how to do it on this device,
-- and a marker over the place to go. GuideRules decides the goal; this gathers
-- what it needs to know and draws the answer.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ActionLook = require(script.Parent.Parent.ActionLook)
local AirbaseContract = require(ReplicatedStorage.Shared.AirbaseContract)
local Bar = require(script.Parent.Parent.Bar)
local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local CityState = require(ReplicatedStorage.Shared.World.CityState)
local Buttons = require(script.Parent.Parent.Buttons)
local ControlMode = require(script.Parent.Parent.ControlMode)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local EarlyRaid = require(ReplicatedStorage.Shared.EarlyRaid)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local FactoryContract = require(ReplicatedStorage.Shared.FactoryContract)
local FirstRoundStage = require(script.Parent.Parent.FirstRoundStage)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local GuideRules = require(ReplicatedStorage.Shared.GuideRules)
local HeartRules = require(ReplicatedStorage.Shared.HeartRules)
local HudScale = require(script.Parent.Parent.HudScale)
local JetContract = require(ReplicatedStorage.Shared.JetContract)
local KaijuIntel = require(ReplicatedStorage.Shared.KaijuIntel)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRest = require(ReplicatedStorage.Shared.KaijuRest)
local KaijuSprint = require(ReplicatedStorage.Shared.KaijuSprint)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LastMinute = require(ReplicatedStorage.Shared.LastMinute)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local Look = require(script.Parent.Parent.Look)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local NestContract = require(ReplicatedStorage.Shared.NestContract)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RetreatRules = require(ReplicatedStorage.Shared.RetreatRules)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local TreasureRules = require(ReplicatedStorage.Shared.TreasureRules)
local WildRules = require(ReplicatedStorage.Shared.WildRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

-- One is asked about from a little further away than the rules care for (GuideRules).
local OUTPOST_MARGIN = 80
local GOLD = Look.Color.Yellow
local GREEN = Look.Color.Green
-- What each goal is about. Those about one action have the picture of that action.
local STEP_ICONS: { [string]: string } = table.freeze({
	shoot = "Fire",
	beside = "Fire",
	fight = "Kaiju",
	climb = "Kaiju",
	young = "Pack",
	manGun = "MachineGun",
	wild = "Star",
	treasure = "Trophy",
	factory = "Factory",
	ride = "Tank",
	guns = "MachineGun",
	rebuild = "Repair",
	betterGun = "MachineGun",
	hunt = "Look",
	chase = "Kaiju",
	help = "Core",
	strike = "Strike",
	ready = "Clock",
	evolve = "Evolve",
	rest = "Nest",
	generator = "Power",
	core = "Core",
	leave = "Exit",
	walk = "City",
	outpost = "City",
	grow = "Evolve",
	city = "City",
})
local HORIZONTAL = Vector3.new(1, 0, 1)
local REFRESH_SECONDS = 0.25
local DONE_SECONDS = 1.1
local DETOUR = 1.6
local ALARM_MEMORY = 8
-- Once the young ones have been dealt with, a straggler by a gun further off is no new goal
-- for this long.
local YOUNG_REST = 10
-- The kaiju this near a teammate's core is attacking it.
local ALLY_REACH = 450
-- Guns further from the core than this belong to somebody else's city.
local OWN_GUN_REACH = 750
local BEACON_HEIGHT = 240

local player = Players.LocalPlayer

local GuideController = {}
GuideController.__index = GuideController

function GuideController.new(
	roundController: any,
	abilityResult: RemoteEvent,
	weakSpot: RemoteEvent
)
	return setmetatable({
		_roundController = roundController,
		_abilityResult = abilityResult,
		_weakSpot = weakSpot,
		_gui = nil :: ScreenGui?,
		_card = nil :: Frame?,
		_title = nil :: TextLabel?,
		_detail = nil :: TextLabel?,
		_bar = nil :: Bar.Bar?,
		_icon = nil :: ImageLabel?,
		_skin = nil :: Look.Skin?,
		_beacon = nil :: Part?,
		_step = nil :: GuideRules.Step?,
		_doneUntil = 0,
		_youngRestUntil = 0,
		-- Each step gets its tick once a round.
		_ticked = {} :: { [string]: boolean },
		_clock = 0,
		-- What the last look at a commander's city found.
		_state = nil :: any,
		-- Learnt once, not once a round.
		_hasSmashed = false,
		_hasThrownCar = false,
		_hasCharged = false,
		_hasSlammed = false,
		_hasRun = false,
		_hasUsedSpecial = false,
		_hasUsedPower = false,
		_hasCalledBrood = false,
		_hasWokenNest = false,
		_hasDriven = false,
		_hasFlown = false,
		_hasHitWeakSpot = false,
		_hasClimbed = false,
		_connections = {} :: { RBXScriptConnection },
	}, GuideController)
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if root and root:IsA("BasePart") then root else nil
end

local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * HORIZONTAL).Magnitude
end

local function inputKind(): GuideRules.Input
	local device = Buttons.Device()
	return if device == "Gamepad" and Buttons.IsPlayStation() then "PlayStation" else device
end

local function numberOn(instance: Instance?, name: string, fallback: number): number
	local value = if instance then instance:GetAttribute(name) else nil
	return if type(value) == "number" then value else fallback
end

-- The wild place that is awake, as this player finds it. A LAST STAND keeps everybody by the
-- last city, unless they are at such a place already.
local function wildFrom(position: Vector3, isKaiju: boolean): GuideRules.Wild?
	local state = ReplicatedStorage:FindFirstChild(WildRules.FolderName)
	local id = if state then state:GetAttribute(WildRules.Attribute.Awake) else nil
	local place = if type(id) == "string" then WorldPlan.WildPlace(id) else nil
	if not state or not place then
		return nil
	end
	local radius = if isKaiju then WildRules.KaijuRadius else WildRules.CommanderRadius
	local inRing = WildRules.IsInRing(place.center, position, radius)
	if LastStandRules.IsOn() and not inRing then
		return nil
	end
	local share = if isKaiju then WildRules.Attribute.Kaiju else WildRules.Attribute.Commanders
	return {
		name = place.name,
		distance = flatDistance(place.center, position),
		inRing = inRing,
		progress = numberOn(state, share, 0),
		contested = state:GetAttribute(WildRules.Attribute.Contested) == true,
		secondsLeft = numberOn(state, WildRules.Attribute.Until, 0) - Workspace:GetServerTimeNow(),
		points = WildRules.HolderPoints * RoundTwist.PointTimes(),
	}
end

-- The one outside their own city, while there is one.
local function airbaseFrom(position: Vector3, cityId: any): GuideRules.Airbase?
	local folder = ReplicatedStorage:FindFirstChild(AirbaseContract.FolderName)
	local base = if type(cityId) == "string" then WorldPlan.AirbaseOf(cityId) else nil
	local record = if folder and base then folder:FindFirstChild(base.cityId) else nil
	if not base or not record then
		return nil
	end
	local isOpen = record:GetAttribute(AirbaseContract.Attribute.Open) == true
	-- Its ring until it has been taken, and then the stand where the planes are.
	local place = if isOpen then base.stand.Position else base.gate
	return {
		position = place,
		distance = flatDistance(place, position),
		isOpen = isOpen,
		inRing = AirbaseContract.IsInRing(position - base.gate),
		progress = numberOn(record, AirbaseContract.Attribute.Progress, 0),
	}
end

local function isAnyNestAwake(): boolean
	local records = ReplicatedStorage:FindFirstChild(NestContract.FolderName)
	for _, record in if records then records:GetChildren() else {} do
		if record:GetAttribute(NestContract.Attribute.State) == NestContract.State.Awake then
			return true
		end
	end
	return false
end

-- The nearest sky nest that sleeps, for a kaiju, or that is awake, for a commander.
local function nestFrom(position: Vector3, isKaiju: boolean): GuideRules.Nest?
	local records = ReplicatedStorage:FindFirstChild(NestContract.FolderName)
	local wanted = if isKaiju then NestContract.State.Asleep else NestContract.State.Awake
	local best: GuideRules.Nest? = nil
	for _, record in if records and not LastStandRules.IsOn() then records:GetChildren() else {} do
		local nest = WorldPlan.Nest(record.Name)
		if not nest or record:GetAttribute(NestContract.Attribute.State) ~= wanted then
			continue
		end
		local distance = flatDistance(nest.center, position)
		if not best or distance < best.distance then
			best = {
				position = nest.center,
				distance = distance,
				inRing = distance <= NestContract.Radius,
				progress = numberOn(record, NestContract.Attribute.Progress, 0),
			}
		end
	end
	return best
end

-- The nearest treasure that nobody has taken yet. In a LAST STAND the same goes for these.
local function treasureFrom(position: Vector3, isKaiju: boolean): GuideRules.Treasure?
	local states = ReplicatedStorage:FindFirstChild(TreasureRules.FolderName)
	local best: GuideRules.Treasure? = nil
	local radius = if isKaiju then TreasureRules.KaijuRadius else TreasureRules.CommanderRadius
	local share = if isKaiju
		then TreasureRules.Attribute.Kaiju
		else TreasureRules.Attribute.Commanders
	for _, state in if states then states:GetChildren() else {} do
		local place = WorldPlan.WildPlace(state.Name)
		if not place or state:GetAttribute(TreasureRules.Attribute.Open) ~= true then
			continue
		end
		local distance = flatDistance(place.center, position)
		local inRing = distance <= radius
		if (inRing or not LastStandRules.IsOn()) and (not best or distance < best.distance) then
			best = {
				id = place.id,
				name = place.name,
				distance = distance,
				inRing = inRing,
				progress = numberOn(state, share, 0),
				contested = state:GetAttribute(TreasureRules.Attribute.Contested) == true,
			}
		end
	end
	return best
end

-- The nearest house of an outpost that is still up.
local function nearestInOutpost(position: Vector3): (Vector3?, number?)
	local outpost =
		WorldPlan.OutpostAt(position.X, position.Z, GuideRules.OutpostSeen + OUTPOST_MARGIN)
	if not outpost then
		return nil, nil
	end
	local ruins = CityState.GetFolder()
	local byId = WorldPlan.Get().buildingById
	local best: Vector3?, bestDistance = nil, math.huge
	for _, id in outpost.buildings do
		local house = byId[id]
		local at = house.cframe.Position
		local distance = flatDistance(at, position) - math.max(house.size.X, house.size.Z) / 2
		if distance < bestDistance and not ruins:GetAttribute(id) then
			best, bestDistance = at, distance
		end
	end
	return best, math.max(0, bestDistance)
end

-- The nearest of the kaiju's young that is close to this commander or to one of their guns.
local function nearestYoung(position: Vector3, guns: { Vector3 }): (Vector3?, number?)
	local best: Vector3? = nil
	local shortest = math.huge
	for _, young in CollectionService:GetTagged(BroodContract.Tag) do
		-- An egg bites nobody. The nest it lies in has a step of its own.
		local isEgg = young:GetAttribute(BroodContract.MobAttribute) == BroodContract.SkyEgg.id
		local at = if young:IsA("Model") and not isEgg then young:GetPivot().Position else nil
		local distance = if at then flatDistance(at, position) else math.huge
		if not at or distance >= shortest then
			continue
		end
		local isClose = distance < GuideRules.YoungReach
		for _, gun in if isClose then {} else guns do
			isClose = isClose or flatDistance(at, gun) < GuideRules.YoungReach
		end
		if isClose then
			best, shortest = at, distance
		end
	end
	return best, if best then shortest else nil
end

function GuideController:_commanderStep(snapshot: any, root: BasePart): (GuideRules.Step, any)
	local shop = UnitContract.ShopAttribute
	local cityId = player:GetAttribute("AssignedCityId")
	local shops = ReplicatedStorage:FindFirstChild(UnitContract.ShopsName)
	local mine = if shops
			and type(cityId) == "string"
			and cityId ~= ""
		then shops:FindFirstChild(cityId)
		else nil
	local corePosition: Vector3? = nil
	-- The power station while it stands, and then the core.
	local ward: Vector3? = nil
	local hasPower = false
	local isYoung = false
	for _, core in snapshot.coreSnapshots or {} do
		isYoung = isYoung or (core.power ~= nil and core.power.locked == true)
		if core.cityId == cityId then
			corePosition = core.position
			hasPower = core.power ~= nil
			ward = if core.power and not GameMode.IsRuin()
				then core.power.position
				else core.position
		end
	end

	local ownGuns = {} :: { Vector3 }
	local gunsHeld = 0
	local freeGun, ownGun = nil :: Vector3?, nil :: Vector3?
	local brokenGun: Vector3?, weakGun: Vector3? = nil, nil
	local freeDistance, ownDistance, brokenDistance = math.huge, math.huge, math.huge
	local weakDistance = math.huge
	local points = numberOn(player, EconomyContract.PlayerAttribute.DefenderPoints, 0)
	for _, gun in CollectionService:GetTagged(TurretContract.Tag) do
		if not gun:IsA("Model") or not gun:IsDescendantOf(Workspace) then
			continue
		end
		local position = gun:GetPivot().Position
		if corePosition and flatDistance(position, corePosition) > OWN_GUN_REACH then
			continue
		end
		local distance = flatDistance(position, root.Position)
		if numberOn(gun, TurretContract.Attribute.Health, 1) <= 0 then
			local cost =
				EconomyContract.GetRebuildCost(gun:GetAttribute(TurretContract.Attribute.Archetype))
			if
				gun:GetAttribute(TurretContract.Attribute.CanRebuild) == true
				and cost
				and points >= cost
				and distance < brokenDistance
			then
				brokenGun, brokenDistance = position, distance
			end
		elseif gun:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human then
			-- The two at the power station came with the city, and the two at the airbase with it.
			if
				gun:GetAttribute(TurretContract.Attribute.GuardsStation) ~= true
				and gun:GetAttribute(TurretContract.Attribute.GuardsAirbase) ~= true
			then
				gunsHeld += 1
			end
			table.insert(ownGuns, position)
			local better = EconomyContract.GetUpgradeCost(
				gun:GetAttribute(TurretContract.Attribute.Archetype),
				numberOn(gun, TurretContract.Attribute.Tier, 1) + 1
			)
			if better and points >= better and distance < weakDistance then
				weakGun, weakDistance = position, distance
			end
			if
				distance < ownDistance
				and numberOn(gun, TurretContract.Attribute.PilotUserId, 0) == 0
			then
				ownGun, ownDistance = position, distance
			end
		elseif
			distance < freeDistance
			and gun:GetAttribute(TurretContract.Attribute.GuardsAirbase) ~= true
		then
			freeGun, freeDistance = position, distance
		end
	end

	local factoryPosition = if mine then mine:GetAttribute(shop.Position) else nil
	local factoryDistance = if typeof(factoryPosition) == "Vector3"
		then flatDistance(factoryPosition, root.Position)
		else nil
	local factoryProgress: number? = nil
	if factoryDistance and factoryDistance < 60 then
		for _, factory in CollectionService:GetTagged(FactoryContract.Tag) do
			if factory:IsA("Model") and factory:GetAttribute("HomeCityId") == cityId then
				factoryProgress = numberOn(factory, FactoryContract.Attribute.CaptureProgress, 0)
			end
		end
	end

	local function stand(attribute: string): (Vector3?, number?)
		local position = if mine then mine:GetAttribute(attribute) else nil
		if typeof(position) ~= "Vector3" then
			return nil, nil
		end
		return position, flatDistance(position, root.Position)
	end
	local console, consoleDistance = stand(shop.Console)
	local home = if type(cityId) == "string" then WorldPlan.CityById(cityId) else nil
	local mode = ControlMode.Get()
	local lesson = if ControlMode.IsInJet()
		then player:GetAttribute(JetContract.LessonAttribute) or "Turn"
		else nil
	self._hasFlown = self._hasFlown or lesson ~= nil
	self._hasDriven = self._hasDriven or ((mode == "Tank" or mode == "Mobility") and lesson == nil)
	self._hasClimbed = self._hasClimbed or ClimbRules.IsOn(player.Character)
	local young, youngDistance = nearestYoung(root.Position, ownGuns)
	if
		youngDistance
		and youngDistance > GuideRules.YoungInSight
		and os.clock() < self._youngRestUntil
	then
		young, youngDistance = nil, nil
	end

	local report = KaijuIntel.Read()
	local current = if self._step then self._step.id else nil
	-- Losing sight of it for a moment in a fight does not end the fight.
	local spotted = report ~= nil
		and (
			report.spotted
			or (
				GuideRules.IsAlarm(current)
				and Workspace:GetServerTimeNow() - report.seenAt < ALARM_MEMORY
			)
		)
	local ally: any = nil
	if spotted and report then
		-- A little further off counts while the card already says so.
		local reach = if current == "help" then ALLY_REACH * 1.4 else ALLY_REACH
		for _, core in snapshot.coreSnapshots or {} do
			if
				core.cityId ~= cityId
				and core.state ~= "Destroyed"
				and core.position
				and flatDistance(core.position, report.position) < reach
			then
				ally = core
			end
		end
	end
	local tier = numberOn(mine, shop.Tier, 1)
	local kaiju = KaijuLocator.Character()
	local humanoid = if kaiju then kaiju:FindFirstChildOfClass("Humanoid") else nil
	local state: GuideRules.CommanderState = {
		input = inputKind(),
		mode = mode,
		factoryOpen = mine ~= nil and mine:GetAttribute(shop.Open) == true,
		factoryLost = mine ~= nil and mine:GetAttribute(shop.Destroyed) == true,
		factoryPosition = if typeof(factoryPosition) == "Vector3" then factoryPosition else nil,
		factoryDistance = factoryDistance,
		factoryProgress = factoryProgress,
		gunsHeld = gunsHeld,
		freeGun = freeGun,
		brokenGun = brokenGun,
		weakGun = weakGun,
		ownGun = ownGun,
		ownGunDistance = ownDistance,
		points = points,
		tier = tier,
		units = numberOn(mine, shop.Units, 0),
		capacity = UnitContract.Capacity[tier] or 0,
		tanks = numberOn(mine, shop.CountPrefix .. "Tank", 0)
			+ numberOn(mine, shop.CountPrefix .. "SiegeTank", 0),
		shopOpen = player:GetAttribute(PanelState.Attribute.Shop) == true,
		console = console,
		consoleDistance = consoleDistance,
		ridesDistance = if home then flatDistance(home.hub.Position, root.Position) else nil,
		hasDriven = self._hasDriven,
		kaijuSpotted = spotted,
		hasPower = hasPower,
		isRuin = GameMode.IsRuin(),
		kaijuToCore = if report and ward then flatDistance(report.position, ward) else nil,
		coreDistance = if ward then flatDistance(ward, root.Position) else nil,
		kaijuName = KaijuRoster.Get(snapshot.kaijuKind).name,
		allyName = if ally then ally.displayName else nil,
		allyPosition = if ally then ally.position else nil,
		allyDistance = if ally then flatDistance(ally.position, root.Position) else nil,
		isDeep = MapRoster.InPlay().id == "deep",
		hasHitWeakSpot = self._hasHitWeakSpot,
		hasClimbed = self._hasClimbed,
		young = young,
		youngDistance = youngDistance,
		isYoung = isYoung,
		retreat = if kaiju then kaiju:GetAttribute(RetreatRules.Attribute) :: string? else nil,
		isHealing = humanoid ~= nil and KaijuRest.IsWorthChasing(
			(kaiju :: Model):GetAttribute(KaijuRest.Attribute),
			humanoid.Health,
			humanoid.MaxHealth,
			current == "chase"
		),
		kaijuDistance = if report then flatDistance(report.position, root.Position) else nil,
		wild = wildFrom(root.Position, false),
		treasure = treasureFrom(root.Position, false),
		jet = lesson :: GuideRules.JetLesson?,
		airbase = airbaseFrom(root.Position, cityId),
		nest = nestFrom(root.Position, false),
		hasFlown = self._hasFlown,
		current = current,
		stage = FirstRoundStage.Get(),
	}
	return GuideRules.Commander(state), state
end

function GuideController:_kaijuStep(snapshot: any, root: BasePart): (GuideRules.Step, any)
	local coreName: string? = nil
	local coreDistance = math.huge
	local generatorDistance: number? = nil
	local cityLeft = 1
	local left, total = 0, 0
	local standing: { [string]: boolean } = {}
	for _, core in snapshot.coreSnapshots or {} do
		total += 1
		if core.state ~= "Destroyed" then
			left += 1
			standing[core.cityId] = true
			local distance = if core.position
				then flatDistance(core.position, root.Position)
				else math.huge
			if distance < coreDistance then
				coreName, coreDistance = core.displayName, distance
				cityLeft = core.health / math.max(1, core.maxHealth)
				generatorDistance = if core.power and not GameMode.IsRuin()
					then flatDistance(core.power.position, root.Position)
					else nil
			end
		end
	end
	local humanoid = (root.Parent :: Instance):FindFirstChildOfClass("Humanoid")
	local plan = WorldPlan.Get()
	-- A lair's walls are only cut through towards the cities, so until it is behind
	-- the kaiju everything is reached through one of those gaps.
	local wayOut: Vector3? = nil
	local lair = WorldPlan.LairAt(root.Position)
	local hasNotEvolved = numberOn(player, EconomyContract.PlayerAttribute.EvolutionLevel, 0) == 0
	if lair and hasNotEvolved then
		-- It cannot do much to a city yet, so what counts is the whole of the way to a town.
		local way = WorldPlan.QuickestWayOut(lair, root.Position, root.CFrame.LookVector)
		wayOut = if way then way.gap else nil
	elseif lair then
		local middle = lair.center * HORIZONTAL
		local nearest = math.huge
		for _, city in plan.cities do
			-- A round can leave a city out, and there is nothing to win in that one.
			if not standing[city.cityId] then
				continue
			end
			local gap = middle + (city.center * HORIZONTAL - middle).Unit * (lair.outerRadius + 40)
			local distance = flatDistance(gap, root.Position)
			local facing = root.CFrame.LookVector:Dot((gap - root.Position * HORIZONTAL).Unit)
			-- From the middle they are all as near; the one ahead wins.
			local cost = distance * (1.5 - facing * 0.5)
			if cost < nearest then
				wayOut, nearest = gap, cost
			end
		end
	end
	if wayOut then
		-- The plan's gaps lie flat at nought. The moon's ground is some three hundred studs up:
		-- there the marker's light stood inside the rock, and its arrow pointed off the screen.
		wayOut = Vector3.new(wayOut.X, WorldPlan.BaseHeight(wayOut.X, wayOut.Z), wayOut.Z)
	end
	local outpost, outpostDistance = nearestInOutpost(root.Position)
	local attributes = EconomyContract.PlayerAttribute
	local level = numberOn(player, attributes.EvolutionLevel, 0)
	local isYoung = CoreShield.IsYoung(level)
	local settlementName, settlementPosition = nil :: string?, nil :: Vector3?
	local settlementDistance, best = math.huge, math.huge
	-- Until it has evolved, a town is the only place it can do anything.
	for _, group in (if isYoung then { plan.towns } else { plan.cities, plan.towns }) :: { { any } } do
		for _, place in group do
			local distance = math.max(0, flatDistance(place.center, root.Position) - place.radius)
			settlementDistance = math.min(settlementDistance, distance)
			-- A city with a core to break is worth a longer walk than anywhere else.
			local cost = if standing[place.cityId] then distance else (distance + 60) * DETOUR
			if cost < best then
				settlementName, settlementPosition, best = place.displayName, place.center, cost
			end
		end
	end
	if player.Character and player.Character:GetAttribute(KaijuSprint.Attribute) then
		self._hasRun = true
	end
	self._hasWokenNest = self._hasWokenNest or isAnyNestAwake()
	local energy = numberOn(player, attributes.BioEnergy, 0)
	local pending = player:GetAttribute(attributes.EvolutionChoicesPending)
	local kind = KaijuRoster.Get(snapshot.kaijuKind)
	local state: GuideRules.KaijuState = {
		input = inputKind(),
		specialName = kind.specialLabel,
		powerName = kind.powerLabel,
		hasUsedPower = self._hasUsedPower,
		canTakeCar = player:GetAttribute(CarryRules.NearAttribute) == true,
		hasThrownCar = self._hasThrownCar,
		canCallBrood = BroodContract.Problem(
			numberOn(player, BroodContract.PlayerAttribute.Energy, 0),
			numberOn(player, BroodContract.PlayerAttribute.Alive, 0)
		) == nil,
		hasCalledBrood = self._hasCalledBrood,
		evolutionReady = type(pending) == "string" and pending ~= "",
		-- Trees and cars go down underfoot, which teaches nobody to smash.
		hasBroken = level > 0 or (self._hasSmashed and energy > 0),
		hasCharged = self._hasCharged,
		hasSlammed = self._hasSlammed,
		hasRun = self._hasRun,
		hasUsedSpecial = self._hasUsedSpecial,
		isYoung = isYoung,
		energy = energy,
		nextEvolutionAt = if numberOn(player, attributes.EvolutionRestUntil, 0)
				> Workspace:GetServerTimeNow()
			then nil
			else EconomyContract.EvolutionThresholds[level + 1],
		coresLeft = left,
		coresTotal = total,
		coreName = coreName,
		coreDistance = coreDistance,
		generatorDistance = generatorDistance,
		isRuin = GameMode.IsRuin(),
		cityLeft = cityLeft,
		settlementName = settlementName,
		settlementPosition = settlementPosition,
		settlementDistance = settlementDistance,
		wayOut = wayOut,
		lairName = if lair then lair.name else nil,
		outpost = outpost,
		outpostDistance = outpostDistance,
		wild = wildFrom(root.Position, true),
		treasure = treasureFrom(root.Position, true),
		nest = nestFrom(root.Position, true),
		hasWokenNest = self._hasWokenNest,
		health = if humanoid then humanoid.Health / math.max(1, humanoid.MaxHealth) else nil,
		isAway = WorldPlan.IsClearOfCities(root.Position, KaijuRest.Margin),
		isLastMinute = LastMinute.IsOn(),
		current = if self._step then self._step.id else nil,
		stage = FirstRoundStage.Get(),
	}
	return GuideRules.Kaiju(state), state
end

-- Green for a moment when a goal has been reached.
function GuideController:_paint(done: boolean)
	local skin = self._skin :: Look.Skin
	local title, detail = self._title :: TextLabel, self._detail :: TextLabel
	local side = Look.Side()
	skin.Set(if done then "Button" else "Main", if done then GREEN else nil)
	title.FontFace = if side == "Kaiju" then Look.Face.Shout else Look.Face.Plate
	detail.FontFace = Look.Face.Body
	title.TextColor3 = if done then Look.Color.Ink else Look.WordColor("Title")
	detail.TextColor3 = if done then Look.Color.Ink else Look.WordColor("Body");
	(self._icon :: ImageLabel).ImageColor3 = title.TextColor3
end

function GuideController:_show(step: GuideRules.Step)
	local previous = self._step
	self._step = step;
	(self._title :: TextLabel).Text = step.title;
	(self._detail :: TextLabel).Text = step.detail
	local bar = self._bar :: Bar.Bar
	bar.frame.Visible = step.progress ~= nil
	bar.Set(step.progress or 0)
	if previous and previous.id == step.id then
		return
	end
	self:_paint(false)
	Look.SetIcon(self._icon, self:_iconFor(step.id))
	-- A new goal arrives with a bang, so the change is noticed.
	if player:GetAttribute("ReducedEffects") ~= true then
		Look.Pop(self._icon :: ImageLabel, 1.7, 0.4)
	end
end

function GuideController:_iconFor(id: string): string
	local kind = KaijuRoster.Get(player:GetAttribute(KaijuRoster.ActiveAttribute))
	local action = ActionLook.Get(id, kind)
	return STEP_ICONS[id] or (if action then action.icon else "Flag")
end

function GuideController:_celebrate()
	self._doneUntil = os.clock() + DONE_SECONDS
	-- Without its count, which was true a moment ago and is not now.
	local title = string.gsub((self._step :: GuideRules.Step).title, "%s*%b()$", "");
	(self._title :: TextLabel).Text = `✓  {title}`
	self:_paint(true)
	Look.SetIcon(self._icon, "Trophy");
	(self._detail :: TextLabel).Text = "Done!"
	(self._bar :: Bar.Bar).frame.Visible = false
	-- Forgotten, or the next look finds it done again and never moves on.
	self._step = nil
	Sfx.Play("Capture")
end

-- How far a newcomer is with their first round (FirstRound), by the last look at things.
function GuideController:_watchStage(isActive: boolean, isKaiju: boolean)
	if not isActive then
		self._state = nil
		FirstRoundStage.Clear()
		return
	end
	local state = self._state
	local raidAt = player:GetAttribute(EarlyRaid.Attribute)
	local treasures = 0
	local places = ReplicatedStorage:FindFirstChild(TreasureRules.FolderName)
	for _, place in if places then places:GetChildren() else {} do
		treasures += if place:GetAttribute(TreasureRules.Attribute.Open) == true then 1 else 0
	end
	FirstRoundStage.Step(isKaiju, {
		factoryOpen = state ~= nil and state.factoryOpen == true,
		isArmed = state ~= nil and (state.gunsHeld or 0) >= GuideRules.GunGoal,
		raidAgo = if type(raidAt) == "number" then Workspace:GetServerTimeNow() - raidAt else nil,
		youngNear = state ~= nil and state.young ~= nil,
		hasEvolved = numberOn(player, EconomyContract.PlayerAttribute.EvolutionLevel, 0) > 0,
		treasures = treasures,
		treasureDistance = if state and state.treasure then state.treasure.distance else nil,
	})
end

function GuideController:_refresh()
	local snapshot = self._roundController:GetSnapshot()
	local root = rootPart()
	local isKaiju = PlayerRole.IsKaiju(player)
	self:_watchStage(
		snapshot ~= nil and snapshot.phase == "Active" and (isKaiju or PlayerRole.IsHuman(player)),
		isKaiju
	)
	if
		not snapshot
		or snapshot.phase ~= "Active"
		or not root
		or player:GetAttribute("GuideOff") == true
		or player:GetAttribute("NeedsEvacuation") == true
		or PanelState.IsDown()
		-- It is won, and the last city falls in a moment.
		or ReplicatedStorage:GetAttribute(HeartRules.LastAttribute) == true
		or not (isKaiju or PlayerRole.IsHuman(player))
	then
		if not snapshot or snapshot.phase ~= "Active" then
			table.clear(self._ticked)
		end
		self._step = nil
		self._doneUntil = 0
		player:SetAttribute(GuideRules.StepAttribute, nil)
		player:SetAttribute(GuideRules.TreasureAttribute, nil)
		return
	end
	if os.clock() < self._doneUntil then
		return
	end
	local step: GuideRules.Step, state: any
	if isKaiju then
		step, state = self:_kaijuStep(snapshot, root)
	else
		step, state = self:_commanderStep(snapshot, root)
	end
	self._state = state
	local previous = self._step
	if previous and previous.id ~= step.id then
		if previous.id == "young" then
			self._youngRestUntil = os.clock() + YOUNG_REST
		end
		local done = if isKaiju
			then GuideRules.IsKaijuStepDone(previous.id, state)
			else GuideRules.IsCommanderStepDone(previous.id, state)
		if done and not self._ticked[previous.id] then
			self._ticked[previous.id] = previous.id ~= "evolve"
			self:_celebrate()
			return
		end
	end
	self:_show(step)
	FirstRoundStage.Carded(step.id)
	player:SetAttribute(GuideRules.StepAttribute, step.id)
	player:SetAttribute(
		GuideRules.TreasureAttribute,
		if step.id == "treasure" and state.treasure then state.treasure.id else nil
	)
end

function GuideController:_drawMarker()
	local beacon = self._beacon :: Part
	local gui, camera = self._gui :: ScreenGui, Workspace.CurrentCamera
	local step = self._step
	local target = if step and os.clock() >= self._doneUntil then step.target else nil
	local root = rootPart()
	if not step or not target or not camera or not root or not gui.Enabled then
		MarkerLayer.Hide("Goal")
		beacon.Transparency = 1
		return
	end
	local distance = flatDistance(target, root.Position)
	-- From close by, or flown up to, it would be a wall of light across the screen.
	local near = flatDistance(target, camera.CFrame.Position)
	beacon.Transparency = if distance > 24 then 1 - 0.45 * math.clamp((near - 30) / 90, 0, 1) else 1
	beacon.Position = target + Vector3.new(0, BEACON_HEIGHT / 2, 0)
	if distance <= 24 then
		MarkerLayer.Hide("Goal")
		return
	end
	MarkerLayer.Show("Goal", {
		world = target + Vector3.new(0, 22, 0),
		text = step.targetName or "GO HERE",
		color = GOLD,
		icon = self:_iconFor(step.id),
		big = true,
		priority = MarkerLayer.Priority.Goal,
		distance = distance,
	})
end

function GuideController:_build(gui: ScreenGui)
	local card = Instance.new("Frame")
	card.Name = "GuideCard"
	card.Size = UDim2.fromOffset(356, 90)
	card.Parent = gui
	self._card = card
	self._skin = Look.Dress(card, "Main")
	MarkerLayer.KeepClear(card)
	HudScale.Attach(card, 0.74)
	local function place()
		-- Under the kaiju's own face and health, or in the corner, below the buttons
		-- that Roblox keeps there on a touch screen.
		local scale = HudScale.Get(0.74)
		local top = if HudScale.IsTouch() then 58 else 12
		if HudScale.IsTouch() and scale > 0.9 then
			-- On a tablet the kaiju's health plate hangs that much lower.
			top = 68
		end
		if PlayerRole.IsKaiju(player) then
			top = 14 + math.round(104 * scale)
		end
		card.Position = UDim2.fromOffset(12, top)
	end
	HudScale.Bind(card, place)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal(PlayerRole.Attribute):Connect(place)
	)
	local icon = Look.Icon(card, "Flag", 48)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 18, 0.5, -2)
	self._icon = icon

	local function text(name: string, size: number, y: number, height: number): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(76, y)
		label.Size = UDim2.new(1, -88, 0, height)
		label.TextSize = size
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.Parent = card
		return label
	end
	local title = text("Title", 21, 12, 24)
	title.TextTruncate = Enum.TextTruncate.AtEnd
	self._title = title
	local detail = text("Detail", 16, 36, 36)
	detail.TextWrapped = true
	self._detail = detail
	Look.OnSide(card, function()
		self:_paint(false)
	end)

	local bar = Bar.New(card, UDim2.new(0, 78, 1, -17), UDim2.new(1, -98, 0, 6))
	bar.Set(0, Look.Color.Orange, true)
	self._bar = bar

	local beacon = Instance.new("Part")
	beacon.Name = "GuideBeacon"
	beacon.Size = Vector3.new(3, BEACON_HEIGHT, 3)
	beacon.Color = GOLD
	beacon.Material = Enum.Material.Neon
	beacon.Transparency = 1
	beacon.Anchored = true
	beacon.CanCollide = false
	beacon.CanQuery = false
	beacon.CanTouch = false
	beacon.CastShadow = false
	beacon.Parent = Workspace
	self._beacon = beacon
end

function GuideController:Start()
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "GuideHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	gui.Enabled = false
	self._gui = gui
	self:_build(gui)

	table.insert(
		self._connections,
		self._abilityResult.OnClientEvent:Connect(function(result: any)
			if type(result) == "table" and result.accepted == true then
				if result.abilityId == "basic" then
					self._hasSmashed = true
				elseif result.abilityId == "charge" then
					self._hasCharged = true
				elseif result.abilityId == "slam" or result.abilityId == "leapLand" then
					self._hasSlammed = true
				elseif result.abilityId == "beamStart" or result.abilityId == "barrageLift" then
					self._hasUsedSpecial = true
				elseif
					result.abilityId == "clap"
					or result.abilityId == "quake"
					or result.abilityId == "whirlpool"
					or result.abilityId == "lift"
				then
					self._hasUsedPower = true
				elseif result.abilityId == "carThrow" or result.abilityId == "grabThrow" then
					self._hasThrownCar = true
				elseif result.abilityId == "brood" then
					self._hasCalledBrood = true
				end
			end
		end)
	)
	table.insert(
		self._connections,
		self._weakSpot.OnClientEvent:Connect(function(message: any)
			-- Breaking one is announced to everybody; a hit only to whoever made it.
			if type(message) == "table" and not message.broken then
				self._hasHitWeakSpot = true
			end
		end)
	)
	table.insert(
		self._connections,
		RunService.RenderStepped:Connect(function(dt)
			self._clock += dt
			if self._clock >= REFRESH_SECONDS then
				self._clock = 0
				self:_refresh()
				local step = self._step
				gui.Enabled = (step ~= nil or os.clock() < self._doneUntil)
					-- The posters say it themselves, and need the room.
					and player:GetAttribute(PanelState.CardsUp) ~= true
					and player:GetAttribute(PanelState.Scene) ~= true
					and player:GetAttribute(PanelState.Stamp) ~= true
					and player:GetAttribute(PanelState.Held) ~= true
					-- Hanging on to the kaiju there is one thing to do, and a sign for it.
					and not ClimbRules.IsOn(player.Character)
					and not (HudScale.IsCompact() and player:GetAttribute(PanelState.Notice))
					and player:GetAttribute(PanelState.Attribute.Map) ~= true
			end
			self:_drawMarker()
		end)
	)
end

function GuideController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
	if self._beacon then
		self._beacon:Destroy()
		self._beacon = nil
	end
end

return GuideController
