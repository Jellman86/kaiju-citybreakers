--!strict

-- When the heart of a core comes out and what it does (HeartRules, GrabRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/heart_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local function shared(name: string, needs: any): any
	return luau.load(fs.readFile(`src/shared/{name}.luau`), {
		debugName = name,
		environment = {
			math = math,
			table = table,
			string = string,
			type = type,
			tonumber = tonumber,
			Vector3 = roblox.Vector3,
			script = { Parent = { CarryRules = "CarryRules" } },
			require = function()
				return needs
			end,
		} :: { [string]: any },
	})() :: any
end
local HeartRules = shared("HeartRules", nil)
local CarryRules = shared("CarryRules", nil)
local GrabRules = shared("GrabRules", CarryRules)
local GuideRules = shared("GuideRules", nil)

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

test("a heart is loose in the last fifth, and never in a core that is down", function()
	assert(HeartRules.IsLoose(34, 170) and HeartRules.IsLoose(1, 170))
	assert(not HeartRules.IsLoose(35, 170), "still too much of it")
	for _, health in { 0, -3, "10", {} } :: { any } do
		assert(not HeartRules.IsLoose(health, 170))
	end
	assert(not HeartRules.IsLoose(nil, 170) and not HeartRules.IsLoose(10, nil))
	assert(not HeartRules.IsLoose(10, 0))
end)

test("the guide speaks of it from the same moment", function()
	assert(GuideRules.HeartShare == HeartRules.Share)
end)

test("its commander is told on the way down, before it can be taken, and not after", function()
	assert(HeartRules.CriticalShare > HeartRules.Share)
	assert(HeartRules.IsCritical(0.29, 0.33) and HeartRules.IsCritical(0.1, 0.5))
	assert(not HeartRules.IsCritical(0.25, 0.28), "that was said")
	assert(not HeartRules.IsCritical(0, 0.4), "it is gone")
	assert(not HeartRules.IsCritical(0.28, nil), "just joined")
end)

test("a request can name one, and nothing else is taken for one", function()
	local named = GrabRules.Parse(GrabRules.HeartId("core_CentralCity"))
	assert(named and named.what == "Heart" and named.id == "core_CentralCity")
	assert(GrabRules.Parse(GrabRules.StructureId("core_CentralCity")).what == "Structure")
	assert(GrabRules.Parse("H") == nil and GrabRules.Parse("H:") == nil)
end)

test("it is the biggest thing there is to throw", function()
	for kind, load in GrabRules.Loads do
		for name, value in load do
			assert(HeartRules.Load[name] >= value, `{kind} does more {name}`)
		end
	end
	assert(HeartRules.Load.splash > GrabRules.Loads.Tank.splash * 2)
	assert(HeartRules.Load.humanDamage < 100, "a commander in full health lives")
end)

test("the player's own device throws it before the server has to", function()
	assert(HeartRules.OwnSeconds < HeartRules.HoldSeconds - 0.2)
	assert(HeartRules.OwnSeconds > CarryRules.LiftSeconds * 4)
end)

test("the last one does not keep anybody waiting", function()
	assert(HeartRules.LastOwnSeconds < HeartRules.LastHoldSeconds - 0.2)
	assert(HeartRules.LastOwnSeconds > CarryRules.LiftSeconds * 4)
	assert(HeartRules.LastHoldSeconds < HeartRules.LastLimitSeconds)
	assert(HeartRules.AiHoldSeconds < HeartRules.LastHoldSeconds)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
