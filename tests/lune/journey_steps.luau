--!strict

-- How far a new player is said to have got (JourneySteps).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/journey_steps.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")

local JourneySteps = luau.load(fs.readFile("src/shared/JourneySteps.luau"), {
	debugName = "JourneySteps",
})() :: any

-- Every step somebody is sent on by these moments, in order.
local function walk(moments: { string }): string
	local reached, steps = 0, {}
	for _, moment in moments do
		local step = JourneySteps.Next(reached, moment)
		if step then
			assert(step > reached, "a step back")
			assert(type(JourneySteps.Name(step)) == "string", `step {step} has no name`)
			reached = step
			table.insert(steps, tostring(step))
		end
	end
	return table.concat(steps, " ")
end

local function same(moments: { string }, want: string)
	local got = walk(moments)
	assert(got == want, `{table.concat(moments, ", ")}: got {got}, not {want}`)
end

same({ "Joined", "Chose", "Started", "Did", "Finished" }, "1 2 3 4 5")
-- What happens again and again in a round is one step.
same({ "Joined", "Chose", "Started", "Did", "Did", "Did", "Started", "Finished" }, "1 2 3 4 5")
-- The second round, and then no more.
same({
	"Joined",
	"Chose",
	"Started",
	"Did",
	"Finished",
	"Chose",
	"Started",
	"Did",
	"Finished",
	"Chose",
	"Started",
	"Finished",
}, "1 2 3 4 5 6 7")
-- Somebody who only stood about still played it.
same({ "Joined", "Chose", "Started", "Finished", "Started" }, "1 2 3 5 6")
-- Leaving and asking again before the first round is over changes nothing.
same({ "Joined", "Chose", "Started", "Chose", "Started" }, "1 2 3")

print("journey steps: ok")
