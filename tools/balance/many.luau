--!strict

-- Plays many whole rounds of each sort and says who wins them, how long they take and how
-- near it was. Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/rounds.luau
-- What it is good for: comparing two sets of numbers. What it is not: telling how a real
-- round goes. docs/DECISIONS.md says how sure each line is.

local roblox = require("@lune/roblox")
local Round = require("./round")
local load = require("./shared")

local KaijuRoster = load("KaijuRoster")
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
	onFoot: boolean?,
	idle: boolean?,
	held: boolean?,
	noStand: boolean?,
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
	local seconds, arrived = {} :: { number }, {} :: { number }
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
		local outcome = Round.Run({
			kaiju = if setup.kaiju then somebody(random, setup.kaiju) else nil,
			commanders = people,
			kaijuId = setup.kaijuId or KaijuRoster.Order[try % 4 + 1].id,
			region = setup.region or MAPS[try % 3 + 1],
			soloLevel = setup.level,
			policy = setup.policy,
			onFoot = setup.onFoot,
			idle = setup.idle,
			held = setup.held,
			noStand = setup.noStand,
			play = setup.play,
		}, random)
		if outcome.stoodAt then
			stands += 1
			stood += outcome.stoodAt
			least += outcome.leastStood
			half += if outcome.leastStood < 0.5 then 1 else 0
			quarter += if outcome.leastStood < 0.25 then 1 else 0
			standWins += if outcome.winner == "Kaiju" then 1 else 0
		end
		wins += if outcome.winner == "Kaiju" then 1 else 0
		-- Close: the winner had little left, or the loser nearly had it.
		close += if outcome.left < 0.4 then 1 else 0
		late += if outcome.timeUp then 1 else 0
		cities += outcome.cities
		retreats += outcome.retreats
		points += outcome.points
		table.insert(seconds, outcome.seconds)
		if outcome.arrivedAt > 0 then
			table.insert(arrived, outcome.arrivedAt)
		end
		for index = 1, #outcome.evolvedAt do
			grown[index] += 1
		end
		for source, amount in outcome.by do
			by[source] = (by[source] or 0) + amount
		end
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
		close = close / tries,
		late = late / tries,
		cities = cities / tries,
		retreats = retreats / tries,
		points = points / tries,
		seconds = middle(seconds),
		arrived = middle(arrived),
		grown = grown,
		by = by,
		tries = tries,
	}
end

function Rounds.Line(name: string, result: any)
	local all = 0
	for _, amount in result.by do
		all += amount
	end
	local shares = {} :: { string }
	for _, source in { "guns", "by hand", "driving", "units", "jets", "strikes" } do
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
	Two = { name = "one against one", kaiju = EQUAL, commanders = { EQUAL } },
	Three = { name = "one against two", kaiju = EQUAL, commanders = { EQUAL, EQUAL } },
	Five = { name = "one against four", kaiju = EQUAL, commanders = { EQUAL, EQUAL, EQUAL, EQUAL } },
}) :: { [string]: any }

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
