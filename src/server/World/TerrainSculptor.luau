--!strict
--!native
--!optimize 2

-- Turns WorldPlan's height field into smooth terrain. Work is split into tiles
-- so the server keeps answering while the island appears.

local MaterialService = game:GetService("MaterialService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Land = require(ReplicatedStorage.Shared.World.Land)
local MoonGrounds = require(ReplicatedStorage.Shared.World.MoonGrounds)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local TerrainSculptor = {}

local CELL = 4
local SURFACE_BIAS = 2
-- Small tiles keep mountains cheap: each one is only as tall as its own ground.
local TILE_CELLS = 32
-- The region being built.
local region = WorldPlan.Island
local deep = false
local moon = false
local HALF = region.halfExtent
local WEST = region.originX - HALF
local CELLS = HALF * 2 / CELL
local HIGHWAY_BLEND = 92
local NO_ROAD = 1e6
local STORM_PEAK = WorldPlan.Lairs.StormPeak
local QUARRY = WorldPlan.Lairs.Quarry
local RIFT = WorldPlan.Lairs.Rift
-- Past the sea bed shelf and half a tile.
local OPEN_SEA_DISTANCE = 260
local FLAT = Vector3.new(1, 0, 1)

-- What Terrain calls its materials, by number: 2 to 22 are its own, and the rest are ours.
local GRASS, SNOW, LAVA, ASPHALT, PAVEMENT = 30, 10, 15, 16, 22
local CLIFF, CLIFF_WARM, CLIFF_DARK, SCREE, DRY_GRASS, WOOD_FLOOR = 31, 32, 33, 34, 35, 36
local HEATH, MOSS_ROCK, BEACH, STONE, STONE_BAND, STONE_DUST, BASALT = 37, 38, 39, 40, 41, 42, 43
local REEF_ROCK, REEF_DARK, CORAL_RED, CORAL_GOLD, CORAL_VIOLET = 44, 45, 46, 47, 48
local SAND_PALE, SAND_DEEP = 49, 50
-- Moon dust, from the old plains of lava to what a crater threw out last week.
local DUST = table.freeze({ 51, 52, 53, 54, 55, 56, 57 })
local MOON_ROCK, CINDER, FROST = 58, 59, 60

-- The pictures are photographs of real ground (tools/landform/ground.py), one for each
-- MaterialVariant in src/materials. Terrain multiplies a picture by the colour given here.
type Slot = { slot: number, variant: string, tint: Color3 }
local rgb = Color3.fromRGB
local SLOTS: { Slot } = {
	{ slot = GRASS, variant = "LandGrass", tint = rgb(232, 246, 222) },
	{ slot = DRY_GRASS, variant = "LandGrass", tint = rgb(255, 240, 196) },
	{ slot = WOOD_FLOOR, variant = "LandGrass", tint = rgb(150, 166, 128) },
	{ slot = HEATH, variant = "LandHeath", tint = rgb(246, 255, 236) },
	{ slot = MOSS_ROCK, variant = "LandMossRock", tint = rgb(240, 246, 236) },
	{ slot = CLIFF, variant = "LandCliff", tint = rgb(214, 214, 214) },
	{ slot = CLIFF_WARM, variant = "LandStrata", tint = rgb(196, 188, 178) },
	{ slot = CLIFF_DARK, variant = "LandBasalt", tint = rgb(226, 222, 224) },
	{ slot = SCREE, variant = "LandScree", tint = rgb(240, 238, 232) },
	{ slot = BEACH, variant = "LandSand", tint = rgb(255, 250, 234) },
	{ slot = STONE, variant = "LandStrata", tint = rgb(255, 240, 214) },
	{ slot = STONE_BAND, variant = "LandStrata", tint = rgb(236, 206, 168) },
	{ slot = STONE_DUST, variant = "LandScree", tint = rgb(255, 238, 206) },
	{ slot = BASALT, variant = "LandBasalt", tint = rgb(196, 194, 200) },
	{ slot = CINDER, variant = "LandScree", tint = rgb(190, 146, 130) },
	{ slot = REEF_ROCK, variant = "LandReef", tint = rgb(255, 250, 244) },
	{ slot = REEF_DARK, variant = "LandReef", tint = rgb(176, 184, 196) },
	{ slot = CORAL_RED, variant = "LandCoral", tint = rgb(206, 138, 128) },
	{ slot = CORAL_GOLD, variant = "LandCoral", tint = rgb(214, 186, 128) },
	{ slot = CORAL_VIOLET, variant = "LandCoral", tint = rgb(170, 146, 172) },
	{ slot = SAND_PALE, variant = "LandSand", tint = rgb(255, 252, 240) },
	{ slot = SAND_DEEP, variant = "LandSand", tint = rgb(206, 212, 206) },
	{ slot = DUST[1], variant = "LandMoon", tint = rgb(118, 119, 124) },
	{ slot = DUST[2], variant = "LandMoon", tint = rgb(132, 133, 137) },
	{ slot = DUST[3], variant = "LandMoon", tint = rgb(147, 147, 150) },
	{ slot = DUST[4], variant = "LandMoon", tint = rgb(163, 162, 163) },
	{ slot = DUST[5], variant = "LandMoon", tint = rgb(180, 179, 178) },
	{ slot = DUST[6], variant = "LandMoon", tint = rgb(200, 198, 196) },
	{ slot = DUST[7], variant = "LandMoon", tint = rgb(226, 224, 220) },
	{ slot = FROST, variant = "LandSand", tint = rgb(206, 218, 236) },
	{ slot = MOON_ROCK, variant = "LandMoon", tint = rgb(196, 195, 193) },
}

-- What a city on the moon has under its glass (MoonGrounds), and what lies in patches on it.
local MOON_FLOORS: { [string]: { number } } = {
	Lawn = { GRASS, DRY_GRASS },
	Rust = { CINDER, DUST[2] },
	Apron = { PAVEMENT, PAVEMENT },
	Frost = { FROST, FROST },
}

-- Rows of nothing but one material, for the inside of a mountain.
local coreRows = {} :: { [number]: { number } }
local function coreRowOf(material: number): { number }
	local row = coreRows[material] or table.create(TILE_CELLS, material)
	coreRows[material] = row
	return row
end
local ZERO_ROW = table.freeze(table.create(TILE_CELLS, 0))
local FULL_ROW = table.freeze(table.create(TILE_CELLS, 1))

local PAINT_NONE, PAINT_STREET, PAINT_URBAN, PAINT_SHOULDER = 0, 1, 2, 3

local function cellIndex(x: number, z: number): number?
	local cx = math.floor((x - WEST) / CELL)
	local cz = math.floor((z + HALF) / CELL)
	if cx < 0 or cz < 0 or cx >= CELLS or cz >= CELLS then
		return nil
	end
	return cz * CELLS + cx
end

local function isHere(position: Vector3): boolean
	return WorldPlan.RegionAt(position.X) == region
end

local function stampRoads(plan: WorldPlan.Plan): (buffer, buffer, buffer)
	local roadDistance = buffer.create(CELLS * CELLS * 4)
	local roadHeight = buffer.create(CELLS * CELLS * 4)
	local paint = buffer.create(CELLS * CELLS)
	for index = 0, CELLS * CELLS - 1 do
		buffer.writef32(roadDistance, index * 4, NO_ROAD)
	end

	local function stampSegment(
		a: Vector3,
		b: Vector3,
		reach: number,
		callback: (index: number, distance: number, t: number) -> ()
	)
		local minX, maxX = math.min(a.X, b.X) - reach, math.max(a.X, b.X) + reach
		local minZ, maxZ = math.min(a.Z, b.Z) - reach, math.max(a.Z, b.Z) + reach
		local dx, dz = b.X - a.X, b.Z - a.Z
		local lengthSquared = math.max(dx * dx + dz * dz, 0.01)
		for x = math.floor(minX / CELL) * CELL + 2, maxX, CELL do
			for z = math.floor(minZ / CELL) * CELL + 2, maxZ, CELL do
				local t = math.clamp(((x - a.X) * dx + (z - a.Z) * dz) / lengthSquared, 0, 1)
				local ex, ez = x - (a.X + dx * t), z - (a.Z + dz * t)
				local distance = math.sqrt(ex * ex + ez * ez)
				if distance <= reach then
					local index = cellIndex(x, z)
					if index then
						callback(index, distance, t)
					end
				end
			end
		end
	end

	-- Clients lay crisp road slabs over this paint, so it only has to stop trees
	-- and grass showing through, and must stay inside the slab's edge.
	for _, block in plan.blocks do
		if not isHere(block.center) then
			continue
		end
		local along = block.frame.XVector * block.size.X / 2
		local reach = block.size.Y / 2
		stampSegment(block.center - along, block.center + along, reach, function(index, distance, t)
			if t > 0 and t < 1 and distance < reach - 1 then
				buffer.writeu8(paint, index, PAINT_URBAN)
			end
		end)
	end
	for _, street in plan.streets do
		if not isHere(street.from) then
			continue
		end
		stampSegment(street.from, street.to, street.halfWidth - 1, function(index)
			buffer.writeu8(paint, index, PAINT_STREET)
		end)
	end
	for _, highway in plan.highways do
		if not isHere(highway.points[1].position) then
			continue
		end
		for index = 1, #highway.points - 1 do
			local a, b = highway.points[index], highway.points[index + 1]
			if a.bridge or b.bridge then
				continue
			end
			stampSegment(a.position, b.position, HIGHWAY_BLEND, function(cell, distance, t)
				if distance < buffer.readf32(roadDistance, cell * 4) then
					buffer.writef32(roadDistance, cell * 4, distance)
					buffer.writef32(
						roadHeight,
						cell * 4,
						a.position.Y + (b.position.Y - a.position.Y) * t
					)
				end
				if distance <= highway.halfWidth - 1 then
					buffer.writeu8(paint, cell, PAINT_STREET)
				elseif
					distance <= highway.halfWidth + 6
					and buffer.readu8(paint, cell) == PAINT_NONE
				then
					buffer.writeu8(paint, cell, PAINT_SHOULDER)
				end
			end)
		end
	end
	-- Trodden bare by whoever came to look at the monster.
	for _, outpost in WorldPlan.Outposts do
		if isHere(outpost.center) then
			local half = WorldPlan.OutpostYard.Y - 4
			local along = outpost.frame.XVector * (WorldPlan.OutpostYard.X - half)
			stampSegment(outpost.center - along, outpost.center + along, half, function(cell)
				buffer.writeu8(paint, cell, PAINT_SHOULDER)
			end)
		end
	end
	return roadDistance, roadHeight, paint
end

local function configureAppearance(terrain: Terrain)
	terrain.WaterColor = Color3.fromRGB(16, 72, 92)
	terrain.WaterTransparency = 0.25
	terrain.WaterReflectance = 0.5
	terrain.WaterWaveSize = 0.18
	terrain.WaterWaveSpeed = 9
	-- Grass decoration is not scriptable; Terrain.rbxmx already turns it off.
	terrain:SetMaterialColor(Enum.Material.CrackedLava, rgb(255, 190, 70))
	terrain:SetMaterialColor(Enum.Material.Asphalt, rgb(70, 73, 78))
	terrain:SetMaterialColor(Enum.Material.Pavement, rgb(142, 142, 138))
	terrain:SetMaterialColor(Enum.Material.Snow, rgb(226, 234, 240))
	for _, slot in SLOTS do
		local variant = MaterialService:FindFirstChild(slot.variant) :: MaterialVariant
		terrain:SetMaterialSlot(slot.slot, variant.BaseMaterial, slot.variant, slot.tint)
	end
end

local function smoothstep(edge0: number, edge1: number, value: number): number
	local t = math.clamp((value - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

-- Sand on the flat, bare rock on the sides of the reefs, and coral all over the tops of
-- them, where the light is.
local function seaFloorMaterial(x: number, z: number, height: number, slope: number): number
	local reach = WorldPlan.LairReach(RIFT, x, z)
	local rough = math.noise(x * 0.017, z * 0.017, 44.7)
	if reach < RIFT.outerRadius + rough * 50 then
		if
			reach < RIFT.rimRadius
			and slope < 0.7
			and math.abs(math.noise(x * 0.012, z * 0.012, 21.3)) < 0.035
		then
			return LAVA
		elseif reach < RIFT.rimRadius or slope > 0.4 then
			return BASALT
		end
	end
	local fine = math.noise(x * 0.055, z * 0.055, 9.4)
	local steep = slope + rough * 0.2 + fine * 0.15
	if steep > 0.62 then
		return if math.noise(x * 0.01, height * 0.035, z * 0.01) > 0.1 then REEF_DARK else REEF_ROCK
	elseif height > 52 + rough * 14 and WorldPlan.CoastDistance(x, z) > 60 then
		-- Growing in patches of one kind, with bare sand between.
		local kind = math.noise(x * 0.021, z * 0.021, 61.2) + fine * 0.35
		if kind > 0.14 then
			return CORAL_RED
		elseif kind < -0.2 then
			return CORAL_VIOLET
		elseif kind < -0.04 then
			return CORAL_GOLD
		end
		return REEF_ROCK
	elseif steep > 0.42 then
		return REEF_ROCK
	end
	return if math.noise(x * 0.0045, z * 0.0045, 17.4) + fine * 0.12 > 0.05
		then SAND_DEEP
		else SAND_PALE
end

local function moonMaterial(x: number, z: number, slope: number): number
	if slope > 1.25 then
		return MOON_ROCK
	end
	local rough = math.noise(x * 0.012, z * 0.012, 44.7)
		+ math.noise(x * 0.09, z * 0.09, 12.1) * 0.5
	local bend = Land.Bend("moon", x, z)
	-- Dust slides off what is steep and lies in what is hollow.
	local grey = 4.4 - 2.9 * WorldPlan.DarkSea(x, z) + smoothstep(0.25, 0.8, slope) * 2
	grey += rough * 0.8 - math.clamp(bend * 0.8, -0.9, 0.6)
	return DUST[math.clamp(math.round(grey), 1, #DUST)]
end

local function surfaceMaterial(
	x: number,
	z: number,
	height: number,
	slope: number,
	paint: number
): number
	if paint == PAINT_STREET then
		return ASPHALT
	elseif paint == PAINT_URBAN then
		return PAVEMENT
	end
	local floor = if moon then MoonGrounds.FloorAt(x, z) else nil
	if floor then
		local kinds = MOON_FLOORS[floor]
		return if math.noise(x * 0.021, z * 0.021, 8.6) > 0.24 then kinds[2] else kinds[1]
	elseif paint == PAINT_SHOULDER then
		return if deep then SAND_DEEP elseif moon then DUST[3] else SCREE
	end
	if moon then
		return moonMaterial(x, z, slope)
	end
	if deep then
		return seaFloorMaterial(x, z, height, slope)
	end
	local rough = math.noise(x * 0.017, z * 0.017, 44.7)
	local fine = math.noise(x * 0.06, z * 0.06, 9.4)
	local r = WorldPlan.LairReach(STORM_PEAK, x, z)
	if r < STORM_PEAK.outerRadius then
		-- Black rock with lava in the cracks of the crater floor. Red cinders lie under the
		-- rim, and green comes up the gullies of the old flanks to meet them.
		if r < STORM_PEAK.floorRadius + 60 and slope < 0.7 then
			local crack = math.abs(math.noise(x * 0.013, z * 0.013, 33.3))
			local reach = 0.05 * math.clamp((r - 45) / 60, 0, 1)
			if crack < reach then
				return LAVA
			end
			return BASALT
		end
		local burnt = smoothstep(STORM_PEAK.outerRadius - 20, STORM_PEAK.rimRadius + 30, r) * 1.5
			+ slope * 0.5
			+ rough * 0.5
			+ fine * 0.3
			- Land.Bend("island", x, z) * 0.4
		if burnt > 1.25 or r < STORM_PEAK.rimRadius - 40 then
			local isRed = r > STORM_PEAK.rimRadius - 40
				and math.noise(x * 0.008, height * 0.012, z * 0.008) + fine * 0.25 > 0.12
			return if isRed then CINDER elseif slope > 0.75 then CLIFF_DARK else BASALT
		elseif burnt > 0.95 then
			return if slope > 0.8 then MOSS_ROCK else HEATH
		end
	end
	local quarry = WorldPlan.LairReach(QUARRY, x, z)
	if quarry < QUARRY.outerRadius then
		-- Bare cut stone on the faces, dust underfoot.
		if slope > 0.6 and quarry < QUARRY.rimRadius + 30 then
			return STONE
		elseif quarry < QUARRY.rimRadius - 6 then
			return if math.noise(x * 0.022, z * 0.022, 12.6) > 0.24 then STONE else STONE_DUST
		elseif
			math.noise(x * 0.016, z * 0.016, 19.8) + (QUARRY.outerRadius - quarry) / 160 > 0.4
		then
			return STONE_DUST
		end
	end
	if height < 5.5 + math.noise(x * 0.03, z * 0.03, 1.3) * 3 and slope < 0.8 then
		return BEACH
	end
	-- The ribs of a mountain are bare and the gullies between them hold soil, or snow.
	-- Green climbs further up a low hill than a high one.
	local bend = Land.Bend("island", x, z)
	local hold = 0.26 * smoothstep(300, 40, height)
	local bare = slope - bend * 0.24 + rough * 0.2 + fine * 0.12 + math.max(0, height - 260) / 420
	if WorldPlan.IsSnowy(x, z) and height > 350 + rough * 80 - bend * 60 and slope < 1.75 then
		return SNOW
	elseif bare > 1.04 + hold then
		-- Beds of different rock, one on top of the other.
		local bed = math.noise(x * 0.004, height * 0.028, z * 0.004)
		return if bed > 0.2 then CLIFF_WARM else CLIFF
	elseif bend > 0.5 and bare > 0.7 + hold and height > 120 then
		-- What has fallen off lies at the bottom of the gullies.
		return SCREE
	elseif bare > 0.72 + hold then
		return MOSS_ROCK
	elseif WorldPlan.Woods(x, z) + fine * 0.2 > 0.02 and height < 300 then
		return WOOD_FLOOR
	elseif bare > 0.46 + hold or height > 210 + rough * 90 then
		return HEATH
	elseif math.noise(x * 0.0024, z * 0.0024, 61.2) * 1.4 + fine * 0.2 > 0.12 then
		return DRY_GRASS
	end
	return GRASS
end

function TerrainSculptor.Prepare(terrain: Terrain)
	terrain:Clear()
	configureAppearance(terrain)
end

-- Builds one region. Not to be called again until it has finished. `sliceSeconds` says
-- how much of the next frame it may take.
function TerrainSculptor.Build(
	terrain: Terrain,
	plan: WorldPlan.Plan,
	where: WorldPlan.Region,
	sliceSeconds: () -> number
): number
	local startedAt = os.clock()
	region = where
	deep = where == WorldPlan.Deep
	moon = where == WorldPlan.Moon
	HALF = where.halfExtent
	WEST = where.originX - HALF
	CELLS = HALF * 2 / CELL
	local roadDistance, roadHeight, paint = stampRoads(plan)
	print(string.format("[TerrainSculptor] roads stamped in %.1fs", os.clock() - startedAt))
	task.wait()

	local tiles = CELLS / TILE_CELLS
	local stride = TILE_CELLS + 1
	local heights = table.create(stride * stride, 0)
	local surfaces = table.create(TILE_CELLS, GRASS)
	local cut = table.create(TILE_CELLS, false)
	local sliceStartedAt = os.clock()
	local slice = sliceSeconds()

	for tileX = 0, tiles - 1 do
		for tileZ = 0, tiles - 1 do
			local originX = WEST + tileX * TILE_CELLS * CELL
			local originZ = -HALF + tileZ * TILE_CELLS * CELL
			-- Open sea has nothing in it but water, which clients already draw.
			local middleX = originX + TILE_CELLS * CELL / 2
			local middleZ = originZ + TILE_CELLS * CELL / 2
			if WorldPlan.CoastDistance(middleX, middleZ) < -OPEN_SEA_DISTANCE then
				continue
			end
			-- The land is known every other cell, so the rest can be drawn between, for a
			-- quarter of the work. The quarry's steps are finer than that.
			local nearQuarry = (Vector3.new(middleX, 0, middleZ) - QUARRY.center * FLAT).Magnitude
				< QUARRY.outerRadius + 200
			local spacing = if nearQuarry then 1 else 2
			-- What shows where a slope is too steep for its surface to cover.
			local core = if moon
				then MOON_ROCK
				elseif deep then REEF_DARK
				elseif
					WorldPlan.LairReach(STORM_PEAK, middleX, middleZ)
					< STORM_PEAK.outerRadius - 40
				then CLIFF_DARK
				else CLIFF
			local coreRow = coreRowOf(core)
			for cx = 0, TILE_CELLS, spacing do
				for cz = 0, TILE_CELLS, spacing do
					heights[cx * stride + cz + 1] =
						WorldPlan.BaseHeight(originX + cx * CELL + 2, originZ + cz * CELL + 2)
				end
			end
			if spacing == 2 then
				for cx = 0, TILE_CELLS, 2 do
					for cz = 1, TILE_CELLS - 1, 2 do
						local index = cx * stride + cz + 1
						heights[index] = (heights[index - 1] + heights[index + 1]) / 2
					end
				end
				for cx = 1, TILE_CELLS - 1, 2 do
					for cz = 0, TILE_CELLS do
						local index = cx * stride + cz + 1
						heights[index] = (heights[index - stride] + heights[index + stride]) / 2
					end
				end
			end
			local lowest, highest = math.huge, -math.huge
			for cx = 0, TILE_CELLS do
				for cz = 0, TILE_CELLS do
					local x = originX + cx * CELL + 2
					local z = originZ + cz * CELL + 2
					local height = heights[cx * stride + cz + 1]
					local index = cellIndex(x, z)
					if index then
						local distance = buffer.readf32(roadDistance, index * 4)
						if distance < HIGHWAY_BLEND then
							local blend = math.clamp((distance - 26) / (HIGHWAY_BLEND - 26), 0, 1)
							blend = blend * blend * (3 - 2 * blend)
							local road = buffer.readf32(roadHeight, index * 4)
							height = road + (height - road) * blend
						end
					end
					-- Smooth terrain draws its surface half a voxel above the filled
					-- volume (measured in Studio), so write half a voxel low.
					height -= SURFACE_BIAS
					heights[cx * stride + cz + 1] = height
					lowest = math.min(lowest, height)
					highest = math.max(highest, height)
				end
			end

			-- The ground just outside counts too, or a cliff on the edge of a tile would
			-- show daylight under its crust.
			for along = 0, TILE_CELLS, 2 do
				local x, z = originX + along * CELL + 2, originZ + along * CELL + 2
				lowest = math.min(
					lowest,
					WorldPlan.BaseHeight(originX - 2, z),
					WorldPlan.BaseHeight(x, originZ - 2)
				)
			end
			-- Three cells of crust are enough to look solid from every playable angle.
			local bottom = math.floor((lowest - 14) / CELL) * CELL
			local top = math.max(math.ceil((highest + 1) / CELL) * CELL, CELL)
			local layers = (top - bottom) / CELL
			local solidMaterial = table.create(TILE_CELLS) :: { any }
			local solidOccupancy = table.create(TILE_CELLS)
			local liquidOccupancy = table.create(TILE_CELLS)
			for cx = 1, TILE_CELLS do
				local rowLow, rowHigh = math.huge, -math.huge
				local sandy = false
				for cz = 1, TILE_CELLS do
					local height = heights[(cx - 1) * stride + cz]
					rowLow = math.min(rowLow, height)
					rowHigh = math.max(rowHigh, height)
					local east = heights[cx * stride + cz] - height
					local south = heights[(cx - 1) * stride + cz + 1] - height
					local slope = math.sqrt(east * east + south * south) / CELL
					local x = originX + (cx - 1) * CELL + 2
					local z = originZ + (cz - 1) * CELL + 2
					local paintValue = buffer.readu8(paint, cellIndex(x, z) or 0)
					local surface = surfaceMaterial(x, z, height, slope, paintValue)
					surfaces[cz] = surface
					cut[cz] = nearQuarry
						and WorldPlan.LairReach(QUARRY, x, z) < QUARRY.rimRadius + 30
					sandy = sandy or surface == BEACH
				end
				local materialX = table.create(layers) :: { any }
				local solidX = table.create(layers)
				local liquidX = table.create(layers)
				for layer = 1, layers do
					local floor = bottom + (layer - 1) * CELL
					-- Mountains are mostly rows of nothing but air or nothing but
					-- rock, and every one of those can be the same table.
					if floor >= rowHigh and floor >= WorldPlan.SeaLevel then
						materialX[layer], solidX[layer], liquidX[layer] =
							ZERO_ROW, ZERO_ROW, ZERO_ROW
						continue
					elseif not sandy and not nearQuarry and floor + 3 * CELL < rowLow then
						materialX[layer], solidX[layer], liquidX[layer] =
							coreRow, FULL_ROW, ZERO_ROW
						continue
					end
					-- A cut face shows what is under the surface, in level bands.
					local stone = if (floor / CELL) % 6 == 0 then STONE_BAND else STONE
					local materialRow = table.create(TILE_CELLS, 0)
					local solidRow = table.create(TILE_CELLS, 0)
					local liquidRow = table.create(TILE_CELLS, 0)
					for cz = 1, TILE_CELLS do
						local fill = (heights[(cx - 1) * stride + cz] - floor) / CELL
						if fill > 0 then
							local surface = surfaces[cz]
							solidRow[cz] = math.min(fill, 1)
							materialRow[cz] = if fill < 2.2 or surface == BEACH
								then surface
								elseif cut[cz] then stone
								else core
						end
						if fill < 1 and floor < WorldPlan.SeaLevel then
							liquidRow[cz] =
								math.min(1, (WorldPlan.SeaLevel - SURFACE_BIAS - floor) / CELL)
						end
					end
					materialX[layer], solidX[layer], liquidX[layer] =
						materialRow, solidRow, liquidRow
				end
				solidMaterial[cx] = materialX
				solidOccupancy[cx] = solidX
				liquidOccupancy[cx] = liquidX
			end
			terrain:WriteVoxelChannels(
				Region3.new(
					Vector3.new(originX, bottom, originZ),
					Vector3.new(originX + TILE_CELLS * CELL, top, originZ + TILE_CELLS * CELL)
				),
				CELL,
				{
					SolidMaterialIndex = solidMaterial,
					SolidOccupancy = solidOccupancy,
					LiquidOccupancy = liquidOccupancy,
				} :: any
			)
			if os.clock() - sliceStartedAt > slice then
				task.wait()
				sliceStartedAt = os.clock()
				slice = sliceSeconds()
			end
		end
	end
	return os.clock() - startedAt
end

return table.freeze(TerrainSculptor)
