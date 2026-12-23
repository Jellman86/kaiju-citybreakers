--!strict

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local AimController = require(script.Controllers.AimController)
local AudioController = require(script.Controllers.AudioController)
local BuildController = require(script.Controllers.BuildController)
local CameraController = require(script.Controllers.CameraController)
local CityDecorController = require(script.Controllers.CityDecorController)
local CityVisualController = require(script.Controllers.CityVisualController)
local CombatController = require(script.Controllers.CombatController)
local CombatEffectsController = require(script.Controllers.CombatEffectsController)
local DestructionController = require(script.Controllers.DestructionController)
local EnemyEffectsController = require(script.Controllers.EnemyEffectsController)
local EvacuationController = require(script.Controllers.EvacuationController)
local EvolutionController = require(script.Controllers.EvolutionController)
local FactoryObjectiveController = require(script.Controllers.FactoryObjectiveController)
local HudController = require(script.Controllers.HudController)
local HorizonController = require(script.Controllers.HorizonController)
local MobilityVehicleController = require(script.Controllers.MobilityVehicleController)
local ModularDestructionController = require(script.Controllers.ModularDestructionController)
local RotorController = require(script.Controllers.RotorController)
local RoundController = require(script.Controllers.RoundController)
local TacticalMapController = require(script.Controllers.TacticalMapController)
local TurretEffectsController = require(script.Controllers.TurretEffectsController)
local TurretPilotController = require(script.Controllers.TurretPilotController)
local VehicleController = require(script.Controllers.VehicleController)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local roundStateRemote = remotes:WaitForChild("RoundState") :: RemoteEvent
local abilityRequestRemote = remotes:WaitForChild("AbilityRequest") :: RemoteEvent
local abilityResultRemote = remotes:WaitForChild("AbilityResult") :: RemoteEvent
local abilityEffectRemote = remotes:WaitForChild("AbilityEffect") :: RemoteEvent
local destructionStateRemote = remotes:WaitForChild("DestructionState") :: RemoteEvent
local turretFiredRemote = remotes:WaitForChild("TurretFired") :: RemoteEvent
local vehicleControlRemote = remotes:WaitForChild("VehicleControl") :: RemoteEvent
local playerSettingsRemote = remotes:WaitForChild("PlayerSettings") :: RemoteEvent
local turretActionRemote = remotes:WaitForChild("TurretAction") :: RemoteEvent
local evolutionSelectRemote = remotes:WaitForChild("EvolutionSelect") :: RemoteEvent
local mobilityControlRemote = remotes:WaitForChild("MobilityVehicleControl") :: RemoteEvent
local modularChunkRemote = remotes:WaitForChild("ModularChunkEvent") :: RemoteEvent
local cityActionRemote = remotes:WaitForChild("CityAction") :: RemoteEvent

local roundController = RoundController.new(roundStateRemote)
local hudController = HudController.new(roundController, playerSettingsRemote)
local horizonController = HorizonController.new()
local cityVisualController = CityVisualController.new(destructionStateRemote)
local cityDecorController = CityDecorController.new(cityVisualController)
local audioController = AudioController.new(roundController)
local buildController = BuildController.new(turretActionRemote, roundController)
local evacuationController = EvacuationController.new(cityActionRemote, roundController)
local evolutionController = EvolutionController.new(evolutionSelectRemote, roundController)
local mobilityVehicleController = MobilityVehicleController.new(mobilityControlRemote)
local modularDestructionController = ModularDestructionController.new(modularChunkRemote)
local aimController = AimController.new()
local cameraController = CameraController.new()
local combatController =
	CombatController.new(abilityRequestRemote, abilityResultRemote, aimController)
local combatEffectsController = CombatEffectsController.new(abilityEffectRemote)
local destructionController = DestructionController.new(destructionStateRemote)
local enemyEffectsController = EnemyEffectsController.new()
local factoryObjectiveController = FactoryObjectiveController.new()
local tacticalMapController = TacticalMapController.new(roundController)
local turretEffectsController = TurretEffectsController.new(turretFiredRemote)
local turretPilotController = TurretPilotController.new(turretActionRemote, aimController)
local vehicleController = VehicleController.new(vehicleControlRemote, aimController)

roundController:Start()
hudController:Start()
horizonController:Start()
if Config.World.LivingIsland then
	cityVisualController:Start()
	cityDecorController:Start()
	ReplicatedStorage:WaitForChild("CityState")
	roundController:OnChanged(function(snapshot)
		if snapshot.phase == "Countdown" then
			cityDecorController:ResetProps()
		end
	end)
end
audioController:Start()
buildController:Start()
evacuationController:Start()
evolutionController:Start()
mobilityVehicleController:Start()
modularDestructionController:Start()
aimController:Start()
cameraController:Start()
combatController:Start()
combatEffectsController:Start()
destructionController:Start()
enemyEffectsController:Start()
factoryObjectiveController:Start()
tacticalMapController:Start()
turretEffectsController:Start()
turretPilotController:Start()
vehicleController:Start()
RotorController.Start()

-- Disable world ProximityPrompts while seated or piloting so pressing E to
-- exit a vehicle or turret can never trigger another E prompt behind it.
local localPlayer = Players.LocalPlayer
local function syncPromptEnabled()
	local v = localPlayer:GetAttribute("ActiveVehicleId")
	local t = localPlayer:GetAttribute("ActiveTurretId")
	local m = localPlayer:GetAttribute("ActiveMobilityVehicleId")
	local busy = (type(v) == "string" and v ~= "")
		or (type(t) == "string" and t ~= "")
		or (type(m) == "string" and m ~= "")
	ProximityPromptService.Enabled = not busy
end
for _, attr in { "ActiveVehicleId", "ActiveTurretId", "ActiveMobilityVehicleId" } do
	localPlayer:GetAttributeChangedSignal(attr):Connect(syncPromptEnabled)
end
syncPromptEnabled()

-- Never load Studio-only test dependencies in a live client. In particular,
-- this lets the HUD and controls start even though StudioTestService does not
-- exist in the Roblox app.
if RunService:IsStudio() then
	local MultiplayerDestructionRegression = require(script.Tests.MultiplayerDestructionRegression)
	MultiplayerDestructionRegression.TryStart(abilityRequestRemote, remotes)
end

print("[Kaiju Citybreakers] Kaiju Feel Lab client started")
