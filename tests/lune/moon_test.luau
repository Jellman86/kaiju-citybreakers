--!strict

-- The moon test patch (docs/MOON_TEST.md): that it stays out of the game until its three
-- switches are turned on, that what it plans can be played, and the maths of the leap.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/moon_test.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local PLAN = "src/shared/World/WorldPlan.luau"
local OFF, ON = "local MOON_OPEN = false", "local MOON_OPEN = true"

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

local function loadPlan(source: string): any
	return luau.load(source, {
		debugName = "WorldPlan",
		environment = {
			Vector2 = roblox.Vector2,
			Vector3 = Vector3,
			CFrame = roblox.CFrame,
		} :: { [string]: any },
	})()
end

local shipped = fs.readFile(PLAN)
local opened, turned = string.gsub(shipped, OFF, ON)
local WorldPlan = loadPlan(opened)
local plan = WorldPlan.Get()
local MOON = WorldPlan.Moon.id

local heavy: { [string]: boolean } = {}
local storage = {
	GetAttribute = function(_: any, name: string): any
		return heavy[name]
	end,
	Shared = { World = { WorldPlan = "plan" } },
}
local MoonRules = luau.load(fs.readFile("src/shared/MoonRules.luau"), {
	debugName = "MoonRules",
	environment = {
		math = math,
		table = table,
		Vector3 = Vector3,
		game = {
			GetService = function()
				return storage
			end,
		},
		require = function()
			return WorldPlan
		end,
	} :: { [string]: any },
})() :: any

local function flat(a: any, b: any): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

test("the moon is switched off in all three places", function()
	assert(turned == 1, `{turned} switches in the plan`)
	for _, path in { PLAN, "src/shared/MapRoster.luau", "src/shared/KaijuRoster.luau" } do
		local source = fs.readFile(path)
		assert(string.find(source, OFF, 1, true), `{path} has no switch, or it is on`)
		assert(not string.find(source, ON, 1, true), `{path} is on`)
	end
	local normal = loadPlan(shipped)
	for _, region in normal.Regions do
		assert(region.id ~= MOON, "it is among the maps")
	end
	for _, city in normal.Get().cities do
		assert(city.region ~= MOON, `{city.cityId} is planned`)
	end
end)

test("two cities with everything they need, and towns to eat first", function()
	local cities = WorldPlan.CitiesOf(MOON)
	assert(#cities == 2, `{#cities} cities`)
	-- As many guns as a city of the live game has.
	local usual = #WorldPlan.CitiesOf("deep")[1].turretSites
	for _, city in cities do
		local station = plan.buildingById[WorldPlan.PowerStationId(city.cityId)]
		assert(station and city.power, `{city.cityId} has no power station`)
		assert(flat(city.power.Position, city.corePosition) > 125, "it is at the core")
		assert(#city.turretSites == usual, `{#city.turretSites} guns in {city.cityId}`)
		assert(#city.powerGuns == 2, `{#city.powerGuns} guns at its power station`)
		assert(city.radius < WorldPlan.DomeRadius, `{city.cityId} sticks out of its dome`)
	end
	local towns = 0
	for _, town in plan.towns do
		if WorldPlan.IsMoon(town.center.X) then
			towns += 1
		end
	end
	assert(towns >= 3, `{towns} towns`)
end)

test("the ground falls away from the middle on every side", function()
	local origin = WorldPlan.Moon.originX
	local function around(reach: number): number
		local sum = 0
		for turn = 1, 24 do
			local angle = turn / 24 * math.pi * 2
			sum += WorldPlan.BaseHeight(origin + math.cos(angle) * reach, math.sin(angle) * reach)
		end
		return sum / 24
	end
	local near, mid, far = around(700), around(1400), around(2100)
	assert(near > mid + 20 and mid > far + 20, `{near}, {mid}, {far}`)
end)

test("wild places lie in the open", function()
	local places = WorldPlan.WildPlacesOf(MOON)
	assert(#places >= 2, `{#places} places`)
	for _, place in places do
		assert(WorldPlan.IsOpenCountry(place.center, place.flat), `{place.id} is in a town`)
		local ground = WorldPlan.BaseHeight(place.center.X, place.center.Z)
		assert(math.abs(ground - place.center.Y) < 6, `{place.id}: ground is at {ground}`)
	end
end)

test("a leap lands where it says it will", function()
	local from = Vector3.new(-20480, 200, 0)
	for _, to in { from + Vector3.new(90, 0, 0), from + Vector3.new(-250, 40, 300) } do
		local velocity, seconds = MoonRules.Leap(from, to, MoonRules.Gravity)
		local fall = Vector3.new(0, MoonRules.Gravity * seconds * seconds / 2, 0)
		local at = from + velocity * seconds - fall
		assert((at - to).Magnitude < 0.05, `{at} for {to}`)
		assert(seconds > 1.8 and seconds < 3.6, `{seconds} s in the air`)
	end
end)

test("nobody can leap further than the leap goes", function()
	local from = Vector3.new(-20480, 200, 0)
	local far = MoonRules.LeapTo(from, from + Vector3.new(5000, 0, 0))
	assert(math.abs(flat(from, far) - MoonRules.LeapFurthest) < 0.1, `{far}`)
	local near = MoonRules.LeapTo(from, from + Vector3.new(0, 0, 5))
	assert(math.abs(flat(from, near) - MoonRules.LeapNearest) < 0.1, `{near}`)
end)

test("the pull is a third, except under a dome that has its power", function()
	local city = WorldPlan.CitiesOf(MOON)[1]
	local open = Vector3.new(WorldPlan.Moon.originX, 220, 0)
	local inside = city.center + Vector3.new(0, 5, 0)
	assert(MoonRules.PullAt(open) == MoonRules.Share, "the open moon")
	assert(MoonRules.PullAt(inside) == MoonRules.Share, "a city with no power")
	heavy[MoonRules.HeavyPrefix .. city.cityId] = true
	assert(MoonRules.PullAt(inside) == 1, "a city with power")
	assert(MoonRules.PullAt(open) == MoonRules.Share, "the open moon, beside it")
	assert(MoonRules.PullAt(Vector3.new(0, 10, 0)) == 1, "the island")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
