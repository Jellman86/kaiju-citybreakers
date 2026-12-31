--!strict

-- What airbases, planes and nests do to who wins: the same rounds as version 37 had them and as
-- they are now, by kaiju. Each line is a process of its own.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/air.luau
local process = require("@lune/process")
local task = require("@lune/task")

local KaijuRoster = require("./shared")("KaijuRoster")
local Many = require("./many")

local SORTS = { "Two", "Three", "Five", "TeamTwo", "TeamFour", "LoneCommander" }
local TRIES, AT_ONCE = 700, 13

local mine = process.env.BALANCE_AIR
if mine then
	local parts = string.split(mine, "|")
	local setup = table.clone(Many.Sorts[parts[1]])
	setup.kaijuId, setup.tries = parts[2], TRIES
	if setup.level then
		setup.level = 0
	end
	setup.noAir = parts[3] == "before"
	local result = Many.Play(setup)
	local flying = 0
	local all = 0
	for source, amount in result.by do
		all += amount
		flying += if source == "flying" then amount else 0
	end
	print(
		string.format(
			"%3.0f%% %d:%02d  planes %.1f (%.0f%% of the harm)  nests %.1f",
			result.wins * 100,
			result.seconds // 60,
			result.seconds % 60,
			result.planes,
			flying / math.max(1, all) * 100,
			result.nests
		)
	)
	return
end

local jobs = {} :: { string }
for _, id in SORTS do
	for _, kind in KaijuRoster.Order do
		for _, when in { "before", "now" } do
			table.insert(jobs, `{id}|{kind.id}|{when}`)
		end
	end
end
-- The long ones first: a city each for four people takes the longest.
table.sort(jobs, function(a, b)
	local function weight(job: string): number
		return if string.find(job, "Five") or string.find(job, "Four") then 0 else 1
	end
	return if weight(a) == weight(b) then a < b else weight(a) < weight(b)
end)
local answers, nextJob, left = {} :: { [string]: string }, 1, #jobs
for _ = 1, AT_ONCE do
	task.spawn(function()
		while nextJob <= #jobs do
			local job = jobs[nextJob]
			nextJob += 1
			local result = process.exec("lune", { "run", "tools/balance/air.luau" }, {
				env = { BALANCE_AIR = job },
			})
			answers[job] = string.gsub(result.stdout .. result.stderr, "%s+$", "")
			left -= 1
		end
	end)
end
while left > 0 do
	task.wait(0.1)
end
for _, id in SORTS do
	print(`\n== {string.upper(Many.Sorts[id].name)}`)
	for _, kind in KaijuRoster.Order do
		print(
			string.format(
				"%-10s before %s\n%-10s now    %s",
				kind.id,
				answers[`{id}|{kind.id}|before`],
				"",
				answers[`{id}|{kind.id}|now`]
			)
		)
	end
end
