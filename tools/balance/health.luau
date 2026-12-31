--!strict

-- What a softer kaiju and more guns in one city do to who wins, on paper. Each line is a
-- process of its own. Version 38 is the first case, 39 the others. A city with ten guns of one commander's
-- stands for one where somebody has come to help and brought their own five.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/health.luau
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local Many = require("./many")

local SORTS = { "LoneKaiju", "LoneCommander", "Two", "Three", "Five", "TeamTwo", "TeamFour" }
local TOUGHER = {
	{ "Config", "KaijuHealthBase = 9450,", "KaijuHealthBase = 10500," },
	{ "Config", "KaijuHealthPerExtraCity = 2700,", "KaijuHealthPerExtraCity = 3000," },
}
type Case = { name: string, changes: { { string } }, guns: number }
local CASES: { Case } = {
	{ name = "as it was", changes = TOUGHER, guns = 5 },
	{ name = "health -10%", changes = {}, guns = 5 },
	{ name = "and 10 guns", changes = {}, guns = 10 },
	{ name = "and 15 guns", changes = {}, guns = 15 },
}
local TRIES, AT_ONCE = 500, 12

local mine = process.env.BALANCE_HEALTH
if mine then
	local parts = string.split(mine, "|")
	local setup = table.clone(Many.Sorts[parts[1]])
	setup.tries, setup.gunLimit = TRIES, tonumber(parts[2])
	local result = Many.Play(setup)
	print(string.format("%3.0f%% g%.1f", result.wins * 100, result.guns))
	return
end

local jobs = {} :: { { sort: string, case: Case } }
for index = #SORTS, 1, -1 do
	for _, case in CASES do
		table.insert(jobs, { sort = SORTS[index], case = case })
	end
end
local answers, nextJob, left = {} :: { [string]: string }, 1, #jobs
for _ = 1, AT_ONCE do
	task.spawn(function()
		while nextJob <= #jobs do
			local job = jobs[nextJob]
			nextJob += 1
			local result = process.exec("lune", { "run", "tools/balance/health.luau" }, {
				env = {
					BALANCE_HEALTH = `{job.sort}|{job.case.guns}`,
					BALANCE_TRY = serde.encode("json", job.case.changes),
				},
			})
			answers[`{job.sort}|{job.case.name}`] = if result.ok
				then string.gsub(result.stdout, "%s+$", "")
				else string.sub(result.stderr, 1, 200)
			left -= 1
		end
	end)
end
while left > 0 do
	task.wait(0.1)
end
print("How often the kaiju wins, and the most guns one commander had")
for _, sort in SORTS do
	local line = string.format("%-14s", sort)
	for _, case in CASES do
		line ..= string.format(" %s: %-12s", case.name, answers[`{sort}|{case.name}`])
	end
	print(line)
end
