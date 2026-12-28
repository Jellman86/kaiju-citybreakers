--!strict

-- What it does to a round when the computer runs the cities that nobody commands (FillRules):
-- who wins, how long it takes, when the kaiju is first at a city and how many fall. Each line
-- is a process of its own.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/fill.luau
local process = require("@lune/process")
local task = require("@lune/task")

local Many = require("./many")

local SORTS = { "LoneCommander", "Two", "Three", "Four", "TeamTwo", "TeamThree" }
local SKILLS = { 0.3, 0.5, 0.9 }
-- What they voted for, how much of their time commanders help the others, and how it is played.
local CASES = {
	"nobody:0:cores",
	"computer:0:cores",
	"computer:0.4:cores",
	"nobody:0:ruin",
	"computer:0:ruin",
}
local TRIES, AT_ONCE = 300, 13

local mine = process.env.BALANCE_FILL
if mine then
	local parts = string.split(mine, "|")
	local setup = Many.With(Many.Sorts[parts[1]], tonumber(parts[2]) :: number)
	local case = string.split(parts[3], ":")
	setup.tries, setup.fill = TRIES, case[1]
	setup.helps, setup.ruin = tonumber(case[2]), case[3] == "ruin"
	if setup.level then
		setup.level = 0
	end
	local result = Many.Play(setup)
	print(
		string.format(
			"%3.0f%% %2d:%02d a%d:%02d c%.1f q%d",
			result.wins * 100,
			result.seconds // 60,
			result.seconds % 60,
			result.arrived // 60,
			result.arrived % 60,
			result.cities,
			result.quiet
		)
	)
	return
end

local jobs = {} :: { string }
for _, id in SORTS do
	for _, skill in SKILLS do
		for _, case in CASES do
			table.insert(jobs, `{id}|{skill}|{case}`)
		end
	end
end
local answers, nextJob, left = {} :: { [string]: string }, 1, #jobs
for _ = 1, AT_ONCE do
	task.spawn(function()
		while nextJob <= #jobs do
			local job = jobs[nextJob]
			nextJob += 1
			local result = process.exec("lune", { "run", "tools/balance/fill.luau" }, {
				env = { BALANCE_FILL = job },
			})
			answers[job] = string.gsub(result.stdout .. result.stderr, "%s+$", "")
			left -= 1
		end
	end)
end
while left > 0 do
	task.wait(0.1)
end
print("Kaiju's wins, length, a = first at a city, c = cities lost, q = longest wait in seconds.")
for _, id in SORTS do
	print(`\n== {string.upper(Many.Sorts[id].name)}`)
	for _, skill in SKILLS do
		local line = string.format("%.1f", skill)
		for _, case in CASES do
			line ..= string.format("  %s %-24s", case, answers[`{id}|{skill}|{case}`])
		end
		print(line)
	end
end
