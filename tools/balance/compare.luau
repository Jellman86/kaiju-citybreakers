--!strict

-- Tries several sets of numbers side by side without touching the game. Each change is a
-- module, what it says now and what it should say instead.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/compare.luau
local process = require("@lune/process")
local serde = require("@lune/serde")
local task = require("@lune/task")

local TRIES = require("./tries") :: { { name: string, changes: { { string } } } }
local AT_ONCE = 6

local answers = {} :: { [number]: string }
local nextTry, left = 1, #TRIES
for _ = 1, AT_ONCE do
	task.spawn(function()
		while nextTry <= #TRIES do
			local index = nextTry
			nextTry += 1
			local result = process.exec("lune", { "run", "tools/balance/quick.luau" }, {
				env = { BALANCE_TRY = serde.encode("json", TRIES[index].changes) },
			})
			answers[index] = result.stdout .. result.stderr
			left -= 1
		end
	end)
end
while left > 0 do
	task.wait(0.1)
end
for index, try in TRIES do
	print(`\n### {try.name}\n{answers[index]}`)
end
