--!strict

-- How many guns of their own a commander may have in one city and what those pay, and who wins
-- with how many: by what they build and by how good they are. Each line is a process of its own.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/guns.luau
local process = require("@lune/process")
local task = require("@lune/task")

local Many = require("./many")

local SORTS = { "LoneCommander", "Two", "Three", "TeamTwo", "TeamFour" }
local SKILLS = { 0.5, 0.9 }
local POLICIES = { "Mixed", "Rocket", "Minigun" }
-- So many guns, and so much for a point of harm. The first is version 37.
local CASES = { "8:0.35", "5:0.35", "6:0.12", "5:0.12", "4:0.12", "5:0" }
local TRIES, AT_ONCE = 300, 13

local mine = process.env.BALANCE_GUNS
if mine then
	local parts = string.split(mine, "|")
	local setup = Many.With(Many.Sorts[parts[1]], tonumber(parts[2]) :: number)
	local case = string.split(parts[4], ":")
	setup.policy, setup.tries = parts[3], TRIES
	setup.gunLimit, setup.gunShare = tonumber(case[1]), tonumber(case[2])
	-- The same person at the kaiju's end throughout.
	setup.kaiju = if setup.kaiju then 0.5 else nil
	if setup.level then
		setup.level = 0
	end
	local result = Many.Play(setup)
	print(
		string.format("%3.0f%% g%.1f p%.0f", result.wins * 100, result.guns, result.unspent)
	)
	return
end

local jobs = {} :: { string }
for _, id in SORTS do
	for _, skill in SKILLS do
		for _, policy in POLICIES do
			for _, case in CASES do
				table.insert(jobs, `{id}|{skill}|{policy}|{case}`)
			end
		end
	end
end
-- The long ones first.
table.sort(jobs, function(a, b)
	local function weight(job: string): number
		return if string.find(job, "Four") then 0 else 1
	end
	return if weight(a) == weight(b) then a < b else weight(a) < weight(b)
end)
local answers, nextJob, left = {} :: { [string]: string }, 1, #jobs
for _ = 1, AT_ONCE do
	task.spawn(function()
		while nextJob <= #jobs do
			local job = jobs[nextJob]
			nextJob += 1
			local result = process.exec("lune", { "run", "tools/balance/guns.luau" }, {
				env = { BALANCE_GUNS = job },
			})
			answers[job] = string.gsub(result.stdout .. result.stderr, "%s+$", "")
			left -= 1
		end
	end)
end
while left > 0 do
	task.wait(0.1)
end
print("The kaiju's wins, the most guns somebody had, and the points they had left over.")
for _, id in SORTS do
	print(`\n== {string.upper(Many.Sorts[id].name)}`)
	for _, skill in SKILLS do
		for _, policy in POLICIES do
			local line = string.format("%.1f %-8s", skill, policy)
			for _, case in CASES do
				line ..= string.format("  %s %-14s", case, answers[`{id}|{skill}|{policy}|{case}`])
			end
			print(line)
		end
	end
end
