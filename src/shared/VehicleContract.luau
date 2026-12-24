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
	-- What it is doing instead of fighting, or an empty string.
	Duty = "VehicleDuty",
})

VehicleContract.Duty = table.freeze({
	Repairing = "Repairing",
	Retreating = "Retreating",
	Fleeing = "Fleeing",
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

local OPERATING = table.freeze({
	VehicleContract.PlayerAttribute,
	"ActiveMobilityVehicleId",
	"ActiveTurretId",
})

-- False while the player is driving, flying or manning a gun.
function VehicleContract.IsOnFoot(player: Player): boolean
	for _, attribute in OPERATING do
		local id = player:GetAttribute(attribute)
		if type(id) == "string" and id ~= "" then
			return false
		end
	end
	return true
end

return table.freeze(VehicleContract)
