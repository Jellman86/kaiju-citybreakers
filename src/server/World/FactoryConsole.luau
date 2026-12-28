--!strict

-- The two stands in a factory yard: one to order units and weapons at, one to
-- climb into a vehicle at. Which of them works, and for whom, is the client's to
-- show and FactoryService's to decide.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Faces = require(ReplicatedStorage.Shared.Faces)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)

local FactoryConsole = {}

local DARK = Color3.fromRGB(52, 48, 46)
-- At the back of the yard, facing whoever walks in from the street or stands in
-- the capture ring.
-- They leave the middle free for what comes out of the hall.
local SIDE = 18
local FORWARD = 9
-- The middle of somebody who has just landed there, over the middle of the yard.
local STANDING = 3.6
-- Above the paint of the helipad it can overlap.
local RING_HEIGHT = 0.5

local function part(
	parent: Instance,
	size: Vector3,
	frame: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local created = Instance.new("Part")
	created.Size = size
	created.CFrame = frame
	created.Color = color
	created.Material = material
	created.Anchored = true
	created.CanCollide = false
	created.CanTouch = false
	created.CanQuery = false
	created.Parent = parent
	return created
end

local function stand(
	parent: Instance,
	frame: CFrame,
	page: string,
	cityId: string,
	title: string,
	action: string,
	glow: Color3
)
	local model = Instance.new("Model")
	model.Name = `{page}Console`
	model:SetAttribute(UnitContract.ConsolePage, page)
	model:SetAttribute("HomeCityId", cityId)
	PropPieces.PlaceLit("Stand", frame, model, glow)
	-- Solid where the model is, in plain blocks.
	local base = part(
		model,
		Vector3.new(7, 0.9, 4.4),
		frame * CFrame.new(0, 0.45, 0),
		DARK,
		Enum.Material.Metal
	)
	base.CanCollide = true
	base.Transparency = 1
	local column = part(
		model,
		Vector3.new(3.4, 4, 1.4),
		frame * CFrame.new(0, 2.6, 0.3),
		DARK,
		Enum.Material.Metal
	)
	column.CanCollide = true
	column.Transparency = 1
	-- Leaning back with the model's own frame.
	local tilt = frame * CFrame.new(0, 5.3, 0) * CFrame.Angles(math.rad(16), 0, 0)
	local screen = part(
		model,
		Vector3.new(7.4, 4, 0.14),
		tilt * CFrame.new(0, 0, -0.34),
		Color3.fromRGB(21, 16, 14),
		Enum.Material.SmoothPlastic
	)
	screen.Name = "Screen"
	-- It says what it is from both sides, since people come at it from anywhere.
	local rear = part(
		model,
		Vector3.new(7.4, 4, 0.14),
		tilt * CFrame.new(0, 0, 0.34) * CFrame.Angles(0, math.pi, 0),
		screen.Color,
		Enum.Material.SmoothPlastic
	)
	for _, side in { screen, rear } do
		local surface = Instance.new("SurfaceGui")
		surface.Face = Enum.NormalId.Front
		surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		surface.PixelsPerStud = 42
		surface.LightInfluence = 0
		surface.MaxDistance = 140
		surface.Parent = side
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(0.9, 0.8)
		label.Position = UDim2.fromScale(0.05, 0.1)
		label.FontFace = Faces.Plate
		label.Text = title
		label.TextColor3 = glow
		label.TextScaled = true
		label.TextWrapped = true
		label.Parent = surface
	end
	-- Where to stand, in the same colour as the screen.
	local ring = part(
		model,
		Vector3.new(0.16, 9, 9),
		frame * CFrame.new(0, RING_HEIGHT, -5.5) * CFrame.Angles(0, 0, math.pi / 2),
		glow,
		Enum.Material.Neon
	)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = 0.72
	ring.CastShadow = false

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "ConsolePrompt"
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ObjectText = "Factory"
	prompt.ActionText = action
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = UnitContract.ConsoleReach
	prompt.RequiresLineOfSight = false
	-- The commander whose factory this is turns it on for themselves.
	prompt.Enabled = false
	prompt.Parent = screen
	model.PrimaryPart = base
	model.Parent = parent
	CollectionService:AddTag(model, UnitContract.ConsoleTag)
	return base.Position + Vector3.new(0, 3, 0)
end

-- What GuideRules calls them: the blue stand and the yellow stand.
local BLUE, YELLOW = Color3.fromRGB(40, 150, 255), Color3.fromRGB(255, 200, 10)

-- In a yard, where a commander starts a round: before the vehicle stand and near enough to press
-- its button, looking past it at the hall that is building their tank. `others` have started
-- there before them.
function FactoryConsole.InFront(yard: BasePart, others: number): CFrame
	local spot = yard.CFrame * CFrame.new(SIDE - 5 - others % 4 * 5, STANDING, FORWARD - 14)
	local stands = yard.CFrame * CFrame.new(SIDE, 0, FORWARD)
	return CFrame.lookAt(
		spot.Position,
		Vector3.new(stands.Position.X, spot.Position.Y, stands.Position.Z)
	)
end

-- Returns where the console and the vehicle station are.
function FactoryConsole.Build(factory: Model, yard: BasePart?, cityId: string): (Vector3, Vector3)
	local middle = if yard then yard.CFrame else factory:GetPivot()
	local console = stand(
		factory,
		middle * CFrame.new(-SIDE, -0.6, FORWARD),
		UnitContract.Page.Units,
		cityId,
		"BUY UNITS & WEAPONS",
		"Buy units & weapons",
		BLUE
	)
	local station = stand(
		factory,
		middle * CFrame.new(SIDE, -0.6, FORWARD),
		UnitContract.Page.Drive,
		cityId,
		"DRIVE A VEHICLE",
		"Get in a vehicle",
		YELLOW
	)
	return console, station
end

return table.freeze(FactoryConsole)
