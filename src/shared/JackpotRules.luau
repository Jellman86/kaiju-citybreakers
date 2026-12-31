--!strict

-- While a broken weak spot has the kaiju on the ground, a shot somebody aims is worth as
-- much anywhere on its body as on a yellow spot. Everybody gets to join in, so there is a
-- purse of extra damage: it holds enough for one good fall, and fills up again slowly.
-- Without it four commanders with big guns would live from one fall to the next.
-- All provisional until people have played with it.
local JackpotRules = {}

JackpotRules.Times = 2.5
-- Of the kaiju's full health: the most extra harm one fall can do.
JackpotRules.PurseShare = 0.04
-- How long the purse takes to fill up from nothing.
JackpotRules.RefillSeconds = 40

export type Purse = {
	-- How full it is, from 0 to 1, and when that was so.
	full: number,
	at: number,
}

function JackpotRules.New(now: number): Purse
	return { full = 1, at = now }
end

-- What a shot does to a kaiju that is down. The second is what that is more than usual.
function JackpotRules.Strike(
	purse: Purse,
	now: number,
	maxHealth: number,
	damage: number
): (number, number)
	purse.full = math.clamp(purse.full + (now - purse.at) / JackpotRules.RefillSeconds, 0, 1)
	purse.at = now
	local whole = maxHealth * JackpotRules.PurseShare
	if whole <= 0 or damage <= 0 then
		return damage, 0
	end
	local extra = math.min(damage * (JackpotRules.Times - 1), purse.full * whole)
	purse.full -= extra / whole
	return damage + extra, extra
end

return table.freeze(JackpotRules)
