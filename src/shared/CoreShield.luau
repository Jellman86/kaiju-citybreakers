--!strict

-- Every core in play starts the round behind a shield, so whoever defends it has
-- time to get ready however fast the kaiju runs. It comes down when PREPARE turns
-- into FIGHT. And the fewer cores there are, the more each one can take, so that a
-- game of two is not over the moment the kaiju arrives.
-- Provisional: no person has played with either.
local CoreShield = {}

-- Written on the core's model: the server time at which its shield comes down.
CoreShield.UntilAttribute = "ShieldUntil"
-- And how many blows it has turned away, so that every screen can show each one.
CoreShield.HitsAttribute = "ShieldHits"

-- How much of a blow a core feels, by how many cores there are to defend.
local SHARE = table.freeze({ 0.4, 0.6, 0.8, 1 })
-- Repairs are never cut to less than this share.
local LEAST_MEND = 0.5

-- The computer's cities are balanced against their guns, and there are always three.
function CoreShield.DamageShare(commanders: number, cores: number): number
	if commanders < 1 or cores < 1 then
		return 1
	end
	return SHARE[math.min(cores, #SHARE)]
end

-- What a repair, or a city's own shield, gives back. Where a core feels only part of
-- each blow, all of that would undo far more blows than it does in a full game.
function CoreShield.Mend(maxHealth: number, fraction: number, damageShare: number): number
	return math.max(1, math.ceil(maxHealth * fraction * math.max(LEAST_MEND, damageShare)))
end

function CoreShield.SecondsLeft(shieldUntil: any, now: number): number
	return if type(shieldUntil) == "number" then math.max(0, shieldUntil - now) else 0
end

function CoreShield.IsUp(shieldUntil: any, now: number): boolean
	return CoreShield.SecondsLeft(shieldUntil, now) > 0
end

-- As a clock, never showing 0:00 while the shield is still there.
function CoreShield.Clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", whole // 60, whole % 60)
end

return table.freeze(CoreShield)
