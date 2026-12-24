--!strict

-- The parts of the command deck that a new player uses: the pads to pick a side
-- on, the picture boards that say how each side is played, and the big button that
-- opens the tutorial.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local RolePads = require(ReplicatedStorage.Shared.RolePads)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)

local OverlookPads = {}

local INK = Color3.fromRGB(14, 20, 32)
local PAPER = Color3.fromRGB(240, 246, 255)
local MUTED = Color3.fromRGB(184, 198, 216)
local AMBER = Color3.fromRGB(255, 186, 62)

local PAD_SIDE = 22
local BOARD_SCALE = 1.2

local function block(parent: Instance, name: string, size: Vector3, frame: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Transparency = 1
	part.Anchored = true
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function text(
	parent: Instance,
	words: string,
	font: Enum.Font,
	color: Color3,
	position: UDim2,
	size: UDim2,
	most: number
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Font = font
	label.Text = words
	label.TextColor3 = color
	label.TextScaled = true
	label.TextWrapped = true
	label.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = most
	limit.Parent = label
	return label
end

-- Hangs in the air above something, facing whoever looks at it.
local function sign(
	parent: Instance,
	at: CFrame,
	width: number,
	words: string,
	detail: string,
	color: Color3
)
	local holder = block(parent, "SignHolder", Vector3.one, at)
	holder.CanCollide = false
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromScale(width, width * 0.4)
	gui.LightInfluence = 0
	gui.MaxDistance = 160
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	text(gui, words, Enum.Font.GothamBlack, color, UDim2.new(), UDim2.fromScale(1, 0.38), 200)
	text(
		gui,
		detail,
		Enum.Font.GothamBold,
		PAPER,
		UDim2.fromScale(0, 0.39),
		UDim2.fromScale(1, 0.34),
		200
	)
	local who = text(
		gui,
		"",
		Enum.Font.GothamBlack,
		AMBER,
		UDim2.fromScale(0, 0.75),
		UDim2.fromScale(1, 0.23),
		200
	)
	who.Name = "Who"
	for _, label in gui:GetChildren() do
		if label:IsA("TextLabel") then
			label.TextStrokeColor3 = INK
			label.TextStrokeTransparency = 0.25
		end
	end
	gui.Parent = holder
end

local function buildPad(folder: Instance, pad: RolePads.Pad, frame: CFrame)
	local model = Instance.new("Model")
	model.Name = `RolePad_{pad.id}`
	model:SetAttribute(RolePads.IdAttribute, pad.id)
	PropPieces.PlaceLit("RolePad", frame, model, pad.accent, RolePads.Scale)
	-- One step up, and a floor to stand on.
	local size = RolePads.Radius * 2
	local floor = block(
		model,
		"Floor",
		Vector3.new(0.88, size * 0.94, size * 0.94),
		frame * CFrame.new(0, 0.44, 0) * CFrame.Angles(0, 0, math.pi / 2)
	)
	floor.Shape = Enum.PartType.Cylinder
	-- The middle one hangs lower, clear of the card at the top of the screen.
	local height = if pad.kaijuId then 8 else 5
	sign(model, frame * CFrame.new(0, height, 0), 12, pad.name, pad.detail, pad.accent)
	model.PrimaryPart = floor
	model.Parent = folder
	CollectionService:AddTag(model, RolePads.Tag)
end

-- Three pictures with a line each, big enough to read from a few steps away.
local function buildBoard(folder: Instance, side: TutorialRules.Side, frame: CFrame)
	local accent = TutorialRules.Accent[side]
	local model = Instance.new("Model")
	model.Name = `{side}Board`
	PropPieces.PlaceLit("InfoBoard", frame, model, accent, BOARD_SCALE)
	block(
		model,
		"Solid",
		Vector3.new(17.6, 13, 1.6) * BOARD_SCALE,
		frame * CFrame.new(0, 6.5 * BOARD_SCALE, 0.3)
	)
	local screen = block(
		model,
		"Screen",
		Vector3.new(16, 9, 0.1) * BOARD_SCALE,
		frame * CFrame.new(Vector3.new(0, 7.6, -0.22) * BOARD_SCALE)
	)
	screen.CanCollide = false
	screen.Transparency = 0
	screen.Color = INK
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Pictures"
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(1600, 900)
	gui.LightInfluence = 0
	gui.MaxDistance = 130
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	text(
		gui,
		TutorialRules.Title[side],
		Enum.Font.GothamBlack,
		accent,
		UDim2.fromOffset(40, 24),
		UDim2.fromOffset(1520, 130),
		120
	)
	local pages = TutorialRules.Pages(side, "Keyboard")
	for index = 1, TutorialRules.BoardPages do
		local page = pages[index]
		local x = 40 + (index - 1) * 512
		local picture = Instance.new("ImageLabel")
		picture.Position = UDim2.fromOffset(x, 178)
		picture.Size = UDim2.fromOffset(496, 372)
		picture.BackgroundColor3 = accent:Lerp(INK, 0.6)
		picture.BorderSizePixel = 0
		picture.ScaleType = Enum.ScaleType.Crop
		picture.Image = page.image
		picture.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 22)
		corner.Parent = picture
		local badge = text(
			picture,
			tostring(index),
			Enum.Font.GothamBlack,
			INK,
			UDim2.fromOffset(16, 16),
			UDim2.fromOffset(92, 92),
			70
		)
		badge.BackgroundTransparency = 0
		badge.BackgroundColor3 = accent
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = badge
		text(
			gui,
			page.title,
			Enum.Font.GothamBlack,
			PAPER,
			UDim2.fromOffset(x, 566),
			UDim2.fromOffset(496, 130),
			62
		)
		text(
			gui,
			page.short,
			Enum.Font.GothamBold,
			MUTED,
			UDim2.fromOffset(x, 704),
			UDim2.fromOffset(496, 160),
			58
		)
	end
	gui.Parent = screen
	model.Parent = folder
end

local function buildButton(folder: Instance, frame: CFrame)
	local model = Instance.new("Model")
	model.Name = "TutorialButton"
	PropPieces.Place("ButtonStand", frame, model)
	local cap = PropPieces.Place("ButtonStand_Cap", frame, model)
	cap.Name = "Cap"
	cap.Color = AMBER
	local solid = block(
		model,
		"Solid",
		Vector3.new(3.7, 4.6, 4.6),
		frame * CFrame.new(0, 1.85, 0) * CFrame.Angles(0, 0, math.pi / 2)
	)
	solid.Shape = Enum.PartType.Cylinder
	sign(model, frame * CFrame.new(0, 5.4, 0), 5.5, "HOW TO PLAY", "Press the big button", AMBER)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = RolePads.PromptName
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ObjectText = "Tutorial"
	prompt.ActionText = "How to play"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = RolePads.Reach
	prompt.RequiresLineOfSight = false
	prompt.Parent = solid
	model.PrimaryPart = solid
	model.Parent = folder
	CollectionService:AddTag(model, RolePads.ButtonTag)
end

-- `deck` is the middle of the deck's top, with arrivals towards +Z looking to -Z.
-- Returns where each pad is, by its id.
function OverlookPads.Build(folder: Instance, deck: CFrame): { [string]: Vector3 }
	local places = {} :: { [string]: Vector3 }
	local kaiju = 0
	for _, pad in RolePads.List do
		local at: Vector3
		if pad.kaijuId then
			-- In front of its statue.
			kaiju += 1
			at = Vector3.new(if kaiju % 2 == 1 then -PAD_SIDE else PAD_SIDE, 0, -4)
		else
			at = Vector3.new(0, 0, -6.5)
			PropPieces.PlaceLit(
				"Jetpack",
				deck * CFrame.new(0, 6.6, -15.5) * CFrame.Angles(0, math.pi, 0),
				folder,
				pad.accent,
				3.2
			).Name =
				"CommanderPack"
		end
		local frame = deck * CFrame.new(at)
		buildPad(folder, pad, frame)
		places[pad.id] = frame.Position
	end
	local function facing(x: number, z: number): CFrame
		return CFrame.lookAt(deck * Vector3.new(x, 0, z), deck * Vector3.new(0, 0, z + 8))
	end
	buildBoard(folder, "Kaiju", facing(-49, -10))
	buildBoard(folder, "Commander", facing(-49, 13))
	buildButton(folder, deck * CFrame.new(-6.7, 0, 9))
	return places
end

return table.freeze(OverlookPads)
