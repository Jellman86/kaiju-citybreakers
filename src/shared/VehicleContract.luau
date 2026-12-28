--!strict

local VehicleContract = {}

VehicleContract.Tag = "CombatVehicle"

VehicleContract.Archetype = table.freeze({
	Tank = "Tank",
	Helicopter = "Helicopter",
	-- A city's own aircraft (AirWing). Nobody gets in, and nobody gets hold of one.
	Jet = "Jet",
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
	-- Server time until which it is stunned.
	StunnedUntil = "StunnedUntil",
	-- Server time at which it was where it is, for what goes so fast that it matters.
	At = "VehicleAt",
})

VehicleContract.Duty = table.freeze({
	Repairing = "Repairing",
	Retreating = "Retreating",
	Fleeing = "Fleeing",
})

-- How long a destroyed vehicle stays in the world: time to fall, blow up and burn.
VehicleContract.WreckSeconds = 8

VehicleContract.PlayerAttribute = "ActiveVehicleId"
-- Which kind of unit that is.
VehicleContract.PlayerKindAttribute = "ActiveVehicleKind"
-- What the free buggies and helicopters offer to whoever is this near.
VehicleContract.RidePrompt = "RidePrompt"
VehicleContract.RideReach = 20

VehicleContract.ControlAction = table.freeze({
	Input = "input",
	Fire = "fire",
	Missile = "missile",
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

-- Whether something of this archetype is in the air. The last is the unarmed one that stands
-- on every city's hub.
function VehicleContract.Flies(archetype: any): boolean
	return archetype == VehicleContract.Archetype.Helicopter
		or archetype == VehicleContract.Archetype.Jet
		or archetype == "ArcadeHeli"
end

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
