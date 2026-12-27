--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Keep characters unloaded until KaijuService can place them explicitly on
-- the Command Overlook or active role spawn.
Players.CharacterAutoLoads = false

local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local AirstrikeService = require(script.Services.AirstrikeService)
local AiKaijuService = require(script.Services.AiKaijuService)
local AtmosphereService = require(script.Services.AtmosphereService)
local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local BroodService = require(script.Services.BroodService)
local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local CityCoreService = require(script.Services.CityCoreService)
local CombatService = require(script.Services.CombatService)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local DestructionService = require(script.Services.DestructionService)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local EconomyService = require(script.Services.EconomyService)
local EnemyService = require(script.Services.EnemyService)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local FloodService = require(script.Services.FloodService)
local MoonService = require(script.Services.MoonService)
local FactoryService = require(script.Services.FactoryService)
local KaijuIntelService = require(script.Services.KaijuIntelService)
local KaijuRig = require(script.World.KaijuRig)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local GrabService = require(script.Services.GrabService)
local JourneyService = require(script.Services.JourneyService)
local HipSway = require(ReplicatedStorage.Shared.HipSway)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local FallGuard = require(script.World.FallGuard)
local HatchlingBody = require(script.World.HatchlingBody)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local KaijuService = require(script.Services.KaijuService)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local LeapRules = require(ReplicatedStorage.Shared.LeapRules)
local LivingWorldService = require(script.Services.LivingWorldService)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local LobbyService = require(script.Services.LobbyService)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local ModularDestructionService = require(script.Services.ModularDestructionService)
local PlayerReadiness = require(script.Services.PlayerReadiness)
local PlaytestService = require(script.Services.PlaytestService)
local PrototypeWorldService = require(script.Services.PrototypeWorldService)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)
local PowerService = require(script.Services.PowerService)
local RampageService = require(script.Services.RampageService)
local RateLimiter = require(ReplicatedStorage.Shared.RateLimiter)
local RoundService = require(script.Services.RoundService)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local SoloTuning = require(ReplicatedStorage.Shared.SoloTuning)
local SpectateService = require(script.Services.SpectateService)
local SupplyContract = require(ReplicatedStorage.Shared.SupplyContract)
local SupplyDropService = require(script.Services.SupplyDropService)
local TransportService = require(script.Services.TransportService)
local TurretPlacementService = require(script.Services.TurretPlacementService)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TwistService = require(script.Services.TwistService)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local TurretService = require(script.Services.TurretService)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)
local WeakSpotService = require(script.Services.WeakSpotService)
local WildRules = require(ReplicatedStorage.Shared.WildRules)
local WildService = require(script.Services.WildService)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local remotes = ReplicatedStorage:WaitForChild("Remotes")

local function getOrCreateRemoteEvent(name: string): RemoteEvent
	local existing = remotes:FindFirstChild(name)
	if existing then
		assert(existing:IsA("RemoteEvent"), `Remotes.{name} must be a RemoteEvent`)
		return existing
	end

	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotes
	return remote
end

local roundStateRemote = getOrCreateRemoteEvent("RoundState")
local abilityRequestRemote = getOrCreateRemoteEvent("AbilityRequest")
local grabWriggleRemote = getOrCreateRemoteEvent(GrabRules.RemoteName)
local abilityResultRemote = getOrCreateRemoteEvent("AbilityResult")
local abilityEffectRemote = getOrCreateRemoteEvent("AbilityEffect")
local destructionStateRemote = getOrCreateRemoteEvent("DestructionState")
local turretFiredRemote = getOrCreateRemoteEvent("TurretFired")
local vehicleControlRemote = getOrCreateRemoteEvent("VehicleControl")
local playerSettingsRemote = getOrCreateRemoteEvent("PlayerSettings")
local turretActionRemote = getOrCreateRemoteEvent("TurretAction")
local evolutionSelectRemote = getOrCreateRemoteEvent("EvolutionSelect")
local mobilityControlRemote = getOrCreateRemoteEvent("MobilityVehicleControl")
local modularChunkRemote = getOrCreateRemoteEvent("ModularChunkEvent")
local cityActionRemote = getOrCreateRemoteEvent("CityAction")
local unitActionRemote = getOrCreateRemoteEvent(UnitContract.RemoteName)
local watchRemote = getOrCreateRemoteEvent(LobbyContract.WatchRemote)
local weakSpotRemote = getOrCreateRemoteEvent(WeakSpotContract.RemoteName)
local floodRemote = getOrCreateRemoteEvent(FloodRules.Remote)

local playtestService = PlaytestService.new()
local journeyService = JourneyService.new()
local roundService = RoundService.new(roundStateRemote)
local worldService: any = if Config.World.LivingIsland
	then LivingWorldService.new(function()
		return roundService:GetPhase() == "Active"
	end)
	else PrototypeWorldService.new()
local atmosphereService = AtmosphereService.new()
local lobbyService = LobbyService.new()
local cityCoreService: any = nil
local spectateService = SpectateService.new({
	isRoundActive = function()
		return roundService:GetPhase() == "Active"
	end,
	getCityIds = function()
		return cityCoreService:GetActiveCityIds()
	end,
})
local economyService = EconomyService.new(roundService)

local kaijuService: any = nil
local turretService: any = nil
local factoryService: any = nil
local transportService: any = nil
local aiKaijuService: any = nil
local broodService: any = nil
local enemyService: any = nil
local combatService: any = nil
local grabService: any = nil
local rampageService: any = nil
local powerService: any = nil
local remoteRateLimiter = RateLimiter.new()

-- What hurting the kaiju pays.
local function damagePoints(damage: number, share: number?): number
	return damage
		* (share or EconomyContract.DamagePointMultiplier)
		* (if cityCoreService:IsKaijuYoung() then EconomyContract.YoungKaijuPoints else 1)
		* (if RoundTwist.Is(RoundTwist.Boom) then 2 else 1)
end

-- Everything loud, for whoever is near enough to hear it.
local function noise(position: Vector3, reach: number)
	for _, listener in { factoryService, enemyService } do
		listener:Hear(position, reach)
	end
end

-- What a falling star rock breaks pays the kaiju nothing (TwistService).
local function isNobodys(): boolean
	return combatService ~= nil and combatService:IsNobodys()
end

local destructionService: any = nil
destructionService = DestructionService.new(
	destructionStateRemote,
	function(player, structure, state)
		if state ~= "Intact" and not destructionService:IsToppling() then
			noise(
				structure:GetPivot().Position,
				if state == "Collapsed"
					then Config.Perception.HearFall
					else Config.Perception.HearHit
			)
		end
		playtestService:RecordStructureState(player, state)
		if state == "Collapsed" then
			roundService:RecordStructureCollapsed(player)
			local energyVal = structure:GetAttribute(DestructibleContract.Attribute.EnergyValue)
			local pays = not destructionService:IsToppling() and not isNobodys()
			if pays and not destructionService:IsWaste() then
				economyService:AwardBioEnergy(
					if kaijuService then kaijuService:GetKaijuPlayer() else nil,
					if type(energyVal) == "number" and energyVal > 0
						then energyVal
						else EconomyContract.BioEnergyReward.StructureBaseFallback,
					"Food"
				)
			end
			local structureId = structure:GetAttribute(DestructibleContract.Attribute.StructureId)
			if turretService and type(structureId) == "string" then
				turretService:HandleStructureCollapsed(structureId)
			end
			if rampageService and not isNobodys() then
				rampageService:NoteStructure(structure, destructionService:IsToppling())
			end
			if powerService and not destructionService:IsToppling() then
				powerService:NoteCollapse(structure)
			end
		end
		if cityCoreService then
			cityCoreService:HandleStructureState(player, structure, state)
		end
	end
)

cityCoreService = CityCoreService.new(function(_cityId, killerPlayer)
	economyService:AwardBioEnergy(
		killerPlayer,
		EconomyContract.BioEnergyReward.CoreDestroyed,
		"Core"
	)
	if kaijuService then
		local feast = economyService:HasEvolution(KaijuGrowth.Core)
		kaijuService:HealKaiju(
			if feast then 0.35 else Config.Round.KaijuCoreKillHealFraction,
			if feast then 400 else 0
		)
	end
	roundService:RecordCoreDestroyed(killerPlayer)
end, function()
	roundService:PublishState()
end, function(_cityId, killerPlayer)
	economyService:AwardBioEnergy(
		killerPlayer,
		EconomyContract.BioEnergyReward.PowerStationDestroyed,
		"Food"
	)
	kaijuService:HealKaiju(Config.Round.KaijuPowerStationHealFraction, 0)
end)
cityCoreService:SetEconomyService(economyService)
economyService:SetUpkeepMultiplierProvider(function()
	return if cityCoreService:IsPerkActive(CityCoreContract.Perk.EconomyBoost) then 1.35 else 1.0
end)

-- The rest play on, so the computer takes over the city that was left.
-- They walked away of their own accord, if `asTheyAre`, and may be back.
local function handOver(defender: Player, asTheyAre: boolean?)
	local cityId = cityCoreService:HandleDefenderRemoved(defender)
	if cityId then
		local function isLeft(candidate: string): boolean
			return candidate == cityId
		end
		turretService:ActivateForAiDefence(isLeft, asTheyAre)
		factoryService:ActivateForAiDefence(isLeft)
	end
end

kaijuService = KaijuService.new(function(player)
	playtestService:MarkControlGranted(player)
end, function()
	return lobbyService:GetSpawnPart()
end, function()
	roundService:EndRoundEarly("Defenders", "Kaiju defeated!")
end, function()
	roundService:EndRoundEarly("Defenders", "The kaiju left the game.")
end, handOver)
kaijuService:SetReturnCityProvider(function(player)
	return cityCoreService:TakeReturnCity(player)
end)

-- Whoever is playing this round alone against the computer, and the word on how
-- the next one will differ.
local soloPlayer: Player? = nil
local soloNotice: string? = nil
local activeSince = 0

local function kaijuDamageMultiplier(): number
	local hide = if economyService:HasEvolution(KaijuGrowth.Hide) then 0.75 else 1.0
	if not cityCoreService:IsSoloAiCity() then
		return hide
	end
	local level = if soloPlayer then soloPlayer:GetAttribute(SoloTuning.Attribute) else 0
	return hide
		* Config.Round.SoloAiDamageScale
		* SoloTuning.CityDamage(level)
		* SoloTuning.Mobilised(os.clock() - activeSince)
end

-- A lone kaiju gets its breath back when nothing is hitting it.
task.spawn(function()
	local lastHealth, hurtAt = 0, 0
	while true do
		task.wait(1)
		local health = if kaijuService and cityCoreService:IsSoloAiCity()
			then kaijuService:GetKaijuHealth()
			else nil
		if not health then
			lastHealth, hurtAt = 0, os.clock()
			continue
		end
		if health < lastHealth - 0.5 then
			hurtAt = os.clock()
		end
		local rest = SoloTuning.Rest(os.clock() - hurtAt)
		if rest > 0 then
			kaijuService:HealKaiju(rest)
		end
		lastHealth = kaijuService:GetKaijuHealth() or 0
	end
end)

-- What a player does to the kaiju helps whoever it has in its fist.
local function freeWithDamage(player: Player?, damage: number)
	if grabService and player then
		grabService:NoteHurt(player, damage)
	end
end

-- The kaiju's young go for whatever hurt it: a vehicle, a gun with somebody in it,
-- or a commander on foot.
local function provokePack(player: Player?, vehicleId: string?)
	if not broodService then
		return
	end
	local gunId = if player then player:GetAttribute("ActiveTurretId") else nil
	for tag, wanted in
		{
			[VehicleContract.Tag] = { VehicleContract.Attribute.Id, vehicleId },
			[TurretContract.Tag] = { TurretContract.Attribute.Id, gunId },
		} :: { [string]: { any } }
	do
		if type(wanted[2]) == "string" and wanted[2] ~= "" then
			for _, model in CollectionService:GetTagged(tag) do
				if model:IsA("Model") and model:GetAttribute(wanted[1]) == wanted[2] then
					broodService:Provoke(model)
				end
			end
		end
	end
	if player and not vehicleId and VehicleContract.IsOnFoot(player) then
		broodService:Provoke(player.Character)
	end
end

local function rewardVehicleDestroyed(model: Model)
	if isNobodys() then
		return
	end
	rampageService:NoteVehicle(model)
	economyService:AwardBioEnergy(
		if kaijuService then kaijuService:GetKaijuPlayer() else nil,
		EconomyContract.BioEnergyReward.VehicleDestroyed,
		"Fight"
	)
end

enemyService = EnemyService.new(roundService)
local kaijuIntelService = KaijuIntelService.new(roundService)
factoryService = FactoryService.new(
	roundService,
	enemyService,
	vehicleControlRemote,
	turretFiredRemote,
	unitActionRemote,
	economyService,
	kaijuIntelService
)
factoryService:SetCoreProvider(function()
	cityCoreService:SyncCoreHealth()
	return cityCoreService:GetSnapshots()
end)
local function vehicleToughness(): number
	return if cityCoreService:IsPerkActive(CityCoreContract.Perk.AirSortieBoost)
		then CityCoreContract.ToughVehicles
		else 1
end
factoryService:SetToughnessProvider(vehicleToughness)
kaijuIntelService:SetLookoutProvider(function()
	return factoryService:GetLookouts()
end)
transportService =
	TransportService.new(mobilityControlRemote, roundService, enemyService, rewardVehicleDestroyed)
transportService:SetToughnessProvider(vehicleToughness)
transportService:SetRespawnMultiplierProvider(function()
	return if cityCoreService:IsPerkActive(CityCoreContract.Perk.AirSortieBoost) then 0.5 else 1.0
end)
-- Out of whatever gun or vehicle they are in, and out of the kaiju's fist before that.
local function releaseControls(player: Player)
	if grabService then
		grabService:ReleasePlayer(player)
	end
	if turretService then
		turretService:ReleasePlayerPilot(player)
	end
	if factoryService then
		factoryService:ReleasePlayer(player)
	end
	if transportService then
		transportService:ReleasePlayer(player)
	end
end
cityCoreService:SetDependencies(destructionService, roundService, releaseControls)
turretService = TurretService.new(turretFiredRemote, roundService, enemyService)
turretService:SetWatcherReport(function(alert, noticing)
	kaijuIntelService:ReportWatchers("Guns", alert, noticing)
end)
enemyService:SetWatcherReport(function(alert, noticing)
	kaijuIntelService:ReportWatchers("Robots", alert, noticing)
end)
local modularDestructionService: any = nil
local function towerNoise(towerId: string, reach: number)
	local place = modularDestructionService:PlaceOf(towerId)
	if place then
		noise(place, reach)
	end
end
modularDestructionService = ModularDestructionService.new(
	modularChunkRemote,
	function(towerId, killerPlayer)
		turretService:HandleStructureCollapsed(towerId)
		if modularDestructionService:IsToppling(towerId) then
			return
		end
		roundService:RecordStructureCollapsed(killerPlayer)
		towerNoise(towerId, Config.Perception.HearFall)
		if isNobodys() then
			return
		end
		economyService:AwardBioEnergy(
			kaijuService:GetKaijuPlayer(),
			EconomyContract.BioEnergyReward.StructureBaseFallback * 3,
			"Food"
		)
		rampageService:NotePiece()
	end,
	function(towerId, _killerPlayer)
		if modularDestructionService:IsToppling(towerId) then
			return
		end
		towerNoise(towerId, Config.Perception.HearHit)
		if isNobodys() then
			return
		end
		economyService:AwardBioEnergy(
			kaijuService:GetKaijuPlayer(),
			EconomyContract.BioEnergyReward.StructureBaseFallback,
			"Food"
		)
		rampageService:NotePiece()
	end,
	function(towerId)
		turretService:HandleStructureCollapsed(towerId)
	end
)
local moonService = MoonService.new(function(velocity)
	if aiKaijuService then
		aiKaijuService:Leap(velocity)
	end
end)
factoryService:SetCallbacks({
	getKaijuDamageMultiplier = kaijuDamageMultiplier,
	onKaijuDamaged = function(player, damage, vehicleId, pointShare)
		roundService:RecordKaijuDamage(player, damage)
		economyService:AwardPoints(player, damagePoints(damage, pointShare))
		-- Without a share, whoever it was is in there.
		if not pointShare then
			freeWithDamage(player, damage)
		end
		provokePack(nil, vehicleId)
		if aiKaijuService then
			aiKaijuService:RecordVehicleDamage(vehicleId, damage)
		end
	end,
	onKaijuSlowed = function(ship)
		kaijuService:Slow()
		if ship then
			moonService:Catch(ship)
		end
		if aiKaijuService then
			aiKaijuService:RecordSlowed()
		end
	end,
	onVehicleDestroyed = rewardVehicleDestroyed,
})
turretService:SetEconomyService(economyService)
turretService:SetCallbacks({
	onTurretCaptured = function(player, _turretId)
		economyService:AwardPoints(player, EconomyContract.CaptureRewardPoints)
	end,
	onTurretDestroyed = function(_turretId, model)
		noise(model:GetPivot().Position, Config.Perception.HearGun)
		-- One that goes down with a city that is falling by itself is nobody's doing.
		local base = model:GetAttribute(TurretContract.Attribute.SupportStructureId)
		if
			isNobodys()
			or destructionService:IsToppling()
			or (type(base) == "string" and modularDestructionService:IsToppling(base))
		then
			return
		end
		rampageService:NoteGun()
		economyService:AwardBioEnergy(
			kaijuService:GetKaijuPlayer(),
			EconomyContract.BioEnergyReward.TurretDestroyed,
			"Fight"
		)
	end,
	onMissilesSwatted = function(count)
		rampageService:NoteMissiles(count)
	end,
	onTurretDamagedKaiju = function(ownerUserId, damage, byHand)
		local owner = Players:GetPlayerByUserId(ownerUserId)
		if owner then
			economyService:AwardPoints(owner, damagePoints(damage))
			roundService:RecordKaijuDamage(owner, damage)
			-- A gun that fires by itself is not the doing of whoever built it.
			if byHand or not VehicleContract.IsOnFoot(owner) then
				freeWithDamage(owner, damage)
				provokePack(owner)
			end
		end
		if aiKaijuService then
			aiKaijuService:RecordOwnerDamage(
				ownerUserId,
				damage,
				if byHand then "Rocket" else "Turret"
			)
		end
	end,
	getKaijuDamageMultiplier = kaijuDamageMultiplier,
	getCadenceMultiplier = function()
		return if cityCoreService:IsPerkActive(CityCoreContract.Perk.TurretOvercharge)
			then 1.2
			else 1.0
	end,
})
local weakSpotService = WeakSpotService.new(weakSpotRemote, function(player, body, spotId)
	kaijuService:Stagger()
	if kaijuService:TryFloor(body, spotId == "chest") then
		roundService:RecordFeat(player, "Floored")
		combatService:ShowFall(body)
		if aiKaijuService then
			aiKaijuService:Floor(WeakSpotContract.FallSeconds)
		end
	end
	economyService:AwardPoints(player, WeakSpotContract.BreakPoints)
	if aiKaijuService then
		aiKaijuService:RecordWeakSpotBroken(player, body)
	end
end)
factoryService:SetWeakSpotService(weakSpotService)
turretService:SetWeakSpotService(weakSpotService)
turretService:SetKaijuYoungProvider(function()
	return cityCoreService:IsKaijuYoung()
end)
local turretPlacementService =
	TurretPlacementService.new(turretActionRemote, roundService, economyService, turretService)
modularDestructionService:SetClosedProvider(function()
	return cityCoreService:IsKaijuYoung()
end)
cityCoreService:SetCityFallsCallback(function(center, radius)
	modularDestructionService:ToppleNear(center, radius)
end)
local supplyDropService = SupplyDropService.new(roundService, economyService, function(cityId)
	return cityCoreService:IsCityStanding(cityId)
end, function(isRock)
	economyService:AwardBioEnergy(
		kaijuService:GetKaijuPlayer(),
		if isRock then RoundTwist.Rock.energy else SupplyContract.CrushBioEnergy,
		if isRock then "Food" else "Fight"
	)
	rampageService:NotePiece()
end)
combatService = CombatService.new(
	abilityRequestRemote,
	abilityResultRemote,
	abilityEffectRemote,
	destructionService,
	roundService,
	enemyService,
	turretService,
	function(attacker, amount)
		roundService:RecordKaijuDamage(attacker, amount)
		economyService:AwardPoints(attacker, damagePoints(amount))
		if aiKaijuService then
			aiKaijuService:RecordPlayerDamage(attacker, amount, "Blaster")
		end
		freeWithDamage(attacker, amount)
		provokePack(attacker)
	end,
	function(evolutionId)
		return economyService:HasEvolution(evolutionId)
	end,
	modularDestructionService,
	weakSpotService
)
local airstrikeService = AirstrikeService.new(
	roundService,
	enemyService,
	kaijuDamageMultiplier,
	function(player, amount)
		roundService:RecordKaijuDamage(player, amount)
		economyService:AwardPoints(player, damagePoints(amount))
		if aiKaijuService then
			aiKaijuService:RecordPlayerDamage(player, amount, "Airstrike")
		end
		freeWithDamage(player, amount)
	end,
	function(player)
		-- The computer's kaiju looks for whoever is pointing a laser at it.
		if aiKaijuService then
			local worth = AirstrikeRules.Volley.Bombers.kaijuDamage
			aiKaijuService:RecordPlayerDamage(player, worth, "Airstrike")
		end
		provokePack(player)
	end,
	function(velocity)
		local character = KaijuLocator.Character()
		if not character then
			return
		end
		local flight = LeapRules.ThrownFor(velocity, workspace.Gravity)
		kaijuService:Stagger(flight + LeapRules.DazedSeconds)
		-- A player's own device moves their kaiju, and every other shows it flailing.
		character:SetAttribute(LeapRules.ThrownAttribute, velocity)
		aiKaijuService:Throw(velocity, flight)
		combatService:ShowThrown(character, flight)
		task.delay(flight + 1, function()
			if character:GetAttribute(LeapRules.ThrownAttribute) == velocity then
				character:SetAttribute(LeapRules.ThrownAttribute, nil)
			end
		end)
	end
)
combatService:SetAirstrikeService(airstrikeService)
combatService:SetMoonService(moonService)
combatService:SetNoiseCallback(noise)
local floodService = FloodService.new(floodRemote, roundService, enemyService)
combatService:SetKaijuDamageMultiplierProvider(kaijuDamageMultiplier)

broodService =
	BroodService.new(roundService, enemyService, economyService, turretService, destructionService)
broodService:SetCoreProvider(function()
	return cityCoreService:GetObjectives()
end)
broodService:SetStrengthProvider(function()
	local commanders = 0
	local alone: Player? = nil
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) then
			commanders += 1
			alone = player
		end
	end
	local againstComputer = commanders == 1 and kaijuService:GetKaijuPlayer() == nil
	return BroodContract.Strength(
		commanders,
		economyService:GetEvolutionLevel(),
		if againstComputer and alone
			then SoloTuning.Clamp(alone:GetAttribute(SoloTuning.Attribute))
			else 0
	)
end)
combatService:SetBroodCallback(function(player)
	return broodService:Call(player)
end)
factoryService:SetMissileLauncher(function(order)
	return turretService:LaunchMissile(order)
end)

aiKaijuService = AiKaijuService.new(roundService, combatService, cityCoreService, function()
	roundService:EndRoundEarly("Defenders", "Kaiju defeated!")
end)
-- A wild place is worth going out of the way for, whichever side gets there.
local wildService = WildService.new(roundService, {
	onKaiju = function()
		local kaijuPlayer = kaijuService:GetKaijuPlayer()
		kaijuService:HealKaiju(WildRules.HealShare)
		-- Before the energy, which may evolve it: its young should not have to wait.
		broodService:Gift(kaijuPlayer)
		economyService:AwardBioEnergy(kaijuPlayer, WildRules.Energy, "Food")
		rampageService:NoteWild()
	end,
	onCommanders = function(holders)
		for _, player in Players:GetPlayers() do
			-- Whoever is not a commander is not paid (EconomyService).
			economyService:AwardPoints(
				player,
				if table.find(holders, player) then WildRules.HolderPoints else WildRules.TeamPoints
			)
		end
	end,
})
aiKaijuService:SetWildPlaceProvider(function()
	return wildService:GetAwake()
end)

rampageService = RampageService.new({
	roundService = roundService,
	economyService = economyService,
	kaijuService = kaijuService,
	cityCoreService = cityCoreService,
	wildService = wildService,
	broodService = broodService,
	combatService = combatService,
})
kaijuService:SetCommanderDownCallback(function(player, character, backFor)
	rampageService:NoteCommander(player, character, backFor)
end)
combatService:SetRampageService(rampageService)
grabService = GrabService.new(grabWriggleRemote, roundService, combatService, enemyService)
combatService:SetGrabService(grabService)
aiKaijuService:SetGrabService(grabService)
weakSpotService:SetStruckCallback(function(player, body, isSpot, hit)
	grabService:NoteStruck(player, body, isSpot, hit)
end)
enemyService:SetDefeatedCallback(function(model, attacker)
	rampageService:NoteRobot(model, attacker)
end)

powerService = PowerService.new({
	roundService = roundService,
	economyService = economyService,
	kaijuService = kaijuService,
	combatService = combatService,
})

local twistService = TwistService.new({
	roundService = roundService,
	economyService = economyService,
	kaijuService = kaijuService,
	combatService = combatService,
	cityCoreService = cityCoreService,
	supplyDropService = supplyDropService,
})

-- Everything an evolution changes that is not a number in somebody's sums.
local function evolve(evolutionId: string)
	if evolutionId == KaijuGrowth.Stride then
		kaijuService:SetKaijuSpeedMultiplier(1.22)
	end
	local character = KaijuLocator.Character()
	if character then
		-- Nobody goes through that in its fist.
		grabService:LetGo(character)
		KaijuRig.Grow(character, economyService:GetEvolutions())
		-- It roars as it grows.
		noise(character:GetPivot().Position, Config.Perception.HearRoar)
	end
	kaijuService:Shelter()
	cityCoreService:HandleKaijuGrown()
end

economyService:SetAiEvolutionCallback(function(evolutionId)
	evolve(evolutionId)
	local _, _, root = KaijuLocator.Ai()
	if root then
		combatService:AiRoar(root)
	end
end)

-- Where the round is, or the one before it was.
local currentMap = MapRoster.Default
local joinLate: (player: Player) -> boolean

-- Whether anybody is still playing, as opposed to watching.
local function hasParticipants(): boolean
	if kaijuService:GetKaijuPlayer() then
		return true
	end
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) then
			return true
		end
	end
	return false
end

-- A commander's round opens on the kaiju in its lair (OpeningShotController), which is a
-- long way from their city. Roblox only sends what is near a player unless it is asked.
local function sendLairAhead()
	local place = WorldPlan.KaijuSpawn(kaijuService:GetRoundKind().lair).Position
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) then
			task.spawn(function()
				pcall(function()
					player:RequestStreamAroundAsync(place, 5)
				end)
			end)
		end
	end
end

roundService:SetHooks({
	onPrepareRound = function(roundNumber)
		local votes = {}
		for _, player in PlayerReadiness.GetReady() do
			table.insert(votes, MapRoster.Get(player:GetAttribute(MapRoster.VoteAttribute)).id)
		end
		currentMap = MapRoster.Winner(votes, function(count)
			return math.random(count)
		end)
		MapRoster.SetInPlay(currentMap)
		local modes = {}
		for _, player in PlayerReadiness.GetReady() do
			table.insert(modes, GameMode.Get(player:GetAttribute(GameMode.VoteAttribute)).id)
		end
		GameMode.SetInPlay(GameMode.Winner(modes, function(count)
			return math.random(count)
		end))
		twistService:Draw(roundNumber, currentMap.id, PlayerReadiness.GetReady())
		kaijuService:SetMap(currentMap)
		moonService:SetMap(currentMap)
		turretPlacementService:ClearRuntimeTurrets()
		supplyDropService:Clear()
		airstrikeService:Clear()
		destructionService:ResetAll()
		modularDestructionService:ResetAll()
		local kaijuPlayer, defenders, _spectators, diceCandidates =
			kaijuService:AssignRolesForRound(Config.Round.SoloAiCityCount)
		economyService:ResetForRound(defenders, kaijuPlayer)
		local assignedCities = cityCoreService:ResetForRound(defenders, currentMap.id)
		kaijuService:SetActiveCityCount(cityCoreService:GetActiveCityCount())
		local isSoloAiCity = #defenders == 0
		local taking = #defenders + (if kaijuPlayer then 1 else 0)
		soloPlayer = if taking == 1 then kaijuPlayer or defenders[1] else nil
		soloNotice = nil
		kaijuService:SetHealthScale(
			if soloPlayer and not kaijuPlayer
				then SoloTuning.KaijuHealth(soloPlayer:GetAttribute(SoloTuning.Attribute))
				else 1
		)
		sendLairAhead()
		return kaijuPlayer, defenders, diceCandidates, assignedCities, isSoloAiCity
	end,
	onActiveStart = function(isSoloAiCity)
		-- Asked before characters load: a kaiju who leaves while they do has lost,
		-- and the computer does not step in.
		local isComputer = kaijuService:GetKaijuPlayer() == nil
		-- Which kaiju it is can change until now, and with it where it wakes.
		if Config.World.LivingIsland then
			worldService:PlaceKaijuSpawn(
				kaijuService:GetRoundKind().lair,
				cityCoreService:GetActiveCityIds()
			)
		end
		-- Again: it may be another kaiju by now, and what was sent is not kept for ever.
		sendLairAhead()
		kaijuService:SetRoundActive(true)
		activeSince = os.clock()
		local function isInPlay(cityId: string): boolean
			return cityCoreService:IsCityInPlay(cityId)
		end
		turretService:ManStationGuards(isInPlay)
		wildService:Begin(currentMap.id)
		if isComputer then
			local level = if soloPlayer then soloPlayer:GetAttribute(SoloTuning.Attribute) else nil
			aiKaijuService:Spawn(
				kaijuService:GetStartingKaijuHealth(),
				kaijuService:GetRoundKind(),
				if soloPlayer then SoloTuning.HeadStart(level) else 0,
				if soloPlayer then SoloTuning.RaidSeconds(level) else 0
			)
		end
		economyService:DealEvolutions(kaijuService:GetRoundKind().special)
		rampageService:Begin()
		powerService:Begin()
		twistService:Begin()
		if isSoloAiCity then
			turretService:ActivateForAiDefence(isInPlay)
			factoryService:ActivateForAiDefence(isInPlay)
		end
		-- Whoever has a part in this game is no longer waiting for one.
		for _, player in Players:GetPlayers() do
			if not PlayerRole.IsSpectator(player) then
				PlayerReadiness.SetQueued(player, false)
			end
		end
	end,
	onFeat = function(player)
		journeyService:Did(player)
	end,
	onDecided = function(winner)
		kaijuService:MarkDecided()
		journeyService:Finished({
			map = currentMap.name,
			mode = GameMode.InPlay().name,
			kaiju = kaijuService:GetRoundKind().name,
			kaijuWon = winner == "Kaiju",
			seconds = os.clock() - activeSince,
		})
		-- Nobody is waiting to come back, or for a new city, once it is over: the
		-- camera is wanted for the last moments and the prompts for the deck.
		for _, player in Players:GetPlayers() do
			player:SetAttribute(RespawnRules.Attribute, nil)
			player:SetAttribute(RespawnRules.CityAttribute, nil)
			player:SetAttribute("NeedsEvacuation", false)
		end
		local alone = soloPlayer
		if not alone or alone.Parent ~= Players or #Players:GetPlayers() ~= 1 then
			return
		end
		local wasKaiju = kaijuService:GetKaijuPlayer() == alone
		local won = (winner == "Kaiju") == wasKaiju
		local level = alone:GetAttribute(SoloTuning.Attribute)
		soloNotice = SoloTuning.Notice(level, won)
		alone:SetAttribute(SoloTuning.Attribute, SoloTuning.After(level, won))
	end,
	hasParticipants = hasParticipants,
	getNotice = function()
		return soloNotice
	end,
	onActiveEnd = function()
		-- First of all, while whoever is in the fist is still where they were.
		grabService:Clear()
		-- While the kaiju still has the body it raged in.
		rampageService:Clear()
		powerService:Clear()
		twistService:Clear()
		kaijuService:SetRoundActive(false)
		aiKaijuService:Despawn()
		-- Everybody is on the deck now, so nothing from the round stays behind.
		factoryService:ClearRound()
		turretService:ClearRound()
		enemyService:ClearRound()
		broodService:ClearRound()
		supplyDropService:Clear()
		airstrikeService:Clear()
		floodService:Clear()
		moonService:Clear()
		wildService:Clear()
	end,
	getCoreSnapshots = function()
		cityCoreService:SyncCoreHealth()
		return cityCoreService:GetSnapshots()
	end,
	areAllCoresDestroyed = function()
		return cityCoreService:AreAllCoresDestroyed()
	end,
	getKaijuHealth = function()
		return kaijuService:GetKaijuHealth()
	end,
	getKaijuKind = function()
		return kaijuService:GetRoundKind().id
	end,
	getMapId = function()
		return currentMap.id
	end,
	areMapsReady = function()
		for _, player in PlayerReadiness.GetReady() do
			if
				not MapRoster.IsReady(MapRoster.Get(player:GetAttribute(MapRoster.VoteAttribute)))
			then
				return false
			end
		end
		return true
	end,
})

-- Somebody who arrives in the middle of a round need not sit it out: as a commander
-- they drop into a city, and take over from the computer.
function joinLate(player: Player, asked: string?): boolean
	local elapsed, left = roundService:GetActiveSeconds()
	if
		left < Config.Round.LateJoinSeconds
		-- The last of them has just gone: this one is over, and they get a new one.
		or not hasParticipants()
		or not kaijuService:CanJoinRound(player)
	then
		return false
	end
	local cityId = cityCoreService:AddDefender(player, asked)
	if not cityId then
		return false
	end
	-- The result no longer says anything about how somebody does alone.
	soloPlayer = nil
	spectateService:Stop(player)
	PlayerReadiness.SetQueued(player, false)
	economyService:AddDefender(player, elapsed)
	kaijuService:JoinRound(player)
	roundService:RecordLateDefender(player, cityId)
	return true
end

-- Back to the lobby in the middle of a battle, without having to leave the game.
local function leave(player: Player)
	if roundService:GetPhase() ~= "Active" then
		return
	end
	releaseControls(player)
	local role = kaijuService:LeaveRound(player)
	if not role then
		return
	end
	PlayerReadiness.SetQueued(player, false)
	if role == PlayerRole.Kaiju then
		roundService:EndRoundEarly("Defenders", "The kaiju gave up!")
		return
	end
	handOver(player, true)
	player:SetAttribute("AssignedCityId", "")
	player:SetAttribute("NeedsEvacuation", false)
	roundService:RecordDefenderLeft(player)
end

-- What somebody asked for in the lobby. Every part of it is checked here: the map has
-- to be one that is open and the kaiju has to live on it.
local function play(player: Player, choice: { [any]: any })
	local map = MapRoster.FindOpen(choice.map)
	if not map or not PlayerRole.IsSpectator(player) and roundService:GetPhase() == "Active" then
		return
	end
	local wouldDefend = choice.side == "Commander"
	if not wouldDefend and choice.side ~= "Kaiju" then
		return
	end
	if roundService:IsDrawn() and LobbyContract.IsQueued(player) then
		return
	end
	player:SetAttribute(MapRoster.VoteAttribute, map.id)
	player:SetAttribute(GameMode.VoteAttribute, GameMode.Get(choice.mode).id)
	if wouldDefend then
		local city = if type(choice.city) == "string"
			then CityCoreContract.GetDefinition(choice.city)
			else nil
		-- The game under way may be on the other map. A wish is for the next one.
		player:SetAttribute(
			LobbyContract.Attribute.City,
			if city and city.map == map.id then city.cityId else nil
		)
	else
		if type(choice.kaiju) ~= "string" or not table.find(map.kaiju, choice.kaiju) then
			return
		end
		kaijuService:SetKaijuChoice(player, choice.kaiju)
		player:SetAttribute(LobbyContract.Attribute.City, nil)
	end
	kaijuService:SetKaijuOptOut(player, wouldDefend)
	PlayerReadiness.SetChoosing(player, false)
	PlayerReadiness.SetQueued(player, true)
	if wouldDefend and roundService:GetPhase() == "Active" then
		joinLate(player, if type(choice.city) == "string" then choice.city else nil)
	end
end

local settingsConnection = playerSettingsRemote.OnServerEvent:Connect(function(player, payload)
	if type(payload) ~= "table" then
		return
	end
	if payload.settled == true then
		PlayerReadiness.MarkSettled(player)
		return
	end
	-- "I have finished" may never be dropped: a lost one would hold the others up.
	if type(payload.reading) == "boolean" then
		if not payload.reading or remoteRateLimiter:Allow(player, "reading", 0.2) then
			PlayerReadiness.SetReading(player, payload.reading)
		end
		return
	end
	if type(payload.choosing) == "boolean" then
		if not payload.choosing or remoteRateLimiter:Allow(player, "choosing", 0.2) then
			PlayerReadiness.SetChoosing(player, payload.choosing)
		end
		return
	end
	if payload.leave == true then
		if remoteRateLimiter:Allow(player, "leave", 0.5) then
			leave(player)
		end
		return
	end
	if not remoteRateLimiter:Allow(player, "playerSettings", 0.25) then
		return
	end
	if type(payload.play) == "table" then
		play(player, payload.play)
	elseif payload.sitOut == true and not roundService:IsDrawn() then
		PlayerReadiness.SetQueued(player, false)
	end
	if MathValidation.IsFiniteNumber(payload.sfxVolume) then
		player:SetAttribute("SfxVolume", math.clamp(payload.sfxVolume, 0, 1))
	end
end)

local watchConnection = watchRemote.OnServerEvent:Connect(function(player, step)
	-- Nil, or anything but a step, stops watching. That is never held back.
	if step ~= 1 and step ~= -1 then
		spectateService:Stop(player)
	elseif remoteRateLimiter:Allow(player, "watch", 0.15) then
		spectateService:Watch(player, step)
	end
end)

local evolutionConnection = evolutionSelectRemote.OnServerEvent:Connect(function(player, payload)
	if
		type(payload) ~= "table"
		or type(payload.evolutionId) ~= "string"
		or #payload.evolutionId > 64
		or not remoteRateLimiter:Allow(player, "evolutionSelect", 0.25)
	then
		return
	end
	if economyService:UnlockEvolution(player, payload.evolutionId) then
		roundService:RecordFeat(player, "Evolutions")
		evolve(payload.evolutionId)
	end
end)

local cityActionConnection = cityActionRemote.OnServerEvent:Connect(function(player, payload)
	if
		type(payload) ~= "table"
		or type(payload.action) ~= "string"
		or not remoteRateLimiter:Allow(player, "cityAction", 0.25)
	then
		return
	end
	if type(payload.cityId) ~= "string" or #payload.cityId > 64 then
		return
	end
	if payload.action == "evacuate" then
		cityCoreService:TryEvacuatePlayer(player, payload.cityId)
	elseif payload.action == "returnTo" then
		cityCoreService:PickReturnCity(player, payload.cityId)
	elseif payload.action == "repairCore" then
		cityCoreService:TryEmergencyRepair(player, payload.cityId)
	end
end)

local rateCleanupConnection = Players.PlayerRemoving:Connect(function(player)
	remoteRateLimiter:ClearPlayer(player)
	PlayerReadiness.Forget(player)
end)

playtestService:Start()
journeyService:Start()
worldService:Start()
if not Config.World.LivingIsland then
	for _, map in MapRoster.Order do
		MapRoster.SetReady(map.id)
	end
end
atmosphereService:Start()
lobbyService:Start()
destructionService:Start()
economyService:Start()
modularDestructionService:Start()
cityCoreService:Start()
kaijuService:Start()
enemyService:Start()
broodService:Start()
kaijuIntelService:Start()
factoryService:Start()
transportService:Start()
turretService:Start()
turretPlacementService:Start()
supplyDropService:Start()
airstrikeService:Start()
floodService:Start()
moonService:Start()
wildService:Start()
rampageService:Start()
powerService:Start()
twistService:Start()
combatService:Start()
grabService:Start()
aiKaijuService:Start()
task.spawn(function()
	for index, kind in KaijuRoster.Order do
		lobbyService:SetStatue(
			index,
			aiKaijuService:CreateStatue(kind.id, Config.Lobby.StatueScale)
		)
	end
	HatchlingBody.PublishAll()
end)
roundService:Start()
spectateService:Start()
task.spawn(function()
	-- Whoever asked to be a commander too late for the draw, or before a place came
	-- free, drops in as soon as they can.
	while true do
		task.wait(1)
		if roundService:GetPhase() == "Active" then
			for _, player in PlayerReadiness.GetReady() do
				if
					PlayerRole.IsSpectator(player)
					and LobbyContract.SideOf(player) == "Commander"
					and joinLate(player)
				then
					break
				end
			end
		end
	end
end)
local stopFallGuard = FallGuard.Start()
HipSway.Start()

-- StudioTestService is unavailable to live experience servers. Keep the test
-- module completely outside the production bootstrap dependency graph so a
-- Studio-only API can never prevent the city or player character from loading.
if RunService:IsStudio() then
	local MultiplayerDestructionRegression = require(script.Tests.MultiplayerDestructionRegression)
	MultiplayerDestructionRegression.TryStart(roundService, remotes, function(kaiju, energy)
		economyService:AwardBioEnergy(kaiju, energy, "Food")
	end)
end

game:BindToClose(function()
	settingsConnection:Disconnect()
	watchConnection:Disconnect()
	spectateService:Destroy()
	evolutionConnection:Disconnect()
	cityActionConnection:Disconnect()
	rateCleanupConnection:Disconnect()
	remoteRateLimiter:ClearAll()
	stopFallGuard()
	rampageService:Stop()
	powerService:Stop()
	twistService:Stop()
	aiKaijuService:Stop()
	grabService:Stop()
	combatService:Stop()
	supplyDropService:Stop()
	airstrikeService:Stop()
	floodService:Stop()
	moonService:Stop()
	wildService:Stop()
	turretPlacementService:Stop()
	turretService:Stop()
	transportService:Stop()
	factoryService:Stop()
	kaijuIntelService:Stop()
	broodService:Stop()
	enemyService:Stop()
	cityCoreService:Stop()
	modularDestructionService:Stop()
	economyService:Stop()
	destructionService:Stop()
	kaijuService:Stop()
	roundService:Stop()
	lobbyService:Stop()
	atmosphereService:Stop()
	journeyService:Stop()
	playtestService:Stop()
end)

print("[Kaiju Citybreakers] Kaiju Feel Lab server started")
