--!strict

-- Standalone Lune tests for what shots are worth while the kaiju is down (JackpotRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/jackpot_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Jackpot = luau.load(fs.readFile("src/shared/JackpotRules.luau"), {
	debugName = "JackpotRules",
	environment = { math = math, table = table } :: { [string]: any },
})() :: any
local WeakSpot = luau.load(fs.readFile("src/shared/WeakSpotContract.luau"), {
	debugName = "WeakSpotContract",
	environment = { math = math, table = table, Color3 = roblox.Color3 } :: { [string]: any },
})() :: any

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

-- Four commanders' kaiju, and one commander's.
local FOUR, ONE = 16500, 8400

-- The extra harm of one fall, with this many people firing this hard.
local function fall(
	purse: any,
	now: number,
	health: number,
	people: number,
	damage: number,
	wait: number
): number
	local extra = 0
	local at = 0
	while at < WeakSpot.FallSeconds do
		for _ = 1, people do
			local _, more = Jackpot.Strike(purse, now + at, health, damage)
			extra += more
		end
		at += wait
	end
	return extra
end

test("it is worth what a yellow spot is worth", function()
	assert(Jackpot.Times == WeakSpot.DamageMultiplier)
	local dealt, extra = Jackpot.Strike(Jackpot.New(0), 0, FOUR, 10)
	assert(dealt == 25 and extra == 15)
end)

test("one commander with a blaster gets all of it, every time", function()
	local purse = Jackpot.New(0)
	-- A broken spot takes this long to come back, so nobody floors it more often for long.
	for round = 0, 5 do
		local extra = fall(purse, round * WeakSpot.BrokenSeconds, ONE, 1, 6 * 2, 0.35)
		assert(math.abs(extra - 8 * 12 * 1.5) < 0.01, `fall {round} gave {extra}`)
	end
end)

test("four commanders with blasters all get paid for a fall", function()
	local extra = fall(Jackpot.New(0), 0, FOUR, 4, 6, 0.35)
	assert(math.abs(extra - 4 * 8 * 9) < 0.01, `{extra}`)
end)

test("four rail guns or big guns cannot take more than the purse", function()
	local extra = fall(Jackpot.New(0), 0, FOUR, 4, 60, 0.5)
	-- It fills up a little while they are at it.
	local most = Jackpot.PurseShare * (1 + WeakSpot.FallSeconds / Jackpot.RefillSeconds)
	assert(extra <= FOUR * most, `{extra}`)
	assert(extra > FOUR * Jackpot.PurseShare * 0.95, "the purse was not used up")
end)

test("a minute of falling over again and again costs a tenth of its health at most", function()
	local purse = Jackpot.New(0)
	local extra = 0
	for round = 0, 4 do
		extra += fall(purse, round * WeakSpot.FallRestSeconds, FOUR, 4, 60, 0.5)
	end
	assert(extra <= FOUR * 0.1, `{extra / FOUR}`)
end)

test("with the purse empty a shot does what it always does", function()
	local purse = Jackpot.New(0)
	Jackpot.Strike(purse, 0, FOUR, 1e6)
	local dealt, extra = Jackpot.Strike(purse, 0, FOUR, 10)
	assert(dealt == 10 and extra == 0)
	dealt = Jackpot.Strike(purse, Jackpot.RefillSeconds, FOUR, 10)
	assert(dealt == 25, "it did not fill up again")
end)

test("nothing silly gets through", function()
	local purse = Jackpot.New(0)
	assert(Jackpot.Strike(purse, 0, 0, 10) == 10)
	assert(Jackpot.Strike(purse, 0, FOUR, 0) == 0)
	Jackpot.Strike(purse, -100, FOUR, 10)
	assert(purse.full >= 0 and purse.full <= 1)
end)

print(`\n{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
