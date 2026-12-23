--!strict
--!native
--!optimize 2

-- Finds a route a hundred-foot animal would take: around mountains and deep
-- water, down streets where it can, through buildings where it must. Roblox's
-- pathfinder is built for people and rejects both this size and this distance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type BuildingPlan = WorldPlan.BuildingPlan

local CELL = 36
local COLUMNS = math.floor(WorldPlan.HalfExtent * 2 / CELL)
local ORIGIN = -WorldPlan.HalfExtent + CELL / 2
-- Deeper than this and even a kaiju would be swimming.
local WADING_DEPTH = -14
local BUILDING_COST = 5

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

local function cellOf(position: Vector3): (number, number)
	local column = math.clamp(math.round((position.X - ORIGIN) / CELL), 0, COLUMNS - 1)
	local row = math.clamp(math.round((position.Z - ORIGIN) / CELL), 0, COLUMNS - 1)
	return column, row
end

function KaijuNavigator.new()
	local self = setmetatable({}, KaijuNavigator)
	self._heights = table.create(COLUMNS * COLUMNS, 0) :: { number }
	self._ready = false
	return self
end

-- Samples the island once, a few rows per frame.
function KaijuNavigator:Prepare()
	if self._ready then
		return
	end
	for row = 0, COLUMNS - 1 do
		for column = 0, COLUMNS - 1 do
			self._heights[row * COLUMNS + column + 1] =
				WorldPlan.BaseHeight(ORIGIN + column * CELL, ORIGIN + row * CELL)
		end
		if row % 8 == 7 then
			task.wait()
		end
	end
	self._ready = true
end

function KaijuNavigator:IsReady(): boolean
	return self._ready
end

function KaijuNavigator:_buildingCosts(isStanding: (BuildingPlan) -> boolean): { [number]: number }
	local costs = {} :: { [number]: number }
	for _, building in WorldPlan.Get().buildings do
		if not building.crushable and isStanding(building) then
			local reach = math.max(building.size.X, building.size.Z) * 0.5
			local position = building.cframe.Position
			local minColumn, minRow = cellOf(position - Vector3.new(reach, 0, reach))
			local maxColumn, maxRow = cellOf(position + Vector3.new(reach, 0, reach))
			for row = minRow, maxRow do
				for column = minColumn, maxColumn do
					costs[row * COLUMNS + column + 1] = BUILDING_COST
				end
			end
		end
	end
	return costs
end

-- A* over the sampled grid. Returns points on the ground, or a straight line if
-- the search fails, because the kaiju can always just push through.
function KaijuNavigator:FindPath(
	from: Vector3,
	to: Vector3,
	isStanding: (BuildingPlan) -> boolean
): { Vector3 }
	if not self._ready then
		return { to }
	end
	local heights: { number } = self._heights
	local costs = self:_buildingCosts(isStanding)
	local startColumn, startRow = cellOf(from)
	local goalColumn, goalRow = cellOf(to)
	local startIndex = startRow * COLUMNS + startColumn + 1
	local goalIndex = goalRow * COLUMNS + goalColumn + 1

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

	local found = false
	while size > 0 do
		local current = pop()
		if current == goalIndex then
			found = true
			break
		end
		if closed[current] then
			continue
		end
		closed[current] = true
		local column = (current - 1) % COLUMNS
		local row = (current - 1) // COLUMNS
		local height = heights[current]
		for _, step in NEIGHBOURS do
			local nextColumn, nextRow = column + step[1], row + step[2]
			if nextColumn < 0 or nextRow < 0 or nextColumn >= COLUMNS or nextRow >= COLUMNS then
				continue
			end
			local index = nextRow * COLUMNS + nextColumn + 1
			local nextHeight = heights[index]
			if closed[index] or (nextHeight < WADING_DEPTH and index ~= goalIndex) then
				continue
			end
			local climb = (nextHeight - height) / 14
			local cost = step[3] * (1 + climb * climb + (costs[index] or 0))
			if nextHeight < -4 then
				cost *= 1.6
			end
			local total = best[current] + cost
			if not best[index] or total < best[index] then
				best[index] = total
				cameFrom[index] = current
				local dx, dz = nextColumn - goalColumn, nextRow - goalRow
				push(index, total + math.sqrt(dx * dx + dz * dz))
			end
		end
	end
	if not found then
		return { to }
	end

	local reversed = { to }
	local cursor = cameFrom[goalIndex]
	while cursor and cursor ~= startIndex do
		local column = (cursor - 1) % COLUMNS
		local row = (cursor - 1) // COLUMNS
		table.insert(
			reversed,
			Vector3.new(ORIGIN + column * CELL, heights[cursor], ORIGIN + row * CELL)
		)
		cursor = cameFrom[cursor]
	end
	local path = table.create(#reversed) :: { Vector3 }
	for index = #reversed, 1, -1 do
		table.insert(path, reversed[index])
	end
	return path
end

return table.freeze(KaijuNavigator)
