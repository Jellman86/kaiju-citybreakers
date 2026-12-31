--!strict

-- What a kaiju's sights take hold of by themselves, how many at once, and how far a rock
-- bends to follow what it was thrown at. The client looks for them, because only it knows
-- where the camera is; the server is told which, and looks again before it believes it.
-- Pure arithmetic with no game services, so tests/lune can run it. Every number here is
-- provisional: nobody has played with any of it.
local LockRules = {}

-- On a vehicle: the server time until which a kaiju has its sights on it.
LockRules.WarnAttribute = "KaijuLockedUntil"

-- Rocks go one after another, so there can be several; the beam and the hand have one.
export type Weapon = "Rocks" | "Stars" | "Beam" | "Throw"
export type Reach = {
	most: number,
	-- How far off the sights something may be, on the screen. Whatever flies is hard to
	-- hit and has nothing behind it that anybody would rather have hit.
	air: number,
	ground: number,
	-- How far what was thrown may bend after it.
	bend: number,
}

LockRules.Weapons = table.freeze({
	Rocks = table.freeze({ most = 4, air = math.rad(22), ground = math.rad(5), bend = 60 }),
	Stars = table.freeze({ most = 6, air = math.rad(26), ground = math.rad(6), bend = 170 }),
	Beam = table.freeze({ most = 1, air = math.rad(13), ground = math.rad(3), bend = 0 }),
	Throw = table.freeze({ most = 1, air = math.rad(18), ground = math.rad(5), bend = 60 }),
}) :: { [string]: Reach }

-- It takes this many to bring a gunship down (FlierHitShare), so nobody gets more while
-- there is another without.
LockRules.RocksEach = 2
-- Something held may drift this much further off before it is let go of, or it would
-- flicker at the edge; and it is let go of when it has been out of sight this long.
LockRules.Grip = 1.35
-- An aircraft crosses the whole screen in a second or two, so it is held on to for longer.
LockRules.AirGrip = 1.8
LockRules.LostSeconds = 0.6

-- What is thrown ends up at most `bend` studs from where it was thrown to. Flying on in a
-- straight line does not get anybody out of a rock's way; turning hard, from a long way
-- off, does. Hardly anything gets away from a star.

-- How fast the beam goes after what it is locked on to, in degrees a second. Less than it
-- can be swung by hand (BeamSwingDegreesPerSecond): a gunship crossing in front of it at
-- full speed, a hundred and fifty studs off or nearer, gets away; one that hovers does not.
LockRules.BeamChaseDegrees = 30
-- Nobody sits in a city's own aircraft, so there it is as easy as it can be: the beam keeps
-- up with one that goes by close, and one good hit brings it down (JetFrailty times what a
-- gunship would lose of its health).
LockRules.BeamChaseJetDegrees = 95
LockRules.JetFrailty = 2
-- One with a commander in it is a fight: whoever turns hard gets out of the beam, and whoever
-- flies on past does not.
LockRules.BeamChasePilotDegrees = 62

-- The server allows for whatever happened while the message was on its way.
LockRules.RangeSlack = 1.15
-- And the arms only throw forwards.
LockRules.Ahead = math.rad(75)

export type Sighted = {
	-- Radians off the sights, and studs away.
	angle: number,
	distance: number,
	range: number,
	flies: boolean,
	-- Somebody is in it.
	crewed: boolean,
	-- It is held already.
	held: boolean,
}

-- How good it is to take hold of; lower is better, nil is not at all. Everything that
-- flies comes before anything that does not.
function LockRules.Score(weapon: Weapon, seen: Sighted): number?
	local reach = LockRules.Weapons[weapon]
	local cone = (if seen.flies then reach.air else reach.ground)
		* (if not seen.held then 1 elseif seen.flies then LockRules.AirGrip else LockRules.Grip)
	if seen.angle ~= seen.angle or seen.angle > cone or seen.distance > seen.range then
		return nil
	end
	return seen.angle / cone
		+ seen.distance / seen.range * 0.4
		- (if seen.crewed then 0.15 else 0)
		- (if seen.held then 0.3 else 0)
		+ (if seen.flies then 0 else 2)
end

-- Which of them the next rock is for: whichever has had the fewest, the first of those,
-- and none once they have all had their share. Then the rest go where the sights are.
function LockRules.Next<T>(locks: { T }, thrown: { [T]: number }): T?
	local best, fewest = nil :: T?, LockRules.RocksEach
	for _, lock in locks do
		local count = thrown[lock] or 0
		if count < fewest then
			best, fewest = lock, count
		end
	end
	return best
end

-- Whether this is somewhere the arms can throw, from where they are and where the sights
-- are. Up and down does not matter.
function LockRules.IsAhead(hands: Vector3, aim: Vector3, target: Vector3): boolean
	local toAim = Vector3.new(aim.X - hands.X, 0, aim.Z - hands.Z)
	local toTarget = Vector3.new(target.X - hands.X, 0, target.Z - hands.Z)
	if toAim.Magnitude < 1 or toTarget.Magnitude < 40 then
		return true
	end
	return toAim.Unit:Dot(toTarget.Unit) >= math.cos(LockRules.Ahead)
end

-- How far a rock has bent off the curve it was thrown along. It was thrown at where its
-- target would be at the end if it kept going the way it went (`lead`), `left` seconds
-- from now; `share` is how much of the flight is over. At the end of it this is where it
-- comes down, against where it was thrown to.
function LockRules.Follow(
	landing: Vector3,
	lead: Vector3,
	target: Vector3,
	left: number,
	share: number,
	most: number
): Vector3
	local off = target - (landing - lead * math.max(0, left))
	if off.Magnitude > most then
		off = off.Unit * most
	end
	local along = math.clamp(share, 0, 1)
	return off * along * along
end

return table.freeze(LockRules)
