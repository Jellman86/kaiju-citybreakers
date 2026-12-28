--!strict

-- How tough the computer's kaiju is for two or more commanders, and how that follows what
-- they win and lose (TeamTuning).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/team_tuning.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local function load(name: string): any
	return luau.load(fs.readFile(`src/shared/{name}.luau`), { debugName = name })()
end
local TeamTuning, SoloTuning = load("TeamTuning"), load("SoloTuning")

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

test("the more commanders, the more it can take, and always more than against one", function()
	local before = SoloTuning.KaijuHealth(SoloTuning.First)
	for commanders = 2, 4 do
		local health = TeamTuning.KaijuHealth(commanders, nil)
		assert(health > before, `{commanders}: {health}`)
		before = health
	end
	assert(TeamTuning.KaijuHealth(5, nil) == before, "five as for four")
	assert(TeamTuning.KaijuHealth(1, nil) == 1, "one alone has a tuning of their own")
end)

test("winning makes the next one harder, losing easier, within limits", function()
	local level = TeamTuning.LevelOf({ nil :: any })
	assert(level == TeamTuning.First, "where everybody starts")
	for _ = 1, 8 do
		local after = TeamTuning.After(level, true)
		assert(TeamTuning.KaijuHealth(2, after) >= TeamTuning.KaijuHealth(2, level), "harder")
		level = after
	end
	assert(level == TeamTuning.Hardest, "stops at the hardest")
	for _ = 1, 8 do
		level = TeamTuning.After(level, false)
	end
	assert(level == TeamTuning.Easiest, "stops at the easiest")
	assert(TeamTuning.KaijuHealth(2, level) >= 1, "and is never softer than it once was")
end)

test("a new friend brings the level towards the middle", function()
	assert(TeamTuning.LevelOf({ 3, 1 }) == 2, "half way")
	assert(TeamTuning.LevelOf({ 3, 3, "x" }) == 2, "one who has none counts as new")
	assert(TeamTuning.LevelOf({}) == TeamTuning.First, "nobody")
	assert(TeamTuning.Clamp(0 / 0) == TeamTuning.First, "not a number")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
