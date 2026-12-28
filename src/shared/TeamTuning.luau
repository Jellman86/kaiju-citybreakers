--!strict

-- Two or more people defending together against the computer's kaiju. It has as many cities to
-- break as there are of them, and while it is at one the others get ready. So the more there
-- are, the more it can take. And like SoloTuning, a round won makes the next one a little
-- harder and a round lost a little easier, for all of them together.
-- Not in Total Destruction, which keeps its own numbers. Provisional: n = 0 people.
local TeamTuning = {}

-- On each player, for as long as they are on this server.
TeamTuning.Attribute = "TeamLevel"
TeamTuning.First = 0
TeamTuning.Easiest = -3
TeamTuning.Hardest = 3

-- For two, three and four of them.
local KAIJU_HEALTH = table.freeze({ [2] = 1.31, [3] = 1.58, [4] = 1.78 })
local KAIJU_HEALTH_STEP = 0.08

function TeamTuning.Clamp(level: any): number
	if type(level) ~= "number" or level ~= level then
		return TeamTuning.First
	end
	return math.clamp(math.round(level), TeamTuning.Easiest, TeamTuning.Hardest)
end

-- How good they are together: the middle of what each of them has got to.
function TeamTuning.LevelOf(levels: { any }): number
	local sum = 0
	for _, level in levels do
		sum += TeamTuning.Clamp(level)
	end
	return TeamTuning.Clamp(sum / math.max(1, #levels))
end

function TeamTuning.After(level: any, won: boolean): number
	return TeamTuning.Clamp(TeamTuning.Clamp(level) + (if won then 1 else -1))
end

-- How tough the computer's kaiju is, for so many commanders. One alone has SoloTuning.
function TeamTuning.KaijuHealth(commanders: number, level: any): number
	local usual = KAIJU_HEALTH[math.min(commanders, 4)]
	return if usual then usual + KAIJU_HEALTH_STEP * TeamTuning.Clamp(level) else 1
end

return table.freeze(TeamTuning)
