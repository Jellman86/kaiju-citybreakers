--!strict

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)

local ActionPad = require(script.ActionPad)
local LocaleFit = require(script.LocaleFit)
local MarkerLayer = require(script.MarkerLayer)
local AbilityBarController = require(script.Controllers.AbilityBarController)
local AimController = require(script.Controllers.AimController)
local AirstrikeController = require(script.Controllers.AirstrikeController)
local AudioController = require(script.Controllers.AudioController)
local BuildController = require(script.Controllers.BuildController)
local CameraController = require(script.Controllers.CameraController)
local CaptureMarkerController = require(script.Controllers.CaptureMarkerController)
local BattleScreenController = require(script.Controllers.BattleScreenController)
local ChooserController = require(script.Controllers.ChooserController)
local CityDecorController = require(script.Controllers.CityDecorController)
local CityVisualController = require(script.Controllers.CityVisualController)
local CombatController = require(script.Controllers.CombatController)
local CombatEffectsController = require(script.Controllers.CombatEffectsController)
local ControlHintsController = require(script.Controllers.ControlHintsController)
local DestructionController = require(script.Controllers.DestructionController)
local DownedController = require(script.Controllers.DownedController)
local EnemyEffectsController = require(script.Controllers.EnemyEffectsController)
local EvacuationController = require(script.Controllers.EvacuationController)
local EvolutionController = require(script.Controllers.EvolutionController)
local FlockController = require(script.Controllers.FlockController)
local FloodController = require(script.Controllers.FloodController)
local GuideController = require(script.Controllers.GuideController)
local HatchlingController = require(script.Controllers.HatchlingController)
local HudController = require(script.Controllers.HudController)
local KaijuIntelController = require(script.Controllers.KaijuIntelController)
local CoreShieldController = require(script.Controllers.CoreShieldController)
local HorizonController = require(script.Controllers.HorizonController)
local InteractController = require(script.Controllers.InteractController)
local HeldWeapon = require(script.Effects.HeldWeapon)
local OwnBack = require(script.Effects.OwnBack)
local JetpackController = require(script.Controllers.JetpackController)
local LaunchController = require(script.Controllers.LaunchController)
local LairController = require(script.Controllers.LairController)
local LobbyController = require(script.Controllers.LobbyController)
local MobilityVehicleController = require(script.Controllers.MobilityVehicleController)
local ModularDestructionController = require(script.Controllers.ModularDestructionController)
local PresenceController = require(script.Controllers.PresenceController)
local QueueController = require(script.Controllers.QueueController)
local RoundController = require(script.Controllers.RoundController)
local SeatController = require(script.Controllers.SeatController)
local ShoalController = require(script.Controllers.ShoalController)
local SprintController = require(script.Controllers.SprintController)
local SkyController = require(script.Controllers.SkyController)
local SpectateController = require(script.Controllers.SpectateController)
local SupplyDropController = require(script.Controllers.SupplyDropController)
local TacticalMapController = require(script.Controllers.TacticalMapController)
local TitleController = require(script.Controllers.TitleController)
local TurretEffectsController = require(script.Controllers.TurretEffectsController)
local TurretPilotController = require(script.Controllers.TurretPilotController)
local TurretStatusController = require(script.Controllers.TurretStatusController)
local TurretTierController = require(script.Controllers.TurretTierController)
local GrowthController = require(script.Controllers.GrowthController)
local TurretWreckController = require(script.Controllers.TurretWreckController)
local TutorialController = require(script.Controllers.TutorialController)
local UnderwaterController = require(script.Controllers.UnderwaterController)
local UnitShopController = require(script.Controllers.UnitShopController)
local HealthPlateController = require(script.Controllers.HealthPlateController)
local VehicleController = require(script.Controllers.VehicleController)
local VehicleMotionController = require(script.Controllers.VehicleMotionController)
local VitalsController = require(script.Controllers.VitalsController)
local WeakSpotController = require(script.Controllers.WeakSpotController)
local WildPlaceController = require(script.Controllers.WildPlaceController)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
TitleController.Start(function()
	-- The server gives nobody a part in a round until they can see it.
	local settings = remotes:WaitForChild("PlayerSettings") :: RemoteEvent
	settings:FireServer({ settled = true })
end)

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
local unitActionRemote = remotes:WaitForChild("UnitAction") :: RemoteEvent
local watchRemote = remotes:WaitForChild("WatchBattle") :: RemoteEvent
local weakSpotRemote = remotes:WaitForChild("WeakSpot") :: RemoteEvent
local floodRemote = remotes:WaitForChild("Flood") :: RemoteEvent

local roundController = RoundController.new(roundStateRemote)
local hudController = HudController.new(roundController)
local guideController = GuideController.new(roundController, abilityResultRemote, weakSpotRemote)
local horizonController = HorizonController.new()
local lairController = LairController.new(roundController)
local cityVisualController = CityVisualController.new(destructionStateRemote)
local cityDecorController = CityDecorController.new(cityVisualController)
local flockController = FlockController.new(cityDecorController)
local shoalController = ShoalController.new()
local underwaterController = UnderwaterController.new()
local audioController = AudioController.new(roundController)
local evacuationController = EvacuationController.new(cityActionRemote, roundController)
local evolutionController = EvolutionController.new(evolutionSelectRemote, roundController)
local mobilityVehicleController = MobilityVehicleController.new(mobilityControlRemote)
local modularDestructionController = ModularDestructionController.new(modularChunkRemote)
local aimController = AimController.new()
local buildController = BuildController.new(turretActionRemote, roundController, aimController)
local cameraController = CameraController.new()
local combatController = CombatController.new(
	abilityRequestRemote,
	abilityResultRemote,
	aimController,
	cityDecorController
)
local combatEffectsController =
	CombatEffectsController.new(abilityEffectRemote, cityDecorController)
local destructionController = DestructionController.new(destructionStateRemote)
local enemyEffectsController = EnemyEffectsController.new()
local captureMarkerController = CaptureMarkerController.new()
local tacticalMapController = TacticalMapController.new(roundController)
local skyController = SkyController.new(roundController)
local airstrikeController = AirstrikeController.new(aimController, combatController)
local supplyDropController = SupplyDropController.new(roundController)
local turretEffectsController = TurretEffectsController.new(turretFiredRemote)
local turretPilotController = TurretPilotController.new(turretActionRemote, aimController)
local turretStatusController = TurretStatusController.new()
local turretTierController = TurretTierController.new()
local turretWreckController = TurretWreckController.new()
local healthPlateController = HealthPlateController.new()
local abilityBarController = AbilityBarController.new(combatController)
local vehicleController = VehicleController.new(vehicleControlRemote, aimController)
local kaijuIntelController = KaijuIntelController.new(roundController)
local coreShieldController = CoreShieldController.new(roundController, kaijuIntelController)
local floodController = FloodController.new(floodRemote, cityDecorController, kaijuIntelController)
local wildPlaceController = WildPlaceController.new(kaijuIntelController)
local unitShopController = UnitShopController.new(unitActionRemote, roundController)
local downedController = DownedController.new(roundController, cityActionRemote)
local hatchlingController = HatchlingController.new()
local weakSpotController = WeakSpotController.new(weakSpotRemote, function()
	return aimController:GetAimPoint()
end)

LocaleFit.Start()
ActionPad.Start()
MarkerLayer.Start(function()
	return aimController:GetAimViewportPoint()
end)
roundController:Start()
hudController:Start()
guideController:Start()
horizonController:Start()
if Config.World.LivingIsland then
	cityVisualController:Start()
	cityDecorController:Start()
	flockController:Start()
	shoalController:Start()
	underwaterController:Start()
	lairController:Start()
	floodController:Start()
	wildPlaceController:Start()
	ReplicatedStorage:WaitForChild("CityState")
	roundController:OnChanged(function(snapshot)
		if snapshot.phase == "Countdown" then
			floodController:Clear()
			cityDecorController:ResetProps()
		end
		local inPlay: { [string]: boolean } = {}
		for _, core in snapshot.coreSnapshots or {} do
			inPlay[core.cityId] = true
		end
		cityVisualController:SetCitiesInPlay(inPlay)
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
captureMarkerController:Start()
skyController:Start()
tacticalMapController:Start()
BattleScreenController.Start(roundController, tacticalMapController)
supplyDropController:Start()
airstrikeController:Start()
turretEffectsController:Start()
turretPilotController:Start()
turretStatusController:Start()
turretWreckController:Start()
turretTierController:Start()
GrowthController.Start()
OwnBack.Start()
healthPlateController:Start()
abilityBarController:Start()
vehicleController:Start()
kaijuIntelController:Start()
coreShieldController:Start()
unitShopController:Start()
weakSpotController:Start()
downedController:Start()
hatchlingController:Start()
VehicleMotionController.Start()
InteractController.Start()
SeatController.Start()
ControlHintsController.Start()
JetpackController.Start()
SprintController.Start(function()
	return combatController:IsFiring()
end)
LaunchController.Start()
VitalsController.Start()
HeldWeapon.Start(function()
	return aimController:GetAimDirection()
end)
TutorialController.Start(playerSettingsRemote)
ChooserController.Start(playerSettingsRemote, roundController)
SpectateController.Start(watchRemote)
QueueController.Start(roundController, playerSettingsRemote)
LobbyController.Start(roundController)
PresenceController.Start(roundController)

-- Never load Studio-only test dependencies in a live client. In particular,
-- this lets the HUD and controls start even though StudioTestService does not
-- exist in the Roblox app.
if RunService:IsStudio() then
	local MultiplayerDestructionRegression = require(script.Tests.MultiplayerDestructionRegression)
	MultiplayerDestructionRegression.TryStart(abilityRequestRemote, remotes)
end

print("[Kaiju Citybreakers] Kaiju Feel Lab client started")
