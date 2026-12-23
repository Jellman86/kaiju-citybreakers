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
local TILE_CELLS = 64
local HALF = WorldPlan.HalfExtent
local CELLS = HALF * 2 / CELL
local HIGHWAY_BLEND = 92
local NO_ROAD = 1e6

local PAINT_NONE, PAINT_STREET, PAINT_URBAN, PAINT_GREEN = 0, 1, 2, 3

local function cellIndex(x: number, z: number): number?
	local cx = math.floor((x + HALF) / CELL)
	local cz = math.floor((z + HALF) / CELL)
	if cx < 0 or cz < 0 or cx >= CELLS or cz >= CELLS then
		return nil
	end
	return cz * CELLS + cx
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

	for _, block in plan.blocks do
		local value = if block.kind == "Suburb" or block.kind == "Park"
			then PAINT_GREEN
			else PAINT_URBAN
		local a = (block.corners[1] + block.corners[4]) / 2
		local b = (block.corners[2] + block.corners[3]) / 2
		local reach = (block.corners[4] - block.corners[1]).Magnitude / 2
		stampSegment(a, b, reach, function(index)
			if buffer.readu8(paint, index) == PAINT_NONE then
				buffer.writeu8(paint, index, value)
			end
		end)
	end
	for _, street in plan.streets do
		stampSegment(street.from, street.to, street.halfWidth + 3, function(index)
			buffer.writeu8(paint, index, PAINT_STREET)
		end)
	end
	for _, highway in plan.highways do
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
				if distance <= highway.halfWidth then
					buffer.writeu8(paint, cell, PAINT_STREET)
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
	terrain:SetMaterialColor(Enum.Material.Rock, Color3.fromRGB(104, 100, 96))
	terrain:SetMaterialColor(Enum.Material.Slate, Color3.fromRGB(92, 94, 100))
	terrain:SetMaterialColor(Enum.Material.Basalt, Color3.fromRGB(58, 60, 68))
	terrain:SetMaterialColor(Enum.Material.Sand, Color3.fromRGB(206, 186, 140))
	terrain:SetMaterialColor(Enum.Material.Asphalt, Color3.fromRGB(70, 73, 78))
	terrain:SetMaterialColor(Enum.Material.Pavement, Color3.fromRGB(142, 142, 138))
	terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(226, 234, 240))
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
	end
	if height < 5.5 + math.noise(x * 0.03, z * 0.03, 1.3) * 3 then
		local r = math.sqrt(x * x + z * z)
		return if r < 420 then Enum.Material.Basalt else Enum.Material.Sand
	end
	if slope > 1.05 then
		return Enum.Material.Rock
	elseif slope > 0.72 then
		return Enum.Material.Slate
	elseif height > 172 + math.noise(x * 0.02, z * 0.02, 8.8) * 30 then
		return Enum.Material.Snow
	elseif math.noise(x * 0.009, z * 0.009, 61.2) > 0.3 then
		return Enum.Material.LeafyGrass
	elseif math.noise(x * 0.014, z * 0.014, 17.4) > 0.42 then
		return Enum.Material.Ground
	end
	return Enum.Material.Grass
end

function TerrainSculptor.Build(terrain: Terrain, plan: WorldPlan.Plan): number
	local startedAt = os.clock()
	terrain:Clear()
	configureAppearance(terrain)
	local roadDistance, roadHeight, paint = stampRoads(plan)
	task.wait()

	local tiles = CELLS / TILE_CELLS
	local stride = TILE_CELLS + 1
	local heights = table.create(stride * stride, 0)
	local sliceStartedAt = os.clock()

	for tileX = 0, tiles - 1 do
		for tileZ = 0, tiles - 1 do
			local originX = -HALF + tileX * TILE_CELLS * CELL
			local originZ = -HALF + tileZ * TILE_CELLS * CELL
			local lowest, highest = math.huge, -math.huge
			for cx = 0, TILE_CELLS do
				for cz = 0, TILE_CELLS do
					local x = originX + cx * CELL + 2
					local z = originZ + cz * CELL + 2
					local height = WorldPlan.BaseHeight(x, z)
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

			-- Three cells of crust are enough to look solid from every playable angle.
			local bottom = math.floor((lowest - 14) / CELL) * CELL
			local top = math.max(math.ceil((highest + 1) / CELL) * CELL, CELL)
			local layers = (top - bottom) / CELL
			local solidMaterial = table.create(TILE_CELLS)
			local solidOccupancy = table.create(TILE_CELLS)
			local liquidOccupancy = table.create(TILE_CELLS)
			for cx = 1, TILE_CELLS do
				local materialX = table.create(layers)
				local solidX = table.create(layers)
				local liquidX = table.create(layers)
				for layer = 1, layers do
					materialX[layer] = table.create(TILE_CELLS, Enum.Material.Air)
					solidX[layer] = table.create(TILE_CELLS, 0)
					liquidX[layer] = table.create(TILE_CELLS, 0)
				end
				for cz = 1, TILE_CELLS do
					local height = heights[(cx - 1) * stride + cz]
					local slope = math.max(
						math.abs(heights[cx * stride + cz] - height),
						math.abs(heights[(cx - 1) * stride + cz + 1] - height)
					) / CELL
					local x = originX + (cx - 1) * CELL + 2
					local z = originZ + (cz - 1) * CELL + 2
					local paintValue = buffer.readu8(paint, cellIndex(x, z) or 0)
					local surface = surfaceMaterial(x, z, height, slope, paintValue)
					local under = if surface == Enum.Material.Sand
						then Enum.Material.Sand
						else Enum.Material.Rock
					for layer = 1, layers do
						local floor = bottom + (layer - 1) * CELL
						local fill = (height - floor) / CELL
						if fill > 0 then
							solidX[layer][cz] = math.min(fill, 1)
							materialX[layer][cz] = if fill < 2.2 then surface else under
						end
						if fill < 1 and floor < WorldPlan.SeaLevel then
							liquidX[layer][cz] =
								math.min(1, (WorldPlan.SeaLevel - SURFACE_BIAS - floor) / CELL)
						end
					end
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
					SolidMaterial = solidMaterial,
					SolidOccupancy = solidOccupancy,
					LiquidOccupancy = liquidOccupancy,
				} :: any
			)
			if os.clock() - sliceStartedAt > 0.03 then
				task.wait()
				sliceStartedAt = os.clock()
			end
		end
	end
	return os.clock() - startedAt
end

return table.freeze(TerrainSculptor)
