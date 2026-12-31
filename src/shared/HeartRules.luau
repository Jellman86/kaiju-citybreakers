--!strict

-- A core that is nearly broken can be torn open: the kaiju pulls the glowing heart out of
-- it, the city goes down there and then, and the heart is thrown like anything else it
-- picks up. All of the numbers are provisional.
local HeartRules = {}

-- How much of a core may be left for its heart to come out, and when its commander hears
-- that it is close.
HeartRules.Share = 0.2
HeartRules.CriticalShare = 0.3

-- Held for no longer than this, and then thrown by itself. The device of its player throws
-- a moment sooner, because only that knows where they are aiming.
HeartRules.HoldSeconds = 8
HeartRules.OwnSeconds = 7.6

-- The heart of the last city decides the round as it comes out, and ends it when it lands
-- (RoundService.HoldWin). Nothing can change that any more, so it is not to be waited for: it
-- is held for a shorter time, and however it goes the round is over after the last of these.
-- That it is one of those is on ReplicatedStorage for as long as it lasts.
HeartRules.LastAttribute = "LastHeart"
HeartRules.LastHoldSeconds = 3.5
HeartRules.LastOwnSeconds = 3.1
HeartRules.LastLimitSeconds = 8

-- One and a half times what the kaiju does by landing on something from high up, and to
-- guns and vehicles as much as a tank thrown at them.
HeartRules.Load = table.freeze({
	splash = 72,
	damage = 36,
	structures = 8,
	turretDamage = 260,
	vehicleDamage = 190,
	humanDamage = 60,
})
-- For hitting anything at all with it.
HeartRules.Energy = 30

-- The computer's kaiju does it to about one core in three, and holds it up for this long.
HeartRules.AiChance = 0.35
HeartRules.AiHoldSeconds = 1.6

function HeartRules.IsLoose(health: any, maxHealth: any): boolean
	return type(health) == "number"
		and type(maxHealth) == "number"
		and maxHealth > 0
		and health > 0
		and health <= maxHealth * HeartRules.Share
end

-- Once for each city: on the way down past the line, and not for one that is gone.
function HeartRules.IsCritical(share: number, before: number?): boolean
	return share > 0
		and share <= HeartRules.CriticalShare
		and before ~= nil
		and before > HeartRules.CriticalShare
end

return table.freeze(HeartRules)
