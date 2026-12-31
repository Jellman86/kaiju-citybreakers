--!strict

-- What a kaiju's sights may take hold of (LockRules): the commanders' vehicles, for as
-- long as they are worth throwing something at. The client and the server both ask.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local Config = require(ReplicatedStorage.Shared.Config)
local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local LockRules = require(ReplicatedStorage.Shared.LockRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VolleyRules = require(ReplicatedStorage.Shared.VolleyRules)

local LockTarget = {}

local VEHICLE = VehicleContract.Attribute
-- The unarmed ones that stand on every city's hub. Nobody is after an empty one.
local UNARMED = table.freeze({ ArcadeHeli = true, Recon = true })

function LockTarget.IsCrewed(vehicle: Instance): boolean
	local driver = vehicle:GetAttribute(VEHICLE.DriverUserId)
	return type(driver) == "number" and driver ~= 0
end

function LockTarget.Flies(vehicle: Instance): boolean
	return VehicleContract.Flies(vehicle:GetAttribute(VEHICLE.Archetype))
end

-- One of a city's own aircraft (AirWing), with nobody in it.
function LockTarget.IsJet(vehicle: Instance): boolean
	return vehicle:GetAttribute(VEHICLE.Archetype) == VehicleContract.Archetype.Jet
		and not LockTarget.IsCrewed(vehicle)
end

-- How fast the beam goes after one it has hold of.
function LockTarget.BeamChase(vehicle: Instance): number
	return if LockTarget.IsJet(vehicle)
		then LockRules.BeamChaseJetDegrees
		elseif
			vehicle:GetAttribute(VEHICLE.Archetype) == VehicleContract.Archetype.Jet
		then LockRules.BeamChasePilotDegrees
		else LockRules.BeamChaseDegrees
end

function LockTarget.IsFair(vehicle: any): boolean
	if
		typeof(vehicle) ~= "Instance"
		or not vehicle:IsA("Model")
		or not CollectionService:HasTag(vehicle, VehicleContract.Tag)
		or not vehicle:IsDescendantOf(workspace)
	then
		return false
	end
	local health = vehicle:GetAttribute(VEHICLE.Health)
	return type(health) == "number"
		and health > 0
		and vehicle:GetAttribute(VEHICLE.State) ~= VehicleContract.State.Defeated
		and vehicle:GetAttribute(VEHICLE.OwnerTeam) ~= PlayerRole.Kaiju
		and not GrabTarget.IsTaken(vehicle)
		and (
			UNARMED[tostring(vehicle:GetAttribute(VEHICLE.Archetype))] ~= true
			or LockTarget.IsCrewed(vehicle)
		)
end

-- As far as whatever is being fired goes.
function LockTarget.Range(kaiju: Model?, weapon: LockRules.Weapon): number
	local combat = Config.Combat
	if weapon == "Throw" then
		return CarryRules.Range
	end
	return (if weapon == "Beam" then combat.BeamRange else VolleyRules.Get(weapon).range)
		* (if KaijuGrowth.Has(kaiju, KaijuGrowth.Power) then combat.OverbeamRangeScale else 1)
end

return table.freeze(LockTarget)
