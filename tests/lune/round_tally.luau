--!strict

-- What the results card says about each player (RoundTally): their title, the numbers
-- worth showing, and which of them they had never done better.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/round_tally.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

-- It needs nothing from Roblox, and must stay that way.
local RoundTally = luau.load(fs.readFile("src/shared/RoundTally.luau"), {
	debugName = "RoundTally",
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

local SIDES = { "Kaiju", "Commander" }

-- A normal round in everything, which nobody has.
local function normal(side: string): { [string]: number }
	local counts = {}
	for _, stat in RoundTally.Stats[side] do
		counts[stat.id] = stat.normal
	end
	return counts
end

local function ids(tiles: { any }): string
	local names = {}
	for _, tile in tiles do
		table.insert(names, tile.stat)
	end
	return table.concat(names, " ")
end

test("every number has a picture, both of its names and a normal round", function()
	local icons = fs.readFile("src/client/LookSheet.luau")
	local seen = {}
	for _, side in SIDES do
		for _, stat in RoundTally.Stats[side] do
			assert(not seen[stat.id], `{stat.id} is there twice`)
			seen[stat.id] = true
			assert(string.find(icons, `\t{stat.icon} = %d+,`), `no picture called {stat.icon}`)
			assert(stat.normal > 0 and stat.least > 0, stat.id)
			for _, words in { stat.one, stat.many } do
				assert(words ~= "" and words == string.upper(words), `{stat.id}: {words}`)
			end
			assert(RoundTally.Get(stat.id) == stat)
		end
	end
end)

test("one is not called by the name of several", function()
	assert(RoundTally.Label("Buildings", 1) == "BUILDING FLATTENED")
	assert(RoundTally.Label("Buildings", 2) == "BUILDINGS FLATTENED")
	assert(RoundTally.Label("Cars", 1) == "THING THROWN")
	assert(RoundTally.Label("Furthest", 1) == RoundTally.Label("Furthest", 90))
end)

test("the title is for what was done best next to a normal round", function()
	local function title(side: string, stat: string): string
		local counts = normal(side)
		counts[stat] = 2 * (counts[stat] or RoundTally.NormalFlights)
		return RoundTally.Title(side, counts)
	end
	assert(title("Kaiju", "Buildings") == "TOWN EATER")
	assert(title("Kaiju", "Guns") == "GUN CRUNCHER")
	assert(title("Kaiju", "Vehicles") == "TANK SQUASHER")
	assert(title("Kaiju", "Cars") == "CAR THROWER")
	assert(title("Kaiju", "Flung") == "CATAPULT")
	assert(title("Kaiju", "Chain") == "UNSTOPPABLE")
	assert(title("Commander", "Damage") == "SHARPSHOOTER")
	assert(title("Commander", "Floored") == "GIANT TRIPPER")
	assert(title("Commander", "Built") == "GUN BUILDER")
	assert(title("Commander", "Mended") == "MASTER MECHANIC")
	assert(title("Commander", "Flights") == "FREQUENT FLYER")
	assert(title("Kaiju", "Cities") == "CITY CRUSHER")
	assert(title("Kaiju", "Evolutions") == "FULLY GROWN")
	assert(title("Commander", "Furthest") == "HUMAN CANNONBALL")
end)

test("a grand title is not for a small thing", function()
	-- Eight in a row and nothing else: a fair share of a normal chain, but no more.
	assert(RoundTally.Title("Kaiju", { Chain = 8 }) == RoundTally.Consolation.Kaiju)
	assert(RoundTally.Title("Kaiju", { Chain = 12 }) == "UNSTOPPABLE")
	assert(RoundTally.Title("Commander", { Furthest = 120 }) == RoundTally.Consolation.Commander)
end)

test("the loudest and the cheekiest have a title, and no number on the card", function()
	assert(RoundTally.Title("Kaiju", { Buildings = 40, Roars = 20 }) == "LOUDEST OF ALL")
	assert(RoundTally.Title("Kaiju", { Buildings = 40, Roars = 5 }) == "TOWN EATER")
	assert(RoundTally.Title("Kaiju", { Roars = 7 }) == RoundTally.Consolation.Kaiju)
	assert(RoundTally.Title("Commander", { Damage = 900, Cheeky = 3 }) == "CHEEKIEST OF ALL")
	assert(RoundTally.Title("Commander", { Cheeky = 1 }) == RoundTally.Consolation.Commander)
	assert(#RoundTally.Tiles("Kaiju", { Roars = 20 }) == 0)
	assert(#RoundTally.Tiles("Commander", { Cheeky = 5 }) == 0)
end)

test("every title is measured against something", function()
	for _, side in SIDES do
		for _, entry in RoundTally.Titles[side] do
			assert(RoundTally.Title(side, { [entry.stat] = 1e5 }) == entry.title, entry.title)
		end
	end
end)

test("a big number is not a title if everybody gets one", function()
	-- Forty buildings are fewer than usual, and seven cars are more.
	assert(RoundTally.Title("Kaiju", { Buildings = 40, Cars = 7 }) == "CAR THROWER")
	assert(RoundTally.Title("Commander", { Damage = 900, Floored = 3 }) == "GIANT TRIPPER")
end)

test("flattening whole cities takes more buildings to be special", function()
	local counts = { Buildings = 70, Guns = 15 }
	assert(RoundTally.Title("Kaiju", counts) == "TOWN EATER")
	assert(RoundTally.Title("Kaiju", counts, true) == "GUN CRUNCHER")
end)

test("a poor round has a title too, and a kind one", function()
	for _, side in SIDES do
		local none = RoundTally.Title(side, {})
		assert(none == RoundTally.Consolation[side] and none ~= "")
		-- One building in a whole round does not make a town eater.
		assert(RoundTally.Title("Kaiju", { Buildings = 1 }) == RoundTally.Consolation.Kaiju)
	end
end)

test("the same round always has the same title", function()
	for _, side in SIDES do
		local first = RoundTally.Title(side, normal(side))
		for _ = 1, 20 do
			assert(RoundTally.Title(side, normal(side)) == first)
		end
	end
end)

test("four numbers at the most, and the best of them first", function()
	for _, side in SIDES do
		assert(#RoundTally.Tiles(side, normal(side)) == RoundTally.MostTiles)
	end
	local tiles = RoundTally.Tiles("Kaiju", {
		Buildings = 25,
		Guns = 26,
		Vehicles = 10,
		Cars = 1,
		Chain = 4,
	})
	assert(ids(tiles) == "Guns Vehicles Buildings Chain", ids(tiles))
	assert(tiles[1].value == 26)
end)

test("nothing to be proud of is not shown", function()
	assert(#RoundTally.Tiles("Kaiju", {}) == 0)
	local tiles = RoundTally.Tiles("Kaiju", { Buildings = 3, Guns = 0, Chain = 1 })
	assert(ids(tiles) == "Buildings", ids(tiles))
	assert(#RoundTally.Tiles("Commander", { Damage = 0.4, Furthest = 2 }) == 0)
end)

test("how often somebody was thrown is a title and never a number on the card", function()
	local tiles = RoundTally.Tiles("Commander", { Flights = 9, Furthest = 140 })
	assert(ids(tiles) == "Furthest", ids(tiles))
end)

test("only whole numbers reach the card", function()
	local tiles = RoundTally.Tiles("Commander", { Damage = 1234.56 })
	assert(tiles[1].value == 1235)
end)

test("nothing is a record in a first round", function()
	for _, tile in RoundTally.Tiles("Kaiju", normal("Kaiju"), nil) do
		assert(tile.isBest == false)
	end
end)

test("a record has to be beaten, not equalled", function()
	local bests = RoundTally.Bests("Kaiju", { Buildings = 30, Guns = 9 })
	local tiles = RoundTally.Tiles("Kaiju", { Buildings = 30, Guns = 10 }, bests)
	for _, tile in tiles do
		assert(tile.isBest == (tile.stat == "Guns"), tile.stat)
	end
	-- And by something that can be seen.
	local damage = RoundTally.Bests("Commander", { Damage = 100.2 })
	assert(RoundTally.Tiles("Commander", { Damage = 100.4 }, damage)[1].isBest == false)
end)

test("the first car ever thrown is a record in a second round", function()
	local bests = RoundTally.Bests("Kaiju", { Buildings = 30 })
	local tiles = RoundTally.Tiles("Kaiju", { Cars = 1 }, bests)
	assert(tiles[1].stat == "Cars" and tiles[1].isBest)
end)

test("a record is on the card even when four other numbers are better", function()
	local bests = normal("Kaiju")
	bests.Cars = 1
	local counts = normal("Kaiju")
	counts.Cars = 2
	local tiles = RoundTally.Tiles("Kaiju", counts, bests)
	assert(#tiles == 4)
	assert(tiles[4].stat == "Cars" and tiles[4].isBest, ids(tiles))
end)

test("the best so far keeps the higher of the two, and changes neither", function()
	local before = { Buildings = 30, Guns = 9 }
	local bests = RoundTally.Bests("Kaiju", { Buildings = 12, Guns = 11 }, before)
	assert(bests.Buildings == 30 and bests.Guns == 11 and bests.Cars == 0)
	assert(before.Guns == 9)
end)

test("the best commander did the most, not one thing the most", function()
	local allRound = RoundTally.Score({ Damage = 2500, Floored = 2, Built = 5, Mended = 4 })
	local shooter = RoundTally.Score({ Damage = 3500 })
	assert(allRound > shooter)
	-- Being thrown about is not a service to the city, and the cities belong to all.
	assert(RoundTally.Score({ Flights = 9, Furthest = 300, Standing = 4 }) == 0)
end)

test("a card has the side, the title and the numbers", function()
	local card = RoundTally.Card("Kaiju", { Cars = 9 }, { Cars = 4 })
	assert(card.side == "Kaiju" and card.title == "CAR THROWER")
	assert(#card.tiles == 1 and card.tiles[1].value == 9 and card.tiles[1].isBest)
end)

test("the card says how near the losers came", function()
	local close = RoundTally.Close("Defenders", { 0, 0.35, 0.8 }, 0) :: any
	assert(close.kind == "Cities" and close.beaten == 1 and close.of == 3 and close.weakest == 35)
	-- Nothing was nearly nothing, so it never says nought.
	assert((RoundTally.Close("Defenders", { 0.001 }, 0) :: any).weakest == 1)
	local kaiju = RoundTally.Close("Kaiju", { 0, 0 }, 0.12) :: any
	assert(kaiju.kind == "Kaiju" and kaiju.left == 12)
	assert(RoundTally.Close("Defenders", { 1, 1 }, 0) == nil, "not near at all")
	assert(RoundTally.Close("None", { 1 }, 1) == nil and RoundTally.Close("Kaiju", {}, nil) == nil)
end)

test("whoever has won is never called a tourist", function()
	for _, side in SIDES do
		local title = RoundTally.Title(side, {}, false, true)
		assert(title == RoundTally.Winner[side] and title ~= RoundTally.Consolation[side])
		assert(RoundTally.Card(side, {}, nil, false, true).title == title)
		-- Something well done still counts for more, won or lost.
		local counts = normal(side)
		assert(RoundTally.Title(side, counts, false, true) == RoundTally.Title(side, counts))
	end
end)

test("how near it was is told to whoever reads it", function()
	local yours = RoundTally.Close("Defenders", { 0.62, 0 }, 0, "Commander", 0.62) :: any
	assert(yours.kind == "Yours" and yours.left == 62)
	assert((RoundTally.Close("Defenders", { 1 }, 0, "Commander", 1) :: any).left == 100)
	local lost = RoundTally.Close("Defenders", { 0.62, 0, 1 }, 0, "Commander", 0) :: any
	assert(lost.kind == "Lost" and lost.standing == 2 and lost.of == 3)
	-- The kaiju that lost reads how near it came, and so does whoever only watched.
	for _, reader in { "Kaiju", false } :: { any } do
		local near = RoundTally.Close("Defenders", { 0.2 }, 0, reader or nil) :: any
		assert(near.kind == "Cities" and near.beaten == 0 and near.weakest == 20)
	end
	local won = RoundTally.Close("Kaiju", { 0 }, 0.3, "Kaiju") :: any
	assert(won.isYou and won.left == 30)
	assert((RoundTally.Close("Kaiju", { 0 }, 0.3, "Commander", 0) :: any).isYou == false)
end)

test("when time runs out both sides read how near the other one was", function()
	local function close(cores: { number }, reader: string?, own: number?): any
		return RoundTally.Close("Defenders", cores, 0.31, reader, own, true)
	end
	local kaiju = close({ 0.12 }, "Kaiju")
	assert(kaiju.kind == "Time" and kaiju.reader == "Kaiju")
	assert(kaiju.city == 12 and kaiju.kaiju == 31 and not kaiju.isLast)
	assert(close({ 0, 0, 0.12 }, "Kaiju").isLast and not close({ 0, 0.5, 0.12 }, "Kaiju").isLast)
	-- A commander reads about their own, and about the weakest once theirs has gone.
	local own = close({ 0.12, 0.8 }, "Commander", 0.8)
	assert(own.reader == "Own" and own.city == 80 and own.kaiju == 31)
	assert(close({ 0, 0.4 }, "Commander", 0).reader == "Other")
	assert(close({ 0, 0.4 }, nil).city == 40)
	-- Nothing was touched, so a kaiju reads only about itself.
	local far = close({ 1, 1 }, "Kaiju")
	assert(far.kind == "Kaiju" and far.isYou and far.left == 31)
	-- Won before the time was up, it is as it always was.
	assert((RoundTally.Close("Defenders", { 0.2 }, 0, "Kaiju", nil, false) :: any).kind == "Cities")
end)

test("a title in a lost round does not sound like winning it", function()
	assert(RoundTally.Title("Kaiju", { Chain = 30 }, false, true) == "UNSTOPPABLE")
	assert(RoundTally.Title("Kaiju", { Chain = 30 }, false, false) == "DOMINO MASTER")
	assert(RoundTally.Title("Kaiju", { Cities = 2 }, false, false) == "ONE BITE SHORT")
	assert(RoundTally.Title("Kaiju", { Cars = 9 }, false, false) == "CAR THROWER")
	assert(RoundTally.Card("Kaiju", { Chain = 30 }, nil, false, false).title == "DOMINO MASTER")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
