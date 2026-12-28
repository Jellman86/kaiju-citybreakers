--!strict

-- The moon: that what is planned there can be played, and the maths of the leap and the
-- lift.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/moon_test.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local loadPlan = require("./support/plan")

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

local WorldPlan = loadPlan()
local plan = WorldPlan.Get()
local MOON = WorldPlan.Moon.id

local heavy: { [string]: boolean } = {}
local storage = {
	GetAttribute = function(_: any, name: string): any
		return heavy[name]
	end,
	Shared = { World = { WorldPlan = "plan" }, Config = "config" },
}
local MoonRules = luau.load(fs.readFile("src/shared/MoonRules.luau"), {
	debugName = "MoonRules",
	environment = {
		math = math,
		table = table,
		Vector3 = Vector3,
		workspace = { Gravity = 123 },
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

local function load(path: string, given: { any }): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			math = math,
			table = table,
			Vector3 = Vector3,
			Color3 = roblox.Color3,
			game = {
				GetService = function()
					return storage
				end,
			},
			require = function()
				return table.remove(given, 1)
			end,
		} :: { [string]: any },
	})()
end
local Config = load("src/shared/Config.luau", {})
local LiftRules = load("src/shared/LiftRules.luau", { Config })

local function flat(a: any, b: any): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

test("four cities with everything they need, and towns to eat first", function()
	local cities = WorldPlan.CitiesOf(MOON)
	assert(#cities == 4, `{#cities} cities`)
	-- As many guns as a city of the other maps has.
	local usual = #WorldPlan.CitiesOf("deep")[1].turretSites
	local styles = {}
	for _, city in cities do
		local station = plan.buildingById[WorldPlan.PowerStationId(city.cityId)]
		assert(station and city.power, `{city.cityId} has no power station`)
		assert(flat(city.power.Position, city.corePosition) > 125, "it is at the core")
		assert(#city.turretSites == usual, `{#city.turretSites} guns in {city.cityId}`)
		assert(#city.powerGuns == 2, `{#city.powerGuns} guns at its power station`)
		assert(city.radius < WorldPlan.DomeRadius, `{city.cityId} sticks out of its dome`)
		assert(not styles[city.style], `{city.cityId} looks like another`)
		styles[city.style] = true
	end
	local towns = 0
	for _, town in plan.towns do
		if WorldPlan.IsMoon(town.center.X) then
			towns += 1
		end
	end
	assert(towns >= 4, `{towns} towns`)
end)

test("the works at the back of a yard are the moon's own, and only there", function()
	for _, city in plan.cities do
		local works = plan.buildingById[`factory_{city.cityId}`]
		if works then
			local isMoon = WorldPlan.IsMoon(works.cframe.X)
			assert(works.kind == if isMoon then "MoonWorks" else "Works", works.id)
			if isMoon then
				-- What it was modelled for: assets/blender/props/moon.py.
				assert((works.size - Vector3.new(74, 32, 34)).Magnitude < 0.01, works.id)
				assert(works.material == "Metal" and works.health == 18)
			end
		end
	end
	for _, city in WorldPlan.CitiesOf(MOON) do
		assert(plan.buildingById[`factory_{city.cityId}`], `{city.cityId} has no factory`)
	end
end)

test("the ground falls away from the middle on every side", function()
	local origin = WorldPlan.Moon.originX
	local function around(reach: number): number
		-- Mountains stand on some of it, so what counts is the lower half.
		local heights = {}
		for turn = 1, 48 do
			local angle = turn / 48 * math.pi * 2
			local x, z = origin + math.cos(angle) * reach, math.sin(angle) * reach
			table.insert(heights, WorldPlan.BaseHeight(x, z))
		end
		table.sort(heights)
		return heights[12]
	end
	local near, mid, far = around(700), around(1400), around(2100)
	assert(near > mid + 20 and mid > far + 20, `{near}, {mid}, {far}`)
end)

test("wild places lie in the open", function()
	local places = WorldPlan.WildPlacesOf(MOON)
	assert(#places == 3, `{#places} places`)
	for _, place in places do
		assert(WorldPlan.IsOpenCountry(place.center, place.flat), `{place.id} is in a town`)
		local ground = WorldPlan.BaseHeight(place.center.X, place.center.Z)
		assert(math.abs(ground - place.center.Y) < 6, `{place.id}: ground is at {ground}`)
	end
end)

test("a leap lands where it says it will", function()
	local from = Vector3.new(-20480, 200, 0)
	for _, to in { from + Vector3.new(90, 0, 0), from + Vector3.new(-470, 40, 600) } do
		local velocity, seconds = MoonRules.Leap(from, to, MoonRules.Gravity)
		local fall = Vector3.new(0, MoonRules.Gravity * seconds * seconds / 2, 0)
		local at = from + velocity * seconds - fall
		assert((at - to).Magnitude < 0.05, `{at} for {to}`)
		assert(seconds > 1.8 and seconds < 4.8, `{seconds} s in the air`)
	end
end)

test("what a device moves weighs as much as the place says", function()
	local city = WorldPlan.CitiesOf(MOON)[1]
	local inside, outside = city.center, city.center + Vector3.new(0, WorldPlan.DomeHeight + 50, 0)
	assert(math.abs(MoonRules.GravityAt(inside) - MoonRules.Gravity) < 0.01, "no power, but heavy")
	heavy[MoonRules.HeavyPrefix .. city.cityId] = true
	assert(math.abs(MoonRules.GravityAt(inside) - MoonRules.EarthGravity) < 0.01, "light inside")
	assert(math.abs(MoonRules.GravityAt(outside) - MoonRules.Gravity) < 0.01, "heavy outside")
	heavy[MoonRules.HeavyPrefix .. city.cityId] = nil
	-- Anywhere else it is whatever the map says.
	assert(MoonRules.GravityAt(Vector3.new(0, 0, 0)) == 123)
end)

test("a long leap goes over the rooftops", function()
	local from = Vector3.new(-20480, 200, 0)
	local to = from + Vector3.new(MoonRules.LeapFurthest, 0, 0)
	local velocity = MoonRules.Leap(from, to, MoonRules.Gravity)
	local top = velocity.Y * velocity.Y / (2 * MoonRules.Gravity)
	assert(top > 130 and top < 260, `{top} studs up`)
end)

test("a lift takes everything up, holds it, and has it back down in time", function()
	local combat = Config.Combat
	assert(LiftRules.Height(0, 0, 0) == 0, "it has gone before it began")
	assert(LiftRules.Height(combat.LiftWindupSeconds, 0, 0) == 0, "gone during the wind-up")
	assert(LiftRules.Height(LiftRules.Whole, 0, 0) == 0, "still up at the end")
	local hang = LiftRules.Whole - LiftRules.DropSeconds - 0.05
	for seed = 0, 12 do
		local middle = LiftRules.Height(hang, 0, seed)
		local edge = LiftRules.Height(hang, combat.LiftRadius - 1, seed)
		assert(middle > 18 and middle < 45, `{middle} studs up in the middle`)
		assert(edge > 4 and edge < middle, `{edge} at the edge, {middle} in the middle`)
	end
	assert(LiftRules.Height(hang, combat.LiftRadius + 1, 0) == 0, "it reaches too far")
	-- It never jumps from one frame to the next, except on the way down.
	local before = 0
	for step = 0, 120 do
		local at = step / 60
		if at > hang then
			break
		end
		local height = LiftRules.Height(at, 10, 3)
		assert(math.abs(height - before) < 3, `{before} to {height} at {at}`)
		before = height
	end
end)

test("nobody can leap further than the leap goes", function()
	local from = Vector3.new(-20480, 200, 0)
	local far = MoonRules.LeapTo(from, from + Vector3.new(5000, 0, 0))
	assert(math.abs(flat(from, far) - MoonRules.LeapFurthest) < 0.1, `{far}`)
	local near = MoonRules.LeapTo(from, from + Vector3.new(0, 0, 5))
	assert(math.abs(flat(from, near) - MoonRules.LeapNearest) < 0.1, `{near}`)
end)

test("aiming at the sky is a leap along the ground, not off the moon", function()
	local from = Vector3.new(-20480, 290, 0)
	local facing = Vector3.new(0, 0, -1)
	for _, aim in
		{
			Vector3.new(535, 594, 0), -- as far up as the camera looks
			Vector3.new(0.1, 1100, 0), -- straight up, which only a cheat can ask for
			Vector3.new(0, 1199, 0),
			Vector3.new(300, -1100, 0),
			Vector3.zero,
		}
	do
		local target = MoonRules.LeapTo(from, from + aim, facing)
		local distance = flat(from, target)
		assert(target.Y == from.Y, `{aim} goes to {target}`)
		assert(
			distance > MoonRules.LeapNearest - 0.1 and distance < MoonRules.LeapFurthest + 0.1,
			`{aim} goes {distance} studs`
		)
		local velocity, seconds = MoonRules.Leap(from, target, MoonRules.Gravity)
		local top = velocity.Y ^ 2 / (2 * MoonRules.Gravity)
		assert(top < 260 and seconds < 5, `{aim} rises {top} in {seconds} seconds`)
	end
	-- With nothing to go by it goes the way it is facing, up or down slopes alike.
	local ahead = MoonRules.LeapTo(from, from + Vector3.new(0, 900, 0), Vector3.new(3, 5, 0))
	assert(ahead.X > from.X and math.abs(ahead.Z) < 0.01, `{ahead}`)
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

test("a landing flattens a house and only dents what a round is about", function()
	-- A power station has 90 and a core 170.
	local damage = MoonRules.Landing.damage
	assert(damage >= 30, `{damage} leaves an ordinary building standing`)
	assert(damage * 3 <= 90, `{damage} breaks a power station in fewer than three`)
end)

test("nothing falls through the glass of a dome", function()
	local clear = 20
	for _, city in WorldPlan.CitiesOf(MOON) do
		for turn = 0, 330, 30 do
			for _, away in { 0, 1, 200, 465, 485, 700 } do
				local way = Vector3.new(math.cos(math.rad(turn)), 0, math.sin(math.rad(turn)))
				local at = city.center + way * away + Vector3.new(0, 30, 0)
				local spot = MoonRules.BesideDome(at, clear)
				local out = (spot - city.center) * Vector3.new(1, 0, 1)
				assert(out.Magnitude >= WorldPlan.DomeRadius + clear - 0.01, `{away} is under it`)
				assert(spot.Y == at.Y and MoonRules.DomeAt(spot) == nil)
				if away >= 700 then
					assert(spot == at, "moved for nothing")
				elseif away > 1 then
					assert(out.Unit:Dot(way) > 0.999, "on another side of the dome")
				end
				-- Nor out of one and into the next.
				for _, other in WorldPlan.CitiesOf(MOON) do
					local apart = (spot - other.center) * Vector3.new(1, 0, 1)
					assert(apart.Magnitude >= WorldPlan.DomeRadius)
				end
			end
		end
	end
	local island = Vector3.new(0, 20, 0)
	assert(MoonRules.BesideDome(island, clear) == island)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
