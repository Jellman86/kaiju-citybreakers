--!strict

-- What the last stand does to who wins (LastStandRules): the same rounds without it and with
-- it, and how the kaiju's health goes once one city is left.
-- Each comparison has a process of its own, so that all of them take as long as one.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/last_stand.luau
local process = require("@lune/process")
local task = require("@lune/task")

local Rounds = require("./many")

local Sorts = Rounds.Sorts

type Case = { name: string, sort: any, changes: { [string]: any }? }

local function compare(name: string, sort: any, changes: { [string]: any }?)
	for _, without in { true, false } do
		local setup = table.clone(sort)
		for key, value in changes or {} do
			setup[key] = value
		end
		setup.tries, setup.noStand = if #sort.commanders == 1 then 1440 else 480, without
		local result = Rounds.Play(setup)
		local stands = result.stands
		print(
			string.format(
				"%-36s %-7s kaiju wins %3.0f%%  %d:%02d  | came to one city %3.0f%%, won %3.0f%% of those; health then %3.0f%%, least %3.0f%%, under half %3.0f%%, under a quarter %3.0f%%",
				name,
				if without then "without" else "with",
				result.wins * 100,
				result.seconds // 60,
				result.seconds % 60,
				stands.share * 100,
				stands.wins * 100,
				stands.stood * 100,
				stands.least * 100,
				stands.half * 100,
				stands.quarter * 100
			)
		)
	end
end

local CASES: { Case } = {}
for _, skill in { 0.15, 0.25, 0.42, 0.6 } do
	table.insert(CASES, {
		name = `lone kaiju, first round, skill {skill}`,
		sort = Sorts.LoneKaiju,
		changes = { kaiju = skill },
	})
end
for _, level in { 1, 3 } do
	table.insert(CASES, {
		name = `lone kaiju, level {level}`,
		sort = Sorts.LoneKaiju,
		changes = { level = level },
	})
end
table.insert(CASES, { name = "one against one", sort = Sorts.Two })
for _, level in { -1, 1, 3 } do
	table.insert(CASES, {
		name = `one against the computer, level {level}`,
		sort = Sorts.LoneCommander,
		changes = { level = level },
	})
end
table.insert(CASES, { name = "one against two", sort = Sorts.Three })
table.insert(CASES, { name = "one against four", sort = Sorts.Five })
for _, sort in { Sorts.TeamTwo, Sorts.TeamThree, Sorts.TeamFour } do
	table.insert(CASES, { name = sort.name, sort = sort })
end

local which = tonumber(process.args[1])
if which then
	local case = CASES[which]
	compare(case.name, case.sort, case.changes)
	return
end
local said, left = {} :: { string }, #CASES
for index = 1, #CASES do
	task.spawn(function()
		local run =
			process.exec("lune", { "run", "tools/balance/last_stand.luau", tostring(index) })
		said[index] = if run.ok then run.stdout else run.stderr
		left -= 1
	end)
end
while left > 0 do
	task.wait(0.1)
end
print(table.concat(said))
