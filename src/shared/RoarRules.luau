--!strict

-- A kaiju's own roar: it hurts nothing and it is felt by everything near. Units that see it
-- flinch, its young run faster, cars hop, and the whole city knows where it is. One that comes
-- just after something big went down is a victory roar. The server decides all of it
-- (RoarService); that showing off is worth a button is a hypothesis, and every number here is
-- provisional (docs/DECISIONS.md).
local RoarRules = {}

-- What a client asks for, and what every other is told. "roar" by itself is the warning the
-- computer's kaiju gives when it has made up its mind, which does nothing.
RoarRules.Ability = "bellow"
RoarRules.Victory = "Victory"
RoarRules.CooldownSeconds = 12

-- In studs from its feet. Units have to see it as well.
RoarRules.Reach = 170
RoarRules.FlinchSeconds = 1.5
-- How far off a unit that backs away tries to get. It never has the time.
RoarRules.BackOff = 60

-- This soon after a building, a commander or a core went down.
RoarRules.VictorySeconds = 4
RoarRules.VictoryHits = 1

-- Its young: this near, for this long, this many times as fast.
RoarRules.PackReach = 200
RoarRules.PackSeconds = 4
RoarRules.PackPace = 1.35

-- What it looks like. The ring of dust and the hopping cars go as far as it is felt.
RoarRules.BirdReach = 260
RoarRules.ShakeReach = 460
RoarRules.HopSeconds = 0.55
RoarRules.HopHeight = 5
RoarRules.MostHops = 36
RoarRules.MostWindows = 6

-- On ServerStorage, in Studio only: true makes the kaiju of this round roar, whoever plays
-- it, and "Victory" as if it had just beaten something.
RoarRules.TryAttribute = "TryRoar"

function RoarRules.IsVictory(beatenAt: number, now: number): boolean
	return now >= beatenAt and now - beatenAt <= RoarRules.VictorySeconds
end

function RoarRules.IsInReach(from: Vector3, at: Vector3, reach: number): boolean
	return ((at - from) * Vector3.new(1, 0, 1)).Magnitude <= reach
end

-- Straight away from it along the ground.
function RoarRules.BackTo(from: Vector3, at: Vector3): Vector3
	local away = (at - from) * Vector3.new(1, 0, 1)
	return at + (if away.Magnitude > 0.5 then away.Unit else Vector3.zAxis) * RoarRules.BackOff
end

-- How high a car is over the street, `at` seconds after the roar got to it, with 1 for one
-- right beside the kaiju. Nil when it is down again.
function RoarRules.HopAt(at: number, strength: number): number?
	local share = at / RoarRules.HopSeconds
	if share >= 1 then
		return nil
	end
	return RoarRules.HopHeight * strength * 4 * math.max(0, share) * (1 - math.max(0, share))
end

-- When the computer's kaiju roars. Each reason keeps for a moment, until it has its breath
-- back from whatever it was doing, and it is forgotten if that takes too long.
export type Reason = "City" | "Back" | "Won"
export type Temper = {
	reason: Reason?,
	forgottenAt: number,
	restedAt: number,
	-- The cities it has looked at before.
	seen: { [string]: boolean },
}
RoarRules.AiRestSeconds = 40
-- From the edge of a city's houses.
RoarRules.AiSeesCity = 260
local KEEPS: { [Reason]: number } = { City = 10, Back = 8, Won = RoarRules.VictorySeconds }

function RoarRules.NewTemper(): Temper
	return { reason = nil, forgottenAt = 0, restedAt = 0, seen = {} }
end

function RoarRules.Want(temper: Temper, reason: Reason, now: number)
	if now + KEEPS[reason] >= temper.restedAt then
		temper.reason = reason
		temper.forgottenAt = now + KEEPS[reason]
	end
end

-- `distance` is how far it is from the middle of a city that is still standing. Only the first
-- look at each is worth a roar.
function RoarRules.Look(
	temper: Temper,
	cityId: string,
	distance: number,
	radius: number,
	now: number
)
	if not temper.seen[cityId] and distance <= radius + RoarRules.AiSeesCity then
		temper.seen[cityId] = true
		RoarRules.Want(temper, "City", now)
	end
end

-- Says whether it roars now, and remembers that it did.
function RoarRules.LetOut(temper: Temper, isFree: boolean, now: number): boolean
	if not temper.reason then
		return false
	elseif now > temper.forgottenAt then
		temper.reason = nil
		return false
	elseif not isFree or now < temper.restedAt then
		return false
	end
	temper.reason = nil
	temper.restedAt = now + RoarRules.AiRestSeconds
	return true
end

return table.freeze(RoarRules)
