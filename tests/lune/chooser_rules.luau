--!strict

-- Which questions the PLAY pad asks, and what is set for somebody's first game
-- (ChooserRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/chooser_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ChooserRules =
	luau.load(fs.readFile("src/shared/ChooserRules.luau"), { debugName = "ChooserRules" })() :: any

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

local function steps(side: string, kaiju: number, cities: number): string
	return table.concat(ChooserRules.Steps(side, kaiju, cities), " ")
end

local MAPS = { "island", "deep", "moon" }
local function ready(...: string): (string) -> boolean
	local list = { ... }
	return function(id)
		return table.find(list, id) ~= nil
	end
end

test("the usual questions, and the last one by side", function()
	assert(steps("Kaiju", 2, 4) == "Map Mode Side Kaiju")
	assert(steps("Commander", 2, 4) == "Map Mode Side City")
end)

test("a first game is not asked how to play, and is asked for a map all the same", function()
	assert(table.concat(ChooserRules.Steps("Kaiju", 2, 4, true), " ") == "Map Side Kaiju")
	assert(table.concat(ChooserRules.Steps("Commander", 1, 4, true), " ") == "Map Side City")
end)

test("whether the computer plays too is asked before the city, new or not", function()
	local list = ChooserRules.Steps("Commander", 1, 4, false, true)
	assert(table.concat(list, " ") == "Map Mode Side Fill City")
	list = ChooserRules.Steps("Commander", 1, 4, true, true)
	assert(table.concat(list, " ") == "Map Side Fill City")
	list = ChooserRules.Steps("Kaiju", 1, 4, true, true)
	assert(table.concat(list, " ") == "Map Side Fill")
end)

test("no question that has only one answer", function()
	assert(steps("Kaiju", 1, 4) == "Map Mode Side", "The Deep and The Moon have one kaiju")
	assert(steps("Commander", 1, 4) == "Map Mode Side City")
	assert(steps("Commander", 2, 1) == "Map Mode Side")
end)

test("after the last answer there is nothing more to ask", function()
	local usual = ChooserRules.Steps("Kaiju", 2, 4)
	assert(ChooserRules.After(usual, "Map") == "Mode")
	assert(ChooserRules.After(usual, "Side") == "Kaiju")
	assert(ChooserRules.After(usual, "Kaiju") == nil)
	assert(ChooserRules.After(ChooserRules.Steps("Kaiju", 1, 4), "Side") == nil)
	assert(ChooserRules.Before(usual, "Map") == nil)
	assert(ChooserRules.Before(usual, "Side") == "Mode")
	-- Looked at from a question that this side is not asked.
	assert(ChooserRules.Before(usual, "City") == "Side")
end)

test("what is marked for a first game is the map most people want", function()
	local suggest = ChooserRules.Suggest
	assert(suggest(MAPS, { "moon", "deep", "moon" }, ready("island"), "island") == "moon")
	-- As many votes each: the one that is there already.
	assert(suggest(MAPS, { "deep", "moon" }, ready("moon"), "island") == "moon")
	assert(suggest(MAPS, { "deep", "moon" }, ready(), "island") == "deep")
end)

test("with no votes it is on a map that is ready, and otherwise on the first", function()
	local suggest = ChooserRules.Suggest
	assert(suggest(MAPS, {}, ready("deep", "moon"), "island") == "deep")
	assert(suggest(MAPS, {}, ready("island", "deep"), "island") == "island")
	assert(suggest(MAPS, {}, ready(), "island") == "island")
end)

test("a vote for something that is not there counts for nothing", function()
	local suggest = ChooserRules.Suggest
	assert(suggest(MAPS, { "atlantis", "atlantis", "deep" }, ready(), "island") == "deep")
	assert(suggest(MAPS, { "atlantis" }, ready("moon"), "island") == "moon")
end)

print(`CHOOSER RULES: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
