--!strict

-- Standalone Lune tests for the shield a power station holds over its core (CoreShield).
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

test("only a standing power station holds a shield up", function()
	assert(CoreShield.Holds(true), "down with the station still standing")
	assert(not CoreShield.Holds(nil), "a shield from nowhere")
	assert(not CoreShield.Holds("yes"), "held up by a bad value")
end)

test("the first blow anywhere turns PREPARE into FIGHT", function()
	local function core(health: number, power: number?, isOpen: boolean?): any
		return {
			health = health,
			maxHealth = 170,
			power = if power then { health = power, maxHealth = 90, locked = not isOpen } else nil,
		}
	end
	assert(not CoreShield.IsUnderAttack({}), "with no city")
	assert(not CoreShield.IsUnderAttack({ core(170, 90), core(170, 90) }), "nothing is hit")
	assert(CoreShield.IsUnderAttack({ core(170, 90), core(170, 84) }), "a station is hit")
	assert(CoreShield.IsUnderAttack({ core(150), core(170, 90) }), "a core is hit")
	assert(CoreShield.IsUnderAttack({ core(170, 90, true) }), "the kaiju is strong enough now")
end)

test("a kaiju is too weak for a city until it has evolved once", function()
	assert(CoreShield.IsYoung(nil) and CoreShield.IsYoung(0), "grown up from the start")
	assert(not CoreShield.IsYoung(1) and not CoreShield.IsYoung(3), "young for ever")
end)

test("the fewer cores there are to defend, the tougher each one is", function()
	local before = 0
	for cores = 1, 4 do
		local share = CoreShield.DamageShare(cores, cores)
		assert(share > before and share <= 1, `{cores} cores: {share}`)
		before = share
	end
	assert(CoreShield.DamageShare(4, 4) > 0.65, "a fist hardly scratches a core in a full game")
end)

test("a repair undoes about as many blows however few cores there are", function()
	assert(CoreShield.Mend(170, 0.25, 1) == 43, "a mend without a shield changed")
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

test("anything but a plain fist does more to a core, and never more than all", function()
	for cores = 1, 4 do
		local share = CoreShield.DamageShare(cores, cores)
		local other = CoreShield.OtherShare(share)
		assert(other >= share and other <= 1, `{cores} cores: {other}`)
	end
	local least = CoreShield.DamageShare(1, 1)
	assert(CoreShield.OtherShare(least) > least * 1.6, "no better than a fist")
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
