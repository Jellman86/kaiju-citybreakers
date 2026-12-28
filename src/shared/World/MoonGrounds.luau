--!strict
--!native
--!optimize 2

-- What lies between the last street of a city on the moon and the glass: a promenade along
-- the wall, and behind it gardens, mines, landing pads or dishes, each city its own. This is
-- only the layout, worked out from the same plan and the same dice wherever it is asked for;
-- MoonGroundsScene draws it on every player's own device. Nothing here is on the server but
-- the floor (FloorAt), which TerrainSculptor paints.
--
-- To change a city, change its recipe: RECIPES has everything there is and how much of it.
-- Whatever finds no room between the streets is made smaller, and then left out.
local WorldPlan = require(script.Parent.WorldPlan)

export type Shape = "Block" | "Cylinder" | "Ball" | "Wedge" | "Mesh" | "Tree" | "Cargo"
export type Piece = {
	shape: Shape,
	-- Of a part, or how big a Mesh, Tree or Cargo is against how it was made (in X).
	size: Vector3,
	-- In the world. A cylinder lies along X. What is made of a mesh stands on its foot.
	frame: CFrame,
	colour: Color3,
	material: string,
	-- What a Mesh or a Tree is called, and the colour of its lit half if it has one.
	name: string?,
	glow: Color3?,
	clear: number?,
	shine: number?,
	-- Whether it stops people, vehicles, shots and sight (CoversOf). A kaiju never.
	solid: boolean?,
	light: { range: number, brightness: number }?,
}
-- What falls or is flattened as one. The kinds are CityDecorController's; nothing happens
-- to what is Fixed.
export type Thing = {
	kind: "Fixed" | "Bed" | "Tree" | "Lamp" | "Tower" | "Machine",
	at: Vector3,
	reach: number?,
	pieces: { Piece },
	-- What the server knows it by, if any of it is solid.
	id: string?,
}
-- The solid pieces of one thing as plain parts, and what a kaiju has to do to be rid of them.
export type Solid = { shape: "Block" | "Cylinder" | "Ball" | "Wedge", size: Vector3, frame: CFrame }
export type Cover = { id: string, at: Vector3, reach: number?, top: number, solids: { Solid } }
-- What is drawn and put away together.
export type Group = {
	what: string,
	center: Vector3,
	reach: number,
	range: number,
	things: { Thing },
}

local MoonGrounds = {}

local rgb = Color3.fromRGB

-- Which way the blue planet hangs, in radians: up from the horizon, and round from north.
-- MoonSky puts it there and every dish on the moon looks at it.
MoonGrounds.PlanetUp = math.rad(21)
MoonGrounds.PlanetRound = math.rad(38)
MoonGrounds.PlanetWay = Vector3.new(
	math.sin(MoonGrounds.PlanetRound) * math.cos(MoonGrounds.PlanetUp),
	math.sin(MoonGrounds.PlanetUp),
	-math.cos(MoonGrounds.PlanetRound) * math.cos(MoonGrounds.PlanetUp)
)

-- The promenade: how far from the middle, how wide, and in how many straight lengths.
local WALK_REACH, WALK_WIDTH, WALK_PARTS = 441, 20, 48
local WALK_SECTORS = 12
-- Nothing else stands further out than this.
local PLOT_LIMIT = 424
-- Bare ground between one plot and the next, and beside a street's pavement.
local PLOT_GAP = 9
local VERGE = 5
local ROADSIDE = 9
local GATE_ROOM = 50
local GUN_ROOM = 22
-- Free ground is looked for on a grid this fine.
local GRID = 10
-- How near the camera has to be: what is big, and what is small.
local FAR, NEAR = 900, 300

type Plot = {
	-- A builder of BUILDERS below.
	what: string,
	count: number,
	-- Half as wide as it would like to be, and as it can put up with.
	radius: number,
	least: number,
	-- For what is long: how long, end to end, and `radius` is half its width.
	long: number?,
	shortest: number?,
	-- Small ones are drawn only from close by.
	small: boolean?,
}
type Walk = {
	deck: Color3,
	material: string,
	-- The strip along the side of the city.
	edge: Color3,
	lamp: Color3,
	bench: Color3,
	planter: Color3,
	-- What grows in the planters.
	hedge: { Color3 },
	trees: { string },
}
-- What runs from a plot out to the promenade: a path, or a cable with a light at its end.
type Spur = {
	width: number,
	height: number,
	colour: Color3,
	material: string,
	light: Color3?,
}
export type Recipe = { floor: string, walk: Walk, spur: Spur?, plots: { Plot } }

local RECIPES: { [string]: Recipe } = {
	-- Glasshouses and terraced beds. Everything the moon eats.
	MoonGardens = {
		floor = "Lawn",
		walk = {
			deck = rgb(190, 150, 108),
			material = "WoodPlanks",
			edge = rgb(236, 232, 222),
			lamp = rgb(255, 208, 170),
			bench = rgb(236, 232, 222),
			planter = rgb(226, 222, 212),
			hedge = { rgb(226, 92, 138), rgb(250, 246, 236), rgb(150, 96, 200) },
			trees = { "Maple", "Broadleaf" },
		},
		spur = { width = 7, height = 0.45, colour = rgb(214, 198, 168), material = "Sand" },
		plots = {
			{ what = "RingGarden", count = 4, radius = 48, least = 28 },
			{ what = "Pond", count = 2, radius = 30, least = 17 },
			{ what = "Orchard", count = 3, radius = 32, least = 21 },
			{ what = "CropRows", count = 2, radius = 26, least = 17 },
			{ what = "FlowerBed", count = 6, radius = 13, least = 9, small = true },
		},
	},
	-- An open-cast mine: what was dug up, and what digs it.
	DeepDig = {
		floor = "Rust",
		walk = {
			deck = rgb(92, 88, 90),
			material = "DiamondPlate",
			edge = rgb(222, 120, 48),
			lamp = rgb(255, 150, 84),
			bench = rgb(222, 120, 48),
			planter = rgb(112, 104, 102),
			hedge = {},
			trees = {},
		},
		plots = {
			{ what = "Quarry", count = 2, radius = 58, least = 46 },
			{ what = "Rails", count = 1, radius = 10, least = 10, long = 130, shortest = 70 },
			{ what = "Conveyor", count = 2, radius = 13, least = 13, long = 104, shortest = 64 },
			{ what = "OreBays", count = 3, radius = 30, least = 20 },
			{ what = "Silos", count = 2, radius = 24, least = 16 },
			{ what = "WorkLight", count = 4, radius = 9, least = 7, small = true },
		},
	},
	-- An apron of concrete with everything that flies parked on it.
	RocketPort = {
		floor = "Apron",
		walk = {
			deck = rgb(196, 196, 200),
			material = "Concrete",
			edge = rgb(240, 126, 48),
			lamp = rgb(255, 226, 196),
			bench = rgb(74, 78, 88),
			planter = rgb(228, 228, 230),
			hedge = { rgb(98, 144, 84) },
			trees = {},
		},
		plots = {
			{ what = "Crawler", count = 1, radius = 23, least = 23, long = 170, shortest = 80 },
			{ what = "LandingPad", count = 3, radius = 46, least = 30 },
			{ what = "FuelFarm", count = 2, radius = 36, least = 24 },
			{ what = "CargoPark", count = 2, radius = 30, least = 22 },
			{ what = "PipeRun", count = 2, radius = 7, least = 7, long = 100, shortest = 50 },
			{ what = "WorkLight", count = 5, radius = 9, least = 7, small = true },
		},
	},
	-- It listens. Everything looks the same way: at home.
	EchoStation = {
		floor = "Frost",
		walk = {
			deck = rgb(158, 168, 184),
			material = "Metal",
			edge = rgb(240, 244, 250),
			lamp = rgb(190, 226, 255),
			bench = rgb(206, 74, 62),
			planter = rgb(232, 236, 242),
			hedge = { rgb(112, 158, 120) },
			trees = {},
		},
		spur = {
			width = 1.6,
			height = 0.7,
			colour = rgb(62, 66, 76),
			material = "Rubber",
			light = rgb(96, 176, 255),
		},
		plots = {
			{ what = "BigDish", count = 3, radius = 32, least = 22 },
			{ what = "Modules", count = 1, radius = 14, least = 14, long = 92, shortest = 62 },
			{ what = "Mirrors", count = 2, radius = 34, least = 22 },
			{ what = "SmallDish", count = 8, radius = 14, least = 9 },
		},
	},
}
MoonGrounds.Recipes = table.freeze(RECIPES)

-- ---- room ------------------------------------------------------------------------

type Box = { x: number, z: number, ax: number, az: number, halfA: number, halfB: number }
type Line = { ax: number, az: number, bx: number, bz: number, half: number }
type Taken = { x: number, z: number, radius: number }
type Land = { center: Vector3, boxes: { Box }, lines: { Line }, rounds: { Taken }, turn: number }

local lands = {} :: { [string]: Land }

-- Everything of a city that has to stay clear.
local function landOf(city: WorldPlan.CityPlan): Land
	local known = lands[city.cityId]
	if known then
		return known
	end
	local plan = WorldPlan.Get()
	local land: Land = { center = city.center, boxes = {}, lines = {}, rounds = {}, turn = 0 }
	local function box(frame: CFrame, halfA: number, halfB: number)
		local axis = frame.XVector
		table.insert(land.boxes, {
			x = frame.X,
			z = frame.Z,
			ax = axis.X,
			az = axis.Z,
			halfA = halfA,
			halfB = halfB,
		})
	end
	for _, block in plan.blocks do
		if block.cityId == city.cityId then
			box(block.frame, block.size.X / 2, block.size.Y / 2)
			local axis = block.frame.XVector
			land.turn = math.atan2(-axis.Z, axis.X)
		end
	end
	for _, junction in plan.junctions do
		if junction.cityId == city.cityId then
			box(junction.frame, junction.halfX + VERGE, junction.halfZ + VERGE)
		end
	end
	for _, street in plan.streets do
		if street.cityId == city.cityId then
			table.insert(land.lines, {
				ax = street.from.X,
				az = street.from.Z,
				bx = street.to.X,
				bz = street.to.Z,
				half = street.halfWidth + VERGE,
			})
		end
	end
	for _, highway in plan.highways do
		for index = 2, #highway.points do
			local a, b = highway.points[index - 1].position, highway.points[index].position
			local near = ((a - city.center) * Vector3.new(1, 0, 1)).Magnitude
			local next = ((b - city.center) * Vector3.new(1, 0, 1)).Magnitude
			if math.min(near, next) > WorldPlan.DomeRadius + 40 then
				continue
			end
			table.insert(land.lines, {
				ax = a.X,
				az = a.Z,
				bx = b.X,
				bz = b.Z,
				half = highway.halfWidth + ROADSIDE,
			})
			if (near < WorldPlan.DomeRadius) ~= (next < WorldPlan.DomeRadius) then
				local gate = a:Lerp(b, (WorldPlan.DomeRadius - near) / (next - near))
				table.insert(land.rounds, { x = gate.X, z = gate.Z, radius = GATE_ROOM })
			end
		end
	end
	for _, group in { city.turretSites, city.powerGuns } do
		for _, site in group do
			table.insert(land.rounds, { x = site.X, z = site.Z, radius = GUN_ROOM })
		end
	end
	for _, at in { city.spawn.Position, city.hub.Position, city.factory.Position } do
		table.insert(land.rounds, { x = at.X, z = at.Z, radius = GUN_ROOM })
	end
	lands[city.cityId] = land
	return land
end

local function roomIn(land: Land, x: number, z: number): number
	local best = math.huge
	for _, box in land.boxes do
		local dx, dz = x - box.x, z - box.z
		local a = math.abs(dx * box.ax + dz * box.az) - box.halfA
		local b = math.abs(dz * box.ax - dx * box.az) - box.halfB
		local away = if a > 0 and b > 0 then math.sqrt(a * a + b * b) else math.max(a, b)
		best = math.min(best, away)
	end
	for _, line in land.lines do
		local dx, dz = line.bx - line.ax, line.bz - line.az
		local px, pz = x - line.ax, z - line.az
		local t = math.clamp((px * dx + pz * dz) / math.max(dx * dx + dz * dz, 0.01), 0, 1)
		local ex, ez = px - dx * t, pz - dz * t
		best = math.min(best, math.sqrt(ex * ex + ez * ez) - line.half)
	end
	for _, round in land.rounds do
		local dx, dz = x - round.x, z - round.z
		best = math.min(best, math.sqrt(dx * dx + dz * dz) - round.radius)
	end
	return best
end

-- How far a place is from everything in its city that has to stay clear: streets, blocks,
-- the roads out, guns, and where people start. Less than nothing on top of one of them.
function MoonGrounds.Room(city: WorldPlan.CityPlan, x: number, z: number): number
	return roomIn(landOf(city), x, z)
end

-- What the ground under the glass is made of, by the name TerrainSculptor knows it by.
-- Nil everywhere else on the moon.
type Floor = { x: number, z: number, name: string }
local floors = nil :: { Floor }?
function MoonGrounds.FloorAt(x: number, z: number): string?
	local known = floors
	if not known then
		known = {}
		for _, city in WorldPlan.CitiesOf(WorldPlan.Moon.id) do
			local recipe = RECIPES[city.cityId]
			if recipe then
				table.insert(
					known :: { Floor },
					{ x = city.center.X, z = city.center.Z, name = recipe.floor }
				)
			end
		end
		floors = known
	end
	local reach = WorldPlan.DomeRadius - 2
	for _, floor in known :: { Floor } do
		local dx, dz = x - floor.x, z - floor.z
		if dx * dx + dz * dz < reach * reach then
			return floor.name
		end
	end
	return nil
end

-- ---- pieces ----------------------------------------------------------------------

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
local WHITE = rgb(236, 236, 234)
local STEEL = rgb(150, 156, 166)
local DARK = rgb(62, 66, 76)
local ORANGE = rgb(240, 126, 48)
local FOIL = rgb(206, 158, 86)

local function add(
	thing: Thing,
	shape: Shape,
	size: Vector3,
	frame: CFrame,
	colour: Color3,
	material: string
): Piece
	local piece: Piece = {
		shape = shape,
		size = size,
		frame = frame,
		colour = colour,
		material = material,
	}
	table.insert(thing.pieces, piece)
	return piece
end

local function block(
	thing: Thing,
	size: Vector3,
	frame: CFrame,
	colour: Color3,
	material: string
): Piece
	return add(thing, "Block", size, frame, colour, material)
end

-- An upright drum or a flat disc: the middle of its foot, how far up its top is.
local function drum(
	thing: Thing,
	foot: CFrame,
	radius: number,
	from: number,
	to: number,
	colour: Color3,
	material: string
): Piece
	return add(
		thing,
		"Cylinder",
		Vector3.new(to - from, radius * 2, radius * 2),
		foot * CFrame.new(0, (from + to) / 2, 0) * UPRIGHT,
		colour,
		material
	)
end

-- A square beam or a round pipe from one point to another, both seen from `frame`.
local function beam(
	thing: Thing,
	frame: CFrame,
	from: Vector3,
	to: Vector3,
	thick: number,
	colour: Color3,
	material: string,
	isRound: boolean?
): Piece
	local a, b = frame * from, frame * to
	local along = b - a
	local up = if math.abs(along.Unit.Y) > 0.95 then frame.ZVector else Vector3.yAxis
	local middle = CFrame.lookAt((a + b) / 2, b, up)
	if isRound then
		return add(
			thing,
			"Cylinder",
			Vector3.new(along.Magnitude, thick, thick),
			middle * CFrame.Angles(0, math.pi / 2, 0),
			colour,
			material
		)
	end
	return block(thing, Vector3.new(thick, thick, along.Magnitude), middle, colour, material)
end

local function mesh(
	thing: Thing,
	name: string,
	frame: CFrame,
	scale: number,
	glow: Color3?,
	tint: Color3?
): Piece
	local piece = add(thing, "Mesh", Vector3.one * scale, frame, tint or WHITE, "Plastic")
	piece.name = name
	piece.glow = glow
	return piece
end

local function tree(thing: Thing, name: string, frame: CFrame, scale: number)
	add(thing, "Tree", Vector3.one * scale, frame, WHITE, "Plastic").name = name
end

type Dice = WorldPlan.Dice
type Site = {
	frame: CFrame,
	-- Half its width, and half its length if it is long.
	radius: number,
	half: number,
	dice: Dice,
	recipe: Recipe,
	things: { Thing },
	-- Which one of its kind this is, from 1.
	number: number,
}

local function thingAt(site: Site, kind: any, frame: CFrame, reach: number?): Thing
	local thing: Thing = { kind = kind, at = frame.Position, reach = reach, pieces = {} }
	table.insert(site.things, thing)
	return thing
end

-- A flat pan with a rim of petals that lean in, looking along LookVector, and what it
-- listens with in front.
local DISH_PAN, DISH_LEAN = 0.8, math.rad(34)
local function dish(thing: Thing, frame: CFrame, radius: number, petals: number, colour: Color3)
	add(
		thing,
		"Cylinder",
		Vector3.new(radius * 0.12, radius * DISH_PAN * 2, radius * DISH_PAN * 2),
		frame * CFrame.new(0, 0, radius * 0.06) * CFrame.Angles(0, math.pi / 2, 0),
		colour,
		"SmoothPlastic"
	)
	-- What makes it look deep from behind.
	add(
		thing,
		"Cylinder",
		Vector3.new(radius * 0.16, radius * 0.9, radius * 0.9),
		frame * CFrame.new(0, 0, radius * 0.19) * CFrame.Angles(0, math.pi / 2, 0),
		colour,
		"SmoothPlastic"
	)
	local inner = radius * (DISH_PAN - 0.05)
	local long = (radius - inner) / math.cos(DISH_LEAN)
	local wide = 2 * radius * math.tan(math.pi / petals)
	for index = 1, petals do
		block(
			thing,
			Vector3.new(wide, long, radius * 0.02 + 0.2),
			frame
				* CFrame.Angles(0, 0, index * math.pi * 2 / petals)
				* CFrame.new(0, inner, 0)
				* CFrame.Angles(-DISH_LEAN, 0, 0)
				* CFrame.new(0, long / 2, 0),
			colour,
			"SmoothPlastic"
		)
	end
	beam(
		thing,
		frame,
		Vector3.zero,
		Vector3.new(0, 0, -radius * 0.86),
		radius * 0.05 + 0.2,
		DARK,
		"Metal",
		true
	)
end
MoonGrounds.Dish = dish

-- ---- what stands on a plot -------------------------------------------------------

local BUILDERS: { [string]: (site: Site) -> () } = {}

-- Clear colours for what grows, light enough to tell apart under lamps.
local CROPS = {
	rgb(132, 190, 70),
	rgb(196, 70, 104),
	rgb(236, 186, 86),
	rgb(70, 152, 118),
	rgb(168, 214, 104),
	rgb(146, 92, 176),
}
local GROW = rgb(255, 190, 160)
local PATH = rgb(214, 198, 168)

-- Two long lamps on posts over whatever is below.
local function growLamps(site: Site, reach: number, height: number)
	for side = -1, 1, 2 do
		local x = side * reach * 0.42
		local half = reach * 0.82
		local lamp = thingAt(site, "Lamp", site.frame * CFrame.new(x, 0, half))
		for _, z in { -half, half } do
			beam(
				lamp,
				site.frame,
				Vector3.new(x, 0, z),
				Vector3.new(x, height, z),
				1,
				WHITE,
				"Metal",
				true
			)
		end
		block(
			lamp,
			Vector3.new(3, 0.9, half * 2 + 2),
			site.frame * CFrame.new(x, height, 0),
			WHITE,
			"Metal"
		)
		local lit = block(
			lamp,
			Vector3.new(1.8, 0.4, half * 2 - 2),
			site.frame * CFrame.new(x, height - 0.6, 0),
			GROW,
			"Neon"
		)
		if side == 1 then
			lit.light = { range = reach * 1.1, brightness = 0.9 }
		end
	end
end

-- Rings of beds, each a step higher than the one round it, round a tree.
function BUILDERS.RingGarden(site: Site)
	local radius = site.radius
	local beds = thingAt(site, "Bed", site.frame, radius * 0.8)
	local first = site.number * 2
	for ring = 0, 2 do
		local out = radius * (1 - ring * 0.27)
		local top = 1.8 + ring * 2
		drum(beds, site.frame, out, -0.6, top, CROPS[(first + ring) % #CROPS + 1], "LeafyGrass")
		drum(beds, site.frame, out - radius * 0.16, -0.6, top + 0.2, PATH, "Sand")
	end
	drum(beds, site.frame, radius * 0.17, -0.6, 7.6, WHITE, "Concrete")
	local middle = thingAt(site, "Tree", site.frame)
	tree(middle, "Maple", site.frame * CFrame.new(0, 7.4, 0), radius / 48 * 0.56)
	for index = 1, 5 do
		local spot = site.frame
			* CFrame.Angles(0, index * math.pi * 2 / 5, 0)
			* CFrame.new(0, 3.4, radius * 0.65)
		tree(thingAt(site, "Tree", spot), "Bush", spot, 0.5 * site.dice:NextNumber(0.85, 1.15))
	end
	growLamps(site, radius, 23)
end

function BUILDERS.Pond(site: Site)
	local radius = site.radius
	local pond = thingAt(site, "Fixed", site.frame)
	drum(pond, site.frame, radius, -0.8, 1.2, rgb(208, 204, 194), "Pavement")
	local water =
		drum(pond, site.frame, radius * 0.88, -0.8, 1.3, rgb(66, 150, 186), "SmoothPlastic")
	water.shine = 0.22
	for index = 1, 3 do
		local lily = site.frame
			* CFrame.Angles(0, index * 2.1 + site.number, 0)
			* CFrame.new(0, 0, radius * site.dice:NextNumber(0.45, 0.68))
		drum(pond, lily, radius * 0.1, 1, 1.42, rgb(96, 168, 82), "LeafyGrass")
	end
	local isle = site.frame * CFrame.new(radius * 0.16, 0, -radius * 0.1)
	drum(pond, isle, radius * 0.24, -0.8, 2, rgb(118, 158, 82), "Grass")
	local willow = isle * CFrame.new(0, 1.8, 0)
	tree(thingAt(site, "Tree", willow), "Broadleaf", willow, 0.46)
end

function BUILDERS.Orchard(site: Site)
	local radius = site.radius
	local soil = thingAt(site, "Fixed", site.frame)
	local side = radius * 1.36
	block(
		soil,
		Vector3.new(side + 3, 1.6, side + 3),
		site.frame * CFrame.new(0, -0.2, 0),
		WHITE,
		"Concrete"
	)
	block(
		soil,
		Vector3.new(side, 1.6, side),
		site.frame * CFrame.new(0, 0, 0),
		rgb(122, 92, 68),
		"Ground"
	)
	local kind = if site.number % 2 == 0 then "Maple" else "Broadleaf"
	for x = -1, 1 do
		for z = -1, 1 do
			local spot = site.frame * CFrame.new(x * side * 0.32, 0.7, z * side * 0.32)
			tree(
				thingAt(site, "Tree", spot),
				kind,
				spot * CFrame.Angles(0, site.dice:NextNumber(0, 6.28), 0),
				0.36 * site.dice:NextNumber(0.9, 1.15)
			)
		end
	end
end

-- Straight rows under one pair of lamps, like the fields of tulips by the sea.
function BUILDERS.CropRows(site: Site)
	local radius = site.radius
	local side = radius * 1.36
	local rows = 7
	local field = thingAt(site, "Bed", site.frame, radius)
	block(
		field,
		Vector3.new(side, 1.4, side),
		site.frame * CFrame.new(0, 0, 0),
		rgb(122, 92, 68),
		"Ground"
	)
	for row = 1, rows do
		block(
			field,
			Vector3.new(side / rows * 0.62, 2.6, side - 3),
			site.frame * CFrame.new((row - (rows + 1) / 2) * side / rows, 1.1, 0),
			CROPS[(row + site.number * 3) % #CROPS + 1],
			"LeafyGrass"
		)
	end
	growLamps(site, radius * 0.86, 15)
end

function BUILDERS.FlowerBed(site: Site)
	local bed = thingAt(site, "Bed", site.frame)
	local first = site.number * 2
	drum(bed, site.frame, site.radius * 0.9, -0.6, 1.4, CROPS[first % #CROPS + 1], "LeafyGrass")
	drum(
		bed,
		site.frame,
		site.radius * 0.6,
		-0.6,
		2.6,
		CROPS[(first + 3) % #CROPS + 1],
		"LeafyGrass"
	)
	local middle = site.frame * CFrame.new(0, 2, 0)
	tree(
		thingAt(site, "Tree", middle),
		if site.number % 2 == 0 then "Maple" else "Broadleaf",
		middle,
		0.5
	)
end

local AMBER = rgb(255, 128, 52)
MoonGrounds.Amber = AMBER

-- An open-cast working: a horseshoe of banks that look in on the pit floor, open towards the
-- streets, with what was dug out thrown up in a slope behind. All of it is in shares of the
-- radius of the plot.
local QUARRY = {
	-- How much of the way round there are banks, and in how many lengths.
	arc = math.rad(256),
	lengths = 7,
	-- Where each bank begins, and the top of the last one ends.
	banks = { 0.34, 0.48, 0.62, 0.72 },
	-- How far out the slope behind comes down.
	foot = 0.93,
	-- From one bank up to the next, and how wide the road up them is.
	rise = 0.085,
	road = 0.14,
	-- How far any length of it stands in or out of line.
	rough = 0.028,
	earths = { rgb(98, 66, 54), rgb(130, 84, 62), rgb(160, 110, 80) },
	spoil = rgb(120, 82, 64),
	track = rgb(172, 134, 102),
	rut = rgb(74, 50, 42),
	rock = rgb(150, 106, 82),
}

function BUILDERS.Quarry(site: Site)
	local radius, dice = site.radius, site.dice
	local lengths = QUARRY.lengths
	local levels = #QUARRY.banks - 1
	local half = QUARRY.arc / lengths / 2
	local rise, road = radius * QUARRY.rise, radius * QUARRY.road
	local hill = thingAt(site, "Bed", site.frame, radius * 0.75)
	for index = 1, lengths do
		local turn = (index - (lengths + 1) / 2) * half * 2
		-- Its LookVector is the way out from the middle of the pit.
		local spot = site.frame
			* CFrame.Angles(0, turn, 0)
			* CFrame.new(0, 0, -radius * dice:NextNumber(-QUARRY.rough, QUARRY.rough))
		local shade = dice:NextNumber(0, 0.16)
		-- One bank, or the pit floor (0), as high as `level`.
		local function bank(which: number, level: number)
			local outer = radius * QUARRY.banks[which + 1]
			local deep = if which == 0 then road else outer - radius * QUARRY.banks[which]
			local top = rise * level + dice:NextNumber(0, 0.12)
			block(
				hill,
				Vector3.new(outer * math.tan(half) * 2.06, top + 1, deep),
				spot * CFrame.new(0, (top - 1) / 2, -outer + deep / 2),
				QUARRY.earths[level]:Lerp(DARK, shade),
				"Slate"
			).solid =
				true
		end
		-- The road goes up along one length and lies level along the next: there the bank it
		-- ran on is as high as the one above, and it can go on.
		for which = 0, levels - 1 do
			local isLanding = index == (which + 1) * 2
			if which > 0 or isLanding then
				bank(which, which + (if isLanding then 1 else 0))
			end
			if index == which * 2 + 1 then
				local outer = radius * QUARRY.banks[which + 1]
				add(
					hill,
					"Wedge",
					Vector3.new(road, rise, outer * math.tan(half) * 2.02),
					spot
						* CFrame.new(0, rise * (which + 0.5) - 0.02, -outer + road / 2)
						* CFrame.Angles(0, -math.pi / 2, 0),
					QUARRY.track,
					"Pebble"
				).solid =
					true
			end
		end
		bank(levels, levels)
		local crest, foot = radius * QUARRY.banks[levels + 1], radius * QUARRY.foot
		add(
			hill,
			"Wedge",
			Vector3.new(foot * math.tan(half) * 2.04, rise * levels, foot - crest),
			spot * CFrame.new(0, rise * levels / 2, -(crest + foot) / 2),
			QUARRY.spoil:Lerp(DARK, shade),
			"Ground"
		).solid =
			true
	end
	local mast = site.frame * CFrame.new(0, rise * levels, -radius * 0.67)
	drum(hill, mast, 0.5, 0, 12, DARK, "Metal")
	block(
		hill,
		Vector3.new(5, 1.6, 1.6),
		mast * CFrame.new(0, 12, 0),
		site.recipe.walk.lamp,
		"Neon"
	).light =
		{ range = 44, brightness = 0.8 }

	-- Loose rock where the banks break off, and one heap by the digger.
	for _, heap in
		{
			{ -QUARRY.arc / 2 - 0.14, 0.72, 0.95 },
			{ QUARRY.arc / 2 + 0.2, 0.5, 1.1 },
			{ 0.75, 0.2, 0.55 },
		}
	do
		local at = site.frame
			* CFrame.Angles(0, heap[1], 0)
			* CFrame.new(0, -1, -radius * heap[2])
			* CFrame.Angles(0, dice:NextNumber(0, math.pi), 0)
		mesh(thingAt(site, "Bed", at), "RockPile", at, heap[3] * radius / 58, nil, QUARRY.rock)
	end
	local lamps = rgb(255, 196, 140)
	local digger = site.frame * CFrame.new(-radius * 0.07, 0, radius * 0.14)
	mesh(thingAt(site, "Machine", digger, 30), "Excavator", digger, 0.9, lamps)
	if site.number == 1 then
		local truck = site.frame * CFrame.new(-radius * 0.05, 0, radius * 0.7)
		mesh(thingAt(site, "Machine", truck, 30), "HaulTruck", truck, 0.85, lamps)
	end
	-- Ruts from the street to the foot of the road.
	local ruts = thingAt(site, "Fixed", site.frame)
	for side = -1, 1, 2 do
		block(
			ruts,
			Vector3.new(2.2, 0.4, radius * 0.72),
			site.frame * CFrame.new(radius * 0.2 + side * 2.9, 0, radius * 0.53),
			QUARRY.rut,
			"Ground"
		)
	end
end

local ORES = { rgb(120, 214, 176), rgb(240, 150, 100), rgb(150, 176, 232), rgb(236, 208, 132) }

-- Heaps of different ore, each between its own walls.
function BUILDERS.OreBays(site: Site)
	local radius = site.radius
	local wide = radius * 0.6
	local walls = thingAt(site, "Bed", site.frame, radius * 0.7)
	for index = 0, 3 do
		local wall = block(
			walls,
			Vector3.new(1.8, 8, radius * 0.9),
			site.frame * CFrame.new((index - 1.5) * wide, 3.6, 0),
			rgb(170, 162, 154),
			"Concrete"
		)
		wall.solid = true
	end
	local back = block(
		walls,
		Vector3.new(wide * 3 + 1.8, 8, 1.8),
		site.frame * CFrame.new(0, 3.6, radius * 0.45),
		rgb(170, 162, 154),
		"Concrete"
	)
	back.solid = true
	block(
		walls,
		Vector3.new(wide * 3 + 2, 1.2, 2),
		site.frame * CFrame.new(0, 8, radius * 0.45),
		ORANGE,
		"Metal"
	)
	for index = 0, 2 do
		local spot = site.frame
			* CFrame.new((index - 1) * wide, -1, 0)
			* CFrame.Angles(0, index * 1.9, 0)
		mesh(
			thingAt(site, "Bed", spot),
			"RockPile",
			spot,
			wide / 26 * site.dice:NextNumber(0.94, 1.06),
			nil,
			ORES[(index + site.number) % #ORES + 1]
		)
	end
end

-- Up from a hopper on the ground to a head that drops it on a heap.
function BUILDERS.Conveyor(site: Site)
	local half = site.half
	local belt = thingAt(site, "Tower", site.frame, 30)
	local foot, head = Vector3.new(0, 4, half - 14), Vector3.new(0, 25, -half + 24)
	local frame = beam(belt, site.frame, foot, head, 1.4, ORANGE, "Metal")
	frame.size = Vector3.new(7, 1.4, frame.size.Z)
	local top = beam(
		belt,
		site.frame,
		foot + Vector3.new(0, 1, 0),
		head + Vector3.new(0, 1, 0),
		0.8,
		DARK,
		"Fabric"
	)
	top.size = Vector3.new(5, 1, top.size.Z)
	for index = 1, 3 do
		local at = foot:Lerp(head, index / 3.4 + 0.1)
		for side = -1, 1, 2 do
			beam(
				belt,
				site.frame,
				Vector3.new(side * 5.6, 0, at.Z),
				Vector3.new(side * 2.6, at.Y, at.Z),
				1.1,
				STEEL,
				"Metal"
			)
		end
	end
	block(
		belt,
		Vector3.new(11, 8, 11),
		site.frame * CFrame.new(foot + Vector3.new(0, 0, 3)),
		rgb(196, 98, 44),
		"Metal"
	)
	block(
		belt,
		Vector3.new(9, 6, 9),
		site.frame * CFrame.new(head + Vector3.new(0, 2, 0)),
		DARK,
		"Metal"
	)
	local heap = site.frame * CFrame.new(0, -1, -half + 14)
	mesh(thingAt(site, "Bed", heap), "RockPile", heap, 1, nil, ORES[site.number % #ORES + 1])
end

function BUILDERS.Silos(site: Site)
	local radius = site.radius
	local out = radius * 0.5
	for index = 0, 2 do
		local spot = site.frame
			* CFrame.Angles(0, index * math.pi * 2 / 3, 0)
			* CFrame.new(0, 0, out)
		local silo = thingAt(site, "Tower", spot, 26)
		local wide, high = radius * 0.36, radius * (1.1 + index * 0.22)
		drum(silo, spot, wide, -0.5, high, if index == 1 then FOIL else STEEL, "Metal").solid = true
		add(
			silo,
			"Ball",
			Vector3.one * wide * 2,
			spot * CFrame.new(0, high, 0),
			WHITE,
			"SmoothPlastic"
		)
		drum(silo, spot, wide + 0.3, high * 0.7, high * 0.7 + 2.4, ORANGE, "SmoothPlastic")
	end
	local yard = thingAt(site, "Fixed", site.frame)
	drum(yard, site.frame, radius, -0.8, 0.5, rgb(140, 132, 128), "Concrete")
end

-- A short line with ore carts standing on it.
function BUILDERS.Rails(site: Site)
	local long = site.half * 2
	local line = thingAt(site, "Fixed", site.frame)
	block(
		line,
		Vector3.new(13, 1.4, long),
		site.frame * CFrame.new(0, 0, 0),
		rgb(112, 98, 94),
		"Slate"
	)
	for side = -1, 1, 2 do
		block(
			line,
			Vector3.new(0.7, 0.9, long),
			site.frame * CFrame.new(side * 3.2, 1.3, 0),
			STEEL,
			"Metal"
		)
	end
	local sleepers = 9
	for index = 1, sleepers do
		block(
			line,
			Vector3.new(10, 0.5, 1.8),
			site.frame * CFrame.new(0, 0.85, (index - (sleepers + 1) / 2) * long / sleepers),
			rgb(84, 70, 62),
			"Wood"
		)
	end
	local carts = if long > 100 then 4 else 3
	for index = 1, carts do
		local spot = site.frame * CFrame.new(0, 1.7, (index - 0.6) * 15 - long * 0.3)
		local cart = thingAt(site, "Bed", spot, 20)
		block(cart, Vector3.new(6, 1.4, 10), spot * CFrame.new(0, 0.9, 0), DARK, "Metal")
		block(
			cart,
			Vector3.new(9, 5, 12),
			spot * CFrame.new(0, 4, 0),
			if index == 1 then ORANGE else rgb(196, 98, 44),
			"Metal"
		).solid =
			true
		block(
			cart,
			Vector3.new(7.6, 2.4, 10.6),
			spot * CFrame.new(0, 6.4, 0) * CFrame.Angles(0.06, 0.05, 0.08),
			ORES[(index + 1) % #ORES + 1],
			"Slate"
		)
	end
end

-- A mast with a pair of floodlights, in the colour of the city's own lamps.
function BUILDERS.WorkLight(site: Site)
	local lamp = thingAt(site, "Lamp", site.frame)
	drum(lamp, site.frame, 0.7, 0, 24, DARK, "Metal")
	block(lamp, Vector3.new(11, 1, 1), site.frame * CFrame.new(0, 24, 0), ORANGE, "Metal")
	for side = -1, 1, 2 do
		block(
			lamp,
			Vector3.new(4, 2.6, 0.9),
			site.frame * CFrame.new(side * 3.4, 24.4, -1) * CFrame.Angles(math.rad(-24), 0, 0),
			site.recipe.walk.lamp,
			"Neon"
		).light = if side
				== 1
			then { range = 42, brightness = 1 }
			else nil
	end
end

-- Round, ringed with lights, with walls to throw the flame up.
function BUILDERS.LandingPad(site: Site)
	local radius = site.radius
	local pad = thingAt(site, "Fixed", site.frame)
	local reach = radius * 0.84
	for index, ring in
		{
			{ 1, DARK },
			{ 0.93, WHITE },
			{ 0.88, rgb(88, 92, 102) },
			{ 0.52, ORANGE },
			{ 0.44, rgb(88, 92, 102) },
		} :: { { any } }
	do
		drum(
			pad,
			site.frame,
			reach * ring[1],
			-0.8,
			0.8 + index * 0.1,
			ring[2],
			if index == 2 or index == 4 then "SmoothPlastic" else "Concrete"
		)
	end
	for side = -1, 1, 2 do
		block(
			pad,
			Vector3.new(reach * 0.09, 0.6, reach * 0.5),
			site.frame * CFrame.new(side * reach * 0.15, 1.1, 0),
			WHITE,
			"SmoothPlastic"
		)
	end
	for index = 1, 8 do
		local spot = site.frame
			* CFrame.Angles(0, (index + 0.5) * math.pi / 4, 0)
			* CFrame.new(0, 0, reach * 0.965)
		drum(pad, spot, 0.9, 0, 2, rgb(255, 210, 178), "Neon")
	end
	-- They stand on the side away from the walk, where the streets are.
	for index = -1, 1 do
		local spot = site.frame * CFrame.Angles(0, index * 0.5, 0) * CFrame.new(0, 0, radius * 0.93)
		local wall = thingAt(site, "Tower", spot)
		block(
			wall,
			Vector3.new(radius * 0.4, 13, 2),
			spot * CFrame.new(0, 6, 0) * CFrame.Angles(math.rad(12), 0, 0),
			rgb(186, 186, 190),
			"Concrete"
		).solid =
			true
	end
	if site.number == 1 then
		local ship = site.frame * CFrame.new(0, 1.2, 0) * CFrame.Angles(0, 0.6, 0)
		mesh(thingAt(site, "Machine", ship, 26), "OldLander", ship, 1.3, rgb(255, 196, 140))
	end
end

function BUILDERS.FuelFarm(site: Site)
	local radius = site.radius
	local side = radius * 1.36
	local yard = thingAt(site, "Fixed", site.frame)
	block(
		yard,
		Vector3.new(side, 1.4, side),
		site.frame * CFrame.new(0, 0, 0),
		rgb(176, 176, 180),
		"Concrete"
	)
	-- A low wall to keep in what might leak.
	for turn = 0, 3 do
		block(
			yard,
			Vector3.new(side, 3.4, 1.4),
			site.frame
				* CFrame.Angles(0, turn * math.pi / 2, 0)
				* CFrame.new(0, 1.4, side / 2 - 0.7),
			ORANGE,
			"Concrete"
		)
	end
	local wide = side * 0.2
	for index, at in { Vector3.new(-1, 0, 0.9), Vector3.new(1, 0, 0.9), Vector3.new(0, 0, -0.9) } do
		local spot = site.frame * CFrame.new(at * side * 0.25)
		local tank = thingAt(site, "Tower", spot, 26)
		drum(tank, spot, wide * 0.6, 0, wide * 0.7, DARK, "Metal")
		local ball = add(
			tank,
			"Ball",
			Vector3.one * wide * 2,
			spot * CFrame.new(0, wide * 1.35, 0),
			if index == 3 then FOIL else WHITE,
			if index == 3 then "Foil" else "SmoothPlastic"
		)
		ball.solid = true
		drum(tank, spot, wide * 1.02, wide * 1.24, wide * 1.46, ORANGE, "SmoothPlastic")
	end
	local pipes = thingAt(site, "Tower", site.frame)
	beam(
		pipes,
		site.frame,
		Vector3.new(-side * 0.25, wide * 1.35, side * 0.22),
		Vector3.new(side * 0.25, wide * 1.35, side * 0.22),
		1.6,
		STEEL,
		"Metal",
		true
	)
	beam(
		pipes,
		site.frame,
		Vector3.new(0, 3, -side * 0.22),
		Vector3.new(0, 3, side * 0.44),
		1.6,
		STEEL,
		"Metal",
		true
	)
end

-- Two strips of gravel and the slab on tracks that carries rockets along them.
function BUILDERS.Crawler(site: Site)
	local long = site.half * 2
	local way = thingAt(site, "Fixed", site.frame)
	block(
		way,
		Vector3.new(44, 1.2, long),
		site.frame * CFrame.new(0, 0, 0),
		rgb(150, 150, 154),
		"Concrete"
	)
	for side = -1, 1, 2 do
		block(
			way,
			Vector3.new(13, 1.2, long),
			site.frame * CFrame.new(side * 13, 0.14, 0),
			rgb(186, 172, 150),
			"Pebble"
		)
	end
	local spot = site.frame * CFrame.new(0, 0.7, long * 0.14)
	local crawler = thingAt(site, "Tower", spot, 34)
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			block(
				crawler,
				Vector3.new(9, 6, 13),
				spot * CFrame.new(x * 13, 3, z * 12),
				DARK,
				"Metal"
			).solid =
				true
		end
	end
	block(
		crawler,
		Vector3.new(38, 4, 40),
		spot * CFrame.new(0, 8, 0),
		rgb(196, 198, 204),
		"DiamondPlate"
	)
	for side = -1, 1, 2 do
		block(
			crawler,
			Vector3.new(38.6, 1.2, 2),
			spot * CFrame.new(0, 9, side * 19.4),
			ORANGE,
			"Metal"
		)
	end
	-- The tower a rocket leans on.
	for side = -1, 1, 2 do
		block(
			crawler,
			Vector3.new(1.4, 46, 8),
			spot * CFrame.new(side * 4, 33, 13),
			rgb(196, 78, 52),
			"Metal"
		)
	end
	for level = 1, 4 do
		block(
			crawler,
			Vector3.new(10.6, 1, 11),
			spot * CFrame.new(0, 10 + level * 11, 12),
			if level == 4 then ORANGE else STEEL,
			"Metal"
		)
	end
end

function BUILDERS.CargoPark(site: Site)
	local radius = site.radius
	local side = radius * 1.38
	local yard = thingAt(site, "Fixed", site.frame)
	block(
		yard,
		Vector3.new(side, 1.3, side),
		site.frame * CFrame.new(0, 0, 0),
		rgb(112, 116, 126),
		"Asphalt"
	)
	local lanes = if side > 36 then 3 else 2
	for lane = 1, lanes do
		local x = (lane - (lanes + 1) / 2) * 11.5
		local spot = site.frame * CFrame.new(x, 0.65, site.dice:NextNumber(-2, 2))
		local stack = thingAt(site, "Tower", spot)
		for level = 0, if lane == 2 then 2 else site.dice:NextInteger(0, 1) do
			add(
				stack,
				"Cargo",
				Vector3.one,
				spot
					* CFrame.new(0, level * 8.06, 0)
					* CFrame.Angles(0, site.dice:NextNumber(-0.04, 0.04), 0),
				WHITE,
				"Plastic"
			).solid =
				true
		end
	end
	-- A gantry over the lot.
	local gantry = thingAt(site, "Tower", site.frame)
	local wide = side / 2 - 1.5
	for x = -1, 1, 2 do
		block(
			gantry,
			Vector3.new(2, 32, 3),
			site.frame * CFrame.new(x * wide, 16, 0),
			ORANGE,
			"Metal"
		)
	end
	block(
		gantry,
		Vector3.new(wide * 2 + 2, 2.6, 4),
		site.frame * CFrame.new(0, 33, 0),
		ORANGE,
		"Metal"
	)
	block(
		gantry,
		Vector3.new(5, 3.4, 5),
		site.frame * CFrame.new(-wide * 0.3, 30, 0),
		DARK,
		"Metal"
	)
end

function BUILDERS.PipeRun(site: Site)
	local half = site.half
	local run = thingAt(site, "Tower", site.frame, half * 0.6)
	for index, colour in { WHITE, FOIL } do
		local x = if index == 1 then -1.8 else 1.8
		beam(
			run,
			site.frame,
			Vector3.new(x, 4.6, -half),
			Vector3.new(x, 4.6, half),
			2.6,
			colour,
			"Metal",
			true
		)
	end
	local posts = math.max(3, math.floor(half / 11))
	for index = 1, posts do
		block(
			run,
			Vector3.new(8, 4.6, 1.4),
			site.frame * CFrame.new(0, 2, (index - (posts + 1) / 2) * half * 1.9 / posts),
			DARK,
			"Metal"
		)
	end
end

local DISH_WHITE = rgb(240, 242, 246)
local STAR_BLUE = rgb(96, 176, 255)
MoonGrounds.DishWhite = DISH_WHITE

local function lookUp(from: Vector3): CFrame
	return CFrame.lookAt(from, from + MoonGrounds.PlanetWay)
end

-- One on a round house with a balcony, and a cable that leaves it.
function BUILDERS.BigDish(site: Site)
	local radius = site.radius
	local ground = CFrame.new(site.frame.Position)
	local bowl = radius * 0.86
	local pad = thingAt(site, "Fixed", ground)
	drum(pad, ground, radius * 0.6, -0.8, 0.7, rgb(150, 160, 176), "Concrete")
	local tower = thingAt(site, "Tower", ground, 28)
	local high = bowl * 1.12
	drum(tower, ground, radius * 0.24, 0, high * 0.42, DISH_WHITE, "SmoothPlastic").solid = true
	drum(tower, ground, radius * 0.3, high * 0.42, high * 0.48, rgb(206, 74, 62), "Metal")
	-- The dish itself is not solid: a helicopter that climbs over what is in its way would
	-- come up against the underside of it.
	drum(tower, ground, radius * 0.13, high * 0.48, high, STEEL, "Metal").solid = true
	local seat = lookUp(ground.Position + Vector3.new(0, high, 0))
	block(
		tower,
		Vector3.new(bowl * 0.62, bowl * 0.62, bowl * 0.18),
		seat * CFrame.new(0, 0, bowl * 0.17),
		STEEL,
		"Metal"
	)
	dish(tower, seat, bowl, 8, DISH_WHITE)
	block(
		tower,
		Vector3.one * bowl * 0.13,
		seat * CFrame.new(0, 0, -bowl * 0.88),
		rgb(206, 74, 62),
		"SmoothPlastic"
	)
	for side = -1, 1, 2 do
		beam(
			tower,
			seat,
			Vector3.new(side * bowl * 0.66, bowl * 0.2, -bowl * 0.28),
			Vector3.new(0, 0, -bowl * 0.86),
			0.5,
			STEEL,
			"Metal"
		)
	end
	drum(tower, ground * CFrame.new(radius * 0.5, 0, 0), 0.7, 0, 2.4, STAR_BLUE, "Neon")
end

-- Not all of one size, but all looking the same way.
function BUILDERS.SmallDish(site: Site)
	local ground = CFrame.new(site.frame.Position)
	local bowl = site.radius * (if site.number % 3 == 0 then 0.88 else 0.68)
	local small = thingAt(site, "Tower", ground)
	local high = bowl * 1.2
	drum(small, ground, bowl * 0.14 + 0.3, -0.5, high, STEEL, "Metal")
	dish(small, lookUp(ground.Position + Vector3.new(0, high, 0)), bowl, 8, DISH_WHITE)
end

-- Rows of mirrors that follow the sun, which on the moon stands still.
function BUILDERS.Mirrors(site: Site)
	local side = site.radius * 1.36
	local across, down = 4, 3
	for row = 1, down do
		for column = 1, across do
			local spot = site.frame
				* CFrame.new(
					(column - (across + 1) / 2) * side / across,
					0,
					(row - (down + 1) / 2) * side / down
				)
			local mirror = thingAt(site, "Bed", spot)
			block(mirror, Vector3.new(1.2, 5, 1.2), spot * CFrame.new(0, 2.4, 0), DARK, "Metal")
			local face = block(
				mirror,
				Vector3.new(side / across * 0.82, side / down * 0.56, 0.6),
				spot * CFrame.new(0, 5.6, 0) * CFrame.Angles(math.rad(-52), 0, 0),
				rgb(150, 190, 226),
				"SmoothPlastic"
			)
			face.shine = 0.42
		end
	end
	local strip = thingAt(site, "Fixed", site.frame)
	block(
		strip,
		Vector3.new(side, 0.9, 1.6),
		site.frame * CFrame.new(0, 0.2, side / down / 2),
		DARK,
		"Rubber"
	)
end

-- Where people live through the long dark: red and blue houses on legs, joined up.
function BUILDERS.Modules(site: Site)
	local long = site.half * 2
	local train = thingAt(site, "Tower", site.frame, 36)
	local count = 3
	local each = long / count
	for index = 1, count do
		local isMiddle = index == 2
		local spot = site.frame * CFrame.new(0, 0, (index - 2) * each)
		local tall = if isMiddle then 15 else 10
		block(
			train,
			Vector3.new(if isMiddle then 21 else 16, tall, each * 0.82),
			spot * CFrame.new(0, 6 + tall / 2, 0),
			if isMiddle then rgb(206, 74, 62) else rgb(84, 124, 170),
			"SmoothPlastic"
		)
		block(
			train,
			Vector3.new(if isMiddle then 21.6 else 16.6, 2.6, each * 0.62),
			spot * CFrame.new(0, 6 + tall * 0.6, 0),
			rgb(255, 214, 180),
			"Neon"
		)
		for side = -1, 1, 2 do
			block(
				train,
				Vector3.new(1.6, 7, each * 0.5),
				spot * CFrame.new(side * 6, 3, 0),
				DARK,
				"Metal"
			)
		end
	end
	block(
		train,
		Vector3.new(7, 6, long * 0.8),
		site.frame * CFrame.new(0, 10.4, 0),
		WHITE,
		"SmoothPlastic"
	)
end

-- ---- landmarks -------------------------------------------------------------------

-- One building near the middle of each city stands up out of the rest, so that the four can
-- be told apart from outside. WorldPlan says which it is and how big, and it is broken like
-- any other; BuildingKit draws it from the pieces given here. `size` is the plot it has and
-- how high it goes.
local LANDMARKS: { [string]: (thing: Thing, frame: CFrame, size: Vector3) -> () } = {}

-- Gardens one over the other, with the lamps they grow by underneath.
function LANDMARKS.SkyGarden(thing: Thing, frame: CFrame, size: Vector3)
	local high, foot = size.Y, size.X / 2
	local bark = rgb(232, 224, 214)
	drum(thing, frame, foot * 0.96, 0, 5, bark, "Concrete")
	drum(thing, frame, foot * 0.88, 0, 6.4, CROPS[1], "LeafyGrass")
	drum(thing, frame, 4.6, 0, high * 0.88, bark, "Concrete")
	for index, tray in { { 0.3, 15, 1 }, { 0.5, 19, 2 }, { 0.68, 23, 5 } } do
		local y = high * tray[1]
		drum(thing, frame, tray[2] * 0.82, y - 1, y, GROW, "Neon")
		drum(thing, frame, tray[2], y, y + 3, bark, "Concrete")
		drum(thing, frame, tray[2] - 1, y, y + 4.6 + index * 0.2, CROPS[tray[3]], "LeafyGrass")
	end
	local arms = 10
	for index = 1, arms do
		local around = frame * CFrame.Angles(0, index * math.pi * 2 / arms, 0)
		beam(
			thing,
			around,
			Vector3.new(0, high * 0.74, -4),
			Vector3.new(0, high * 0.95, -31),
			1.5,
			rgb(206, 116, 148),
			"Metal"
		)
	end
	drum(thing, frame, 21, high * 0.88 - 1, high * 0.88, GROW, "Neon")
	drum(thing, frame, 24, high * 0.88, high * 0.9, bark, "Concrete")
	for index = 0, 5 do
		local around = frame * CFrame.Angles(0, index * math.pi * 2 / 5, 0)
		add(
			thing,
			"Ball",
			Vector3.one * (if index == 0 then 26 else 19),
			if index == 0
				then frame * CFrame.new(0, high - 13, 0)
				else around * CFrame.new(0, high * 0.92, -14),
			CROPS[if index % 2 == 0 then 1 else 5],
			"LeafyGrass"
		)
	end
end

-- The wheel over the shaft that lets the miners down.
function LANDMARKS.HeadFrame(thing: Thing, frame: CFrame, size: Vector3)
	local high, foot = size.Y, size.X / 2 - 1
	local top, narrow = high * 0.84, 6
	local function leg(x: number, z: number, y: number): Vector3
		local out = foot + (narrow - foot) * y / top
		return Vector3.new(x * out, y, z * out)
	end
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			beam(thing, frame, leg(x, z, 0), leg(x, z, top), 2.6, ORANGE, "Metal")
		end
		beam(thing, frame, leg(x, -1, top * 0.32), leg(x, 1, top * 0.62), 1.2, STEEL, "Metal")
		beam(thing, frame, leg(-1, x, top * 0.62), leg(1, x, top * 0.32), 1.2, STEEL, "Metal")
	end
	for _, share in { 0.32, 0.62, 0.9 } do
		local y = top * share
		for side = -1, 1, 2 do
			beam(thing, frame, leg(side, -1, y), leg(side, 1, y), 1.6, DARK, "Metal")
			beam(thing, frame, leg(-1, side, y), leg(1, side, y), 1.6, DARK, "Metal")
		end
	end
	block(
		thing,
		Vector3.new(size.X * 0.94, 17, size.Z * 0.94),
		frame * CFrame.new(0, 8.5, 0),
		rgb(150, 128, 114),
		"Concrete"
	)
	block(
		thing,
		Vector3.new(size.X * 0.96, 2.4, size.Z * 0.96),
		frame * CFrame.new(0, 14, 0),
		ORANGE,
		"SmoothPlastic"
	)
	block(thing, Vector3.new(17, 3, 19), frame * CFrame.new(0, top + 1, 0), DARK, "DiamondPlate")
	-- The wheel turns about X.
	local hub = frame * CFrame.new(0, high - 17, 0)
	local reach = 17
	add(thing, "Cylinder", Vector3.new(2.4, reach * 2, reach * 2), hub, STEEL, "Metal")
	add(thing, "Cylinder", Vector3.new(2.7, reach * 1.72, reach * 1.72), hub, DARK, "Metal")
	for index = 0, 2 do
		block(
			thing,
			Vector3.new(3.1, reach * 1.8, 2.2),
			hub * CFrame.Angles(index * math.pi / 3, 0, 0),
			ORANGE,
			"Metal"
		)
	end
	add(thing, "Cylinder", Vector3.new(12, 6, 6), hub, STEEL, "Metal")
	for side = -1, 1, 2 do
		block(thing, Vector3.new(2, 20, 5), hub * CFrame.new(side * 5, -9, 0), ORANGE, "Metal")
		beam(
			thing,
			frame,
			Vector3.new(0, high - 17, side * reach * 0.97),
			Vector3.new(0, 17, side * 3),
			0.7,
			DARK,
			"Metal"
		)
	end
	drum(thing, hub * CFrame.new(0, reach, 0), 1.6, 0, 4, AMBER, "Neon")
end

-- The big one, next to go, with the tower that fills it.
function LANDMARKS.Starship(thing: Thing, frame: CFrame, size: Vector3)
	local high, foot = size.Y, size.X / 2
	drum(thing, frame, foot, 0, 5, rgb(170, 170, 176), "Concrete")
	local ship = frame * CFrame.new(0, 0, -foot * 0.2)
	local wide, waist = foot * 0.46, high * 0.62
	drum(thing, ship, wide * 0.8, 5, 13, DARK, "Metal")
	drum(thing, ship, wide, 12, waist, WHITE, "SmoothPlastic")
	drum(thing, ship, wide * 1.02, 24, 32, ORANGE, "SmoothPlastic")
	drum(thing, ship, wide * 1.02, waist - 7, waist, DARK, "Metal")
	drum(thing, ship, wide * 0.8, waist, high * 0.82, WHITE, "SmoothPlastic")
	drum(thing, ship, wide * 0.82, high * 0.73, high * 0.77, ORANGE, "SmoothPlastic")
	-- A nose of three drums and a ball, each narrower than the one below it.
	drum(thing, ship, wide * 0.66, high * 0.82, high * 0.87, DARK, "Metal")
	drum(thing, ship, wide * 0.46, high * 0.87, high * 0.91, DARK, "Metal")
	add(
		thing,
		"Ball",
		Vector3.one * wide * 0.9,
		ship * CFrame.new(0, high * 0.91, 0),
		DARK,
		"Metal"
	)
	drum(thing, ship, 0.7, high * 0.9, high, STEEL, "Metal")
	for side = -1, 1, 2 do
		local booster = ship * CFrame.new(side * foot * 0.72, 0, 0)
		local slim = foot * 0.25
		drum(thing, booster, slim * 0.8, 5, 11, DARK, "Metal")
		drum(thing, booster, slim, 10, high * 0.44, WHITE, "SmoothPlastic")
		drum(thing, booster, slim * 1.03, high * 0.36, high * 0.4, ORANGE, "SmoothPlastic")
		add(
			thing,
			"Ball",
			Vector3.one * slim * 2,
			booster * CFrame.new(0, high * 0.44, 0),
			ORANGE,
			"SmoothPlastic"
		)
	end
	local tower = frame * CFrame.new(0, 0, foot * 0.72)
	local red = rgb(196, 78, 52)
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			block(
				thing,
				Vector3.new(1.4, high * 0.88, 1.4),
				tower * CFrame.new(x * 5, high * 0.44, z * 4),
				red,
				"Metal"
			)
		end
	end
	for level = 1, 7 do
		block(
			thing,
			Vector3.new(11.6, 1.2, 9.6),
			tower * CFrame.new(0, high * 0.88 * level / 7, 0),
			if level == 7 then ORANGE else STEEL,
			"Metal"
		)
	end
	for _, share in { 0.36, 0.56, 0.78 } do
		block(
			thing,
			Vector3.new(3, 2.4, foot * 0.62),
			tower * CFrame.new(0, high * share, -foot * 0.42),
			ORANGE,
			"Metal"
		)
	end
end

-- The largest ear on the moon.
function LANDMARKS.GreatDish(thing: Thing, frame: CFrame, size: Vector3)
	local high, foot = size.Y, size.X / 2
	local bowl = 40
	local neck = high - bowl * 0.92
	local red = rgb(206, 74, 62)
	drum(thing, frame, foot * 0.94, 0, 20, DISH_WHITE, "SmoothPlastic")
	drum(thing, frame, foot, 20, 22.4, red, "Metal")
	drum(thing, frame, foot * 0.56, 22, neck - 14, DISH_WHITE, "SmoothPlastic")
	drum(thing, frame, foot * 0.59, neck * 0.42, neck * 0.42 + 2, STAR_BLUE, "Neon")
	drum(thing, frame, foot * 0.59, neck * 0.62, neck * 0.62 + 6, red, "SmoothPlastic")
	drum(thing, frame, foot * 0.84, neck - 16, neck - 12, STEEL, "Metal")
	drum(thing, frame, foot * 0.4, neck - 12, neck, DARK, "Metal")
	local seat = lookUp(frame * Vector3.new(0, neck, 0))
	block(
		thing,
		Vector3.new(bowl * 0.56, bowl * 0.56, bowl * 0.24),
		seat * CFrame.new(0, 0, bowl * 0.2),
		STEEL,
		"Metal"
	)
	for turn = 0, 1 do
		block(
			thing,
			Vector3.new(bowl * 1.5, 2, bowl * 0.14),
			seat
				* CFrame.Angles(0, 0, turn * math.pi / 2 + math.pi / 4)
				* CFrame.new(0, 0, bowl * 0.16),
			STEEL,
			"Metal"
		)
	end
	dish(thing, seat, bowl, 12, DISH_WHITE)
	for index = 0, 2 do
		local around = seat * CFrame.Angles(0, 0, index * math.pi * 2 / 3)
		beam(
			thing,
			around,
			Vector3.new(0, bowl * 0.7, -bowl * 0.3),
			Vector3.new(0, 0, -bowl * 0.86),
			0.9,
			STEEL,
			"Metal"
		)
	end
	beam(
		thing,
		seat,
		Vector3.new(0, 0, -bowl * 0.8),
		Vector3.new(0, 0, -bowl * 0.96),
		5,
		red,
		"SmoothPlastic",
		true
	)
end

-- What a landmark is made of, in the world. Nil for a building of any other kind.
function MoonGrounds.Landmark(kind: string, frame: CFrame, size: Vector3): { Piece }?
	local build = LANDMARKS[kind]
	if not build then
		return nil
	end
	local thing: Thing = { kind = "Fixed", at = frame.Position, pieces = {} }
	build(thing, frame, size)
	return thing.pieces
end

-- ---- where it all goes -----------------------------------------------------------

type Grid = {
	x: { number },
	z: { number },
	room: { number },
	side: number,
	west: number,
	north: number,
}

local function measure(land: Land, breathe: () -> ()): Grid
	local side = math.floor(PLOT_LIMIT / GRID) * 2 + 1
	local west = land.center.X - (side - 1) / 2 * GRID
	local north = land.center.Z - (side - 1) / 2 * GRID
	local grid: Grid = {
		x = table.create(side * side, 0),
		z = table.create(side * side, 0),
		room = table.create(side * side, -1),
		side = side,
		west = west,
		north = north,
	}
	for row = 0, side - 1 do
		breathe()
		for column = 0, side - 1 do
			local x, z = west + column * GRID, north + row * GRID
			local dx, dz = x - land.center.X, z - land.center.Z
			local toWalk = PLOT_LIMIT - math.sqrt(dx * dx + dz * dz)
			local index = row * side + column + 1
			grid.x[index], grid.z[index] = x, z
			if toWalk > 0 then
				grid.room[index] = math.min(toWalk, roomIn(land, x, z) - 4)
			end
		end
	end
	return grid
end

-- What is left once this is taken.
local function take(grid: Grid, x: number, z: number, radius: number)
	for index, room in grid.room do
		if room > 0 then
			local dx, dz = grid.x[index] - x, grid.z[index] - z
			grid.room[index] = math.min(room, math.sqrt(dx * dx + dz * dz) - radius - PLOT_GAP)
		end
	end
end

local function findRound(grid: Grid, plot: Plot, dice: Dice): (number?, number)
	local best, bestScore, found = nil :: number?, -math.huge, 0
	for index, room in grid.room do
		if room < plot.least then
			continue
		end
		local radius = math.min(room, plot.radius)
		-- The biggest that fits, on the smallest piece of ground it fits on.
		local score = radius * 4 - (room - radius) + dice:NextNumber(0, 24)
		if score > bestScore then
			best, bestScore, found = index, score, radius
		end
	end
	return best, found
end

-- The same for something long: also which way it lies, and how long it can be.
local function findLong(grid: Grid, plot: Plot, turn: number, dice: Dice): (number?, number, number)
	local wanted, shortest = plot.long or 0, plot.shortest or 0
	local best, bestScore, bestHalf, bestTurn = nil :: number?, -math.huge, 0, 0
	local side = grid.side
	local step = math.max(4, plot.radius * 0.8)
	for index, room in grid.room do
		if room < plot.radius or index % 2 == 0 then
			continue
		end
		for way = 0, 3 do
			local angle = turn + way * math.pi / 4
			local ux, uz = math.sin(angle), math.cos(angle)
			local half = 0
			while half < wanted / 2 do
				local reach = half + step
				local clear = true
				for sign = -1, 1, 2 do
					local x = grid.x[index] + ux * reach * sign
					local z = grid.z[index] + uz * reach * sign
					local column = math.round((x - grid.west) / GRID)
					local row = math.round((z - grid.north) / GRID)
					-- A corner of the end reaches further than half its width, and the grid
					-- is a little off as well.
					if
						column < 0
						or row < 0
						or column >= side
						or row >= side
						or grid.room[row * side + column + 1] < plot.radius + 9
					then
						clear = false
					end
				end
				if not clear then
					break
				end
				half = reach
			end
			half = math.min(half, wanted / 2)
			if half * 2 >= shortest then
				local score = half + dice:NextNumber(0, 12) + (if way % 2 == 0 then 6 else 0)
				if score > bestScore then
					best, bestScore, bestHalf, bestTurn = index, score, half, angle
				end
			end
		end
	end
	return best, bestHalf, bestTurn
end

local function bench(site: Site, frame: CFrame, walk: Walk)
	local seat = thingAt(site, "Bed", frame)
	block(seat, Vector3.new(9, 1.2, 2), frame * CFrame.new(0, 0.6, 0), DARK, "Metal")
	block(seat, Vector3.new(11, 0.6, 3.4), frame * CFrame.new(0, 1.5, 0), walk.bench, "Wood")
	block(
		seat,
		Vector3.new(11, 2.4, 0.5),
		frame * CFrame.new(0, 3, 1.6) * CFrame.Angles(math.rad(10), 0, 0),
		walk.bench,
		"Wood"
	)
end

local function planter(site: Site, frame: CFrame, walk: Walk)
	local tub = thingAt(site, "Bed", frame)
	block(tub, Vector3.new(15, 2.6, 5), frame * CFrame.new(0, 1.2, 0), walk.planter, "Concrete")
	if #walk.hedge > 0 then
		block(
			tub,
			Vector3.new(13.6, 2, 3.8),
			frame * CFrame.new(0, 3.2, 0),
			walk.hedge[site.dice:NextInteger(1, #walk.hedge)],
			"LeafyGrass"
		)
	else
		-- Nothing grows in a mine. It is where the spare drums stand.
		for index = -1, 1, 2 do
			drum(
				tub,
				frame * CFrame.new(index * 3.6, 0, 0),
				1.5,
				2.5,
				6.4,
				if index == 1 then ORANGE else STEEL,
				"Metal"
			)
		end
	end
	if #walk.trees > 0 then
		local spot = frame * CFrame.new(0, 2.4, 0)
		tree(
			thingAt(site, "Tree", spot),
			walk.trees[site.dice:NextInteger(1, #walk.trees)],
			spot,
			0.3 * site.dice:NextNumber(0.9, 1.15)
		)
	end
end

-- Along the foot of the glass, all the way round but for where a road comes through.
local function promenade(city: WorldPlan.CityPlan, recipe: Recipe, dice: Dice, output: { Group })
	local land = landOf(city)
	local walk = recipe.walk
	local each = math.pi * 2 / WALK_PARTS
	local long = 2 * (WALK_REACH + WALK_WIDTH / 2) * math.tan(each / 2)
	local perSector = WALK_PARTS / WALK_SECTORS
	for sector = 0, WALK_SECTORS - 1 do
		local middle = CFrame.new(city.center)
			* CFrame.Angles(0, (sector + 0.5) * perSector * each, 0)
			* CFrame.new(0, 0, -WALK_REACH)
		local reach = math.pi * WALK_REACH / WALK_SECTORS + 10
		local deck: Group = {
			what = "Promenade",
			center = middle.Position,
			reach = reach,
			range = FAR,
			things = {},
		}
		local seats: Group = {
			what = "PromenadeSeats",
			center = middle.Position,
			reach = reach,
			range = NEAR,
			things = {},
		}
		local base: Site = {
			frame = middle,
			radius = 0,
			half = 0,
			dice = dice,
			recipe = recipe,
			things = deck.things,
			number = sector,
		}
		local floor = thingAt(base, "Fixed", middle)
		local furnished = table.clone(base)
		furnished.things = seats.things
		for part = 0, perSector - 1 do
			local index = sector * perSector + part
			-- Out from the middle of the city is -Z.
			local frame = CFrame.new(city.center)
				* CFrame.Angles(0, (index + 0.5) * each, 0)
				* CFrame.new(0, 0, -WALK_REACH)
			local clear = true
			for _, x in { -0.5, -0.25, 0, 0.25, 0.5 } do
				for _, z in { -0.5, 0, 0.5 } do
					local at = frame * Vector3.new(x * long, 0, z * WALK_WIDTH)
					if roomIn(land, at.X, at.Z) < 1.5 then
						clear = false
					end
				end
			end
			if not clear then
				continue
			end
			-- Neighbours overlap on the inside of the bend; a hair of height keeps them steady.
			local lift = if index % 2 == 0 then 0.015 else 0
			block(
				floor,
				Vector3.new(long, 1.6, WALK_WIDTH),
				frame * CFrame.new(0, -0.3 + lift, 0),
				walk.deck,
				walk.material
			)
			block(
				floor,
				Vector3.new(long * 0.96, 1.8, 1.4),
				frame * CFrame.new(0, -0.1 + lift, WALK_WIDTH / 2),
				walk.edge,
				"SmoothPlastic"
			)
			local top = frame * CFrame.new(0, 0.5, 0)
			-- Lamps and planters stand by the wall, and whoever sits down looks at the city.
			if index % 2 == 0 then
				local foot = top * CFrame.new(0, 0, -7.6) * CFrame.Angles(0, math.pi, 0)
				mesh(thingAt(furnished, "Lamp", foot), "MoonLamp", foot, 1, walk.lamp)
			else
				planter(furnished, top * CFrame.new(0, 0, -6.6), walk)
			end
			if index % 3 ~= 1 then
				bench(
					furnished,
					top * CFrame.new(long * 0.27, 0, -5.4) * CFrame.Angles(0, math.pi, 0),
					walk
				)
			end
		end
		if #floor.pieces > 0 then
			table.insert(output, deck)
			table.insert(output, seats)
		end
	end
end

-- Straight out from a plot to the promenade, where nothing is in the way.
local function laySpur(city: WorldPlan.CityPlan, spur: Spur, site: Site)
	local offset = (site.frame.Position - city.center) * Vector3.new(1, 0, 1)
	local way = offset.Unit
	local from, to = offset.Magnitude + site.radius * 0.7, WALK_REACH - WALK_WIDTH / 2 - 1
	if to - from < 6 then
		return
	end
	local land = landOf(city)
	for step = 0, 6 do
		local at = city.center + way * (from + (to - from) * step / 6)
		if roomIn(land, at.X, at.Z) < spur.width / 2 + 1.5 then
			return
		end
	end
	local a, b = city.center + way * from, city.center + way * to
	local line = thingAt(site, "Fixed", CFrame.new(a))
	block(
		line,
		Vector3.new(spur.width, 1.4, to - from),
		CFrame.lookAt((a + b) / 2, b) * CFrame.new(0, spur.height - 0.7, 0),
		spur.colour,
		spur.material
	)
	if spur.light then
		drum(line, CFrame.new(b), 0.6, 0, 2, spur.light, "Neon")
	end
end

local layouts = {} :: { [string]: { Group } }

local function never() end

-- Everything there is in one city. Worked out once. It is a tenth of a second's work, so
-- whoever has frames to draw hands over a `breathe` that waits when it is time to.
function MoonGrounds.Of(city: WorldPlan.CityPlan, breathe: (() -> ())?): { Group }
	local known = layouts[city.cityId]
	if known then
		return known
	end
	local output = {} :: { Group }
	local recipe = RECIPES[city.cityId]
	local rest = breathe or never
	if not recipe then
		return output
	end
	local seed = 0
	for index = 1, #city.cityId do
		seed = seed * 31 % 100003 + string.byte(city.cityId, index)
	end
	local dice = WorldPlan.Dice(WorldPlan.Seed + seed)
	promenade(city, recipe, dice, output)

	local land = landOf(city)
	rest()
	local grid = measure(land, rest)
	for _, plot in recipe.plots do
		for number = 1, plot.count do
			rest()
			local index, radius, half, turn
			if plot.long then
				index, half, turn = findLong(grid, plot, land.turn, dice)
				radius = plot.radius
			else
				index, radius = findRound(grid, plot, dice)
				half = radius
			end
			if not index then
				break
			end
			local at = Vector3.new(grid.x[index], city.center.Y, grid.z[index])
			-- Round ones have their back to the middle of the city.
			local frame = if turn
				then CFrame.new(at) * CFrame.Angles(0, turn, 0)
				else CFrame.lookAt(at, at + (at - city.center) * Vector3.new(1, 0, 1))
			local site: Site = {
				frame = frame,
				radius = radius,
				half = half,
				dice = dice,
				recipe = recipe,
				things = {},
				number = number,
			}
			BUILDERS[plot.what](site)
			if recipe.spur then
				laySpur(city, recipe.spur, site)
			end
			table.insert(output, {
				what = plot.what,
				center = at,
				reach = math.max(radius, half),
				range = if plot.small then NEAR else FAR,
				things = site.things,
			})
			if turn then
				local steps = math.ceil(half / plot.radius)
				for step = -steps, steps do
					local spot = frame * Vector3.new(0, 0, half * step / steps)
					take(grid, spot.X, spot.Z, plot.radius * 1.2)
				end
			else
				take(grid, at.X, at.Z, radius)
			end
		end
	end
	local count = 0
	for _, group in output do
		for _, thing in group.things do
			for _, piece in thing.pieces do
				if piece.solid then
					count += 1
					thing.id = `{city.cityId}_{count}`
					break
				end
			end
		end
	end
	layouts[city.cityId] = output
	return output
end

-- As big as the containers of PropKit, which stand on their foot.
local CARGO = Vector3.new(8, 8.06, 20.12)

-- Everything solid in one city.
function MoonGrounds.CoversOf(city: WorldPlan.CityPlan, breathe: (() -> ())?): { Cover }
	local covers = {} :: { Cover }
	for _, group in MoonGrounds.Of(city, breathe) do
		for _, thing in group.things do
			if not thing.id then
				continue
			end
			local cover: Cover = {
				id = thing.id,
				at = thing.at,
				reach = thing.reach,
				top = -math.huge,
				solids = {},
			}
			for _, piece in thing.pieces do
				if not piece.solid then
					continue
				end
				local solid: Solid = if piece.shape == "Cargo"
					then {
						shape = "Block",
						size = CARGO * piece.size.X,
						frame = piece.frame * CFrame.new(0, CARGO.Y * piece.size.X / 2, 0),
					}
					else { shape = piece.shape :: any, size = piece.size, frame = piece.frame }
				table.insert(cover.solids, solid)
				local size, frame = solid.size, solid.frame
				local high = if solid.shape == "Ball"
					then size.Y
					else math.abs(frame.XVector.Y) * size.X
						+ math.abs(frame.YVector.Y) * size.Y
						+ math.abs(frame.ZVector.Y) * size.Z
				cover.top = math.max(cover.top, frame.Y + high / 2)
			end
			table.insert(covers, cover)
		end
	end
	return covers
end

return table.freeze(MoonGrounds)
