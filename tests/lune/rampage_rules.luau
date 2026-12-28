--!strict

-- Run via: lune run tests/lune/rampage_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local RampageRules = require("../../src/shared/RampageRules")

-- The numbers the game plays with, so that a change to them is tried here as well.
local function load(name: string): any
	local path = `src/shared/{name}.luau`
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = { Vector3 = roblox.Vector3, Color3 = roblox.Color3 } :: { [string]: any },
	})()
end
local CONFIG = load("Config")
local TUNING: RampageRules.Tuning = CONFIG.Rampage
local SMASH: number = CONFIG.Combat.BasicAttackDamage
local THRESHOLDS: { number } = load("EconomyContract").EvolutionThresholds
local TOP = TUNING.Steps[#TUNING.Steps]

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

-- Breaks `count` things, one every `every` seconds. Returns what it came to, the steps on
-- the way and the time of the last.
local function smash(
	chain: RampageRules.Chain,
	count: number,
	from: number,
	every: number,
	weight: number?
): (RampageRules.Chain, { number }, number)
	local steps, now = {}, from
	for index = 1, count do
		now = from + (index - 1) * every
		local step: number?
		chain, step = RampageRules.Hit(TUNING, chain, weight or 1, now)
		if step then
			table.insert(steps, step)
		end
	end
	return chain, steps, now
end

test("things broken in quick succession add up, and each buys more time", function()
	local chain, _, now = smash(RampageRules.New(), 4, 100, 3)
	assert(chain.count == 4 and chain.endsAt == now + TUNING.ChainSeconds)
end)

test("a chain that is left alone is gone, and the next hit starts at one", function()
	local chain, _, now = smash(RampageRules.New(), 7, 100, 1)
	local late = now + TUNING.ChainSeconds
	assert(RampageRules.Settle(chain, late - 0.1).count == 7)
	assert(RampageRules.Settle(chain, late).count == 0)
	local again = RampageRules.Hit(TUNING, chain, 1, late)
	assert(again.count == 1 and again.step == 0)
end)

test("every step comes once, in order, and the last is a rampage", function()
	local chain, steps, now = smash(RampageRules.New(), TOP, 100, 0.5)
	assert(table.concat(steps, ",") == "1,2,3", table.concat(steps, ","))
	assert(RampageRules.IsRaging(chain, now) and #RampageRules.Words == #TUNING.Steps)
	assert(not RampageRules.IsRaging(chain, now + TUNING.Seconds))
end)

test("two bites of the pack count as one hit", function()
	local chain, steps = smash(RampageRules.New(), 9, 100, 1, TUNING.PackShare)
	assert(chain.count == 4.5 and #steps == 0)
	assert(#select(2, smash(chain, 1, 109, 1, TUNING.PackShare)) == 1)
end)

test("a chain does not run out in the middle of a rampage, and is new after it", function()
	local chain, _, now = smash(RampageRules.New(), TOP, 100, 0.5)
	assert(RampageRules.Settle(chain, now + TUNING.Seconds - 0.1).count == TOP)
	assert(RampageRules.Settle(chain, now + TUNING.Seconds).count == 0)
	local more, steps = smash(chain, 3, now + 1, 1)
	assert(more.count == TOP + 3 and #steps == 0 and more.ragesUntil == chain.ragesUntil)
end)

test("the next rampage waits for the rest, however long the chain", function()
	local chain, _, now = smash(RampageRules.New(), TOP, 100, 0.5)
	local from = now + TUNING.Seconds + 0.1
	local resting, steps, last = smash(chain, TOP, from, 2.7)
	assert(last < chain.restedAt, "the test has to end before the rest does")
	assert(table.concat(steps, ",") == "1,2" and not RampageRules.IsRaging(resting, last))
	-- Kept up until it has rested, the very next hit does it.
	resting, steps = smash(resting, 1, chain.restedAt - 1, 1)
	assert(#steps == 0, "still resting")
	resting, steps = smash(resting, 1, chain.restedAt, 1)
	assert(steps[1] == 3, "rested, and still going")
end)

test("a full ring is a rampage of its own, and takes nothing from the next one earned", function()
	local chain = RampageRules.Enrage(TUNING, RampageRules.New(), 100)
	assert(RampageRules.IsRaging(chain, 100 + TUNING.Seconds - 0.1))
	assert(chain.step == #TUNING.Steps and chain.restedAt == 0)
	local later = RampageRules.Settle(chain, 100 + TUNING.Seconds + 0.1)
	assert(later.step == 0 and later.count == 0)
	local _, steps = smash(later, TOP, 200, 0.5)
	assert(steps[#steps] == #TUNING.Steps, "the chain's own rampage was used up")
	-- In the middle of a chain it does not lose what there is.
	local running = smash(RampageRules.New(), TUNING.Steps[1], 10, 0.5)
	assert(RampageRules.Enrage(TUNING, running, 12).count == running.count)
end)

test("nothing is changed in place", function()
	local chain = table.freeze(RampageRules.New())
	RampageRules.Hit(TUNING, chain, 1, 5)
	assert(chain.count == 0)
end)

test("hammering a core and what falls by itself feed nothing", function()
	assert(RampageRules.Feeds("island_b12", false) and RampageRules.Feeds(nil, false))
	assert(not RampageRules.Feeds("core_central", false))
	assert(not RampageRules.Feeds("island_b12", true))
end)

test("a step never pays more than is left, and only whole energy", function()
	local last = #TUNING.StepEnergy
	assert(RampageRules.StepPay(TUNING, last, 100) == TUNING.StepEnergy[last])
	assert(RampageRules.StepPay(TUNING, last, 1.8) == 1)
	assert(RampageRules.StepPay(TUNING, last, 0.4) == 0)
end)

-- It is meant to be felt, not to win the round by itself (docs/DECISIONS.md).
test("chains bring an evolution no more than a fifth nearer", function()
	local whole, extra = 0, 0
	for level, threshold in THRESHOLDS do
		whole += threshold
		extra += RampageRules.Allowance(TUNING, THRESHOLDS, level - 1)
	end
	assert(extra / whole <= 0.201, string.format("%.3f", extra / whole))
end)

test(
	"feats bring an evolution no more than about a third nearer, however many there are",
	function()
		local levels = #THRESHOLDS
		for level = 0, levels - 1 do
			local paid = 0
			for _ = 1, 100 do
				paid += RampageRules.FeatPay(
					TUNING,
					THRESHOLDS,
					level,
					CONFIG.Rampage.Feats.Shaken.Energy,
					paid
				)
			end
			local share = paid / THRESHOLDS[level + 1]
			assert(share <= 0.35 and share > 0.3, `level {level}: {share}`)
		end
		-- Two torpedoes back and the submarine with them are worth all they say in the first.
		local feats = CONFIG.Rampage.Feats
		assert(
			RampageRules.FeatPay(TUNING, THRESHOLDS, 0, feats.Sunk.Energy, feats.Batted.Energy * 2)
				>= feats.Sunk.Energy - 1
		)
		assert(RampageRules.FeatPay(TUNING, THRESHOLDS, levels, 12, 0) == 12, "nothing at the top")
	end
)

test("a rampage saves a blow on every kind of building", function()
	-- WorldPlan.HealthFor, less the sheds that one blow flattens anyway.
	for _, health in { 6, 12, 20, 30 } do
		local calm = math.ceil(health / SMASH)
		local raging = math.ceil(health / (SMASH * TUNING.Strength))
		assert(raging < calm, `{health}: {raging} blows, and {calm} without`)
	end
end)

test("nobody is on a rampage more than a fifth of the time", function()
	assert(TUNING.Seconds / (TUNING.Seconds + TUNING.RestSeconds) <= 0.2)
end)

test("it walks through any building but a core and what shields it", function()
	assert(RampageRules.GivesWay("island_b12"))
	assert(not RampageRules.GivesWay("core_central") and not RampageRules.GivesWay("power_Z1"))
	assert(not RampageRules.GivesWay(nil), "something without a name")
end)

test("once it has evolved all it can, the allowance is the last one", function()
	local count = #THRESHOLDS
	assert(
		RampageRules.Allowance(TUNING, THRESHOLDS, count)
			== RampageRules.Allowance(TUNING, THRESHOLDS, count - 1)
	)
end)

test(
	"a commander is a trophy when the kaiju did it, and when they had been back a while",
	function()
		local trophy = CONFIG.Rampage.Trophy
		local isIts, isWorthIt = RampageRules.IsTrophy(trophy, 0.1, 200)
		assert(isIts and isWorthIt, "beaten fair and square")
		isIts, isWorthIt = RampageRules.IsTrophy(trophy, trophy.StruckSeconds + 1, 200)
		assert(not isIts and not isWorthIt, "they fell off a roof long after it hit them")
		isIts, isWorthIt = RampageRules.IsTrophy(trophy, 0.1, trophy.FreshSeconds - 1)
		assert(isIts and not isWorthIt, "waiting where they come back does not pay")
		assert(trophy.HealShare < CONFIG.Round.KaijuPowerStationHealFraction, "less than a station")
		assert(trophy.ChainHits < TUNING.Steps[1], "one commander is not a chain")
	end
)

test("a free rampage waits while a chain can still earn one of its own", function()
	assert(not RampageRules.IsClimbing(RampageRules.New(), 100), "nothing broken")
	local chain, _, now = smash(RampageRules.New(), 4, 100, 1)
	assert(RampageRules.IsClimbing(chain, now), "four in a row")
	local raging = smash(RampageRules.New(), TOP, 100, 1)
	assert(not RampageRules.IsClimbing(raging, 100 + TOP), "it has it")
	local free = RampageRules.Enrage(TUNING, RampageRules.New(), 100)
	assert(not RampageRules.IsClimbing(free, 101), "in the free one")
	-- What it breaks while the last one is resting earns nothing, so nothing is lost.
	local after, _, last = smash(raging, 3, raging.ragesUntil + 1, 1)
	assert(last < after.restedAt and not RampageRules.IsClimbing(after, last), "resting")
end)

test("both big attacks are ready again, but never two at once", function()
	local now, cooldown = 1000, 7.5
	local function waits(last: number): number
		return math.max(0, cooldown - (now - RampageRules.Recharged(last, cooldown, now)))
	end
	assert(waits(now - 6) == 0, "used a while ago")
	assert(waits(-math.huge) == 0, "never used")
	assert(waits(now - 100) == 0, "ready already")
	local during = waits(now - 1)
	assert(during > 3 and during < 4, `in the middle of one: {during}`)
end)

print(`\nrampage_rules: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
