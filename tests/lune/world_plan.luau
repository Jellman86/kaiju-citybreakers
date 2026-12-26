--!strict

-- Standalone Lune tests for the power stations the cities are planned with (WorldPlan).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/world_plan.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local WorldPlan = luau.load(fs.readFile("src/shared/World/WorldPlan.luau"), {
	debugName = "WorldPlan",
	environment = {
		Vector2 = roblox.Vector2,
		Vector3 = roblox.Vector3,
		CFrame = roblox.CFrame,
	} :: { [string]: any },
})()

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

local plan = WorldPlan.Get()

local function flat(a: any, b: any): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

test("every city has one power station and no town has any", function()
	local stations = 0
	for _, building in plan.buildings do
		if building.kind == "PowerStation" then
			stations += 1
		end
	end
	assert(#plan.cities == 8 and stations == 8, `{stations} for {#plan.cities} cities`)
	for _, city in plan.cities do
		local building = plan.buildingById[WorldPlan.PowerStationId(city.cityId)]
		assert(building and city.power, `{city.displayName} has none`)
		assert(building.cityId == city.cityId, `{city.displayName}'s belongs to another`)
	end
	for _, town in plan.towns do
		assert(town.power == nil, `{town.cityId} has one`)
	end
end)

test("a power station is inside its city, well away from the core and the hub", function()
	for _, city in plan.cities do
		local at = city.power.Position
		local out = flat(at, city.center)
		assert(out < city.radius, `{city.displayName}: {out} from the middle`)
		local toCore, toHub = flat(at, city.corePosition), flat(at, city.hub.Position)
		assert(toCore > 130, `{city.displayName}: {toCore} from the core`)
		assert(toHub > 90, `{city.displayName}: {toHub} from the hub`)
		assert(flat(at, city.factory.Position) > 60, `{city.displayName}: on the factory`)
	end
end)

test("nothing else is built where a power station stands", function()
	for _, city in plan.cities do
		local station = plan.buildingById[WorldPlan.PowerStationId(city.cityId)]
		for _, building in plan.buildings do
			if
				building ~= station
				and flat(building.cframe.Position, station.cframe.Position) < 200
			then
				-- Corners of each against the faces of the other.
				for _, pair in { { building, station }, { station, building } } do
					for x = -1, 1 do
						for z = -1, 1 do
							local corner = pair[1].cframe
								* roblox.Vector3.new(
									pair[1].size.X / 2 * x,
									0,
									pair[1].size.Z / 2 * z
								)
							local inside = pair[2].cframe:PointToObjectSpace(corner)
							assert(
								math.abs(inside.X) > pair[2].size.X / 2 - 0.5
									or math.abs(inside.Z) > pair[2].size.Z / 2 - 0.5,
								`{city.displayName}: {building.id} overlaps`
							)
						end
					end
				end
			end
		end
		for _, site in city.turretSites do
			local inside = station.cframe:PointToObjectSpace(site.Position)
			assert(
				math.abs(inside.X) > station.size.X / 2 + 4
					or math.abs(inside.Z) > station.size.Z / 2 + 4,
				`{city.displayName}: a gun stands in it`
			)
		end
	end
end)

test("a power station does not stand in the road", function()
	for _, city in plan.cities do
		local station = plan.buildingById[WorldPlan.PowerStationId(city.cityId)]
		for _, block in plan.blocks do
			if block.kind == "Power" and block.cityId == city.cityId then
				local inside = block.frame:ToObjectSpace(station.cframe)
				local turned = math.abs(inside.XVector.X) < 0.5
				local wide = if turned then station.size.Z else station.size.X
				local deep = if turned then station.size.X else station.size.Z
				local overX = math.abs(inside.X) + wide / 2 - block.size.X / 2
				local overZ = math.abs(inside.Z) + deep / 2 - block.size.Y / 2
				print(`        {city.displayName}: block {block.size}, over by {overX}, {overZ}`)
				assert(overX < 12 and overZ < 12, `{city.displayName}: sticks out of its block`)
			end
		end
	end
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
