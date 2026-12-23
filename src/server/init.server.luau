--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

-- Keep characters unloaded until KaijuService can place them explicitly on
-- the Command Overlook or active role spawn.
Players.CharacterAutoLoads = false

local CityCoreService = require(script.Services.CityCoreService)
local CombatService = require(script.Services.CombatService)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructionService = require(script.Services.DestructionService)
local EnemyService = require(script.Services.EnemyService)
local FactoryService = require(script.Services.FactoryService)
local KaijuService = require(script.Services.KaijuService)
local LobbyService = require(script.Services.LobbyService)
local PlaytestService = require(script.Services.PlaytestService)
local PrototypeWorldService = require(script.Services.PrototypeWorldService)
local RoundService = require(script.Services.RoundService)
local TurretService = require(script.Services.TurretService)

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
local destructionStateRemote = getOrCreateRemoteEvent("DestructionState")
local turretFiredRemote = getOrCreateRemoteEvent("TurretFired")
local vehicleControlRemote = getOrCreateRemoteEvent("VehicleControl")
local playerSettingsRemote = getOrCreateRemoteEvent("PlayerSettings")

local playtestService = PlaytestService.new()
local prototypeWorldService = PrototypeWorldService.new()
local lobbyService = LobbyService.new()
local roundService = RoundService.new(roundStateRemote)

local cityCoreService: any = nil
local kaijuService: any = nil

local destructionService = DestructionService.new(
	destructionStateRemote,
	function(player, structure, state)
		playtestService:RecordStructureState(player, state)
		if state == "Collapsed" then
			roundService:RecordStructureCollapsed(player)
		end
		if cityCoreService then
			cityCoreService:HandleStructureState(player, structure, state)
		end
	end
)

cityCoreService = CityCoreService.new(function(_cityId, killerPlayer)
	if kaijuService then
		kaijuService:HealKaiju(Config.Round.KaijuCoreKillHealFraction)
	end
	roundService:RecordCoreDestroyed(killerPlayer)
end, function()
	roundService:PublishState()
end)

kaijuService = KaijuService.new(function(player)
	playtestService:MarkControlGranted(player)
end, function()
	return lobbyService:GetSpawnPart()
end, function()
	roundService:EndRoundEarly("Defenders", "Kaiju defeated!")
end, function()
	roundService:EndRoundEarly("Defenders", "Kaiju left the match")
end, function(defender)
	cityCoreService:HandleDefenderRemoved(defender)
end)

local enemyService = EnemyService.new(roundService)
local factoryService = FactoryService.new(roundService, enemyService, vehicleControlRemote)
local turretService = TurretService.new(turretFiredRemote, roundService, enemyService)
local combatService = CombatService.new(
	abilityRequestRemote,
	abilityResultRemote,
	destructionService,
	roundService,
	enemyService,
	turretService,
	function(attacker, amount)
		roundService:RecordKaijuDamage(attacker, amount)
	end
)

roundService:SetHooks({
	onPrepareRound = function(_roundNumber)
		destructionService:ResetAll()
		local kaijuPlayer, defenders, _spectators, diceCandidates =
			kaijuService:AssignRolesForRound(Config.Round.SoloAiCityCount)
		local assignedCities = cityCoreService:ResetForRound(defenders)
		local isSoloAiCity = #defenders == 0
		return kaijuPlayer, defenders, diceCandidates, assignedCities, isSoloAiCity
	end,
	onActiveStart = function(isSoloAiCity)
		kaijuService:SetRoundActive(true)
		if isSoloAiCity then
			turretService:ActivateAllForAiDefence()
			factoryService:ActivateAllForAiDefence()
		end
	end,
	onActiveEnd = function()
		kaijuService:SetRoundActive(false)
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
	onSnapshotPublished = function(snapshot)
		lobbyService:UpdateBoard(snapshot)
	end,
})

local settingsConnection = playerSettingsRemote.OnServerEvent:Connect(function(player, payload)
	if type(payload) ~= "table" then
		return
	end
	if type(payload.kaijuOptOut) == "boolean" then
		kaijuService:SetKaijuOptOut(player, payload.kaijuOptOut)
	end
end)

playtestService:Start()
prototypeWorldService:Start()
lobbyService:Start()
destructionService:Start()
cityCoreService:Start()
kaijuService:Start()
enemyService:Start()
factoryService:Start()
turretService:Start()
combatService:Start()
roundService:Start()

-- StudioTestService is unavailable to live experience servers. Keep the test
-- module completely outside the production bootstrap dependency graph so a
-- Studio-only API can never prevent the city or player character from loading.
if RunService:IsStudio() then
	local MultiplayerDestructionRegression = require(script.Tests.MultiplayerDestructionRegression)
	MultiplayerDestructionRegression.TryStart(roundService, remotes)
end

game:BindToClose(function()
	settingsConnection:Disconnect()
	combatService:Stop()
	turretService:Stop()
	factoryService:Stop()
	enemyService:Stop()
	cityCoreService:Stop()
	destructionService:Stop()
	kaijuService:Stop()
	roundService:Stop()
	lobbyService:Stop()
	playtestService:Stop()
end)

print("[Kaiju Citybreakers] Kaiju Feel Lab server started")
