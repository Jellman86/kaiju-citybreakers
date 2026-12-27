--!strict

-- Writes down what the shape of the land has to leave room for: cities, towns, lairs, wild
-- places, roads, the river and the coast. tools/landform/sculpt.cpp reads it.
-- Run in Lune from the root of the repository: lune run tools/landform/export.luau <folder>

local fs = require("@lune/fs")
local process = require("@lune/process")

local folder = process.args[1] or "landform"
local WorldPlan = require("../../tests/lune/support/plan")()

local plan = WorldPlan.Get()
local lines = {} :: { string }
local function say(...: any)
	local words = {}
	for _, word in { ... } do
		table.insert(words, if type(word) == "number" then string.format("%.3f", word) else word)
	end
	table.insert(lines, table.concat(words, " "))
end
for _, city in plan.cities do
	say("city", city.region, city.center.X, city.center.Z, city.radius, city.center.Y)
end
for _, town in plan.towns do
	say("town", town.region, town.center.X, town.center.Z, town.radius, town.center.Y)
end
for _, lair in WorldPlan.Lairs do
	say("lair", lair.region, lair.center.X, lair.center.Z, lair.outerRadius, lair.center.Y)
end
for _, place in WorldPlan.WildPlaces do
	say("wild", place.region, place.center.X, place.center.Z, place.clear, place.center.Y)
end
for _, highway in plan.highways do
	for index = 3, #highway.points, 2 do
		local a, b = highway.points[index - 2].position, highway.points[index].position
		say("road", WorldPlan.RegionAt(a.X).id, a.X, a.Z, b.X, b.Z)
	end
end
fs.writeFile(`{folder}/plan.txt`, table.concat(lines, "\n") .. "\n")

-- How far each place is from the edge of the map, and from the river.
local STEP = 16
for _, region in WorldPlan.Regions do
	local count = region.halfExtent * 2 / STEP
	local coast = buffer.create(count * count * 4)
	local river = buffer.create(count * count * 4)
	for row = 0, count - 1 do
		for column = 0, count - 1 do
			local x = region.originX - region.halfExtent + (column + 0.5) * STEP
			local z = -region.halfExtent + (row + 0.5) * STEP
			local at = (row * count + column) * 4
			buffer.writef32(coast, at, WorldPlan.CoastDistance(x, z))
			buffer.writef32(river, at, math.min(WorldPlan.RiverDistance(x, z), 1e6))
		end
	end
	fs.writeFile(`{folder}/{region.id}.coast`, coast)
	fs.writeFile(`{folder}/{region.id}.river`, river)
	print(region.id, count)
end
