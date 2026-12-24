--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Keep characters unloaded until KaijuService can place them explicitly on
-- the Command Overlook or active role spawn.
Players.CharacterAutoLoads = false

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
local FactoryService = require(script.Services.FactoryService)
local KaijuIntelService = require(script.Services.KaijuIntelService)
local KaijuRig = require(script.World.KaijuRig)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local FallGuard = require(script.World.FallGuard)
local HatchlingBody = require(script.World.HatchlingBody)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local KaijuService = require(script.Services.KaijuService)
local LivingWorldService = require(script.Services.LivingWorldService)
local LobbyService = require(script.Services.LobbyService)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local ModularDestructionService = require(script.Services.ModularDestructionService)
local PlayerReadiness = require(script.Services.PlayerReadiness)
local PlaytestService = require(script.Services.PlaytestService)
local PrototypeWorldService = require(script.Services.PrototypeWorldService)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)
local RateLimiter = require(ReplicatedStorage.Shared.RateLimiter)
local RoundService = require(script.Services.RoundService)
local SoloTuning = require(ReplicatedStorage.Shared.SoloTuning)
local SupplyContract = require(ReplicatedStorage.Shared.SupplyContract)
local SupplyDropService = require(script.Services.SupplyDropService)
local TransportService = require(script.Services.TransportService)
local TurretPlacementService = require(script.Services.TurretPlacementService)
local TurretService = require(script.Services.TurretService)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)
local WeakSpotService = require(script.Services.WeakSpotService)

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
local weakSpotRemote = getOrCreateRemoteEvent(WeakSpotContract.RemoteName)

local playtestService = PlaytestService.new()
local worldService: any = if Config.World.LivingIsland
	then LivingWorldService.new()
	else PrototypeWorldService.new()
local atmosphereService = AtmosphereService.new()
-- Set below, once there is a round to choose a side for.
local chooseSide: (player: Player, kaijuId: string?) -> boolean = function()
	return true
end
local lobbyService = LobbyService.new(function(player, pad)
	return chooseSide(player, pad.kaijuId)
end)
local roundService = RoundService.new(roundStateRemote)
local economyService = EconomyService.new(roundService)

local cityCoreService: any = nil
local kaijuService: any = nil
local turretService: any = nil
local factoryService: any = nil
local transportService: any = nil
local aiKaijuService: any = nil
local remoteRateLimiter = RateLimiter.new()

local destructionService = DestructionService.new(
	destructionStateRemote,
	function(player, structure, state)
		playtestService:RecordStructureState(player, state)
		if state == "Collapsed" then
			roundService:RecordStructureCollapsed(player)
			local energyVal = structure:GetAttribute(DestructibleContract.Attribute.EnergyValue)
			economyService:AwardBioEnergy(
				if kaijuService then kaijuService:GetKaijuPlayer() else nil,
				if type(energyVal) == "number" and energyVal > 0
					then energyVal
					else EconomyContract.BioEnergyReward.StructureBaseFallback
			)
			local structureId = structure:GetAttribute(DestructibleContract.Attribute.StructureId)
			if turretService and type(structureId) == "string" then
				turretService:HandleStructureCollapsed(structureId)
			end
		end
		if cityCoreService then
			cityCoreService:HandleStructureState(player, structure, state)
		end
	end
)

cityCoreService = CityCoreService.new(function(_cityId, killerPlayer)
	economyService:AwardBioEnergy(killerPlayer, EconomyContract.BioEnergyReward.CoreDestroyed)
	if kaijuService then
		local feast = economyService:HasEvolution("jug_core_feast")
		kaijuService:HealKaiju(
			if feast then 0.35 else Config.Round.KaijuCoreKillHealFraction,
			if feast then 400 else 0
		)
	end
	roundService:RecordCoreDestroyed(killerPlayer)
end, function()
	roundService:PublishState()
end)
cityCoreService:SetEconomyService(economyService)
economyService:SetUpkeepMultiplierProvider(function()
	return if cityCoreService:IsPerkActive(CityCoreContract.Perk.EconomyBoost) then 1.35 else 1.0
end)

kaijuService = KaijuService.new(function(player)
	playtestService:MarkControlGranted(player)
end, function()
	return lobbyService:GetSpawnPart()
end, function()
	roundService:EndRoundEarly("Defenders", "Kaiju defeated!")
end, function()
	roundService:EndRoundEarly("Defenders", "The kaiju left the game.")
end, function(defender)
	-- The rest play on, so the computer takes over the city that was left.
	local cityId = cityCoreService:HandleDefenderRemoved(defender)
	if cityId then
		local function isLeft(candidate: string): boolean
			return candidate == cityId
		end
		turretService:ActivateForAiDefence(isLeft)
		factoryService:ActivateForAiDefence(isLeft)
	end
end)

-- Whoever is playing this round alone against the computer, and the word on how
-- the next one will differ.
local soloPlayer: Player? = nil
local soloNotice: string? = nil
local activeSince = 0

local function kaijuDamageMultiplier(): number
	local hide = if economyService:HasEvolution("jug_mineral_hide") then 0.75 else 1.0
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

local function rewardVehicleDestroyed()
	economyService:AwardBioEnergy(
		if kaijuService then kaijuService:GetKaijuPlayer() else nil,
		EconomyContract.BioEnergyReward.VehicleDestroyed
	)
end

local enemyService = EnemyService.new(roundService)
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
kaijuIntelService:SetLookoutProvider(function()
	return factoryService:GetLookouts()
end)
transportService =
	TransportService.new(mobilityControlRemote, roundService, enemyService, rewardVehicleDestroyed)
transportService:SetRespawnMultiplierProvider(function()
	return if cityCoreService:IsPerkActive(CityCoreContract.Perk.AirSortieBoost) then 0.5 else 1.0
end)
cityCoreService:SetDependencies(destructionService, roundService, function(player)
	if turretService then
		turretService:ReleasePlayerPilot(player)
	end
	if factoryService then
		factoryService:ReleasePlayer(player)
	end
	if transportService then
		transportService:ReleasePlayer(player)
	end
end)
turretService = TurretService.new(turretFiredRemote, roundService, enemyService)
local modularDestructionService = ModularDestructionService.new(
	modularChunkRemote,
	function(towerId, _killerPlayer)
		turretService:HandleStructureCollapsed(towerId)
		economyService:AwardBioEnergy(
			kaijuService:GetKaijuPlayer(),
			EconomyContract.BioEnergyReward.StructureBaseFallback * 3
		)
	end,
	function(_towerId, _killerPlayer)
		economyService:AwardBioEnergy(
			kaijuService:GetKaijuPlayer(),
			EconomyContract.BioEnergyReward.StructureBaseFallback
		)
	end,
	function(towerId)
		turretService:HandleStructureCollapsed(towerId)
	end
)
factoryService:SetCallbacks({
	getKaijuDamageMultiplier = kaijuDamageMultiplier,
	onKaijuDamaged = function(player, damage, vehicleId, pointShare)
		roundService:RecordKaijuDamage(player, damage)
		economyService:AwardPoints(
			player,
			damage * (pointShare or EconomyContract.DamagePointMultiplier)
		)
		if aiKaijuService then
			aiKaijuService:RecordVehicleDamage(vehicleId, damage)
		end
	end,
	onKaijuSlowed = function()
		kaijuService:Slow()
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
	onTurretDestroyed = function(_turretId, _model)
		economyService:AwardBioEnergy(
			kaijuService:GetKaijuPlayer(),
			EconomyContract.BioEnergyReward.TurretDestroyed
		)
	end,
	onTurretDamagedKaiju = function(ownerUserId, damage)
		local owner = Players:GetPlayerByUserId(ownerUserId)
		if owner then
			economyService:AwardPoints(owner, damage * EconomyContract.DamagePointMultiplier)
			roundService:RecordKaijuDamage(owner, damage)
		end
		if aiKaijuService then
			aiKaijuService:RecordOwnerDamage(ownerUserId, damage, "Turret")
		end
	end,
	getKaijuDamageMultiplier = kaijuDamageMultiplier,
	getCadenceMultiplier = function()
		return if cityCoreService:IsPerkActive(CityCoreContract.Perk.TurretOvercharge)
			then 1.2
			else 1.0
	end,
})
local weakSpotService = WeakSpotService.new(weakSpotRemote, function(player, body)
	kaijuService:Stagger()
	economyService:AwardPoints(player, WeakSpotContract.BreakPoints)
	if aiKaijuService then
		aiKaijuService:RecordWeakSpotBroken(player, body)
	end
end)
factoryService:SetWeakSpotService(weakSpotService)
turretService:SetWeakSpotService(weakSpotService)
local turretPlacementService =
	TurretPlacementService.new(turretActionRemote, roundService, economyService, turretService)
local supplyDropService = SupplyDropService.new(roundService, economyService, function(cityId)
	return cityCoreService:IsCityStanding(cityId)
end, function()
	economyService:AwardBioEnergy(kaijuService:GetKaijuPlayer(), SupplyContract.CrushBioEnergy)
end)
local combatService = CombatService.new(
	abilityRequestRemote,
	abilityResultRemote,
	abilityEffectRemote,
	destructionService,
	roundService,
	enemyService,
	turretService,
	function(attacker, amount)
		roundService:RecordKaijuDamage(attacker, amount)
		economyService:AwardPoints(attacker, amount * EconomyContract.DamagePointMultiplier)
		if aiKaijuService then
			aiKaijuService:RecordPlayerDamage(attacker, amount, "Blaster")
		end
	end,
	function(evolutionId)
		return economyService:HasEvolution(evolutionId)
	end,
	modularDestructionService,
	weakSpotService
)

local broodService =
	BroodService.new(roundService, enemyService, economyService, turretService, destructionService)
broodService:SetCoreProvider(function()
	return cityCoreService:GetStandingCores()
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
-- Everything an evolution changes that is not a number in somebody's sums.
local function evolve(evolutionId: string)
	if evolutionId == "mob_stride" then
		kaijuService:SetKaijuSpeedMultiplier(1.22)
	end
	local character = KaijuLocator.Character()
	if character then
		KaijuRig.Grow(character, economyService:GetEvolutions())
	end
end

economyService:SetAiEvolutionCallback(function(evolutionId)
	evolve(evolutionId)
	local _, _, root = KaijuLocator.Ai()
	if root then
		combatService:AiRoar(root)
	end
end)

roundService:SetHooks({
	onPrepareRound = function(_roundNumber)
		turretPlacementService:ClearRuntimeTurrets()
		supplyDropService:Clear()
		destructionService:ResetAll()
		modularDestructionService:ResetAll()
		local kaijuPlayer, defenders, _spectators, diceCandidates =
			kaijuService:AssignRolesForRound(Config.Round.SoloAiCityCount)
		economyService:ResetForRound(defenders, kaijuPlayer)
		local assignedCities = cityCoreService:ResetForRound(defenders)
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
		kaijuService:SetRoundActive(true)
		activeSince = os.clock()
		if isComputer then
			aiKaijuService:Spawn(
				kaijuService:GetStartingKaijuHealth(),
				kaijuService:GetRoundKind(),
				if soloPlayer
					then SoloTuning.HeadStart(soloPlayer:GetAttribute(SoloTuning.Attribute))
					else 0
			)
		end
		if isSoloAiCity then
			local function isInPlay(cityId: string): boolean
				return cityCoreService:IsCityInPlay(cityId)
			end
			turretService:ActivateForAiDefence(isInPlay)
			factoryService:ActivateForAiDefence(isInPlay)
		end
	end,
	onDecided = function(winner)
		-- Nobody is waiting to come back, or for a new city, once it is over: the
		-- camera is wanted for the last moments and the prompts for the deck.
		for _, player in Players:GetPlayers() do
			player:SetAttribute(RespawnRules.Attribute, nil)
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
	hasParticipants = function()
		if kaijuService:GetKaijuPlayer() then
			return true
		end
		for _, player in Players:GetPlayers() do
			if PlayerRole.IsHuman(player) then
				return true
			end
		end
		return false
	end,
	getNotice = function()
		return soloNotice
	end,
	onActiveEnd = function()
		kaijuService:SetRoundActive(false)
		aiKaijuService:Despawn()
		-- Everybody is on the deck now, so nothing from the round stays behind.
		factoryService:ClearRound()
		turretService:ClearRound()
		enemyService:ClearRound()
		broodService:ClearRound()
		supplyDropService:Clear()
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
	onSnapshotPublished = function(snapshot)
		lobbyService:UpdateBoard(snapshot)
	end,
})

-- Somebody who arrives in the middle of a round need not sit it out: the
-- commanders' pad drops them into a city, and they take over from the computer.
local function joinLate(player: Player)
	local elapsed, left = roundService:GetActiveSeconds()
	if left < Config.Round.LateJoinSeconds or not kaijuService:CanJoinRound(player) then
		return
	end
	local cityId = cityCoreService:AddDefender(player)
	if not cityId then
		return
	end
	-- The result no longer says anything about how somebody does alone.
	soloPlayer = nil
	economyService:AddDefender(player, elapsed)
	kaijuService:JoinRound(player)
	roundService:RecordLateDefender(player, cityId)
end

-- No kaiju means they would rather defend. False means it is too soon to say: they
-- walked onto the pad before their title card had gone.
function chooseSide(player: Player, kaijuId: string?): boolean
	if kaijuId and kaijuService:SetKaijuChoice(player, kaijuId) then
		roundService:PublishState()
	end
	local optOut = kaijuId == nil
	if roundService:GetPhase() == "Active" then
		-- Joining now says nothing about next time, so they stay in the draw.
		if optOut then
			if not PlayerReadiness.IsReady(player) then
				return false
			end
			joinLate(player)
			return true
		end
	end
	if (player:GetAttribute("KaijuOptOut") == true) ~= optOut then
		kaijuService:SetKaijuOptOut(player, optOut)
		roundService:RedrawRoles()
	end
	return true
end

local settingsConnection = playerSettingsRemote.OnServerEvent:Connect(function(player, payload)
	if type(payload) == "table" and payload.settled == true then
		PlayerReadiness.MarkSettled(player)
		return
	end
	-- Neither may be dropped: a lost "I have finished reading" would hold the round.
	if type(payload) == "table" and type(payload.reading) == "boolean" then
		roundService:SetReading(player, payload.reading)
		return
	end
	if type(payload) ~= "table" or not remoteRateLimiter:Allow(player, "playerSettings", 0.25) then
		return
	end
	if payload.startNow == true then
		roundService:StartNow()
		return
	end
	if type(payload.kaijuChoice) == "string" and #payload.kaijuChoice <= 32 then
		if kaijuService:SetKaijuChoice(player, payload.kaijuChoice) then
			roundService:PublishState()
		end
	end
	if type(payload.kaijuOptOut) == "boolean" then
		if (player:GetAttribute("KaijuOptOut") == true) ~= payload.kaijuOptOut then
			kaijuService:SetKaijuOptOut(player, payload.kaijuOptOut)
			roundService:RedrawRoles()
		end
	end
	if MathValidation.IsFiniteNumber(payload.sfxVolume) then
		player:SetAttribute("SfxVolume", math.clamp(payload.sfxVolume, 0, 1))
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
	elseif payload.action == "repairCore" then
		cityCoreService:TryEmergencyRepair(player, payload.cityId)
	end
end)

local rateCleanupConnection = Players.PlayerRemoving:Connect(function(player)
	remoteRateLimiter:ClearPlayer(player)
	PlayerReadiness.Forget(player)
end)

playtestService:Start()
worldService:Start()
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
combatService:Start()
aiKaijuService:Start()
task.spawn(function()
	for index, kind in KaijuRoster.Order do
		lobbyService:SetStatue(
			index,
			aiKaijuService:CreateStatue(kind.id, Config.Lobby.StatueScale)
		)
	end
	HatchlingBody.PublishAll(function(kaijuId)
		return aiKaijuService:CreateStatue(kaijuId, 1)
	end)
end)
roundService:Start()
local stopFallGuard = FallGuard.Start()

-- StudioTestService is unavailable to live experience servers. Keep the test
-- module completely outside the production bootstrap dependency graph so a
-- Studio-only API can never prevent the city or player character from loading.
if RunService:IsStudio() then
	local MultiplayerDestructionRegression = require(script.Tests.MultiplayerDestructionRegression)
	MultiplayerDestructionRegression.TryStart(roundService, remotes)
end

game:BindToClose(function()
	settingsConnection:Disconnect()
	evolutionConnection:Disconnect()
	cityActionConnection:Disconnect()
	rateCleanupConnection:Disconnect()
	remoteRateLimiter:ClearAll()
	stopFallGuard()
	aiKaijuService:Stop()
	combatService:Stop()
	supplyDropService:Stop()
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
	playtestService:Stop()
end)

print("[Kaiju Citybreakers] Kaiju Feel Lab server started")
