--!strict

-- Every core in play is behind a shield, and its city's power station holds that up.
-- Break the station and the shield is gone for the rest of the round. No clock comes
-- into it: the station can be hit from the first second, and the two guns beside it are
-- what buys the city time. And the fewer cores there are, the more each one can take, so
-- that a game of two is not over the moment it arrives.
-- A kaiju that has not evolved yet is too weak for a city: nothing it does there gets
-- through to anything. The towns are where it grows up.
-- Provisional: no person has played with any of it.
local CoreShield = {}

-- Written on a core's model while the power station that holds up its shield stands.
CoreShield.PoweredAttribute = "ShieldPowered"
-- And how many blows it has turned away, so that every screen can show each one.
CoreShield.HitsAttribute = "ShieldHits"

-- How much of a blow a core feels, by how many cores there are to defend.
local SHARE = table.freeze({ 0.3, 0.5, 0.66, 0.72 })
-- Only fists are cut that far. Anything it has to wait for, aim or throw does more, so that
-- there is a better way to beat a core than to stand there and hit it.
local OTHER_GAIN = 1.75
-- Repairs are never cut to less than this share. It goes down with the smallest one above, or
-- a repair would undo more blows in a game of two than in any other.
local LEAST_MEND = 0.375

-- The computer's cities are balanced against their guns, and there are always three.
function CoreShield.DamageShare(commanders: number, cores: number): number
	if commanders < 1 or cores < 1 then
		return 1
	end
	return SHARE[math.min(cores, #SHARE)]
end

-- And how much of a charge, a special, a landing or a thrown car.
function CoreShield.OtherShare(damageShare: number): number
	return math.min(1, damageShare * OTHER_GAIN)
end

-- What a repair, or a city's own shield, gives back. Where a core feels only part of
-- each blow, all of that would undo far more blows than it does in a full game.
function CoreShield.Mend(maxHealth: number, fraction: number, damageShare: number): number
	return math.max(1, math.ceil(maxHealth * fraction * math.max(LEAST_MEND, damageShare)))
end

-- Whether nothing gets through to this building.
function CoreShield.Holds(powered: any): boolean
	return powered == true
end

export type Struck = {
	health: number,
	maxHealth: number,
	power: { health: number, maxHealth: number, locked: boolean? }?,
}

-- Whether a kaiju that has evolved this many times is still too weak for a city.
function CoreShield.IsYoung(evolutions: any): boolean
	return type(evolutions) ~= "number" or evolutions < 1
end

-- Whether the kaiju can hurt these cities, or already has, which is what turns PREPARE
-- into FIGHT.
function CoreShield.IsUnderAttack(cores: { Struck }): boolean
	for _, core in cores do
		local power = core.power
		if
			core.health < core.maxHealth
			or (power and (not power.locked or power.health < power.maxHealth))
		then
			return true
		end
	end
	return false
end

return table.freeze(CoreShield)
