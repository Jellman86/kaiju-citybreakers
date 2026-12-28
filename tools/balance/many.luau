--!strict

-- Plays many whole rounds of each sort and says who wins them, how long they take and how
-- near it was. Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/rounds.luau
-- What it is good for: comparing two sets of numbers. What it is not: telling how a real
-- round goes. docs/DECISIONS.md says how sure each line is.

local roblox = require("@lune/roblox")
local Round = require("./round")
local load = require("./shared")

local KaijuRoster = load("KaijuRoster")
local RunRules = load("RunRules")
local SoloTuning = load("SoloTuning")
local TRIES = 160
local MAPS = { "island", "deep", "moon" }

local Rounds = {}

local function clock(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function middle(list: { number }): number
	if #list == 0 then
		return 0
	end
	table.sort(list)
	return list[math.ceil(#list / 2)]
end

-- How good somebody is, from 0 to 1. Children differ a lot.
local function somebody(random: any, usual: number): number
	local sum = 0
	for _ = 1, 4 do
		sum += random:NextNumber(-0.3, 0.3)
	end
	return math.clamp(usual + sum / 2, 0.05, 0.95)
end

export type Setup = {
	kaiju: number?,
	commanders: { number },
	level: number?,
	kaijuId: string?,
	region: string?,
	policy: string?,
	gunLimit: number?,
	gunShare: number?,
	fill: string?,
	-- How much of its time in a siege elsewhere a commander is there (round.luau's Helps).
	helps: number?,
	onFoot: boolean?,
	idle: boolean?,
	held: boolean?,
	-- Which round of a run (RunRules), one to five. Somebody who plays alone gets there at the
	-- level that their wins and losses until then have brought them to.
	round: number?,
	noStand: boolean?,
	noMinute: boolean?,
	twist: string?,
	ruin: boolean?,
	play: any?,
	tries: number?,
}

function Rounds.Play(setup: Setup): any
	local random = (roblox :: any).Random and (roblox :: any).Random.new(7) or nil
	if not random then
		-- Lune has no Random of its own: the same few calls over the plain one.
		math.randomseed(7)
		random = {
			NextNumber = function(_self: any, low: number?, high: number?): number
				return if low and high then low + (high - low) * math.random() else math.random()
			end,
			NextInteger = function(_self: any, low: number, high: number): number
				return math.random(low, high)
			end,
		}
	end
	local tries = setup.tries or TRIES
	local wins, close, late, cities, retreats, points = 0, 0, 0, 0, 0, 0
	local broke, changes, planes, nests = 0, 0, 0, 0
	local unspent, guns = 0, 0
	local seconds, arrived = {} :: { number }, {} :: { number }
	local fights, walks, aways, deads, quiets, worsts = {}, {}, {}, {}, {}, {}
	local levels = 0
	-- Rounds with a last stand in the last minute, and those of them that the kaiju won.
	local both, bothWins = 0, 0
	local costs = {} :: { { number } }
	local stations, cores = {} :: { number }, {} :: { number }
	local paid = {} :: { [string]: number }
	local twists = {} :: { [string]: { rounds: number, wins: number } }
	local drawn = {} :: { [string]: { [string]: number } }
	local isAlone = (setup.kaiju and #setup.commanders == 0)
		or (not setup.kaiju and #setup.commanders == 1)
	local last = setup.round or 1
	local grown = { 0, 0, 0 }
	local by = {} :: { [string]: number }
	-- Of the rounds that came to a last city: how many were won, how much health the kaiju had
	-- then and at the least, and how often that was under half and under a quarter.
	local stands, stood, least, half, quarter, standWins = 0, 0, 0, 0, 0, 0
	for try = 1, tries do
		local people = {} :: { number }
		for _, usual in setup.commanders do
			table.insert(people, somebody(random, usual))
		end
		local kaiju = if setup.kaiju then somebody(random, setup.kaiju) else nil
		local region = setup.region or MAPS[try % 3 + 1]
		drawn[region] = drawn[region] or {}
		local level = setup.level
		local outcome: any = nil
		-- The rounds before it only matter to somebody alone, for the level they leave behind.
		for place = if isAlone then 1 else last, last do
			outcome = Round.Run({
				kaiju = kaiju,
				commanders = people,
				kaijuId = setup.kaijuId or KaijuRoster.Order[(try + place) % 4 + 1].id,
				region = region,
				soloLevel = level,
				policy = setup.policy,
				onFoot = setup.onFoot,
				idle = setup.idle,
				held = setup.held ~= false,
				kind = RunRules.KindAt(place),
				drawn = drawn[region],
				noStand = setup.noStand,
				noAir = setup.noAir,
				gunLimit = setup.gunLimit,
				gunShare = setup.gunShare,
				fill = setup.fill,
				noMinute = setup.noMinute,
				ruin = setup.ruin,
				twist = if place == last then setup.twist else nil,
				play = setup.play,
				helps = setup.helps,
			}, random)
			if place < last then
				local won = (outcome.winner == "Kaiju") == (kaiju ~= nil)
				level = SoloTuning.After(level, won, kaiju ~= nil)
			end
		end
		levels += level or 0
		for _, id in outcome.twists do
			local twist = twists[id] or { rounds = 0, wins = 0 }
			twist.rounds += 1
			twist.wins += if outcome.winner == "Kaiju" then 1 else 0
			twists[id] = twist
		end
		if outcome.stoodAt then
			stands += 1
			stood += outcome.stoodAt
			least += outcome.leastStood
			half += if outcome.leastStood < 0.5 then 1 else 0
			quarter += if outcome.leastStood < 0.25 then 1 else 0
			standWins += if outcome.winner == "Kaiju" then 1 else 0
		end
		both += if outcome.standInMinute then 1 else 0
		bothWins += if outcome.standInMinute and outcome.winner == "Kaiju" then 1 else 0
		wins += if outcome.winner == "Kaiju" then 1 else 0
		-- Close: the winner had little left, or the loser nearly had it.
		close += if outcome.left < 0.4 then 1 else 0
		late += if outcome.timeUp then 1 else 0
		cities += outcome.cities
		retreats += outcome.retreats
		changes += outcome.changes
		planes += outcome.planes
		nests += outcome.nests
		broke += if outcome.cities > 0 then 1 else 0
		points += outcome.points
		unspent += outcome.points - outcome.spent
		guns += outcome.mostGuns
		table.insert(seconds, outcome.seconds)
		if outcome.arrivedAt > 0 then
			table.insert(arrived, outcome.arrivedAt)
		end
		if outcome.fightAt > 0 then
			table.insert(fights, outcome.fightAt)
		end
		table.insert(walks, outcome.walk)
		table.insert(aways, outcome.away)
		table.insert(deads, outcome.dead)
		table.insert(quiets, outcome.quiet)
		table.insert(worsts, outcome.worst)
		for index, share in outcome.cost do
			costs[index] = costs[index] or {}
			-- Not of a city it never got to.
			if index <= outcome.cities + 1 then
				table.insert(costs[index], share)
			end
		end
		table.move(outcome.stations, 1, #outcome.stations, #stations + 1, stations)
		table.move(outcome.cores, 1, #outcome.cores, #cores + 1, cores)
		for source, amount in outcome.paid do
			paid[source] = (paid[source] or 0) + amount / #setup.commanders / tries
		end
		for index = 1, #outcome.evolvedAt do
			grown[index] += 1
		end
		for source, amount in outcome.by do
			by[source] = (by[source] or 0) + amount
		end
	end
	local cost = {} :: { number }
	for index, list in costs do
		cost[index] = middle(list)
	end
	return {
		stands = {
			share = stands / tries,
			wins = standWins / math.max(1, stands),
			stood = stood / math.max(1, stands),
			least = least / math.max(1, stands),
			half = half / math.max(1, stands),
			quarter = quarter / math.max(1, stands),
		},
		wins = wins / tries,
		both = both / tries,
		bothWins = bothWins / math.max(1, both),
		close = close / tries,
		late = late / tries,
		cities = cities / tries,
		retreats = retreats / tries,
		changes = changes / tries,
		planes = planes / tries,
		nests = nests / tries,
		-- Rounds in which at least one city fell.
		broke = broke / tries,
		points = points / tries,
		unspent = unspent / tries,
		guns = guns / tries,
		seconds = middle(seconds),
		arrived = middle(arrived),
		grown = grown,
		by = by,
		tries = tries,
		paid = paid,
		twists = twists,
		level = levels / tries,
		fight = middle(fights),
		walk = middle(walks),
		away = middle(aways),
		dead = middle(deads),
		quiet = middle(quiets),
		worst = middle(worsts),
		station = middle(stations),
		core = middle(cores),
		cost = cost,
	}
end

function Rounds.Line(name: string, result: any)
	local all = 0
	for _, amount in result.by do
		all += amount
	end
	local shares = {} :: { string }
	for _, source in
		{
			"guns",
			"by hand",
			"driving",
			"units",
			"jets",
			"flying",
			"strikes",
			"rams",
			"mines",
			"climbing",
			"jackpot",
			"helpers",
		}
	do
		local share = (result.by[source] or 0) / math.max(1, all)
		if share >= 0.03 then
			table.insert(shares, string.format("%s %.0f%%", source, share * 100))
		end
	end
	print(
		string.format(
			"%-34s kaiju wins %3.0f%%  length %5s  first at a city %5s  close %3.0f%%  time up %3.0f%%  cities lost %.1f  retreats %.1f  points %4.0f  | %s",
			name,
			result.wins * 100,
			clock(result.seconds),
			clock(result.arrived),
			result.close * 100,
			result.late * 100,
			result.cities,
			result.retreats,
			result.points,
			table.concat(shares, ", ")
		)
	)
end

-- About ten years old and new to it, against the computer; and two equals.
local TEN, EQUAL = 0.42, 0.5
Rounds.Sorts = table.freeze({
	LoneKaiju = { name = "lone kaiju, computer's cities", kaiju = TEN, commanders = {}, level = -1 },
	LoneCommander = { name = "lone commander, computer's kaiju", commanders = { TEN }, level = -1 },
	TeamTwo = { name = "computer's kaiju against two", commanders = { TEN, TEN } },
	TeamThree = { name = "computer's kaiju against three", commanders = { TEN, TEN, TEN } },
	TeamFour = { name = "computer's kaiju against four", commanders = { TEN, TEN, TEN, TEN } },
	Two = { name = "one against one", kaiju = EQUAL, commanders = { EQUAL } },
	Three = { name = "one against two", kaiju = EQUAL, commanders = { EQUAL, EQUAL } },
	Four = { name = "one against three", kaiju = EQUAL, commanders = { EQUAL, EQUAL, EQUAL } },
	Five = { name = "one against four", kaiju = EQUAL, commanders = { EQUAL, EQUAL, EQUAL, EQUAL } },
}) :: { [string]: any }

-- Children differ a lot. What to call three of them, and where a skill of 0 to 1 starts.
Rounds.Skills = table.freeze({
	{ name = "weak", skill = 0.3 },
	{ name = "average", skill = 0.5 },
	{ name = "good", skill = 0.7 },
})
-- The same sort of round, with everybody in it that good.
function Rounds.With(sort: any, skill: number): any
	local own = table.clone(sort)
	own.kaiju = if sort.kaiju then skill else nil
	own.commanders = table.create(#sort.commanders, skill)
	return own
end

-- What the run asks of each round, in one line: who wins, how long and how close it is, and
-- how long anybody has nothing to do.
Rounds.Head = string.format(
	"%-34s %6s %6s %6s %6s %6s %6s %6s %6s %6s",
	"",
	"kaiju",
	"length",
	"close",
	"fight",
	"walk",
	"away",
	"dead",
	"quiet",
	"worst"
)
function Rounds.Row(name: string, result: any): string
	return string.format(
		"%-34s %5.0f%% %6s %5.0f%% %6s %5ds %5ds %5ds %5ds %5.0f%%",
		name,
		result.wins * 100,
		clock(result.seconds),
		result.close * 100,
		clock(result.fight),
		result.walk,
		result.away,
		result.dead,
		result.quiet,
		result.worst * 100
	)
end

-- The same sort of round with each kaiju and on each map.
function Rounds.Apart(sort: any)
	print(`\n== {string.upper(sort.name)}, by kaiju and by map`)
	for _, kind in KaijuRoster.Order do
		local own = table.clone(sort)
		own.kaijuId = kind.id
		Rounds.Line(kind.id, Rounds.Play(own))
	end
	for _, map in MAPS do
		local own = table.clone(sort)
		own.region = map
		Rounds.Line(map, Rounds.Play(own))
	end
end

return table.freeze(Rounds)
