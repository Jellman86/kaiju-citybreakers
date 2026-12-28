--!strict

-- Against the computer, a commander has three minutes or more to build a city's defence
-- before the kaiju itself turns up, and nothing at all to shoot at. So a few of its young
-- come on ahead: enough to see what the guns are for, and too few to lose a city to. Plain
-- sums; RaidService does the rest. Every number is provisional (docs/DECISIONS.md).
local EarlyRaid = {}

-- On a commander: the server time at which the last one began in their city.
EarlyRaid.Attribute = "RaidAt"

-- Seconds into the round: from when, once there is a gun to meet them; when at the latest;
-- and how many.
export type Wave = { after: number, anyway: number, count: number }
EarlyRaid.Waves = table.freeze({
	table.freeze({ after = 65, anyway = 100, count = 5 }),
	table.freeze({ after = 150, anyway = 165, count = 7 }),
}) :: { Wave }
-- Before those, for a commander in their first round: the smallest there are, so that there
-- is something to shoot in the first minute. They wait until the commander sits in their tank,
-- but not for ever, and cannot finish anybody off (BroodContract.Greeter). No line across the
-- screen says so: the goal card does.
EarlyRaid.Greeting = table.freeze({ after = 20, anyway = 40, count = 3 }) :: Wave
-- Whoever joined the round too late for one does without it.
EarlyRaid.LateSeconds = 25
-- With the kaiju this near the edge of the city there is enough going on. The camps of The
-- Moon are 640 off, and it starts with those.
EarlyRaid.KaijuNear = 600
-- They come even when the kaiju has all the young of its own that it may have.
EarlyRaid.MaximumAlive = 20

-- How far off they come up: where the commander can see them at once, and not on top of
-- anybody.
local NEAREST, BEST, FURTHEST = 110, 170, 380
-- The greeting comes up nearer: it is slow, and time is what it is there to save.
local GREETING_NEAREST, GREETING_BEST = 60, 95
-- What a stud towards the kaiju is worth against one of those: they come from its side.
local TOWARDS = 0.25
-- And what it is worth that somebody looks straight at them, and not away from them.
local SEEN = 90
local APART = 13
local HORIZONTAL = Vector3.new(1, 0, 1)

type Street = { cityId: string, from: Vector3, to: Vector3 }

local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end

-- "Wait", "Now", or "Missed" when it is too late for it.
function EarlyRaid.When(wave: Wave, elapsed: number, guns: number): "Wait" | "Now" | "Missed"
	if elapsed > wave.anyway + EarlyRaid.LateSeconds then
		return "Missed"
	end
	return if elapsed >= wave.anyway or (guns > 0 and elapsed >= wave.after) then "Now" else "Wait"
end

function EarlyRaid.GreetsWhen(elapsed: number, hasTank: boolean): "Wait" | "Now" | "Missed"
	return EarlyRaid.When(EarlyRaid.Greeting, elapsed, if hasTank then 1 else 0)
end

-- Places in a row along one of the city's streets, near whoever has to deal with them.
-- Heights are the street's own. Those that come to greet somebody come up where that somebody
-- is `facing`, if there is a street there.
function EarlyRaid.Places(
	streets: { Street },
	cityId: string,
	near: Vector3,
	kaiju: Vector3,
	count: number,
	isGreeting: boolean?,
	facing: Vector3?
): { Vector3 }
	local nearest = if isGreeting then GREETING_NEAREST else NEAREST
	local wanted = if isGreeting then GREETING_BEST else BEST
	local best: Street? = nil
	local cheapest = math.huge
	for _, street in streets do
		if street.cityId ~= cityId then
			continue
		end
		local middle = street.from:Lerp(street.to, 0.5)
		local far = flatDistance(middle, near)
		if far < nearest or far > FURTHEST then
			continue
		end
		local cost = math.abs(far - wanted) + flatDistance(middle, kaiju) * TOWARDS
		if isGreeting and facing then
			cost += (1 - ((middle - near) * HORIZONTAL).Unit:Dot(facing)) * SEEN
		end
		if cost < cheapest then
			best, cheapest = street, cost
		end
	end
	local places = {} :: { Vector3 }
	if not best then
		return places
	end
	local along = best.to - best.from
	local room = along.Magnitude
	-- Closer together on a short street, and never round the corner.
	local step = math.min(APART, room * 0.8 / math.max(1, count - 1))
	for index = 1, count do
		local offset = (index - (count + 1) / 2) * step
		table.insert(places, best.from + along * (0.5 + offset / math.max(1, room)))
	end
	return places
end

return table.freeze(EarlyRaid)
