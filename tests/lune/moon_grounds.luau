--!strict

-- What stands between the streets and the glass in the cities of the moon (MoonGrounds):
-- that it keeps out of everybody's way, and is not more than an iPad can draw.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/moon_grounds.luau

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local loadGrounds = require("./support/moon_grounds")

local WorldPlan = require("./support/plan")()
local MoonGrounds = loadGrounds(WorldPlan)
local Vector3 = roblox.Vector3

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

-- Parts near the camera, and lights in one city.
local MOST_PARTS, MOST_LIGHTS = 350, 12
-- A promenade's edge may touch the pavement of a street, but no more than that.
local TOUCH = -0.5

local plan = WorldPlan.Get()
local cities = WorldPlan.CitiesOf(WorldPlan.Moon.id)

local models: { [string]: any } = {}
for _, file in { "src/world/Props.rbxm" } do
	for _, root in roblox.deserializeModel(fs.readFile(file)) do
		models[root.Name] = root
		for _, child in root:GetDescendants() do
			models[child.Name] = child
		end
	end
end
-- About how big the trees and the cargo are (PropKit).
local KIT = {
	Broadleaf = Vector3.new(31.4, 37.4, 29.5),
	Maple = Vector3.new(23.1, 34, 26.7),
	Bush = Vector3.new(12.3, 12.2, 14.1),
	Cargo = Vector3.new(8, 8.06, 20.12),
}

local function sizeOf(piece: any): any
	if piece.shape == "Mesh" then
		local model = models[piece.name]
		assert(model, `there is no prop called {piece.name}`)
		return model.Size * piece.size.X
	elseif piece.shape == "Tree" or piece.shape == "Cargo" then
		return KIT[piece.name or "Cargo"] * piece.size.X
	end
	return piece.size
end

-- The corners of a piece, or places round its rim, in the world.
local function cornersOf(piece: any): { any }
	local size = sizeOf(piece)
	local stands = piece.shape == "Mesh" or piece.shape == "Tree" or piece.shape == "Cargo"
	local corners = {}
	if piece.shape == "Ball" then
		for _, way in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local out = Vector3.new(way[1], 1, way[2]) * size.X / 2
			table.insert(corners, piece.frame.Position + out)
		end
		return corners
	elseif piece.shape == "Cylinder" then
		-- It lies along X, and is round.
		for x = -1, 1, 2 do
			for turn = 1, 16 do
				local angle = turn * math.pi / 8
				local around =
					Vector3.new(x * size.X, math.cos(angle) * size.Y, math.sin(angle) * size.Z)
				table.insert(corners, piece.frame * (around / 2))
			end
		end
		return corners
	end
	for x = -1, 1, 2 do
		for y = -1, 1, 2 do
			for z = -1, 1, 2 do
				-- Its foot is at 0, not its middle.
				local high = if stands then (y + 1) / 2 else y / 2
				table.insert(
					corners,
					piece.frame * Vector3.new(x * size.X / 2, high * size.Y, z * size.Z / 2)
				)
			end
		end
	end
	return corners
end

test("everything keeps off streets, blocks, roads, guns and spawns", function()
	for _, city in cities do
		local groups = MoonGrounds.Of(city)
		assert(#groups > 20, `{city.cityId} has only {#groups}`)
		for _, group in groups do
			for _, thing in group.things do
				for _, piece in thing.pieces do
					for _, corner in cornersOf(piece) do
						local room = MoonGrounds.Room(city, corner.X, corner.Z)
						assert(
							room >= TOUCH,
							`{city.cityId}: {piece.name or piece.shape} of a {group.what} is {-room} into the way`
						)
					end
				end
			end
		end
	end
end)

test("the room it keeps is measured from the plan's own streets and places", function()
	for _, city in cities do
		local function room(at: any): number
			return MoonGrounds.Room(city, at.X, at.Z)
		end
		for _, street in plan.streets do
			if street.cityId == city.cityId then
				assert(room(street.from:Lerp(street.to, 0.4)) <= -street.halfWidth, "a street")
			end
		end
		for _, block in plan.blocks do
			if block.cityId == city.cityId then
				assert(room(block.center) < -30, "a block")
			end
		end
		for _, at in { city.hub, city.spawn, city.factory, city.power } do
			assert(room(at.Position) < -10, "a place people start from")
		end
		for _, group in { city.turretSites, city.powerGuns } do
			for _, at in group do
				assert(room(at.Position) < -10, "a gun")
			end
		end
		for _, building in plan.buildings do
			local at = building.cframe.Position
			local out = (at - city.center) * Vector3.new(1, 0, 1)
			if building.cityId == city.cityId and out.Magnitude < WorldPlan.DomeRadius then
				assert(room(at) < 0, building.id)
			end
		end
		for _, highway in plan.highways do
			for _, point in highway.points do
				if
					((point.position - city.center) * Vector3.new(1, 0, 1)).Magnitude
					< WorldPlan.DomeRadius
				then
					assert(room(point.position) <= -highway.halfWidth, "a road out")
				end
			end
		end
	end
end)

test("nothing sticks out of the glass", function()
	for _, city in cities do
		for _, group in MoonGrounds.Of(city) do
			for _, thing in group.things do
				for _, piece in thing.pieces do
					for _, corner in cornersOf(piece) do
						local offset = corner - city.center
						local out = (offset * Vector3.new(1, 0, 1)).Magnitude / WorldPlan.DomeRadius
						assert(out < 0.99, `{group.what} in {city.cityId} is in the wall`)
						local glass = WorldPlan.DomeHeight * math.sqrt(1 - out * out)
						assert(offset.Y < glass - 3, `{group.what} in {city.cityId} is too high`)
					end
				end
			end
		end
	end
end)

test("no more parts near a camera, and no more lights, than an iPad can draw", function()
	for _, city in cities do
		local groups = MoonGrounds.Of(city)
		local lights = 0
		local counts = {} :: { number }
		for index, group in groups do
			counts[index] = 0
			for _, thing in group.things do
				for _, piece in thing.pieces do
					counts[index] += if piece.glow then 2 else 1
					lights += if piece.light then 1 else 0
				end
			end
		end
		assert(lights <= MOST_LIGHTS, `{lights} lights in {city.cityId}`)
		local most = 0
		for x = -440, 440, 40 do
			for z = -440, 440, 40 do
				local eye = city.center + Vector3.new(x, 20, z)
				local seen = 0
				for index, group in groups do
					if (group.center - eye).Magnitude - group.reach < group.range then
						seen += counts[index]
					end
				end
				most = math.max(most, seen)
			end
		end
		print(`        {city.cityId}: {most} parts at most, {lights} lights`)
		assert(most <= MOST_PARTS, `{most} parts in {city.cityId}`)
	end
end)

test("both sides work out the same", function()
	local again = loadGrounds(WorldPlan)
	for _, city in cities do
		local first, second = MoonGrounds.Of(city), again.Of(city)
		assert(#first == #second, city.cityId)
		for index, group in first do
			local other = second[index]
			assert(group.what == other.what and group.center == other.center, group.what)
			assert(#group.things == #other.things, group.what)
		end
	end
end)

test("every recipe gets what makes its city what it is", function()
	for cityId, whats in
		{
			MoonGardens = { "RingGarden", "Pond", "Orchard" },
			DeepDig = { "Terraces", "Rails", "Conveyor", "OreBays" },
			RocketPort = { "LandingPad", "Crawler", "FuelFarm" },
			EchoStation = { "BigDish", "SmallDish", "Mirrors", "Modules" },
		}
	do
		local found: { [string]: boolean } = {}
		for _, group in MoonGrounds.Of(WorldPlan.CityById(cityId)) do
			found[group.what] = true
		end
		for _, what in whats do
			assert(found[what], `{cityId} has no {what}`)
		end
	end
end)

test("one landmark to a city, near the middle and a kind of its own", function()
	local seen: { [string]: boolean } = {}
	for _, city in cities do
		local found = 0
		for _, building in plan.buildings do
			local pieces = MoonGrounds.Landmark(building.kind, building.cframe, building.size)
			if building.cityId ~= city.cityId or not pieces then
				continue
			end
			found += 1
			assert(not seen[building.kind], building.kind)
			seen[building.kind] = true
			assert(#pieces <= 40, `{#pieces} parts in {building.kind}`)
			assert(building.size.Y >= 150 and not building.crushable, building.kind)
			local offset = (building.cframe.Position - city.center) * Vector3.new(1, 0, 1)
			assert(offset.Magnitude < city.radius / 2, building.kind)
			for _, piece in pieces do
				for _, corner in cornersOf(piece) do
					local top = corner.Y - building.cframe.Y
					assert(top <= building.size.Y + 12, `{building.kind} is {top} high`)
				end
			end
		end
		assert(found == 1, `{found} in {city.cityId}`)
	end
	for _, building in plan.buildings do
		if not WorldPlan.IsMoon(building.cframe.X) then
			assert(not seen[building.kind], building.id)
		end
	end
end)

test("materials are real, and nothing that glows is the yellow of a weak spot", function()
	local names: { [string]: boolean } = {}
	for _, material in roblox.Enum.Material:GetEnumItems() do
		names[material.Name] = true
	end
	local function check(piece: any, where: string)
		assert(names[piece.material], `{piece.material} in {where}`)
		if piece.glow then
			assert(models[`{piece.name}_Glow`], `{piece.name} has nothing that glows`)
		end
		if piece.material == "Neon" then
			local colour = piece.colour
			local isYellow = colour.R > 0.75 and colour.G > 0.62 and colour.B < 0.45
			assert(not isYellow, `yellow light in {where}`)
		end
	end
	for _, city in cities do
		for _, group in MoonGrounds.Of(city) do
			for _, thing in group.things do
				for _, piece in thing.pieces do
					check(piece, group.what)
				end
			end
		end
	end
	for _, building in plan.buildings do
		for _, piece in MoonGrounds.Landmark(building.kind, building.cframe, building.size) or {} do
			check(piece, building.kind)
		end
	end
end)

test("the floor is laid under the glass and nowhere else", function()
	local sculptor = fs.readFile("src/server/World/TerrainSculptor.luau")
	for _, city in cities do
		local floor = MoonGrounds.FloorAt(city.center.X + 300, city.center.Z)
		assert(floor and string.find(sculptor, `\t{floor} = \{`, 1, true), city.cityId)
		assert(not MoonGrounds.FloorAt(city.center.X + WorldPlan.DomeRadius + 4, city.center.Z))
	end
	assert(not MoonGrounds.FloorAt(WorldPlan.Moon.originX, 0), "the lair")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
