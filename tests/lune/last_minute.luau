--!strict

-- The last minute of a round (LastMinute): when it begins, what counts for more and what
-- does not, what that comes to at the most, and that nothing of it is left afterwards.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/last_minute.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local attributes = {} :: { [string]: any }
local writes = 0
local storage = {
	Shared = {
		FinishRules = "FinishRules",
		LastMinute = "LastMinute",
		TollRules = "TollRules",
	},
	GetAttribute = function(_, name: string): any
		return attributes[name]
	end,
	SetAttribute = function(_, name: string, value: any)
		writes += 1
		attributes[name] = value
	end,
}
local loaded = {} :: { [string]: any }
local function load(path: string): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			game = {
				GetService = function(): any
					return storage
				end,
			},
			require = function(name: string): any
				return loaded[name]
			end,
		} :: { [string]: any },
	})() :: any
end
local Minute = load("src/shared/LastMinute.luau")
loaded.LastMinute = Minute
loaded.FinishRules = load("src/shared/FinishRules.luau")
loaded.TollRules = load("src/shared/TollRules.luau")
local LastBlow = load("src/server/World/LastBlow.luau")
local Jackpot = load("src/shared/JackpotRules.luau")

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	attributes, writes = {}, 0
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

local function body(health: number): any
	local humanoid = { Health = health }
	function humanoid.TakeDamage(self: any, amount: number)
		self.Health = math.max(0, self.Health - amount)
	end
	return humanoid
end

test("it begins with sixty seconds to go", function()
	assert(not Minute.IsDue(60.1) and Minute.IsDue(60) and Minute.IsDue(0))
end)

test("only from then on does everything count for more", function()
	assert(not Minute.IsOn() and Minute.HitTimes() == 1)
	assert(LastBlow.Strike(body(1000), 100, "Shot") == 100)
	Minute.Set(true)
	assert(Minute.IsOn() and Minute.HitTimes() == 1.5)
	local humanoid = body(1000)
	-- What comes back is what is paid for and counted.
	assert(LastBlow.Strike(humanoid, 100, "Shot") == 150 and humanoid.Health == 850)
end)

test("the kaiju's blows do so on what the round is about, and nowhere else", function()
	Minute.Set(true)
	assert(Minute.BlowTimes(true, false) == 1.5)
	assert(Minute.BlowTimes(false, false) == 1, "a house in a town")
	assert(Minute.BlowTimes(true, true) == 1, "one falling house on the next")
	Minute.Set(false)
	assert(Minute.BlowTimes(true, false) == 1)
end)

test("on a floored kaiju a shot comes to 3.75 times, and a fall to 6% on top", function()
	Minute.Set(true)
	local most = 10000
	local purse = Jackpot.New(0)
	local dealt = Jackpot.Strike(purse, 0, most, 10)
	assert(math.abs(LastBlow.Strike(body(most), dealt, "Shot") - 37.5) < 1e-6)
	local extra = 0
	for _ = 1, 200 do
		local _, more = Jackpot.Strike(purse, 0, most, 50)
		extra += more
	end
	assert(extra * Minute.HitTimes() <= most * 0.06 + 1e-6)
end)

test("nothing of it is left once it is over, and it is not written over and over", function()
	for _ = 1, 20 do
		Minute.Set(true)
	end
	assert(writes == 1)
	Minute.Set(false)
	Minute.Set(false)
	assert(writes == 2 and next(attributes) == nil and Minute.HitTimes() == 1)
end)

print(`last_minute: {passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
