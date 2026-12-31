--!strict

-- The wild places: which one is awake, how each side takes it, and what they get.
--
-- They are there so that the straight road to a city's core is not always the best
-- one. A kaiju that goes home for a moment comes back stronger; commanders who get
-- there first are paid well for a long, open walk. Every number is provisional, and
-- the idea itself is a hypothesis (docs/DECISIONS.md says how it is to be measured).
local WildRules = {}

-- One folder in ReplicatedStorage says it all, so a client needs no remote for it.
WildRules.FolderName = "WildPlaces"
WildRules.Attribute = table.freeze({
	-- The id of the place that is awake, or "".
	Awake = "AwakePlace",
	-- Server times.
	Since = "AwakeSince",
	Until = "AwakeUntil",
	-- How far each side is with it, 0 to 1.
	Kaiju = "KaijuShare",
	Commanders = "CommanderShare",
	-- Commanders are in the ring, but the kaiju is too close for them to get on.
	Contested = "Contested",
	-- What became of the last one. `LastCount` goes up every time, so that the same
	-- answer twice running is still news.
	LastPlace = "LastPlace",
	LastSide = "LastSide",
	LastCount = "LastCount",
})

export type Side = "Kaiju" | "Commander" | "Nobody"

-- The first wakes while the kaiju is still on its way to a city.
WildRules.FirstAfterSeconds = 35
-- A treasure is far off as well, and one of those errands at a time is enough. So nothing
-- wakes while one that nobody has taken is still there, but from here on it does anyway: a
-- round is never without either of them.
WildRules.AnywayAfterSeconds = 120
WildRules.AwakeSeconds = 95
WildRules.RestSeconds = 35
-- Nothing wakes this close to the end; nobody could make use of it.
WildRules.LastCallSeconds = 60

WildRules.KaijuRadius = 60
WildRules.KaijuSeconds = 5
WildRules.CommanderRadius = 46
WildRules.CommanderSeconds = 11
-- How far above the ground still counts as being there. No holding it from the air.
WildRules.CommanderCeiling = 26
-- A kaiju this near stops commanders getting anywhere with it.
WildRules.ContestRadius = 110
-- Left alone, what was done comes undone at this share of the speed.
WildRules.Fade = 0.5

-- What a kaiju gets.
WildRules.HealShare = 0.18
WildRules.Energy = 60
-- Its young come with it for nothing, however many are already about, up to this.
WildRules.GiftMaximumAlive = 18

-- What commanders get: it is a long way on foot or in a buggy, with a kaiju that wants
-- to be in the same place. A cannon with both upgrades costs 490.
WildRules.HolderPoints = 500
WildRules.TeamPoints = 200

-- `elapsed` and `left` are the round's.
function WildRules.MayWake(elapsed: number, left: number, hasTreasure: boolean): boolean
	return left >= WildRules.LastCallSeconds
		and (not hasTreasure or elapsed >= WildRules.AnywayAfterSeconds)
end

function WildRules.AdvanceKaiju(share: number, isInside: boolean, dt: number): number
	local rate = if isInside then 1 else -WildRules.Fade
	return math.clamp(share + rate * dt / WildRules.KaijuSeconds, 0, 1)
end

-- Two are half as quick again as one, and three twice as quick. More do not help.
function WildRules.AdvanceCommanders(
	share: number,
	hands: number,
	contested: boolean,
	dt: number
): number
	if hands > 0 and contested then
		return share
	end
	local rate = if hands > 0 then 1 + 0.5 * (math.min(hands, 3) - 1) else -WildRules.Fade
	return math.clamp(share + rate * dt / WildRules.CommanderSeconds, 0, 1)
end

-- Which place wakes next: neither the last one nor, if there is another, the one that
-- the kaiju is nearest to, so that it is a race and not a present. `roll` picks from 1
-- to its argument.
function WildRules.Next(
	ids: { string },
	last: string?,
	nearest: string?,
	roll: (count: number) -> number
): string?
	local open = {} :: { string }
	for _, id in ids do
		if id ~= last or #ids == 1 then
			table.insert(open, id)
		end
	end
	local near = if nearest then table.find(open, nearest) else nil
	if near and #open > 1 then
		table.remove(open, near)
	end
	return if #open > 0 then open[roll(#open)] else nil
end

function WildRules.IsInRing(center: Vector3, position: Vector3, radius: number): boolean
	local dx, dz = position.X - center.X, position.Z - center.Z
	return dx * dx + dz * dz <= radius * radius
end

export type Errand = {
	-- Along the ground: to the place, from there to where it was going, and straight.
	toPlace: number,
	onwards: number,
	direct: number,
	speed: number,
	secondsAwake: number,
	secondsLeft: number,
	healthShare: number,
	-- Whether it has already set off for it.
	underWay: boolean,
}

-- Whether the computer's kaiju goes round by a wild place. It has to get there in time
-- and it will not go far out of its way, though further when it is hurt.
function WildRules.IsWorthIt(errand: Errand): boolean
	local seconds = errand.toPlace / math.max(errand.speed, 1) + WildRules.KaijuSeconds
	if seconds + 3 > errand.secondsAwake or seconds + 120 > errand.secondsLeft then
		return false
	end
	local detour = errand.toPlace + errand.onwards - errand.direct
	local patience = 900 + 900 * (1 - math.clamp(errand.healthShare, 0, 1))
	return detour < patience * (if errand.underWay then 1.35 else 1)
end

return table.freeze(WildRules)
