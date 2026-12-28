--!strict

-- Run via: lune run tests/lune/challenge_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local ChallengeRules = require("../../src/shared/ChallengeRules")

local function load(name: string, environment: { [string]: any }): any
	local path = `src/shared/{name}.luau`
	return luau.load(fs.readFile(path), { debugName = path, environment = environment })()
end
local TUNING: ChallengeRules.Tuning = load("Config", { Vector3 = roblox.Vector3 }).Rampage.Challenge
local ShuffleBag = load("ShuffleBag", {
	Random = {
		new = function()
			return {
				NextInteger = function(_, low: number, high: number)
					return math.random(low, high)
				end,
			}
		end,
	},
})
math.randomseed(11)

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

local function with(base: { [string]: any }, changes: { [string]: any }?): any
	local made = table.clone(base)
	for key, value in changes or {} do
		made[key] = value
	end
	return made
end

-- Alone in the open, with nothing to do.
local EMPTY = {
	mapId = "island",
	power = "Clap",
	leaps = false,
	isYoung = false,
	hasCars = false,
	guns = 0,
	launchers = 0,
	buildings = 0,
	fliers = 0,
	tanks = 0,
	health = 0.4,
	inCity = false,
}
-- In the middle of everything.
local BUSY = with(EMPTY, {
	hasCars = true,
	guns = 6,
	launchers = 1,
	buildings = 40,
	fliers = 2,
	tanks = 2,
	town = { id = "Town1", left = 8 },
	wild = { name = "Mirror Lake", walkSeconds = 10, secondsLeft = 60 },
})
local MOMENT = { elapsed = 200, left = 400, isBusy = false, hasLearnt = true }

local function offers(goal: string, field: any): boolean
	for _, number in ChallengeRules.Suitable(TUNING, field) do
		if ChallengeRules.Order[number] == goal then
			return true
		end
	end
	return false
end

local function begin(goal: string, field: any?): ChallengeRules.Challenge
	local number = table.find(ChallengeRules.Order, goal) :: number
	return ChallengeRules.Begin(TUNING, number, field or BUSY, 100)
end

test("alone in the open there is nothing to ask for", function()
	assert(#ChallengeRules.Suitable(TUNING, EMPTY) == 0)
end)

test("each goal needs what it is about", function()
	assert(offers("Cars", with(EMPTY, { hasCars = true })))
	assert(offers("Guns", BUSY) and not offers("Guns", with(BUSY, { guns = 2 })))
	assert(offers("Flier", with(EMPTY, { fliers = 1 })))
	assert(offers("Chain", with(EMPTY, { buildings = 30 })))
	assert(not offers("Chain", with(EMPTY, { buildings = 5 })))
end)

test("a kaiju that has not evolved is not sent at guns", function()
	assert(not offers("Guns", with(BUSY, { isYoung = true })))
end)

test("staying untouched is not asked for among guns", function()
	assert(offers("Untouched", with(EMPTY, { buildings = 12, guns = 1 })))
	assert(not offers("Untouched", BUSY))
end)

test("only a clap or a whirlpool can swat, and only what is being fired", function()
	assert(offers("Missile", BUSY) and offers("Missile", with(BUSY, { power = "Whirlpool" })))
	assert(not offers("Missile", with(BUSY, { power = "Quake" })))
	assert(not offers("Missile", with(BUSY, { launchers = 0 })))
end)

test("only a kaiju that leaps is asked to land on a tank", function()
	assert(not offers("TankLanding", BUSY))
	assert(offers("TankLanding", with(BUSY, { leaps = true })))
end)

test("a wild place has to be near enough to get there in time", function()
	local function at(walk: number, left: number): boolean
		local wild = { name = "Mirror Lake", walkSeconds = walk, secondsLeft = left }
		return offers("Wild", with(EMPTY, { wild = wild }))
	end
	assert(at(20, 60) and not at(20, 25) and not at(TUNING.WildWalkSeconds + 1, 90))
end)

test("nobody is sent off for a rest while they are well, or in the middle of a city", function()
	local wild = { name = "Mirror Lake", walkSeconds = 20, secondsLeft = 60 }
	assert(offers("Wild", with(EMPTY, { wild = wild })))
	assert(not offers("Wild", with(EMPTY, { wild = wild, health = 0.9 })))
	assert(not offers("Wild", with(EMPTY, { wild = wild, inCity = true })))
end)

test("a town is asked for when it is nearly gone, not whole and not flat", function()
	local function left(count: number): boolean
		return offers("Town", with(EMPTY, { town = { id = "Town1", left = count } }))
	end
	assert(left(TUNING.TownLeast) and left(TUNING.TownMost))
	assert(not left(TUNING.TownLeast - 1) and not left(TUNING.TownMost + 1))
end)

test("the same goal is never offered twice running", function()
	local field = with(EMPTY, { hasCars = true })
	assert(#ChallengeRules.Suitable(TUNING, field) == 1)
	assert(#ChallengeRules.Suitable(TUNING, field, 1) == 0)
	assert(#ChallengeRules.Suitable(TUNING, field, 2) == 1)
end)

test("no repeats until every suitable one has been had, whatever is suitable when", function()
	for _ = 1, 200 do
		local bag = ShuffleBag.new()
		-- As RampageService fills it: every goal is in it from the start.
		for number in ChallengeRules.Order do
			bag:Return(number)
		end
		local had = {} :: { [number]: boolean }
		local last: number? = nil
		for _ = 1, 9 do
			local field = with(BUSY, {
				leaps = math.random() < 0.5,
				hasCars = math.random() < 0.5,
				fliers = math.random(0, 1),
			})
			local suitable = ChallengeRules.Suitable(TUNING, field, last)
			local candidates, isNew = {}, false
			for _, number in suitable do
				table.insert(candidates, { id = number, optOut = false })
				isNew = isNew or not had[number]
			end
			local drawn = bag:Draw(candidates) :: number
			if not isNew then
				break
			end
			assert(not had[drawn], `{ChallengeRules.Order[drawn]} came again too soon`)
			had[drawn], last = true, drawn
		end
	end
end)

test("not in the first minute, while learning, reading or choosing, or at the end", function()
	assert(ChallengeRules.MayStart(TUNING, with(MOMENT)))
	for _, change in
		{
			{ elapsed = 59 },
			{ left = 20 },
			{ hasLearnt = false },
			{ isBusy = true },
			{ weakestCore = 0.2 },
		} :: { any }
	do
		assert(not ChallengeRules.MayStart(TUNING, with(MOMENT, change)))
	end
	assert(ChallengeRules.MayStart(TUNING, with(MOMENT, { weakestCore = 0.9 })))
end)

test("it has learnt once it has used all three attacks, or evolved, or had time", function()
	local all = { smash = true, special = true, power = true }
	local two = { smash = true, special = true }
	assert(ChallengeRules.HasLearnt(TUNING, 0, all, 60))
	assert(ChallengeRules.HasLearnt(TUNING, 1, {}, 60))
	assert(not ChallengeRules.HasLearnt(TUNING, 0, two, 60))
	assert(ChallengeRules.HasLearnt(TUNING, 0, two, TUNING.LearntAnywaySeconds))
	assert(not ChallengeRules.HasLearnt(TUNING, 0, {}, 500))
	-- In a first round there is one card until it has evolved.
	assert(not ChallengeRules.HasLearnt(TUNING, 0, all, 500, true))
	assert(ChallengeRules.HasLearnt(TUNING, 1, all, 60, true))
end)

test("one under way is taken back only when a core is about to fall", function()
	assert(ChallengeRules.IsCalledOff(TUNING, with(MOMENT, { weakestCore = 0.1 })))
	assert(not ChallengeRules.IsCalledOff(TUNING, with(MOMENT, { isBusy = true })))
end)

test("only what it is about counts, and it is done at its number", function()
	local challenge = begin("Guns")
	challenge = ChallengeRules.Note(challenge, { kind = "Building" })
	assert(challenge.count == 0)
	for index = 1, 3 do
		assert(not ChallengeRules.IsDone(challenge))
		challenge = ChallengeRules.Note(challenge, { kind = "Gun" })
		assert(challenge.count == index)
	end
	assert(ChallengeRules.IsDone(challenge))
end)

test("being hit starts the untouched one again, and no other", function()
	local careful = ChallengeRules.Note(begin("Untouched"), { kind = "Building" })
	assert(careful.count == 1)
	assert(ChallengeRules.Note(careful, { kind = "Hurt" }).count == 0)
	local guns = ChallengeRules.Note(begin("Guns"), { kind = "Gun" })
	assert(ChallengeRules.Note(guns, { kind = "Hurt" }).count == 1)
end)

test("only buildings of that town clear that town", function()
	local town = begin("Town")
	assert(town.target == 8 and town.place == "Town1")
	assert(ChallengeRules.Note(town, { kind = "Building", townId = "Town2" }).count == 0)
	assert(ChallengeRules.Note(town, { kind = "Building", townId = "Town1" }).count == 1)
end)

test("a chain counts as its longest, not as the sum of its hits", function()
	local chain = begin("Chain")
	for _, amount in { 1, 2.5, 6, 1 } do
		chain = ChallengeRules.Note(chain, { kind = "Chain", amount = amount })
	end
	assert(chain.count == 6)
end)

test("a wild place gives no longer than it stays awake", function()
	assert(begin("Wild").endsAt == 160 and begin("Wild").place == "Mirror Lake")
end)

test("every goal has numbers, words that fit and a picture", function()
	for _, goal in ChallengeRules.Order do
		assert(TUNING.Goals[goal] and ChallengeRules.Icon[goal], goal)
		for _, map in { "island", "deep", "moon" } do
			for _, power in { "Clap", "Quake", "Whirlpool" } do
				local title, detail = ChallengeRules.Say(goal, 12, "Whispering Wood", map, power)
				assert(#title > 0 and #title <= 40, title)
				assert(#detail > 0 and #detail <= 104, detail)
			end
		end
	end
end)

print(`\nchallenge_rules: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
