--!strict

-- When the computer holds a city beside those of the players (FillRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/fill_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local FillRules =
	luau.load(fs.readFile("src/shared/FillRules.luau"), { debugName = "FillRules" })() :: any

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

test("one more city than commanders, and never more than there are", function()
	for commanders, cities in { 2, 3, 4, 4 } do
		assert(FillRules.Cities(commanders, "computer") == cities)
		assert(FillRules.Cities(commanders, "nobody") == commanders)
	end
end)

test("without commanders it says nothing", function()
	assert(FillRules.Cities(0, "computer") == 0)
	assert(FillRules.HealthCities(0, 3) == 3 and FillRules.SolidCities(0, 3) == 3)
end)

test("a round without the computer's city is as it always was", function()
	for commanders = 1, 4 do
		assert(FillRules.HealthCities(commanders, commanders) == commanders)
		assert(FillRules.SolidCities(commanders, commanders) == commanders)
	end
end)

test("the computer's city makes the kaiju a little tougher, and less than a player's", function()
	for commanders = 1, 3 do
		local counts = FillRules.HealthCities(commanders, commanders + 1)
		assert(counts > commanders and counts < commanders + 1)
	end
end)

test("cities are built as for two, once there are two", function()
	assert(FillRules.SolidCities(1, 2) == 2)
	assert(FillRules.SolidCities(2, 3) == 2)
	assert(FillRules.SolidCities(3, 4) == 3)
end)

test("it is asked where there can be a commander, and starts with the computer's city", function()
	assert(FillRules.Matters("Commander", 1) and FillRules.Matters("Kaiju", 2))
	assert(not FillRules.Matters("Kaiju", 1), "alone as the kaiju there is nobody to stand beside")
	assert(FillRules.Default.id == "computer")
	for _, choice in FillRules.Order do
		assert(FillRules.Find(choice.id) == choice)
	end
	assert(FillRules.Find(nil) == nil and FillRules.Find("others") == nil)
end)

print(`fill_rules: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
