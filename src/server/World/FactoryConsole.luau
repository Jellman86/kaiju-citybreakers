--!strict

-- The stands that something is bought at. Two in a factory yard: one to order units and weapons
-- at, one to climb into a vehicle at. Which of them works, and for whom, is the client's to
-- show and FactoryService's to decide. And one at an airbase, to climb into a jet at
-- (JetService).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Faces = require(ReplicatedStorage.Shared.Faces)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)

local FactoryConsole = {}

export type Look = {
	name: string,
	title: string,
	glow: Color3,
	prompt: string,
	object: string,
	action: string,
	reach: number,
	-- With a small line under the title, which can change.
	hasNote: boolean?,
}
export type Stand = {
	model: Model,
	prompt: ProximityPrompt,
	-- Where to stand, in the same colour as the screen.
	ring: BasePart,
	-- What somebody's distance to it is measured from.
	place: Vector3,
	-- One on each side.
	notes: { TextLabel },
}

local DARK = Color3.fromRGB(52, 48, 46)
-- At the back of the yard, facing whoever walks in from the street or stands in
-- the capture ring.
-- They leave the middle free for what comes out of the hall.
local SIDE = 18
local FORWARD = 9
-- Above the paint of the helipad it can overlap.
local RING_HEIGHT = 0.5
FactoryConsole.RingClear = 0.72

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

local function write(parent: Instance, text: string, color: Color3, top: number, height: number)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.9, height)
	label.Position = UDim2.fromScale(0.05, top)
	label.FontFace = Faces.Plate
	label.Text = text
	label.TextColor3 = color
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = parent
	return label
end

-- On the ground at `frame`, and read from the side it faces.
function FactoryConsole.Stand(parent: Instance, frame: CFrame, look: Look): Stand
	local model = Instance.new("Model")
	model.Name = look.name
	PropPieces.PlaceLit("Stand", frame, model, look.glow)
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
	local notes = {} :: { TextLabel }
	for _, side in { screen, rear } do
		local surface = Instance.new("SurfaceGui")
		surface.Face = Enum.NormalId.Front
		surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		surface.PixelsPerStud = 42
		surface.LightInfluence = 0
		surface.MaxDistance = 140
		surface.Parent = side
		write(surface, look.title, look.glow, 0.1, if look.hasNote then 0.5 else 0.8)
		if look.hasNote then
			table.insert(notes, write(surface, "", Color3.new(1, 1, 1), 0.66, 0.24))
		end
	end
	local ring = part(
		model,
		Vector3.new(0.16, 9, 9),
		frame * CFrame.new(0, RING_HEIGHT, -5.5) * CFrame.Angles(0, 0, math.pi / 2),
		look.glow,
		Enum.Material.Neon
	)
	ring.Shape = Enum.PartType.Cylinder
	ring.Transparency = FactoryConsole.RingClear
	ring.CastShadow = false

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = look.prompt
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ObjectText = look.object
	prompt.ActionText = look.action
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = look.reach
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = screen
	model.PrimaryPart = base
	model.Parent = parent
	return {
		model = model,
		prompt = prompt,
		ring = ring,
		place = base.Position + Vector3.new(0, 3, 0),
		notes = notes,
	}
end

-- What GuideRules calls them: the blue stand and the yellow stand. Yellow is for whatever
-- somebody drives or flies themselves.
local BLUE = Color3.fromRGB(40, 150, 255)
FactoryConsole.Yellow = Color3.fromRGB(255, 200, 10)

-- The commander whose factory this is turns its prompt on for themselves.
local function inYard(
	parent: Instance,
	frame: CFrame,
	page: string,
	cityId: string,
	title: string,
	action: string,
	glow: Color3
): Vector3
	local stand = FactoryConsole.Stand(parent, frame, {
		name = `{page}Console`,
		title = title,
		glow = glow,
		prompt = "ConsolePrompt",
		object = "Factory",
		action = action,
		reach = UnitContract.ConsoleReach,
	})
	stand.model:SetAttribute(UnitContract.ConsolePage, page)
	stand.model:SetAttribute("HomeCityId", cityId)
	CollectionService:AddTag(stand.model, UnitContract.ConsoleTag)
	return stand.place
end

-- Returns where the console and the vehicle station are.
function FactoryConsole.Build(factory: Model, yard: BasePart?, cityId: string): (Vector3, Vector3)
	local middle = if yard then yard.CFrame else factory:GetPivot()
	local console = inYard(
		factory,
		middle * CFrame.new(-SIDE, -0.6, FORWARD),
		UnitContract.Page.Units,
		cityId,
		"BUY UNITS & WEAPONS",
		"Buy units & weapons",
		BLUE
	)
	local station = inYard(
		factory,
		middle * CFrame.new(SIDE, -0.6, FORWARD),
		UnitContract.Page.Drive,
		cityId,
		"DRIVE A VEHICLE",
		"Get in a vehicle",
		FactoryConsole.Yellow
	)
	return console, station
end

return table.freeze(FactoryConsole)
