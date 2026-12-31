--!strict

-- The sign over a building that is worth going to: a yellow box on legs above the roof of the
-- hall, with its name on every side, high enough to be read over the houses from the other end
-- of the city.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Faces = require(ReplicatedStorage.Shared.Faces)
local Look = require(script.Parent.Parent.Look)

local BOX = Vector3.new(30, 11, 30)
local LEG = 1.6
local LEGS = {
	Vector3.new(-1, 0, -0.45),
	Vector3.new(1, 0, -0.45),
	Vector3.new(-1, 0, 0.45),
	Vector3.new(1, 0, 0.45),
}
local SIDES = {
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
}
local STEEL = Color3.fromRGB(74, 70, 68)

export type Kind = {
	words: string,
	icon: string,
	-- How wide the hall is, and from the ground at it to the roof and to the middle of the box.
	width: number,
	roof: number,
	height: number,
}

local BuildingSign = {}

BuildingSign.Factory = table.freeze({
	words = "FACTORY",
	icon = "Factory",
	width = 74,
	roof = 30,
	height = 56,
}) :: Kind
BuildingSign.Airbase = table.freeze({
	words = "AIRBASE",
	icon = "Strike",
	width = 96,
	roof = 33,
	height = 62,
}) :: Kind

local function solid(size: Vector3, frame: CFrame, color: Color3, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Metal
	part.Color = color
	part.Size = size
	part.CFrame = frame
	part.Parent = parent
	return part
end

local function write(box: Part, side: Enum.NormalId, kind: Kind)
	local gui = Instance.new("SurfaceGui")
	gui.Name = side.Name
	gui.Face = side
	-- Letters stop growing at 100 pixels, so the canvas is small.
	gui.CanvasSize = Vector2.new(420, 154)
	gui.LightInfluence = 0
	gui.Parent = box
	local plate = Instance.new("Frame")
	plate.BorderSizePixel = 0
	plate.BackgroundColor3 = Look.Color.Yellow
	plate.Size = UDim2.fromScale(1, 1)
	plate.Parent = gui
	-- The same stripe above and below, so that it reads as a painted sign and not as a screen.
	for _, y in { 0, 0.92 } do
		local stripe = Instance.new("Frame")
		stripe.BorderSizePixel = 0
		stripe.BackgroundColor3 = Look.Color.Ink
		stripe.Position = UDim2.fromScale(0, y)
		stripe.Size = UDim2.fromScale(1, 0.08)
		stripe.Parent = plate
	end
	local icon = Look.Icon(plate, kind.icon, 92, Look.Color.Ink)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(0, 14, 0.5, 0)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.new(0, 116, 0.5, 0)
	label.Size = UDim2.new(1, -132, 0.72, 0)
	label.FontFace = Faces.Plate
	label.Text = kind.words
	label.TextColor3 = Look.Color.Ink
	label.TextScaled = true
	label.Parent = plate
end

-- `hall` is the frame of the building on the ground, and `wide` how much bigger than usual it is.
function BuildingSign.Build(kind: Kind, hall: CFrame, wide: number, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = "BuildingSign"
	local length = kind.height - kind.roof
	for _, leg in LEGS do
		local at = Vector3.new(
			leg.X * math.min(BOX.X * 0.45, kind.width * wide * 0.4),
			kind.roof + length / 2,
			leg.Z * BOX.Z * 0.8
		)
		solid(Vector3.new(LEG, length, LEG), hall * CFrame.new(at), STEEL, model)
	end
	local box = solid(BOX, hall * CFrame.new(0, kind.height, 0), Look.Color.Yellow, model)
	for _, side in SIDES do
		write(box, side, kind)
	end
	model.Parent = parent
	return model
end

return table.freeze(BuildingSign)
