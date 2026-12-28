--!strict

-- What the results card says about each player: their title, the numbers worth showing,
-- and which of them they had never done better. Only the sums are in here. TallyService
-- does the counting, on the server.
--
-- A number means little by itself: forty buildings are an ordinary round and seven cars
-- are not. So everything is measured against what a normal round comes to. Those figures
-- are provisional, and guesses from playing against the computer.
local RoundTally = {}

export type Side = "Kaiju" | "Commander"
export type Counts = { [string]: number }
export type Stat = {
	id: string,
	icon: string,
	normal: number,
	-- The same where whole cities have to come down, if that is very different.
	normalRuin: number?,
	-- Less than this is not worth a mention.
	least: number,
	one: string,
	many: string,
	inMetres: boolean?,
}
-- What the client is sent: at most four numbers, and never the whole tally.
export type Tile = { stat: string, value: number, isBest: boolean }
export type Card = { side: Side, title: string, tiles: { Tile } }
-- The best of each side, when there is more than one player to be better than.
export type Star = { name: string, title: string }
export type Stars = { kaiju: Star?, commander: Star? }

RoundTally.MostTiles = 4
-- With less than this share of a normal round in everything, nobody has earned a title
-- and gets the kind one. Provisional.
local WORTH_A_TITLE = 0.3

RoundTally.Stats = table.freeze({
	Kaiju = table.freeze({
		{
			id = "Buildings",
			icon = "City",
			normal = 50,
			normalRuin = 150,
			least = 1,
			one = "BUILDING FLATTENED",
			many = "BUILDINGS FLATTENED",
		},
		{
			id = "Guns",
			icon = "Cannon",
			normal = 13,
			least = 1,
			one = "GUN BROKEN",
			many = "GUNS BROKEN",
		},
		{
			id = "Vehicles",
			icon = "Tank",
			normal = 10,
			least = 1,
			one = "VEHICLE WRECKED",
			many = "VEHICLES WRECKED",
		},
		{
			-- And whatever else it picks up and throws.
			id = "Cars",
			icon = "Car",
			normal = 5,
			least = 1,
			one = "THING THROWN",
			many = "THINGS THROWN",
		},
		{
			id = "Chain",
			icon = "Fire",
			normal = 16,
			least = 2,
			one = "LONGEST CHAIN",
			many = "LONGEST CHAIN",
		},
		{
			id = "Flung",
			icon = "Throw",
			normal = 5,
			least = 1,
			one = "COMMANDER SENT FLYING",
			many = "COMMANDERS SENT FLYING",
		},
		{
			id = "Cities",
			icon = "Core",
			normal = 2,
			least = 1,
			one = "CITY BEATEN",
			many = "CITIES BEATEN",
		},
		{
			id = "Evolutions",
			icon = "Evolve",
			normal = 2,
			least = 1,
			one = "EVOLUTION",
			many = "EVOLUTIONS",
		},
	}),
	Commander = table.freeze({
		{
			id = "Damage",
			icon = "Boom",
			normal = 3200,
			least = 1,
			one = "DAMAGE TO THE KAIJU",
			many = "DAMAGE TO THE KAIJU",
		},
		{
			id = "Floored",
			icon = "Fist",
			normal = 2.5,
			least = 1,
			one = "TIME YOU FLOORED IT",
			many = "TIMES YOU FLOORED IT",
		},
		{
			id = "Ridden",
			icon = "Jump",
			normal = 8,
			least = 2,
			one = "SECOND ON ITS BACK",
			many = "SECONDS ON ITS BACK",
		},
		{
			-- Drove something into it on purpose.
			id = "Rams",
			icon = "Buggy",
			normal = 1.5,
			least = 1,
			one = "TIME YOU RAMMED IT",
			many = "TIMES YOU RAMMED IT",
		},
		{
			id = "Built",
			icon = "Cannon",
			normal = 5.5,
			least = 1,
			one = "GUN BUILT",
			many = "GUNS BUILT",
		},
		{
			id = "Mended",
			icon = "Repair",
			normal = 5,
			least = 1,
			one = "GUN UPGRADED OR REPAIRED",
			many = "GUNS UPGRADED OR REPAIRED",
		},
		{
			id = "Furthest",
			icon = "Run",
			normal = 180,
			-- A flight that ends against the nearest wall is only a bump.
			least = 10,
			one = "LONGEST FLIGHT",
			many = "LONGEST FLIGHT",
			inMetres = true,
		},
		{
			id = "Standing",
			icon = "Shield",
			normal = 2.5,
			least = 1,
			one = "CITY STILL STANDING",
			many = "CITIES STILL STANDING",
		},
	}),
} :: { [Side]: { Stat } })

-- How often a commander was sent flying. It can earn a title but is not on the card,
-- where how far they went says more.
RoundTally.NormalFlights = 4
-- The same for a kaiju's roars and for the CHEEKY! a commander has earned: a title and no
-- more, because neither is a feat.
RoundTally.NormalRoars = 14
RoundTally.NormalCheeky = 2.5
local ONLY_FOR_A_TITLE = table.freeze({
	Flights = RoundTally.NormalFlights,
	Roars = RoundTally.NormalRoars,
	Cheeky = RoundTally.NormalCheeky,
}) :: { [string]: number }

-- When two are just as good, the one that comes first wins. Some are only worth having
-- from so many up: nobody was unstoppable for eight buildings. `lost` is what a title that
-- sounds like winning turns into for somebody who has not.
RoundTally.Titles =
	table.freeze({
		Kaiju = table.freeze({
			{ stat = "Cars", title = "CAR THROWER" },
			{ stat = "Chain", title = "UNSTOPPABLE", atLeast = 12, lost = "DOMINO MASTER" },
			{ stat = "Flung", title = "CATAPULT" },
			{ stat = "Vehicles", title = "TANK SQUASHER" },
			{ stat = "Guns", title = "GUN CRUNCHER" },
			{ stat = "Buildings", title = "TOWN EATER" },
			{ stat = "Cities", title = "CITY CRUSHER", atLeast = 2, lost = "ONE BITE SHORT" },
			{ stat = "Evolutions", title = "FULLY GROWN", atLeast = 3 },
			{ stat = "Roars", title = "LOUDEST OF ALL", atLeast = 8 },
		}),
		Commander = table.freeze({
			{ stat = "Floored", title = "GIANT TRIPPER" },
			{ stat = "Damage", title = "SHARPSHOOTER" },
			{ stat = "Ridden", title = "KAIJU RIDER", atLeast = 10 },
			{ stat = "Rams", title = "CRASH TEST HERO" },
			{ stat = "Built", title = "GUN BUILDER" },
			{ stat = "Mended", title = "MASTER MECHANIC" },
			{ stat = "Flights", title = "FREQUENT FLYER" },
			{ stat = "Furthest", title = "HUMAN CANNONBALL", atLeast = 250 },
			{ stat = "Cheeky", title = "CHEEKIEST OF ALL", atLeast = 2 },
		}),
	} :: { [Side]: { { stat: string, title: string, atLeast: number?, lost: string? } } })

-- For a round in which nothing went right. It should make them smile.
RoundTally.Consolation = table.freeze({
	Kaiju = "GENTLE GIANT",
	Commander = "HAPPY TOURIST",
} :: { [Side]: string })

-- And for the same on the side that won, which is no time for a joke about them.
RoundTally.Winner = table.freeze({
	Kaiju = "CITY SMASHER",
	Commander = "CITY SAVER",
} :: { [Side]: string })

-- What makes one commander better than another. Being thrown about is no help to
-- anybody, and the cities that still stand are everybody's doing.
local DEEDS = table.freeze({ "Damage", "Floored", "Rams", "Built", "Mended" })

local byId = {} :: { [string]: Stat }
for _, stats in RoundTally.Stats do
	for _, stat in stats do
		byId[stat.id] = table.freeze(stat)
	end
end

function RoundTally.Get(id: string): Stat?
	return byId[id]
end

function RoundTally.Label(id: string, value: number): string
	local stat = byId[id]
	return if not stat then "" elseif value == 1 then stat.one else stat.many
end

-- How much of a normal round this is.
local function share(id: string, value: number, isRuin: boolean?): number
	local stat = byId[id]
	local normal = if not stat
		then ONLY_FOR_A_TITLE[id]
		elseif isRuin and stat.normalRuin then stat.normalRuin
		else stat.normal
	return value / normal
end

function RoundTally.Title(side: Side, counts: Counts, isRuin: boolean?, won: boolean?): string
	local best, most = (if won then RoundTally.Winner else RoundTally.Consolation)[side], 0
	for _, entry in RoundTally.Titles[side] do
		local count = counts[entry.stat] or 0
		local own = share(entry.stat, count, isRuin)
		if own >= WORTH_A_TITLE and own > most and count >= (entry.atLeast or 0) then
			best, most = if won == false and entry.lost then entry.lost else entry.title, own
		end
	end
	return best
end

-- The numbers for the card, the one to be proudest of first. `bests` is what the player
-- had managed before this round, and nil if this was their first on this side.
function RoundTally.Tiles(side: Side, counts: Counts, bests: Counts?, isRuin: boolean?): { Tile }
	local found = {} :: { { tile: Tile, share: number, order: number } }
	for order, stat in RoundTally.Stats[side] do
		local value = math.round(counts[stat.id] or 0)
		if value >= stat.least then
			local isBest = bests ~= nil and value > math.round(bests[stat.id] or 0)
			table.insert(found, {
				tile = { stat = stat.id, value = value, isBest = isBest },
				share = share(stat.id, value, isRuin),
				order = order,
			})
		end
	end
	local function isProuder(a: any, b: any): boolean
		if a.share ~= b.share then
			return a.share > b.share
		end
		return a.order < b.order
	end
	-- A record is always on it, whatever else there is to show.
	table.sort(found, function(a, b)
		if a.tile.isBest ~= b.tile.isBest then
			return a.tile.isBest
		end
		return isProuder(a, b)
	end)
	while #found > RoundTally.MostTiles do
		table.remove(found)
	end
	table.sort(found, isProuder)
	local tiles = {}
	for _, entry in found do
		table.insert(tiles, entry.tile)
	end
	return tiles
end

-- The best of each number so far, this round included. Whatever they did none of counts
-- as none, so that the first one ever is a record next time.
function RoundTally.Bests(side: Side, counts: Counts, before: Counts?): Counts
	local bests = {} :: Counts
	for _, stat in RoundTally.Stats[side] do
		local old = if before then before[stat.id] or 0 else 0
		bests[stat.id] = math.max(counts[stat.id] or 0, old)
	end
	return bests
end

-- One line on how near it was, for the one who reads it. `cores` is how much is left of each
-- city's, 0 to 1, and `kaiju` is how much is left of it. A commander who has won reads what
-- was left of their own (`own`, one of the cores), a kaiju that has won what was left of
-- itself, and everybody else how near the losers came. Nil when there is nothing to say.
export type Close =
	{ kind: "Cities", beaten: number, of: number, weakest: number }
	| { kind: "Kaiju", left: number, isYou: boolean }
	| { kind: "Yours", left: number }
	| { kind: "Lost", standing: number, of: number }
	-- Time ran out, so both sides came near: what was left of the weakest city, or of the
	-- reader's own, and of the kaiju. `isLast` if it was the only city still standing.
	| {
		kind: "Time",
		city: number,
		kaiju: number,
		isLast: boolean,
		reader: "Kaiju" | "Own" | "Other",
	}

local function percent(left: number): number
	return math.clamp(math.round(left * 100), 1, 100)
end

function RoundTally.Close(
	winner: string?,
	cores: { number },
	kaiju: number?,
	reader: Side?,
	own: number?,
	isTimeUp: boolean?
): Close?
	if winner == "Kaiju" then
		return if kaiju and kaiju > 0
			then { kind = "Kaiju", left = percent(kaiju), isYou = reader == "Kaiju" }
			else nil
	elseif winner ~= "Defenders" or #cores == 0 then
		return nil
	end
	local beaten, weakest = 0, 1
	for _, left in cores do
		if left <= 0 then
			beaten += 1
		else
			weakest = math.min(weakest, left)
		end
	end
	if isTimeUp and kaiju and kaiju > 0 then
		local left, isOwn = percent(weakest), reader == "Commander" and own ~= nil and own > 0
		if reader == "Kaiju" and beaten == 0 and left >= 100 then
			return { kind = "Kaiju", left = percent(kaiju), isYou = true }
		end
		return {
			kind = "Time",
			city = if isOwn then percent(own :: number) else left,
			kaiju = percent(kaiju),
			isLast = beaten > 0 and beaten == #cores - 1,
			reader = if reader == "Kaiju" then "Kaiju" elseif isOwn then "Own" else "Other",
		}
	end
	if reader == "Commander" and own then
		return if own > 0
			then { kind = "Yours", left = percent(own) }
			else { kind = "Lost", standing = #cores - beaten, of = #cores }
	end
	if beaten == 0 and percent(weakest) >= 100 then
		return nil
	end
	return { kind = "Cities", beaten = beaten, of = #cores, weakest = percent(weakest) }
end

function RoundTally.Score(counts: Counts): number
	local score = 0
	for _, id in DEEDS do
		score += share(id, counts[id] or 0)
	end
	return score
end

function RoundTally.Card(
	side: Side,
	counts: Counts,
	bests: Counts?,
	isRuin: boolean?,
	won: boolean?
): Card
	return {
		side = side,
		title = RoundTally.Title(side, counts, isRuin, won),
		tiles = RoundTally.Tiles(side, counts, bests, isRuin),
	}
end

return table.freeze(RoundTally)
