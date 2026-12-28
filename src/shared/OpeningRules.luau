--!strict

-- One order at a time: when the opening of a round is over.
--
-- A round used to begin with a goal card that said CAPTURE YOUR FACTORY and a line across
-- the screen that said DEFEND YOUR POWER STATION, which nothing could hurt for minutes
-- yet. So until the first goal is done the line keeps quiet, and what it had to say is
-- kept for later (KaijuIntelController), unless it matters now. Plain values in and out.
-- That this is easier to follow is a hypothesis (docs/DECISIONS.md).
local OpeningRules = {}

export type Moment = {
	isKaiju: boolean,
	-- The first goal the card gave this round and the one on it now (GuideRules), or
	-- nothing while there is no card.
	first: string?,
	step: string?,
	-- The player has switched the card off.
	guideOff: boolean,
	-- The kaiju has not evolved, so nothing in a city can be hurt.
	isYoung: boolean,
	-- How far a kaiju that somebody can see is from this commander's city.
	kaijuToCity: number?,
	-- The first minute of a new commander (FirstRound.QuietSeconds).
	isQuiet: boolean?,
}

-- In studs. Nearer than this the city needs defending, whatever is unfinished. The camps
-- on the moon are about a thousand from the cities, and a kaiju at one is only feeding.
OpeningRules.NearCity = 900

-- These come up in the middle of another goal, which is still there afterwards.
local DETOURS: { [string]: boolean } = table.freeze({ wild = true, rest = true })

function OpeningRules.IsOver(moment: Moment): boolean
	if moment.guideOff then
		return true
	end
	if not moment.isKaiju then
		local distance = moment.kaijuToCity or math.huge
		if not moment.isYoung or distance < OpeningRules.NearCity then
			return true
		end
	end
	if moment.isQuiet then
		return false
	end
	local first, step = moment.first, moment.step
	return first ~= nil and step ~= nil and step ~= first and not DETOURS[step]
end

return table.freeze(OpeningRules)
