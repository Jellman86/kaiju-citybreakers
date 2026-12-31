--!strict

-- How far somebody new gets, one step after another. The Creator Dashboard shows how many
-- stop at each (JourneyService sends them), which says what to mend first.
-- A number keeps its meaning for ever, or the old numbers and the new ones cannot be
-- compared: put anything new at the end.
local JourneySteps = {}

export type Moment = "Joined" | "Chose" | "Started" | "Did" | "Finished"

local NAMES = table.freeze({
	"Joined",
	"Chose a side",
	"Started a round",
	"Did something that counts",
	"Finished a round",
	"Started a second round",
	"Finished a second round",
})

-- What a moment is once a round has been played to its end, and before.
local FIRST: { [string]: number } = { Joined = 1, Chose = 2, Started = 3, Did = 4, Finished = 5 }
local SECOND: { [string]: number } = { Started = 6, Finished = 7 }

-- The step this takes somebody to who is at `reached`, or nil if they were there already.
function JourneySteps.Next(reached: number, moment: Moment): number?
	local step = if reached >= FIRST.Finished then SECOND[moment] else FIRST[moment]
	return if step and step > reached then step else nil
end

function JourneySteps.Name(step: number): string
	return NAMES[step]
end

return table.freeze(JourneySteps)
