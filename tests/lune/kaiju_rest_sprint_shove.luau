--!strict

-- A kaiju's run, how it gets its strength back, and the wave that throws things off it.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/kaiju_rest_sprint_shove.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local function load(path: string): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = setmetatable({ Vector3 = Vector3 }, { __index = _G }) :: any,
	})()
end
local KaijuRest = load("src/shared/KaijuRest.luau")
local KaijuSprint = load("src/shared/KaijuSprint.luau")
local ShoveRules = load("src/shared/ShoveRules.luau")
local config = load("src/shared/Config.luau")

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

local STEP = 1 / 30

test("away from the cities it is whole again in about half a minute", function()
	local rate, pace = KaijuRest.Rate(true, 10, false)
	assert(pace == "Fast" and 1 / rate > 20 and 1 / rate < 40, `{1 / rate} seconds`)
end)

test("being shot at stops the fast healing, wherever it is", function()
	local rate, pace = KaijuRest.Rate(true, 0, false)
	assert(pace == "Slow" and rate < KaijuRest.Rate(true, 10, false) / 3)
	assert(KaijuRest.Rate(false, 1, false) == 0, "and all of it in a city")
end)

test("a city left alone heals it far slower than the country does", function()
	local rate, pace = KaijuRest.Rate(false, 30, false)
	assert(pace == "Slow" and rate > 0 and rate < KaijuRest.Rate(true, 30, false) / 4)
end)

test("a kaiju played by the computer heals at less than half of that", function()
	assert(KaijuRest.Rate(true, 10, true) < KaijuRest.Rate(true, 10, false) / 2)
end)

local function runFor(state: any, seconds: number, wants: boolean, moving: boolean): number
	local ran = 0
	for _ = 1, math.floor(seconds / STEP) do
		if KaijuSprint.Step(state, wants, moving, STEP) then
			ran += STEP
		end
	end
	return ran
end

test("a run lasts as long as it says, and then it is spent", function()
	local state = KaijuSprint.New()
	local ran = runFor(state, KaijuSprint.Seconds + 0.5, true, true)
	assert(math.abs(ran - KaijuSprint.Seconds) < 0.2, `it ran for {ran}`)
	assert(not state.running)
end)

test("holding the button for ever is no faster than letting it rest", function()
	local ran = runFor(KaijuSprint.New(), 60, true, true)
	assert(ran < 60 * 0.45, `it ran {ran} of 60 seconds`)
end)

test("standing still costs nothing", function()
	local state = KaijuSprint.New()
	assert(runFor(state, 5, true, false) == 0 and state.left == 1)
end)

test("out in the country a run lasts three times as long, and still ends", function()
	local state, ran = KaijuSprint.New(), 0
	for _ = 1, 60 / STEP do
		if not KaijuSprint.Step(state, true, true, STEP, true) then
			break
		end
		ran += STEP
	end
	assert(math.abs(ran - KaijuSprint.Seconds * 3) < 0.3, `it ran for {ran}`)
end)

test("it gets its breath back", function()
	local state = KaijuSprint.New()
	runFor(state, KaijuSprint.Seconds + 0.1, true, true)
	runFor(state, KaijuSprint.RefillSeconds + KaijuSprint.BreathSeconds + 0.2, false, true)
	assert(state.left > 0.99, `{state.left}`)
end)

test("the wave reaches much further than the blow, and hurts far less", function()
	local rings = config.Combat.QuakeRings
	assert(ShoveRules.Radius("Quake") > rings[#rings].radius * 1.4)
	assert(ShoveRules.Radius("Clap") > config.Combat.ClapRadius * 1.4)
	assert(ShoveRules.Damage < rings[#rings].humanDamage)
	assert(ShoveRules.Damage <= config.Human.MaxHealth * 0.15, "light damage")
end)

test("it is hardest beside the kaiju and ends at its edge", function()
	local radius = ShoveRules.Radius("Clap")
	local center = Vector3.new(100, 0, -40)
	local near = ShoveRules.Strength("Clap", center, center + Vector3.new(10, 0, 0))
	local far = ShoveRules.Strength("Clap", center, center + Vector3.new(radius - 1, 0, 0))
	assert(near > 0.9 and far > 0.35 and far < 0.5, `{near}, {far}`)
	assert(ShoveRules.Strength("Clap", center, center + Vector3.new(radius + 1, 0, 0)) == nil)
	assert(ShoveRules.Strength("Clap", center, center + Vector3.new(0, 400, 0)) == nil, "too high")
end)

test("everything goes straight out from the middle, along the ground", function()
	local way = ShoveRules.Way(Vector3.zero, Vector3.new(30, 60, 0))
	assert((way - Vector3.xAxis).Magnitude < 0.001)
	assert(ShoveRules.Way(Vector3.zero, Vector3.new(0, 50, 0)).Magnitude > 0.99, "right above it")
end)

print(`\nSummary: {passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
