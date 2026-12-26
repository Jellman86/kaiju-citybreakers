--!strict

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
})

TurretContract.Aim = table.freeze({
	AssemblyName = "AimAssembly",
	OriginName = "AimOrigin",
	TurntableName = "AimTurntable",
	BarrelPrefix = "AimBarrel",
	MuzzleName = "Muzzle",
	OffsetXAttribute = "AimOffsetX",
	OffsetYAttribute = "AimOffsetY",
	LengthAttribute = "AimLength",
})

TurretContract.Rig = table.freeze({
	ModelName = "TurretRig",
	RootName = "RigRoot",
	YawMotorName = "YawMotor",
	PitchMotorName = "PitchMotor",
	VisualMuzzleName = "VisualMuzzle",
	MinimumPitchDegrees = -12,
	MaximumPitchDegrees = 42,
	-- A launcher that fires straight up.
	UprightPitchDegrees = 90,
})

TurretContract.TargetingState = table.freeze({
	Idle = "Idle",
	Locking = "Locking",
	Tracking = "Tracking",
})

-- What players call each kind. "Gun" on its own is any of them.
local LABELS: { [string]: string } = table.freeze({
	MachineGun = "Machine gun",
	Minigun = "Minigun",
	Cannon = "Cannon",
	Rocket = "Rockets",
})

function TurretContract.Label(archetype: any): string
	return if type(archetype) == "string" then LABELS[archetype] or "Gun" else "Gun"
end

function TurretContract.IsTeam(value: any): boolean
	return value == TurretContract.NeutralTeam or value == "Human" or value == "Kaiju"
end

return table.freeze(TurretContract)
