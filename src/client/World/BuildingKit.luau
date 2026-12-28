--!strict

-- Assembles buildings from the Blender city kit, with native parts for the odd
-- shapes. Up close walls are modelled panels; further off each stack of storeys
-- is one textured box, so the skyline keeps its windows for a handful of parts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KitPieces = require(ReplicatedStorage.Shared.World.KitPieces)
local MoonGrounds = require(ReplicatedStorage.Shared.World.MoonGrounds)
local MoonGroundsScene = require(script.Parent.MoonGroundsScene)
local PropKit = require(ReplicatedStorage.Shared.World.PropKit)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type BuildingPlan = WorldPlan.BuildingPlan

local BuildingKit = {}

BuildingKit.Detail = table.freeze({ Far = 0, Mid = 1, Near = 2 })

local rgb = Color3.fromRGB
local Material = Enum.Material

type Finish = { color: Color3, material: Enum.Material }
type Palette = {
	walls: { Finish },
	trims: { Color3 },
	roofs: { Color3 },
	accents: { Color3 },
}

local PALETTES: { [string]: Palette } = {
	Downtown = {
		walls = {
			{ color = rgb(214, 202, 180), material = Material.Limestone },
			{ color = rgb(176, 160, 138), material = Material.Limestone },
			{ color = rgb(196, 116, 88), material = Material.Brick },
			{ color = rgb(158, 170, 184), material = Material.Concrete },
			{ color = rgb(196, 188, 176), material = Material.Concrete },
			{ color = rgb(160, 106, 86), material = Material.Brick },
		},
		trims = { rgb(232, 226, 212), rgb(74, 80, 90), rgb(160, 140, 104) },
		roofs = { rgb(84, 86, 92), rgb(104, 100, 96) },
		accents = { rgb(80, 200, 240), rgb(255, 190, 92), rgb(246, 96, 92) },
	},
	Harbour = {
		walls = {
			{ color = rgb(234, 222, 198), material = Material.Plaster },
			{ color = rgb(236, 172, 118), material = Material.Plaster },
			{ color = rgb(226, 130, 104), material = Material.Plaster },
			{ color = rgb(116, 186, 188), material = Material.Plaster },
			{ color = rgb(240, 198, 96), material = Material.Plaster },
			{ color = rgb(138, 176, 218), material = Material.Plaster },
		},
		trims = { rgb(255, 252, 244), rgb(58, 116, 140), rgb(226, 214, 192) },
		roofs = { rgb(200, 138, 112), rgb(186, 120, 98), rgb(112, 146, 152) },
		accents = { rgb(64, 214, 214), rgb(255, 146, 104), rgb(255, 214, 110) },
	},
	Industrial = {
		walls = {
			{ color = rgb(184, 104, 78), material = Material.Brick },
			{ color = rgb(200, 134, 98), material = Material.Brick },
			{ color = rgb(144, 148, 150), material = Material.Metal },
			{ color = rgb(182, 170, 146), material = Material.Concrete },
			{ color = rgb(158, 126, 102), material = Material.Brick },
		},
		trims = { rgb(70, 74, 78), rgb(196, 178, 140), rgb(222, 156, 52) },
		roofs = { rgb(92, 80, 74), rgb(110, 114, 116), rgb(134, 74, 52) },
		accents = { rgb(255, 176, 58), rgb(255, 116, 54), rgb(110, 226, 255) },
	},
	Fortress = {
		walls = {
			{ color = rgb(136, 138, 136), material = Material.Concrete },
			{ color = rgb(110, 116, 112), material = Material.Concrete },
			{ color = rgb(122, 124, 104), material = Material.Concrete },
			{ color = rgb(158, 154, 144), material = Material.Limestone },
		},
		trims = { rgb(76, 82, 84), rgb(202, 116, 52), rgb(92, 98, 82) },
		roofs = { rgb(88, 94, 90), rgb(104, 104, 98) },
		accents = { rgb(255, 126, 60), rgb(150, 120, 255), rgb(120, 255, 190) },
	},
	Town = {
		walls = {
			{ color = rgb(238, 232, 216), material = Material.WoodPlanks },
			{ color = rgb(156, 62, 52), material = Material.WoodPlanks },
			{ color = rgb(164, 182, 156), material = Material.WoodPlanks },
			{ color = rgb(138, 164, 186), material = Material.WoodPlanks },
			{ color = rgb(226, 194, 140), material = Material.Plaster },
			{ color = rgb(170, 108, 82), material = Material.Brick },
		},
		trims = { rgb(248, 246, 240), rgb(150, 122, 98) },
		roofs = { rgb(104, 62, 52), rgb(78, 84, 92), rgb(126, 88, 60) },
		accents = { rgb(255, 206, 120) },
	},
	-- Under the domes of The Deep: white shell and pastel paint.
	Reef = {
		walls = {
			{ color = rgb(238, 240, 234), material = Material.Plaster },
			{ color = rgb(150, 212, 210), material = Material.Plaster },
			{ color = rgb(246, 176, 158), material = Material.Plaster },
			{ color = rgb(246, 220, 166), material = Material.Plaster },
			{ color = rgb(172, 188, 226), material = Material.Plaster },
		},
		trims = { rgb(250, 252, 250), rgb(62, 128, 144), rgb(228, 206, 168) },
		roofs = { rgb(88, 160, 168), rgb(216, 142, 126), rgb(214, 220, 218) },
		accents = { rgb(120, 244, 232), rgb(255, 170, 190), rgb(255, 224, 140) },
	},
	Foundry = {
		walls = {
			{ color = rgb(150, 156, 160), material = Material.Metal },
			{ color = rgb(196, 122, 84), material = Material.Metal },
			{ color = rgb(110, 126, 134), material = Material.Metal },
			{ color = rgb(192, 176, 146), material = Material.Concrete },
		},
		trims = { rgb(70, 76, 84), rgb(226, 160, 54), rgb(202, 206, 204) },
		roofs = { rgb(84, 90, 98), rgb(142, 80, 56), rgb(104, 112, 118) },
		accents = { rgb(255, 184, 82), rgb(255, 132, 66), rgb(140, 232, 255) },
	},
	Outpost = {
		walls = {
			{ color = rgb(228, 232, 228), material = Material.Metal },
			{ color = rgb(240, 172, 74), material = Material.Metal },
			{ color = rgb(110, 170, 178), material = Material.Metal },
		},
		trims = { rgb(74, 82, 90), rgb(250, 250, 246) },
		roofs = { rgb(92, 104, 112), rgb(196, 112, 62) },
		accents = { rgb(140, 246, 236), rgb(255, 212, 120) },
	},
}

-- On the moon the walls are printed dust and white shell, so what a city is told by is its
-- light: growing lamps, floodlights, furnaces, and starlight.
local MOON_WALLS = {
	{ color = rgb(255, 255, 255), material = Material.Concrete },
	{ color = rgb(224, 226, 236), material = Material.Concrete },
	{ color = rgb(255, 244, 228), material = Material.Concrete },
}
local MOON_TRIMS = { rgb(236, 232, 224), rgb(74, 76, 86) }
local MOON_ROOFS = { rgb(142, 144, 154), rgb(118, 120, 130) }
for style, accents in
	{
		MoonGarden = { rgb(255, 132, 214), rgb(255, 170, 226), rgb(190, 255, 150) },
		MoonPort = { rgb(255, 196, 104), rgb(255, 222, 160) },
		MoonMine = { rgb(255, 122, 62), rgb(255, 168, 92), rgb(120, 236, 255) },
		MoonStation = { rgb(124, 206, 255), rgb(186, 232, 255) },
		MoonCamp = { rgb(255, 214, 140) },
	}
do
	PALETTES[style] =
		{ walls = MOON_WALLS, trims = MOON_TRIMS, roofs = MOON_ROOFS, accents = accents }
end

export type Built = { model: Model, parts: { BasePart }, core: { [BasePart]: boolean } }

type Builder = {
	model: Model,
	origin: CFrame,
	random: Random,
	detail: number,
	parts: { BasePart },
	core: { [BasePart]: boolean },
	-- Roofs stand out over the walls, so they throw a shadow too.
	roofed: { [BasePart]: boolean },
	wall: Finish,
	trim: Color3,
	roof: Color3,
	accent: Color3,
	size: Vector3,
	variant: number,
	barn: boolean,
	moon: boolean,
}

local function pick<T>(random: Random, list: { T }): T
	return list[random:NextInteger(1, #list)]
end

local function finishPart(builder: Builder, part: BasePart, color: Color3, material: Enum.Material)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	if material == Material.Neon then
		-- Neon brightness follows colour; dim it so windows read as rooms.
		color = color:Lerp(Color3.new(), 0.38)
	end
	part.Color = color
	part.Material = material
	if part:IsA("Part") then
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	end
	part.Parent = builder.model
	table.insert(builder.parts, part)
end

local function box(
	builder: Builder,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = builder.origin * offset
	finishPart(builder, part, color, material)
	return part
end

local function trim(
	builder: Builder,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = box(builder, size, offset, color, material)
	part.CastShadow = false
	return part
end

local function wedge(
	builder: Builder,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): WedgePart
	local part = Instance.new("WedgePart")
	part.Size = size
	part.CFrame = builder.origin * offset
	finishPart(builder, part, color, material)
	return part
end

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

local function cylinder(
	builder: Builder,
	diameter: number,
	height: number,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(height, diameter, diameter)
	part.CFrame = builder.origin * offset * UPRIGHT
	finishPart(builder, part, color, material)
	return part
end

local function ball(
	builder: Builder,
	diameter: number,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * diameter
	part.CFrame = builder.origin * offset
	finishPart(builder, part, color, material)
	return part
end

-- One piece of the city kit, placed by its own origin. Kit fronts face +Z and
-- plan fronts face -Z, so street-facing pieces are turned by half a circle.
local function piece(
	builder: Builder,
	mesh: string,
	sheet: string?,
	offset: CFrame,
	scale: Vector3,
	color: Color3?
): MeshPart
	local part = KitPieces.Place(mesh, sheet, builder.origin * offset, scale, color)
	part.Parent = builder.model
	table.insert(builder.parts, part)
	return part
end

local FRONT = CFrame.Angles(0, math.pi, 0)
local INTERIOR = rgb(34, 40, 48)

-- Recessed windows stop short of this. When a collapse sheds panels it is what
-- shows behind them.
local function interior(
	builder: Builder,
	x: number,
	z: number,
	width: number,
	depth: number,
	y: number,
	height: number
)
	local core = box(
		builder,
		Vector3.new(math.max(1, width - 3.6), height, math.max(1, depth - 3.6)),
		CFrame.new(x, y + height / 2, z),
		INTERIOR,
		Material.SmoothPlastic
	)
	builder.core[core] = true
end

-- Calls back once per panel position around a rectangle, with the frame at the
-- foot of the wall, the panel's width in bays and how far to stretch it.
local function eachPanel(
	width: number,
	depth: number,
	callback: (
		frame: CFrame,
		bays: number,
		stretch: number,
		facesStreet: boolean
	) -> ()
)
	for side = 0, 3 do
		local alongX = side % 2 == 0
		local length = if alongX then width else depth
		local reach = (if alongX then depth else width) / 2
		local split, count = KitPieces.SplitBays(length)
		local stretch = length / (count * KitPieces.BayWidth)
		local at = -length / 2
		for _, bays in split do
			local span = bays * KitPieces.BayWidth * stretch
			callback(
				CFrame.Angles(0, side * math.pi / 2, 0) * CFrame.new(at + span / 2, 0, reach),
				bays,
				stretch,
				alongX
			)
			at += span
		end
	end
end

-- Four-sided stack of windowed storeys. Up close each wall is modelled panels;
-- further off the same texture sheet wraps a plain box.
local function walls(
	builder: Builder,
	family: string,
	x: number,
	z: number,
	width: number,
	depth: number,
	y: number,
	height: number,
	tint: Color3?
)
	local color = tint or builder.wall.color
	local sheet = if family == "Balcony" then "Stucco" else family
	local floors = math.max(1, math.round(height / KitPieces.FloorHeight))
	local rise = height / (floors * KitPieces.FloorHeight)
	if builder.detail >= 2 then
		interior(builder, x, z, width, depth, y, height)
		local stacks = KitPieces.SplitFloors(floors, 4)
		eachPanel(width, depth, function(frame, bays, stretch, facesStreet)
			-- Balconies look over the street and the yard, not the neighbours.
			local face = if family == "Balcony" and not facesStreet then "Stucco" else family
			local level = y
			for _, stack in stacks do
				piece(
					builder,
					`{face}_{bays}x{stack}`,
					sheet,
					CFrame.new(x, level, z) * frame,
					Vector3.new(stretch, rise, 1),
					color
				)
				level += stack * KitPieces.FloorHeight * rise
			end
		end)
		return
	end
	local baysX, baysZ = KitPieces.BoxBays(width), KitPieces.BoxBays(depth)
	local turned = baysX > baysZ
	local short, long = math.min(baysX, baysZ), math.max(baysX, baysZ)
	local scale = Vector3.new(
		(if turned then depth else width) / (short * KitPieces.BayWidth),
		rise,
		(if turned then width else depth) / (long * KitPieces.BayWidth)
	)
	local level = y
	for _, stack in KitPieces.SplitFloors(floors, 8) do
		local part = piece(
			builder,
			`Box_{short}x{long}x{stack}`,
			sheet,
			CFrame.new(x, level, z) * CFrame.Angles(0, if turned then math.pi / 2 else 0, 0),
			scale,
			color
		)
		builder.core[part] = true
		level += stack * KitPieces.FloorHeight * rise
	end
end

-- Rows of the street sheet.
local SHOPS, LOBBY, LOADING, FLATS = 0, 1, 2, 3

local function street(
	builder: Builder,
	row: number,
	width: number,
	depth: number,
	height: number,
	tint: Color3?
)
	local color = tint or builder.wall.color
	local rise = height / KitPieces.StreetHeight
	if builder.detail < 2 then
		local part = piece(
			builder,
			`StreetBox{row}`,
			"Street",
			CFrame.identity,
			Vector3.new(width / 32, rise, depth / 32),
			color
		)
		builder.core[part] = true
		return
	end
	interior(builder, 0, 0, width, depth, 0, height)
	eachPanel(width, depth, function(frame, bays, stretch)
		piece(builder, `Street{row}_{bays}`, "Street", frame, Vector3.new(stretch, rise, 1), color)
	end)
end

local DECK_HEIGHT = 1.6

-- Parapet and roof surface. The next storey up, and anything standing on the
-- roof, starts DECK_HEIGHT above `y`.
local function roof(
	builder: Builder,
	ring: string,
	x: number,
	z: number,
	width: number,
	depth: number,
	y: number,
	tint: Color3?
)
	-- A full parapet looks like a crown on a corner shop.
	local lift = math.clamp(y / 55, 0.5, 1)
	local across, along = width / 40, depth / 40
	piece(
		builder,
		ring,
		"Trim",
		CFrame.new(x, y, z),
		Vector3.new(across, lift, along),
		tint or builder.trim
	)
	piece(
		builder,
		"Deck",
		"Roof",
		CFrame.new(x, y + DECK_HEIGHT, z),
		Vector3.new(across, 1, along),
		builder.roof
	)
end

local ROOFTOP = {
	{ name = "HvacRow", width = 21, depth = 10 },
	{ name = "Solar", width = 15, depth = 12 },
	{ name = "WaterTower", width = 10, depth = 10 },
	{ name = "StairHead", width = 10, depth = 9 },
	{ name = "Skylight", width = 11, depth = 6 },
	{ name = "Dish", width = 8, depth = 7 },
	{ name = "Vents", width = 8, depth = 5 },
	{ name = "Hvac", width = 7, depth = 5 },
}

-- Scatters roof equipment, one item to a cell so nothing overlaps.
local function rooftop(
	builder: Builder,
	x: number,
	z: number,
	width: number,
	depth: number,
	y: number,
	amount: number
)
	if builder.detail < 2 then
		return
	end
	local random = builder.random
	local usableX, usableZ = width - 5, depth - 5
	local columns = math.clamp(math.floor(usableX / 15), 1, 3)
	local rows = math.clamp(math.floor(usableZ / 13), 1, 3)
	local cellX, cellZ = usableX / columns, usableZ / rows
	local cells = {}
	for column = 1, columns do
		for row = 1, rows do
			table.insert(cells, Vector2.new(column - 0.5, row - 0.5))
		end
	end
	random:Shuffle(cells)
	for index = 1, math.min(amount, #cells) do
		local fitting = {}
		for _, item in ROOFTOP do
			if item.width <= cellX and item.depth <= cellZ then
				table.insert(fitting, item.name)
			end
		end
		if #fitting == 0 then
			return
		end
		local cell = cells[index]
		piece(
			builder,
			pick(random, fitting),
			nil,
			CFrame.new(
				x - usableX / 2 + cell.X * cellX,
				y + DECK_HEIGHT,
				z - usableZ / 2 + cell.Y * cellZ
			) * CFrame.Angles(0, if random:NextNumber() < 0.5 then math.pi else 0, 0),
			Vector3.one
		)
	end
end

local function mast(builder: Builder, x: number, z: number, y: number, height: number)
	piece(builder, "Mast", nil, CFrame.new(x, y, z), Vector3.new(1, height / 32, 1))
end

-- The wall material in the palette decides what a plain building is made of.
local FAMILY: { [Enum.Material]: { string } } = {
	[Material.Brick] = { "Brick" },
	[Material.Limestone] = { "Brick", "Deco" },
	[Material.Concrete] = { "Balcony", "Stucco" },
	[Material.Plaster] = { "Balcony", "Stucco" },
	[Material.WoodPlanks] = { "Siding" },
	[Material.Metal] = { "Factory" },
}

local function familyFor(builder: Builder): string
	local families = FAMILY[builder.wall.material] or FAMILY[Material.Brick]
	return families[1 + builder.variant % #families]
end

local function ringFor(family: string): string
	return if family == "Brick" or family == "Deco" then "RingCornice" else "RingPlain"
end

-- A street floor with storeys above it, for anything that is one plain block.
local function block(builder: Builder, family: string, row: number, height: number)
	local size = builder.size
	local above = height - KitPieces.StreetHeight
	if above < 5 then
		street(builder, row, size.X, size.Z, height)
		return
	end
	street(builder, row, size.X, size.Z, KitPieces.StreetHeight)
	walls(builder, family, 0, 0, size.X, size.Z, KitPieces.StreetHeight, above)
end

local FRAMES = { rgb(206, 212, 216), rgb(66, 74, 86), rgb(188, 170, 134) }

local function glassTower(builder: Builder)
	local size = builder.size
	local frame = FRAMES[1 + builder.variant % #FRAMES]
	street(builder, LOBBY, size.X, size.Z, 13, frame)
	local y = 13
	local setbacks = if size.Y > 150 then 3 elseif size.Y > 90 then 2 else 1
	local width, depth = size.X, size.Z
	if size.Y > 60 then
		walls(builder, "Glass", 0, 0, width, depth, y, 10, frame)
		roof(builder, "RingPlain", 0, 0, width, depth, y + 10, frame)
		y += 10 + DECK_HEIGHT
		width *= 0.88
		depth *= 0.88
	end
	local remaining = size.Y - y - 5
	for index = 1, setbacks do
		local share = if setbacks == 1 then 1 elseif index == 1 then 0.5 else 0.5 / (setbacks - 1)
		local height = remaining * share
		walls(builder, "Glass", 0, 0, width, depth, y, height, frame)
		y += height
		roof(
			builder,
			if index == setbacks then "RingFin" else "RingPlain",
			0,
			0,
			width,
			depth,
			y,
			frame
		)
		if index < setbacks then
			y += DECK_HEIGHT
			width *= 0.82
			depth *= 0.82
		end
	end
	if size.Y > 130 or builder.variant % 5 < 2 then
		mast(builder, 0, 0, y + DECK_HEIGHT, 24 + builder.variant % 20)
	else
		rooftop(builder, 0, 0, width, depth, y, 3)
	end
end

local function decoTower(builder: Builder)
	local size = builder.size
	street(builder, if builder.variant % 2 == 0 then SHOPS else LOBBY, size.X, size.Z, 13)
	local y = 13
	local width, depth = size.X, size.Z
	local tiers = if size.Y > 140 then 4 elseif size.Y > 80 then 3 else 2
	local crown = math.clamp(size.Y * 0.12, 8, 20)
	local remaining = size.Y - y - crown
	local shares = { { 0.7, 0.3 }, { 0.5, 0.3, 0.2 }, { 0.44, 0.27, 0.17, 0.12 } }
	for index = 1, tiers do
		local height = remaining * shares[tiers - 1][index]
		walls(builder, "Deco", 0, 0, width, depth, y, height)
		y += height
		roof(builder, "RingCornice", 0, 0, width, depth, y)
		y += DECK_HEIGHT
		if index < tiers then
			width *= 0.78
			depth *= 0.78
		end
	end
	-- Stepped cap in the trim colour, then a mast.
	local cap = math.min(width, depth)
	local step = crown / 3
	for index = 1, 3 do
		local shrink = cap * (0.86 - index * 0.2)
		local part = box(
			builder,
			Vector3.new(shrink, step, shrink),
			CFrame.new(0, y + step * (index - 0.5), 0),
			builder.trim,
			Material.Metal
		)
		part.CastShadow = index == 1
	end
	mast(builder, 0, 0, y + crown, 24)
end

local function officeSlab(builder: Builder)
	local size = builder.size
	block(builder, "Office", LOBBY, size.Y)
	roof(builder, "RingPlain", 0, 0, size.X, size.Z, size.Y)
	-- Rooftop billboard: colour blocks only, never brand names.
	if size.X > 30 and size.Z > 34 and builder.variant % 5 < 2 then
		if builder.detail >= 1 then
			piece(
				builder,
				"Billboard",
				nil,
				CFrame.new(0, size.Y + DECK_HEIGHT, -size.Z / 2 + 7) * FRONT,
				Vector3.one
			)
		end
		rooftop(builder, 0, 8, size.X, size.Z - 16, size.Y, 4)
	else
		rooftop(builder, 0, 0, size.X, size.Z, size.Y, 5)
	end
end

local function apartment(builder: Builder)
	local size = builder.size
	local family = familyFor(builder)
	block(builder, family, if builder.variant % 3 == 0 then FLATS else SHOPS, size.Y)
	roof(builder, ringFor(family), 0, 0, size.X, size.Z, size.Y)
	rooftop(builder, 0, 0, size.X, size.Z, size.Y, 4)
	if builder.detail >= 2 and family == "Brick" and size.Y > 50 and size.X > 22 then
		local column = (builder.variant % 3 - 1) * KitPieces.BayWidth
		piece(
			builder,
			"FireEscape",
			nil,
			CFrame.new(column, KitPieces.StreetHeight, -size.Z / 2 - 0.4) * FRONT,
			Vector3.one
		)
	end
end

local function hotel(builder: Builder)
	local size = builder.size
	local width, depth = size.X * 0.94, size.Z * 0.74
	local z = size.Z * 0.1
	street(builder, LOBBY, size.X, size.Z, 13)
	roof(builder, "RingPlain", 0, 0, size.X, size.Z, 13, rgb(250, 248, 240))
	local y = 13 + DECK_HEIGHT
	walls(builder, "Balcony", 0, z, width, depth, y, size.Y - y)
	roof(builder, "RingCornice", 0, z, width, depth, size.Y, rgb(250, 248, 240))
	rooftop(builder, 0, z, width, depth, size.Y, 4)
end

local function house(builder: Builder)
	local size = builder.size
	local shape = if builder.barn or builder.variant % 3 > 0 then "Gable" else "Hip"
	-- The kit's house is 24 by 16 with a ridge a little under 18 studs up.
	local rise = size.Y / 17.8
	local scale = Vector3.new(size.X / 24, rise, size.Z / 16)
	local wall = if builder.barn then rgb(156, 62, 52) else builder.wall.color
	builder.core[piece(builder, `House{shape}`, "Siding", CFrame.identity, scale, wall)] = true
	builder.roofed[piece(
		builder,
		`Roof{shape}`,
		"Tiles",
		CFrame.new(0, 9.6 * rise, 0),
		scale,
		builder.roof
	)] =
		true
	if builder.detail < 2 or builder.barn then
		return
	end
	piece(
		builder,
		"Porch",
		nil,
		CFrame.new(0, 0, -size.Z / 2) * FRONT,
		Vector3.one * math.min(1.1, rise)
	)
	piece(
		builder,
		"Chimney",
		nil,
		CFrame.new(size.X * 0.25, 11 * rise, size.Z * 0.18),
		Vector3.one * rise
	)
end

local function shop(builder: Builder)
	local size = builder.size
	local family = familyFor(builder)
	-- Two storeys with a balcony would hang over the awnings.
	block(builder, if family == "Balcony" then "Stucco" else family, SHOPS, size.Y)
	roof(builder, ringFor(family), 0, 0, size.X, size.Z, size.Y)
	rooftop(builder, 0, 0, size.X, size.Z, size.Y, 3)
end

local function warehouse(builder: Builder)
	local size = builder.size
	local eaves = size.Y * 0.74
	block(builder, "Factory", LOADING, eaves)
	-- Saw-tooth roof with north lights.
	local teeth = if builder.detail >= 1 then math.clamp(math.round(size.X / 14), 2, 5) else 2
	local pitch = size.X / teeth
	for index = 1, teeth do
		local x = -size.X / 2 + pitch * (index - 0.5)
		wedge(
			builder,
			Vector3.new(size.Z + 1, size.Y - eaves, pitch),
			CFrame.new(x, eaves + (size.Y - eaves) / 2, 0) * CFrame.Angles(0, math.pi / 2, 0),
			builder.roof,
			Material.Metal
		)
	end
end

local function silo(builder: Builder)
	local size = builder.size
	local diameter = size.X * 0.46
	for _, position in
		{
			Vector2.new(-0.25, -0.25),
			Vector2.new(0.25, -0.25),
			Vector2.new(-0.25, 0.25),
			Vector2.new(0.25, 0.25),
		}
	do
		local height = size.Y * builder.random:NextNumber(0.8, 0.95)
		local x, z = position.X * size.X, position.Y * size.Z
		cylinder(
			builder,
			diameter,
			height,
			CFrame.new(x, height / 2, z),
			rgb(204, 206, 200),
			Material.Metal
		)
		ball(
			builder,
			diameter * 0.98,
			CFrame.new(x, height - diameter * 0.12, z),
			rgb(182, 186, 184),
			Material.Metal
		)
		if builder.detail >= 2 then
			for ring = 1, 3 do
				cylinder(
					builder,
					diameter + 0.7,
					0.8,
					CFrame.new(x, height * ring / 4, z),
					builder.trim,
					Material.Metal
				).CastShadow =
					false
			end
		end
	end
	box(
		builder,
		Vector3.new(size.X * 0.5, 2, 2.4),
		CFrame.new(0, size.Y * 0.84, -size.Z * 0.25),
		rgb(222, 156, 52),
		Material.Metal
	)
	box(
		builder,
		Vector3.new(2.4, 2, size.Z * 0.5),
		CFrame.new(size.X * 0.25, size.Y * 0.8, 0),
		rgb(222, 156, 52),
		Material.Metal
	)
end

-- A prop from Blender, stretched to fit. Its lit half is dimmed like any window.
local function placed(
	builder: Builder,
	name: string,
	offset: CFrame,
	scale: Vector3,
	tint: Color3?,
	glow: Color3?
): BasePart?
	local main: BasePart? = nil
	for _, half in { name, `{name}_Glow` } do
		if not PropPieces.Has(half) then
			continue
		end
		local part = PropPieces.Place(half, CFrame.identity)
		local pivot = part.PivotOffset
		part.Size *= scale
		part.PivotOffset = pivot.Rotation + pivot.Position * scale
		part:PivotTo(builder.origin * offset)
		if half ~= name then
			part.Material = Material.Neon
			part.Color = glow or builder.accent:Lerp(Color3.new(), 0.25)
		elseif tint then
			local sheet = part:FindFirstChildOfClass("SurfaceAppearance")
			if sheet then
				sheet.Color = tint
			end
		end
		part.Parent = builder.model
		table.insert(builder.parts, part)
		main = main or part
	end
	return main
end

-- 48 studs across and 100 high as it was modelled.
local function coolingTower(builder: Builder)
	local size = builder.size
	local across = size.X / 48
	placed(
		builder,
		"CoolingTower",
		CFrame.Angles(0, builder.random:NextInteger(0, 3) * math.pi / 2, 0),
		Vector3.new(across, size.Y / 100, across)
	)
	local top = across * 34
	if builder.detail >= 2 then
		local emitterPart = trim(
			builder,
			Vector3.new(top * 0.5, 1, top * 0.5),
			CFrame.new(0, size.Y, 0),
			rgb(255, 255, 255),
			Material.SmoothPlastic
		)
		emitterPart.Transparency = 1
		local steam = Instance.new("ParticleEmitter")
		steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
		steam.Rate = 5
		steam.Lifetime = NumberRange.new(9, 13)
		steam.Speed = NumberRange.new(9, 14)
		steam.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, top * 0.4),
			NumberSequenceKeypoint.new(1, top * 1.3),
		})
		steam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.5, 0.75),
			NumberSequenceKeypoint.new(1, 1),
		})
		steam.Color = ColorSequence.new(rgb(244, 246, 250))
		steam.LightInfluence = 0.8
		steam.EmissionDirection = Enum.NormalId.Top
		steam.SpreadAngle = Vector2.new(8, 8)
		steam.Rotation = NumberRange.new(0, 360)
		steam.RotSpeed = NumberRange.new(-8, 8)
		steam.Parent = emitterPart
	end
end

local function plant(builder: Builder)
	local size = builder.size
	local base = size.Y * 0.5
	block(builder, "Factory", LOADING, base)
	roof(builder, "RingPlain", 0, 0, size.X, size.Z, base)
	base += DECK_HEIGHT
	-- Boiler house on one end of the roof.
	walls(
		builder,
		"Factory",
		-size.X * 0.18,
		0,
		size.X * 0.5,
		size.Z * 0.6,
		base,
		size.Y * 0.28,
		rgb(176, 180, 182)
	)
	roof(builder, "RingPlain", -size.X * 0.18, 0, size.X * 0.5, size.Z * 0.6, base + size.Y * 0.28)
	local stacks = if size.X > 30 then 3 else 2
	for index = 1, stacks do
		local x = size.X * (0.02 + index * 0.13)
		local height = size.Y * (1.25 - index * 0.1)
		cylinder(
			builder,
			5,
			height,
			CFrame.new(x, height / 2, size.Z * 0.24),
			rgb(172, 96, 72),
			Material.Brick
		)
		cylinder(
			builder,
			5.6,
			3,
			CFrame.new(x, height - 3, size.Z * 0.24),
			rgb(240, 236, 226),
			Material.Concrete
		)
	end
	if builder.detail < 2 then
		return
	end
	for index = 0, 2 do
		local pipe = Instance.new("Part")
		pipe.Shape = Enum.PartType.Cylinder
		pipe.Size = Vector3.new(size.X * 0.9, 2.2, 2.2)
		pipe.CFrame = builder.origin * CFrame.new(0, base * 0.3 + index * 3.4, -size.Z / 2 - 1.6)
		finishPart(
			builder,
			pipe,
			pick(builder.random, { rgb(222, 156, 52), rgb(98, 150, 160), rgb(168, 172, 174) }),
			Material.Metal
		)
	end
end

local function brutalTower(builder: Builder)
	local size = builder.size
	street(builder, LOADING, size.X, size.Z, 13)
	roof(builder, "RingPlain", 0, 0, size.X, size.Z, 13)
	local y = 13 + DECK_HEIGHT
	local width, depth = size.X * 0.88, size.Z * 0.88
	walls(builder, "Brutal", 0, 0, width, depth, y, size.Y - y)
	-- A heavier top storey gives the fortress its overhung skyline.
	walls(builder, "Brutal", 0, 0, size.X, size.Z, size.Y, 10, builder.trim)
	roof(builder, "RingPlain", 0, 0, size.X, size.Z, size.Y + 10)
	rooftop(builder, 0, 0, size.X, size.Z, size.Y + 10, 4)
	if builder.variant % 9 < 4 then
		mast(builder, size.X * 0.2, 0, size.Y + 10 + DECK_HEIGHT, 26)
	end
end

local function bunker(builder: Builder)
	local size = builder.size
	local base = size.Y * 0.55
	local body = box(
		builder,
		Vector3.new(size.X, base, size.Z),
		CFrame.new(0, base / 2, 0),
		builder.wall.color,
		Material.Concrete
	)
	builder.core[body] = true
	for _, side in { 0, math.pi } do
		wedge(
			builder,
			Vector3.new(size.X * 0.96, base, 5),
			CFrame.Angles(0, side, 0) * CFrame.new(0, base / 2, -size.Z / 2 - 2.4),
			builder.wall.color,
			Material.Concrete
		)
	end
	box(
		builder,
		Vector3.new(size.X * 0.68, size.Y - base, size.Z * 0.68),
		CFrame.new(0, base + (size.Y - base) / 2, 0),
		builder.trim,
		Material.Concrete
	)
	trim(
		builder,
		Vector3.new(size.X * 0.7, 2, size.Z * 0.7),
		CFrame.new(0, base + (size.Y - base) * 0.6, 0),
		rgb(30, 36, 40),
		Material.Glass
	)
	if builder.detail >= 2 then
		trim(
			builder,
			Vector3.new(size.X * 0.7, 0.7, size.Z * 0.7),
			CFrame.new(0, size.Y - 0.8, 0),
			builder.accent,
			Material.Neon
		)
		trim(
			builder,
			Vector3.new(12, base * 0.7, 1),
			CFrame.new(0, base * 0.35, -size.Z / 2 - 5),
			rgb(72, 76, 78),
			Material.DiamondPlate
		)
		rooftop(builder, 0, 0, size.X * 0.6, size.Z * 0.6, size.Y - DECK_HEIGHT, 2)
	end
end

local function radar(builder: Builder)
	local size = builder.size
	street(builder, LOADING, size.X, size.Z, 14)
	roof(builder, "RingPlain", 0, 0, size.X, size.Z, 14)
	-- 40 studs across and 62 high as it was modelled.
	local dome = math.min(size.X * 0.9, size.Z * 0.9, size.Y * 0.74) / 40
	local radome = placed(
		builder,
		"Radome",
		CFrame.new(0, 14, 0),
		Vector3.new(dome, (size.Y - 12) / 62, dome),
		nil,
		rgb(255, 96, 80)
	)
	if radome then
		-- The core is only the house at its foot.
		builder.roofed[radome] = true
	end
end

local function coreDowntown(builder: Builder)
	local size = builder.size
	local y = 0
	local width = size.X
	box(
		builder,
		Vector3.new(width + 14, 4, width + 14),
		CFrame.new(0, 2, 0),
		rgb(206, 200, 188),
		Material.Marble
	)
	for index, share in { 0.3, 0.26, 0.22, 0.14 } do
		local height = (size.Y - 4) * share
		walls(builder, "Deco", 0, 0, width, width, 4 + y, height, rgb(236, 228, 208))
		y += height
		trim(
			builder,
			Vector3.new(width + 1.4, 1.6, width + 1.4),
			CFrame.new(0, 4 + y, 0),
			rgb(80, 214, 255),
			Material.Neon
		)
		-- Only the edge glows: from the air a whole glowing ledge is a flat slab.
		box(
			builder,
			Vector3.new(width + 0.2, 0.6, width + 0.2),
			CFrame.new(0, 4 + y + 0.9, 0),
			rgb(74, 82, 96),
			Material.Slate
		)
		if index < 4 then
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					box(
						builder,
						Vector3.new(4, 16, 4),
						CFrame.new(sx * (width / 2 - 2), 4 + y + 6, sz * (width / 2 - 2)),
						rgb(214, 186, 118),
						Material.Metal
					)
				end
			end
		end
		width *= 0.78
	end
	ball(builder, 18, CFrame.new(0, y + 14, 0), rgb(96, 226, 255), Material.Neon)
	mast(builder, 0, 0, y + 20, 46)
end

-- Sea bed homes: round pods on legs, one or two side by side.
local POD = Vector3.new(32, 28, 24)
local function habitat(builder: Builder)
	local size = builder.size
	local tint = Color3.new(1, 1, 1):Lerp(builder.wall.color, 0.55)
	local wide = size.X > size.Z
	local long, short = math.max(size.X, size.Z), math.min(size.X, size.Z)
	local turn = CFrame.Angles(0, if wide then 0 else math.pi / 2, 0)
	local count = math.clamp(math.round(long / 34), 1, 3)
	local fit = math.min(long / count / POD.X, short / POD.Z)
	local scale = Vector3.new(
		math.min(long / count / POD.X, fit * 1.3),
		size.Y / POD.Y,
		math.min(short / POD.Z, fit * 1.3)
	)
	for index = 1, count do
		placed(
			builder,
			"HabPod",
			turn * CFrame.new((index - (count + 1) / 2) * long / count, 0, 0),
			scale,
			tint
		)
	end
end

-- A foot, as many glass drums as it takes, and a cap.
local LAB_RADIUS, LAB_FOOT, LAB_DRUM, LAB_CAP = 12, 13, 40, 13
local function lab(builder: Builder)
	local size = builder.size
	local tint = Color3.new(1, 1, 1):Lerp(builder.wall.color, 0.4)
	local across = math.min(size.X, size.Z) / 2 / LAB_RADIUS
	local ends = math.min(across, size.Y * 0.45 / (LAB_FOOT + LAB_CAP))
	local shaft = size.Y - (LAB_FOOT + LAB_CAP) * ends
	local drums = math.max(1, math.round(shaft / (LAB_DRUM * across)))
	local rise = shaft / drums
	placed(builder, "LabFoot", CFrame.identity, Vector3.new(across, ends, across), tint)
	local y = LAB_FOOT * ends
	for index = 1, drums do
		placed(
			builder,
			"LabDrum",
			CFrame.new(0, y, 0) * CFrame.Angles(0, index * 0.7, 0),
			Vector3.new(across, rise / LAB_DRUM, across),
			tint
		)
		y += rise
	end
	placed(builder, "LabCap", CFrame.new(0, y, 0), Vector3.new(across, ends, across), tint)
end

-- As many of one prop as fit along a plot, each a little wider or narrower than it was
-- made. `across`, `high` and `deep` are what it was made at.
local function row(
	builder: Builder,
	prop: string,
	across: number,
	high: number,
	deep: number,
	most: number
)
	local size = builder.size
	local wide = size.X > size.Z
	local long, short = math.max(size.X, size.Z), math.min(size.X, size.Z)
	local turn = if wide then CFrame.identity else CFrame.Angles(0, math.pi / 2, 0)
	local count = math.clamp(math.round(long / (across * 1.1)), 1, most)
	local fit = math.min(long / count / across, short / deep)
	local scale = Vector3.new(
		math.min(long / count / across, fit * 1.3),
		size.Y / high,
		math.min(short / deep, fit * 1.3)
	)
	local tint = Color3.new(1, 1, 1):Lerp(builder.wall.color, 0.8)
	for index = 1, count do
		placed(
			builder,
			prop,
			turn
				* CFrame.new((index - (count + 1) / 2) * long / count, 0, 0)
				* CFrame.Angles(0, if (builder.variant + index) % 2 == 0 then math.pi else 0, 0),
			scale,
			tint
		)
	end
	return turn, count, long, scale
end

local function moonHome(builder: Builder)
	row(builder, "MoonHome", 33, 21, 27, 3)
end

local GREENHOUSE_GLASS = rgb(255, 196, 236)
local function greenhouse(builder: Builder)
	local turn, count, long, scale = row(builder, "MoonGarden", 41, 17, 25, 2)
	for index = 1, count do
		local glass = PropPieces.Place("MoonGarden_Glass", CFrame.identity)
		local pivot = glass.PivotOffset
		glass.Size *= scale
		glass.PivotOffset = pivot.Rotation + pivot.Position * scale
		glass:PivotTo(
			builder.origin * turn * CFrame.new((index - (count + 1) / 2) * long / count, 0, 0)
		)
		finishPart(builder, glass, GREENHOUSE_GLASS, Material.SmoothPlastic)
		glass.Transparency = 0.7
		glass.Reflectance = 0.1
		glass.CastShadow = false
	end
end

local function moonShed(builder: Builder)
	row(builder, "MoonShed", 44, 25, 30, 2)
end

-- Where a commander's units are built, open at the front so that everybody can see it done
-- (WorksScene). 74 by 34 as it was modelled, and what the plan calls 32 high.
local function works(builder: Builder)
	local hall = if builder.moon then "WorksHallMoon" else "WorksHall"
	if PropPieces.Has(hall) then
		local wide = Vector3.new(builder.size.X / 74, builder.size.Y / 32, builder.size.Z / 34)
		placed(builder, hall, CFrame.identity, wide, nil, rgb(255, 214, 150))
	else
		warehouse(builder)
	end
end

-- What stands at an airbase (AirfieldScene). Each was modelled at the size it is planned.
local AIRFIELD: { [string]: Color3 } = {
	AirHangar = rgb(255, 214, 150),
	AirTower = rgb(255, 206, 128),
	SubPen = rgb(126, 232, 255),
	LaunchBay = rgb(150, 206, 255),
}
local function airfield(kind: string): (builder: Builder) -> ()
	return function(builder)
		if PropPieces.Has(kind) then
			placed(builder, kind, CFrame.identity, Vector3.one, nil, AIRFIELD[kind])
		else
			warehouse(builder)
		end
	end
end

local function fuelTanks(builder: Builder)
	row(builder, "MoonTanks", 37, 24, 24, 2)
end

local function rocket(builder: Builder)
	local size = builder.size
	local across = math.min(size.X, size.Z) / 26
	placed(
		builder,
		"MoonRocket",
		CFrame.Angles(0, builder.variant % 4 * math.pi / 2, 0),
		Vector3.new(across, size.Y / 64, across)
	)
end

-- A lander's foot, rings of rooms stacked on it, and a cap.
local SPIRE_RADIUS, SPIRE_FOOT, SPIRE_DRUM, SPIRE_CAP = 12, 13, 40, 13
local function spire(builder: Builder)
	local size = builder.size
	local tint = Color3.new(1, 1, 1):Lerp(builder.wall.color, 0.6)
	local across = math.min(size.X, size.Z) / 2 / SPIRE_RADIUS
	local ends = math.min(across, size.Y * 0.4 / (SPIRE_FOOT + SPIRE_CAP))
	local shaft = size.Y - (SPIRE_FOOT + SPIRE_CAP) * ends
	local drums = math.max(1, math.round(shaft / (SPIRE_DRUM * across)))
	local rise = shaft / drums
	placed(builder, "SpireFoot", CFrame.identity, Vector3.new(across, ends, across), tint)
	local y = SPIRE_FOOT * ends
	for index = 1, drums do
		-- The tall ones get thinner as they go up.
		local slim = across * (1 - 0.13 * (index - 1))
		placed(
			builder,
			"SpireDrum",
			CFrame.new(0, y, 0) * CFrame.Angles(0, index * 0.9, 0),
			Vector3.new(slim, rise / SPIRE_DRUM, slim),
			tint
		)
		y += rise
	end
	local top = across * (1 - 0.13 * (drums - 1))
	placed(builder, "SpireCap", CFrame.new(0, y, 0), Vector3.new(top, ends, top), tint)
end

-- Every city can be told from the others by its landmark, and by the colour of its
-- light, which is also the colour of its card in the lobby.
local LANDMARKS: { [string]: { prop: string, light: Color3 } } = {
	core_ArcPowerPlant = { prop = "ReactorCore", light = rgb(255, 196, 72) },
	core_AzureHarbour = { prop = "SailCore", light = rgb(64, 234, 214) },
	core_TitanFortress = { prop = "PylonCore", light = rgb(96, 72, 190) },
	core_PearlHaven = { prop = "PearlCore", light = rgb(255, 170, 214) },
	core_VentWorks = { prop = "ForgeCore", light = rgb(255, 138, 70) },
	core_LanternBay = { prop = "LanternCore", light = rgb(255, 214, 104) },
	core_FortFathom = { prop = "BastionCore", light = rgb(110, 170, 255) },
	core_MoonGardens = { prop = "GardenCore", light = rgb(255, 140, 214) },
	core_DeepDig = { prop = "DrillCore", light = rgb(255, 116, 58) },
	core_RocketPort = { prop = "RocketCore", light = rgb(255, 196, 96) },
	core_EchoStation = { prop = "DishCore", light = rgb(120, 206, 255) },
}

local function landmark(builder: Builder)
	local own = LANDMARKS[builder.model.Name]
	if own then
		placed(builder, own.prop, CFrame.identity, Vector3.one, nil, own.light)
	end
	if own and own.prop == "GardenCore" then
		local glass = PropPieces.Place("GardenCore_Glass", builder.origin)
		finishPart(builder, glass, rgb(206, 240, 255), Material.SmoothPlastic)
		glass.Transparency = 0.78
		glass.Reflectance = 0.14
		glass.CastShadow = false
	end
end

-- The one tall thing of a city on the moon that is not its core.
local function moonLandmark(kind: string): (builder: Builder) -> ()
	return function(builder)
		local pieces = MoonGrounds.Landmark(kind, builder.origin, builder.size)
		for _, given in pieces or {} do
			for _, part in MoonGroundsScene.Make(given, builder.model) do
				table.insert(builder.parts, part)
			end
		end
	end
end

-- The colour of every shield, so that what holds one up can be told by it.
local function powerStation(builder: Builder)
	local isMoon = WorldPlan.IsMoon(builder.origin.X)
	placed(
		builder,
		if isMoon then "GravityEngine" else "PowerStation",
		CFrame.identity,
		Vector3.one,
		nil,
		rgb(64, 198, 255)
	)
end

local BUILDERS: { [string]: (builder: Builder) -> () } = {
	GlassTower = glassTower,
	DecoTower = decoTower,
	OfficeSlab = officeSlab,
	Apartment = apartment,
	Hotel = hotel,
	House = house,
	Barn = house,
	Shop = shop,
	Warehouse = warehouse,
	Silo = silo,
	CoolingTower = coolingTower,
	Plant = plant,
	BrutalTower = brutalTower,
	Bunker = bunker,
	Radar = radar,
	CoreDowntown = coreDowntown,
	CoreHarbour = landmark,
	CoreIndustrial = landmark,
	CoreFortress = landmark,
	Habitat = habitat,
	Lab = lab,
	CoreReef = landmark,
	CoreFoundry = landmark,
	MoonHome = moonHome,
	Greenhouse = greenhouse,
	MoonShed = moonShed,
	Works = works,
	MoonWorks = works,
	FuelTanks = fuelTanks,
	Rocket = rocket,
	Spire = spire,
	CoreMoonGarden = landmark,
	CoreMoonPort = landmark,
	CoreMoonMine = landmark,
	CoreMoonStation = landmark,
	PowerStation = powerStation,
	SkyGarden = moonLandmark("SkyGarden"),
	HeadFrame = moonLandmark("HeadFrame"),
	Starship = moonLandmark("Starship"),
	GreatDish = moonLandmark("GreatDish"),
	AirHangar = airfield("AirHangar"),
	AirTower = airfield("AirTower"),
	SubPen = airfield("SubPen"),
	LaunchBay = airfield("LaunchBay"),
}

local CYLINDRICAL = { CoolingTower = true, Silo = true, Lab = true, Spire = true }
-- From far off: how much of each plot is a rounded shed, and its colour.
local FAR_SHELLS: { [string]: Color3 } = {
	MoonHome = rgb(150, 152, 162),
	MoonShed = rgb(134, 136, 146),
	Greenhouse = rgb(236, 200, 226),
	FuelTanks = rgb(214, 170, 96),
}

local function makeBuilder(plan: BuildingPlan, detail: number): Builder
	-- Colours come from their own stream so every detail level matches.
	local paint = Random.new(plan.seed)
	local palette = PALETTES[plan.style] or PALETTES.Downtown
	local model = Instance.new("Model")
	model.Name = plan.id
	return {
		model = model,
		origin = plan.cframe,
		random = Random.new(plan.seed + 17),
		detail = detail,
		parts = {},
		core = {},
		roofed = {},
		wall = pick(paint, palette.walls),
		trim = pick(paint, palette.trims),
		roof = pick(paint, palette.roofs),
		accent = pick(paint, palette.accents),
		size = plan.size,
		variant = Random.new(plan.seed + 5):NextInteger(0, 999),
		barn = plan.kind == "Barn",
		moon = plan.kind == "MoonWorks",
	}
end

function BuildingKit.Build(plan: BuildingPlan, detail: number): Built
	local builder = makeBuilder(plan, detail)
	local construct = BUILDERS[plan.kind] or officeSlab
	construct(builder)
	-- The plain box inside throws the shadow. Every ledge and window frame doing it as well
	-- was most of what the island cost to draw, and not to be seen in the picture.
	if next(builder.core) then
		for _, part in builder.parts do
			if part:IsA("MeshPart") and not builder.core[part] and not builder.roofed[part] then
				part.CastShadow = false
			end
		end
	end
	return { model = builder.model, parts = builder.parts, core = builder.core }
end

local WORKS = {
	Works = true,
	MoonWorks = true,
	AirHangar = true,
	AirTower = true,
	SubPen = true,
	LaunchBay = true,
}

local MOON_LANDMARKS = { SkyGarden = true, HeadFrame = true, Starship = true, GreatDish = true }

local SILHOUETTE_FAMILY: { [string]: string } = {
	GlassTower = "Glass",
	DecoTower = "Deco",
	OfficeSlab = "Office",
	Hotel = "Balcony",
	Warehouse = "Factory",
	Works = "Factory",
	MoonWorks = "Factory",
	AirHangar = "Factory",
	AirTower = "Factory",
	SubPen = "Brutal",
	LaunchBay = "Factory",
	Plant = "Factory",
	BrutalTower = "Brutal",
	Bunker = "Brutal",
	Radar = "Brutal",
	PowerStation = "Factory",
}

-- One textured box, stretched to whatever height is asked for.
local function distantBlock(
	builder: Builder,
	family: string,
	width: number,
	depth: number,
	y: number,
	height: number,
	tint: Color3?
)
	local floors = height / KitPieces.FloorHeight
	local stack = if floors >= 6 then 8 elseif floors >= 3 then 4 elseif floors >= 1.5 then 2 else 1
	local baysX, baysZ = KitPieces.BoxBays(width), KitPieces.BoxBays(depth)
	local turned = baysX > baysZ
	local short, long = math.min(baysX, baysZ), math.max(baysX, baysZ)
	piece(
		builder,
		`Box_{short}x{long}x{stack}`,
		if family == "Balcony" then "Stucco" else family,
		CFrame.new(0, y, 0) * CFrame.Angles(0, if turned then math.pi / 2 else 0, 0),
		Vector3.new(
			(if turned then depth else width) / (short * KitPieces.BayWidth),
			height / (stack * KitPieces.FloorHeight),
			(if turned then width else depth) / (long * KitPieces.BayWidth)
		),
		tint or builder.wall.color
	)
end

-- One or two parts that stand in for a building across the island.
function BuildingKit.BuildSilhouette(plan: BuildingPlan): Built
	local builder = makeBuilder(plan, 0)
	local size = plan.size
	local kind = plan.kind
	if CYLINDRICAL[kind] then
		cylinder(
			builder,
			size.X * 0.8,
			size.Y,
			CFrame.new(0, size.Y / 2, 0),
			if kind == "Lab"
				then rgb(150, 190, 198)
				elseif kind == "Spire" then rgb(214, 212, 206)
				else rgb(202, 200, 194),
			Material.Concrete
		)
	elseif FAR_SHELLS[kind] then
		-- Half of a drum on its side, sunk in the ground.
		local wide = size.X > size.Z
		local part = Instance.new("Part")
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(math.max(size.X, size.Z) * 0.92, size.Y * 1.7, size.Y * 1.7)
		part.CFrame = builder.origin * CFrame.Angles(0, if wide then 0 else math.pi / 2, 0)
		finishPart(builder, part, FAR_SHELLS[kind], Material.Concrete)
	elseif kind == "Rocket" then
		local across = math.min(size.X, size.Z) * 0.4
		cylinder(
			builder,
			across,
			size.Y * 0.82,
			CFrame.new(0, size.Y * 0.41, 0),
			rgb(224, 222, 214),
			Material.Metal
		)
		ball(builder, across, CFrame.new(0, size.Y * 0.82, 0), rgb(60, 62, 72), Material.Metal)
	elseif kind == "Habitat" then
		box(
			builder,
			size * Vector3.new(0.9, 0.86, 0.9),
			CFrame.new(0, size.Y * 0.43, 0),
			builder.wall.color,
			Material.SmoothPlastic
		)
	elseif kind == "House" or kind == "Barn" then
		house(builder)
	elseif
		string.sub(kind, 1, 4) == "Core"
		or kind == "PowerStation"
		or WORKS[kind]
		or MOON_LANDMARKS[kind]
	then
		-- Two or three landmarks to a city, so they can afford their real shape.
		return BuildingKit.Build(plan, 1)
	else
		local family = SILHOUETTE_FAMILY[kind] or familyFor(builder)
		local tint = if kind == "GlassTower"
			then FRAMES[1 + builder.variant % #FRAMES]
			else builder.wall.color
		if size.Y > 90 then
			local lower = size.Y * 0.58
			distantBlock(builder, family, size.X * 0.92, size.Z * 0.92, 0, lower, tint)
			distantBlock(builder, family, size.X * 0.7, size.Z * 0.7, lower, size.Y - lower, tint)
		else
			distantBlock(builder, family, size.X, size.Z, 0, size.Y, tint)
		end
	end
	for _, part in builder.parts do
		part.CastShadow = false
	end
	return { model = builder.model, parts = builder.parts, core = builder.core }
end

-- What sticks out of a wreck on the moon: broken bits of a round white shell with the
-- city's colour round them. Nothing there was made of brick.
local function shellShards(builder: Builder, random: Random, count: number)
	local size = builder.size
	for _ = 1, count do
		local frame = CFrame.new(
			random:NextNumber(-0.32, 0.32) * size.X,
			random:NextNumber(-1, 1),
			random:NextNumber(-0.32, 0.32) * size.Z
		) * CFrame.Angles(0, random:NextNumber(0, 6.28), random:NextNumber(-0.35, 0.35)) * CFrame.Angles(
			-random:NextNumber(0.1, 0.8),
			0,
			0
		)
		local wide = random:NextNumber(7, 12)
		-- Three plates, each leaning in a little more than the last, read as a curve.
		for step = 1, 3 do
			local tall = if step == 2 then 1.8 else 5 - step * 0.6
			frame *= CFrame.new(0, tall / 2, 0)
			box(
				builder,
				Vector3.new(wide * (1.1 - step * 0.16), tall, 1),
				frame,
				if step == 2 then builder.accent else rgb(214, 212, 208),
				Material.SmoothPlastic
			)
			frame *= CFrame.new(0, tall / 2 - 0.2, 0) * CFrame.Angles(0.36, 0, 0)
		end
	end
end

-- Slumped slabs, steel and dust-coloured spoil in the building's own colours.
-- From far off only a few big slabs, so that a flattened city is a field of ruins and not
-- of clean tarmac.
function BuildingKit.BuildRubble(plan: BuildingPlan, isFar: boolean?): Built
	local builder = makeBuilder(plan, 2)
	local random = Random.new(plan.seed + 91)
	local size = plan.size
	local pile = math.clamp(size.Y * 0.11, 3, 17)
	local count = if isFar
		then math.clamp(math.floor(size.X * size.Z / 420), 2, 4)
		else math.clamp(math.floor(size.X * size.Z / 130), 6, 16)
	local broad = if isFar then 1.9 else 1
	local isMoon = WorldPlan.IsMoon(builder.origin.X)
	local dust = if isMoon then rgb(120, 121, 130) else rgb(128, 122, 114)
	for index = 1, count do
		local ring = math.sqrt(random:NextNumber())
		local angle = random:NextNumber(0, math.pi * 2)
		local x = math.cos(angle) * ring * size.X * 0.46
		local z = math.sin(angle) * ring * size.Z * 0.46
		local height = pile * (1.15 - ring) * random:NextNumber(0.5, 1.1) + 1.5
		local slab =
			Vector3.new(random:NextNumber(5, 14) * broad, height, random:NextNumber(5, 13) * broad)
		local dusty = builder.wall.color:Lerp(dust, random:NextNumber(0.25, 0.7))
		box(
			builder,
			slab,
			CFrame.new(x, height * 0.3, z)
				* CFrame.Angles(
					random:NextNumber(-0.5, 0.5),
					random:NextNumber(0, 6.28),
					random:NextNumber(-0.5, 0.5)
				),
			dusty,
			if index % 3 == 0 then Material.Rock else builder.wall.material
		)
	end
	if isFar then
		return { model = builder.model, parts = builder.parts, core = builder.core }
	end
	-- A few lengths of the real wall stick out, so the wreck still reads as the
	-- building it was. Panels are one-sided, hence the slab behind each.
	if isMoon then
		shellShards(builder, random, if size.Y > 40 then 4 elseif size.Y > 24 then 3 else 2)
	elseif not CYLINDRICAL[plan.kind] and string.sub(plan.kind, 1, 4) ~= "Core" then
		local family = SILHOUETTE_FAMILY[plan.kind]
			or if plan.kind == "House" or plan.kind == "Barn"
				then "Siding"
				elseif plan.kind == "Habitat" then "Factory"
				else familyFor(builder)
		local tall = size.Y > 40
		for index = 1, if tall then 4 elseif size.Y > 24 then 2 else 1 do
			local frame = CFrame.new(
				random:NextNumber(-0.3, 0.3) * size.X,
				-random:NextNumber(1, 4),
				random:NextNumber(-0.3, 0.3) * size.Z
			) * CFrame.Angles(0, random:NextNumber(0, 6.28), random:NextNumber(-0.3, 0.3)) * CFrame.Angles(
				-random:NextNumber(0.25, 1.1),
				0,
				0
			)
			local bays = if tall and index % 2 == 0 then 3 else 2
			local floors = if tall and index <= 2 then 2 else 1
			piece(
				builder,
				`{family}_{bays}x{floors}`,
				if family == "Balcony" then "Stucco" else family,
				frame,
				Vector3.one,
				builder.wall.color
			)
			box(
				builder,
				Vector3.new(bays * 8 - 0.4, floors * 10 - 0.4, 1.4),
				frame * CFrame.new(0, floors * 5, -2.2),
				rgb(128, 122, 114),
				Material.Concrete
			)
		end
	end
	for _ = 1, 5 do
		trim(
			builder,
			Vector3.new(0.6, random:NextNumber(9, 18), 0.6),
			CFrame.new(
				random:NextNumber(-0.4, 0.4) * size.X,
				pile * 0.5,
				random:NextNumber(-0.4, 0.4) * size.Z
			)
				* CFrame.Angles(random:NextNumber(-0.9, 0.9), 0, random:NextNumber(-0.9, 0.9)),
			if isMoon then rgb(142, 146, 158) else rgb(108, 74, 60),
			if isMoon then Material.Metal else Material.CorrodedMetal
		)
	end
	return { model = builder.model, parts = builder.parts, core = builder.core }
end

BuildingKit.PropKit = PropKit

return table.freeze(BuildingKit)
