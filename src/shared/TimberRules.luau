--!strict

-- A tall building that the kaiju brings down falls over like a tree, away from the kaiju,
-- and lands on whatever stands along that line. Where the kaiju stands is the aim. The
-- server picks the way and does the harm (TimberService); every client draws the same fall
-- from the same numbers (CityVisualController). All of them are provisional.
local TimberRules = {}

-- From this high up, and no wider than a tower is. The island is full of these, and the
-- other two maps have one or two to a block.
TimberRules.Tall = 45
TimberRules.Slender = 1.15
TimberRules.SlenderWide = 0.8
-- A quake brings down two dozen at once. The rest of them go straight down.
TimberRules.MostAtOnce = 4

-- How long it takes to come down, by its height. Never too short to get out of the way.
TimberRules.ShortestFall, TimberRules.LongestFall = 1.6, 2.8
local FALL_BASE, FALL_PER_STUD = 1.25, 1 / 120
-- The bigger, the longer it hangs before it goes.
local HANG = 3.6
local LYING = math.rad(84)

-- What it does to what is under it. Commanders are thrown and never finished off.
TimberRules.Harm = table.freeze({
	gun = 180,
	vehicle = 120,
	commander = 30,
	-- Two and a half smashes, to the first few in the way.
	building = 12,
	buildings = 3,
})
-- A kaiju is taller than most towers and hides the fall from its own player. So the end of the
-- line answers for it: dust that stands up higher than its head and rolls out wider than its
-- shoulders. `speed` and `slowing` are the particles'; between them they give the studs.
TimberRules.Plume = table.freeze({ speed = 170, size = 42, lifetime = 3.6 })
TimberRules.Roll = table.freeze({ speed = 125, size = 30, lifetime = 3.2 })
TimberRules.Slowing = 1.6
-- And whoever knocked it down feels it land, however far back their view is.
TimberRules.FeltFrom = 450

-- How far beside the wall still counts, and how far under its foot on a slope.
TimberRules.Margin = 6
local BELOW = 30

-- On the kaiju's player, for the screen. `Count` goes up with every one that hit something.
TimberRules.Attribute = table.freeze({
	Count = "TimberCount",
	What = "TimberWhat",
	Number = "TimberNumber",
})

export type Line = {
	-- The middle of the edge it tips over, on the ground.
	foot: Vector3,
	way: Vector3,
	height: number,
	-- Half of how wide it lies, and all of how thick.
	half: number,
	thick: number,
}

export type Crushed = { gun: number, vehicle: number, commander: number, building: number }

function TimberRules.IsTall(size: Vector3): boolean
	return size.Y >= TimberRules.Tall
		and size.Y >= math.min(size.X, size.Z) * TimberRules.Slender
		and size.Y >= math.max(size.X, size.Z) * TimberRules.SlenderWide
end

-- Straight away from the kaiju. Right on top of it, it goes where the kaiju is facing.
function TimberRules.Way(kaiju: Vector3, base: Vector3, facing: Vector3): Vector3
	local away = Vector3.new(base.X - kaiju.X, 0, base.Z - kaiju.Z)
	if away.Magnitude > 4 then
		return away.Unit
	end
	local flat = Vector3.new(facing.X, 0, facing.Z)
	return if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, 1)
end

-- `base` is the middle of its foot.
function TimberRules.Line(base: CFrame, size: Vector3, way: Vector3): Line
	local side = Vector3.new(-way.Z, 0, way.X)
	local function reach(along: Vector3): number
		return math.abs(along:Dot(base.RightVector)) * size.X / 2
			+ math.abs(along:Dot(base.LookVector)) * size.Z / 2
	end
	local out = reach(way)
	return {
		foot = base.Position + way * out,
		way = way,
		height = size.Y,
		half = reach(side),
		thick = out * 2,
	}
end

function TimberRules.Seconds(height: number): number
	return math.clamp(
		FALL_BASE + height * FALL_PER_STUD,
		TimberRules.ShortestFall,
		TimberRules.LongestFall
	)
end

-- How hard its landing shakes the view and the hands of the one who did it, from 0 to 1.
function TimberRules.Thump(height: number): number
	return math.clamp(0.4 + height / 400, 0, 0.75)
end

-- How far a puff of dust gets before the air has stopped it, at its quickest.
function TimberRules.Carries(puff: { speed: number }): number
	return puff.speed / TimberRules.Slowing
end

-- How far over it is, in radians, when `t` of its fall is behind it: hardly at all for the
-- first half, and then all at once.
function TimberRules.Tilt(t: number): number
	local share = math.clamp(t, 0, 1)
	return LYING * (math.exp(HANG * share) - 1) / (math.exp(HANG) - 1)
end

-- What to put in front of the frame of anything on the building.
function TimberRules.Turn(line: Line, tilt: number): CFrame
	local axis = Vector3.new(0, 1, 0):Cross(line.way)
	return CFrame.new(line.foot) * CFrame.fromAxisAngle(axis, tilt) * CFrame.new(-line.foot)
end

-- How far along the line something is, if the building comes down on it: anywhere in the
-- quarter of a wheel that it swings through.
function TimberRules.Along(line: Line, at: Vector3): number?
	local from = at - line.foot
	local along = from:Dot(line.way)
	local side = from:Dot(Vector3.new(-line.way.Z, 0, line.way.X))
	if
		along < 0
		or math.abs(side) > line.half + TimberRules.Margin
		or from.Y < -BELOW
		or along * along + math.max(0, from.Y) ^ 2 > line.height * line.height
	then
		return nil
	end
	return along
end

-- The one thing worth telling the player about, and how many of them.
function TimberRules.Best(crushed: Crushed): (string, number)
	if crushed.gun > 0 then
		return "gun", crushed.gun
	elseif crushed.vehicle > 0 then
		return "vehicle", crushed.vehicle
	elseif crushed.commander > 0 then
		return "commander", crushed.commander
	elseif crushed.building > 0 then
		return "building", crushed.building
	end
	return "", 0
end

function TimberRules.Say(what: string, number: number): string
	if what == "gun" then
		return if number > 1 then `CRUSHED: {number} GUNS` else "CRUSHED: GUN"
	elseif what == "vehicle" then
		return if number > 1 then `CRUSHED: {number} VEHICLES` else "CRUSHED: VEHICLE"
	elseif what == "building" then
		return if number > 1 then `CRUSHED: {number} BUILDINGS` else "CRUSHED: BUILDING"
	elseif what == "commander" then
		return "COMMANDER SENT FLYING!"
	end
	return ""
end

return table.freeze(TimberRules)
