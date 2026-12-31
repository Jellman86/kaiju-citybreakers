--!strict

-- A kaiju's jump: a short crouch, a heavy leap about as high as a row of shops, and a
-- landing the street feels. Its own device moves its body, as with walking, and the
-- landing hurts nothing. All numbers are provisional.
local LeapRules = {}

LeapRules.Height = 38
-- What that height is for. Where less pulls at it, it goes higher.
LeapRules.Gravity = 196.2
LeapRules.CrouchSeconds = 0.1
-- On its feet again for this long before the next one.
LeapRules.RestSeconds = 0.35
-- It is going up by the end of this time, or it never will: it is jammed.
LeapRules.LiftSeconds = 0.3
-- A body this size stands on something, as Roblox sees it, until its feet are thirty studs
-- up. So whether it is down again goes by its height and its speed as well: this near to
-- where it began, and no longer going up.
LeapRules.DownWithin = 3
LeapRules.RisingSpeed = 8
-- With ground under it for this long, it is down, whatever else is true.
LeapRules.MostSeconds = 1.6
-- Coming down slower than this is a step off a kerb.
LeapRules.LandingSpeed = 55

-- On a kaiju that has been blown off its feet: how fast, and which way.
LeapRules.ThrownAttribute = "Thrown"
-- And how long it then takes to get its breath back.
LeapRules.DazedSeconds = 1.2

export type Ask = {
	grounded: boolean,
	-- Since it last came down.
	rested: number,
	-- Rooted to the spot by a blow, a beam or a charge.
	busy: boolean,
}

function LeapRules.CanLeap(ask: Ask): boolean
	return ask.grounded and not ask.busy and ask.rested >= LeapRules.RestSeconds
end

export type Flight = {
	-- What Roblox says of its feet, and whether its legs are at work again.
	grounded: boolean,
	walking: boolean,
	elapsed: number,
	-- Above where it began, and how fast it is going up.
	rise: number,
	climb: number,
}

-- Whether one that has not cleared the ground yet is back on it, or never left.
function LeapRules.IsDown(flight: Flight): boolean
	if not flight.grounded or flight.elapsed < LeapRules.LiftSeconds then
		return false
	elseif flight.elapsed >= LeapRules.MostSeconds then
		return true
	end
	return flight.climb < LeapRules.RisingSpeed
		and (flight.walking or flight.rise <= LeapRules.DownWithin)
end

-- About twice as high on the moon, where three times would never come down.
function LeapRules.HeightIn(gravity: number): number
	return LeapRules.Height * (LeapRules.Gravity / gravity) ^ 0.68
end

-- How fast it has to leave the ground.
-- `times` is for a kaiju that has learnt to jump higher.
function LeapRules.Speed(gravity: number, times: number?): number
	return math.sqrt(2 * gravity * LeapRules.HeightIn(gravity) * (times or 1))
end

-- From leaving flat ground to coming back to it.
function LeapRules.Airtime(gravity: number): number
	return 2 * LeapRules.Speed(gravity) / gravity
end

-- From being thrown to coming back to flat ground.
function LeapRules.ThrownFor(velocity: Vector3, gravity: number): number
	return 2 * math.max(0, velocity.Y) / gravity
end

function LeapRules.IsLanding(fallSpeed: number, grounded: boolean): boolean
	return grounded and fallSpeed >= LeapRules.LandingSpeed
end

return table.freeze(LeapRules)
