--!strict

-- How a kaiju gets its strength back. Out in the country, away from every city, it does so
-- fast: fighting to the last breath in one street is never better than backing off and
-- coming back. Whoever goes after it slows that down with every hit. Plain values in and out;
-- the server does the healing (KaijuRestService) and says on the body how it is going. All
-- numbers are provisional.
local KaijuRest = {}

-- On the kaiju: "Fast" or "Slow" while it heals, nothing while it does not.
KaijuRest.Attribute = "Resting"
-- This far outside the last houses of a city its guns are mostly out of reach. Studs.
KaijuRest.Margin = 110
-- Not hurt for this long counts as left alone.
KaijuRest.CalmSeconds = 3
KaijuRest.CityCalmSeconds = 6
-- Nobody is sent after one that has more of its health than this.
KaijuRest.WorthChasing = 0.8

-- Shares of its whole health, each second: a full recovery takes half a minute.
local COUNTRY, HUNTED, CITY = 0.035, 0.009, 0.006
-- A computer's walk from one city to the next would otherwise heal it every time.
local COMPUTER_SHARE = 0.45

export type Pace = "Fast" | "Slow"

function KaijuRest.Rate(
	isAway: boolean,
	secondsSinceHurt: number,
	isComputer: boolean
): (number, Pace?)
	local rate = if isAway
		then (if secondsSinceHurt >= KaijuRest.CalmSeconds then COUNTRY else HUNTED)
		elseif secondsSinceHurt >= KaijuRest.CityCalmSeconds then CITY
		else 0
	if rate <= 0 then
		return 0, nil
	end
	return rate * (if isComputer then COMPUTER_SHARE else 1),
		if rate == COUNTRY then "Fast" else "Slow"
end

-- Is it getting its strength back at its best pace, with enough of it gone to be worth going
-- after? Somebody who is after it already stays so while their hits slow it down.
function KaijuRest.IsWorthChasing(
	pace: any,
	health: number,
	most: number,
	isChasing: boolean
): boolean
	return (pace == "Fast" or (isChasing and pace == "Slow"))
		and health > 0
		and health <= most * KaijuRest.WorthChasing
end

return table.freeze(KaijuRest)
