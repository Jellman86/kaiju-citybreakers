--!strict

-- One player far better than the other wins every round, on either side, and the other stops
-- wanting to play. So whoever has lost two in a row to other players starts the next one
-- stronger, and it is said out loud to everybody: nobody is let win in secret. It is gone as
-- soon as they win. Against the computer SoloTuning and TeamTuning see to that instead.
-- That it keeps people playing is a hypothesis, and all numbers are provisional
-- (docs/DECISIONS.md).
local ComebackRules = {}

-- On a player, during a round: 1 or 2, or nothing.
ComebackRules.Attribute = "Comeback"
ComebackRules.After = 2
ComebackRules.Most = 2
local HEALTH_STEP = 0.15
-- A lone commander gets more than each of a team, who all lost together.
local POINTS_ALONE, POINTS_EACH = 250, 120

function ComebackRules.Level(lostInARow: number): number
	return math.clamp(lostInARow - ComebackRules.After + 1, 0, ComebackRules.Most)
end

-- What the health of a player's kaiju is multiplied by.
function ComebackRules.KaijuHealth(level: number): number
	return 1 + HEALTH_STEP * level
end

function ComebackRules.Points(level: number, commanders: number): number
	return level * (if commanders <= 1 then POINTS_ALONE else POINTS_EACH)
end

return table.freeze(ComebackRules)
