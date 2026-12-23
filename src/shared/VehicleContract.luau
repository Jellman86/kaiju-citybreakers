--!strict

local VehicleContract = {}

VehicleContract.Tag = "CombatVehicle"

VehicleContract.Archetype = table.freeze({
	Tank = "Tank",
	Helicopter = "Helicopter",
})

VehicleContract.State = table.freeze({
	Advancing = "Advancing",
	Engaging = "Engaging",
	PlayerControlled = "PlayerControlled",
	Defeated = "Defeated",
})

VehicleContract.Attack = table.freeze({
	CannonShell = "CannonShell",
	HelicopterBullet = "HelicopterBullet",
})

VehicleContract.Attribute = table.freeze({
	Id = "VehicleId",
	FactoryId = "SourceFactoryId",
	OwnerTeam = "OwnerTeam",
	Archetype = "VehicleArchetype",
	State = "VehicleState",
	Health = "VehicleHealth",
	MaxHealth = "VehicleMaxHealth",
	TargetUserId = "TargetUserId",
	TargetEntityId = "TargetEntityId",
	AimTargetPosition = "AimTargetPosition",
	AttackKind = "VehicleAttackKind",
	AttackSequence = "VehicleAttackSequence",
	DriverUserId = "DriverUserId",
})

VehicleContract.PlayerAttribute = "ActiveVehicleId"

VehicleContract.ControlAction = table.freeze({
	Input = "input",
	Fire = "fire",
	Exit = "exit",
})

VehicleContract.Authoring = table.freeze({
	DriverSeatName = "DriverSeat",
	DriverPromptName = "DrivePrompt",
	BarrelName = "Barrel",
})

return table.freeze(VehicleContract)
