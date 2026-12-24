--!strict

-- Assembles buildings from the Blender city kit, with native parts for the odd
-- shapes. Up close walls are modelled panels; further off each stack of storeys
-- is one textured box, so the skyline keeps its windows for a handful of parts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KitPieces = require(ReplicatedStorage.Shared.World.KitPieces)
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

export type Built = { model: Model, parts: { BasePart }, core: { [BasePart]: boolean } }

type Builder = {
	model: Model,
	origin: CFrame,
	random: Random,
	detail: number,
	parts: { BasePart },
	core: { [BasePart]: boolean },
	wall: Finish,
	trim: Color3,
	roof: Color3,
	accent: Color3,
	size: Vector3,
	variant: number,
	barn: boolean,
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
	piece(builder, `Roof{shape}`, "Tiles", CFrame.new(0, 9.6 * rise, 0), scale, builder.roof)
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

local function coolingTower(builder: Builder)
	local size = builder.size
	local rings = if builder.detail >= 2 then 9 else 5
	local step = size.Y / rings
	for index = 1, rings do
		local t = (index - 0.5) / rings
		-- Hyperbolic waist about two thirds of the way up.
		local radius = 0.62 + 0.38 * ((t - 0.68) / 0.68) ^ 2
		cylinder(
			builder,
			size.X * radius,
			step + 0.4,
			CFrame.new(0, step * (index - 0.5), 0),
			if index % 2 == 0 then rgb(196, 192, 184) else rgb(206, 202, 194),
			Material.Concrete
		)
	end
	local top = size.X * (0.62 + 0.38 * (0.32 / 0.68) ^ 2)
	cylinder(
		builder,
		top * 0.86,
		0.6,
		CFrame.new(0, size.Y + 0.1, 0),
		rgb(60, 62, 66),
		Material.Concrete
	)
	cylinder(
		builder,
		top + 1.4,
		2,
		CFrame.new(0, size.Y - 1.6, 0),
		rgb(196, 74, 58),
		Material.Concrete
	)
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
	cylinder(
		builder,
		size.X * 0.42,
		size.Y * 0.4,
		CFrame.new(0, 14 + size.Y * 0.2, 0),
		builder.trim,
		Material.Concrete
	)
	local dome = math.min(size.X * 0.9, size.Y * 0.62)
	ball(
		builder,
		dome,
		CFrame.new(0, size.Y - dome * 0.38, 0),
		rgb(236, 238, 236),
		Material.SmoothPlastic
	)
	cylinder(
		builder,
		dome * 0.8,
		2.4,
		CFrame.new(0, size.Y - dome * 0.74, 0),
		builder.accent,
		Material.Metal
	)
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

local function coreHarbour(builder: Builder)
	local size = builder.size
	-- Hangar base with a sail-shaped control tower.
	street(builder, LOBBY, size.X, size.Z, 14, rgb(246, 244, 238))
	walls(builder, "Glass", 0, 0, size.X, size.Z, 14, 20, rgb(246, 244, 238))
	roof(builder, "RingFin", 0, 0, size.X, size.Z, 34, rgb(58, 116, 140))
	local rise = size.Y - 40
	for index, offset in { -7, 7 } do
		wedge(
			builder,
			Vector3.new(5, rise * (if index == 1 then 1 else 0.82), 44),
			CFrame.new(offset, 36 + rise * (if index == 1 then 0.5 else 0.41), 2),
			rgb(250, 250, 248),
			Material.SmoothPlastic
		)
	end
	walls(builder, "Glass", 0, 12, 14, 20, 36, rise * 0.72, rgb(70, 206, 214))
	trim(
		builder,
		Vector3.new(1.4, rise, 1.4),
		CFrame.new(-7, 36 + rise / 2, 24.4),
		rgb(86, 240, 236),
		Material.Neon
	)
	cylinder(builder, 30, 2, CFrame.new(18, 38, -14), rgb(66, 74, 84), Material.Asphalt)
	trim(
		builder,
		Vector3.new(3, 0.4, 14),
		CFrame.new(18, 39.2, -14),
		rgb(250, 250, 250),
		Material.SmoothPlastic
	)
	mast(builder, -7, 22, size.Y - 6, 24)
end

local function coreIndustrial(builder: Builder)
	local size = builder.size
	cylinder(builder, size.X, 16, CFrame.new(0, 8, 0), rgb(120, 124, 128), Material.Concrete)
	cylinder(
		builder,
		size.X * 0.86,
		60,
		CFrame.new(0, 46, 0),
		rgb(190, 186, 176),
		Material.Concrete
	)
	ball(builder, size.X * 0.86, CFrame.new(0, 76, 0), rgb(206, 202, 192), Material.Concrete)
	for index = 0, 3 do
		cylinder(
			builder,
			size.X * 0.9,
			2,
			CFrame.new(0, 24 + index * 15, 0),
			rgb(255, 170, 60),
			Material.Neon
		).CastShadow =
			false
	end
	cylinder(
		builder,
		15,
		size.Y - 90,
		CFrame.new(0, 90 + (size.Y - 90) / 2, 0),
		rgb(84, 88, 94),
		Material.Metal
	)
	for index = 0, 4 do
		cylinder(
			builder,
			26 - index * 2,
			2.4,
			CFrame.new(0, 104 + index * (size.Y - 112) / 4, 0),
			rgb(104, 214, 255),
			Material.Neon
		).CastShadow =
			false
	end
	ball(builder, 17, CFrame.new(0, size.Y, 0), rgb(150, 236, 255), Material.Neon)
	for index = 0, 3 do
		local frame = CFrame.Angles(0, index * math.pi / 2 + math.pi / 4, 0)
		box(
			builder,
			Vector3.new(8, 104, 8),
			frame * CFrame.new(0, 52, -size.X * 0.56),
			rgb(138, 74, 56),
			Material.Brick
		)
		box(
			builder,
			Vector3.new(10, 5, 10),
			frame * CFrame.new(0, 105, -size.X * 0.56),
			rgb(222, 156, 52),
			Material.Metal
		)
		box(
			builder,
			Vector3.new(3, 3, size.X * 0.4),
			frame * CFrame.new(0, 88, -size.X * 0.42),
			rgb(84, 88, 94),
			Material.Metal
		)
	end
end

local function coreFortress(builder: Builder)
	local size = builder.size
	box(
		builder,
		Vector3.new(size.X, 18, size.Z),
		CFrame.new(0, 9, 0),
		rgb(112, 116, 112),
		Material.Concrete
	)
	box(
		builder,
		Vector3.new(size.X * 0.78, 16, size.Z * 0.78),
		CFrame.new(0, 26, 0),
		rgb(134, 136, 132),
		Material.Concrete
	)
	local height = size.Y - 40
	for index = 0, 3 do
		local frame = CFrame.Angles(0, index * math.pi / 2, 0)
		wedge(
			builder,
			Vector3.new(16, height, 15),
			frame * CFrame.new(0, 34 + height / 2, -14),
			rgb(88, 94, 98),
			Material.Slate
		)
	end
	box(
		builder,
		Vector3.new(9, height + 12, 9),
		CFrame.new(0, 34 + height / 2, 0) * CFrame.Angles(0, math.pi / 4, 0),
		rgb(166, 128, 255),
		Material.Neon
	)
	for index = 1, 3 do
		local y = 34 + height * (0.3 + index * 0.2)
		local ring = 50 - index * 7
		for side = 0, 7 do
			local frame = CFrame.Angles(0, side * math.pi / 4, 0)
			box(
				builder,
				Vector3.new(ring * 0.43, 3, 3),
				frame * CFrame.new(0, y, -ring / 2),
				rgb(74, 80, 86),
				Material.Metal
			)
		end
	end
	ball(builder, 15, CFrame.new(0, size.Y + 6, 0), rgb(196, 170, 255), Material.Neon)
end

-- A prop from Blender, stretched to fit. Its lit half is dimmed like any window.
local function placed(builder: Builder, name: string, offset: CFrame, scale: Vector3, tint: Color3?)
	for _, half in { name, `{name}_Glow` } do
		local part = PropPieces.Place(half, CFrame.identity)
		local pivot = part.PivotOffset
		part.Size *= scale
		part.PivotOffset = pivot.Rotation + pivot.Position * scale
		part:PivotTo(builder.origin * offset)
		if half ~= name then
			part.Material = Material.Neon
			part.Color = builder.accent:Lerp(Color3.new(), 0.25)
		elseif tint then
			local sheet = part:FindFirstChildOfClass("SurfaceAppearance")
			if sheet then
				sheet.Color = tint
			end
		end
		part.Parent = builder.model
		table.insert(builder.parts, part)
	end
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

local function coreReef(builder: Builder)
	placed(builder, "PearlCore", CFrame.identity, Vector3.one)
end

local function coreFoundry(builder: Builder)
	placed(builder, "ForgeCore", CFrame.identity, Vector3.one)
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
	CoreHarbour = coreHarbour,
	CoreIndustrial = coreIndustrial,
	CoreFortress = coreFortress,
	Habitat = habitat,
	Lab = lab,
	CoreReef = coreReef,
	CoreFoundry = coreFoundry,
}

local CYLINDRICAL = { CoolingTower = true, Silo = true, CoreIndustrial = true, Lab = true }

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
		wall = pick(paint, palette.walls),
		trim = pick(paint, palette.trims),
		roof = pick(paint, palette.roofs),
		accent = pick(paint, palette.accents),
		size = plan.size,
		variant = Random.new(plan.seed + 5):NextInteger(0, 999),
		barn = plan.kind == "Barn",
	}
end

function BuildingKit.Build(plan: BuildingPlan, detail: number): Built
	local builder = makeBuilder(plan, detail)
	local construct = BUILDERS[plan.kind] or officeSlab
	construct(builder)
	return { model = builder.model, parts = builder.parts, core = builder.core }
end

local SILHOUETTE_FAMILY: { [string]: string } = {
	GlassTower = "Glass",
	DecoTower = "Deco",
	OfficeSlab = "Office",
	Hotel = "Balcony",
	Warehouse = "Factory",
	Plant = "Factory",
	BrutalTower = "Brutal",
	Bunker = "Brutal",
	Radar = "Brutal",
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
			if kind == "CoreIndustrial"
				then rgb(190, 186, 176)
				elseif kind == "Lab" then rgb(150, 190, 198)
				else rgb(202, 200, 194),
			Material.Concrete
		)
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
	elseif string.sub(kind, 1, 4) == "Core" then
		-- Four landmarks on the whole island, so they can afford their real shape.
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

-- Slumped slabs, steel and dust-coloured spoil in the building's own colours.
function BuildingKit.BuildRubble(plan: BuildingPlan): Built
	local builder = makeBuilder(plan, 2)
	local random = Random.new(plan.seed + 91)
	local size = plan.size
	local pile = math.clamp(size.Y * 0.11, 3, 17)
	local count = math.clamp(math.floor(size.X * size.Z / 130), 6, 16)
	for index = 1, count do
		local ring = math.sqrt(random:NextNumber())
		local angle = random:NextNumber(0, math.pi * 2)
		local x = math.cos(angle) * ring * size.X * 0.46
		local z = math.sin(angle) * ring * size.Z * 0.46
		local height = pile * (1.15 - ring) * random:NextNumber(0.5, 1.1) + 1.5
		local slab = Vector3.new(random:NextNumber(5, 14), height, random:NextNumber(5, 13))
		local dusty = builder.wall.color:Lerp(rgb(128, 122, 114), random:NextNumber(0.25, 0.7))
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
	-- A few lengths of the real wall stick out, so the wreck still reads as the
	-- building it was. Panels are one-sided, hence the slab behind each.
	if not CYLINDRICAL[plan.kind] and string.sub(plan.kind, 1, 4) ~= "Core" then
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
			rgb(108, 74, 60),
			Material.CorrodedMetal
		)
	end
	return { model = builder.model, parts = builder.parts, core = builder.core }
end

BuildingKit.PropKit = PropKit

return table.freeze(BuildingKit)
