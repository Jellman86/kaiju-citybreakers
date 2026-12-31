--!strict

-- Rounds 1, 4 and 5 of a run (RunRules), for weak, average and good players and on each map:
-- who wins, how long and how close it is, when a kaiju in a city is first shot at, and how
-- long at a stretch anybody has nothing to do. Each sort of round is a process of its own.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/rounds_run.luau
local process = require("@lune/process")
local task = require("@lune/task")

local Many = require("./many")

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
local PLACES = { 1, 4, 5 }
local TRIES = 400

local AT_ONCE = 12

local function play(id: string, place: number)
	local sort = Many.Sorts[id]
	for _, skill in Many.Skills do
		local setup = Many.With(sort, skill.skill)
		setup.round, setup.tries = place, TRIES
		local result = Many.Play(setup)
		local level = if sort.level then string.format(" (level %+.1f)", result.level) else ""
		print(Many.Row(`round {place}, {skill.name}{level}`, result))
	end
	for _, map in { "island", "deep", "moon" } do
		local setup = Many.With(sort, 0.5)
		setup.round, setup.tries, setup.region = place, TRIES, map
		print(Many.Row(`round {place}, average, {map}`, Many.Play(setup)))
	end
end

local mine = process.env.BALANCE_SORT
if mine then
	local parts = string.split(mine, "|")
	play(parts[1], tonumber(parts[2]) :: number)
	return
end
local jobs = {} :: { string }
-- The long ones first.
for _, place in { 5, 4, 1 } do
	for _, id in SORTS do
		table.insert(jobs, `{id}|{place}`)
	end
end
local answers, nextJob, left = {} :: { [string]: string }, 1, #jobs
for _ = 1, AT_ONCE do
	task.spawn(function()
		while nextJob <= #jobs do
			local job = jobs[nextJob]
			nextJob += 1
			local result = process.exec("lune", { "run", "tools/balance/rounds_run.luau" }, {
				env = { BALANCE_SORT = job, BALANCE_TRY = process.env.BALANCE_TRY },
			})
			answers[job] = result.stdout .. result.stderr
			left -= 1
		end
	end)
end
while left > 0 do
	task.wait(0.1)
end
for _, id in SORTS do
	print(`\n== {string.upper(Many.Sorts[id].name)}\n{Many.Head}`)
	for _, place in PLACES do
		print((string.gsub(answers[`{id}|{place}`], "%s+$", "")))
	end
end
