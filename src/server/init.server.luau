--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Keep characters unloaded until KaijuService can place them explicitly on
-- the Command Overlook or active role spawn.
Players.CharacterAutoLoads = false

local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local AirbaseContract = require(ReplicatedStorage.Shared.AirbaseContract)
local AirbaseService = require(script.Services.AirbaseService)
local AirstrikeService = require(script.Services.AirstrikeService)
local AiKaijuService = require(script.Services.AiKaijuService)
local AtmosphereService = require(script.Services.AtmosphereService)
local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local BroodService = require(script.Services.BroodService)
local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local CityRuin = require(ReplicatedStorage.Shared.CityRuin)
local CityCoreService = require(script.Services.CityCoreService)
local CityHelpService = require(script.Services.CityHelpService)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local ComebackRules = require(ReplicatedStorage.Shared.ComebackRules)
local ClimbService = require(script.Services.ClimbService)
local CombatService = require(script.Services.CombatService)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local DestructionService = require(script.Services.DestructionService)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local EconomyService = require(script.Services.EconomyService)
local EnemyService = require(script.Services.EnemyService)
local FlightRules = require(ReplicatedStorage.Shared.FlightRules)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local MineRules = require(ReplicatedStorage.Shared.MineRules)
local RamRules = require(ReplicatedStorage.Shared.RamRules)
local FlightService = require(script.Services.FlightService)
local MineService = require(script.Services.MineService)
local RamService = require(script.Services.RamService)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local FloodService = require(script.Services.FloodService)
local MoonCoverService = require(script.Services.MoonCoverService)
local MoonService = require(script.Services.MoonService)
local NestContract = require(ReplicatedStorage.Shared.NestContract)
local NestService = require(script.Services.NestService)
local FactoryService = require(script.Services.FactoryService)
local KaijuIntelService = require(script.Services.KaijuIntelService)
local KaijuRig = require(script.World.KaijuRig)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local GrabService = require(script.Services.GrabService)
local JetService = require(script.Services.JetService)
local BadgeKeeper = require(script.Services.BadgeKeeper)
local JourneyService = require(script.Services.JourneyService)
local HipSway = require(ReplicatedStorage.Shared.HipSway)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local FallGuard = require(script.World.FallGuard)
local HatchlingBody = require(script.World.HatchlingBody)
local KaijuRestService = require(script.Services.KaijuRestService)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local KaijuService = require(script.Services.KaijuService)
local FillRules = require(ReplicatedStorage.Shared.FillRules)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local LastStandService = require(script.Services.LastStandService)
local LeapRules = require(ReplicatedStorage.Shared.LeapRules)
local Launch = require(script.World.Launch)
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
local RetreatRules = require(ReplicatedStorage.Shared.RetreatRules)
local PowerService = require(script.Services.PowerService)
local RampageService = require(script.Services.RampageService)
local RateLimiter = require(ReplicatedStorage.Shared.RateLimiter)
local RoarService = require(script.Services.RoarService)
local RoundService = require(script.Services.RoundService)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local SoloTuning = require(ReplicatedStorage.Shared.SoloTuning)
local TeamTuning = require(ReplicatedStorage.Shared.TeamTuning)
local SpectateService = require(script.Services.SpectateService)
local SupplyContract = require(ReplicatedStorage.Shared.SupplyContract)
local SupplyDropService = require(script.Services.SupplyDropService)
local TimberService = require(script.Services.TimberService)
local TransportService = require(script.Services.TransportService)
local TurretPlacementService = require(script.Services.TurretPlacementService)
local TauntService = require(script.Services.TauntService)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TwistService = require(script.Services.TwistService)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local TurretService = require(script.Services.TurretService)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VoteService = require(script.Services.VoteService)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)
local WeakSpotService = require(script.Services.WeakSpotService)
local WildRules = require(ReplicatedStorage.Shared.WildRules)
local WildService = require(script.Services.WildService)
local HelperService = require(script.Services.HelperService)
local RaidService = require(script.Services.RaidService)
local TreasureRules = require(ReplicatedStorage.Shared.TreasureRules)
local TreasureService = require(script.Services.TreasureService)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)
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
local climbRemote = getOrCreateRemoteEvent(ClimbRules.RemoteName)
local mineRemote = getOrCreateRemoteEvent(MineRules.RemoteName)
local ramRemote = getOrCreateRemoteEvent(RamRules.RemoteName)
local flightRemote = getOrCreateRemoteEvent(FlightRules.RemoteName)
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
-- Roblox gives no badges in Studio, so what somebody would have been given is written on them.
local badgeKeeper = BadgeKeeper.new(function(player)
	roundService:Recognise(player)
end, if RunService:IsStudio() then require(script.Tests.StudioBadges) else nil)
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
local climbService: any = nil
local rampageService: any = nil
local powerService: any = nil
local roarService: any = nil
local airbaseService: any = nil
local jetService: any = nil
local remoteRateLimiter = RateLimiter.new()

-- The computer's kaiju has run from a city, and is there for the taking.
local function isOnTheRun(): boolean
	local model = KaijuLocator.Ai()
	return model ~= nil and RetreatRules.IsPrey(model:GetAttribute(RetreatRules.Attribute))
end

-- What hurting the kaiju pays.
local function damagePoints(damage: number, share: number?): number
	return damage
		* (share or EconomyContract.DamagePointMultiplier)
		* (if cityCoreService:IsKaijuYoung() or isOnTheRun()
			then EconomyContract.YoungKaijuPoints
			else 1)
		* RoundTwist.HitTimes()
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
			if pays and roarService then
				roarService:NoteBeaten()
			end
			local structureId = structure:GetAttribute(DestructibleContract.Attribute.StructureId)
			if pays and type(structureId) == "string" and WorldPlan.IsHangar(structureId) then
				economyService:AwardBioEnergy(
					if kaijuService then kaijuService:GetKaijuPlayer() else nil,
					EconomyContract.BioEnergyReward.HangarDestroyed,
					"Food"
				)
			end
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
			if feast then KaijuGrowth.CoreHealth else 0
		)
	end
	roundService:RecordCoreDestroyed(killerPlayer)
	roarService:NoteBeaten()
end, function()
	roundService:PublishState()
end, function(_cityId, killerPlayer)
	economyService:AwardBioEnergy(
		killerPlayer,
		EconomyContract.BioEnergyReward.PowerStationDestroyed,
		"Food"
	)
	kaijuService:HealKaiju(Config.Round.KaijuPowerStationHealFraction, 0)
end, function()
	if not isNobodys() then
		rampageService:NoteFeat("Cracked")
	end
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
	roundService:EndRoundEarly("Defenders", "The kaiju left the game.", true)
end, handOver)
kaijuService:SetReturnCityProvider(function(player)
	return cityCoreService:TakeReturnCity(player)
end)

-- Whoever is playing this round alone against the computer, and the word on how
-- the next one will differ.
local soloPlayer: Player? = nil
local soloNotice: string? = nil
-- Two or more commanders against the computer's kaiju (TeamTuning), or nobody.
local team: { Player } = {}
local teamLevel = TeamTuning.First

-- Whoever keeps losing to the others starts stronger (ComebackRules). Returns what the health
-- of the kaiju is multiplied by.
local function giveComebacks(kaijuPlayer: Player?, defenders: { Player }): number
	for _, player in Players:GetPlayers() do
		player:SetAttribute(ComebackRules.Attribute, nil)
	end
	if not kaijuPlayer or #defenders == 0 then
		return 1
	end
	local function levelOf(player: Player): number
		local level = ComebackRules.Level(roundService:LostInARow(player))
		player:SetAttribute(ComebackRules.Attribute, if level > 0 then level else nil)
		return level
	end
	for _, defender in defenders do
		economyService:AddHeadStart(defender, ComebackRules.Points(levelOf(defender), #defenders))
	end
	return ComebackRules.KaijuHealth(levelOf(kaijuPlayer))
end
local activeSince = 0

local function kaijuDamageMultiplier(): number
	local hide = (if economyService:HasEvolution(KaijuGrowth.Hide) then 0.75 else 1)
		* (
			if TreasureRules.Has(KaijuLocator.Character(), "StoneSkin")
				then TreasureRules.StoneSkinShare
				else 1
		)
	if not cityCoreService:IsSoloAiCity() then
		return hide
	end
	local level = if soloPlayer then soloPlayer:GetAttribute(SoloTuning.Attribute) else 0
	return hide
		* Config.Round.SoloAiDamageScale
		* SoloTuning.CityDamage(level)
		* SoloTuning.Mobilised(os.clock() - activeSince)
end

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
	-- One that was driven into it on purpose is no doing of the kaiju's.
	if isNobodys() or model:GetAttribute(RamRules.Attribute.Wreck) == true then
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
	if climbService then
		climbService:ReleasePlayer(player)
	end
	if turretService then
		turretService:ReleasePlayerPilot(player)
	end
	if factoryService then
		factoryService:ReleasePlayer(player)
	end
	if jetService then
		jetService:ReleasePlayer(player)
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
		roarService:NoteBeaten()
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
			if jetService:IsFlying(player) then
				badgeKeeper:Earn(player, "Pilot")
			end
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
	onTurretDestroyed = function(_turretId, model, fellByItself)
		noise(model:GetPivot().Position, Config.Perception.HearGun)
		-- One that goes down with a city that is falling by itself is nobody's doing.
		local base = model:GetAttribute(TurretContract.Attribute.SupportStructureId)
		if
			fellByItself
			or isNobodys()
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
	onTurretDamagedKaiju = function(ownerUserId, damage, byHand, isAimed)
		local owner = Players:GetPlayerByUserId(ownerUserId)
		if owner then
			-- A gun that fires by itself is not the doing of whoever built it.
			local isDoing = byHand == true or isAimed == true
			economyService:AwardPoints(
				owner,
				damagePoints(damage, if isDoing then nil else EconomyContract.GunPointShare)
			)
			roundService:RecordKaijuDamage(owner, damage)
			if isDoing then
				freeWithDamage(owner, damage)
				provokePack(owner)
			end
			if isAimed and jetService:IsFlying(owner) then
				badgeKeeper:Earn(owner, "Pilot")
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
-- Takes its feet from under it, if it is on them and has not just been down.
local function floorKaiju(body: Model, backwards: boolean): boolean
	if not kaijuService:TryFloor(body, backwards) then
		return false
	end
	combatService:ShowFall(body)
	if aiKaijuService then
		aiKaijuService:Floor(WeakSpotContract.FallSeconds)
	end
	task.delay(WeakSpotContract.FallSeconds + 0.1, function()
		combatService:GetUp(body)
	end)
	return true
end
local weakSpotService = WeakSpotService.new(weakSpotRemote, function(player, body, spotId)
	if floorKaiju(body, spotId == "chest") then
		roundService:RecordFeat(player, "Floored")
	elseif kaijuService:TryStop(WeakSpotContract.StaggerSeconds) then
		kaijuService:Stagger()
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
turretService:SetAlarmProvider(function(cityId)
	return factoryService:IsAlarmed(cityId)
end)
local turretPlacementService =
	TurretPlacementService.new(turretActionRemote, roundService, economyService, turretService)
modularDestructionService:SetClosedProvider(function()
	return cityCoreService:IsKaijuYoung()
end)
cityCoreService:SetCityFallsCallback(function(center, radius)
	modularDestructionService:ToppleNear(center, radius)
end, function(cityId, from)
	turretService:FallWithCity(cityId, from, CityRuin.FallDelay, CityRuin.FallSeconds)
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
	function(velocity, isHard)
		local character = KaijuLocator.Character()
		if not character then
			return
		end
		local flight = LeapRules.ThrownFor(velocity, workspace.Gravity)
		if isHard then
			local dazed = flight + LeapRules.DazedSeconds
			if not kaijuService:TryStop(dazed) then
				return
			end
			kaijuService:Stagger(dazed)
			-- Whatever it comes down on is flat, and it is fed for that.
			task.delay(flight + 0.05, function()
				if KaijuLocator.Character() == character then
					combatService:CrashLand(character)
				end
			end)
		elseif not kaijuService:CanBePushed(character) then
			return
		end
		-- A player's own device moves their kaiju, and every other shows it flailing.
		character:SetAttribute(LeapRules.ThrownAttribute, velocity)
		aiKaijuService:Throw(velocity, flight, isHard)
		combatService:ShowThrown(character, flight)
		task.delay(flight + 1, function()
			if character:GetAttribute(LeapRules.ThrownAttribute) == velocity then
				character:SetAttribute(LeapRules.ThrownAttribute, nil)
			end
		end)
	end,
	function(position)
		combatService:PushAway(position, "Torpedo", true)
	end,
	function(feat)
		rampageService:NoteFeat(feat)
	end,
	function(from)
		aiKaijuService:SwatAt(from)
	end
)
combatService:SetAirstrikeService(airstrikeService)
combatService:SetMoonService(moonService)
combatService:SetNoiseCallback(noise)
local moonCoverService = MoonCoverService.new()
local floodService = FloodService.new(floodRemote, roundService, enemyService)
airbaseService = AirbaseService.new({
	roundService = roundService,
	enemyService = enemyService,
	turretService = turretService,
	cityCoreService = cityCoreService,
	floodService = floodService,
	onDestroyed = rewardVehicleDestroyed,
	onTaken = function(player)
		economyService:AwardPoints(player, AirbaseContract.RewardPoints)
		journeyService:Went(player, "AirbaseTaken", MapRoster.InPlay().id)
	end,
})
jetService = JetService.new(vehicleControlRemote, {
	roundService = roundService,
	enemyService = enemyService,
	turretService = turretService,
	factoryService = factoryService,
	economyService = economyService,
	airbaseService = airbaseService,
	floodService = floodService,
	onDestroyed = rewardVehicleDestroyed,
	onFlown = function(pilot, seconds)
		journeyService:Went(pilot, "PlaneFlown", MapRoster.InPlay().id, seconds)
	end,
})
combatService:SetKaijuDamageMultiplierProvider(kaijuDamageMultiplier)

broodService =
	BroodService.new(roundService, enemyService, economyService, turretService, destructionService)
broodService:SetCoreProvider(function()
	return cityCoreService:GetObjectives()
end)
local function youngStrength(): (number, number)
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
end
broodService:SetStrengthProvider(youngStrength)
local nestService = NestService.new({
	roundService = roundService,
	enemyService = enemyService,
	economyService = economyService,
	turretService = turretService,
	airbaseService = airbaseService,
	getStrength = youngStrength,
	onWoken = function()
		local kaiju = kaijuService:GetKaijuPlayer()
		economyService:AwardBioEnergy(kaiju, NestContract.Energy, "Food")
		journeyService:Went(kaiju, "NestWoken", MapRoster.InPlay().id)
		badgeKeeper:Earn(kaiju, "Nest")
	end,
	onBroken = function(attacker)
		journeyService:Went(attacker, "NestBroken", MapRoster.InPlay().id)
	end,
})
combatService:SetSprintCallback(function(player, wants)
	kaijuService:SetSprint(player, wants)
end)
combatService:SetBroodCallback(function(player)
	return broodService:Call(player)
end)
combatService:SetBroodOrderCallback(function(player, order)
	broodService:SetOrder(player, order)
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
-- Something to shoot at while the computer's kaiju is still a long way off.
local raidService = RaidService.new(roundService, {
	isComputers = function()
		return kaijuService:GetKaijuPlayer() == nil
	end,
	send = function(places, player, isGreeting)
		return broodService:Raid(places, player, isGreeting)
	end,
})
-- When one city is left, everything there is comes out to meet the kaiju.
local lastStandService = LastStandService.new({
	roundService = roundService,
	cityCoreService = cityCoreService,
	turretService = turretService,
	factoryService = factoryService,
	combatService = combatService,
	getKaijuPlayer = function()
		return kaijuService:GetKaijuPlayer()
	end,
	healKaiju = function(share)
		kaijuService:HealKaiju(share, 0)
	end,
})
-- What the cities do by themselves: against a person's kaiju, and against a lone one.
local cityHelpService = CityHelpService.new({
	roundService = roundService,
	cityCoreService = cityCoreService,
	turretService = turretService,
	factoryService = factoryService,
	isKaijuPlayed = function()
		return kaijuService:GetKaijuPlayer() ~= nil
	end,
	getSoloLevel = function()
		return if soloPlayer then soloPlayer:GetAttribute(SoloTuning.Attribute) else nil
	end,
})
supplyDropService:SetParts({
	has = function()
		return cityHelpService:HasParts()
	end,
	open = function(player)
		return cityHelpService:OpenCrate(player)
	end,
})
-- And these are worth going to first, because there is only one of each.
local helperService = HelperService.new(roundService, {
	getPack = function()
		return broodService:GetTargets()
	end,
	hurtPack = function(id, amount, owner)
		broodService:Damage(id, amount, owner)
	end,
	hurtKaiju = function(owner, amount)
		combatService:HelperShot(owner, amount)
	end,
})
local treasureService = TreasureService.new(roundService, {
	onKaiju = function(place)
		-- It stands and glows for a moment, and cannot do a thing about being shot at.
		kaijuService:Shelter()
		local power = TreasureRules.PrizesOf(place.id).power
		local kaiju = KaijuLocator.Character()
		if power and kaiju then
			kaiju:SetAttribute(TreasureRules.PowerAttribute, power)
		else
			broodService:GiveAlpha(kaijuService:GetKaijuPlayer())
		end
		badgeKeeper:Earn(kaijuService:GetKaijuPlayer(), "Treasure")
	end,
	onCommander = function(place, player)
		badgeKeeper:Earn(player, "Treasure")
		local prizes = TreasureRules.PrizesOf(place.id)
		if prizes.weapon then
			player:SetAttribute(WeaponContract.OwnedPrefix .. prizes.weapon, true)
			player:SetAttribute(WeaponContract.EquippedAttribute, prizes.weapon)
		elseif prizes.helper then
			helperService:Give(player, prizes.helper)
		end
	end,
})
combatService:SetKaijuSlowedCallback(function()
	kaijuService:Slow()
	aiKaijuService:RecordSlowed()
end)
aiKaijuService:SetErrandProvider(function()
	local errands = {}
	local place, awakeFor = wildService:GetAwake()
	if place then
		table.insert(errands, { id = place.id, center = place.center, seconds = awakeFor })
	end
	local kaiju = KaijuLocator.Character()
	if not kaiju then
		return errands
	end
	local from = kaiju:GetPivot().Position
	local treasure = if place then nil else treasureService:ForComputer(from)
	if treasure then
		table.insert(errands, { id = treasure.id, center = treasure.center, seconds = math.huge })
	end
	-- What flies out of a nest is no first lesson for a city's guns.
	local nest = if KaijuGrowth.Level(kaiju) > 0 then nestService:Nearest(from) else nil
	if nest then
		table.insert(errands, { id = nest.id, center = nest.center, seconds = math.huge })
	end
	return errands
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
	if roarService:NoteCommander(character) then
		aiKaijuService:Gloat()
	end
end)
combatService:SetRampageService(rampageService)
roarService = RoarService.new({
	roundService = roundService,
	kaijuService = kaijuService,
	combatService = combatService,
	rampageService = rampageService,
	factoryService = factoryService,
	enemyService = enemyService,
	broodService = broodService,
})
combatService:SetRoarService(roarService)
local tauntService = TauntService.new(roundService, economyService, aiKaijuService)
combatService:SetTauntService(tauntService)
grabService = GrabService.new(grabWriggleRemote, roundService, combatService, enemyService)
combatService:SetGrabService(grabService)
aiKaijuService:SetGrabService(grabService)
local function staggerKaiju(seconds: number)
	if kaijuService:TryStop(seconds) then
		kaijuService:Stagger(seconds)
		aiKaijuService:Stagger(seconds)
	end
end
climbService = ClimbService.new(climbRemote, roundService, combatService, {
	getKaijuDamageMultiplier = kaijuDamageMultiplier,
	stagger = staggerKaiju,
	onBomb = function(player, damage)
		roundService:RecordKaijuDamage(player, damage)
		economyService:AwardPoints(player, ClimbRules.BombPoints)
		badgeKeeper:Earn(player, "Climber")
		freeWithDamage(player, damage)
		provokePack(player)
		aiKaijuService:RecordPlayerDamage(player, damage, "Blaster")
	end,
	onShaken = function()
		rampageService:NoteFeat("Shaken")
	end,
})
local flightService = FlightService.new(flightRemote, climbService)
local mineService = MineService.new(mineRemote, {
	trySpend = function(player, cost)
		return economyService:TrySpend(player, cost)
	end,
	getKaijuDamageMultiplier = kaijuDamageMultiplier,
	onHurt = function(owner, damage, points)
		if owner then
			roundService:RecordKaijuDamage(owner, damage)
			economyService:AwardPoints(owner, points)
			freeWithDamage(owner, damage)
		end
	end,
	stagger = staggerKaiju,
	getPack = function()
		return broodService:GetTargets()
	end,
	loseYoung = function(id)
		broodService:Damage(id, 1e6)
	end,
})
turretPlacementService:SetMineService(mineService)
combatService:SetGroundCallback(function(reaches)
	mineService:Sweep(reaches)
end)
aiKaijuService:SetSteering(function(body, way, seconds)
	local root = body.root
	local feet = root.Position - Vector3.new(0, root.Size.Y / 2 + body.humanoid.HipHeight, 0)
	return mineService:Steer(feet, way, KaijuForm.Of(body.model).scale, seconds)
end)
local ramService = RamService.new(ramRemote, roundService, {
	wreck = function(id)
		enemyService:Damage(id, 1e6)
	end,
	getKaijuDamageMultiplier = kaijuDamageMultiplier,
	stagger = staggerKaiju,
	onRam = function(player, damage, points)
		roundService:RecordKaijuDamage(player, damage)
		roundService:RecordFeat(player, "Rams")
		economyService:AwardPoints(player, points)
		freeWithDamage(player, damage)
		provokePack(player)
		-- As far as the computer's kaiju can tell, it came out of the sky.
		aiKaijuService:RecordPlayerDamage(player, damage, "Airstrike")
	end,
	answer = function(at)
		aiKaijuService:SwatAt(at)
	end,
})
combatService:SetShakeCallback(function(kaiju)
	climbService:Shake(kaiju)
end)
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

local timberService = TimberService.new({
	roundService = roundService,
	kaijuService = kaijuService,
	combatService = combatService,
	broodService = broodService,
	powerService = powerService,
})
cityCoreService:SetQuietly(function(run)
	powerService:Quietly(run)
end)
destructionService:SetFeller(function(structure, player)
	return timberService:Fell(structure, player)
end)

local twistService = TwistService.new({
	roundService = roundService,
	economyService = economyService,
	kaijuService = kaijuService,
	combatService = combatService,
	cityCoreService = cityCoreService,
	supplyDropService = supplyDropService,
})
-- MEGA FLING pays by the metre.
roundService:SetFlightCallback(function(player, metres)
	economyService:AwardPoints(player, RoundTwist.FlightPay(metres))
end)

-- Everything an evolution changes that is not a number in somebody's sums.
local function evolve(evolutionId: string)
	if evolutionId == KaijuGrowth.Stride then
		kaijuService:SetKaijuSpeedMultiplier(1.22)
	end
	local character = KaijuLocator.Character()
	if character then
		-- Nobody goes through that in its fist, and nothing else does.
		combatService:DropCarried(character)
		climbService:LetGrow(EconomyContract.EvolveShelterSeconds)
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
local currentVote: VoteService.Outcome? = nil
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

-- A round opens on the kaiju in its lair (OpeningShotController), which is a long way from
-- the cities, and from the lobby its own player comes from. Roblox only sends what is near
-- a player unless it is asked.
local function sendLairAhead(at: Vector3?)
	local place = at or WorldPlan.KaijuSpawn(kaijuService:GetRoundKind().lair).Position
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) or PlayerRole.IsKaiju(player) then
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
		local vote = VoteService.Count()
		currentVote = vote
		currentMap = MapRoster.Get(vote.map.id)
		MapRoster.SetInPlay(currentMap)
		GameMode.SetInPlay(GameMode.Get(vote.mode.id))
		twistService:Draw(roundNumber, currentMap.id, PlayerReadiness.GetReady())
		kaijuService:SetMap(currentMap)
		moonService:SetMap(currentMap)
		moonCoverService:Reset()
		turretPlacementService:ClearRuntimeTurrets()
		mineService:Clear()
		supplyDropService:Clear()
		airstrikeService:Clear()
		destructionService:ResetAll()
		modularDestructionService:ResetAll()
		local kaijuPlayer, defenders, _spectators, diceCandidates =
			kaijuService:AssignRolesForRound(Config.Round.SoloAiCityCount)
		economyService:ResetForRound(defenders, kaijuPlayer)
		local help = cityHelpService:For(#defenders, kaijuPlayer ~= nil)
		local assignedCities = cityCoreService:ResetForRound(
			defenders,
			currentMap.id,
			if help then help.Armour else nil,
			vote.fill.id
		)
		kaijuService:SetActiveCityCount(
			FillRules.HealthCities(#defenders, cityCoreService:GetActiveCityCount())
		)
		local isSoloAiCity = #defenders == 0
		local taking = #defenders + (if kaijuPlayer then 1 else 0)
		soloPlayer = if taking == 1 then kaijuPlayer or defenders[1] else nil
		soloNotice = nil
		team = if #defenders > 1 and not kaijuPlayer then table.clone(defenders) else {}
		local levels = {} :: { any }
		for _, player in team do
			-- Somebody new has none yet, and counts as that.
			table.insert(levels, TeamTuning.Clamp(player:GetAttribute(TeamTuning.Attribute)))
		end
		teamLevel = TeamTuning.LevelOf(levels)
		kaijuService:SetHealthScale(
			(
				if soloPlayer and not kaijuPlayer
					then SoloTuning.KaijuHealth(soloPlayer:GetAttribute(SoloTuning.Attribute))
					elseif #team > 1 then TeamTuning.KaijuHealth(#team, teamLevel)
						* (if GameMode.IsRuin() then CityRuin.TeamKaijuHealth else 1)
					elseif
						help and not (GameMode.IsRuin() and #defenders == 1)
					then help.KaijuHealth
					else 1
			)
				* RoundTwist.KaijuHealth()
				* giveComebacks(kaijuPlayer, defenders)
		)
		sendLairAhead()
		return kaijuPlayer, defenders, diceCandidates, assignedCities, isSoloAiCity
	end,
	-- What the draw changed about the world itself. The next one sets up all the rest anew.
	onAbandoned = function()
		twistService:Clear()
		moonService:Clear()
	end,
	onActiveStart = function()
		-- Asked before characters load: a kaiju who leaves while they do has lost,
		-- and the computer does not step in.
		local kaijuPlayer = kaijuService:GetKaijuPlayer()
		local isComputer = kaijuPlayer == nil
		local wakesAt: Vector3? = nil
		-- Which kaiju it is can change until now, and with it where it wakes.
		if Config.World.LivingIsland then
			wakesAt = worldService:PlaceKaijuSpawn(
				kaijuService:GetRoundKind().lair,
				cityCoreService:GetActiveCityIds(),
				kaijuPlayer ~= nil
			)
		end
		-- Again: it may be another kaiju by now, and what was sent is not kept for ever.
		sendLairAhead(wakesAt)
		activeSince = os.clock()
		kaijuService:SetRoundActive(true)
		local function isInPlay(cityId: string): boolean
			return cityCoreService:IsCityInPlay(cityId)
		end
		turretService:ManStationGuards(isInPlay)
		wildService:Begin(currentMap.id)
		nestService:Begin(currentMap.id)
		treasureService:Begin(currentMap.id)
		-- It may be the same body as in the last round.
		local body = KaijuLocator.Character()
		if body then
			body:SetAttribute(TreasureRules.PowerAttribute, nil)
		end
		if isComputer then
			local level = if soloPlayer then soloPlayer:GetAttribute(SoloTuning.Attribute) else nil
			aiKaijuService:Spawn(
				kaijuService:GetStartingKaijuHealth(),
				kaijuService:GetRoundKind(),
				if soloPlayer then SoloTuning.HeadStart(level) else 0,
				if soloPlayer then SoloTuning.RaidSeconds(level) else 0,
				soloPlayer ~= nil and SoloTuning.IsGentle(level)
			)
		end
		economyService:DealEvolutions(kaijuService:GetRoundKind().leaps == true)
		rampageService:Begin()
		powerService:Begin()
		roarService:Clear()
		tauntService:Clear()
		twistService:Begin()
		-- Every city without a commander of its own is the computer's.
		local function isComputers(cityId: string): boolean
			return cityCoreService:IsCityInPlay(cityId) and not cityCoreService:HasCommander(cityId)
		end
		turretService:ActivateForAiDefence(isComputers)
		factoryService:ActivateForAiDefence(isComputers)
		local mined = {} :: { string }
		for _, cityId in cityCoreService:GetActiveCityIds() do
			if isComputers(cityId) then
				table.insert(mined, cityId)
			end
		end
		mineService:LayFor(mined)
		cityHelpService:OpenFactories()
		lastStandService:Begin()
		if currentVote then
			VoteService.Settle(currentVote)
		end
		-- Whoever has a part in this game is no longer waiting for one, and is asked again
		-- for the next.
		for _, player in Players:GetPlayers() do
			if not PlayerRole.IsSpectator(player) then
				PlayerReadiness.SetQueued(player, false)
				VoteService.Clear(player)
			end
		end
	end,
	onFeat = function(player)
		journeyService:Did(player)
	end,
	onDecided = function(winner)
		kaijuService:MarkDecided()
		lastStandService:Clear()
		-- They would go off all through the last moments.
		mineService:Clear()
		-- Only a kaiju that has won stands there with a heart held high.
		combatService:ClearHands(winner == "Kaiju")
		-- Whoever could still save themselves is not knocked out by the round being over.
		Launch.CancelAll()
		-- Without a winner it was over before it had begun (RunRules.Forfeit).
		if winner ~= "None" then
			journeyService:Finished({
				map = currentMap.name,
				mode = GameMode.InPlay().name,
				kaiju = kaijuService:GetRoundKind().name,
				kaijuWon = winner == "Kaiju",
				seconds = os.clock() - activeSince,
			})
			badgeKeeper:Finished(winner == "Kaiju", currentMap.id)
		end
		-- Nobody is waiting to come back, or for a new city, once it is over: the
		-- camera is wanted for the last moments and the prompts for the deck.
		for _, player in Players:GetPlayers() do
			player:SetAttribute(RespawnRules.Attribute, nil)
			player:SetAttribute(RespawnRules.CityAttribute, nil)
			player:SetAttribute("NeedsEvacuation", false)
		end
		if winner ~= "None" and #team > 1 and kaijuService:GetKaijuPlayer() == nil then
			local won = winner ~= "Kaiju"
			local after = TeamTuning.After(teamLevel, won)
			if won and after ~= teamLevel then
				soloNotice = SoloTuning.Harder
			end
			for _, player in team do
				if player.Parent == Players then
					player:SetAttribute(TeamTuning.Attribute, after)
				end
			end
		end
		local alone = soloPlayer
		if
			winner == "None"
			or not alone
			or alone.Parent ~= Players
			or #Players:GetPlayers() ~= 1
		then
			return
		end
		local wasKaiju = kaijuService:GetKaijuPlayer() == alone
		local won = (winner == "Kaiju") == wasKaiju
		local level = alone:GetAttribute(SoloTuning.Attribute)
		soloNotice = SoloTuning.Notice(level, won, wasKaiju)
		alone:SetAttribute(SoloTuning.Attribute, SoloTuning.After(level, won, wasKaiju))
	end,
	hasParticipants = hasParticipants,
	getNotice = function()
		return soloNotice
	end,
	onActiveEnd = function()
		-- First of all, while whoever is in the fist is still where they were.
		grabService:Clear()
		combatService:ClearHands()
		climbService:Clear()
		Launch.CancelAll()
		tauntService:Clear()
		-- While the kaiju still has the body it raged in.
		rampageService:Clear()
		powerService:Clear()
		timberService:Clear()
		twistService:Clear()
		ramService:Clear()
		mineService:Clear()
		kaijuService:SetRoundActive(false)
		aiKaijuService:Despawn()
		lastStandService:Clear()
		-- Everybody is on the deck now, so nothing from the round stays behind.
		factoryService:ClearRound()
		turretService:ClearRound()
		enemyService:ClearRound()
		broodService:ClearRound()
		supplyDropService:Clear()
		airstrikeService:Clear()
		jetService:ClearRound()
		airbaseService:ClearRound()
		nestService:ClearRound()
		floodService:Clear()
		moonService:Clear()
		wildService:Clear()
		treasureService:Clear()
		helperService:ClearRound()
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
			local map = MapRoster.FindOpen(player:GetAttribute(MapRoster.VoteAttribute))
			if map and not MapRoster.IsReady(map) then
				return false
			end
		end
		return MapRoster.IsReady(MapRoster.Usual())
	end,
	getVote = function()
		return currentVote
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
	VoteService.Clear(player)
	economyService:AddDefender(player, elapsed)
	kaijuService:JoinRound(player)
	twistService:Welcome(player)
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
		roundService:EndRoundEarly("Defenders", "The kaiju gave up!", true)
		return
	end
	handOver(player, true)
	mineService:ReleasePlayer(player)
	player:SetAttribute("AssignedCityId", "")
	player:SetAttribute("NeedsEvacuation", false)
	roundService:RecordDefenderLeft(player)
end

-- What somebody asked for in the lobby. Every part of it is checked here. Without a map or
-- a mode they have no vote on it (PLAY AGAIN, or no answer to that yet), and go where the
-- others do.
local function play(player: Player, choice: { [any]: any })
	if not PlayerRole.IsSpectator(player) and roundService:GetPhase() == "Active" then
		return
	end
	local wouldDefend = choice.side == "Commander"
	if not wouldDefend and choice.side ~= "Kaiju" then
		return
	end
	if roundService:IsDrawn() and LobbyContract.IsQueued(player) then
		return
	end
	VoteService.SetMap(player, choice.map)
	VoteService.SetMode(player, choice.mode)
	VoteService.SetFill(player, choice.fill)
	if wouldDefend then
		local city = if type(choice.city) == "string"
			then CityCoreContract.GetDefinition(choice.city)
			else nil
		-- It counts for whichever map that city is on.
		player:SetAttribute(LobbyContract.Attribute.City, if city then city.cityId else nil)
	else
		-- One of another map turns into that map's own (MapRoster.KaijuOn).
		if type(choice.kaiju) == "string" then
			kaijuService:SetKaijuChoice(player, choice.kaiju)
		end
		player:SetAttribute(LobbyContract.Attribute.City, nil)
	end
	kaijuService:SetKaijuOptOut(player, wouldDefend)
	kaijuService:SetSwap(player, choice.swap == true)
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
			if not payload.choosing and not LobbyContract.IsQueued(player) then
				-- They have walked away from it.
				VoteService.Clear(player)
			end
		end
		return
	end
	-- Each on its own count, so that none of them is lost to another a moment before.
	if type(payload.vote) == "table" then
		if
			PlayerRole.IsSpectator(player)
			and not roundService:IsDrawn()
			and remoteRateLimiter:Allow(player, "vote", 0.1)
		then
			if payload.vote.map ~= nil then
				VoteService.SetMap(player, payload.vote.map)
			end
			if payload.vote.mode ~= nil then
				VoteService.SetMode(player, payload.vote.mode)
			end
			if payload.vote.fill ~= nil then
				VoteService.SetFill(player, payload.vote.fill)
			end
		end
		return
	end
	if payload.done == true then
		if roundService:GetPhase() == "Results" then
			PlayerReadiness.SetDone(player)
		end
		return
	end
	if type(payload.play) == "table" then
		if remoteRateLimiter:Allow(player, "play", 0.2) then
			play(player, payload.play)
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
	if payload.knowsGame == true and not roundService:IsDrawn() then
		roundService:ClaimPlayed(player)
	end
	if payload.sitOut == true and not roundService:IsDrawn() then
		kaijuService:SetSwap(player, false)
		PlayerReadiness.SetQueued(player, false)
		VoteService.Clear(player)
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
		if economyService:GetEvolutionLevel() >= #EconomyContract.EvolutionThresholds then
			badgeKeeper:Earn(player, "Grown")
		end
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
	VoteService.Forget(player)
end)

playtestService:Start()
journeyService:Start()
badgeKeeper:Start()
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
local kaijuRestService = KaijuRestService.new(kaijuService)
kaijuRestService:Start()
enemyService:Start()
broodService:Start()
kaijuIntelService:Start()
factoryService:Start()
transportService:Start()
turretService:Start()
turretPlacementService:Start()
supplyDropService:Start()
airstrikeService:Start()
airbaseService:Start()
nestService:Start()
jetService:Start()
floodService:Start()
moonService:Start()
moonCoverService:Start()
wildService:Start()
treasureService:Start()
helperService:Start()
raidService:Start()
cityHelpService:Start()
lastStandService:Start()
rampageService:Start()
roarService:Start()
tauntService:Start()
powerService:Start()
twistService:Start()
combatService:Start()
grabService:Start()
climbService:Start()
flightService:Start()
ramService:Start()
mineService:Start()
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
	require(script.Tests.RunTest).Start(roundService, twistService)
	local MultiplayerDestructionRegression = require(script.Tests.MultiplayerDestructionRegression)
	MultiplayerDestructionRegression.TryStart(roundService, remotes, function(kaiju, energy)
		economyService:AwardBioEnergy(kaiju, energy, "Food")
	end, kaijuRestService)
	require(script.Tests.StudioTry).Start({
		cityCoreService = cityCoreService,
		kaijuService = kaijuService,
		economyService = economyService,
		destructionService = destructionService,
	})
	require(script.Tests.StudioTries).Start({
		-- The kaiju falls over, as if its chest had just been broken.
		StudioFloor = function()
			local body = KaijuLocator.Character()
			if body then
				floorKaiju(body, true)
			end
		end,
		-- Whatever they are driving hits the kaiju, wherever the two of them are.
		StudioRam = function(player)
			ramService:Try(player)
		end,
		-- They have played on another day, as far as their badges say.
		StudioReturns = function(player)
			roundService:Recognise(player)
		end,
		-- A mine 70 studs ahead of them, whichever side they are on.
		StudioMine = function(player)
			mineService:Try(player)
		end,
	})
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
	roarService:Stop()
	tauntService:Stop()
	powerService:Stop()
	twistService:Stop()
	aiKaijuService:Stop()
	grabService:Stop()
	flightService:Stop()
	ramService:Stop()
	mineService:Stop()
	climbService:Stop()
	combatService:Stop()
	supplyDropService:Stop()
	airstrikeService:Stop()
	jetService:Stop()
	nestService:Stop()
	airbaseService:Stop()
	floodService:Stop()
	moonService:Stop()
	moonCoverService:Stop()
	wildService:Stop()
	treasureService:Stop()
	helperService:Stop()
	cityHelpService:Stop()
	raidService:Stop()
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
	badgeKeeper:Stop()
	journeyService:Stop()
	playtestService:Stop()
end)

print("[Kaiju Citybreakers] Kaiju Feel Lab server started")
