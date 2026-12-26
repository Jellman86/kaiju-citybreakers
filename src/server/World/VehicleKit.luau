--!strict

-- The bodies of the vehicles a factory builds. Everything about how they move and
-- fight is in FactoryService; this only puts the parts together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local ThrusterMarks = require(script.Parent.ThrusterMarks)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleAim = require(ReplicatedStorage.Shared.VehicleAim)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

export type Build = {
	model: Model,
	root: BasePart,
	aimPart: BasePart?,
	barrelPart: BasePart?,
	driverSeat: VehicleSeat?,
	driverPrompt: ProximityPrompt?,
}

local GLOW = Color3.fromRGB(92, 226, 255)
-- The middle of a flying gunship, measured up from its wheels, and of its rotor.
local GUNSHIP_MIDDLE = 7
local GUNSHIP_ROTOR = 12.3
local GUNSHIP_TAIL_ROTOR = Vector3.new(1.3, 10, 20)
local TURRET_RING = 6.9
-- The screws of the submarines: where they turn, and how much of the full size.
local ASTERN = CFrame.Angles(math.pi / 2, 0, 0)
local HAWK_SCREW = CFrame.new(0, 6.3, 18.4) * ASTERN
local HAWK_SCREW_SCALE = 0.82
local SEA_SCOUT_SCREW_SCALE = 0.62

local VehicleKit = {}

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = true
	part.CastShadow = true
	part.Parent = parent
	return part
end

-- Pieces of a vehicle can be shot at, whatever the prop they came from says.
local function piece(
	model: Model,
	prop: string,
	name: string,
	frame: CFrame,
	scale: number
): MeshPart
	local part = PropPieces.Place(prop, frame, model, scale)
	part.Name = name
	part.CanQuery = true
	return part
end

local function lights(model: Model, prop: string, frame: CFrame, scale: number)
	local part = PropPieces.Place(`{prop}_Glow`, frame, model, scale)
	part.Name = "Lights"
	part.Color = GLOW
end

-- A small four-rotor drone with one bright eye, easy to pick out against the sky.
local function buildScout(model: Model, scale: number, mapId: string): BasePart
	local isDeep = mapId == "deep"
	-- Blades have nothing to bite on where there is no air.
	local isMoon = mapId == "moon"
	local prop = if isDeep then "SeaScout" elseif isMoon then "MoonDrone" else "Drone"
	local body = piece(model, prop, "Fuselage", CFrame.identity, scale)
	lights(model, prop, CFrame.identity, scale)
	if isMoon then
		return body
	end
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			local at = CFrame.new(Vector3.new(x * 4.1, 1, z * 3.5) * scale)
			piece(
				model,
				if isDeep then "SeaScrew" else "DroneBlades",
				"Rotor",
				at * CFrame.Angles(0, x * z * 0.6, 0),
				if isDeep then scale * SEA_SCOUT_SCREW_SCALE else scale
			)
		end
	end
	return body
end

-- A seat for a commander, and the prompt that puts them in it.
local function addSeat(
	model: Model,
	unit: UnitContract.Definition,
	at: Vector3,
	mapId: string
): (VehicleSeat, ProximityPrompt)
	local seat = Instance.new("VehicleSeat")
	seat.Name = VehicleContract.Authoring.DriverSeatName
	seat.Size = Vector3.new(3.5, 1, 3.5)
	seat.CFrame = CFrame.new(at)
	seat.Transparency = 1
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	seat.CastShadow = false
	seat.HeadsUpDisplay = false
	seat.Disabled = true
	seat.Parent = model

	local prompt = Instance.new("ProximityPrompt")
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.Name = VehicleContract.Authoring.DriverPromptName
	prompt.ActionText =
		`{if mapId == "deep" or unit.archetype == "Tank" then "Drive" else "Fly"} {string.lower(
			UnitContract.Label(unit, mapId)
		)}`
	prompt.ObjectText = "Your unit"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = Config.Factories.TankDriverEntryDistance
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = seat
	return seat, prompt
end

-- In The Deep whatever would fly is a submarine instead. It moves just the same.
function VehicleKit.Build(unit: UnitContract.Definition, mapId: string): Build
	local isDeep = mapId == "deep"
	local archetype = unit.archetype
	local model = Instance.new("Model")
	model.Name = unit.id
	local root = makePart(
		model,
		"VehicleRoot",
		Vector3.new(1, 1, 1),
		Color3.new(),
		Enum.Material.SmoothPlastic
	)
	root.Transparency = 1
	local aimPart: BasePart? = nil
	local barrelPart: BasePart? = nil
	local driverSeat: VehicleSeat? = nil
	local driverPrompt: ProximityPrompt? = nil
	local scale = unit.scale
	if unit.id == "Scout" then
		aimPart = buildScout(model, scale, mapId)
		if mapId == "moon" then
			ThrusterMarks.Add(root, "MoonDrone", CFrame.identity, scale)
		end
	elseif archetype == VehicleContract.Archetype.Tank then
		local siege = unit.id == "SiegeTank"
		local hull = if mapId == "moon" then "MoonTankBody" else "TankBody"
		piece(model, hull, "Hull", CFrame.identity, scale)
		lights(model, hull, CFrame.identity, scale)
		-- Turret and gun are aimed by their own CFrames, so they are not placed by pivot.
		local turret =
			piece(model, if siege then "SiegeTop" else "TankTop", "Turret", CFrame.identity, scale)
		local barrel = piece(
			model,
			if siege then "SiegeGun" else "TankGun",
			VehicleContract.Authoring.BarrelName,
			CFrame.identity,
			scale
		)
		turret.CFrame, barrel.CFrame = VehicleAim.Pose(
			Vector3.new(0, TURRET_RING * scale + turret.Size.Y / 2, 0),
			turret.Size,
			barrel.Size,
			-Vector3.zAxis
		)
		aimPart = turret
		barrelPart = barrel
		driverSeat, driverPrompt = addSeat(model, unit, Vector3.new(0, 6.2, 3.1) * scale, mapId)
	else
		local foot = CFrame.new(0, -GUNSHIP_MIDDLE * scale, 0)
		local prop = if isDeep then "SeaHawk" elseif mapId == "moon" then "TetherShip" else "Gunship"
		aimPart = piece(model, prop, "Fuselage", foot, scale)
		lights(model, prop, foot, scale)
		if isDeep then
			local screw = HAWK_SCREW.Rotation + HAWK_SCREW.Position * scale
			piece(model, "SeaScrew", "Rotor", foot * screw, scale * HAWK_SCREW_SCALE)
		elseif mapId == "moon" then
			ThrusterMarks.Add(root, "TetherShip", foot, scale)
		else
			local top = foot * CFrame.new(0, GUNSHIP_ROTOR * scale, 0)
			piece(model, "HeliBlades", "Rotor", top, scale)
			piece(
				model,
				"TailBlades",
				"TailRotor",
				foot * CFrame.new(GUNSHIP_TAIL_ROTOR * scale),
				scale
			)
		end
		-- Inside, under the canopy.
		driverSeat, driverPrompt = addSeat(model, unit, Vector3.new(0, -4.2, -4.8) * scale, mapId)
	end
	model.PrimaryPart = root
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = DestructibleContract.DamageHitboxCollisionGroup
		end
	end
	return {
		model = model,
		root = root,
		aimPart = aimPart,
		barrelPart = barrelPart,
		driverSeat = driverSeat,
		driverPrompt = driverPrompt,
	}
end

return table.freeze(VehicleKit)
