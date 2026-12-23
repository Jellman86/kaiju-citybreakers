--!strict
--!native
--!optimize 2

-- Deterministic description of the whole island. The server turns this plan into
-- collision, health and gameplay objects; every client turns the same plan into
-- detailed local visuals. Nothing here creates an Instance, so both sides can
-- evaluate it cheaply and always agree about where every building stands.

export type CityPlan = {
	cityId: string,
	displayName: string,
	style: string,
	center: Vector3,
	radius: number,
	spawn: CFrame,
	hub: CFrame,
	factory: CFrame,
	corePosition: Vector3,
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
	kind: string, -- "Built" | "Park" | "Core" | "Yard" | "Hero" | "Suburb"
	corners: { Vector3 }, -- clockwise kerb line
	center: Vector3,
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
}

export type RoadPoint = { position: Vector3, bridge: boolean }
export type HighwayPlan = { name: string, points: { RoadPoint }, halfWidth: number }

export type Plan = {
	cities: { CityPlan },
	towns: { CityPlan },
	buildings: { BuildingPlan },
	buildingById: { [string]: BuildingPlan },
	blocks: { BlockPlan },
	streets: { StreetPlan },
	highways: { HighwayPlan },
	kaijuSpawn: CFrame,
	heroTower: CFrame,
}

type CityDefinition = {
	cityId: string,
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
	seed: number,
}

local WorldPlan = {}

WorldPlan.Seed = 74119
WorldPlan.HalfExtent = 2304
WorldPlan.SeaLevel = 0
WorldPlan.CraterRadius = 150
WorldPlan.RiverHalfWidth = 40

local CITY_DEFINITIONS: { CityDefinition } = {
	{
		cityId = "ArcPowerPlant",
		displayName = "Arc Power Plant",
		style = "Industrial",
		x = -1310,
		z = 210,
		y = 18,
		radius = 450,
		pitchX = 146,
		pitchZ = 126,
		rotation = 14,
		heightScale = 0.55,
		parkChance = 0.05,
		seed = 311,
	},
	{
		cityId = "CentralCity",
		displayName = "Central City",
		style = "Downtown",
		x = -150,
		z = -1290,
		y = 14,
		radius = 530,
		pitchX = 136,
		pitchZ = 120,
		rotation = -9,
		heightScale = 1.12,
		parkChance = 0.09,
		seed = 127,
	},
	{
		cityId = "AzureHarbour",
		displayName = "Azure Harbour",
		style = "Harbour",
		x = 1210,
		z = -290,
		y = 10,
		radius = 480,
		pitchX = 134,
		pitchZ = 118,
		rotation = 23,
		heightScale = 0.68,
		parkChance = 0.11,
		seed = 509,
	},
	{
		cityId = "TitanFortress",
		displayName = "Titan Fortress",
		style = "Fortress",
		x = 170,
		z = 1330,
		y = 42,
		radius = 440,
		pitchX = 142,
		pitchZ = 126,
		rotation = -21,
		heightScale = 0.6,
		parkChance = 0.07,
		seed = 743,
	},
}

local TOWN_DEFINITIONS: { CityDefinition } = {}
do
	-- Unwalled settlements between the crater and the cities give the kaiju
	-- something to smash, and defenders something to lose, before first contact.
	local sites = {
		{ "Pinegate", -640, -560, 16, 2 },
		{ "Saltmarsh", 640, -700, 14, 4 },
		{ "Cinder Row", -760, 610, 20, 6 },
		{ "Highfold", 470, 560, 24, 8 },
		{ "Lakeside", 610, -40, 14, 10 },
	}
	for index, site in sites do
		table.insert(TOWN_DEFINITIONS, {
			cityId = `Town{index}`,
			displayName = site[1] :: string,
			style = "Town",
			x = site[2] :: number,
			z = site[3] :: number,
			y = site[4] :: number,
			radius = 205,
			pitchX = 112,
			pitchZ = 98,
			rotation = index * 37,
			heightScale = 1,
			parkChance = 0.12,
			seed = 900 + (site[5] :: number),
		})
	end
end

-- Town blocks closer than this to a highway are dropped, so the highway itself
-- becomes the main street.
local HIGHWAY_CLEARANCE = 74

local RIVER: { Vector2 } = {
	Vector2.new(60, 90),
	Vector2.new(250, 290),
	Vector2.new(640, 330),
	Vector2.new(860, 560),
	Vector2.new(1010, 830),
	Vector2.new(1290, 1010),
	Vector2.new(1540, 1300),
	Vector2.new(1800, 1560),
}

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
	if x < -160 or z < -160 then
		return math.huge
	end
	local wobble = math.noise(x * 0.006, z * 0.006, 41.7) * 34
	local best = math.huge
	for index = 1, #RIVER - 1 do
		best =
			math.min(best, segmentDistance(x + wobble, z - wobble, RIVER[index], RIVER[index + 1]))
	end
	return best
end

-- Positive inland, negative out to sea.
function WorldPlan.CoastDistance(x: number, z: number): number
	local r = math.sqrt(x * x + z * z)
	local ux, uz = 1, 0
	if r > 1 then
		ux, uz = x / r, z / r
	end
	local radius = 1960
		+ math.noise(ux * 1.7, uz * 1.7, 5.3) * 330
		+ math.noise(ux * 6, uz * 6, 9.1) * 90
	-- The sea bites in beside Azure Harbour so its downtown has a waterfront.
	local bay = math.max(0, ux * 0.9755 - uz * 0.22)
	radius -= smoothstep(0.9, 0.99, bay) * 340
	return radius - r + math.noise(x * 0.012, z * 0.012, 3.1) * 26
end

function WorldPlan.BaseHeight(x: number, z: number): number
	local coast = WorldPlan.CoastDistance(x, z)
	local r = math.sqrt(x * x + z * z)

	local land = 15 + fbm(x * 0.0021, z * 0.0021, 11.5, 4) * 34

	-- Mountain ridges fill the space between settlements.
	local openness = smoothstep(90, 420, coast) * smoothstep(380, 760, r)
	for _, city in CITY_DEFINITIONS do
		local dx, dz = x - city.x, z - city.z
		openness *= smoothstep(city.radius + 20, city.radius + 380, math.sqrt(dx * dx + dz * dz))
	end
	for _, town in TOWN_DEFINITIONS do
		local dx, dz = x - town.x, z - town.z
		openness *= smoothstep(town.radius, town.radius + 220, math.sqrt(dx * dx + dz * dz))
	end
	if openness > 0.001 then
		local ridge = 1 - math.abs(fbm(x * 0.0016 + 7, z * 0.0016 - 3, 23.9, 5) * 2.3)
		ridge = math.max(0, ridge)
		land += ridge * ridge * ridge * 250 * openness
	end

	-- Crater lake where the kaiju wakes.
	if r < 620 then
		local rim = math.exp(-((r - 285) / 85) ^ 2)
			* 34
			* (0.65 + fbm(x * 0.006, z * 0.006, 2.2, 2))
		land = land * smoothstep(120, 330, r) + rim
		if r < WorldPlan.CraterRadius + 60 then
			local bowl = smoothstep(WorldPlan.CraterRadius - 70, WorldPlan.CraterRadius + 60, r)
			land = -13 + (land + 13) * bowl
		end
	end

	-- River valley.
	local river = WorldPlan.RiverDistance(x, z)
	if river < 190 then
		local bank = smoothstep(WorldPlan.RiverHalfWidth - 14, 190, river)
		land = -11 + (land + 11) * bank
	end

	-- Settlement plateaus.
	for _, city in CITY_DEFINITIONS do
		local dx, dz = x - city.x, z - city.z
		local distance = math.sqrt(dx * dx + dz * dz)
		if distance < city.radius * 1.6 then
			local blend = smoothstep(city.radius * 1.12, city.radius * 1.6, distance)
			land = city.y + (land - city.y) * blend
		end
	end
	for _, town in TOWN_DEFINITIONS do
		local dx, dz = x - town.x, z - town.z
		local distance = math.sqrt(dx * dx + dz * dz)
		if distance < town.radius * 1.9 then
			local blend = smoothstep(town.radius * 1.1, town.radius * 1.9, distance)
			land = town.y + (land - town.y) * blend
		end
	end

	-- Beaches, then the sea bed.
	if coast < 90 then
		local shore = smoothstep(-70, 90, coast)
		land = -26 + (land + 26) * shore
	end
	return land
end

local function lineIntersection(p: Vector2, r: Vector2, q: Vector2, s: Vector2): Vector2?
	local cross = r.X * s.Y - r.Y * s.X
	if math.abs(cross) < 1e-4 then
		return nil
	end
	local d = q - p
	local t = (d.X * s.Y - d.Y * s.X) / cross
	return p + r * t
end

-- Moves each side of a convex quad towards its centre by its own distance.
local function insetQuad(quad: { Vector2 }, insets: { number }): { Vector2 }?
	local center = (quad[1] + quad[2] + quad[3] + quad[4]) / 4
	local origins, directions = {} :: { Vector2 }, {} :: { Vector2 }
	for index = 1, 4 do
		local a, b = quad[index], quad[index % 4 + 1]
		local direction = b - a
		if direction.Magnitude < 24 then
			return nil
		end
		direction = direction.Unit
		local normal = Vector2.new(-direction.Y, direction.X)
		if normal:Dot(center - a) < 0 then
			normal = -normal
		end
		origins[index] = a + normal * insets[index]
		directions[index] = direction
	end
	local result = {} :: { Vector2 }
	for index = 1, 4 do
		local previous = (index + 2) % 4 + 1
		local point = lineIntersection(
			origins[previous],
			directions[previous],
			origins[index],
			directions[index]
		)
		if not point then
			return nil
		end
		result[index] = point
	end
	for index = 1, 4 do
		if (result[index % 4 + 1] - result[index]).Magnitude < 30 then
			return nil
		end
	end
	return result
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
	Town = {
		High = { { kind = "Shop", weight = 4 }, { kind = "House", weight = 2 } },
		Mid = { { kind = "House", weight = 4 }, { kind = "Shop", weight = 2 } },
		Low = { { kind = "House", weight = 6 }, { kind = "Barn", weight = 1 } },
	},
}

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
}

local function pickKind(rules: { KindRule }, random: Random): string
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
	random: Random
): number
	if kind == "House" then
		return random:NextNumber(15, 22)
	elseif kind == "Barn" then
		return random:NextNumber(20, 26)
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
		base = 30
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

local plan: Plan? = nil

local function generateSettlement(
	definition: CityDefinition,
	output: Plan,
	isTown: boolean
): CityPlan
	local random = Random.new(WorldPlan.Seed + definition.seed)
	local center = Vector2.new(definition.x, definition.z)
	local rotation = math.rad(definition.rotation)
	local cosine, sine = math.cos(rotation), math.sin(rotation)
	local y = definition.y
	local countX = math.ceil(definition.radius * 1.25 / definition.pitchX)
	local countZ = math.ceil(definition.radius * 1.25 / definition.pitchZ)
	local noiseSeed = definition.seed * 0.37

	-- Street lines are a grid that has been bent by low-frequency noise, which
	-- keeps blocks buildable while no two streets run parallel for long.
	local vertices = {} :: { [number]: Vector2 }
	local function key(i: number, j: number): number
		return (i + 64) * 256 + (j + 64)
	end
	for i = -countX, countX + 1 do
		for j = -countZ, countZ + 1 do
			local gx = (i - 0.5) * definition.pitchX
			local gz = (j - 0.5) * definition.pitchZ
			local warp = if isTown then 20 else 46
			local wx = math.noise(gx * 0.0031, gz * 0.0031, noiseSeed) * warp * 2
				+ math.noise(gx * 0.011, gz * 0.011, noiseSeed + 8) * 26
			local wz = math.noise(gx * 0.0031, gz * 0.0031, noiseSeed + 50) * warp * 2
				+ math.noise(gx * 0.011, gz * 0.011, noiseSeed + 58) * 26
			local lx, lz = gx + wx, gz + wz
			vertices[key(i, j)] = center
				+ Vector2.new(lx * cosine - lz * sine, lx * sine + lz * cosine)
		end
	end

	local function roadHalfWidth(line: number): number
		if isTown then
			return 11
		end
		return if line % 3 == 0 then 22 else 14
	end

	local cityId = definition.cityId
	local included = {} :: { [number]: boolean }
	local blocks =
		{} :: { { i: number, j: number, quad: { Vector2 }, center: Vector2, centrality: number } }

	for i = -countX, countX do
		for j = -countZ, countZ do
			local quad = {
				vertices[key(i, j)],
				vertices[key(i + 1, j)],
				vertices[key(i + 1, j + 1)],
				vertices[key(i, j + 1)],
			}
			local middle = (quad[1] + quad[2] + quad[3] + quad[4]) / 4
			local offset = middle - center
			local distance = offset.Magnitude
			local angle = math.atan2(offset.Y, offset.X)
			local edge = definition.radius
				* (
					0.9
					+ math.noise(math.cos(angle) * 1.4, math.sin(angle) * 1.4, noiseSeed + 3)
						* 0.34
				)
			local dry = true
			for _, highway in output.highways do
				for _, point in highway.points do
					local dx, dz = point.position.X - middle.X, point.position.Z - middle.Y
					if dx * dx + dz * dz < HIGHWAY_CLEARANCE * HIGHWAY_CLEARANCE then
						dry = false
						break
					end
				end
			end
			for _, corner in quad do
				if
					WorldPlan.CoastDistance(corner.X, corner.Y) < 72
					or WorldPlan.RiverDistance(corner.X, corner.Y) < 120
				then
					dry = false
				end
			end
			if distance > edge or not dry then
				continue
			end
			local insets = {
				roadHalfWidth(j),
				roadHalfWidth(i + 1),
				roadHalfWidth(j + 1),
				roadHalfWidth(i),
			}
			local kerb = insetQuad(quad, insets)
			if not kerb then
				continue
			end
			included[key(i, j)] = true
			table.insert(blocks, {
				i = i,
				j = j,
				quad = kerb,
				center = (kerb[1] + kerb[2] + kerb[3] + kerb[4]) / 4,
				centrality = math.clamp(1 - distance / definition.radius, 0, 1),
			})
		end
	end

	-- Streets exist wherever they border at least one block.
	for i = -countX, countX + 1 do
		for j = -countZ, countZ + 1 do
			if i <= countX and (included[key(i, j)] or included[key(i, j - 1)]) then
				table.insert(output.streets, {
					cityId = cityId,
					from = to3(vertices[key(i, j)], y),
					to = to3(vertices[key(i + 1, j)], y),
					halfWidth = roadHalfWidth(j),
					avenue = not isTown and j % 3 == 0,
					fromKey = key(i, j),
					toKey = key(i + 1, j),
				})
			end
			if j <= countZ and (included[key(i, j)] or included[key(i - 1, j)]) then
				table.insert(output.streets, {
					cityId = cityId,
					from = to3(vertices[key(i, j)], y),
					to = to3(vertices[key(i, j + 1)], y),
					halfWidth = roadHalfWidth(i),
					avenue = not isTown and i % 3 == 0,
					fromKey = key(i, j),
					toKey = key(i, j + 1),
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
	local coreIndex, hubIndex, factoryIndex = 0, 0, 0
	if not isTown then
		coreIndex = 1
		reserved[1] = "Core"
		-- Hubs sit on the far side of the city from the crater.
		local outward = if center.Magnitude > 1 then center.Unit else Vector2.xAxis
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
	end

	local buildingNumber = 0
	local function addBuilding(
		kind: string,
		id: string?,
		position: Vector2,
		yaw: number,
		size: Vector3,
		health: number?
	)
		buildingNumber += 1
		local building: BuildingPlan = {
			id = id or `{string.lower(cityId)}_{buildingNumber}`,
			cityId = cityId,
			style = definition.style,
			kind = kind,
			cframe = CFrame.new(position.X, y + 0.6, position.Y) * CFrame.Angles(0, yaw, 0),
			size = size,
			seed = random:NextInteger(1, 1_000_000),
			health = health or WorldPlan.HealthFor(size),
			energy = math.clamp(math.round(size.X * size.Y * size.Z / 9000), 3, 34),
			material = MATERIAL_BY_KIND[kind] or "Concrete",
			crushable = health == nil and size.Y <= 34,
			surface = if kind == "CoolingTower" or kind == "Silo" then "Cylinder" else "Box",
		}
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
					"Warehouse",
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
			local sidewalk = 6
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
						random
					)
					if single then
						height *= 1.18
					end
					if
						buildingKind == "CoolingTower"
						or buildingKind == "Silo"
						or buildingKind == "Radar"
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
		table.insert(output.blocks, {
			cityId = cityId,
			style = definition.style,
			kind = kind,
			corners = corners,
			center = to3(block.center, y),
			seed = random:NextInteger(1, 1_000_000),
			centrality = block.centrality,
		})
	end

	-- Turret emplacements occupy intersections around the inner ring so their
	-- fields of fire look straight down the streets.
	local turretSites = {} :: { CFrame }
	if not isTown then
		local used = {} :: { [number]: boolean }
		for slot = 1, 6 do
			local angle = rotation + slot * math.pi / 3 + 0.4
			local reach = definition.radius * (if slot % 2 == 0 then 0.72 else 0.42)
			local target = center + Vector2.new(math.cos(angle), math.sin(angle)) * reach
			local bestKey, bestDistance = 0, math.huge
			for i = -countX + 1, countX do
				for j = -countZ + 1, countZ do
					local surrounded = included[key(i, j)]
						and included[key(i - 1, j)]
						and included[key(i, j - 1)]
						and included[key(i - 1, j - 1)]
					local vertexKey = key(i, j)
					if surrounded and not used[vertexKey] then
						local distance = (vertices[vertexKey] - target).Magnitude
						if distance < bestDistance then
							bestKey, bestDistance = vertexKey, distance
						end
					end
				end
			end
			if bestKey ~= 0 then
				used[bestKey] = true
				local point = vertices[bestKey]
				local facing = point - center
				if facing.Magnitude < 1 then
					facing = Vector2.xAxis
				end
				table.insert(turretSites, CFrame.lookAt(to3(point, y), to3(point + facing, y)))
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

	local hub = blockFrame(hubIndex)
	return {
		cityId = cityId,
		displayName = definition.displayName,
		style = definition.style,
		center = Vector3.new(definition.x, y, definition.z),
		radius = definition.radius,
		spawn = hub * CFrame.new(0, 0, 14),
		hub = hub,
		factory = blockFrame(factoryIndex),
		corePosition = blockFrame(coreIndex).Position,
		turretSites = turretSites,
	}
end

local function buildHighway(
	name: string,
	controls: { Vector2 },
	startY: number,
	endY: number
): HighwayPlan
	-- Catmull-Rom through the control points, sampled at a steady spacing.
	local points = {} :: { RoadPoint }
	local raw = {} :: { Vector2 }
	for index = 1, #controls - 1 do
		local p0 = controls[math.max(1, index - 1)]
		local p1, p2 = controls[index], controls[index + 1]
		local p3 = controls[math.min(#controls, index + 2)]
		local steps = math.max(2, math.floor((p2 - p1).Magnitude / 12))
		for step = 0, steps - 1 do
			local t = step / steps
			local t2, t3 = t * t, t * t * t
			table.insert(
				raw,
				(
					p1 * 2
					+ (p2 - p0) * t
					+ (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2
					+ (p1 * 3 - p0 - p2 * 3 + p3) * t3
				) * 0.5
			)
		end
	end
	table.insert(raw, controls[#controls])

	local heights = {} :: { number }
	for index, point in raw do
		local t = (index - 1) / math.max(1, #raw - 1)
		local ends = startY + (endY - startY) * t
		local ground = WorldPlan.BaseHeight(point.X, point.Y)
		-- Follow the land loosely; cut through peaks and never dip to the water.
		heights[index] = math.max(11, ends + math.clamp(ground - ends, -14, 34) * 0.55)
	end
	for _ = 1, 26 do
		for index = 2, #heights - 1 do
			heights[index] = (heights[index - 1] + heights[index] * 2 + heights[index + 1]) * 0.25
		end
		heights[1], heights[#heights] = startY, endY
	end
	for index, point in raw do
		table.insert(points, {
			position = to3(point, heights[index]),
			bridge = WorldPlan.RiverDistance(point.X, point.Y) < 96,
		})
	end
	return { name = name, points = points, halfWidth = 20 }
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
		highways = {},
		heroTower = CFrame.identity,
		-- On the crater's northern beach, facing the open island.
		kaijuSpawn = CFrame.lookAt(Vector3.new(-30, 24, -215), Vector3.new(-60, 24, -500)),
	}
	for _, definition in CITY_DEFINITIONS do
		table.insert(output.cities, generateSettlement(definition, output, false))
	end

	-- Highways join a city at its outermost intersection in their direction.
	local function gateway(id: number, towards: Vector2): (Vector2, number)
		local definition = CITY_DEFINITIONS[id]
		local center = Vector2.new(definition.x, definition.z)
		local direction = (towards - center).Unit
		local best, bestScore = center, -math.huge
		for _, street in output.streets do
			if street.cityId == definition.cityId then
				for _, position in { street.from, street.to } do
					local offset = Vector2.new(position.X, position.Z) - center
					local along = offset:Dot(direction)
					local score = along
						- math.abs(offset.X * direction.Y - offset.Y * direction.X) * 1.6
					if score > bestScore then
						best, bestScore = center + offset, score
					end
				end
			end
		end
		return best, definition.y
	end
	local function town(id: number): Vector2
		return Vector2.new(TOWN_DEFINITIONS[id].x, TOWN_DEFINITIONS[id].z)
	end
	local function link(name: string, fromId: number, toId: number, via: { Vector2 })
		local fromPoint, fromY = gateway(fromId, via[1])
		local toPoint, toY = gateway(toId, via[#via])
		local controls = { fromPoint }
		for _, point in via do
			table.insert(controls, point)
		end
		table.insert(controls, toPoint)
		table.insert(output.highways, buildHighway(name, controls, fromY, toY))
	end
	link("Northwest Pass", 1, 2, { Vector2.new(-960, -330), town(1), Vector2.new(-470, -790) })
	link("Coast Road", 2, 3, { Vector2.new(330, -900), town(2), Vector2.new(870, -560) })
	link("Rivergate Highway", 3, 4, {
		Vector2.new(1060, 230),
		Vector2.new(930, 520),
		Vector2.new(640, 800),
		Vector2.new(430, 960),
	})
	link("Ember Trail", 4, 1, { Vector2.new(-300, 1010), town(3), Vector2.new(-980, 480) })
	link(
		"Lake Road",
		3,
		2,
		{ Vector2.new(870, -150), town(5), Vector2.new(400, -390), Vector2.new(80, -760) }
	)
	for _, definition in TOWN_DEFINITIONS do
		table.insert(output.towns, generateSettlement(definition, output, true))
	end
	plan = output
	return output
end

function WorldPlan.CityById(cityId: string): CityPlan?
	for _, city in WorldPlan.Get().cities do
		if city.cityId == cityId then
			return city
		end
	end
	return nil
end

-- Which settlement, if any, a world position belongs to.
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
