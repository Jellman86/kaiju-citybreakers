--!strict

-- The bodies of the vehicles a factory builds. Everything about how they move and
-- fight is in FactoryService; this only puts the parts together.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local PropKit = require(ReplicatedStorage.Shared.World.PropKit)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

export type Build = {
	model: Model,
	root: BasePart,
	aimPart: BasePart?,
	barrelPart: BasePart?,
	driverSeat: VehicleSeat?,
	driverPrompt: ProximityPrompt?,
}

local TANK_SCALE = 1.65
local HELICOPTER_SCALE = 1.7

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

-- Swaps in a generated mesh when it has loaded; otherwise the plain part stays.
local function meshPart(parent: Instance, prop: string, name: string, scale: number): MeshPart?
	local part = PropKit.Clone(prop, scale)
	if part then
		part.Name = name
		part.CanQuery = true
		part.CastShadow = true
		part.Parent = parent
	end
	return part
end

-- A small four-rotor drone with one bright eye, easy to pick out against the sky.
local function buildScout(model: Model): BasePart
	local shell = Color3.fromRGB(226, 231, 236)
	local dark = Color3.fromRGB(38, 44, 52)
	local body =
		makePart(model, "Fuselage", Vector3.new(4, 1.6, 5.4), shell, Enum.Material.SmoothPlastic)
	local spine =
		makePart(model, "Spine", Vector3.new(1.8, 1, 6.4), dark, Enum.Material.SmoothPlastic)
	spine.CFrame = CFrame.new(0, 0.7, 0.2)
	local eye = makePart(
		model,
		"Eye",
		Vector3.new(1.7, 1.7, 1.7),
		Color3.fromRGB(64, 232, 255),
		Enum.Material.Neon
	)
	eye.Shape = Enum.PartType.Ball
	eye.CFrame = CFrame.new(0, -0.7, -2.3)
	for _, corner in
		{
			Vector3.new(-1, 0, -1),
			Vector3.new(1, 0, -1),
			Vector3.new(-1, 0, 1),
			Vector3.new(1, 0, 1),
		}
	do
		local tip = Vector3.new(corner.X * 4, 0.5, corner.Z * 3.6)
		local arm = makePart(
			model,
			"Arm",
			Vector3.new(0.6, 0.5, tip.Magnitude),
			dark,
			Enum.Material.SmoothPlastic
		)
		arm.CFrame = CFrame.lookAt(tip / 2, tip)
		local hub = makePart(
			model,
			"Hub",
			Vector3.new(1.5, 1.3, 1.3),
			Color3.fromRGB(255, 178, 58),
			Enum.Material.SmoothPlastic
		)
		hub.Shape = Enum.PartType.Cylinder
		hub.CFrame = CFrame.new(tip) * CFrame.Angles(0, 0, math.pi / 2)
		local rotor =
			makePart(model, "Rotor", Vector3.new(5, 0.14, 0.7), dark, Enum.Material.SmoothPlastic)
		rotor.CFrame = CFrame.new(tip + Vector3.new(0, 0.9, 0))
	end
	return body
end

-- A seat for a commander, and the prompt that puts them in it.
local function addSeat(
	model: Model,
	unit: UnitContract.Definition,
	at: Vector3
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
		`{if unit.archetype == "Tank" then "Drive" else "Fly"} {string.lower(unit.label)}`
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

function VehicleKit.Build(unit: UnitContract.Definition): Build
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
	if unit.id == "Scout" then
		aimPart = buildScout(model)
	elseif archetype == VehicleContract.Archetype.Tank then
		local hull = makePart(
			model,
			"Hull",
			Vector3.new(12, 4, 18),
			Color3.fromRGB(63, 83, 55),
			Enum.Material.Metal
		)
		hull.CFrame = CFrame.new(0, 2.5, 0)
		local tracksLeft = makePart(
			model,
			"LeftTrack",
			Vector3.new(3, 3, 20),
			Color3.fromRGB(32, 35, 32),
			Enum.Material.DiamondPlate
		)
		tracksLeft.CFrame = CFrame.new(-6, 1.5, 0)
		local tracksRight = tracksLeft:Clone()
		tracksRight.Name = "RightTrack"
		tracksRight.CFrame = CFrame.new(6, 1.5, 0)
		tracksRight.Parent = model
		local turret = makePart(
			model,
			"Turret",
			Vector3.new(7, 3, 8),
			Color3.fromRGB(72, 94, 61),
			Enum.Material.Metal
		)
		turret.CFrame = CFrame.new(0, 5.5, 0)
		local barrel = makePart(
			model,
			VehicleContract.Authoring.BarrelName,
			Vector3.new(1.4, 1.4, 12),
			Color3.fromRGB(48, 58, 45),
			Enum.Material.Metal
		)
		barrel.CFrame = CFrame.new(0, 5.7, -8)
		aimPart = turret
		barrelPart = barrel
		local hullMesh = meshPart(model, "TankHull", "Hull", TANK_SCALE * unit.scale)
		local turretMesh = meshPart(model, "TankTurret", "Turret", TANK_SCALE * unit.scale)
		local barrelMesh = meshPart(
			model,
			"TankBarrel",
			VehicleContract.Authoring.BarrelName,
			TANK_SCALE * unit.scale
		)
		if hullMesh and turretMesh and barrelMesh then
			hullMesh.CFrame = CFrame.new(0, hullMesh.Size.Y / 2, 0)
			turretMesh.CFrame = CFrame.new(0, hullMesh.Size.Y + turretMesh.Size.Y * 0.36, 0.6)
			barrelMesh.CFrame = turretMesh.CFrame
				* CFrame.new(0, 0, -(turretMesh.Size.Z + barrelMesh.Size.Z) / 2 + 1)
			for _, plain in { hull, tracksLeft, tracksRight, turret, barrel } do
				plain:Destroy()
			end
			aimPart = turretMesh
			barrelPart = barrelMesh
		end

		driverSeat, driverPrompt = addSeat(model, unit, Vector3.new(0, 6.2, 3.1) * unit.scale)
	else
		local body = makePart(
			model,
			"Fuselage",
			Vector3.new(8, 6, 17),
			Color3.fromRGB(54, 67, 75),
			Enum.Material.Metal
		)
		body.CFrame = CFrame.new(0, 0, 0)
		local tail = makePart(
			model,
			"Tail",
			Vector3.new(2.5, 2.5, 14),
			Color3.fromRGB(47, 58, 65),
			Enum.Material.Metal
		)
		tail.CFrame = CFrame.new(0, 1, 14)
		local rotor = makePart(
			model,
			"Rotor",
			Vector3.new(28, 0.35, 2),
			Color3.fromRGB(28, 31, 34),
			Enum.Material.Metal
		)
		rotor.CFrame = CFrame.new(0, 5, 0)
		local skids = makePart(
			model,
			"Skids",
			Vector3.new(10, 0.5, 12),
			Color3.fromRGB(28, 31, 34),
			Enum.Material.Metal
		)
		skids.CFrame = CFrame.new(0, -4, 1)
		aimPart = body
		local bodyMesh = meshPart(model, "HeliBody", "Fuselage", HELICOPTER_SCALE * unit.scale)
		if bodyMesh then
			body:Destroy()
			tail:Destroy()
			skids:Destroy()
			bodyMesh.CFrame = CFrame.new(0, -1, 0)
			rotor.CFrame = CFrame.new(0, bodyMesh.Size.Y / 2 - 0.4, -1)
			aimPart = bodyMesh
		end
		local crossRotor = rotor:Clone()
		crossRotor.CFrame = rotor.CFrame * CFrame.Angles(0, math.pi / 2, 0)
		crossRotor.Parent = model
		driverSeat, driverPrompt = addSeat(model, unit, Vector3.new(0, 0.4, -3))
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
