--!strict

-- Finds the way by road between any two places on the island: city and town
-- streets joined to the highways. Junctions with a gun on them are left out, so
-- tanks go round the block instead of through the emplacement.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

-- A highway point this close to a junction is the same crossing.
local JOIN_DISTANCE = 34
-- Highways stop at the edge of a settlement; this reaches the nearest street.
local END_JOIN_DISTANCE = 170
-- How far from the middle of a street still counts as being on it.
local STREET_REACH = 28

type Node = { position: Vector3, links: { { to: number, cost: number } } }

local RoadNavigator = {}

local nodes: { Node }? = nil
-- Where every node is, as bare numbers: there are thousands of them, and each search for
-- the nearest one goes through the lot.
local acrossOf = {} :: { number }
local alongOf = {} :: { number }

local function flatDistance(a: Vector3, b: Vector3): number
	local dx, dz = a.X - b.X, a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

-- The nodes sorted into squares, so that building the map never compares two that are
-- nowhere near each other.
local CELL = END_JOIN_DISTANCE

type Cells = { [number]: { number } }

local function cellOf(x: number, z: number): number
	return math.floor(x / CELL) * 4096 + math.floor(z / CELL)
end

local function around(cells: Cells, position: Vector3): { number }
	local found = {} :: { number }
	for x = -1, 1 do
		for z = -1, 1 do
			for _, index in cells[cellOf(position.X + x * CELL, position.Z + z * CELL)] or {} do
				table.insert(found, index)
			end
		end
	end
	-- In the order they were made, so that of two as near the first one wins.
	table.sort(found)
	return found
end

local function build(): { Node }
	local plan = WorldPlan.Get()
	local built = {} :: { Node }
	local function add(position: Vector3): number
		table.insert(built, { position = position, links = {} })
		return #built
	end
	local function link(a: number, b: number)
		local cost = flatDistance(built[a].position, built[b].position)
		table.insert(built[a].links, { to = b, cost = cost })
		table.insert(built[b].links, { to = a, cost = cost })
	end

	local blocked = {} :: { [string]: boolean }
	for _, junction in plan.junctions do
		if junction.gun then
			blocked[`{junction.cityId}:{junction.key}`] = true
		end
	end
	local streetNodes = {} :: { [string]: number }
	local function streetNode(cityId: string, key: number, position: Vector3): number?
		local id = `{cityId}:{key}`
		if blocked[id] then
			return nil
		end
		if not streetNodes[id] then
			streetNodes[id] = add(position)
		end
		return streetNodes[id]
	end
	for _, street in plan.streets do
		local from = streetNode(street.cityId, street.fromKey, street.from)
		local to = streetNode(street.cityId, street.toKey, street.to)
		if from and to then
			link(from, to)
		end
	end
	local streets = {} :: Cells
	for index, node in built do
		local cell = cellOf(node.position.X, node.position.Z)
		streets[cell] = streets[cell] or {}
		table.insert(streets[cell], index)
	end

	local function joinNear(node: number, reach: number, everyone: boolean)
		local best, bestDistance = 0, reach
		for _, other in around(streets, built[node].position) do
			local distance = flatDistance(built[other].position, built[node].position)
			if distance <= reach then
				if everyone then
					link(node, other)
				elseif distance < bestDistance then
					best, bestDistance = other, distance
				end
			end
		end
		if best > 0 then
			link(node, best)
		end
	end
	local highwayNodes = {} :: { { number } }
	local highwayCells = {} :: { Cells }
	for _, highway in plan.highways do
		local run = {} :: { number }
		for index, point in highway.points do
			local node = add(point.position)
			if index > 1 then
				link(run[#run], node)
			end
			table.insert(run, node)
		end
		for index, node in run do
			local isEnd = index == 1 or index == #run
			joinNear(node, if isEnd then END_JOIN_DISTANCE else JOIN_DISTANCE, not isEnd)
		end
		table.insert(highwayNodes, run)
		local cells = {} :: Cells
		for _, node in run do
			local cell = cellOf(built[node].position.X, built[node].position.Z)
			cells[cell] = cells[cell] or {}
			table.insert(cells[cell], node)
		end
		table.insert(highwayCells, cells)
	end
	-- Two highways that meet in the open.
	for index, run in highwayNodes do
		for otherIndex = index + 1, #highwayNodes do
			local bestA, bestB, bestDistance = 0, 0, JOIN_DISTANCE
			for _, a in run do
				for _, b in around(highwayCells[otherIndex], built[a].position) do
					local distance = flatDistance(built[a].position, built[b].position)
					if distance < bestDistance then
						bestA, bestB, bestDistance = a, b, distance
					end
				end
			end
			if bestA > 0 then
				link(bestA, bestB)
			end
		end
	end
	for index, node in built do
		acrossOf[index], alongOf[index] = node.position.X, node.position.Z
	end
	return built
end

local function getNodes(): { Node }
	local ready = nodes
	if not ready then
		ready = build()
		nodes = ready
	end
	return ready :: { Node }
end

local function nearest(graph: { Node }, position: Vector3): number
	local best, bestSquare = 1, math.huge
	local x, z = position.X, position.Z
	for index, across in acrossOf do
		local dx, dz = across - x, alongOf[index] - z
		local square = dx * dx + dz * dz
		if square < bestSquare and #graph[index].links > 0 then
			best, bestSquare = index, square
		end
	end
	return best
end

function RoadNavigator.NodeCount(): number
	return #getNodes()
end

-- Connected road junctions within a horizontal ring around `center`, sorted so
-- candidates closest to the middle of the ring come first.
function RoadNavigator.NodesNear(
	center: Vector3,
	minRadius: number,
	maxRadius: number,
	maxResults: number?
): { Vector3 }
	local graph = getNodes()
	local mid = (minRadius + maxRadius) * 0.5
	local found: { { pos: Vector3, err: number } } = {}
	for _, node in graph do
		if #node.links > 0 then
			local d = flatDistance(node.position, center)
			if d >= minRadius and d <= maxRadius then
				table.insert(found, { pos = node.position, err = math.abs(d - mid) })
			end
		end
	end
	table.sort(found, function(a, b)
		return a.err < b.err
	end)
	local cap = math.min(#found, maxResults or 18)
	local result = table.create(cap) :: { Vector3 }
	for index = 1, cap do
		result[index] = found[index].pos
	end
	return result
end

-- The junctions a vehicle at `from` can drive straight to: the nearest one, and
-- the far end of any street it is already on.
function RoadNavigator.Exits(from: Vector3): { { index: number, cost: number } }
	local graph = getNodes()
	local first = nearest(graph, from)
	local origin = graph[first].position
	local exits = { { index = first, cost = flatDistance(origin, from) } }
	for _, edge in graph[first].links do
		local finish = graph[edge.to].position
		local alongX, alongZ = finish.X - origin.X, finish.Z - origin.Z
		local length = math.sqrt(alongX * alongX + alongZ * alongZ)
		if length > 1 then
			local offX, offZ = from.X - origin.X, from.Z - origin.Z
			local along = (offX * alongX + offZ * alongZ) / length
			local aside = math.abs(offX * alongZ - offZ * alongX) / length
			if along > 0 and aside < STREET_REACH then
				table.insert(exits, { index = edge.to, cost = flatDistance(finish, from) })
			end
		end
	end
	return exits
end

function RoadNavigator.Graph(): { Node }
	return getNodes()
end

-- Points along the road from the one nearest `from` to the one nearest `to`.
function RoadNavigator.Route(from: Vector3, to: Vector3): { Vector3 }
	local graph = getNodes()
	local start, goal = nearest(graph, from), nearest(graph, to)
	local goalX, goalZ = acrossOf[goal], alongOf[goal]
	local best = { [start] = 0 } :: { [number]: number }
	-- What it has cost so far, and what is left as the crow flies.
	local scores = {} :: { [number]: number }
	local function score(index: number)
		local dx, dz = acrossOf[index] - goalX, alongOf[index] - goalZ
		scores[index] = best[index] + math.sqrt(dx * dx + dz * dz)
	end
	score(start)
	local cameFrom = {} :: { [number]: number }
	local closed = {} :: { [number]: boolean }
	-- A small open list: it stays in the tens, so a scan beats keeping a heap.
	local open = { start } :: { number }
	while #open > 0 do
		local pick, pickScore = 1, math.huge
		for slot, index in open do
			if scores[index] < pickScore then
				pick, pickScore = slot, scores[index]
			end
		end
		local current = open[pick]
		open[pick] = open[#open]
		table.remove(open)
		if current == goal then
			break
		end
		if closed[current] then
			continue
		end
		closed[current] = true
		for _, edge in graph[current].links do
			local total = best[current] + edge.cost
			if not closed[edge.to] and (not best[edge.to] or total < best[edge.to]) then
				best[edge.to] = total
				cameFrom[edge.to] = current
				score(edge.to)
				table.insert(open, edge.to)
			end
		end
	end
	local route = {} :: { Vector3 }
	local cursor: number? = if cameFrom[goal] then goal else start
	while cursor do
		table.insert(route, 1, graph[cursor].position)
		cursor = cameFrom[cursor]
	end
	-- Already part of the way along the first stretch: do not turn back for it.
	if #route >= 2 and flatDistance(from, route[2]) < flatDistance(route[1], route[2]) then
		table.remove(route, 1)
	end
	return route
end

return table.freeze(RoadNavigator)
