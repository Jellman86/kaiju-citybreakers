--!strict

-- Builds the lobby: a carrier in the sky with a place for everything. You arrive at
-- the back, facing the pad that starts a game. How to play is beside you, the kaiju
-- stand either side of the gate, the battle is on the big screen to the left, and the
-- glass deck to the right looks down on the city.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Faces = require(ReplicatedStorage.Shared.Faces)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)

export type Deck = {
	model: Model,
	spawn: BasePart,
	-- The middle of the pad that starts a game.
	pad: Vector3,
	-- Where each statue's feet go, in the order of the roster.
	plinths: { CFrame },
}

local LobbyDeck = {}

local rgb = Color3.fromRGB
local STEEL, DARK, HULL = rgb(122, 120, 116), rgb(74, 71, 68), rgb(54, 50, 48)
local RAIL, PALE = rgb(196, 204, 214), rgb(226, 230, 234)
-- The paint of the screens (client/Look), so that the deck belongs to the same game.
local RED, YELLOW = rgb(244, 58, 44), rgb(255, 200, 10)
local INK, PAPER, MUTED = rgb(21, 16, 14), rgb(255, 241, 214), rgb(196, 184, 170)

-- The main deck and, on its right, the glass one. Lengths are X, then Z.
local THICK = 4
local HALF_X, HALF_Z = 95, 65
local WING_LENGTH = 44
local WING_HALF_Z = 30
local WING_MIDDLE_Z = -4
local RAIL_HEIGHT = 3.7

local ARRIVAL = Vector3.new(0, 0, 44)
local PAD = Vector3.new(0, 0, -6)
local PAD_SCALE = 1.3
local PLINTHS = table.freeze({
	Vector3.new(-32, 0, -46),
	Vector3.new(32, 0, -46),
	Vector3.new(-66, 0, -48),
	Vector3.new(66, 0, -48),
})
local PLINTH_HEIGHT = 3
local BOARD_SCALE = 1.2

type Builder = {
	model: Model,
	frame: CFrame,
}

local function part(
	build: Builder,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	collide: boolean?
): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.CFrame = build.frame * offset
	made.Color = color
	made.Material = material
	made.Anchored = true
	made.CanCollide = collide == true
	made.CanTouch = false
	made.CanQuery = false
	made.CastShadow = false
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Parent = build.model
	return made
end

-- Stops people walking through a model, whose own mesh stops nothing.
local function solid(build: Builder, size: Vector3, offset: CFrame): Part
	local made = part(build, "Solid", size, offset, STEEL, Enum.Material.SmoothPlastic, true)
	made.Transparency = 1
	return made
end

local function disc(
	build: Builder,
	name: string,
	diameter: number,
	height: number,
	position: Vector3,
	color: Color3,
	material: Enum.Material,
	collide: boolean?
): Part
	local made = part(
		build,
		name,
		Vector3.new(height, diameter, diameter),
		CFrame.new(position) * CFrame.Angles(0, 0, math.pi / 2),
		color,
		material,
		collide
	)
	made.Shape = Enum.PartType.Cylinder
	return made
end

-- A frame on the deck at `at`, looking towards `towards`.
local function facing(at: Vector3, towards: Vector3): CFrame
	return CFrame.lookAt(at, Vector3.new(towards.X, at.Y, towards.Z))
end

local function text(
	parent: Instance,
	words: string,
	face: Font,
	color: Color3,
	position: UDim2,
	size: UDim2,
	most: number
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.FontFace = face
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
	local holder = Instance.new("Attachment")
	holder.Name = "SignHolder"
	holder.Parent = parent
	holder.WorldCFrame = at
	local gui = Instance.new("BillboardGui")
	gui.Name = "Sign"
	gui.Size = UDim2.fromScale(width, width * 0.32)
	gui.LightInfluence = 0
	gui.MaxDistance = 150
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	text(gui, words, Faces.Shout, color, UDim2.new(), UDim2.fromScale(1, 0.55), 200)
	text(gui, detail, Faces.Body, PAPER, UDim2.fromScale(0, 0.57), UDim2.fromScale(1, 0.4), 200)
	for _, label in gui:GetChildren() do
		if label:IsA("TextLabel") then
			label.TextStrokeColor3 = INK
			label.TextStrokeTransparency = 0.25
		end
	end
	gui.Parent = holder
end

local function prompt(
	parent: Instance,
	object: string,
	action: string,
	run: string,
	reach: number
): ProximityPrompt
	local made = Instance.new("ProximityPrompt")
	made.Name = LobbyContract.PromptName
	made.Style = Enum.ProximityPromptStyle.Custom
	made.ObjectText = object
	made.ActionText = action
	made.KeyboardKeyCode = Enum.KeyCode.E
	made.GamepadKeyCode = Enum.KeyCode.ButtonX
	made.HoldDuration = 0
	made.MaxActivationDistance = reach
	made.RequiresLineOfSight = false
	made:SetAttribute("Does", run)
	made.Parent = parent
	return made
end

-- Solid to walk into, open to look through. From and to are on the deck's edge.
local function rail(build: Builder, from: Vector3, to: Vector3)
	local along = to - from
	local middle = CFrame.lookAt((from + to) / 2, to)
	local length = along.Magnitude
	local barrier = solid(build, Vector3.new(1, 8, length), middle * CFrame.new(0, 4, 0))
	barrier.Name = "RailBarrier"
	for _, height in { 1.9, 3.5 } do
		part(
			build,
			"RailBar",
			Vector3.new(0.3, 0.3, length),
			middle * CFrame.new(0, height, 0),
			RAIL,
			Enum.Material.Metal
		)
	end
	local posts = math.max(1, math.round(length / 10))
	for index = 0, posts do
		part(
			build,
			"RailPost",
			Vector3.new(0.6, RAIL_HEIGHT, 0.6),
			middle * CFrame.new(0, RAIL_HEIGHT / 2, -length / 2 + index * length / posts),
			DARK,
			Enum.Material.Metal
		)
	end
end

local function buildHull(build: Builder)
	part(
		build,
		"DeckFloor",
		Vector3.new(HALF_X * 2, THICK, HALF_Z * 2),
		CFrame.new(0, -THICK / 2, 0),
		STEEL,
		Enum.Material.DiamondPlate,
		true
	).CastShadow =
		true
	part(
		build,
		"HullUpper",
		Vector3.new(HALF_X * 2 - 10, 8, HALF_Z * 2 - 10),
		CFrame.new(0, -THICK - 4, 0),
		DARK,
		Enum.Material.Metal
	)
	part(
		build,
		"HullLower",
		Vector3.new(HALF_X * 1.3, 10, HALF_Z * 1.2),
		CFrame.new(0, -THICK - 13, 0),
		HULL,
		Enum.Material.Metal
	)
	part(
		build,
		"HullKeel",
		Vector3.new(HALF_X * 0.7, 5, HALF_Z * 0.6),
		CFrame.new(0, -THICK - 20, 0),
		YELLOW,
		Enum.Material.Neon
	)
	for _, side in { -1, 1 } do
		for _, finish in { -1, 1 } do
			local corner = Vector3.new(side * (HALF_X - 24), -7, finish * (HALF_Z + 19))
			part(
				build,
				"RotorArm",
				Vector3.new(10, 4, 26),
				CFrame.new(side * (HALF_X - 24), -7, finish * (HALF_Z + 4)),
				DARK,
				Enum.Material.Metal
			)
			disc(build, "RotorDuct", 36, 8, corner, STEEL, Enum.Material.Metal)
			disc(build, "RotorWell", 30, 8.4, corner, INK, Enum.Material.SmoothPlastic)
			disc(build, "RotorGlow", 22, 8.8, corner, YELLOW, Enum.Material.Neon)
			disc(build, "RotorHub", 8, 10, corner, YELLOW, Enum.Material.Metal)
		end
	end
	-- The glass deck, in a steel frame.
	local wing = Vector3.new(HALF_X + WING_LENGTH / 2, 0, WING_MIDDLE_Z)
	part(
		build,
		"GlassFloor",
		Vector3.new(WING_LENGTH, 1, WING_HALF_Z * 2),
		CFrame.new(wing + Vector3.new(0, -0.5, 0)),
		rgb(150, 214, 232),
		Enum.Material.Glass,
		true
	).Transparency =
		0.62
	for index = 0, 4 do
		part(
			build,
			"GlassBeam",
			Vector3.new(1.2, 1.8, WING_HALF_Z * 2),
			CFrame.new(HALF_X + index * WING_LENGTH / 4, -1.2, WING_MIDDLE_Z),
			DARK,
			Enum.Material.Metal
		)
	end
	for _, side in { -1, 0, 1 } do
		part(
			build,
			"GlassBeam",
			Vector3.new(WING_LENGTH, 1.8, 1.2),
			CFrame.new(wing + Vector3.new(0, -1.2, side * WING_HALF_Z)),
			DARK,
			Enum.Material.Metal
		)
	end

	local left, right, back, front = -HALF_X, HALF_X, HALF_Z, -HALF_Z
	local wingNear, wingFar = WING_MIDDLE_Z + WING_HALF_Z, WING_MIDDLE_Z - WING_HALF_Z
	local out = HALF_X + WING_LENGTH
	local function corner(x: number, z: number): Vector3
		return Vector3.new(x, 0, z)
	end
	rail(build, corner(left, back), corner(right, back))
	rail(build, corner(left, front), corner(right, front))
	rail(build, corner(left, front), corner(left, back))
	rail(build, corner(right, front), corner(right, wingFar))
	rail(build, corner(right, wingNear), corner(right, back))
	rail(build, corner(right, wingFar), corner(out, wingFar))
	rail(build, corner(right, wingNear), corner(out, wingNear))
	rail(build, corner(out, wingFar), corner(out, wingNear))
	for _, side in { -1, 1 } do
		part(
			build,
			"SafetyLine",
			Vector3.new(HALF_X * 2 - 10, 0.12, 1),
			CFrame.new(0, 0.06, side * (HALF_Z - 5)),
			YELLOW,
			Enum.Material.SmoothPlastic
		)
	end
end

-- Where the crew sit, in the back corner, with a mast that shows the deck from afar.
local function buildBridge(build: Builder)
	local at = Vector3.new(78, 0, 49)
	part(
		build,
		"BridgeBase",
		Vector3.new(24, 14, 22),
		CFrame.new(at + Vector3.new(0, 7, 0)),
		rgb(122, 132, 146),
		Enum.Material.Metal,
		true
	).CastShadow =
		true
	part(
		build,
		"BridgeGlass",
		Vector3.new(24.6, 4.4, 22.6),
		CFrame.new(at + Vector3.new(0, 10.6, 0)),
		rgb(52, 92, 118),
		Enum.Material.Glass
	)
	part(
		build,
		"BridgeRoof",
		Vector3.new(27, 1.6, 25),
		CFrame.new(at + Vector3.new(0, 14.8, 0)),
		DARK,
		Enum.Material.Metal
	)
	part(
		build,
		"Mast",
		Vector3.new(1, 24, 1),
		CFrame.new(at + Vector3.new(4, 27, 0)),
		STEEL,
		Enum.Material.Metal
	)
	part(
		build,
		"MastLight",
		Vector3.new(1.8, 1.8, 1.8),
		CFrame.new(at + Vector3.new(4, 39, 0)),
		rgb(214, 48, 44),
		Enum.Material.Neon
	)
	disc(build, "Radar", 9, 0.9, at + Vector3.new(-6, 17.4, 0), RAIL, Enum.Material.Metal)
	for index, crate in
		{
			{ Vector3.new(58, 2.5, 57), 5 },
			{ Vector3.new(52, 2, 58), 4 },
			{ Vector3.new(57.4, 6.6, 57), 3.2 },
		} :: { { any } }
	do
		local edge: number = crate[2]
		part(
			build,
			"Crate",
			Vector3.new(edge, edge, edge),
			CFrame.new(crate[1] :: Vector3) * CFrame.Angles(0, index * 0.6, 0),
			if index % 2 == 0 then rgb(94, 110, 74) else rgb(150, 116, 62),
			Enum.Material.WoodPlanks,
			true
		)
	end
end

local function buildArrival(build: Builder): BasePart
	disc(
		build,
		"ArrivalRing",
		21,
		0.14,
		ARRIVAL + Vector3.new(0, 0.07, 0),
		PALE,
		Enum.Material.SmoothPlastic
	)
	disc(
		build,
		"ArrivalPad",
		19,
		0.18,
		ARRIVAL + Vector3.new(0, 0.09, 0),
		DARK,
		Enum.Material.Concrete
	)
	-- Lights in the floor lead from here to the pad.
	for index = 0, 3 do
		for _, side in { -1, 1 } do
			part(
				build,
				"Chevron",
				Vector3.new(5, 0.14, 1.3),
				CFrame.new(side * 1.6, 0.07, 29 - index * 6)
					* CFrame.Angles(0, side * math.rad(-38), 0),
				YELLOW,
				Enum.Material.Neon
			)
		end
	end
	local spawnPart = part(
		build,
		"LobbySpawn",
		Vector3.new(16, 0.5, 16),
		facing(ARRIVAL + Vector3.new(0, 0.25, 0), PAD),
		DARK,
		Enum.Material.SmoothPlastic
	)
	spawnPart.Transparency = 1
	return spawnPart
end

-- The pad that opens the chooser, under a gate that says so.
local function buildPlay(build: Builder)
	local model = Instance.new("Model")
	model.Name = "PlayPad"
	model.Parent = build.model
	PropPieces.PlaceLit("RolePad", build.frame * CFrame.new(PAD), model, YELLOW, PAD_SCALE)
	local size = LobbyContract.PadRadius * 2
	local floor = disc(
		build,
		"Floor",
		size * 0.94,
		1.43,
		PAD + Vector3.new(0, 0.715, 0),
		DARK,
		Enum.Material.Metal,
		true
	)
	floor.Transparency = 1
	floor.Parent = model
	model.PrimaryPart = floor

	local gate = CFrame.new(PAD + Vector3.new(0, 0, -17)) * CFrame.Angles(0, math.pi, 0)
	PropPieces.PlaceLit("PlayGate", build.frame * gate, model, RED)
	for _, side in { -1, 1 } do
		solid(build, Vector3.new(6, 20, 7), gate * CFrame.new(side * 13, 10, 0))
	end
	local screen = part(
		build,
		"PlaySign",
		Vector3.new(17, 4.8, 0.1),
		gate * CFrame.new(0, 17, -0.42),
		INK,
		Enum.Material.SmoothPlastic
	)
	screen.Parent = model
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Sign"
	gui.Face = Enum.NormalId.Front
	-- Letters stop growing at 100 pixels, so the canvas is small.
	gui.CanvasSize = Vector2.new(425, 120)
	gui.LightInfluence = 0
	gui.Parent = screen
	local big =
		text(gui, "PLAY", Faces.Shout, PAPER, UDim2.fromOffset(0, 2), UDim2.new(1, 0, 0, 82), 100)
	big.Name = "Big"
	local small = text(
		gui,
		"STEP ON THE PAD",
		Faces.Shout,
		YELLOW,
		UDim2.fromOffset(0, 84),
		UDim2.new(1, 0, 0, 30),
		28
	)
	small.Name = "Small"
	CollectionService:AddTag(model, LobbyContract.PadTag)
end

-- Three pictures with a line each, big enough to read from a few steps away.
local function buildBoard(build: Builder, side: TutorialRules.Side, at: Vector3, towards: Vector3)
	local accent = TutorialRules.Accent[side]
	local offset = facing(at, towards)
	PropPieces.PlaceLit("InfoBoard", build.frame * offset, build.model, accent, BOARD_SCALE)
	solid(
		build,
		Vector3.new(17.6, 13, 1.6) * BOARD_SCALE,
		offset * CFrame.new(0, 6.5 * BOARD_SCALE, 0.3)
	)
	local screen = part(
		build,
		`{side}Board`,
		Vector3.new(16, 9, 0.1) * BOARD_SCALE,
		offset * CFrame.new(Vector3.new(0, 7.6, -0.22) * BOARD_SCALE),
		INK,
		Enum.Material.SmoothPlastic
	)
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
		Faces.Shout,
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
			Faces.Shout,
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
			Faces.Shout,
			PAPER,
			UDim2.fromOffset(x, 566),
			UDim2.fromOffset(496, 130),
			62
		)
		text(
			gui,
			page.short,
			Faces.Body,
			MUTED,
			UDim2.fromOffset(x, 704),
			UDim2.fromOffset(496, 160),
			58
		)
	end
	gui.Parent = screen
end

local function buildButton(build: Builder, at: Vector3)
	local model = Instance.new("Model")
	model.Name = "TutorialButton"
	model.Parent = build.model
	local frame = build.frame * CFrame.new(at)
	PropPieces.Place("ButtonStand", frame, model)
	local cap = PropPieces.Place("ButtonStand_Cap", frame, model)
	cap.Name = "Cap"
	cap.Color = YELLOW
	local post = disc(
		build,
		"Solid",
		4.6,
		3.7,
		at + Vector3.new(0, 1.85, 0),
		DARK,
		Enum.Material.Metal,
		true
	)
	post.Transparency = 1
	post.Parent = model
	model.PrimaryPart = post
	sign(post, frame * CFrame.new(0, 6, 0), 9, "HOW TO PLAY", "Press the big button", YELLOW)
	prompt(post, "Tutorial", "How to play", "Tutorial", LobbyContract.Reach)
	CollectionService:AddTag(model, LobbyContract.ButtonTag)
end

local function buildScopes(build: Builder)
	local edge = HALF_X + WING_LENGTH - 5
	for index = 1, 3 do
		local at = Vector3.new(edge, 0, WING_MIDDLE_Z + (index - 2) * 18)
		local offset = facing(at, at + Vector3.xAxis)
		local model = Instance.new("Model")
		model.Name = "ViewScope"
		model.Parent = build.model
		PropPieces.PlaceLit("ViewScope", build.frame * offset, model, rgb(150, 230, 255))
		local post =
			disc(build, "Solid", 3.6, 6, at + Vector3.new(0, 3, 0), DARK, Enum.Material.Metal, true)
		post.Transparency = 1
		post.Parent = model
		model.PrimaryPart = post
		prompt(post, "Scope", "Watch the battle", "Watch", 11)
		CollectionService:AddTag(model, LobbyContract.ScopeTag)
	end
	local above = part(
		build,
		"ScopeSign",
		Vector3.one,
		CFrame.new(edge, 11, WING_MIDDLE_Z),
		DARK,
		Enum.Material.SmoothPlastic
	)
	above.Transparency = 1
	sign(above, above.CFrame, 15, "WATCH THE BATTLE", "Look through a scope", YELLOW)
end

-- The live map of the battle. Clients draw what is on it.
local function buildScreen(build: Builder)
	local at = Vector3.new(-HALF_X + 14, 0, -4)
	local offset = facing(at, at + Vector3.xAxis)
	PropPieces.PlaceLit("BigScreen", build.frame * offset, build.model, RED)
	for _, side in { -1, 1 } do
		solid(build, Vector3.new(7, 20, 13), offset * CFrame.new(side * 19, 10, 4))
	end
	local screen = part(
		build,
		"BattleScreen",
		Vector3.new(60, 30, 0.1),
		offset * CFrame.new(0, 21, -0.1),
		INK,
		Enum.Material.SmoothPlastic
	)
	CollectionService:AddTag(screen, LobbyContract.ScreenTag)
end

local function buildComforts(build: Builder)
	local function sofa(at: Vector3, towards: Vector3)
		local offset = facing(at, towards)
		PropPieces.Place("DeckSofa", build.frame * offset, build.model)
		solid(build, Vector3.new(13.6, 2.1, 5), offset * CFrame.new(0, 1.05, 0))
		solid(build, Vector3.new(13.6, 4.2, 1.2), offset * CFrame.new(0, 2.1, 2.2))
	end
	local function planter(at: Vector3)
		PropPieces.Place("Planter", build.frame * CFrame.new(at), build.model)
		solid(build, Vector3.new(5, 5, 5), CFrame.new(at + Vector3.new(0, 2.5, 0)))
	end
	local function lamp(at: Vector3, towards: Vector3)
		local offset = facing(at, towards)
		PropPieces.PlaceLit("DeckLamp", build.frame * offset, build.model, rgb(255, 232, 186))
		solid(build, Vector3.new(1.6, 12, 1.6), offset * CFrame.new(0, 6, 0))
	end
	-- Seats in front of the big screen, with room to walk behind them.
	for _, z in { -22, -4, 14 } do
		sofa(Vector3.new(-48, 0, z), Vector3.new(-80, 0, z))
	end
	planter(Vector3.new(-48, 0, -13))
	planter(Vector3.new(-48, 0, 5))
	-- And two on the glass, looking out.
	for _, z in { WING_MIDDLE_Z - 14, WING_MIDDLE_Z + 14 } do
		sofa(Vector3.new(HALF_X + 14, 0, z), Vector3.new(HALF_X + 40, 0, z))
	end
	planter(Vector3.new(HALF_X - 6, 0, WING_MIDDLE_Z + WING_HALF_Z + 6))
	planter(Vector3.new(HALF_X - 6, 0, WING_MIDDLE_Z - WING_HALF_Z - 6))
	planter(Vector3.new(-24, 0, 58))
	planter(Vector3.new(24, 0, 58))
	for _, side in { -1, 1 } do
		lamp(Vector3.new(side * 49, 0, -61), Vector3.new(side * 49, 0, -40))
		lamp(Vector3.new(side * 60, 0, 58), Vector3.new(side * 60, 0, 0))
	end
end

local function buildPlinths(build: Builder): { CFrame }
	local feet = {}
	for index, kind in KaijuRoster.Order do
		local at = PLINTHS[index]
		local offset = facing(at, ARRIVAL)
		disc(build, "PlinthBase", 30, 1.8, at + Vector3.new(0, 0.9, 0), DARK, Enum.Material.Metal)
		disc(
			build,
			"PlinthGlow",
			27.4,
			0.4,
			at + Vector3.new(0, 1.9, 0),
			kind.accent,
			Enum.Material.Neon
		)
		disc(
			build,
			"PlinthTop",
			26,
			PLINTH_HEIGHT - 0.4,
			at + Vector3.new(0, PLINTH_HEIGHT / 2 + 0.2, 0),
			STEEL,
			Enum.Material.Slate
		)
		local block =
			disc(build, "Solid", 29, 14, at + Vector3.new(0, 7, 0), DARK, Enum.Material.Metal, true)
		block.Transparency = 1
		local plate = part(
			build,
			"PlinthPlate",
			Vector3.new(15, 3.6, 0.5),
			offset * CFrame.new(0, 1.9, -16.4) * CFrame.Angles(math.rad(-22), 0, 0),
			DARK,
			Enum.Material.Metal
		)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.CanvasSize = Vector2.new(600, 144)
		gui.LightInfluence = 0.3
		gui.Parent = plate
		text(
			gui,
			string.upper(kind.name),
			Faces.Shout,
			kind.accent,
			UDim2.fromOffset(0, 6),
			UDim2.new(1, 0, 0, 84),
			80
		)
		text(gui, kind.title, Faces.Body, PALE, UDim2.fromOffset(0, 90), UDim2.new(1, 0, 0, 46), 40)
		table.insert(feet, build.frame * offset * CFrame.new(0, PLINTH_HEIGHT + 0.1, 0))
	end
	return feet
end

-- A small brass plate on the rail at the back, for whoever goes looking.
local BRASS, SCREW = rgb(206, 164, 86), rgb(120, 92, 44)
local function buildPlaque(build: Builder)
	local offset = facing(Vector3.new(42, 0, HALF_Z - 0.7), Vector3.new(42, 0, 0))
		* CFrame.new(0, 2.75, 0)
		* CFrame.Angles(math.rad(-8), 0, 0)
	part(build, "PlaqueBack", Vector3.new(8.6, 2.9, 0.2), offset, DARK, Enum.Material.Metal)
	local face = offset * CFrame.new(0, 0, -0.14)
	local plate =
		part(build, "Plaque", Vector3.new(8.2, 2.5, 0.16), face, BRASS, Enum.Material.Metal)
	for _, x in { -3.8, 3.8 } do
		for _, y in { -0.95, 0.95 } do
			local at = face * CFrame.new(x, y, -0.1)
			part(build, "PlaqueScrew", Vector3.new(0.2, 0.2, 0.1), at, SCREW, Enum.Material.Metal)
		end
	end
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(656, 200)
	gui.LightInfluence = 0.5
	gui.Parent = plate
	local top =
		text(gui, "MADE BY", Faces.Body, INK, UDim2.fromOffset(0, 26), UDim2.new(1, 0, 0, 50), 46)
	local names = text(
		gui,
		"SCOTT, ALEXANDER AND EDWARD",
		Faces.Shout,
		INK,
		UDim2.fromOffset(40, 82),
		UDim2.new(1, -80, 0, 84),
		76
	)
	-- As it was asked for, in every language.
	top.AutoLocalize, names.AutoLocalize = false, false
end

-- `frame` is the middle of the deck's top. Arrivals look along it.
function LobbyDeck.Build(frame: CFrame): Deck
	local model = Instance.new("Model")
	model.Name = LobbyContract.FolderName
	-- Always there, however far away a player is looking.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local build: Builder = { model = model, frame = frame }
	buildHull(build)
	buildBridge(build)
	local spawnPart = buildArrival(build)
	buildPlay(build)
	buildBoard(build, "Kaiju", Vector3.new(-34, 0, 42), Vector3.new(0, 0, 36))
	buildBoard(build, "Commander", Vector3.new(34, 0, 42), Vector3.new(0, 0, 36))
	buildButton(build, Vector3.new(-25, 0, 25))
	buildScopes(build)
	buildScreen(build)
	buildComforts(build)
	buildPlaque(build)
	local plinths = buildPlinths(build)
	model.Parent = workspace
	return {
		model = model,
		spawn = spawnPart,
		pad = frame * PAD,
		plinths = plinths,
	}
end

return table.freeze(LobbyDeck)
