--!strict

-- How much of an answer hangs on the guesses about people. Every guess in Round.Usual is
-- moved by up to a quarter, all of them at once, thirty times over; what comes out most of the
-- time is what the simulation can be said to know. Each sort of round is a process of its own.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/sure.luau
local process = require("@lune/process")
local task = require("@lune/task")

local Many = require("./many")
local Round = require("./round")

local BATCHES, TRIES = 30, 48

local SORTS = {
	"LoneKaiju",
	"LoneCommander",
	"TeamTwo",
	"TeamThree",
	"TeamFour",
	"Two",
	"Three",
	"Five",
}

local function play(id: string)
	local wins = {} :: { number }
	for batch = 1, BATCHES do
		math.randomseed(batch * 31)
		local guesses = table.clone(Round.Usual) :: any
		for name, value in guesses do
			if type(value) == "number" then
				guesses[name] = value * (0.75 + 0.5 * math.random())
			end
		end
		local effort = 0.75 + 0.5 * math.random()
		guesses.Effort = function(skill: number): number
			return Round.Usual.Effort(skill) * effort
		end
		local sort = table.clone(Many.Sorts[id])
		sort.play, sort.tries = guesses, TRIES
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

local mine = process.args[1]
if mine then
	play(mine)
	return
end
print("== WHO WINS, WITH EVERY GUESS UP TO A QUARTER OUT (lowest tenth, middle, highest tenth)")
local said, left = {} :: { string }, #SORTS
for index, id in SORTS do
	task.spawn(function()
		local run = process.exec("lune", { "run", "tools/balance/sure.luau", id })
		said[index] = if run.ok then run.stdout else run.stderr
		left -= 1
	end)
end
while left > 0 do
	task.wait(0.1)
end
print((string.gsub(table.concat(said), "\n+$", "")))
