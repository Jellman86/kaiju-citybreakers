--!strict

-- The run of five rounds (RunRules) and what the server remembers of it, and of who has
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
	book:Finish({ sides = sides, names = NAMES, winner = winner, counts = counts ~= false })
end

test("five rounds, each more of a party, and then from the start", function()
	local plan = {}
	for place = 1, 6 do
		table.insert(plan, Rules.KindAt(place))
	end
	assert(table.concat(plan, " ") == "WarmUp One One Double Big WarmUp", table.concat(plan, " "))
end)

test("newcomers are spared, one new friend is not", function()
	assert(Rules.KindFor(0, 1, 0) == "WarmUp" and Rules.KindFor(3, 1, 0) == "WarmUp")
	assert(Rules.KindFor(3, 5, 2) == "WarmUp")
	assert(Rules.KindFor(3, 2, 1) == "Double" and Rules.KindFor(4, 5, 3) == "Big")
end)

test("a round newcomers were spared is still to come", function()
	assert(Rules.Counts(0, "WarmUp") and Rules.Counts(4, "Big") and Rules.Counts(2, "One"))
	assert(not Rules.Counts(4, "WarmUp") and not Rules.Counts(3, "WarmUp"))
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
	assert(book:ViewFor(ANN).next == "One" and book:ViewFor(BO).next == "One")
	assert(book:ViewFor(CY) == nil)
	local won, played = Rules.Tally(book:MarksOf(BO))
	assert(won == 1 and played == 1)
end)

test("the fifth ends the run, is still shown, and the next begins", function()
	local book = Book.new()
	for _ = 1, 5 do
		finish(book, { [ANN] = "Kaiju" }, "Kaiju")
	end
	local view = book:ViewFor(ANN)
	assert(view.marks == "WWWWW" and view.isDone and view.next == "WarmUp")
	assert(book:GetDone() == 0 and book:MarksOf(ANN) == "")
	finish(book, { [ANN] = "Kaiju" }, "Commander")
	assert(book:ViewFor(ANN).marks == "L" and not book:ViewFor(ANN).isDone)
end)

test("a kaiju that quits does not use up a round, but loses to the other one", function()
	local book = Book.new()
	finish(book, { [ANN] = "Kaiju", [BO] = "Commander" }, "Commander", false)
	assert(book:GetDone() == 0 and book:MarksOf(ANN) == "")
	assert(book:ViewFor(ANN).isCounted == false and book:ViewFor(ANN).next == "WarmUp")
	local _, own, theirs = book:RivalOf(BO)
	assert(own == 1 and theirs == 0)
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
	for _, name in { "_marks", "_wins", "_veterans", "_duels", "_rivals", "_views" } do
		assert(next(book[name]) == nil, name)
	end
end)

test("the names of the rounds are short enough for the card", function()
	for _, look in Rules.Kinds do
		assert(#look.title <= 14, look.title)
		assert(#look.say <= 40, look.say)
	end
end)

print(`run_rules: {passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
