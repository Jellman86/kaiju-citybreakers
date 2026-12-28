--!strict

-- The run of four rounds (RunRules) and what the server remembers of it, and of who has
-- beaten whom, from one round to the next (RunBook).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/run_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local Rules =
	luau.load(fs.readFile("src/shared/RunRules.luau"), { debugName = "RunRules" })() :: any
local Book = luau.load(fs.readFile("src/server/Services/RunBook.luau"), {
	debugName = "RunBook",
	environment = {
		game = {
			GetService = function(): any
				return { Shared = { RunRules = "RunRules" } }
			end,
		},
		require = function(): any
			return Rules
		end,
	} :: { [string]: any },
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

local ANN, BO, CY = 11, 22, 33
local NAMES = { [ANN] = "Ann", [BO] = "Bo", [CY] = "Cy" }

local function finish(book: any, sides: { [number]: string }, winner: string, counts: boolean?)
	local isThere = {} :: { [string]: boolean }
	for _, side in sides do
		isThere[side] = true
	end
	book:Finish({
		sides = sides,
		names = NAMES,
		winner = winner,
		counts = counts ~= false,
		isVersus = isThere.Kaiju == true and isThere.Commander == true,
	})
end

test("four rounds, each more of a party, and then from the start", function()
	local plan = {}
	for place = 1, 5 do
		table.insert(plan, Rules.KindAt(place))
	end
	assert(table.concat(plan, " ") == "WarmUp One Double Big WarmUp", table.concat(plan, " "))
end)

test("newcomers are spared, one new friend is not", function()
	assert(Rules.KindFor(0, 1, 0) == "WarmUp" and Rules.KindFor(2, 1, 0) == "WarmUp")
	assert(Rules.KindFor(2, 5, 2) == "WarmUp")
	assert(Rules.KindFor(2, 2, 1) == "Double" and Rules.KindFor(3, 5, 3) == "Big")
end)

test("a round newcomers were spared is still to come", function()
	assert(Rules.Counts(0, "WarmUp") and Rules.Counts(3, "Big") and Rules.Counts(1, "One"))
	assert(not Rules.Counts(3, "WarmUp") and not Rules.Counts(2, "WarmUp"))
end)

test("everybody has their own marks, and the same next round", function()
	local book = Book.new()
	book:Join(ANN)
	book:Join(BO)
	finish(book, { [ANN] = "Kaiju" }, "Kaiju")
	finish(book, { [ANN] = "Kaiju", [BO] = "Commander" }, "Commander")
	assert(book:MarksOf(ANN) == "WL" and book:MarksOf(BO) == "-W", book:MarksOf(BO))
	-- Somebody who comes later has missed those before.
	book:Join(CY)
	assert(book:MarksOf(CY) == "--" and not book:IsVeteran(CY) and book:IsVeteran(BO))
	assert(book:ViewFor(CY) == nil)
	local won, played = Rules.Tally(book:MarksOf(BO))
	assert(won == 1 and played == 1)
end)

test("the fourth ends the run, is still shown, and the next begins", function()
	local book = Book.new()
	for _ = 1, 4 do
		finish(book, { [ANN] = "Kaiju" }, "Kaiju")
	end
	local view = book:ViewFor(ANN)
	assert(view.marks == "WWWW" and view.isDone)
	assert(book:GetDone() == 0 and book:MarksOf(ANN) == "")
	finish(book, { [ANN] = "Kaiju" }, "Commander")
	assert(book:ViewFor(ANN).marks == "L" and not book:ViewFor(ANN).isDone)
end)

-- Whoever stayed when the kaiju walked out, and the kaiju if they are still in the lobby.
local function quit(book: any, stayed: { [number]: string }, quitter: number?, isVoid: boolean)
	book:Finish({
		sides = stayed,
		names = NAMES,
		winner = "Commander",
		quitter = quitter,
		isVoid = isVoid,
		counts = false,
	})
end

test("losses in a row are only counted against players, even one who has gone", function()
	local book = Book.new()
	local function lose(stayed: { [number]: string }, isVersus: boolean)
		book:Finish({
			sides = stayed,
			names = NAMES,
			winner = "Commander",
			counts = true,
			isVersus = isVersus,
		})
	end
	lose({ [ANN] = "Kaiju" }, false)
	assert(book:LostInARow(ANN) == 0, "a loss to the computer")
	lose({ [ANN] = "Kaiju", [BO] = "Commander" }, true)
	lose({ [ANN] = "Kaiju" }, true)
	assert(book:LostInARow(ANN) == 2, "the other one had left before the end")
	-- Winning ends it, whoever is still there to see it.
	book:Finish({
		sides = { [ANN] = "Kaiju" },
		names = NAMES,
		winner = "Kaiju",
		counts = true,
		isVersus = true,
	})
	assert(book:LostInARow(ANN) == 0, "it won")
end)

test("in the first minute a kaiju that quits has spoiled nothing", function()
	assert(Rules.ForfeitAfter(0) == "Void" and Rules.ForfeitAfter(59.9) == "Void")
	assert(Rules.ForfeitAfter(60) == "Late" and Rules.ForfeitAfter(400) == "Late")
end)

test("a kaiju that quits late loses to whoever stayed, and gets nothing for it", function()
	local book = Book.new()
	book:Join(ANN)
	quit(book, { [BO] = "Commander" }, ANN, false)
	assert(book:GetDone() == 0 and book:MarksOf(ANN) == "" and book:MarksOf(BO) == "")
	assert(not book:IsVeteran(ANN) and book:IsVeteran(BO))
	local view = book:ViewFor(BO)
	assert(view.isCounted == false and view.duel.commander.wins == 1)
	assert(view.duel.kaiju.name == "Ann" and view.duel.kaiju.wins == 0 and view.wins == nil)
	local _, own, theirs = book:RivalOf(BO)
	assert(own == 1 and theirs == 0)
end)

test("nothing is written of a kaiju that has left the server", function()
	local book = Book.new()
	quit(book, { [BO] = "Commander" }, nil, false)
	assert(book:RivalOf(BO) == nil and next(book._duels) == nil)
	assert(book._wins[BO] == 1 and book._marks[ANN] == nil and book._wins[ANN] == nil)
end)

test("one that quits at once leaves everything as it was", function()
	local book = Book.new()
	finish(book, { [ANN] = "Kaiju", [BO] = "Commander" }, "Kaiju")
	quit(book, { [BO] = "Commander", [CY] = "Commander" }, ANN, true)
	assert(book:GetDone() == 1 and book:MarksOf(BO) == "L")
	assert(book._wins[BO] == 0 and book._wins[CY] == 0 and not book:IsVeteran(CY))
	local view = book:ViewFor(BO)
	assert(view.duel == nil and view.wins == nil and not view.isCounted)
	local _, own, theirs = book:RivalOf(BO)
	assert(own == 0 and theirs == 1)
end)

test("two of them have a score, with the side of each win", function()
	local book = Book.new()
	finish(book, { [ANN] = "Kaiju", [BO] = "Commander" }, "Kaiju")
	finish(book, { [ANN] = "Commander", [BO] = "Kaiju" }, "Commander")
	finish(book, { [ANN] = "Commander", [BO] = "Kaiju" }, "Kaiju")
	local duel = book:ViewFor(ANN).duel
	assert(duel.kaiju.name == "Bo" and duel.commander.name == "Ann")
	assert(duel.commander.wins == 2 and table.concat(duel.commander.on, " ") == "Kaiju Commander")
	assert(duel.kaiju.wins == 1 and duel.kaiju.on[1] == "Kaiju")
	assert(book:ViewFor(ANN).wins == nil)
	local rival, own, theirs = book:RivalOf(ANN)
	assert(rival == BO and own == 2 and theirs == 1)
end)

test("a long score keeps its number and the last few pictures", function()
	local book = Book.new()
	for _ = 1, 9 do
		finish(book, { [ANN] = "Kaiju", [BO] = "Commander" }, "Kaiju")
	end
	local own = book:ViewFor(ANN).duel.kaiju
	assert(own.wins == 9 and #own.on == 5)
end)

test("alone, or two against the computer, there is no score between them", function()
	local book = Book.new()
	finish(book, { [ANN] = "Kaiju" }, "Kaiju")
	assert(book:ViewFor(ANN).duel == nil and book:ViewFor(ANN).wins == nil)
	finish(book, { [ANN] = "Commander", [BO] = "Commander" }, "Commander")
	assert(book:ViewFor(ANN).duel == nil and book:RivalOf(ANN) == nil)
	assert(#book:ViewFor(ANN).wins == 2)
end)

test("three or more: the wins of each, the most first", function()
	local book = Book.new()
	finish(book, { [ANN] = "Kaiju", [BO] = "Commander", [CY] = "Commander" }, "Commander")
	finish(book, { [ANN] = "Commander", [BO] = "Commander", [CY] = "Kaiju" }, "Commander")
	local wins = book:ViewFor(CY).wins
	assert(wins[1].name == "Bo" and wins[1].wins == 2)
	assert(wins[2].name == "Ann" and wins[2].wins == 1 and wins[3].name == "Cy")
end)

local DUEL = { [ANN] = "Kaiju", [BO] = "Commander" }

test("whoever won most of the run is its champion, until the next one ends", function()
	local book = Book.new()
	for place = 1, 4 do
		assert(book:ViewFor(ANN) == nil or book:ViewFor(ANN).champion == nil)
		finish(book, DUEL, if place == 2 then "Commander" else "Kaiju")
	end
	local view = book:ViewFor(BO)
	assert(view.champion.name == "Ann" and view.champion.own == 3 and view.champion.theirs == 1)
	assert(view.duel.kaiju.isChampion and not view.duel.commander.isChampion)
	-- It stays through the next run, whoever wins the first rounds of that.
	for _ = 1, 3 do
		finish(book, DUEL, "Commander")
		assert(book:IsChampion(ANN) and book:ViewFor(ANN).duel.kaiju.isChampion)
		assert(book:ViewFor(ANN).champion == nil)
	end
	finish(book, DUEL, "Commander")
	assert(book:IsChampion(BO) and not book:IsChampion(ANN))
	assert(book:ViewFor(ANN).champion.own == 4 and book:ViewFor(ANN).champion.theirs == 0)
	book:Leave(BO)
	assert(not book:IsChampion(BO))
end)

test("level at the end is a draw, and nobody has the star", function()
	local book = Book.new()
	for place = 1, 4 do
		finish(book, DUEL, if place <= 2 then "Commander" else "Kaiju")
	end
	local champion = book:ViewFor(ANN).champion
	assert(champion and champion.name == nil)
	assert(not book:IsChampion(ANN) and not book:IsChampion(BO))
end)

test("alone or together against the computer there is no champion", function()
	for _, sides in { { [ANN] = "Kaiju" }, { [ANN] = "Commander", [BO] = "Commander" } } do
		local book = Book.new()
		for _ = 1, 4 do
			finish(book, sides, "Commander")
		end
		assert(book:ViewFor(ANN).isDone and book:ViewFor(ANN).champion == nil)
		assert(not book:IsChampion(ANN))
	end
end)

test("a round somebody walked out of makes nobody champion", function()
	local book = Book.new()
	for place = 1, 4 do
		book:Finish({
			sides = DUEL,
			names = NAMES,
			winner = if place == 1 then "Commander" else "Kaiju",
			counts = true,
			isBroken = place > 1,
		})
	end
	local champion = book:ViewFor(ANN).champion
	assert(champion.name == "Bo" and champion.own == 1 and champion.theirs == 0)
end)

test("with three, or somebody new, there is a champion but no score", function()
	local book = Book.new()
	local three = { [ANN] = "Kaiju", [BO] = "Commander", [CY] = "Commander" }
	for place = 1, 4 do
		finish(book, three, if place == 1 then "Commander" else "Kaiju")
	end
	local champion = book:ViewFor(CY).champion
	assert(champion.name == "Ann" and champion.own == nil)
	assert(book:ViewFor(CY).wins[1].isChampion)
	-- Wins against somebody who has gone are not a score against whoever came next.
	book = Book.new()
	finish(book, DUEL, "Kaiju")
	finish(book, DUEL, "Kaiju")
	book:Leave(BO)
	finish(book, { [ANN] = "Kaiju", [CY] = "Commander" }, "Kaiju")
	finish(book, { [ANN] = "Kaiju", [CY] = "Commander" }, "Commander")
	assert(book:ViewFor(ANN).champion.name == "Ann" and book:ViewFor(ANN).champion.own == nil)
	-- And with the other one gone, there was nobody to beat.
	finish(book, DUEL, "Kaiju")
	book:Leave(BO)
	for _ = 1, 3 do
		finish(book, { [ANN] = "Kaiju" }, "Kaiju")
	end
	assert(book:ViewFor(ANN).isDone and book:ViewFor(ANN).champion == nil)
	assert(not book:IsChampion(ANN))
end)

test("a late run can be tried with a score behind it", function()
	local book = Book.new()
	book:Join(ANN)
	book:Join(BO)
	book:Pretend(3)
	finish(book, DUEL, "Kaiju")
	assert(book:ViewFor(ANN).champion.own == 3 and book:ViewFor(ANN).champion.theirs == 1)
	book:Pretend(3)
	finish(book, DUEL, "Commander")
	assert(book:ViewFor(ANN).champion.name == nil)
end)

test("whoever has played on another day skips the first round of the run", function()
	local book = Book.new()
	book:Join(ANN)
	book:Join(BO)
	book:Claim(ANN)
	assert(book:IsVeteran(ANN) and not book:IsVeteran(BO))
	assert(book:MarksOf(ANN) == "-" and book:MarksOf(BO) == "-")
	assert(
		Rules.KindFor(book:GetDone(), 1, 1) == "One"
			and Rules.KindFor(book:GetDone(), 2, 1) == "One"
	)
	assert(Rules.KindFor(book:GetDone(), 5, 1) == "WarmUp", "a crowd of newcomers comes first")
	-- Later on it changes nothing for the others.
	finish(book, DUEL, "Kaiju")
	local done = book:GetDone()
	book:Claim(CY)
	assert(book:GetDone() == done and book:IsVeteran(CY))
end)

test("whoever arrives while the first round is on does not take it from the others", function()
	local book = Book.new()
	book:Join(ANN)
	book:Know(BO)
	assert(book:IsVeteran(BO) and book:GetDone() == 0 and book:MarksOf(ANN) == "")
	finish(book, { [ANN] = "Commander" }, "Commander")
	assert(book:MarksOf(ANN) == "W" and book:MarksOf(BO) == "-")
end)

test("the champion's name has a star", function()
	assert(Rules.Starred("Ann", true) == "★ Ann")
	assert(Rules.Starred("Ann", nil) == "Ann" and Rules.Starred("Ann", false) == "Ann")
end)

test("nothing is kept of somebody who left", function()
	local book = Book.new()
	finish(book, { [ANN] = "Kaiju", [BO] = "Commander" }, "Kaiju")
	book:Leave(BO)
	assert(book:RivalOf(ANN) == nil and next(book._duels) == nil)
	assert(book:MarksOf(ANN) == "W" and book:MarksOf(BO) == "")
	book:Join(BO)
	assert(not book:IsVeteran(BO) and book:MarksOf(BO) == "-")
	-- Whoever is left has played none of it, so the run is theirs to begin.
	book:Leave(ANN)
	assert(book:GetDone() == 0 and book:MarksOf(BO) == "")
	book:Leave(BO)
	for _, name in { "_marks", "_wins", "_veterans", "_duels", "_rivals", "_views", "_fought" } do
		assert(next(book[name]) == nil, name)
	end
end)

test("the names of the rounds are short enough for the card", function()
	for _, look in Rules.Kinds do
		assert(#look.title <= 14, look.title)
		assert(#look.say <= 40, look.say)
	end
end)

test("whoever keeps losing to somebody else is known, whichever side they were on", function()
	local book = Book.new()
	for _, id in { ANN, BO } do
		book:Join(id)
	end
	finish(book, { [ANN] = "Kaiju", [BO] = "Commander" }, "Kaiju")
	finish(book, { [ANN] = "Commander", [BO] = "Kaiju" }, "Commander", false)
	assert(book:LostInARow(BO) == 2 and book:LostInARow(ANN) == 0)
	-- Together against the computer they lose nothing to each other.
	finish(book, { [ANN] = "Commander", [BO] = "Commander" }, "Kaiju")
	assert(book:LostInARow(BO) == 2 and book:LostInARow(ANN) == 0)
	finish(book, { [ANN] = "Kaiju", [BO] = "Commander" }, "Commander")
	assert(book:LostInARow(BO) == 0 and book:LostInARow(ANN) == 1)
	book:Leave(ANN)
	assert(book:LostInARow(ANN) == 0)
end)

print(`run_rules: {passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
