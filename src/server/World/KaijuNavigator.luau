--!strict
--!native
--!optimize 2

-- Finds a route a hundred-foot animal would take: around mountains and deep
-- water, down wide streets and highways where it can, through buildings where
-- it must. Roblox's pathfinder is built for people and rejects both this size
-- and this distance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type BuildingPlan = WorldPlan.BuildingPlan

type IndexedBuilding = {
	building: BuildingPlan,
	cells: { number },
}

local CELL = 36
-- Deeper than this and even a kaiju would be swimming.
local WADING_DEPTH = -14
local BUILDING_COST = 5
-- Mild discount on streets and highways so the kaiju naturally favours open lanes.
local ROAD_COST_MULTIPLIER = 0.78
-- A bridge is no road for something wider than it is: a kaiju wades the river beside it.
local BRIDGE_COST = 4
local BRIDGE_ROOM = 34
local SMOOTH_LOOKAHEAD = 6
-- About a third of the island; the longest walk between two cities needs less.
local MAX_VISITED = 20000

local NEIGHBOURS = {
	{ 1, 0, 1 },
	{ -1, 0, 1 },
	{ 0, 1, 1 },
	{ 0, -1, 1 },
	{ 1, 1, 1.4142 },
	{ 1, -1, 1.4142 },
	{ -1, 1, 1.4142 },
	{ -1, -1, 1.4142 },
}

local KaijuNavigator = {}
KaijuNavigator.__index = KaijuNavigator

-- One of these for each region. Columns run east from `west`, rows south from `north`.
function KaijuNavigator.new(region: WorldPlan.Region)
	local columns = math.floor(region.halfExtent * 2 / CELL)
	local self = setmetatable({}, KaijuNavigator)
	self._region = region
	self._columns = columns
	self._west = region.originX - region.halfExtent + CELL / 2
	self._north = -region.halfExtent + CELL / 2
	self._heights = table.create(columns * columns, 0) :: { number }
	self._roads = table.create(columns * columns, false) :: { boolean }
	self._bridges = {} :: { [number]: boolean }
	self._buildingIndex = {} :: { IndexedBuilding }
	self._ready = false
	return self
end

function KaijuNavigator:_cellOf(position: Vector3): (number, number)
	local last = self._columns - 1
	local column = math.clamp(math.round((position.X - self._west) / CELL), 0, last)
	local row = math.clamp(math.round((position.Z - self._north) / CELL), 0, last)
	return column, row
end

function KaijuNavigator:_markSegment(from: Vector3, to: Vector3)
	local roads: { boolean } = self._roads
	local dx = to.X - from.X
	local dz = to.Z - from.Z
	local length = math.sqrt(dx * dx + dz * dz)
	local steps = math.max(1, math.ceil(length / (CELL * 0.6)))
	for step = 0, steps do
		local t = step / steps
		local col, row = self:_cellOf(Vector3.new(from.X + dx * t, 0, from.Z + dz * t))
		roads[row * self._columns + col + 1] = true
	end
end

function KaijuNavigator:_markBridge(at: Vector3, reach: number)
	local minColumn, minRow = self:_cellOf(at - Vector3.new(reach, 0, reach))
	local maxColumn, maxRow = self:_cellOf(at + Vector3.new(reach, 0, reach))
	for row = minRow, maxRow do
		for column = minColumn, maxColumn do
			local dx = self._west + column * CELL - at.X
			local dz = self._north + row * CELL - at.Z
			if dx * dx + dz * dz < reach * reach then
				self._bridges[row * self._columns + column + 1] = true
			end
		end
	end
end

-- Samples the ground once, a few rows per frame, and pre-indexes streets and buildings.
function KaijuNavigator:Prepare()
	if self._ready then
		return
	end
	local columns, west, north = self._columns, self._west, self._north
	local function isHere(position: Vector3): boolean
		return WorldPlan.RegionAt(position.X) == self._region
	end
	for row = 0, columns - 1 do
		for column = 0, columns - 1 do
			self._heights[row * columns + column + 1] =
				WorldPlan.BaseHeight(west + column * CELL, north + row * CELL)
		end
		if row % 8 == 7 then
			task.wait()
		end
	end

	local plan = WorldPlan.Get()
	for _, street in plan.streets do
		if isHere(street.from) then
			self:_markSegment(street.from, street.to)
		end
	end
	for _, highway in plan.highways do
		if not isHere(highway.points[1].position) then
			continue
		end
		for index = 2, #highway.points do
			self:_markSegment(highway.points[index - 1].position, highway.points[index].position)
		end
		for _, point in highway.points do
			if point.bridge then
				self:_markBridge(point.position, highway.halfWidth + BRIDGE_ROOM)
			end
		end
	end
	task.wait()

	-- Pre-index non-crushable building footprints so per-path cost fills stay fast.
	local buildingIndex = {} :: { IndexedBuilding }
	for _, building in plan.buildings do
		if not building.crushable and isHere(building.cframe.Position) then
			local reach = math.max(building.size.X, building.size.Z) * 0.5
			local position = building.cframe.Position
			local minColumn, minRow = self:_cellOf(position - Vector3.new(reach, 0, reach))
			local maxColumn, maxRow = self:_cellOf(position + Vector3.new(reach, 0, reach))
			local cells = {} :: { number }
			for row = minRow, maxRow do
				for column = minColumn, maxColumn do
					table.insert(cells, row * columns + column + 1)
				end
			end
			table.insert(buildingIndex, {
				building = building,
				cells = cells,
			})
		end
	end
	self._buildingIndex = buildingIndex
	self._ready = true
end

function KaijuNavigator:IsReady(): boolean
	return self._ready
end

function KaijuNavigator:_buildingCosts(isStanding: (BuildingPlan) -> boolean): { [number]: number }
	local costs = {} :: { [number]: number }
	for index in self._bridges do
		costs[index] = BRIDGE_COST
	end
	for _, entry in self._buildingIndex do
		if isStanding(entry.building) then
			for _, index in entry.cells do
				costs[index] = BUILDING_COST
			end
		end
	end
	return costs
end

-- Checks whether a straight line between two grid cells stays dry, gentle, and
-- clear of standing buildings so the kaiju can stride smoothly instead of zigzagging.
function KaijuNavigator:_lineClear(
	fromIndex: number,
	toIndex: number,
	costs: { [number]: number }
): boolean
	local heights: { number } = self._heights
	local COLUMNS: number = self._columns
	local c0 = (fromIndex - 1) % COLUMNS
	local r0 = (fromIndex - 1) // COLUMNS
	local c1 = (toIndex - 1) % COLUMNS
	local r1 = (toIndex - 1) // COLUMNS
	local dc = c1 - c0
	local dr = r1 - r0
	local steps = math.max(math.abs(dc), math.abs(dr))
	if steps <= 1 then
		return true
	end
	local prevHeight = heights[fromIndex]
	for step = 1, steps - 1 do
		local t = step / steps
		local col = math.round(c0 + dc * t)
		local row = math.round(r0 + dr * t)
		local idx = row * COLUMNS + col + 1
		local h = heights[idx]
		if h < WADING_DEPTH or costs[idx] ~= nil or math.abs(h - prevHeight) > 16 then
			return false
		end
		prevHeight = h
	end
	return true
end

-- A* over the sampled grid. Returns smoothed points on the ground, or a straight
-- line if the search fails, because the kaiju can always just push through.
function KaijuNavigator:FindPath(
	from: Vector3,
	to: Vector3,
	isStanding: (BuildingPlan) -> boolean
): { Vector3 }
	if not self._ready then
		return { to }
	end
	local heights: { number } = self._heights
	local roads: { boolean } = self._roads
	local COLUMNS: number = self._columns
	local function cellIndex(column: number, row: number): number
		return row * COLUMNS + column + 1
	end
	local costs = self:_buildingCosts(isStanding)
	local startColumn, startRow = self:_cellOf(from)
	local goalColumn, goalRow = self:_cellOf(to)
	local startIndex = cellIndex(startColumn, startRow)
	local goalIndex = cellIndex(goalColumn, goalRow)

	local best = { [startIndex] = 0 } :: { [number]: number }
	local cameFrom = {} :: { [number]: number }
	local closed = {} :: { [number]: boolean }
	local heapIndex, heapScore = { startIndex }, { 0 }
	local size = 1

	local function push(index: number, score: number)
		size += 1
		local child = size
		while child > 1 do
			local parent = child // 2
			if heapScore[parent] <= score then
				break
			end
			heapIndex[child], heapScore[child] = heapIndex[parent], heapScore[parent]
			child = parent
		end
		heapIndex[child], heapScore[child] = index, score
	end
	local function pop(): number
		local top = heapIndex[1]
		local lastIndex, lastScore = heapIndex[size], heapScore[size]
		size -= 1
		local parent = 1
		while true do
			local child = parent * 2
			if child > size then
				break
			end
			if child < size and heapScore[child + 1] < heapScore[child] then
				child += 1
			end
			if heapScore[child] >= lastScore then
				break
			end
			heapIndex[parent], heapScore[parent] = heapIndex[child], heapScore[child]
			parent = child
		end
		heapIndex[parent], heapScore[parent] = lastIndex, lastScore
		return top
	end

	-- Something flying over open water cannot be walked to, and finding that out
	-- the long way means visiting the whole island.
	local reachable = heights[goalIndex] >= WADING_DEPTH
	for _, step in NEIGHBOURS do
		local column, row = goalColumn + step[1], goalRow + step[2]
		if column >= 0 and row >= 0 and column < COLUMNS and row < COLUMNS then
			reachable = reachable or heights[cellIndex(column, row)] >= WADING_DEPTH
		end
	end
	if not reachable then
		return { to }
	end

	local found = false
	local visited = 0
	while size > 0 and visited < MAX_VISITED do
		local current = pop()
		if current == goalIndex then
			found = true
			break
		end
		if closed[current] then
			continue
		end
		closed[current] = true
		visited += 1
		local column = (current - 1) % COLUMNS
		local row = (current - 1) // COLUMNS
		local height = heights[current]
		for _, step in NEIGHBOURS do
			local nextColumn, nextRow = column + step[1], row + step[2]
			if nextColumn < 0 or nextRow < 0 or nextColumn >= COLUMNS or nextRow >= COLUMNS then
				continue
			end
			local index = cellIndex(nextColumn, nextRow)
			local nextHeight = heights[index]
			if closed[index] or (nextHeight < WADING_DEPTH and index ~= goalIndex) then
				continue
			end
			local climb = (nextHeight - height) / 14
			local buildingPenalty = costs[index] or 0
			local roadDiscount = if buildingPenalty == 0 and roads[index]
				then ROAD_COST_MULTIPLIER
				else 1
			local cost = step[3] * (1 + climb * climb + buildingPenalty) * roadDiscount
			if nextHeight < -4 then
				cost *= 1.6
			end
			local total = best[current] + cost
			if not best[index] or total < best[index] then
				best[index] = total
				cameFrom[index] = current
				local dx, dz = nextColumn - goalColumn, nextRow - goalRow
				-- Heuristic scaled by ROAD_COST_MULTIPLIER so A* stays admissible.
				push(index, total + math.sqrt(dx * dx + dz * dz) * ROAD_COST_MULTIPLIER)
			end
		end
	end
	if not found then
		return { to }
	end

	local reversedCells = {} :: { number }
	local cursor = cameFrom[goalIndex]
	while cursor and cursor ~= startIndex do
		table.insert(reversedCells, cursor)
		cursor = cameFrom[cursor]
	end
	local cells = table.create(#reversedCells) :: { number }
	for index = #reversedCells, 1, -1 do
		table.insert(cells, reversedCells[index])
	end

	-- Greedy short-horizon string-pulling removes stair-stepping along streets.
	local path = {} :: { Vector3 }
	local i = 1
	local count = #cells
	while i <= count do
		local idx = cells[i]
		local column = (idx - 1) % COLUMNS
		local row = (idx - 1) // COLUMNS
		table.insert(
			path,
			Vector3.new(self._west + column * CELL, heights[idx], self._north + row * CELL)
		)
		local nextI = i + 1
		local limit = math.min(count, i + SMOOTH_LOOKAHEAD)
		for probe = limit, i + 2, -1 do
			if self:_lineClear(idx, cells[probe], costs) then
				nextI = probe
				break
			end
		end
		i = nextI
	end
	table.insert(path, to)
	return path
end

return table.freeze(KaijuNavigator)
