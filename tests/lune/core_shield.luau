--!strict

-- Standalone Lune tests for the shield every core starts behind (CoreShield).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/core_shield.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local CoreShield = luau.load(fs.readFile("src/shared/CoreShield.luau"), {
	debugName = "CoreShield",
	environment = { math = math, table = table, string = string, type = type } :: { [string]: any },
})()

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

test("a shield is up until its moment and down from then on", function()
	assert(CoreShield.IsUp(100, 99.9), "down too early")
	assert(not CoreShield.IsUp(100, 100), "still up at the moment itself")
	assert(not CoreShield.IsUp(100, 130), "still up long after")
	assert(CoreShield.SecondsLeft(100, 130) == 0, "seconds left went below nothing")
end)

test("a power station holds a shield up however long it takes", function()
	assert(CoreShield.Holds(true, nil, 5000), "down with the station still standing")
	assert(CoreShield.Holds(true, 100, 5000), "a station's shield ran out")
	assert(CoreShield.Holds(nil, 100, 50), "a station's own shield is not there")
	assert(not CoreShield.Holds(nil, 100, 100), "up with no station and no time left")
	assert(not CoreShield.Holds("yes", nil, 5), "held up by a bad value")
end)

test("a building that never had a shield has none", function()
	assert(not CoreShield.IsUp(nil, 5), "a shield from nowhere")
	assert(not CoreShield.IsUp("100", 5), "a shield from a bad value")
end)

test("the fewer cores there are to defend, the tougher each one is", function()
	local before = 0
	for cores = 1, 4 do
		local share = CoreShield.DamageShare(cores, cores)
		assert(share > before and share <= 1, `{cores} cores: {share}`)
		before = share
	end
	assert(CoreShield.DamageShare(4, 4) == 1, "a full game changed")
end)

test("a repair undoes about as many blows however few cores there are", function()
	assert(CoreShield.Mend(170, 0.25, 1) == 43, "a full game changed")
	local most = 0
	for cores = 1, 4 do
		local share = CoreShield.DamageShare(cores, cores)
		most = math.max(most, CoreShield.Mend(170, 0.25, share) / share)
	end
	assert(most <= 43 * 1.3, `worth {most} of damage in a small game`)
	assert(CoreShield.Mend(1, 0.01, 0.4) == 1, "a repair that mends nothing")
end)

test("all the cores together take longer to break the more there are", function()
	local before = 0
	for cores = 1, 4 do
		local work = cores / CoreShield.DamageShare(cores, cores)
		assert(work > before, `{cores} cores are less work than {cores - 1}`)
		before = work
	end
end)

test("cities run by the computer are left as they were", function()
	assert(CoreShield.DamageShare(0, 3) == 1, "a lone kaiju's cores changed")
end)

test("the clock counts the last second as one", function()
	assert(CoreShield.Clock(75) == "1:15", CoreShield.Clock(75))
	assert(CoreShield.Clock(0.2) == "0:01", CoreShield.Clock(0.2))
	assert(CoreShield.Clock(0) == "0:00", CoreShield.Clock(0))
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
