--!strict

-- How much of an answer hangs on the guesses about people. Every guess in Round.Usual is
-- moved by up to a quarter, all of them at once, thirty times over; what comes out most of the
-- time is what the simulation can be said to know.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/sure.luau
local Many = require("./many")
local Round = require("./round")

local BATCHES, TRIES = 30, 48

print("== WHO WINS, WITH EVERY GUESS UP TO A QUARTER OUT (lowest tenth, middle, highest tenth)")
for _, id in { "LoneKaiju", "LoneCommander", "Two", "Three", "Five" } do
	local wins = {} :: { number }
	for batch = 1, BATCHES do
		math.randomseed(batch * 31)
		local play = table.clone(Round.Usual) :: any
		for name, value in play do
			if type(value) == "number" then
				play[name] = value * (0.75 + 0.5 * math.random())
			end
		end
		local effort = 0.75 + 0.5 * math.random()
		play.Effort = function(skill: number): number
			return Round.Usual.Effort(skill) * effort
		end
		local sort = table.clone(Many.Sorts[id])
		sort.play, sort.tries = play, TRIES
		table.insert(wins, Many.Play(sort).wins * 100)
	end
	table.sort(wins)
	print(
		string.format(
			"%-34s kaiju wins %3.0f%% .. %3.0f%% .. %3.0f%%",
			Many.Sorts[id].name,
			wins[3],
			wins[15],
			wins[28]
		)
	)
end
