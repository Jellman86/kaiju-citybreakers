--!strict

-- When to show what the server has said about something that moves. News of it comes in uneven
-- lots, a few to a frame and then none, so it is shown a moment late: just late enough that the
-- next news is always there in time. How late that is changes with the connection, but only
-- slowly. It used to change at once, and whatever flew fast enough jumped back and then forward
-- again (docs/DECISIONS.md).
--
-- Plain numbers in seconds. `stamp` is when the server put it there, by any clock that runs
-- evenly, or when it was heard if nobody said. All numbers are provisional.
local Playback = {}

export type Clock = {
	-- The least time that news has taken to get here lately.
	quickest: number,
	-- How long there was no news for, at the worst, lately.
	silence: number,
	-- How far behind it is shown.
	lag: number,
	stamp: number,
}

Playback.Least = 0.07
Playback.Most = 0.4
-- With no news at all, what flies is taken to go on as it was for this long.
Playback.Ahead = 0.2
local SPARE = 0.012
-- How fast it gets later when news is late, as a share of the time that goes by, and how fast it
-- catches up again. Something in flight loses or gains so much of its speed, and nobody sees it.
local FALL_BACK, CATCH_UP = 0.22, 0.06
-- How soon a bad moment is forgotten.
local FORGET = 0.025
-- Further out than this something else is going on, such as a device that has been asleep.
local LOST = 1
-- Shorter than this and it may have been news that was held up on the way.
local LONG_REST = 3

function Playback.New(stamp: number, now: number): Clock
	local quickest = now - stamp
	return {
		quickest = quickest,
		silence = Playback.Least,
		lag = quickest + Playback.Least,
		stamp = stamp,
	}
end

function Playback.Hear(clock: Clock, stamp: number, now: number)
	clock.quickest = math.min(clock.quickest, now - stamp)
	-- Until now there was nothing newer than the one before.
	clock.silence = math.max(clock.silence, now - clock.stamp - clock.quickest)
	clock.stamp = stamp
end

-- It stood still until `stamp`, so there was no news to be late. All that time it was taken to be
-- a little later than before, minute after minute, and now nobody sees that being made up.
function Playback.Rest(clock: Clock, stamp: number, now: number)
	clock.quickest = math.min(clock.quickest, now - stamp)
	if stamp - clock.stamp > LONG_REST then
		clock.lag = math.min(clock.lag, clock.quickest + Playback.Least)
	end
	clock.stamp = stamp
end

-- The stamp to show now, `dt` after the last one. It never goes back.
function Playback.At(clock: Clock, now: number, dt: number): number
	local wanted = clock.quickest + math.clamp(clock.silence + SPARE, Playback.Least, Playback.Most)
	local off = wanted - clock.lag
	clock.lag += if math.abs(off) > LOST
		then off
		else math.clamp(off, -CATCH_UP * dt, FALL_BACK * dt)
	clock.silence -= FORGET * dt
	-- Two clocks never quite agree.
	clock.quickest += FORGET * 0.1 * dt
	return now - clock.lag
end

return table.freeze(Playback)
