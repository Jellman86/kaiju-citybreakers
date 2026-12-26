--!strict

-- Run via: lune run tests/lune/leap_rules.luau
local process = require("@lune/process")
local LeapRules = require("../../src/shared/LeapRules")

local GRAVITY = 196.2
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

local function ask(changes: { [string]: any }?): LeapRules.Ask
	local base = { grounded = true, rested = 5, busy = false } :: { [string]: any }
	for key, value in changes or {} do
		base[key] = value
	end
	return base :: any
end

test("it jumps when it stands on the ground with nothing else to do", function()
	assert(LeapRules.CanLeap(ask()))
end)

test("no jumping in the air, in the middle of an attack, or the moment it is down", function()
	assert(not LeapRules.CanLeap(ask({ grounded = false })))
	assert(not LeapRules.CanLeap(ask({ busy = true })))
	assert(not LeapRules.CanLeap(ask({ rested = LeapRules.RestSeconds / 2 })))
end)

test("the leap reaches the height it is meant to", function()
	local speed = LeapRules.Speed(GRAVITY)
	assert(math.abs(speed * speed / (2 * GRAVITY) - LeapRules.Height) < 0.01)
end)

test("it is heavy, but down again before it gets dull", function()
	local seconds = LeapRules.Airtime(GRAVITY)
	assert(seconds > 0.9 and seconds < 1.6, seconds)
end)

test("the street feels a leap, and not a step off a kerb", function()
	assert(LeapRules.IsLanding(LeapRules.Speed(GRAVITY), true))
	assert(not LeapRules.IsLanding(LeapRules.Speed(GRAVITY), false))
	-- A fall of six studs.
	assert(not LeapRules.IsLanding(math.sqrt(2 * GRAVITY * 6), true))
end)

print(`\nleap_rules: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
