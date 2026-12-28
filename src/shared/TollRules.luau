--!strict

-- What one big hit took off the kaiju, said out loud to both sides: "-5%" over its head. Only
-- for what somebody planned: an airstrike, a bomb on its back, a mine, a ram. A row of bombs
-- counts as one hit. The server writes it on the body, and TollController shows it.
local TollRules = {}

TollRules.PercentAttribute = "TollPercent"
-- Goes up with every one, so that the same number twice is still news.
TollRules.CountAttribute = "TollCount"
-- Whatever lands within this long of the first is one hit.
TollRules.GatherSeconds = 0.35
-- And this soon after the last one it is more of the same: three torpedoes count up,
-- "-2%", "-3%", "-5%", in place of a small number three times.
TollRules.SameSeconds = 4

local COUNTS = table.freeze({ Strike = true, Bomb = true, Mine = true, Ram = true })

function TollRules.IsWorthSaying(kind: string): boolean
	return (COUNTS :: any)[kind] == true
end

-- In whole percent. 0 is nothing to talk about.
function TollRules.Percent(lost: number, most: number): number
	if most <= 0 or lost <= 0 then
		return 0
	end
	return math.round(lost / most * 100)
end

return table.freeze(TollRules)
