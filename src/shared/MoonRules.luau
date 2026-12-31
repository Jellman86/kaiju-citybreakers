--!strict

-- What is different on the moon: how weakly it pulls, the leap that comes down like a
-- meteor, the kick under a rover and the cable that holds a kaiju down. All numbers are
-- provisional, and whether any of it is fun is for players to say (docs/MOON.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local FLAT = Vector3.new(1, 0, 1)

local MoonRules = {}

MoonRules.EarthGravity = 196.2
-- A third. The real moon has a sixth, which leaves everybody hanging in the air.
MoonRules.Gravity = 65
MoonRules.Share = MoonRules.Gravity / MoonRules.EarthGravity

-- In ReplicatedStorage, one for each city whose power station still keeps its floor heavy.
MoonRules.HeavyPrefix = "Heavy_"
MoonRules.ForceName = "DomeGravity"
-- In ReplicatedStorage, while it pulls that weakly on another map too (RoundTwist).
MoonRules.LightAttribute = "LightGravity"

-- The leap. It says where it is going, so there is time to run or to shoot it on the way.
MoonRules.LeapWindup = 0.45
MoonRules.LeapCooldown = 9
MoonRules.LeapNearest = 50
MoonRules.LeapFurthest = 780
MoonRules.LeapAttribute = "MeteorLeap"
-- Whatever flies this near its middle on the way is swatted, once a leap, for this much of
-- a whole one: a gunship that hangs in its path does not survive two.
MoonRules.SwatReach = 46
MoonRules.SwatShare = 0.6
-- What it does to buildings flattens any ordinary one. It must stay well under a power station's
-- 90 and a core's 170: at 190 one landing broke the first and two broke the second.
MoonRules.Landing = table.freeze({
	splash = 54,
	damage = 30,
	structures = 5,
	turretDamage = 130,
	vehicleDamage = 80,
	humanDamage = 45,
})

-- The rover's thrusters throw it this fast, straight up.
MoonRules.RoverKick = 50
MoonRules.RoverRest = 2.2

-- The cable. Any gunship on the moon has one instead of a gun that slows.
MoonRules.CableAttribute = "CableUntil"
MoonRules.TetheredAttribute = "TetheredUntil"
MoonRules.CableSeconds = 5
-- Before the same kaiju can be caught again.
MoonRules.CableRest = 7
MoonRules.CableReach = 260
-- How fast it is dragged out of the air.
MoonRules.CableDrag = 95

-- The same legs push off just as hard, whatever pulls at them.
function MoonRules.JumpHeight(onEarth: number, gravity: number): number
	return onEarth * MoonRules.EarthGravity / gravity
end

function MoonRules.IsHeavy(cityId: string): boolean
	return ReplicatedStorage:GetAttribute(MoonRules.HeavyPrefix .. cityId) == true
end

-- The city whose dome this is under, if it is under one.
function MoonRules.DomeAt(position: Vector3): string?
	if not WorldPlan.IsMoon(position.X) then
		return nil
	end
	for _, city in WorldPlan.CitiesOf(WorldPlan.Moon.id) do
		local offset = position - city.center
		if
			offset.X * offset.X + offset.Z * offset.Z < WorldPlan.DomeRadius ^ 2
			and offset.Y < WorldPlan.DomeHeight
		then
			return city.cityId
		end
	end
	return nil
end

-- For what falls out of the sky: a place under a dome, or nearer to one than `clear`, moved
-- straight out until it is that far from the glass. Also where some of it is broken, as the
-- rest of it still stands.
function MoonRules.BesideDome(position: Vector3, clear: number): Vector3
	if not WorldPlan.IsMoon(position.X) then
		return position
	end
	local least = WorldPlan.DomeRadius + clear
	for _, city in WorldPlan.CitiesOf(WorldPlan.Moon.id) do
		local offset = (position - city.center) * FLAT
		if offset.Magnitude < least then
			local out = if offset.Magnitude < 1 then Vector3.new(1, 0, 0) else offset.Unit
			return position - offset + out * least
		end
	end
	return position
end

-- How hard the ground pulls here, where 1 is Earth.
function MoonRules.PullAt(position: Vector3): number
	if not WorldPlan.IsMoon(position.X) then
		return if ReplicatedStorage:GetAttribute(MoonRules.LightAttribute) == true
			then MoonRules.Share
			else 1
	end
	local cityId = MoonRules.DomeAt(position)
	return if cityId and MoonRules.IsHeavy(cityId) then 1 else MoonRules.Share
end

-- The same as a number to reckon with, for whatever a player's own device moves: that is
-- where the machines under a city pull (MoonController). A body that the server moves only
-- ever feels `workspace.Gravity`.
function MoonRules.GravityAt(position: Vector3): number
	return if WorldPlan.IsMoon(position.X)
		then MoonRules.PullAt(position) * MoonRules.EarthGravity
		else workspace.Gravity
end

-- How fast its thrusters throw a rover up from here, or nil where it is only a buggy.
function MoonRules.KickAt(position: Vector3): number?
	return if WorldPlan.IsMoon(position.X) then MoonRules.RoverKick else nil
end

-- Where a leap can go, seen from here: along the ground, at the height it starts from.
-- How high or low the sights are does not count, or a kaiju looking at the sky would
-- jump into it. Whoever asks finds the real ground there. With the sights straight up or
-- down it goes the way it is facing.
function MoonRules.LeapTo(from: Vector3, aim: Vector3, facing: Vector3?): Vector3
	local offset = (aim - from) * FLAT
	local reach = math.clamp(offset.Magnitude, MoonRules.LeapNearest, MoonRules.LeapFurthest)
	if offset.Magnitude < 1 then
		offset = (facing or Vector3.zero) * FLAT
	end
	if offset.Magnitude < 0.01 then
		offset = Vector3.new(0, 0, -1)
	end
	return from + offset.Unit * reach
end

-- How long it is in the air and how fast it leaves the ground. The longer the leap, the
-- higher: clean over any tower at the far end of its reach.
function MoonRules.Leap(from: Vector3, to: Vector3, gravity: number): (Vector3, number)
	local offset = to - from
	local distance = (offset * FLAT).Magnitude
	local seconds = 2.1 + distance / 330
	return offset / seconds + Vector3.new(0, gravity * seconds / 2, 0), seconds
end

function MoonRules.IsTethered(kaiju: Instance, now: number): boolean
	local held = kaiju:GetAttribute(MoonRules.TetheredAttribute)
	return type(held) == "number" and held > now
end

return table.freeze(MoonRules)
