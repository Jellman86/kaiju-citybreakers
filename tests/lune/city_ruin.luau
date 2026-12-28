--!strict

-- Standalone Lune tests for Total Destruction: the vote (GameMode) and how a city comes
-- down (CityRuin), on the real plan of the cities.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/city_ruin.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local loadPlan = require("./support/plan")

local attributes = {} :: { [string]: any }
local function load(path: string): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			Vector2 = roblox.Vector2,
			Vector3 = roblox.Vector3,
			CFrame = roblox.CFrame,
			Color3 = roblox.Color3,
			game = {
				GetService = function()
					return {
						GetAttribute = function(_, name: string): any
							return attributes[name]
						end,
						SetAttribute = function(_, name: string, value: any)
							attributes[name] = value
						end,
					}
				end,
			},
		} :: { [string]: any },
	})()
end

local GameMode = load("src/shared/GameMode.luau")
local CityRuin = load("src/shared/CityRuin.luau")
local WorldPlan = loadPlan()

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

test("nothing, or nonsense, is a core attack", function()
	assert(GameMode.Find("ruin").id == "ruin" and GameMode.Find("?") == nil)
	assert(GameMode.Get(7).id == "cores")
	assert(GameMode.InPlay().id == "cores" and not GameMode.IsRuin())
	GameMode.SetInPlay(GameMode.Get("ruin"))
	assert(GameMode.IsRuin())
end)

test("a city that has lost its share is down to nothing", function()
	local left, most = CityRuin.Left(1000, 0, 100, 3)
	assert(left == most and math.abs(most - 800) < 1e-6, `{left}/{most}`)
	assert(CityRuin.Left(1000, 800, 100, 3) < 1e-6)
	assert(CityRuin.Left(1000, 1000, 100, 3) == 0)
	local _, only = CityRuin.Left(1000, 0, 200, 1)
	assert(only > select(2, CityRuin.Left(1000, 0, 200, 2)) and only < 900, `{only}`)
end)

test("a core stands up to no more than the biggest tower", function()
	local blows = 170 / CityRuin.DamageShareOf(170, 3, 200)
	local tower = 40 / CityRuin.DamageShareOf(40, 3, 200)
	assert(math.abs(blows - tower) < 1e-6)
end)

test("whatever a city does for its commanders, a house still goes down at one blow", function()
	local usual, armoured =
		CityRuin.DamageShareOf(3, 1, 183), CityRuin.DamageShareOf(3, 1, 183, 0.68)
	assert(armoured == usual and 5 * usual >= 3 - 1e-6, `{usual}`)
	assert(CityRuin.DamageShareOf(20, 1, 183, 0.5) == CityRuin.DamageShareOf(20, 1, 183) / 2)
	for cities = 1, 3 do
		assert(CityRuin.DamageShare(cities, 200) < CityRuin.DamageShare(cities + 1, 200))
	end
end)

-- A kaiju that always goes for the nearest building and hits up to three at a time.
local function flatten(city: any, cities: number): (number, number, number)
	local all = {}
	for _, building in WorldPlan.Get().buildings do
		if building.cityId == city.cityId then
			table.insert(all, {
				at = building.cframe.Position,
				wide = (building.size.X + building.size.Z) / 4,
				most = building.health,
				health = building.health,
			})
		end
	end
	local function gap(a: any, b: any): number
		local across = math.sqrt((a.at.X - b.at.X) ^ 2 + (a.at.Z - b.at.Z) ^ 2)
		return across - a.wide - b.wide
	end
	local whole = 0
	for _, one in all do
		whole += CityRuin.Weight(one.most)
	end
	local function left(): number
		local lost = 0
		for _, one in all do
			lost += CityRuin.Weight(one.most) * (1 - one.health / one.most)
		end
		return (CityRuin.Left(whole, lost, #all, cities))
	end
	local me = { at = city.center + roblox.Vector3.new(city.radius, 0, 0), wide = 0 }
	local smashes, walked, felled = 0, 0, 0
	local hit
	function hit(one: any, amount: number)
		if one.health <= 0 then
			return
		end
		one.health = math.max(0, one.health - amount)
		if one.health <= 1e-6 then
			one.health = 0
			local near = {}
			for _, other in all do
				if other ~= one and gap(one, other) < CityRuin.NeighbourReach then
					table.insert(near, other)
				end
			end
			table.sort(near, function(a, b)
				return gap(one, a) < gap(one, b)
			end)
			for index = 1, math.min(#near, CityRuin.Neighbours) do
				hit(near[index], near[index].most * CityRuin.NeighbourShare)
			end
		end
	end
	while left() > 0 and smashes < 2000 do
		local reach = {}
		for _, one in all do
			if one.health > 0 then
				table.insert(reach, one)
			end
		end
		table.sort(reach, function(a, b)
			return gap(me, a) < gap(me, b)
		end)
		if gap(me, reach[1]) > 20 then
			walked += gap(me, reach[1])
			me.at = reach[1].at
		end
		smashes += 1
		for index = 1, 3 do
			local one = reach[index]
			if one and gap(me, one) < 34 then
				hit(one, 5 * CityRuin.DamageShareOf(one.most, cities, #all))
			end
		end
	end
	for _, one in all do
		felled += if one.health <= 0 then 1 else 0
	end
	return smashes, walked, felled / #all
end

test("a city comes down in stages round a core that is losing", function()
	assert(CityRuin.StageOf(1) == 0 and CityRuin.StageOf(0.67) == 0, "too soon")
	assert(CityRuin.StageOf(0.6) == 1 and CityRuin.StageOf(0.2) == 2)
	-- Most of it is left for the end.
	local first, second = CityRuin.StageFalls(1, 200), CityRuin.StageFalls(2, 180)
	assert(first > 0 and second > first and first + second < 70, `{first} and {second}`)
	assert(CityRuin.StageFalls(0, 200) == 0, "falling before it is hit")
end)

test("every city takes a kaiju a while, and none takes for ever", function()
	for _, city in WorldPlan.Get().cities do
		for _, cities in { 1, 4 } do
			local smashes, walked, share = flatten(city, cities)
			-- A smash every 0.6 seconds and a walk at 34 studs a second.
			local seconds = smashes * 0.6 + walked / 34
			print(
				string.format(
					"        %-15s %d cities: %3d smashes, %4d studs, %3d s, %2d%% down",
					city.cityId,
					cities,
					smashes,
					walked,
					seconds,
					share * 100
				)
			)
			assert(seconds > 20 and seconds < 300, `{city.cityId}: {seconds}`)
		end
	end
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
