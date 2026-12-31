--!strict

-- When the line across the screen may talk over the first goal of a round (OpeningRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/opening_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local OpeningRules =
	luau.load(fs.readFile("src/shared/OpeningRules.luau"), { debugName = "OpeningRules" })() :: any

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

-- Stands for a value that is not there.
local NONE = {}

local function commander(more: { [string]: any }): boolean
	local moment: { [string]: any } = {
		isKaiju = false,
		first = "factory",
		step = "factory",
		guideOff = false,
		isYoung = true,
	}
	for key, value in more do
		moment[key] = if value == NONE then nil else value
	end
	return OpeningRules.IsOver(moment)
end

local function kaiju(more: { [string]: any }): boolean
	local moment: { [string]: any } = {
		isKaiju = true,
		first = "leave",
		step = "leave",
		guideOff = false,
		isYoung = true,
	}
	for key, value in more do
		moment[key] = if value == NONE then nil else value
	end
	return OpeningRules.IsOver(moment)
end

test("a commander who is still taking the factory hears about nothing else", function()
	assert(not commander({}))
	assert(not commander({ kaijuToCity = 2100 }))
end)

test("before the first goal has come up there is nothing to be done with yet", function()
	assert(not OpeningRules.IsOver({ isKaiju = true, guideOff = false, isYoung = true }))
	assert(not OpeningRules.IsOver({ isKaiju = false, guideOff = false, isYoung = true }))
end)

test("the first goal is done when the card has moved on", function()
	assert(commander({ step = "ride" }))
	assert(commander({ step = "guns" }))
	assert(kaiju({ step = "walk" }))
	assert(kaiju({ step = "grow" }))
end)

test("a new commander has a whole minute of quiet, unless it matters", function()
	assert(not commander({ step = "guns", isQuiet = true }))
	assert(commander({ step = "guns", isQuiet = false }))
	assert(commander({ isQuiet = true, isYoung = false }))
	assert(commander({ isQuiet = true, kaijuToCity = OpeningRules.NearCity - 1 }))
end)

test("no card, or a detour to a wild place, does not make the first goal done", function()
	-- Down, or waiting for a new city.
	assert(not commander({ step = NONE }))
	assert(not commander({ step = "wild" }))
	assert(not kaiju({ step = "rest" }))
end)

test("it matters at once when the kaiju has evolved, or is near", function()
	assert(commander({ isYoung = false }))
	assert(commander({ kaijuToCity = OpeningRules.NearCity - 1 }))
	-- The card says to fight by then.
	assert(commander({ step = "fight" }))
	assert(not kaiju({ isYoung = true, kaijuToCity = 100 }))
end)

test("somebody who has switched the card off is told straight away", function()
	assert(commander({ guideOff = true, step = NONE, first = NONE }))
	assert(kaiju({ guideOff = true, step = NONE, first = NONE }))
end)

test("no kaiju wakes so near a city that nothing would ever be held back", function()
	local WorldPlan = require("./support/plan")()
	for _, lair in WorldPlan.Lairs do
		for _, city in WorldPlan.Get().cities do
			local x, z = city.center.X - lair.center.X, city.center.Z - lair.center.Z
			local distance = math.sqrt(x * x + z * z)
			assert(distance > OpeningRules.NearCity + 300, `{lair.name} to {city.displayName}`)
		end
	end
end)

print(`OPENING RULES: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
