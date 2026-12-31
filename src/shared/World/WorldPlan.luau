--!strict
--!native
--!optimize 2

-- Deterministic description of every map: Storm Island, and The Deep far out to the
-- east of it. Both stand in the one world at once, and a round is played on one. The server turns this plan into
-- collision, health and gameplay objects; every client turns the same plan into
-- detailed local visuals. Nothing here creates an Instance, so both sides can
-- evaluate it cheaply and always agree about where every building stands.

export type CityPlan = {
	cityId: string,
	-- The region it stands in, which is also the id of its map.
	region: string,
	displayName: string,
	style: string,
	center: Vector3,
	radius: number,
	spawn: CFrame,
	hub: CFrame,
	factory: CFrame,
	corePosition: Vector3,
	-- The power station that holds up the core's shield (CoreShield). Towns have none.
	power: CFrame?,
	-- The two guns in front of it, on the side the kaiju comes from.
	powerGuns: { CFrame },
	turretSites: { CFrame },
}

export type BuildingPlan = {
	id: string,
	cityId: string,
	style: string,
	kind: string,
	cframe: CFrame, -- centre of the footprint, on the ground
	size: Vector3,
	seed: number,
	health: number,
	energy: number,
	material: string,
	crushable: boolean,
	surface: string,
}

export type BlockPlan = {
	cityId: string,
	style: string,
	kind: string, -- "Built" | "Park" | "Core" | "Power" | "Yard" | "Hero" | "Suburb"
	corners: { Vector3 }, -- clockwise kerb line, always a rectangle
	center: Vector3,
	frame: CFrame, -- on the ground, X along the first side
	size: Vector2, -- kerb to kerb
	cornerRadius: number,
	cutCorners: boolean, -- chamfered like Barcelona instead of rounded
	seed: number,
	centrality: number,
}

export type StreetPlan = {
	cityId: string,
	from: Vector3,
	to: Vector3,
	halfWidth: number,
	avenue: boolean,
	fromKey: number,
	toKey: number,
	-- Distance from each end to the edge of the junction it meets.
	fromInset: number,
	toInset: number,
	-- Whether that junction is a real crossing with zebras and stop lines.
	fromCrossing: boolean,
	toCrossing: boolean,
	-- No block on that side, looking from `from` to `to`.
	leftOpen: boolean,
	rightOpen: boolean,
}

export type JunctionPlan = {
	cityId: string,
	key: number,
	frame: CFrame,
	halfX: number,
	halfZ: number,
	-- Which sides a road leaves by, in the junction's own axes.
	east: boolean,
	west: boolean,
	south: boolean,
	north: boolean,
	gun: boolean,
}

-- `street` marks the stretch that a town's own main street already covers.
export type RoadPoint = { position: Vector3, bridge: boolean, street: boolean }
export type HighwayPlan = { name: string, points: { RoadPoint }, halfWidth: number }

export type Plan = {
	cities: { CityPlan },
	towns: { CityPlan },
	buildings: { BuildingPlan },
	buildingById: { [string]: BuildingPlan },
	blocks: { BlockPlan },
	streets: { StreetPlan },
	junctions: { JunctionPlan },
	highways: { HighwayPlan },
	heroTower: CFrame,
}

type CityDefinition = {
	cityId: string,
	region: string,
	displayName: string,
	style: string,
	x: number,
	z: number,
	y: number,
	radius: number,
	pitchX: number,
	pitchZ: number,
	rotation: number,
	heightScale: number,
	parkChance: number,
	-- How much neighbouring blocks differ in length; 0 is a drilled parade ground.
	variety: number,
	-- Chance that two blocks merge into one long one, which breaks up the grid.
	mergeChance: number,
	cornerRadius: number,
	cutCorners: boolean,
	seed: number,
}

local Land = require(script.Parent.Land)

local WorldPlan = {}

WorldPlan.Seed = 74119
WorldPlan.SeaLevel = 0

-- A square of ground around an origin on the X axis. Far enough apart that neither
-- can be seen, streamed or walked to from the other.
export type Region = { id: string, originX: number, halfExtent: number }
local ISLAND: Region = table.freeze({ id = "island", originX = 0, halfExtent = 4352 })
local DEEP: Region = table.freeze({ id = "deep", originX = 20480, halfExtent = 3072 })
local MOON: Region = table.freeze({ id = "moon", originX = -20480, halfExtent = 2560 })
WorldPlan.Island = ISLAND
WorldPlan.Deep = DEEP
WorldPlan.Moon = MOON
WorldPlan.Regions = table.freeze({ ISLAND, DEEP, MOON }) :: { Region }
for _, region in WorldPlan.Regions do
	Land.Load(region.id, region.originX)
end
local BORDER = 11000

function WorldPlan.RegionAt(x: number): Region
	return if x > BORDER then DEEP elseif x < -BORDER then MOON else ISLAND
end

function WorldPlan.IsMoon(x: number): boolean
	return x < -BORDER
end

-- How dark the dust of the moon is: 0 on the high ground, 1 on the old plains of lava.
function WorldPlan.DarkSea(x: number, z: number): number
	local value = math.noise(x * 0.0011, z * 0.0011, 29.3)
		+ math.noise(x * 0.0047, z * 0.0047, 12.1) * 0.22
	return math.clamp((value - 0.02) / 0.26, 0, 1)
end

-- How thick the woods are: over 0 there are trees, and the more the closer they stand.
-- They come in belts with open grass between them, as they do where people farm.
function WorldPlan.Woods(x: number, z: number): number
	return math.noise(x * 0.0016, z * 0.0016, 77.3) * 1.3
		+ math.noise(x * 0.0058, z * 0.0058, 31.9) * 0.5
end

-- The range in the south-west is the only one with snow on it.
function WorldPlan.IsSnowy(x: number, z: number): boolean
	return x < 200 and z > 700 and x > -BORDER
end

-- Where the cities stand under glass.
function WorldPlan.HasDomes(region: Region): boolean
	return region == DEEP or region == MOON
end

-- The moon is a small world and falls away on every side, so what is tall comes over the
-- horizon head first. How high its middle is, and how big a ball it would be.
local MOON_TOP = 280
local MOON_BALL = 12000
local function moonCurve(x: number, z: number): number
	local dx = x - MOON.originX
	return MOON_TOP - (dx * dx + z * z) / (2 * MOON_BALL)
end

function WorldPlan.IsDeep(x: number): boolean
	return x > BORDER
end

-- Where kaiju wake: a flat floor, high ground around it, and one way out towards
-- each city. Nothing is built inside the outer radius. They stand either side of the
-- island's middle, so that no city has one on its doorstep and neither kaiju has a
-- shorter walk to its first city than the other.
export type Lair = {
	id: string,
	region: string,
	name: string,
	center: Vector3, -- on the ground
	floorRadius: number,
	rimRadius: number,
	outerRadius: number,
	-- Half the width of a way out where it is level, and where the walls are whole.
	gapInner: number,
	gapOuter: number,
}
WorldPlan.Lairs = table.freeze({
	-- A dead volcano that a thunderstorm never leaves.
	StormPeak = table.freeze({
		id = "StormPeak",
		region = "island",
		name = "Storm Peak",
		center = Vector3.new(430, 33, 300),
		floorRadius = 270,
		rimRadius = 400,
		outerRadius = 640,
		gapInner = 58,
		gapOuter = 165,
	}) :: Lair,
	-- Cut into a hill in square steps.
	Quarry = table.freeze({
		id = "Quarry",
		region = "island",
		name = "The Old Quarry",
		center = Vector3.new(-560, 22, -390),
		floorRadius = 175,
		rimRadius = 290,
		outerRadius = 400,
		gapInner = 44,
		gapOuter = 76,
	}) :: Lair,
	-- A hole in the sea floor that nobody has seen the bottom of.
	Rift = table.freeze({
		id = "Rift",
		region = "deep",
		name = "The Rift",
		center = Vector3.new(20480, 16, 0),
		floorRadius = 230,
		rimRadius = 360,
		outerRadius = 600,
		gapInner = 60,
		gapOuter = 150,
	}) :: Lair,
	-- The biggest crater on the moon.
	GreatCrater = table.freeze({
		id = "GreatCrater",
		region = "moon",
		name = "The Great Crater",
		center = Vector3.new(-20480, 262, 0),
		floorRadius = 210,
		rimRadius = 320,
		outerRadius = 540,
		gapInner = 60,
		gapOuter = 150,
	}) :: Lair,
})

-- Places nobody built. A kaiju is at home in one, so there is nothing here to break;
-- one of them wakes every so often (WildRules). They stand between the cities,
-- well out of reach of all of them, and nearer to the lairs than to most.
export type WildPlace = {
	id: string,
	region: string,
	name: string,
	center: Vector3, -- on the ground
	-- Level out to here, and as the country lies again from there on.
	flat: number,
	clear: number,
	-- Something waits here for whoever is first (TreasureRules). Such a place never wakes.
	prize: Prize?,
}
export type Prize = "Weapon" | "Helper"
local WILD_PLACES = {
	table.freeze({
		id = "WhisperingWood",
		region = "island",
		name = "Whispering Wood",
		center = Vector3.new(-1120, 34, 700),
		flat = 118,
		clear = 430,
	}) :: WildPlace,
	-- On a tongue of land that reaches out into the lake.
	table.freeze({
		id = "MirrorLake",
		region = "island",
		name = "Mirror Lake",
		center = Vector3.new(880, 5, 962),
		flat = 74,
		clear = 132,
	}) :: WildPlace,
	table.freeze({
		id = "OldStones",
		region = "island",
		name = "Old Stones",
		center = Vector3.new(470, 25, -790),
		flat = 118,
		clear = 280,
	}) :: WildPlace,
	table.freeze({
		id = "CoralGardens",
		region = "deep",
		name = "Coral Gardens",
		center = Vector3.new(20480 + 1000, 58, -900),
		flat = 126,
		clear = 300,
	}) :: WildPlace,
	table.freeze({
		id = "SunkenFleet",
		region = "deep",
		name = "Sunken Fleet",
		center = Vector3.new(20480 - 860, 38, 790),
		flat = 138,
		clear = 310,
	}) :: WildPlace,
	table.freeze({
		id = "JellyGarden",
		region = "deep",
		name = "Jelly Garden",
		center = Vector3.new(20480 + 640, 84, 1060),
		flat = 126,
		clear = 300,
	}) :: WildPlace,
	table.freeze({
		id = "CrystalGarden",
		region = "moon",
		name = "Crystal Garden",
		center = Vector3.new(-20480 + 1240, 158, -1180),
		flat = 126,
		clear = 320,
	}) :: WildPlace,
	table.freeze({
		id = "FallenStar",
		region = "moon",
		name = "Fallen Star",
		center = Vector3.new(-20480 - 1320, 146, 1240),
		flat = 126,
		clear = 320,
	}) :: WildPlace,
	-- The first people to come here left everything where it came down.
	table.freeze({
		id = "LostLanders",
		region = "moon",
		name = "Lost Landers",
		center = Vector3.new(-20480 - 1300, 146, -1380),
		flat = 126,
		clear = 270,
	}) :: WildPlace,
	-- Two on each map where something waits for whoever gets there first. They stand about
	-- as far from the lairs as from the nearest city, and well away from the other three.
	table.freeze({
		id = "CrashedPlane",
		region = "island",
		name = "Crashed Plane",
		center = Vector3.new(1280, 31, -100),
		flat = 140,
		clear = 340,
		prize = "Weapon" :: Prize,
	}) :: WildPlace,
	table.freeze({
		id = "OldGuardian",
		region = "island",
		name = "Old Guardian",
		center = Vector3.new(-1180, 43, -100),
		flat = 165,
		clear = 360,
		prize = "Helper" :: Prize,
	}) :: WildPlace,
	table.freeze({
		id = "SunkenTemple",
		region = "deep",
		name = "Sunken Temple",
		center = Vector3.new(20480 - 640, 31, -760),
		flat = 140,
		clear = 330,
		prize = "Weapon" :: Prize,
	}) :: WildPlace,
	table.freeze({
		id = "GiantBones",
		region = "deep",
		name = "Giant Bones",
		center = Vector3.new(20480 + 1160, 29, 140),
		flat = 165,
		clear = 360,
		prize = "Helper" :: Prize,
	}) :: WildPlace,
	table.freeze({
		id = "AlienWreck",
		region = "moon",
		name = "Alien Wreck",
		center = Vector3.new(-20480 + 400, 250, 740),
		flat = 165,
		clear = 360,
		prize = "Weapon" :: Prize,
	}) :: WildPlace,
	table.freeze({
		id = "AlienNest",
		region = "moon",
		name = "Alien Nest",
		center = Vector3.new(-20480 - 580, 243, -700),
		flat = 130,
		clear = 320,
		prize = "Helper" :: Prize,
	}) :: WildPlace,
} :: { WildPlace }
WorldPlan.WildPlaces = table.freeze(WILD_PLACES) :: { WildPlace }

-- Where people came to look at the monster: a few small buildings just outside the way out
-- that leads to a town soonest. A kaiju is meant to flatten one on its way past, a few steps
-- from where it wakes. It is no town: nobody commands it, it is not on the map, no guns stand
-- in it, and it is worth a quarter of the first evolution.
export type Outpost = {
	-- What its buildings carry in place of a city's id.
	id: string,
	lair: string,
	region: string,
	-- In the middle of its yard, on the ground. The kaiju comes past on the side it faces.
	frame: CFrame,
	center: Vector3,
	buildings: { string },
}
type OutpostSite = {
	lair: string,
	region: string,
	style: string,
	x: number,
	z: number,
	-- As high as the highest ground under any of its houses. The yard is only ever filled up
	-- to it and nothing is dug away, or the land that is drawn from far off would show.
	y: number,
	-- Degrees.
	turn: number,
	seed: number,
	-- The kind, where it stands in the yard, and its size.
	pieces: { { kind: string, x: number, z: number, size: Vector3 } },
}
-- Half of the level yard, and how far round it the ground slopes back to how it lies.
WorldPlan.OutpostYard = Vector2.new(62, 36)
local OUTPOST_BANK = 45
-- Far more than their size is worth, so that the first smashes of a round fill the ring by
-- something to look at.
WorldPlan.OutpostEnergy = 7
-- Two smashes of the weakest of the four, however tall it is.
local OUTPOST_HEALTH = 8
local OUTPOST_SITES: { OutpostSite } = {
	-- Storm watchers, with a radar and a lookout.
	{
		lair = "StormPeak",
		region = "island",
		style = "Town",
		x = 470,
		z = 912,
		y = 23.6,
		turn = 117,
		seed = 3001,
		pieces = {
			{ kind = "Radar", x = -36, z = 14, size = Vector3.new(34, 50, 34) },
			{ kind = "AirTower", x = 2, z = 22, size = Vector3.new(20, 66, 20) },
			{ kind = "Warehouse", x = 38, z = 18, size = Vector3.new(30, 23, 24) },
			{ kind = "House", x = -8, z = -16, size = Vector3.new(26, 18, 20) },
			{ kind = "House", x = 30, z = -16, size = Vector3.new(26, 19, 20) },
		},
	},
	-- The office of the quarry, its sheds, its silo and its fuel.
	{
		lair = "Quarry",
		region = "island",
		style = "Industrial",
		x = -589,
		z = -867,
		y = 33.2,
		turn = -97,
		seed = 3020,
		pieces = {
			{ kind = "Silo", x = -40, z = 14, size = Vector3.new(22, 48, 22) },
			{ kind = "Warehouse", x = -6, z = 18, size = Vector3.new(34, 24, 24) },
			{ kind = "Warehouse", x = 36, z = 16, size = Vector3.new(36, 23, 26) },
			{ kind = "House", x = -26, z = -18, size = Vector3.new(27, 18, 20) },
			{ kind = "FuelTanks", x = 22, z = -16, size = Vector3.new(34, 22, 23) },
		},
	},
	-- Divers who drill and measure.
	{
		lair = "Rift",
		region = "deep",
		style = "Outpost",
		x = 20651,
		z = -552,
		y = 35.7,
		turn = 58.7,
		seed = 3040,
		pieces = {
			{ kind = "Radar", x = -38, z = 14, size = Vector3.new(30, 48, 30) },
			{ kind = "Habitat", x = 2, z = 16, size = Vector3.new(34, 23, 26) },
			{ kind = "Silo", x = 40, z = 14, size = Vector3.new(22, 46, 22) },
			{ kind = "Habitat", x = -14, z = -18, size = Vector3.new(34, 21, 24) },
			{ kind = "Habitat", x = 28, z = -18, size = Vector3.new(32, 20, 22) },
		},
	},
	-- A survey camp and the rocket it came in.
	{
		lair = "GreatCrater",
		region = "moon",
		style = "MoonCamp",
		x = -20254,
		z = -465,
		y = 289.3,
		turn = 88.9,
		seed = 3060,
		pieces = {
			{ kind = "Rocket", x = -38, z = 14, size = Vector3.new(26, 58, 26) },
			{ kind = "MoonShed", x = 0, z = 18, size = Vector3.new(40, 26, 28) },
			{ kind = "FuelTanks", x = 42, z = 14, size = Vector3.new(30, 23, 25) },
			{ kind = "MoonHome", x = -16, z = -16, size = Vector3.new(33, 21, 27) },
			{ kind = "MoonHome", x = 24, z = -16, size = Vector3.new(33, 20, 27) },
		},
	},
}
WorldPlan.Outposts = {} :: { [string]: Outpost }
for _, site in OUTPOST_SITES do
	local center = Vector3.new(site.x, site.y, site.z)
	local buildings = {}
	for index in site.pieces do
		table.insert(buildings, `outpost_{site.lair}_{index}`)
	end
	WorldPlan.Outposts[site.lair] = table.freeze({
		id = `Outpost_{site.lair}`,
		lair = site.lair,
		region = site.region,
		frame = CFrame.new(center) * CFrame.Angles(0, math.rad(site.turn), 0),
		center = center,
		buildings = table.freeze(buildings),
	}) :: Outpost
end
table.freeze(WorldPlan.Outposts)

-- How far outside the yard of an outpost a place is, and nought inside it.
local function yardDistance(outpost: Outpost, x: number, z: number): number
	local inside = outpost.frame:PointToObjectSpace(Vector3.new(x, outpost.center.Y, z))
	local dx = math.max(0, math.abs(inside.X) - WorldPlan.OutpostYard.X)
	local dz = math.max(0, math.abs(inside.Z) - WorldPlan.OutpostYard.Y)
	return math.sqrt(dx * dx + dz * dz)
end

local STORM_PEAK: Lair = WorldPlan.Lairs.StormPeak
local QUARRY: Lair = WorldPlan.Lairs.Quarry
local RIFT: Lair = WorldPlan.Lairs.Rift
local GREAT_CRATER: Lair = WorldPlan.Lairs.GreatCrater
local PEAK_FLOOR_HEIGHT = 24
local QUARRY_BENCH_WIDTH = 38
local QUARRY_BENCH_HEIGHT = 26
WorldPlan.RiverHalfWidth = 40

local CITY_DEFINITIONS: { CityDefinition } = {
	{
		cityId = "ArcPowerPlant",
		region = "island",
		displayName = "Arc Power Plant",
		style = "Industrial",
		x = -2536,
		z = 411,
		y = 18,
		radius = 509,
		pitchX = 190,
		pitchZ = 162,
		rotation = 14,
		heightScale = 0.55,
		parkChance = 0.05,
		variety = 0.16,
		mergeChance = 0.3,
		cornerRadius = 9,
		cutCorners = false,
		seed = 311,
	},
	{
		cityId = "CentralCity",
		region = "island",
		displayName = "Central City",
		style = "Downtown",
		x = -298,
		z = -2493,
		y = 14,
		radius = 611,
		pitchX = 190,
		pitchZ = 127,
		rotation = -9,
		heightScale = 1.12,
		parkChance = 0.09,
		variety = 0.14,
		mergeChance = 0.1,
		cornerRadius = 8,
		cutCorners = false,
		seed = 127,
	},
	{
		cityId = "AzureHarbour",
		region = "island",
		displayName = "Azure Harbour",
		style = "Harbour",
		x = 2380,
		z = -567,
		y = 10,
		radius = 552,
		pitchX = 149,
		pitchZ = 149,
		rotation = 23,
		heightScale = 0.68,
		parkChance = 0.11,
		variety = 0.06,
		mergeChance = 0.08,
		cornerRadius = 15,
		cutCorners = true,
		seed = 509,
	},
	{
		cityId = "TitanFortress",
		region = "island",
		displayName = "Titan Fortress",
		style = "Fortress",
		x = 326,
		z = 2578,
		y = 42,
		radius = 505,
		pitchX = 155,
		pitchZ = 155,
		rotation = -21,
		heightScale = 0.6,
		parkChance = 0.07,
		variety = 0,
		mergeChance = 0.06,
		cornerRadius = 6,
		cutCorners = false,
		seed = 743,
	},
}

-- Four cities under glass. Smaller and closer built than the ones on the island,
-- because everything has to fit under its dome.
local DEEP_CITIES: { CityDefinition } = {
	{
		cityId = "PearlHaven",
		region = "deep",
		displayName = "Pearl Haven",
		style = "Reef",
		x = 20480 + 420,
		z = -2110,
		y = 34,
		radius = 351,
		pitchX = 148,
		pitchZ = 134,
		rotation = 12,
		heightScale = 0.62,
		parkChance = 0.12,
		variety = 0.1,
		mergeChance = 0.12,
		cornerRadius = 15,
		cutCorners = true,
		seed = 1213,
	},
	{
		cityId = "VentWorks",
		region = "deep",
		displayName = "Vent Works",
		style = "Foundry",
		x = 20480 + 2120,
		z = 380,
		y = 28,
		radius = 351,
		pitchX = 160,
		pitchZ = 142,
		rotation = -17,
		heightScale = 0.5,
		parkChance = 0.05,
		variety = 0.14,
		mergeChance = 0.2,
		cornerRadius = 9,
		cutCorners = false,
		seed = 1427,
	},
	{
		cityId = "LanternBay",
		region = "deep",
		displayName = "Lantern Bay",
		style = "Reef",
		x = 20480 - 390,
		z = 2130,
		y = 30,
		radius = 351,
		pitchX = 142,
		pitchZ = 142,
		rotation = 28,
		heightScale = 0.68,
		parkChance = 0.1,
		variety = 0.08,
		mergeChance = 0.1,
		cornerRadius = 15,
		cutCorners = true,
		seed = 1613,
	},
	{
		cityId = "FortFathom",
		region = "deep",
		displayName = "Fort Fathom",
		style = "Foundry",
		x = 20480 - 2140,
		z = -330,
		y = 40,
		radius = 351,
		pitchX = 150,
		pitchZ = 150,
		rotation = 7,
		heightScale = 0.56,
		parkChance = 0.06,
		variety = 0,
		mergeChance = 0.08,
		cornerRadius = 6,
		cutCorners = false,
		seed = 1811,
	},
}

-- Four under glass, each round something nobody else has.
local MOON_CITIES: { CityDefinition } = {
	{
		cityId = "MoonGardens",
		region = "moon",
		displayName = "Moon Gardens",
		style = "MoonGarden",
		x = MOON.originX + -1480,
		z = -300,
		y = math.round(moonCurve(MOON.originX + -1480, -300)),
		radius = 351,
		pitchX = 148,
		pitchZ = 138,
		rotation = 16,
		heightScale = 0.66,
		parkChance = 0.2,
		variety = 0.1,
		mergeChance = 0.12,
		cornerRadius = 15,
		cutCorners = true,
		seed = 2017,
	},
	{
		cityId = "DeepDig",
		region = "moon",
		displayName = "Deep Dig",
		style = "MoonMine",
		x = MOON.originX + 290,
		z = -1480,
		y = math.round(moonCurve(MOON.originX + 290, -1480)),
		radius = 351,
		pitchX = 150,
		pitchZ = 142,
		rotation = 9,
		heightScale = 0.5,
		parkChance = 0.08,
		variety = 0.12,
		mergeChance = 0.14,
		cornerRadius = 8,
		cutCorners = true,
		seed = 2411,
	},
	{
		cityId = "RocketPort",
		region = "moon",
		displayName = "Rocket Port",
		style = "MoonPort",
		x = MOON.originX + 1450,
		z = 360,
		y = math.round(moonCurve(MOON.originX + 1450, 360)),
		radius = 351,
		pitchX = 148,
		pitchZ = 138,
		rotation = -13,
		heightScale = 0.54,
		parkChance = 0.06,
		variety = 0.12,
		mergeChance = 0.16,
		cornerRadius = 9,
		cutCorners = false,
		seed = 2239,
	},
	{
		cityId = "EchoStation",
		region = "moon",
		displayName = "Echo Station",
		style = "MoonStation",
		x = MOON.originX + -290,
		z = 1480,
		y = math.round(moonCurve(MOON.originX + -290, 1480)),
		radius = 351,
		pitchX = 146,
		pitchZ = 140,
		rotation = -8,
		heightScale = 0.72,
		parkChance = 0.1,
		variety = 0.08,
		mergeChance = 0.1,
		cornerRadius = 14,
		cutCorners = true,
		seed = 2633,
	},
}

local TOWN_DEFINITIONS: { CityDefinition } = {}
local DEEP_TOWNS: { CityDefinition } = {}
local MOON_TOWNS: { CityDefinition } = {}
do
	-- Unwalled settlements between the lairs and the cities give the kaiju
	-- something to smash, and defenders something to lose, before first contact.
	local sites = {
		{ "Pinegate", -1431, -1300, 16, 2 },
		{ "Saltmarsh", 1275, -1842, 14, 4 },
		{ "Cinder Row", -1204, 1530, 20, 6 },
		{ "Lakeside", 1077, 1303, 18, 8 },
		{ "Highfold", 640, -1150, 24, 10 },
		{ "Millbrook", -2080, -560, 17, 12 },
		{ "Gullwing", 1960, -1560, 12, 14 },
		{ "Fernhollow", 1950, 560, 16, 16 },
		{ "Emberfield", -2050, 1330, 19, 18 },
	}
	for index, site in sites do
		table.insert(TOWN_DEFINITIONS, {
			cityId = `Town{index}`,
			region = "island",
			displayName = site[1] :: string,
			style = "Town",
			x = site[2] :: number,
			z = site[3] :: number,
			y = site[4] :: number,
			radius = 214,
			pitchX = 123,
			pitchZ = 109,
			-- Replaced by the direction of the highway that runs through it.
			rotation = 0,
			heightScale = 1,
			parkChance = 0.12,
			variety = 0.12,
			mergeChance = 0,
			cornerRadius = 7,
			cutCorners = false,
			seed = 900 + (site[5] :: number),
		})
	end
	-- Outposts on the sea floor, without a dome.
	local outposts = {
		{ "Kelp Farm", 1450, -1190, 30, 32 },
		{ "Barnacle Row", 1130, 1500, 26, 34 },
		{ "Wreck Point", -1480, 1180, 32, 36 },
		{ "Station Nine", -1130, -1470, 36, 38 },
	}
	for index, site in outposts do
		table.insert(DEEP_TOWNS, {
			cityId = `TownD{index}`,
			region = "deep",
			displayName = site[1] :: string,
			style = "Outpost",
			x = DEEP.originX + (site[2] :: number),
			z = site[3] :: number,
			y = site[4] :: number,
			radius = 198,
			pitchX = 123,
			pitchZ = 109,
			rotation = 0,
			heightScale = 1,
			parkChance = 0.1,
			variety = 0.12,
			mergeChance = 0,
			cornerRadius = 12,
			cutCorners = true,
			seed = 900 + (site[5] :: number),
		})
	end
end
do
	local camps = {
		{ "Dusty Camp", -850, -1190, 42 },
		{ "Crater View", 830, -650, 44 },
		{ "Sunny Side", 830, 1290, 46 },
		{ "Bootprint", -930, 700, 48 },
	}
	for index, site in camps do
		local x, z = MOON.originX + (site[2] :: number), site[3] :: number
		table.insert(MOON_TOWNS, {
			cityId = `TownM{index}`,
			region = "moon",
			displayName = site[1] :: string,
			style = "MoonCamp",
			x = x,
			z = z,
			y = math.round(moonCurve(x, z)),
			radius = 198,
			pitchX = 123,
			pitchZ = 109,
			rotation = 0,
			heightScale = 1,
			parkChance = 0.1,
			variety = 0.12,
			mergeChance = 0,
			cornerRadius = 12,
			cutCorners = true,
			seed = 900 + (site[4] :: number),
		})
	end
end
local ALL_SETTLEMENTS = {
	CITY_DEFINITIONS,
	DEEP_CITIES,
	MOON_CITIES,
	TOWN_DEFINITIONS,
	DEEP_TOWNS,
	MOON_TOWNS,
} :: { { CityDefinition } }
-- How far the glass over a city stands from its middle, and how high.
WorldPlan.DomeRadius = 466
WorldPlan.DomeHeight = 341
-- How much bigger that is than the glass in assets/blender/props was modelled.
WorldPlan.DomeScale = 466 / 410

-- Where a city's aircraft fly from (AirWing): level ground of its own, just outside the
-- last houses, with a hangar and a tower that can be smashed.
export type Airbase = {
	cityId: string,
	region: string,
	-- On the ground in the middle of it, facing the way they take off.
	frame: CFrame,
	center: Vector3,
	-- Level out to here, and as the country lies again from there on.
	flat: number,
	clear: number,
	-- The buildings it is made of. Without the hangar nothing flies.
	hangar: string,
	tower: string?,
	-- Where a commander stands to take it, in front of the doors, and its two guns.
	gate: Vector3,
	guns: { CFrame },
	-- And where they get into a jet: beside that ring, on the side away from the city.
	stand: CFrame,
}
-- Which way out of its city each one lies: degrees from the direction of the middle of the
-- map. Picked where the land is least disturbed, and clear of roads, towns and water.
local AIRBASE_TURNS: { [string]: number } = {
	ArcPowerPlant = 40,
	CentralCity = -80,
	AzureHarbour = -30,
	TitanFortress = 70,
	PearlHaven = -90,
	VentWorks = -10,
	LanternBay = 110,
	FortFathom = -20,
	MoonGardens = 80,
	DeepDig = -70,
	RocketPort = -90,
	EchoStation = -70,
}
local AIRFIELD_FLAT, DOCK_FLAT = 190, 105
local AIRBASE_CLEAR = 1.9
-- Seen from the middle of the base: the runway of an airfield starts at the doors of its
-- hangar. Submarines and spaceships need none.
WorldPlan.Airfield = table.freeze({
	hangar = Vector3.new(0, 0, 140),
	hangarSize = Vector3.new(96, 36, 62),
	tower = Vector3.new(-78, 0, 95),
	towerSize = Vector3.new(20, 66, 20),
	dock = Vector3.new(0, 0, 46),
	penSize = Vector3.new(100, 38, 64),
	baySize = Vector3.new(100, 40, 64),
	runwayFrom = 104,
	runwayTo = -184,
	runwayWidth = 46,
	runwayGate = Vector3.new(0, 0, 82),
	dockGate = Vector3.new(0, 0, -14),
	-- Clear of the runway and of the lamps that lead in to a dock.
	runwayGuns = table.freeze({ Vector3.new(62, 0, 10), Vector3.new(-62, 0, -60) }),
	dockGuns = table.freeze({ Vector3.new(74, 0, -14), Vector3.new(-74, 0, -14) }),
	-- Clear of the wings of whatever comes out of the doors or goes home through them, which
	-- reach 34 studs out on a runway there and 41 at a dock. On the side of +x; the other is
	-- its mirror.
	runwayStand = Vector3.new(41, 0.3, 90),
	dockStand = Vector3.new(46, 0.3, 6),
	standTurn = 60,
})
local AIRBASES: { [string]: Airbase } = {}
for _, region in WorldPlan.Regions do
	local isIsland = region.id == ISLAND.id
	for _, city in
		if isIsland
			then CITY_DEFINITIONS
			elseif region.id == DEEP.id then DEEP_CITIES
			else MOON_CITIES
	do
		local toMiddle = math.atan2(-city.z, region.originX - city.x)
		local turn = toMiddle + math.rad(AIRBASE_TURNS[city.cityId])
		local out = if isIsland then city.radius * 1.12 + 215 else WorldPlan.DomeRadius + 165
		local center =
			Vector3.new(city.x + math.cos(turn) * out, city.y, city.z + math.sin(turn) * out)
		-- Past the city and not over it, on the side the middle of the map is.
		local side = if AIRBASE_TURNS[city.cityId] > 0 then -1 else 1
		local along = Vector3.new(-math.sin(turn) * side, 0, math.cos(turn) * side)
		local flat = if isIsland then AIRFIELD_FLAT else DOCK_FLAT
		local frame = CFrame.new(center) * CFrame.Angles(0, math.atan2(-along.X, -along.Z), 0)
		local field = WorldPlan.Airfield
		local guns = {}
		for index, at in if isIsland then field.runwayGuns else field.dockGuns do
			guns[index] = frame * CFrame.new(at)
		end
		local stand = if isIsland then field.runwayStand else field.dockStand
		AIRBASES[city.cityId] = table.freeze({
			cityId = city.cityId,
			region = region.id,
			frame = frame,
			center = center,
			flat = flat,
			clear = flat * AIRBASE_CLEAR,
			hangar = `airbase_{city.cityId}`,
			tower = if isIsland then `airtower_{city.cityId}` else nil,
			gate = frame * (if isIsland then field.runwayGate else field.dockGate),
			guns = table.freeze(guns),
			stand = frame
				* CFrame.new(stand.X * -side, stand.Y, stand.Z)
				* CFrame.Angles(0, math.rad(field.standTurn) * -side, 0),
		})
	end
end

-- Where a kaiju finds a sky nest (NestContract): two on each map, on either side of where it
-- starts, each about as far from the nearest city as from the next.
export type Nest = {
	id: string,
	region: string,
	center: Vector3, -- on the ground
	-- Level out to here, and as the country lies again from there on.
	flat: number,
	clear: number,
}
local NEST_FLAT, NEST_CLEAR = 42, 120
local NESTS = {} :: { Nest }
for _, spot in
	{
		{ "NestEast", "island", 1110, 17.5, 570 },
		{ "NestWest", "island", -840, 29.7, -960 },
		{ "NestEastDeep", "deep", 660, 30.4, -480 },
		{ "NestWestDeep", "deep", -560, 27, 520 },
		{ "NestEastMoon", "moon", 630, 257.2, -240 },
		{ "NestWestMoon", "moon", -570, 268.8, 210 },
	} :: { { any } }
do
	local origin = if spot[2] == DEEP.id
		then DEEP.originX
		elseif spot[2] == MOON.id then MOON.originX
		else ISLAND.originX
	table.insert(
		NESTS,
		table.freeze({
			id = spot[1],
			region = spot[2],
			center = Vector3.new(origin + spot[3], spot[4], spot[5]),
			flat = NEST_FLAT,
			clear = NEST_CLEAR,
		})
	)
end
WorldPlan.Nests = table.freeze(NESTS)

local AVENUE_HALF_WIDTH = 26
local STREET_HALF_WIDTH = 18.5
local TOWN_HALF_WIDTH = 14
local HIGHWAY_HALF_WIDTH = 20
-- How far a highway runs dead straight on either side of a town's centre.
local MAIN_STREET_REACH = 200

local RIVER: { Vector2 } = {
	Vector2.new(1010, 900),
	Vector2.new(1330, 800),
	Vector2.new(1657, 1077),
	Vector2.new(1969, 1601),
	Vector2.new(2486, 1948),
	Vector2.new(2968, 2508),
	Vector2.new(3513, 3060),
}
-- The mountain lake it runs out of.
local LAKE = Vector2.new(1010, 900)
local LAKE_RADIUS = 160
-- How far the sea bites in beside Azure Harbour.
local BAY_DEPTH = 832

-- A small generator of our own keeps the island identical in every tool that
-- can run Luau, so the plan can be drawn and checked outside Studio.
export type Dice = {
	NextNumber: (self: Dice, minimum: number?, maximum: number?) -> number,
	NextInteger: (self: Dice, minimum: number, maximum: number) -> number,
}

local function newDice(seed: number): Dice
	local state = (seed * 48271 + 11) % 2147483647
	local function roll(): number
		state = state * 48271 % 2147483647
		return state / 2147483647
	end
	for _ = 1, 8 do
		roll()
	end
	local dice = {}
	function dice.NextNumber(_self: Dice, minimum: number?, maximum: number?): number
		local low = minimum or 0
		return low + ((maximum or 1) - low) * roll()
	end
	function dice.NextInteger(_self: Dice, minimum: number, maximum: number): number
		return minimum + math.floor(roll() * (maximum - minimum + 1))
	end
	return dice
end
WorldPlan.Dice = newDice

local function smoothstep(edge0: number, edge1: number, value: number): number
	local t = math.clamp((value - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function fbm(x: number, z: number, seed: number, octaves: number): number
	local total, amplitude, frequency = 0, 0.5, 1
	for _ = 1, octaves do
		total += math.noise(x * frequency, z * frequency, seed) * amplitude
		amplitude *= 0.5
		frequency *= 2.03
	end
	return total
end

local function segmentDistance(px: number, pz: number, a: Vector2, b: Vector2): number
	local dx, dz = b.X - a.X, b.Y - a.Y
	local t = ((px - a.X) * dx + (pz - a.Y) * dz) / (dx * dx + dz * dz)
	t = math.clamp(t, 0, 1)
	local ex, ez = px - (a.X + dx * t), pz - (a.Y + dz * t)
	return math.sqrt(ex * ex + ez * ez)
end

function WorldPlan.RiverDistance(x: number, z: number): number
	-- Only the south-east quadrant contains the river.
	if x < 600 or z < 500 or x > BORDER then
		return math.huge
	end
	local wobble = math.noise(x * 0.006, z * 0.006, 41.7) * 34
	local best = math.huge
	for index = 1, #RIVER - 1 do
		best =
			math.min(best, segmentDistance(x + wobble, z - wobble, RIVER[index], RIVER[index + 1]))
	end
	-- Distances from the lake are measured from its middle, like a very wide river.
	local lx, lz = x - LAKE.X + wobble, z - LAKE.Y - wobble
	return math.min(best, math.max(0, math.sqrt(lx * lx + lz * lz) - LAKE_RADIUS + 40))
end

-- Where the high ground round a lair is cut through, one way out towards every
-- city: 0 in the middle of a gap, 1 where the walls stand at full height.
local function lairWall(lair: Lair, x: number, z: number): number
	local wall = 1
	local fromX, fromZ = x - lair.center.X, z - lair.center.Z
	local cities = if lair == RIFT
		then DEEP_CITIES
		elseif lair == GREAT_CRATER then MOON_CITIES
		else CITY_DEFINITIONS
	for _, city in cities do
		local cx, cz = city.x - lair.center.X, city.z - lair.center.Z
		local reach = math.sqrt(cx * cx + cz * cz)
		local ux, uz = cx / reach, cz / reach
		if fromX * ux + fromZ * uz > 0 then
			wall = math.min(
				wall,
				smoothstep(lair.gapInner, lair.gapOuter, math.abs(fromX * uz - fromZ * ux))
			)
		end
	end
	return wall
end
WorldPlan.LairWall = lairWall

-- How far out from the middle of a lair a place is. The quarry is square with
-- rounded corners, because people cut it.
function WorldPlan.LairReach(lair: Lair, x: number, z: number): number
	local dx, dz = x - lair.center.X, z - lair.center.Z
	if lair ~= QUARRY then
		return math.sqrt(dx * dx + dz * dz)
	end
	local a, b = dx * 0.927 - dz * 0.375, dx * 0.375 + dz * 0.927
	return (a * a * a * a + b * b * b * b) ^ 0.25
end

-- The same axes the other way round: a place in the quarry, seen from its middle.
function WorldPlan.QuarryPoint(a: number, b: number): Vector3
	return QUARRY.center + Vector3.new(a * 0.927 + b * 0.375, 0, b * 0.927 - a * 0.375)
end

function WorldPlan.LairAt(position: Vector3): Lair?
	for _, lair in WorldPlan.Lairs do
		local dx, dz = position.X - lair.center.X, position.Z - lair.center.Z
		if dx * dx + dz * dz < lair.outerRadius * lair.outerRadius then
			return lair
		end
	end
	return nil
end

-- The ways out of a lair: one gap in its walls towards each city of its map, in play or not.
-- `gap` is just outside it, `town` the town nearest to that and `onward` how far it is from
-- the one to the edge of the other. A kaiju that has not evolved has nothing to do anywhere
-- but in a town.
export type WayOut = { gap: Vector3, town: CityPlan, onward: number }
local PAST_LAIR = 40
local waysOut: { [string]: { WayOut } } = {}
function WorldPlan.WaysOut(lair: Lair): { WayOut }
	local known = waysOut[lair.id]
	if known then
		return known
	end
	local plan = WorldPlan.Get()
	local middle = Vector3.new(lair.center.X, 0, lair.center.Z)
	local ways = {} :: { WayOut }
	for _, city in WorldPlan.CitiesOf(lair.region) do
		local offset = Vector3.new(city.center.X, 0, city.center.Z) - middle
		local gap = middle + offset.Unit * (lair.outerRadius + PAST_LAIR)
		local best: CityPlan? = nil
		local onward = math.huge
		for _, town in plan.towns do
			local away = (Vector3.new(town.center.X, 0, town.center.Z) - gap).Magnitude
				- town.radius
			if away < onward then
				best, onward = town, away
			end
		end
		if best then
			table.insert(ways, { gap = gap, town = best, onward = math.max(0, onward) })
		end
	end
	waysOut[lair.id] = ways
	return ways
end

-- The way out that leads to a town soonest, for a kaiju standing at `from` and looking along
-- `look`. From the middle they are all as near, and the one ahead has the edge.
function WorldPlan.QuickestWayOut(lair: Lair, from: Vector3, look: Vector3?): WayOut?
	local best: WayOut? = nil
	local least = math.huge
	for _, way in WorldPlan.WaysOut(lair) do
		local offset = (way.gap - from) * Vector3.new(1, 0, 1)
		local facing = if look and offset.Magnitude > 1 then look:Dot(offset.Unit) else 0
		local cost = offset.Magnitude * (1.5 - facing * 0.5) + way.onward
		if cost < least then
			best, least = way, cost
		end
	end
	return best
end

-- Where a player's kaiju wakes: on the floor of the lair, but well on the way to that town
-- and the outpost before it, with room in front of them for the camera (WakeShot).
local NEW_START_SHORT = 90
function WorldPlan.PlayerKaijuSpawn(lairId: string): (Vector3, Vector3)
	local lair: Lair = (WorldPlan.Lairs :: any)[lairId] or STORM_PEAK
	local way = WorldPlan.QuickestWayOut(lair, lair.center)
	if not way then
		return lair.center, Vector3.zAxis
	end
	local ahead = ((way.gap - lair.center) * Vector3.new(1, 0, 1)).Unit
	return lair.center + ahead * math.max(0, lair.floorRadius - NEW_START_SHORT), ahead
end

-- Positive inland, negative out to sea.
local function islandCoast(x: number, z: number): number
	local r = math.sqrt(x * x + z * z)
	local ux, uz = 1, 0
	if r > 1 then
		ux, uz = x / r, z / r
	end
	local radius = 3811
		+ math.noise(ux * 1.7, uz * 1.7, 5.3) * 480
		+ math.noise(ux * 6, uz * 6, 9.1) * 160
	-- The sea bites in beside Azure Harbour so its downtown has a waterfront.
	local bay = math.max(0, ux * 0.9755 - uz * 0.22)
	radius -= smoothstep(0.9, 0.99, bay) * BAY_DEPTH
	return radius - r + math.noise(x * 0.012, z * 0.012, 3.1) * 26
end

-- The Deep lies in a basin: this is how far a place is from the cliffs around it.
local function basinEdge(x: number, z: number): number
	local dx = x - DEEP.originX
	local r = math.sqrt(dx * dx + z * z)
	local ux, uz = 1, 0
	if r > 1 then
		ux, uz = dx / r, z / r
	end
	return 2790
		+ math.noise(ux * 1.6, uz * 1.6, 91.3) * 190
		+ math.noise(ux * 6, uz * 6, 17.9) * 70
		- r
		+ math.noise(x * 0.014, z * 0.014, 5.7) * 24
end

-- Positive inside the map, negative past the edge of it: out to sea from the island,
-- and up the cliffs in The Deep.
function WorldPlan.CoastDistance(x: number, z: number): number
	if x > BORDER then
		return basinEdge(x, z)
	elseif x < -BORDER then
		-- Nothing but the invisible wall: from there the ground drops out of sight.
		local dx = x - MOON.originX
		return 2280 - math.sqrt(dx * dx + z * z)
	end
	return islandCoast(x, z)
end

local function levelSettlements(
	x: number,
	z: number,
	land: number,
	cities: { CityDefinition },
	towns: { CityDefinition }
): number
	for _, city in cities do
		local dx, dz = x - city.x, z - city.z
		local distance = math.sqrt(dx * dx + dz * dz)
		local flat = if city.region == "island" then 1.12 else 1.5
		-- Longer on the moon, where the ground slopes on both sides of the city.
		local clear = if city.region == "deep"
			then 1.95
			elseif city.region == "moon" then 2.6
			else 1.6
		if distance < city.radius * clear then
			local blend = smoothstep(city.radius * flat, city.radius * clear, distance)
			land = city.y + (land - city.y) * blend
		end
		-- At the height of its city, so that one runs on into the other.
		local base = AIRBASES[city.cityId]
		local bx, bz = x - base.center.X, z - base.center.Z
		local squared = bx * bx + bz * bz
		if squared < base.clear * base.clear then
			local blend = smoothstep(base.flat, base.clear, math.sqrt(squared))
			land = city.y + (land - city.y) * blend
		end
	end
	for _, town in towns do
		local dx, dz = x - town.x, z - town.z
		local distance = math.sqrt(dx * dx + dz * dz)
		if distance < town.radius * 1.9 then
			local blend = smoothstep(town.radius * 1.1, town.radius * 1.9, distance)
			land = town.y + (land - town.y) * blend
		end
	end
	return land
end

local function levelWilds(x: number, z: number, land: number): number
	for _, place in WorldPlan.WildPlaces do
		local dx, dz = x - place.center.X, z - place.center.Z
		local squared = dx * dx + dz * dz
		if squared < place.clear * place.clear then
			local blend = smoothstep(place.flat, place.clear, math.sqrt(squared))
			land = place.center.Y + (land - place.center.Y) * blend
		end
	end
	for _, nest in NESTS do
		local dx, dz = x - nest.center.X, z - nest.center.Z
		local squared = dx * dx + dz * dz
		if squared < nest.clear * nest.clear then
			local blend = smoothstep(nest.flat, nest.clear, math.sqrt(squared))
			land = nest.center.Y + (land - nest.center.Y) * blend
		end
	end
	return land
end

local OUTPOST_REACH = WorldPlan.OutpostYard.Magnitude + OUTPOST_BANK
-- By map, as this is asked for every square of every one of them.
local YARDS: { [string]: { Outpost } } = { island = {}, deep = {}, moon = {} }
for _, outpost in WorldPlan.Outposts do
	table.insert(YARDS[outpost.region], outpost)
end
local function fillYards(regionId: string, x: number, z: number, land: number): number
	for _, outpost in YARDS[regionId] do
		local dx, dz = x - outpost.center.X, z - outpost.center.Z
		if dx * dx + dz * dz < OUTPOST_REACH * OUTPOST_REACH then
			local blend = smoothstep(0, OUTPOST_BANK, yardDistance(outpost, x, z))
			land = math.max(land, outpost.center.Y + (land - outpost.center.Y) * blend)
		end
	end
	return land
end

-- The sea floor. Reefs, pinnacles and the walls all round are in the land already; the
-- floor of the rift is made level here.
local function seaFloor(x: number, z: number): number
	local reach = WorldPlan.LairReach(RIFT, x, z)
	local land = math.max(Land.Height("deep", x, z), 12)
	if reach < RIFT.rimRadius then
		local floor = RIFT.center.Y
			+ fbm(x * 0.02, z * 0.02, 17.7, 2) * 6 * smoothstep(60, 130, reach)
		land = floor + (land - floor) * smoothstep(215, 330, reach)
	end
	land = levelWilds(x, z, levelSettlements(x, z, land, DEEP_CITIES, DEEP_TOWNS))
	return fillYards("deep", x, z, land)
end

local function moonGround(x: number, z: number): number
	local land = moonCurve(x, z) + Land.Height("moon", x, z)
	land = levelWilds(x, z, levelSettlements(x, z, land, MOON_CITIES, MOON_TOWNS))
	return fillYards("moon", x, z, land)
end

function WorldPlan.BaseHeight(x: number, z: number): number
	if x > BORDER then
		return seaFloor(x, z)
	elseif x < -BORDER then
		return moonGround(x, z)
	end
	local coast = islandCoast(x, z)
	local peak = WorldPlan.LairReach(STORM_PEAK, x, z)
	local quarry = WorldPlan.LairReach(QUARRY, x, z)

	local land = Land.Height("island", x, z)

	-- Only the river and the sea may reach the water.
	land = math.max(land, 10 + fbm(x * 0.01, z * 0.01, 4.4, 2) * 4)

	-- The floor of the crater Brontide wakes in: a low shelf in the middle, and rough
	-- ground around it.
	if peak < STORM_PEAK.rimRadius then
		local floor = PEAK_FLOOR_HEIGHT
			+ 9 * (1 - smoothstep(60, 105, peak))
			+ fbm(x * 0.02, z * 0.02, 7.7, 2) * 5 * smoothstep(100, 160, peak)
		land = floor + (land - floor) * smoothstep(245, 325, peak)
	end

	-- The quarry Tecton breaks out of: benches cut into a hill, a ramp out each way.
	if quarry < QUARRY.outerRadius + 60 then
		local floor = QUARRY.center.Y
		local calm = smoothstep(QUARRY.floorRadius, QUARRY.outerRadius + 60, quarry)
		land = floor + (math.min(land, floor + 60) - floor) * calm
		local cut = (quarry + math.noise(x * 0.02, z * 0.02, 51.7) * 10 - QUARRY.floorRadius)
			/ QUARRY_BENCH_WIDTH
		if cut > 0 then
			local bench = math.min(math.floor(cut), 3)
			local face = if bench == 3 then 0 else smoothstep(0, 0.22, cut - bench)
			local high = (bench + face) * QUARRY_BENCH_HEIGHT
			-- Outside, the hill falls away again.
			high *= 1 - smoothstep(QUARRY.rimRadius + 10, QUARRY.outerRadius + 50, quarry)
			land += high * lairWall(QUARRY, x, z)
		end
	end

	-- River valley.
	local river = WorldPlan.RiverDistance(x, z)
	if river < 190 then
		local bank = smoothstep(WorldPlan.RiverHalfWidth - 14, 190, river)
		land = -11 + (land + 11) * bank
	end

	land = levelWilds(x, z, levelSettlements(x, z, land, CITY_DEFINITIONS, TOWN_DEFINITIONS))
	land = fillYards("island", x, z, land)

	-- Beaches, then the sea bed.
	if coast < 90 then
		local shore = smoothstep(-70, 90, coast)
		land = -26 + (land + 26) * shore
	end
	return land
end

-- How far offshore a point may be and still be part of the island: the sea bed is
-- built past here, and the wall that stops everybody stands on it.
WorldPlan.SeaEdge = 130

-- The point on the line out from the middle of a region that is `offshore` studs from
-- its beach.
function WorldPlan.CoastPoint(angle: number, offshore: number, region: Region?): Vector3
	local x, z = math.cos(angle), math.sin(angle)
	local where = region or ISLAND
	local near, far = 0, where.halfExtent
	for _ = 1, 24 do
		local middle = (near + far) / 2
		if WorldPlan.CoastDistance(where.originX + x * middle, z * middle) > -offshore then
			near = middle
		else
			far = middle
		end
	end
	return Vector3.new(where.originX + x * near, 0, z * near)
end

-- For what is moved by hand and so passes through walls: the same place, or the
-- nearest one that is still inside the sea wall.
function WorldPlan.KeepInside(position: Vector3): Vector3
	local offshore = WorldPlan.SeaEdge - 20
	if WorldPlan.CoastDistance(position.X, position.Z) >= -offshore then
		return position
	end
	local region = WorldPlan.RegionAt(position.X)
	local angle = math.atan2(position.Z, position.X - region.originX)
	local edge = WorldPlan.CoastPoint(angle, offshore, region)
	return Vector3.new(edge.X, position.Y, edge.Z)
end

local function bilinear(quad: { Vector2 }, u: number, v: number): Vector2
	return quad[1]:Lerp(quad[2], u):Lerp(quad[4]:Lerp(quad[3], u), v)
end

local function to3(point: Vector2, y: number): Vector3
	return Vector3.new(point.X, y, point.Y)
end

type KindRule = { kind: string, weight: number }

local KINDS: { [string]: { [string]: { KindRule } } } = {
	Downtown = {
		High = {
			{ kind = "GlassTower", weight = 5 },
			{ kind = "DecoTower", weight = 3 },
			{ kind = "OfficeSlab", weight = 3 },
		},
		Mid = {
			{ kind = "Apartment", weight = 4 },
			{ kind = "OfficeSlab", weight = 3 },
			{ kind = "GlassTower", weight = 1 },
		},
		Low = {
			{ kind = "Shop", weight = 3 },
			{ kind = "Apartment", weight = 2 },
			{ kind = "House", weight = 2 },
		},
	},
	Harbour = {
		High = {
			{ kind = "Hotel", weight = 4 },
			{ kind = "GlassTower", weight = 2 },
			{ kind = "Apartment", weight = 1 },
		},
		Mid = {
			{ kind = "Hotel", weight = 2 },
			{ kind = "Apartment", weight = 4 },
			{ kind = "Shop", weight = 2 },
		},
		Low = {
			{ kind = "House", weight = 4 },
			{ kind = "Shop", weight = 2 },
			{ kind = "Warehouse", weight = 1 },
		},
	},
	Industrial = {
		High = {
			{ kind = "Plant", weight = 4 },
			{ kind = "OfficeSlab", weight = 2 },
			{ kind = "CoolingTower", weight = 2 },
		},
		Mid = {
			{ kind = "Warehouse", weight = 3 },
			{ kind = "Plant", weight = 3 },
			{ kind = "Silo", weight = 2 },
			{ kind = "Apartment", weight = 2 },
		},
		Low = {
			{ kind = "Warehouse", weight = 3 },
			{ kind = "House", weight = 2 },
			{ kind = "Shop", weight = 1 },
		},
	},
	Fortress = {
		High = {
			{ kind = "BrutalTower", weight = 5 },
			{ kind = "Bunker", weight = 2 },
			{ kind = "Radar", weight = 1 },
		},
		Mid = {
			{ kind = "Bunker", weight = 3 },
			{ kind = "BrutalTower", weight = 2 },
			{ kind = "Apartment", weight = 3 },
		},
		Low = {
			{ kind = "Bunker", weight = 2 },
			{ kind = "House", weight = 3 },
			{ kind = "Warehouse", weight = 1 },
		},
	},
	-- White towers and portholes.
	Reef = {
		High = {
			{ kind = "Lab", weight = 4 },
			{ kind = "Hotel", weight = 3 },
			{ kind = "GlassTower", weight = 2 },
		},
		Mid = {
			{ kind = "Lab", weight = 2 },
			{ kind = "Hotel", weight = 3 },
			{ kind = "Habitat", weight = 3 },
			{ kind = "Shop", weight = 1 },
		},
		Low = {
			{ kind = "Habitat", weight = 6 },
			{ kind = "Shop", weight = 1 },
		},
	},
	Foundry = {
		High = {
			{ kind = "Plant", weight = 4 },
			{ kind = "Lab", weight = 2 },
			{ kind = "OfficeSlab", weight = 2 },
			{ kind = "Radar", weight = 1 },
		},
		Mid = {
			{ kind = "Plant", weight = 3 },
			{ kind = "Silo", weight = 2 },
			{ kind = "Warehouse", weight = 2 },
			{ kind = "Habitat", weight = 2 },
		},
		Low = {
			{ kind = "Habitat", weight = 4 },
			{ kind = "Warehouse", weight = 2 },
			{ kind = "Bunker", weight = 1 },
		},
	},
	Outpost = {
		High = { { kind = "Habitat", weight = 3 }, { kind = "Silo", weight = 1 } },
		Mid = { { kind = "Habitat", weight = 5 }, { kind = "Silo", weight = 1 } },
		Low = { { kind = "Habitat", weight = 6 }, { kind = "Radar", weight = 1 } },
	},
	-- On the moon everything is printed out of the ground, or was flown in and stood up.
	MoonGarden = {
		High = { { kind = "Spire", weight = 5 }, { kind = "Greenhouse", weight = 1 } },
		Mid = {
			{ kind = "Spire", weight = 2 },
			{ kind = "Greenhouse", weight = 4 },
			{ kind = "MoonHome", weight = 2 },
		},
		Low = {
			{ kind = "MoonHome", weight = 4 },
			{ kind = "Greenhouse", weight = 3 },
			{ kind = "Spire", weight = 1 },
		},
	},
	MoonPort = {
		High = { { kind = "Rocket", weight = 4 }, { kind = "Spire", weight = 3 } },
		Mid = {
			{ kind = "Rocket", weight = 2 },
			{ kind = "FuelTanks", weight = 3 },
			{ kind = "MoonShed", weight = 3 },
			{ kind = "Spire", weight = 1 },
		},
		Low = {
			{ kind = "MoonHome", weight = 3 },
			{ kind = "MoonShed", weight = 3 },
			{ kind = "FuelTanks", weight = 1 },
			{ kind = "Spire", weight = 1 },
		},
	},
	MoonMine = {
		High = { { kind = "Spire", weight = 3 }, { kind = "FuelTanks", weight = 2 } },
		Mid = {
			{ kind = "MoonShed", weight = 4 },
			{ kind = "FuelTanks", weight = 2 },
			{ kind = "Spire", weight = 2 },
		},
		Low = {
			{ kind = "MoonShed", weight = 3 },
			{ kind = "MoonHome", weight = 4 },
			{ kind = "Spire", weight = 1 },
		},
	},
	MoonStation = {
		High = { { kind = "Spire", weight = 6 } },
		Mid = {
			{ kind = "Spire", weight = 3 },
			{ kind = "MoonHome", weight = 3 },
			{ kind = "MoonShed", weight = 1 },
		},
		Low = {
			{ kind = "MoonHome", weight = 5 },
			{ kind = "Greenhouse", weight = 1 },
			{ kind = "Spire", weight = 1 },
		},
	},
	MoonCamp = {
		High = { { kind = "MoonHome", weight = 3 }, { kind = "FuelTanks", weight = 2 } },
		Mid = { { kind = "MoonHome", weight = 4 }, { kind = "MoonShed", weight = 2 } },
		Low = { { kind = "MoonHome", weight = 5 }, { kind = "Greenhouse", weight = 1 } },
	},
	Town = {
		High = { { kind = "Shop", weight = 4 }, { kind = "House", weight = 2 } },
		Mid = { { kind = "House", weight = 4 }, { kind = "Shop", weight = 2 } },
		Low = { { kind = "House", weight = 6 }, { kind = "Barn", weight = 1 } },
	},
}

-- What one building near the middle of each city on the moon is instead, and how high, so
-- that the four look different from outside. MoonGrounds says what they are made of.
local LANDMARK_BY_STYLE: { [string]: { kind: string, height: number } } = {
	MoonGarden = { kind = "SkyGarden", height = 178 },
	MoonMine = { kind = "HeadFrame", height = 150 },
	MoonPort = { kind = "Starship", height = 176 },
	MoonStation = { kind = "GreatDish", height = 186 },
}
-- How far out it may stand, as a share of the radius.
local LANDMARK_REACH = 0.5

-- The lowest and the highest of each kind that only the moon has. In a city they differ more
-- than in a camp, or its skyline would be a straight line. What a kaiju can walk over stays
-- low enough for that.
type Heights = { camp: { number }, city: { number } }
local MOON_HEIGHTS: { [string]: Heights } = {
	MoonHome = { camp = { 18, 26 }, city = { 16, 32 } },
	Greenhouse = { camp = { 16, 21 }, city = { 15, 25 } },
	MoonShed = { camp = { 21, 28 }, city = { 19, 33 } },
	FuelTanks = { camp = { 21, 28 }, city = { 19, 33 } },
	Rocket = { camp = { 54, 74 }, city = { 46, 92 } },
}
-- And what a tower among the low houses on the outside is worked out from.
local LONE_SPIRE = 84

local MATERIAL_BY_KIND: { [string]: string } = {
	GlassTower = "Glass",
	Hotel = "Concrete",
	OfficeSlab = "Concrete",
	DecoTower = "Concrete",
	Apartment = "Brick",
	Shop = "Brick",
	House = "Wood",
	Barn = "Wood",
	Warehouse = "Metal",
	Plant = "Metal",
	Silo = "Metal",
	Radar = "Metal",
	CoolingTower = "Concrete",
	Bunker = "Concrete",
	BrutalTower = "Concrete",
	Habitat = "Metal",
	Lab = "Glass",
	MoonHome = "Concrete",
	Greenhouse = "Glass",
	Spire = "Metal",
	Rocket = "Metal",
	FuelTanks = "Metal",
	MoonShed = "Concrete",
	Works = "Metal",
	MoonWorks = "Metal",
	PowerStation = "Metal",
	SkyGarden = "Concrete",
	HeadFrame = "Metal",
	Starship = "Metal",
	GreatDish = "Metal",
}

local function pickKind(rules: { KindRule }, random: Dice): string
	local total = 0
	for _, rule in rules do
		total += rule.weight
	end
	local roll = random:NextNumber() * total
	for _, rule in rules do
		roll -= rule.weight
		if roll <= 0 then
			return rule.kind
		end
	end
	return rules[1].kind
end

local function heightFor(
	kind: string,
	tier: string,
	centrality: number,
	scale: number,
	random: Dice,
	isTown: boolean
): number
	local moon = MOON_HEIGHTS[kind]
	if moon then
		local range = if isTown then moon.camp else moon.city
		return random:NextNumber(range[1], range[2])
	elseif kind == "House" then
		return random:NextNumber(15, 22)
	elseif kind == "Barn" then
		return random:NextNumber(20, 26)
	elseif kind == "Habitat" then
		return random:NextNumber(18, 27)
	elseif kind == "Shop" then
		return random:NextNumber(17, 30)
	elseif kind == "Warehouse" then
		return random:NextNumber(22, 34)
	elseif kind == "Silo" then
		return random:NextNumber(36, 56)
	elseif kind == "CoolingTower" then
		return random:NextNumber(84, 112)
	elseif kind == "Radar" then
		return random:NextNumber(48, 64)
	elseif kind == "Bunker" then
		return random:NextNumber(22, 40)
	elseif kind == "Plant" then
		return random:NextNumber(38, 66)
	end
	local base
	if tier == "High" then
		local t = math.clamp((centrality - 0.5) / 0.5, 0, 1)
		base = 96 + 150 * t ^ 1.25
	elseif tier == "Mid" then
		base = 44 + 60 * math.clamp((centrality - 0.22) / 0.28, 0, 1)
	else
		base = if kind == "Spire" then LONE_SPIRE else 30
	end
	return math.max(26, base * scale * random:NextNumber(0.72, 1.25))
end

function WorldPlan.HealthFor(size: Vector3): number
	local height = size.Y
	if height <= 24 then
		return 3
	elseif height <= 40 then
		return 6
	elseif height <= 80 then
		return 12
	elseif height <= 140 then
		return 20
	end
	return 30
end

-- The ground a power station takes up, and how tall it is.
WorldPlan.PowerStationSize = Vector3.new(84, 72, 66)
-- What stands ready where the commanders of a city start, seen from the middle of its hub: side
-- by side, and facing the way that whoever has just landed there does. `Paving` is only on the clients, over the
-- ground that the server knows.
WorldPlan.Row = table.freeze({
	Buggy = CFrame.new(-27, 0, 2),
	Helicopter = CFrame.new(0, 0, 0),
	Tank = CFrame.new(27, 0, 2),
	Paving = 0.7,
	-- The painted bays of the two on wheels and tracks.
	Bay = Vector2.new(20, 28),
})
-- What breaking a town's building is worth, against the same one in a city. One town is
-- a kaiju's first evolution, and two are most of the way to its next.
WorldPlan.TownEnergy = 2
-- How far out of the middle of its city one stands, as a share of the radius.
local POWER_REACH = 0.72
local POWER_HEALTH = 90
local HANGAR_HEALTH = 60
local AIR_TOWER_HEALTH = 14

-- Whether planes come from it.
function WorldPlan.IsHangar(buildingId: string): boolean
	return string.sub(buildingId, 1, 8) == "airbase_"
end

function WorldPlan.PowerStationId(cityId: string): string
	return `power_{cityId}`
end

local function energyFor(size: Vector3, isTown: boolean): number
	return math.clamp(math.round(size.X * size.Y * size.Z / 9000), 3, 34)
		* (if isTown then WorldPlan.TownEnergy else 1)
end

local plan: Plan? = nil

-- They belong to their city: they count as part of it, and fall when it falls.
local function placeAirbase(definition: CityDefinition, output: Plan)
	local base = AIRBASES[definition.cityId]
	local field = WorldPlan.Airfield
	local function add(id: string, kind: string, at: Vector3, size: Vector3, health: number)
		local building: BuildingPlan = {
			id = id,
			cityId = definition.cityId,
			style = definition.style,
			kind = kind,
			cframe = base.frame * CFrame.new(at + Vector3.new(0, 0.3, 0)),
			size = size,
			seed = definition.seed + 7,
			health = health,
			energy = math.clamp(math.round(size.X * size.Y * size.Z / 9000), 3, 34),
			material = "Metal",
			crushable = false,
			surface = "Box",
		}
		table.insert(output.buildings, building)
		output.buildingById[id] = building
	end
	if base.tower then
		add(base.hangar, "AirHangar", field.hangar, field.hangarSize, HANGAR_HEALTH)
		add(base.tower, "AirTower", field.tower, field.towerSize, AIR_TOWER_HEALTH)
	elseif base.region == DEEP.id then
		add(base.hangar, "SubPen", field.dock, field.penSize, HANGAR_HEALTH)
	else
		add(base.hangar, "LaunchBay", field.dock, field.baySize, HANGAR_HEALTH)
	end
end

local function placeOutpost(site: OutpostSite, output: Plan)
	local outpost = WorldPlan.Outposts[site.lair]
	for index, piece in site.pieces do
		local building: BuildingPlan = {
			id = outpost.buildings[index],
			cityId = outpost.id,
			style = site.style,
			kind = piece.kind,
			cframe = outpost.frame * CFrame.new(piece.x, 0.1, piece.z),
			size = piece.size,
			seed = site.seed + index,
			health = math.min(OUTPOST_HEALTH, WorldPlan.HealthFor(piece.size)),
			energy = WorldPlan.OutpostEnergy,
			material = MATERIAL_BY_KIND[piece.kind] or "Metal",
			crushable = piece.size.Y <= 34,
			surface = if piece.kind == "Silo" or piece.kind == "Rocket" then "Cylinder" else "Box",
		}
		table.insert(output.buildings, building)
		output.buildingById[building.id] = building
	end
end

local function generateSettlement(
	definition: CityDefinition,
	output: Plan,
	isTown: boolean
): CityPlan
	local random = newDice(WorldPlan.Seed + definition.seed)
	local center = Vector2.new(definition.x, definition.z)
	local rotation = math.rad(definition.rotation)
	local cosine, sine = math.cos(rotation), math.sin(rotation)
	local y = definition.y
	local countX = math.ceil(definition.radius * 1.3 / definition.pitchX)
	local countZ = math.ceil(definition.radius * 1.3 / definition.pitchZ)
	local noiseSeed = definition.seed * 0.37
	local layout = newDice(WorldPlan.Seed * 3 + definition.seed)

	local function toWorld(lx: number, lz: number): Vector2
		return center + Vector2.new(lx * cosine - lz * sine, lx * sine + lz * cosine)
	end
	local function toLocal(point: Vector2): Vector2
		local offset = point - center
		return Vector2.new(offset.X * cosine + offset.Y * sine, offset.Y * cosine - offset.X * sine)
	end

	-- Streets are dead straight and meet at right angles. Interest comes from
	-- blocks of different lengths, merged blocks, parks and a ragged outline.
	local function streetLines(count: number, pitch: number, first: number): { [number]: number }
		local lines = { [0] = first }
		for index = 1, count + 1 do
			lines[index] = lines[index - 1]
				+ pitch * (1 + layout:NextInteger(-1, 1) * definition.variety)
		end
		for index = -1, -count, -1 do
			lines[index] = lines[index + 1]
				- pitch * (1 + layout:NextInteger(-1, 1) * definition.variety)
		end
		return lines
	end
	local lineX = streetLines(countX, definition.pitchX, -definition.pitchX / 2)
	-- A town grows along the highway, so its middle line is the highway itself.
	local lineZ =
		streetLines(countZ, definition.pitchZ, if isTown then 0 else -definition.pitchZ / 2)

	local function key(i: number, j: number): number
		return (i + 64) * 256 + (j + 64)
	end
	local function widthX(i: number): number
		if isTown then
			return TOWN_HALF_WIDTH
		end
		return if i % 3 == 0 then AVENUE_HALF_WIDTH else STREET_HALF_WIDTH
	end
	local function widthZ(j: number): number
		if isTown then
			return if j == 0 then HIGHWAY_HALF_WIDTH else TOWN_HALF_WIDTH
		end
		return if j % 3 == 0 then AVENUE_HALF_WIDTH else STREET_HALF_WIDTH
	end

	local cityId = definition.cityId
	local included = {} :: { [number]: boolean }
	type Block = {
		i: number,
		j: number,
		quad: { Vector2 },
		center: Vector2,
		size: Vector2,
		centrality: number,
	}
	local blocks = {} :: { Block }

	local highwayPoints = {} :: { Vector2 }
	for _, highway in output.highways do
		for _, point in highway.points do
			local position = toLocal(Vector2.new(point.position.X, point.position.Z))
			if position.Magnitude < definition.radius * 2 then
				table.insert(highwayPoints, position)
			end
		end
	end

	local function makeBlock(i: number, j: number, lastI: number): Block?
		local x0, x1 = lineX[i] + widthX(i), lineX[lastI + 1] - widthX(lastI + 1)
		local z0, z1 = lineZ[j] + widthZ(j), lineZ[j + 1] - widthZ(j + 1)
		local middle = toWorld((x0 + x1) / 2, (z0 + z1) / 2)
		local offset = middle - center
		return {
			i = i,
			j = j,
			quad = { toWorld(x0, z0), toWorld(x1, z0), toWorld(x1, z1), toWorld(x0, z1) },
			center = middle,
			size = Vector2.new(x1 - x0, z1 - z0),
			centrality = math.clamp(1 - offset.Magnitude / definition.radius, 0, 1),
		}
	end

	local function isBuildable(block: Block): boolean
		local offset = block.center - center
		local angle = math.atan2(offset.Y, offset.X)
		local edge = definition.radius
			* (
				0.94
				+ math.noise(math.cos(angle) * 1.6, math.sin(angle) * 1.6, noiseSeed + 3) * 0.3
				+ math.noise(block.i * 0.71, block.j * 0.83, noiseSeed + 7) * 0.42
			)
		if offset.Magnitude > edge then
			return false
		end
		for _, corner in block.quad do
			if
				WorldPlan.CoastDistance(corner.X, corner.Y) < 72
				or WorldPlan.RiverDistance(corner.X, corner.Y) < 120
			then
				return false
			end
		end
		local middle = toLocal(block.center)
		for _, point in highwayPoints do
			local dx = math.max(math.abs(point.X - middle.X) - block.size.X / 2, 0)
			local dz = math.max(math.abs(point.Y - middle.Y) - block.size.Y / 2, 0)
			if dx * dx + dz * dz < (HIGHWAY_HALF_WIDTH - 1) ^ 2 then
				return false
			end
		end
		return true
	end

	for i = -countX, countX do
		for j = -countZ, countZ do
			local block = makeBlock(i, j, i)
			if block and isBuildable(block) then
				included[key(i, j)] = true
			end
		end
	end
	-- Merging removes the side street between two neighbours, never an avenue.
	local merged = {} :: { [number]: boolean }
	for j = -countZ, countZ do
		local i = -countX
		while i <= countX do
			if included[key(i, j)] then
				local last = i
				if
					included[key(i + 1, j)]
					and (i + 1) % 3 ~= 0
					and not (i == 0 and j == 0)
					and not (i == -1 and j == 0)
					and layout:NextNumber() < definition.mergeChance
				then
					last = i + 1
					merged[key(i + 1, j)] = true
				end
				local block = makeBlock(i, j, last)
				if block then
					table.insert(blocks, block)
				end
				i = last + 1
			else
				i += 1
			end
		end
	end

	-- Streets exist wherever they border at least one block.
	local alongX, alongZ = {} :: { [number]: boolean }, {} :: { [number]: boolean }
	for i = -countX, countX + 1 do
		for j = -countZ, countZ + 1 do
			local id = key(i, j)
			if i <= countX and (included[id] or included[key(i, j - 1)]) then
				alongX[id] = true
			end
			if j <= countZ and (included[id] or included[key(i - 1, j)]) and not merged[id] then
				alongZ[id] = true
			end
		end
	end
	local junctionByKey = {} :: { [number]: JunctionPlan }
	local yawFrame = CFrame.Angles(0, -rotation, 0)
	for i = -countX, countX + 1 do
		for j = -countZ, countZ + 1 do
			local id = key(i, j)
			local east, west = alongX[id] == true, alongX[key(i - 1, j)] == true
			local south, north = alongZ[id] == true, alongZ[key(i, j - 1)] == true
			if east or west or south or north then
				local junction: JunctionPlan = {
					cityId = cityId,
					key = id,
					frame = CFrame.new(to3(toWorld(lineX[i], lineZ[j]), y)) * yawFrame,
					halfX = widthX(i),
					halfZ = widthZ(j),
					east = east,
					west = west,
					south = south,
					north = north,
					gun = false,
				}
				junctionByKey[id] = junction
				table.insert(output.junctions, junction)
			end
		end
	end
	local function isCrossing(junction: JunctionPlan): boolean
		local arms = 0
		for _, arm in { junction.east, junction.west, junction.south, junction.north } do
			arms += if arm then 1 else 0
		end
		return arms >= 3
	end
	for i = -countX, countX + 1 do
		for j = -countZ, countZ + 1 do
			local id = key(i, j)
			if alongX[id] then
				local from, to = junctionByKey[id], junctionByKey[key(i + 1, j)]
				table.insert(output.streets, {
					cityId = cityId,
					from = from.frame.Position,
					to = to.frame.Position,
					halfWidth = widthZ(j),
					avenue = widthZ(j) >= HIGHWAY_HALF_WIDTH,
					fromKey = id,
					toKey = key(i + 1, j),
					fromInset = from.halfX,
					toInset = to.halfX,
					fromCrossing = isCrossing(from),
					toCrossing = isCrossing(to),
					leftOpen = not included[key(i, j - 1)],
					rightOpen = not included[id],
				})
			end
			if alongZ[id] then
				local from, to = junctionByKey[id], junctionByKey[key(i, j + 1)]
				table.insert(output.streets, {
					cityId = cityId,
					from = from.frame.Position,
					to = to.frame.Position,
					halfWidth = widthX(i),
					avenue = widthX(i) >= HIGHWAY_HALF_WIDTH,
					fromKey = id,
					toKey = key(i, j + 1),
					fromInset = from.halfZ,
					toInset = to.halfZ,
					fromCrossing = isCrossing(from),
					toCrossing = isCrossing(to),
					leftOpen = not included[id],
					rightOpen = not included[key(i - 1, j)],
				})
			end
		end
	end

	table.sort(blocks, function(a, b)
		if a.centrality ~= b.centrality then
			return a.centrality > b.centrality
		end
		return a.i * 256 + a.j < b.i * 256 + b.j
	end)

	-- Reserve a core plaza, a defender hub and a factory yard.
	local reserved = {} :: { [number]: string }
	local function nearestBlock(target: Vector2): number
		local best, bestDistance = 1, math.huge
		for index, block in blocks do
			local distance = (block.center - target).Magnitude
			if not reserved[index] and distance < bestDistance then
				best, bestDistance = index, distance
			end
		end
		return best
	end
	local coreIndex, hubIndex, factoryIndex, powerIndex = 0, 0, 0, 0
	if not isTown then
		coreIndex = 1
		reserved[1] = "Core"
		-- Hubs sit on the far side of the city from the crater.
		local fromMiddle = center - Vector2.new(WorldPlan.RegionAt(center.X).originX, 0)
		local outward = if fromMiddle.Magnitude > 1 then fromMiddle.Unit else Vector2.xAxis
		if definition.style == "Harbour" then
			outward = Vector2.new(-0.35, -0.94)
		end
		hubIndex = nearestBlock(center + outward * definition.radius * 0.36)
		reserved[hubIndex] = "Yard"
		local side = Vector2.new(-outward.Y, outward.X)
		factoryIndex = nearestBlock(center + (side * 0.8 + outward * 0.2) * definition.radius * 0.5)
		reserved[factoryIndex] = "Factory"
		if definition.style == "Downtown" then
			-- One downtown block belongs to the tier-by-tier destructible hero tower.
			local hero = nearestBlock(center - outward * definition.radius * 0.3)
			reserved[hero] = "Hero"
			output.heroTower = CFrame.new(to3(blocks[hero].center, y + 0.6))
		end
		-- The power station is on the side the kaiju comes from, well away from both
		-- the core and the hub, on a block with room to spare round it.
		local size = WorldPlan.PowerStationSize
		local site = center
			- (if fromMiddle.Magnitude > 1 then fromMiddle.Unit else Vector2.xAxis)
				* definition.radius
				* POWER_REACH
		local bestCost = math.huge
		for index, block in blocks do
			local long = math.max(block.size.X, block.size.Y)
			local short = math.min(block.size.X, block.size.Y)
			local cramped = math.max(0, size.X + 14 - long) + math.max(0, size.Z + 14 - short)
			local cost = (block.center - site).Magnitude + cramped * 30
			if not reserved[index] and cost < bestCost then
				powerIndex, bestCost = index, cost
			end
		end
		reserved[powerIndex] = "Power"
	end

	local domed = not isTown and definition.region ~= ISLAND.id
	-- Whether any corner of it would come through the glass.
	local function pokesOut(position: Vector2, yaw: number, size: Vector3): boolean
		local across = Vector2.new(math.cos(yaw), -math.sin(yaw)) * size.X / 2
		local along = Vector2.new(math.sin(yaw), math.cos(yaw)) * size.Z / 2
		for _, corner in
			{ across + along, across - along, along - across, -across - along } :: { Vector2 }
		do
			local out = (position + corner - center).Magnitude / (WorldPlan.DomeRadius - 10)
			if out >= 1 or size.Y + 8 > WorldPlan.DomeHeight * math.sqrt(1 - out * out) then
				return true
			end
		end
		return false
	end

	local buildingNumber = 0
	-- What a block would have held is worked out and thrown away, so that everything
	-- after it in the city stays as it was.
	local muted = false
	local function addBuilding(
		kind: string,
		id: string?,
		position: Vector2,
		yaw: number,
		size: Vector3,
		health: number?
	)
		buildingNumber += 1
		local isHidden = muted or (domed and pokesOut(position, yaw, size))
		local building: BuildingPlan = {
			id = id or `{string.lower(cityId)}_{buildingNumber}`,
			cityId = cityId,
			style = definition.style,
			kind = kind,
			cframe = CFrame.new(position.X, y + 0.6, position.Y) * CFrame.Angles(0, yaw, 0),
			size = size,
			seed = random:NextInteger(1, 1_000_000),
			health = health or WorldPlan.HealthFor(size),
			energy = energyFor(size, isTown),
			material = MATERIAL_BY_KIND[kind] or "Concrete",
			crushable = health == nil and size.Y <= 34,
			surface = if kind == "CoolingTower"
					or kind == "Silo"
					or kind == "Lab"
					or kind == "Spire"
					or kind == "Rocket"
				then "Cylinder"
				else "Box",
		}
		if isHidden then
			return
		end
		table.insert(output.buildings, building)
		output.buildingById[building.id] = building
	end

	for index, block in blocks do
		local quad = block.quad
		local kind = "Built"
		local tier = if block.centrality > 0.5
			then "High"
			elseif block.centrality > 0.24 then "Mid"
			else "Low"
		local corners = {} :: { Vector3 }
		for corner = 1, 4 do
			corners[corner] = to3(quad[corner], y)
		end
		local alongU = quad[2] - quad[1] + quad[3] - quad[4]
		local yaw = math.atan2(-alongU.Y, alongU.X)
		muted = reserved[index] == "Power"

		if reserved[index] == "Core" then
			kind = "Core"
			addBuilding(
				`Core{definition.style}`,
				`core_{cityId}`,
				block.center,
				yaw,
				Vector3.new(62, 168, 62),
				170
			)
		elseif reserved[index] == "Hero" then
			kind = "Hero"
		elseif reserved[index] == "Yard" or reserved[index] == "Factory" then
			kind = "Yard"
			if reserved[index] == "Factory" then
				local back = bilinear(quad, 0.5, 0.76)
				addBuilding(
					if WorldPlan.IsMoon(back.X) then "MoonWorks" else "Works",
					`factory_{cityId}`,
					back,
					yaw,
					Vector3.new(math.min(74, (quad[2] - quad[1]).Magnitude * 0.7), 32, 34),
					18
				)
			end
		elseif random:NextNumber() < definition.parkChance and block.centrality < 0.9 then
			kind = "Park"
		else
			if tier == "Low" then
				kind = "Suburb"
			end
			local lengthU = math.min((quad[2] - quad[1]).Magnitude, (quad[3] - quad[4]).Magnitude)
			local lengthV = math.min((quad[4] - quad[1]).Magnitude, (quad[3] - quad[2]).Magnitude)
			local sidewalk = if definition.cutCorners then 9 else 7
			local lotU, lotV
			local single = tier == "High" and random:NextNumber() < 0.14
			if single then
				lotU, lotV = 1, 1
			elseif tier == "High" then
				lotU, lotV = math.max(2, math.round(lengthU / 42)), 2
			elseif tier == "Mid" then
				lotU, lotV = math.max(2, math.round(lengthU / 33)), 2
			else
				lotU, lotV = math.max(2, math.round(lengthU / 30)), 2
			end
			local marginU, marginV = sidewalk / lengthU, sidewalk / lengthV
			local spanU, spanV = (1 - marginU * 2) / lotU, (1 - marginV * 2) / lotV
			local rules = KINDS[definition.style][tier]
			for a = 1, lotU do
				for b = 1, lotV do
					if tier == "Low" and random:NextNumber() < 0.05 then
						continue
					end
					local buildingKind = pickKind(rules, random)
					local u = marginU + spanU * (a - 0.5)
					local v = marginV + spanV * (b - 0.5)
					local width = spanU * lengthU
					local depth = spanV * lengthV
					local gap = if tier == "Low"
						then random:NextNumber(5, 9)
						elseif tier == "Mid" then 0.6
						else 3
					if single then
						width = math.min(width, 88) - 8
						depth = math.min(depth, 78) - 8
					else
						width -= gap
						depth -= gap + (if tier == "Mid" then 6 else 2)
					end
					local height = heightFor(
						buildingKind,
						tier,
						block.centrality,
						definition.heightScale,
						random,
						isTown
					)
					if single then
						height *= 1.18
					end
					if
						buildingKind == "CoolingTower"
						or buildingKind == "Silo"
						or buildingKind == "Radar"
						or buildingKind == "Lab"
						or buildingKind == "Spire"
						or buildingKind == "Rocket"
					then
						local diameter = math.min(width, depth)
						width, depth = diameter, diameter
					elseif buildingKind == "House" then
						width = math.min(width, 27)
						depth = math.min(depth, 24)
					end
					-- Buildings step back or forward a little so street walls breathe.
					local jitter = if tier == "Low" then 3 else 1.2
					local position = bilinear(quad, u, v)
						+ Vector2.new(
							random:NextNumber(-jitter, jitter),
							random:NextNumber(-jitter, jitter)
						)
					local turn = if b == 1 then 0 else math.pi
					addBuilding(
						buildingKind,
						nil,
						position,
						yaw
							+ turn
							+ math.rad(
								random:NextNumber(-1, 1) * (if tier == "Low" then 5 else 0.6)
							),
						Vector3.new(math.max(12, width), height, math.max(12, depth))
					)
				end
			end
		end
		if muted then
			muted = false
			kind = "Power"
		end
		table.insert(output.blocks, {
			cityId = cityId,
			style = definition.style,
			kind = kind,
			corners = corners,
			center = to3(block.center, y),
			frame = CFrame.new(to3(block.center, y)) * yawFrame,
			size = block.size,
			cornerRadius = definition.cornerRadius,
			cutCorners = definition.cutCorners,
			seed = random:NextInteger(1, 1_000_000),
			centrality = block.centrality,
		})
	end

	-- The tallest house near the middle makes way for the landmark, on the same plot. It is
	-- done here so that nothing else in the city moves.
	local landmark = LANDMARK_BY_STYLE[definition.style]
	if landmark and not isTown then
		local best: BuildingPlan? = nil
		local bestScore = -math.huge
		for _, building in output.buildings do
			local at = building.cframe.Position
			local out = (Vector2.new(at.X, at.Z) - center).Magnitude
			local score = building.size.Y - out * 0.1
			if
				building.cityId == cityId
				and not building.crushable
				and building.surface == "Cylinder"
				and out < definition.radius * LANDMARK_REACH
				and score > bestScore
			then
				best, bestScore = building, score
			end
		end
		if best then
			local size = Vector3.new(best.size.X, landmark.height, best.size.Z)
			best.kind = landmark.kind
			best.size = size
			best.health = WorldPlan.HealthFor(size)
			best.energy = energyFor(size, isTown)
			best.material = MATERIAL_BY_KIND[landmark.kind]
		end
	end

	-- Turret emplacements occupy intersections around the inner ring so their
	-- fields of fire look straight down the streets. Three to start with: enough to
	-- hold a scout off, and few enough that a commander wants to build more.
	local turretSites = {} :: { CFrame }
	if not isTown then
		local used = {} :: { [number]: boolean }
		for slot = 1, 3 do
			local angle = rotation + slot * math.pi * 2 / 3 + 0.4
			local reach = definition.radius * 0.56
			local target = center + Vector2.new(math.cos(angle), math.sin(angle)) * reach
			local best: JunctionPlan? = nil
			local bestDistance = math.huge
			for _, junction in junctionByKey do
				if
					used[junction.key]
					or not (junction.east and junction.west and junction.south and junction.north)
				then
					continue
				end
				local position = junction.frame.Position
				-- A gun needs room for traffic to pass, so wide crossings win.
				local distance = (Vector2.new(position.X, position.Z) - target).Magnitude
					+ (AVENUE_HALF_WIDTH * 2 - junction.halfX - junction.halfZ) * 9
				if
					distance < bestDistance
					or (distance == bestDistance and best and junction.key < best.key)
				then
					best, bestDistance = junction, distance
				end
			end
			if best then
				used[best.key] = true
				best.gun = true
				local point = best.frame.Position
				local facing = (point - to3(center, y)) * Vector3.new(1, 0, 1)
				if facing.Magnitude < 1 then
					facing = Vector3.xAxis
				end
				table.insert(turretSites, CFrame.lookAt(point, point + facing))
			end
		end
	end

	local function blockFrame(index: number): CFrame
		local block = blocks[index]
		if not block then
			return CFrame.new(definition.x, y, definition.z)
		end
		local quad = block.quad
		local alongU = quad[2] - quad[1] + quad[3] - quad[4]
		return CFrame.new(to3(block.center, y + 0.6))
			* CFrame.Angles(0, math.atan2(-alongU.Y, alongU.X), 0)
	end

	-- After everything else, for the same reason.
	local power: CFrame? = nil
	local powerGuns = {} :: { CFrame }
	if powerIndex > 0 then
		local block = blocks[powerIndex]
		local frame = blockFrame(powerIndex)
		if block.size.Y > block.size.X then
			frame *= CFrame.Angles(0, math.pi / 2, 0)
		end
		-- Where its block is tight it stands back a little, which leaves them room.
		local size = WorldPlan.PowerStationSize
		local come = frame:VectorToObjectSpace(
			Vector3.new(WorldPlan.RegionAt(center.X).originX - center.X, 0, -center.Y)
		)
		local endOn = math.abs(come.X) > math.abs(come.Z)
		local front = if endOn
			then Vector3.xAxis * math.sign(come.X)
			else Vector3.zAxis * (if come.Z < 0 then -1 else 1)
		local along = if endOn then Vector3.zAxis else Vector3.xAxis
		local toWall = (if endOn then size.X else size.Z) / 2
		local toKerb = (
			if endOn
				then math.max(block.size.X, block.size.Y)
				else math.min(block.size.X, block.size.Y)
		) / 2
		local room = toKerb - toWall
		local back = math.clamp(22 - room, 0, math.max(0, if room < 12 then room + 1 else room - 4))
		-- Downtown it stands back to the kerb and they on the pavement in front of it.
		local out = math.max(
			math.min(toWall - back + 14, toKerb - 11),
			math.min(toWall - back + 10, toKerb - 8.1)
		)
		local apart = (if endOn then size.Z else size.X) / 2 - 9
		for _, side in { -1, 1 } do
			local spot = front * out + along * side * apart
			table.insert(powerGuns, frame * CFrame.lookAt(spot, spot + front))
		end
		frame *= CFrame.new(front * -back)
		local _, turn = frame:ToOrientation()
		addBuilding(
			"PowerStation",
			WorldPlan.PowerStationId(cityId),
			Vector2.new(frame.X, frame.Z),
			turn,
			WorldPlan.PowerStationSize,
			POWER_HEALTH
		)
		power = frame
	end

	local hub = blockFrame(hubIndex)
	return {
		cityId = cityId,
		region = definition.region,
		displayName = definition.displayName,
		style = definition.style,
		center = Vector3.new(definition.x, y, definition.z),
		radius = definition.radius,
		-- Before the row of vehicles that stands there (WorldPlan.Row), with all three in view.
		spawn = hub * CFrame.new(0, 0, 36),
		hub = hub,
		factory = blockFrame(factoryIndex),
		corePosition = blockFrame(coreIndex).Position,
		power = power,
		powerGuns = powerGuns,
		turretSites = turretSites,
	}
end

-- `heading` fixes the direction of travel; otherwise it follows the neighbours.
type RouteStop = { position: Vector2, heading: Vector2? }

local function buildHighway(
	name: string,
	stops: { RouteStop },
	startY: number,
	endY: number
): HighwayPlan
	-- Hermite curves whose tangents scale with each leg, so a route can bend
	-- hard but never doubles back on itself in a loop.
	local points = {} :: { RoadPoint }
	local raw = {} :: { Vector2 }
	local function headingAt(index: number): Vector2
		local stop = stops[index]
		if stop.heading then
			return stop.heading
		end
		local before = stop.position - stops[index - 1].position
		local after = stops[index + 1].position - stop.position
		-- Lean towards the shorter leg, which has less room to turn.
		return (before.Unit / before.Magnitude + after.Unit / after.Magnitude).Unit
	end
	for index = 1, #stops - 1 do
		local p1, p2 = stops[index].position, stops[index + 1].position
		local span = (p2 - p1).Magnitude
		local m1, m2 = headingAt(index) * span, headingAt(index + 1) * span
		local steps = math.max(2, math.floor(span / 12))
		for step = 0, steps - 1 do
			local t = step / steps
			local t2, t3 = t * t, t * t * t
			table.insert(
				raw,
				p1 * (2 * t3 - 3 * t2 + 1)
					+ m1 * (t3 - 2 * t2 + t)
					+ p2 * (3 * t2 - 2 * t3)
					+ m2 * (t3 - t2)
			)
		end
	end
	table.insert(raw, stops[#stops].position)

	-- A road over the moon goes over the bulge of it, not through.
	local function bulge(point: Vector2): number
		return if WorldPlan.IsMoon(point.X) then moonCurve(point.X, point.Y) else 0
	end
	local heights = {} :: { number }
	local startsAt, endsAt = startY - bulge(raw[1]), endY - bulge(raw[#raw])
	for index, point in raw do
		local t = (index - 1) / math.max(1, #raw - 1)
		local ends = startsAt + (endsAt - startsAt) * t + bulge(point)
		local ground = WorldPlan.BaseHeight(point.X, point.Y)
		-- Follow the land loosely; cut through peaks and never dip to the water.
		heights[index] = math.max(11, ends + math.clamp(ground - ends, -14, 34) * 0.55)
	end
	-- A road is level with the settlement for as long as it is inside it.
	local pinned = {} :: { [number]: number }
	for index, point in raw do
		for _, group in ALL_SETTLEMENTS do
			for _, settlement in group do
				local dx, dz = point.X - settlement.x, point.Y - settlement.z
				local level = if settlement.region == "island" then 1.12 else 1.4
				if dx * dx + dz * dz < (settlement.radius * level) ^ 2 then
					pinned[index] = settlement.y
				end
			end
		end
	end
	pinned[1], pinned[#raw] = startY, endY
	for _ = 1, 220 do
		for index = 2, #heights - 1 do
			heights[index] = (heights[index - 1] + heights[index] * 2 + heights[index + 1]) * 0.25
		end
		for index, height in pinned do
			heights[index] = height
		end
	end
	for index, point in raw do
		table.insert(points, {
			position = to3(point, heights[index]),
			bridge = WorldPlan.RiverDistance(point.X, point.Y) < 96,
			street = false,
		})
	end
	return { name = name, points = points, halfWidth = HIGHWAY_HALF_WIDTH }
end

function WorldPlan.Get(): Plan
	if plan then
		return plan
	end
	local output: Plan = {
		cities = {},
		towns = {},
		buildings = {},
		buildingById = {},
		blocks = {},
		streets = {},
		junctions = {},
		highways = {},
		heroTower = CFrame.identity,
	}
	for _, group in { CITY_DEFINITIONS, DEEP_CITIES, MOON_CITIES } do
		for _, definition in group do
			table.insert(output.cities, generateSettlement(definition, output, false))
			placeAirbase(definition, output)
		end
	end

	-- Highways carry straight on from a street that would otherwise end at the
	-- edge of the city, in the direction the highway is heading.
	local taken = {} :: { [JunctionPlan]: boolean }
	local cities, towns = CITY_DEFINITIONS, TOWN_DEFINITIONS
	local function gateway(id: number, towards: Vector2): (Vector2, Vector2, number)
		local definition = cities[id]
		local center = Vector2.new(definition.x, definition.z)
		local direction = (towards - center).Unit
		local best: JunctionPlan? = nil
		local bestExit, bestScore = direction, -math.huge
		for _, junction in output.junctions do
			if junction.cityId ~= definition.cityId or taken[junction] then
				continue
			end
			local position = Vector2.new(junction.frame.Position.X, junction.frame.Position.Z)
			local offset = position - center
			local x, z = junction.frame.XVector, junction.frame.ZVector
			for _, exit in
				{
					{ junction.east, x.X, x.Z, junction.halfZ },
					{ junction.west, -x.X, -x.Z, junction.halfZ },
					{ junction.south, z.X, z.Z, junction.halfX },
					{ junction.north, -z.X, -z.Z, junction.halfX },
				} :: { { any } }
			do
				local heading = Vector2.new(exit[2], exit[3])
				-- The way out must be empty, not the back of a merged block.
				local clear = not exit[1]
				for _, block in output.blocks do
					if
						clear
						and block.cityId == junction.cityId
						and (
								Vector2.new(block.center.X, block.center.Z)
								- position
								- heading * 130
							).Magnitude
							< block.size.Magnitude / 2 + 30
					then
						clear = false
					end
				end
				if clear then
					local score = offset:Dot(direction)
						- math.abs(offset.X * direction.Y - offset.Y * direction.X) * 0.9
						+ heading:Dot(direction) * 420
						+ (if exit[4] >= AVENUE_HALF_WIDTH then 70 else 0)
					if score > bestScore then
						best, bestExit, bestScore = junction, heading, score
					end
				end
			end
		end
		if not best then
			return center, direction, definition.y
		end
		taken[best] = true
		for _, side in
			{ { "east", 1, 0 }, { "west", -1, 0 }, { "south", 0, 1 }, { "north", 0, -1 } } :: { { any } }
		do
			local heading = best.frame:VectorToWorldSpace(Vector3.new(side[2], 0, side[3]))
			if heading.X * bestExit.X + heading.Z * bestExit.Y > 0.99 then
				(best :: any)[side[1]] = true
			end
		end
		return Vector2.new(best.frame.Position.X, best.frame.Position.Z), bestExit, definition.y
	end
	-- `via` holds points, or the number of a town to run straight through.
	local function link(name: string, fromId: number, toId: number, via: { Vector2 | number })
		local function pointOf(stop: Vector2 | number): Vector2
			if type(stop) == "number" then
				return Vector2.new(towns[stop].x, towns[stop].z)
			end
			return stop
		end
		local fromPoint, fromExit, fromY = gateway(fromId, pointOf(via[1]))
		local toPoint, toExit, toY = gateway(toId, pointOf(via[#via]))
		local stops: { RouteStop } = { { position = fromPoint, heading = fromExit } }
		for index, stop in via do
			local point = pointOf(stop)
			if type(stop) == "number" then
				local before = if index > 1 then pointOf(via[index - 1]) else fromPoint
				local after = if index < #via then pointOf(via[index + 1]) else toPoint
				local along = (after - before).Unit
				towns[stop].rotation = math.deg(math.atan2(along.Y, along.X))
				for _, side in { -1, 1 } do
					table.insert(stops, {
						position = point + along * side * MAIN_STREET_REACH,
						heading = along,
					})
				end
			else
				table.insert(stops, { position = point, heading = nil })
			end
		end
		table.insert(stops, { position = toPoint, heading = -toExit })
		table.insert(output.highways, buildHighway(name, stops, fromY, toY))
	end
	link("Northwest Pass", 1, 2, { 6, 1 })
	link("Coast Road", 2, 3, { 2, 7 })
	link("Rivergate Highway", 3, 4, { 8, 4 })
	link("Ember Trail", 4, 1, { 3, 9 })
	link("Highfold Road", 3, 2, { 5 })
	cities, towns = DEEP_CITIES, DEEP_TOWNS
	link("Kelp Road", 1, 2, { 1 })
	link("Hot Water Road", 2, 3, { 2 })
	link("Wreckers' Way", 3, 4, { 3 })
	link("Cold Current Road", 4, 1, { 4 })
	cities, towns = MOON_CITIES, MOON_TOWNS
	link("Dusty Road", 1, 2, { 1 })
	link("Star Road", 2, 3, { 2 })
	link("Far Road", 3, 4, { 3 })
	link("Footprint Way", 4, 1, { 4 })
	for _, group in { TOWN_DEFINITIONS, DEEP_TOWNS, MOON_TOWNS } do
		for _, definition in group do
			table.insert(output.towns, generateSettlement(definition, output, true))
		end
	end
	for _, site in OUTPOST_SITES do
		placeOutpost(site, output)
	end
	-- A highway leaves a town by the end of its main street, so nothing may be
	-- built across the junction there.
	for _, junction in output.junctions do
		if junction.cityId:sub(1, 4) ~= "Town" then
			continue
		end
		for _, highway in output.highways do
			for index = 2, #highway.points do
				local point = highway.points[index].position
				if (point - junction.frame.Position).Magnitude > 9 then
					continue
				end
				local along = (point - highway.points[index - 1].position).Unit
				local x = math.abs(along:Dot(junction.frame.XVector))
				if x > 0.9 then
					junction.east, junction.west = true, true
				elseif x < 0.4 then
					junction.south, junction.north = true, true
				end
			end
		end
	end
	-- Town main streets replace the highway surface where they overlap.
	for _, street in output.streets do
		if not (street.avenue and street.cityId:sub(1, 4) == "Town") then
			continue
		end
		local along = (street.to - street.from).Unit
		local length = (street.to - street.from).Magnitude
		for _, highway in output.highways do
			for _, point in highway.points do
				local offset = point.position - street.from
				local travelled = offset:Dot(along)
				if
					travelled > 2
					and travelled < length - 2
					and (offset - along * travelled).Magnitude < 3
				then
					point.street = true
				end
			end
		end
	end
	plan = output
	return output
end

-- The cities of one map.
function WorldPlan.CitiesOf(regionId: string): { CityPlan }
	local found = {}
	for _, city in WorldPlan.Get().cities do
		if city.region == regionId then
			table.insert(found, city)
		end
	end
	return found
end

-- The glass over a city in The Deep or on the moon.
function WorldPlan.DomeOf(city: CityPlan): {
	center: Vector3,
	radius: number,
	height: number,
	airless: boolean,
}
	return {
		center = city.center,
		radius = WorldPlan.DomeRadius,
		height = WorldPlan.DomeHeight,
		airless = city.region == MOON.id,
	}
end

function WorldPlan.CityById(cityId: string): CityPlan?
	for _, city in WorldPlan.Get().cities do
		if city.cityId == cityId then
			return city
		end
	end
	return nil
end

-- Where a kaiju stands when the round starts. Whoever places it turns it round.
function WorldPlan.KaijuSpawn(lairId: string): CFrame
	local lair: Lair = (WorldPlan.Lairs :: any)[lairId] or STORM_PEAK
	return CFrame.new(lair.center)
end

-- Whether a place is clear of every city and town, `margin` studs or more away.
function WorldPlan.IsOpenCountry(position: Vector3, margin: number): boolean
	for _, group in ALL_SETTLEMENTS do
		for _, settlement in group do
			local dx, dz = position.X - settlement.x, position.Z - settlement.z
			if dx * dx + dz * dz < (settlement.radius * 1.1 + margin) ^ 2 then
				return false
			end
		end
	end
	return true
end

-- The same of the cities alone: a town has a gun or two at most.
function WorldPlan.IsClearOfCities(position: Vector3, margin: number): boolean
	for _, group in { CITY_DEFINITIONS, DEEP_CITIES, MOON_CITIES } do
		for _, city in group do
			local dx, dz = position.X - city.x, position.Z - city.z
			if dx * dx + dz * dz < (city.radius * 1.1 + margin) ^ 2 then
				return false
			end
		end
	end
	return true
end

function WorldPlan.WildPlace(id: any): WildPlace?
	for _, place in WorldPlan.WildPlaces do
		if place.id == id then
			return place
		end
	end
	return nil
end

-- Those of one map that wake and sleep.
function WorldPlan.WildPlacesOf(regionId: string): { WildPlace }
	local found = {}
	for _, place in WorldPlan.WildPlaces do
		if place.region == regionId and not place.prize then
			table.insert(found, place)
		end
	end
	return found
end

-- Those of one map where something waits for whoever is first.
function WorldPlan.TreasuresOf(regionId: string): { WildPlace }
	local found = {}
	for _, place in WorldPlan.WildPlaces do
		if place.region == regionId and place.prize then
			table.insert(found, place)
		end
	end
	return found
end

-- The wild place whose level ground, and `margin` studs round it, this is part of.
function WorldPlan.WildAt(x: number, z: number, margin: number): WildPlace?
	for _, place in WorldPlan.WildPlaces do
		local dx, dz = x - place.center.X, z - place.center.Z
		if dx * dx + dz * dz < (place.flat + margin) ^ 2 then
			return place
		end
	end
	return nil
end

-- The sky nests of one map.
function WorldPlan.NestsOf(regionId: string): { Nest }
	local found = {}
	for _, nest in NESTS do
		if nest.region == regionId then
			table.insert(found, nest)
		end
	end
	return found
end

function WorldPlan.Nest(id: any): Nest?
	for _, nest in NESTS do
		if nest.id == id then
			return nest
		end
	end
	return nil
end

-- The nest whose level ground, and `margin` studs round it, this is part of.
function WorldPlan.NestAt(x: number, z: number, margin: number): Nest?
	for _, nest in NESTS do
		local dx, dz = x - nest.center.X, z - nest.center.Z
		if dx * dx + dz * dz < (nest.flat + margin) ^ 2 then
			return nest
		end
	end
	return nil
end

function WorldPlan.AirbaseOf(cityId: string): Airbase?
	return AIRBASES[cityId]
end

-- The airbase whose level ground, and `margin` studs round it, this is part of.
function WorldPlan.AirbaseAt(x: number, z: number, margin: number): Airbase?
	for _, base in AIRBASES do
		local dx, dz = x - base.center.X, z - base.center.Z
		if dx * dx + dz * dz < (base.flat + margin) ^ 2 then
			return base
		end
	end
	return nil
end

-- The outpost whose yard, and `margin` studs round it, this is part of.
function WorldPlan.OutpostAt(x: number, z: number, margin: number): Outpost?
	for _, outpost in WorldPlan.Outposts do
		local dx, dz = x - outpost.center.X, z - outpost.center.Z
		local reach = OUTPOST_REACH + margin
		if dx * dx + dz * dz < reach * reach and yardDistance(outpost, x, z) <= margin then
			return outpost
		end
	end
	return nil
end

function WorldPlan.IsOutpost(cityId: string): boolean
	return string.sub(cityId, 1, 8) == "Outpost_"
end

-- Which city, if any, a world position belongs to.
function WorldPlan.CityAt(position: Vector3): CityPlan?
	for _, city in WorldPlan.Get().cities do
		local dx, dz = position.X - city.center.X, position.Z - city.center.Z
		if dx * dx + dz * dz <= (city.radius * 1.15) ^ 2 then
			return city
		end
	end
	return nil
end

return table.freeze(WorldPlan)
