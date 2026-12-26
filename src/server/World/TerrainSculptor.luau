--!strict
--!native
--!optimize 2

-- Turns WorldPlan's height field into smooth terrain. Work is split into tiles
-- so the server keeps answering while the island appears.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
local GREAT_CRATER = WorldPlan.Lairs.GreatCrater
-- Past the sea bed shelf and half a tile.
local OPEN_SEA_DISTANCE = 260
local FLAT = Vector3.new(1, 0, 1)

local AIR_ROW = table.freeze(table.create(TILE_CELLS, Enum.Material.Air))
local SLATE_ROW = table.freeze(table.create(TILE_CELLS, Enum.Material.Slate))
local BASALT_ROW = table.freeze(table.create(TILE_CELLS, Enum.Material.Basalt))
local ZERO_ROW = table.freeze(table.create(TILE_CELLS, 0))
-- The dark plains of the moon are the same dust in another grey, which takes a slot of
-- their own. Concrete, which stands for them until they are written, has hard edges that
-- show as rows of dark triangles on a slope.
local DARK_DUST_SLOT = 30
local DARK_DUST = Color3.fromRGB(116, 116, 122)
-- And the sides of the small craters, where dust has slid off. Slate stands for it.
local THIN_DUST_SLOT = 29
local THIN_DUST = Color3.fromRGB(148, 147, 151)
-- What Terrain calls everything there is on the moon, by number.
local MOON_SLOTS: { [Enum.Material]: number } = table.freeze({
	[Enum.Material.Salt] = 20,
	[Enum.Material.Concrete] = DARK_DUST_SLOT,
	[Enum.Material.Slate] = THIN_DUST_SLOT,
	[Enum.Material.Rock] = 8,
	[Enum.Material.Asphalt] = 16,
	[Enum.Material.Pavement] = 22,
}) :: any
local MOON_CORE_ROW = table.freeze(table.create(TILE_CELLS, 8))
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
	return roadDistance, roadHeight, paint
end

local function configureAppearance(terrain: Terrain)
	terrain.WaterColor = Color3.fromRGB(16, 72, 92)
	terrain.WaterTransparency = 0.25
	terrain.WaterReflectance = 0.5
	terrain.WaterWaveSize = 0.18
	terrain.WaterWaveSpeed = 9
	-- Grass decoration is not scriptable; Terrain.rbxmx already turns it off.
	terrain:SetMaterialColor(Enum.Material.Grass, Color3.fromRGB(94, 122, 66))
	terrain:SetMaterialColor(Enum.Material.LeafyGrass, Color3.fromRGB(78, 108, 56))
	terrain:SetMaterialColor(Enum.Material.Ground, Color3.fromRGB(112, 96, 74))
	terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(134, 128, 120))
	terrain:SetMaterialColor(Enum.Material.Basalt, Color3.fromRGB(40, 38, 43))
	terrain:SetMaterialColor(Enum.Material.CrackedLava, Color3.fromRGB(255, 96, 24))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(206, 186, 140))
	terrain:SetMaterialColor(Enum.Material.Asphalt, Color3.fromRGB(70, 73, 78))
	terrain:SetMaterialColor(Enum.Material.Pavement, Color3.fromRGB(142, 142, 138))
	terrain:SetMaterialColor(Enum.Material.Mud, Color3.fromRGB(126, 110, 84))
	terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(226, 234, 240))
	terrain:SetMaterialColor(Enum.Material.Limestone, Color3.fromRGB(168, 152, 124))
	terrain:SetMaterialColor(Enum.Material.Sandstone, Color3.fromRGB(146, 122, 96))
	-- Only the moon has these: dust, the dark old plains, and bare rock.
	terrain:SetMaterialColor(Enum.Material.Salt, Color3.fromRGB(178, 177, 180))
	terrain:SetMaterialSlot(DARK_DUST_SLOT, Enum.Material.Salt, "", DARK_DUST)
	terrain:SetMaterialSlot(THIN_DUST_SLOT, Enum.Material.Salt, "", THIN_DUST)
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(150, 150, 151))
end

-- Sand on the flat, with old shell beds and mud in the hollows. Dark rock on anything
-- steep, and heat showing through the floor of the rift.
local function seaFloorMaterial(x: number, z: number, slope: number): Enum.Material
	local reach = WorldPlan.LairReach(RIFT, x, z)
	local rough = math.noise(x * 0.017, z * 0.017, 44.7)
	if reach < RIFT.rimRadius then
		if slope < 0.7 and math.abs(math.noise(x * 0.012, z * 0.012, 21.3)) < 0.035 then
			return Enum.Material.CrackedLava
		end
		return Enum.Material.Basalt
	end
	local steep = slope + rough * 0.35 + math.max(0, 1 - (reach - RIFT.rimRadius) / 200) * 0.5
	if steep > 0.95 then
		return Enum.Material.Basalt
	elseif steep > 0.62 then
		return Enum.Material.Slate
	elseif math.noise(x * 0.008, z * 0.008, 61.2) > 0.42 then
		return Enum.Material.Limestone
	elseif math.noise(x * 0.012, z * 0.012, 17.4) > 0.5 then
		return Enum.Material.Mud
	end
	return Enum.Material.Sand
end

local function moonMaterial(x: number, z: number, slope: number): Enum.Material
	local rough = math.noise(x * 0.017, z * 0.017, 44.7)
	local steep = slope + rough * 0.2
	if steep > 0.62 then
		-- Rock is all hard edges: right for a cliff, and a patchwork in a small crater.
		return if steep > 1
				or WorldPlan.LairReach(GREAT_CRATER, x, z) < GREAT_CRATER.outerRadius
			then Enum.Material.Rock
			else Enum.Material.Slate
	elseif
		WorldPlan.IsDarkSea(x, z)
		or WorldPlan.LairReach(GREAT_CRATER, x, z) < GREAT_CRATER.floorRadius + rough * 40
	then
		return Enum.Material.Concrete
	end
	return Enum.Material.Salt
end

local function surfaceMaterial(
	x: number,
	z: number,
	height: number,
	slope: number,
	paint: number
): Enum.Material
	if paint == PAINT_STREET then
		return Enum.Material.Asphalt
	elseif paint == PAINT_URBAN then
		return Enum.Material.Pavement
	elseif paint == PAINT_SHOULDER then
		return if deep
			then Enum.Material.Limestone
			elseif moon then Enum.Material.Concrete
			else Enum.Material.Mud
	end
	if moon then
		return moonMaterial(x, z, slope)
	end
	if deep then
		return seaFloorMaterial(x, z, slope)
	end
	local r = WorldPlan.LairReach(STORM_PEAK, x, z)
	if r < STORM_PEAK.outerRadius then
		-- Black rock that fades into the countryside, with lava in the cracks of
		-- the crater floor.
		if r < STORM_PEAK.floorRadius + 60 and slope < 0.7 then
			local crack = math.abs(math.noise(x * 0.013, z * 0.013, 33.3))
			local reach = 0.05 * math.clamp((r - 45) / 60, 0, 1)
			if crack < reach then
				return Enum.Material.CrackedLava
			end
			return Enum.Material.Basalt
		end
		local edge = 1 - r / STORM_PEAK.outerRadius
		if edge * 3.2 + math.noise(x * 0.012, z * 0.012, 27.1) > 0.42 then
			return Enum.Material.Basalt
		end
	end
	local quarry = WorldPlan.LairReach(QUARRY, x, z)
	if quarry < QUARRY.outerRadius then
		-- Bare cut stone on the faces, dust underfoot.
		if slope > 0.6 and quarry < QUARRY.rimRadius + 30 then
			return Enum.Material.Sandstone
		elseif quarry < QUARRY.rimRadius - 6 then
			return if math.noise(x * 0.022, z * 0.022, 12.6) > 0.24
				then Enum.Material.Sandstone
				else Enum.Material.Mud
		elseif
			math.noise(x * 0.016, z * 0.016, 19.8) + (QUARRY.outerRadius - quarry) / 160 > 0.4
		then
			return Enum.Material.Ground
		end
	end
	if height < 5.5 + math.noise(x * 0.03, z * 0.03, 1.3) * 3 then
		return Enum.Material.Sand
	end
	-- Green up to where grass could hold on, bare stone on the steep parts and round the
	-- tops, and snow only on the highest of them.
	local rough = math.noise(x * 0.017, z * 0.017, 44.7)
	if height > 218 + rough * 26 and slope < 1.1 then
		return Enum.Material.Snow
	end
	local steep = slope + rough * 0.3 + math.max(0, height - 120) / 150
	if steep > 1.12 then
		-- Rock turns into pink speckles from far away. Slate does not.
		return Enum.Material.Slate
	elseif steep > 1 then
		return Enum.Material.Ground
	elseif math.noise(x * 0.009, z * 0.009, 61.2) > 0.3 then
		return Enum.Material.LeafyGrass
	elseif math.noise(x * 0.014, z * 0.014, 17.4) > 0.42 then
		return Enum.Material.Ground
	end
	return Enum.Material.Grass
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
	local surfaces = table.create(TILE_CELLS, Enum.Material.Grass)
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
			-- Hills are smooth enough to sample every other cell and draw the rest
			-- between, for a quarter of the work. The quarry's steps are not.
			local nearQuarry = (Vector3.new(middleX, 0, middleZ) - QUARRY.center * FLAT).Magnitude
				< QUARRY.outerRadius + 200
			local spacing = if nearQuarry then 1 else 2
			-- What shows where a slope is too steep for its surface to cover.
			local dark = deep
				or WorldPlan.LairReach(STORM_PEAK, middleX, middleZ)
					< STORM_PEAK.outerRadius - 40
			local core = if moon
				then Enum.Material.Rock
				elseif dark then Enum.Material.Basalt
				else Enum.Material.Slate
			local coreRow: any = if moon
				then MOON_CORE_ROW
				elseif dark then BASALT_ROW
				else SLATE_ROW
			local airRow: any = if moon then ZERO_ROW else AIR_ROW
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
			-- Materials, or on the moon their numbers.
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
					local slope = math.max(
						math.abs(heights[cx * stride + cz] - height),
						math.abs(heights[(cx - 1) * stride + cz + 1] - height)
					) / CELL
					local x = originX + (cx - 1) * CELL + 2
					local z = originZ + (cz - 1) * CELL + 2
					local paintValue = buffer.readu8(paint, cellIndex(x, z) or 0)
					local surface = surfaceMaterial(x, z, height, slope, paintValue)
					surfaces[cz] = surface
					cut[cz] = nearQuarry
						and WorldPlan.LairReach(QUARRY, x, z) < QUARRY.rimRadius + 30
					sandy = sandy or (surface == Enum.Material.Sand and not deep)
				end
				local materialX = table.create(layers) :: { any }
				local solidX = table.create(layers)
				local liquidX = table.create(layers)
				for layer = 1, layers do
					local floor = bottom + (layer - 1) * CELL
					-- Mountains are mostly rows of nothing but air or nothing but
					-- rock, and every one of those can be the same table.
					if floor >= rowHigh and floor >= WorldPlan.SeaLevel then
						materialX[layer], solidX[layer], liquidX[layer] = airRow, ZERO_ROW, ZERO_ROW
						continue
					elseif not sandy and not nearQuarry and floor + 3 * CELL < rowLow then
						materialX[layer], solidX[layer], liquidX[layer] =
							coreRow, FULL_ROW, ZERO_ROW
						continue
					end
					-- A cut face shows what is under the surface, in level bands.
					local stone = if (floor / CELL) % 6 == 0
						then Enum.Material.Limestone
						else Enum.Material.Sandstone
					local materialRow =
						table.create(TILE_CELLS, if moon then 0 else Enum.Material.Air) :: { any }
					local solidRow = table.create(TILE_CELLS, 0)
					local liquidRow = table.create(TILE_CELLS, 0)
					for cz = 1, TILE_CELLS do
						local fill = (heights[(cx - 1) * stride + cz] - floor) / CELL
						if fill > 0 then
							local surface = surfaces[cz]
							solidRow[cz] = math.min(fill, 1)
							local material = if fill < 2.2
									or (surface == Enum.Material.Sand and not deep)
								then surface
								elseif cut[cz] then stone
								else core
							materialRow[cz] = if moon then MOON_SLOTS[material] else material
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
					[if moon then "SolidMaterialIndex" else "SolidMaterial"] = solidMaterial,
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
