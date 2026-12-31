--!strict

-- Who wins a vote in the lobby (VoteRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/vote_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local VoteRules =
	luau.load(fs.readFile("src/shared/VoteRules.luau"), { debugName = "VoteRules" })() :: any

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

local MAPS = { "island", "deep", "moon" }
local function never(_: number): number
	error("nothing here is left to chance")
end
local function ballot(name: string, choice: string?, missed: number?): any
	return { name = name, choice = choice, missed = missed or 0 }
end

test("one player gets what they pressed", function()
	for _, id in MAPS do
		local won = VoteRules.Count(MAPS, { ballot("A", id) }, "island", never)
		assert(won.id == id and won.how == "Most" and won.votes == 1, id)
	end
end)

test("somebody who was not asked does not cancel out a vote", function()
	local won =
		VoteRules.Count(MAPS, { ballot("A"), ballot("B", "moon"), ballot("C") }, "island", never)
	assert(won.id == "moon" and won.how == "Most")
end)

test("nobody voted: the same again, and never a draw", function()
	local won = VoteRules.Count(MAPS, { ballot("A"), ballot("B") }, "deep", never)
	assert(won.id == "deep" and won.how == "Same" and won.votes == 0)
	assert(VoteRules.Count(MAPS, {}, "moon", never).id == "moon")
end)

test("the most votes win, wherever they are in the list", function()
	local won = VoteRules.Count(
		MAPS,
		{ ballot("A", "island", 5), ballot("B", "moon"), ballot("C", "moon") },
		"island",
		never
	)
	assert(won.id == "moon" and won.votes == 2 and won.against == 1, "and nobody's turn beats that")
	won = VoteRules.Count(
		MAPS,
		{ ballot("A", "island"), ballot("B", "island"), ballot("C", "moon") },
		"moon",
		never
	)
	assert(won.id == "island" and won.votes == 2 and won.against == 1)
end)

test("a level vote goes to whoever missed out last time", function()
	local won =
		VoteRules.Count(MAPS, { ballot("Sam", "moon", 1), ballot("Kit", "deep") }, "island", never)
	assert(won.id == "moon" and won.how == "Turn" and won.turnOf == "Sam")
	won = VoteRules.Count(
		MAPS,
		{ ballot("Sam", "moon", 1), ballot("Kit", "deep", 2) },
		"island",
		never
	)
	assert(won.id == "deep" and won.turnOf == "Kit", "the longest wait")
end)

test("only when that is level too is it left to chance", function()
	for drawn = 1, 2 do
		local won = VoteRules.Count(
			MAPS,
			{ ballot("A", "island"), ballot("B", "moon") },
			"deep",
			function(count)
				assert(count == 2, "a map nobody asked for is not in the draw")
				return drawn
			end
		)
		assert(won.how == "Luck" and won.id == (if drawn == 1 then "island" else "moon"))
	end
end)

test("two players who never agree take turns", function()
	local missed = { 0, 0 }
	local picks = { "island", "moon" }
	local last = 0
	for round = 1, 12 do
		local won = VoteRules.Count(
			MAPS,
			{ ballot("A", picks[1], missed[1]), ballot("B", picks[2], missed[2]) },
			"deep",
			function()
				return 1
			end
		)
		local winner = if won.id == picks[1] then 1 else 2
		assert(winner ~= last, `round {round}: the same one twice running`)
		assert(round == 1 or won.how == "Turn", `round {round}: {won.how}`)
		last = winner
		for index = 1, 2 do
			missed[index] = VoteRules.Missed(missed[index], picks[index], won.id)
		end
	end
end)

test("a vote for something that cannot be played counts for nothing", function()
	local won = VoteRules.Count(
		{ "island" },
		{ ballot("A", "moon"), ballot("B", "?") },
		"island",
		never
	)
	assert(won.id == "island" and won.how == "Same")
end)

test("whoever did not vote has not missed out", function()
	assert(VoteRules.Missed(2, nil, "moon") == 2)
	assert(VoteRules.Missed(2, "moon", "moon") == 0)
	assert(VoteRules.Missed(2, "deep", "moon") == 3)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
