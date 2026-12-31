--!strict

-- Run via: lune run tests/lune/carry_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local CarryRules = luau.load(fs.readFile("src/shared/CarryRules.luau"), {
	debugName = "CarryRules",
	environment = {
		math = math,
		table = table,
		string = string,
		type = type,
		Vector3 = Vector3,
	} :: { [string]: any },
})() :: any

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

local v3 = Vector3.new
-- Forty across, along the Z axis.
local street =
	{ from = v3(0, 10, -200), to = v3(0, 10, 200), halfWidth = 20, cityId = "CentralCity" }

test("only the cars that are on the streets can be thrown", function()
	assert(CarryRules.IsCar("Taxi", "island") and CarryRules.IsCar("Bus", "deep"))
	assert(CarryRules.IsCar("MoonBuggy", "moon") and CarryRules.IsCar("MoonCabMango", "moon"))
	for _, map in { "island", "deep", "moon" } do
		for _, other in { "Excavator", "", 3, {}, "MoonCargo", "MoonBuggyGreen" } :: { any } do
			assert(not CarryRules.IsCar(other, map))
		end
		assert(not CarryRules.IsCar(nil, map))
	end
end)

test("no car is on the streets of the wrong map", function()
	assert(CarryRules.CarsOn("island") == CarryRules.CarsOn("deep"))
	for _, pair in { { "island", "moon" }, { "moon", "island" } } do
		local kinds = CarryRules.CarsOn(pair[1])
		assert(#kinds > 4)
		for index, kind in kinds do
			assert(CarryRules.IsCar(kind, pair[1]))
			assert(not CarryRules.IsCar(kind, pair[2]), `{kind} is on both`)
			assert(table.find(kinds, kind) == index, `{kind} is there twice`)
		end
	end
end)

test("every vehicle of the moon comes in every paint, and only its buses are long", function()
	local vehicles, paints = CarryRules.MoonVehicles, CarryRules.MoonPaints
	assert(#CarryRules.CarsOn("moon") == #vehicles * #paints)
	for _, kind in CarryRules.CarsOn("moon") do
		local isBus = string.find(kind, "Bus") ~= nil
		assert(CarryRules.IsBus(kind) == isBus)
		assert(
			CarryRules.ScaleOf(kind) == if isBus then CarryRules.BusScale else CarryRules.CarScale
		)
	end
	assert(CarryRules.ScaleOf("Bus") == CarryRules.BusScale)
	assert(CarryRules.ScaleOf("Taxi") == CarryRules.CarScale)
end)

test("the server believes a little more than the player's device offers, and no more", function()
	local feet = v3(0, 10, 0)
	assert(CarryRules.CanReach(feet, v3(CarryRules.Reach, 12, 0)))
	assert(CarryRules.CanReach(feet, v3(CarryRules.Reach + CarryRules.ReachSlack - 1, 12, 0)))
	assert(not CarryRules.CanReach(feet, v3(CarryRules.Reach + CarryRules.ReachSlack + 1, 12, 0)))
	assert(not CarryRules.CanReach(feet, v3(10, 200, 0)))
end)

test("the car picked is the near one in view, never one behind", function()
	local feet, look = v3(0, 10, 0), v3(0, -0.3, -1)
	local ahead = CarryRules.Score(feet, look, v3(0, 10, -40))
	local aside = CarryRules.Score(feet, look, v3(40, 10, 0))
	assert(ahead and aside and ahead < aside)
	assert(CarryRules.Score(feet, look, v3(0, 10, 40)) == nil)
	assert(CarryRules.Score(feet, look, v3(0, 10, -CarryRules.Reach - 1)) == nil)
end)

test("a car has to be on a street with traffic", function()
	assert(CarryRules.IsOnAnyStreet({ street }, v3(16, 10, 50)))
	assert(not CarryRules.IsOnAnyStreet({ street }, v3(90, 10, 50)))
	assert(not CarryRules.IsOnAnyStreet({ street }, v3(16, 90, 50)))
	local outpost = table.clone(street)
	outpost.cityId = "TownD3"
	assert(not CarryRules.IsOnAnyStreet({ outpost }, v3(16, 10, 50)))
end)

test("the computer finds one by the kerb, in reach and not underfoot", function()
	for _, x in { 0, 14, -30, 45 } do
		local kaiju = v3(x, 10, 20)
		local spot = CarryRules.NearestKerb({ street }, kaiju)
		assert(spot, `nothing found from {x}`)
		local distance = (spot - kaiju).Magnitude
		assert(distance > 19 and distance <= CarryRules.Reach, `{distance} away from {x}`)
		assert(CarryRules.CanReach(kaiju, spot) and CarryRules.IsOnAnyStreet({ street }, spot))
	end
	assert(CarryRules.NearestKerb({ street }, v3(400, 10, 0)) == nil)
end)

test("a car is worth more than a punch and less than a whole barrage of rocks", function()
	-- From Config.Combat: BasicAttackDamage 5, and nine boulders of 5 each.
	assert(CarryRules.Damage > 5 and CarryRules.Damage < 45)
	-- Nobody on foot is out from one alone, and no gun either.
	assert(CarryRules.HumanDamage < 100 and CarryRules.TurretDamage < 300)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
