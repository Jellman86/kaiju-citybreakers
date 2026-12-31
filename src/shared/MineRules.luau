--!strict

-- Mines that commanders lay in the streets of their city. They lie in plain sight, for both
-- sides: a striped disc with a red light on it. A kaiju that walks onto one stumbles and
-- loses a little health. One that jumps over it, throws something at it, shakes the ground
-- beside it or sends its young ahead does not. All numbers are provisional.
local MineRules = {}

MineRules.Archetype = "Mine"
MineRules.Tag = "Mine"
MineRules.RemoteName = "Mine"
MineRules.Attribute = table.freeze({
	OwnerUserId = "MineOwner",
	-- When it goes live, by the server's clock.
	ArmedAt = "MineArmedAt",
	-- It is beeping, and about to go off.
	Fuse = "MineFuse",
})

MineRules.Cost = 40
-- By one commander, in one city.
MineRules.MostEach = 6
-- The computer lays so many in each of its cities for a player who is the kaiju by themselves.
MineRules.ComputersEach = 4
-- As far from the kaiju as this, and as far from each other.
MineRules.KaijuClear = 60
MineRules.Spacing = 14
MineRules.ArmSeconds = 3

-- From the middle of a kaiju, for each size it stands (KaijuForm): under its feet, or as good
-- as. That is about 23 studs as it wakes.
MineRules.Reach = 14
-- Its feet may be this far above a mine or below it. Higher up, it is jumping over.
MineRules.Above = 7
MineRules.Below = 14
MineRules.FuseSeconds = 0.5
-- It is caught if it is still this near when the fuse is up, as a share of the reach.
MineRules.BlastShare = 1.4

-- Of the kaiju's full health.
MineRules.Share = 0.025
MineRules.StaggerSeconds = 1.3
MineRules.TripSeconds = 0.5
-- All the mines of a round together can cost it no more than this.
MineRules.RoundShare = 0.2
MineRules.Points = 60
-- After so many of one player's in a round, the rest do not pay for themselves.
MineRules.PaidEach = 6
MineRules.TiredPoints = 20

-- One sets off those beside it, but so many in so long is all there is. The rest wait.
MineRules.ChainRange = 30
MineRules.ChainSeconds = 0.18
MineRules.MostInARow = 3
MineRules.RowSeconds = 8

-- Anything of its pack that runs, this near.
MineRules.YoungReach = 9
-- Of how far its attacks throw people (ShoveRules).
MineRules.ShakeShare = 0.6
MineRules.ThrowSlack = 8
local SHAKES_HIGH = 80

-- From here on the player who is the kaiju sees the ring that sets one off. At a walk that is
-- a second and more before they are in it, time enough to jump or go round.
MineRules.WarnRange = 95

-- The computer's kaiju notices one mine in this many, and walks round it.
MineRules.SeenOneIn = 2
MineRules.SteerRange = 75
MineRules.SteerSlack = 8
-- It does not walk round the same one for ever: after this it takes what comes.
MineRules.SteerSeconds = 5
local MOST_TURN = math.rad(50)

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

function MineRules.ReachOf(scale: number): number
	return MineRules.Reach * scale
end

-- Whether a kaiju with its feet there stands on it, `share` times as near as it takes.
function MineRules.IsOn(mine: Vector3, feet: Vector3, scale: number, share: number?): boolean
	local above = feet.Y - mine.Y
	return above <= MineRules.Above
		and above >= -MineRules.Below
		and flat(feet - mine).Magnitude <= MineRules.ReachOf(scale) * (share or 1)
end

-- Whether something that comes down at `center`, or shakes the ground there, has that one too.
function MineRules.IsShaken(center: Vector3, radius: number, mine: Vector3): boolean
	return flat(mine - center).Magnitude <= radius and math.abs(mine.Y - center.Y) < SHAKES_HIGH
end

-- How plainly its ring shows to a kaiju that stands there: 1 on the edge of it, nil too far
-- away for it to matter.
function MineRules.Warning(mine: Vector3, kaiju: Vector3, scale: number): number?
	local distance = flat(kaiju - mine).Magnitude
	if distance > MineRules.WarnRange then
		return nil
	end
	local reach = MineRules.ReachOf(scale)
	return math.clamp((MineRules.WarnRange - distance) / (MineRules.WarnRange - reach), 0, 1)
end

-- When mines went off lately, so that a street full of them is not the end of it.
export type Row = { number }

function MineRules.MayGoOff(row: Row, now: number): boolean
	while row[1] and now - row[1] >= MineRules.RowSeconds do
		table.remove(row, 1)
	end
	return #row < MineRules.MostInARow
end

-- The share of its health one costs, when so much has gone to mines in this round already.
function MineRules.Harm(spent: number): number
	return math.clamp(MineRules.RoundShare - spent, 0, MineRules.Share)
end

-- Whether it still hurts. Once a round's mines have cost it all they may, it is used to them:
-- the rest only trip it, and pay nothing, so that nobody can hold it up for ever or live off
-- them. (What is left over may be next to nothing, and that is as good as none.)
function MineRules.Bites(harm: number): boolean
	return harm > MineRules.Share / 100
end

function MineRules.StaggerFor(harm: number): number
	return if MineRules.Bites(harm) then MineRules.StaggerSeconds else MineRules.TripSeconds
end

-- For one that did so much, to somebody who has been paid for so many.
function MineRules.PointsFor(paid: number, harm: number): number
	if not MineRules.Bites(harm) then
		return 0
	end
	return if paid < MineRules.PaidEach then MineRules.Points else MineRules.TiredPoints
end

-- Which way to walk instead of `way`, to pass beside the nearest of these. The second is
-- which one that was.
function MineRules.Steer(
	feet: Vector3,
	way: Vector3,
	mines: { Vector3 },
	scale: number
): (Vector3, number?)
	local ahead = flat(way)
	if ahead.Magnitude < 0.05 then
		return way, nil
	end
	ahead = ahead.Unit
	local room = MineRules.ReachOf(scale) + MineRules.SteerSlack
	local nearest: number? = nil
	local shortest = MineRules.SteerRange
	for index, mine in mines do
		local offset = flat(mine - feet)
		local along = offset:Dot(ahead)
		local aside = (offset - ahead * along).Magnitude
		if along > 0 and along < shortest and aside < room then
			nearest, shortest = index, along
		end
	end
	if not nearest then
		return way, nil
	end
	local offset = flat(mines[nearest] - feet)
	local right = Vector3.new(-ahead.Z, 0, ahead.X)
	local aside = offset:Dot(right)
	-- Past it on the side that is nearer already.
	local side = if aside > 0 then -1 else 1
	local need = room - math.abs(aside)
	local turn = math.min(MOST_TURN, math.atan2(need, math.max(1, shortest)))
	local turned = ahead * math.cos(turn) + right * (side * math.sin(turn))
	return turned * way.Magnitude, nearest
end

return table.freeze(MineRules)
