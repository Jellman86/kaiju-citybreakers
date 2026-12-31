--!strict

local TurretDefinitions = require(script.Parent.TurretDefinitions)

local TurretContract = {}

TurretContract.Tag = "CapturableTurret"
TurretContract.NeutralTeam = "Neutral"

TurretContract.State = table.freeze({
	Neutral = "Neutral",
	Capturing = "Capturing",
	Contested = "Contested",
	Owned = "Owned",
	Destroyed = "Destroyed",
})

TurretContract.Attribute = table.freeze({
	Id = "TurretId",
	Archetype = "TurretArchetype",
	OwnerTeam = "OwnerTeam",
	CaptureState = "CaptureState",
	CaptureTeam = "CaptureTeam",
	CaptureProgress = "CaptureProgress",
	CaptureRadius = "CaptureRadius",
	CaptureSeconds = "CaptureSeconds",
	TargetUserId = "TargetUserId",
	TargetEntityId = "TargetEntityId",
	TargetingState = "TargetingState",
	AimActive = "AimActive",
	AimTargetPosition = "AimTargetPosition",
	ShotSequence = "ShotSequence",
	FactoryId = "FactoryId",
	Health = "TurretHealth",
	MaxHealth = "TurretMaxHealth",
	Tier = "TurretTier",
	OwnerUserId = "OwnerUserId",
	SupportStructureId = "SupportStructureId",
	IsRuntimePlaced = "IsRuntimePlaced",
	PilotUserId = "PilotUserId",
	-- Server time until which it is stunned.
	StunnedUntil = "StunnedUntil",
	-- On a wreck: whether it is safe enough to put up again.
	CanRebuild = "CanRebuild",
	-- On the two guns beside a power station, which nobody has to claim.
	GuardsStation = "GuardsStation",
	-- On the two guns beside an airbase. They come with it (AirbaseService), or are taken like
	-- any other.
	GuardsAirbase = "GuardsAirbase",
	-- Whether its barrels are turning, or its hatches are up: ready to fire.
	Ready = "GunReady",
})

TurretContract.Rig = table.freeze({
	ModelName = "TurretRig",
	RootName = "RigRoot",
	YawMotorName = "YawMotor",
	PitchMotorName = "PitchMotor",
	-- Fixed at the axle: where the rules measure sight and shots from.
	MuzzleName = "Muzzle",
	MinimumPitchDegrees = -12,
	MaximumPitchDegrees = 58,
})

TurretContract.TargetingState = table.freeze({
	Idle = "Idle",
	Locking = "Locking",
	Tracking = "Tracking",
})

-- What players call it. "Gun" on its own is any of them.
function TurretContract.Label(archetype: any, tier: any): string
	local profile = TurretDefinitions.Get(archetype, tier)
	return if profile then profile.Name else "Gun"
end

function TurretContract.IsTeam(value: any): boolean
	return value == TurretContract.NeutralTeam or value == "Human" or value == "Kaiju"
end

return table.freeze(TurretContract)
