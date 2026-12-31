--!strict

-- What becomes of the cars in a city when its dome breaks (FloodRules says when). On the
-- moon the air leaves through the hole and every car goes with it: along the street, up,
-- out, and then a long way in what little pull there is. In The Deep they come up off the
-- street with the water and end against the inside of the glass, where they stay. This is
-- only the sums. The cars are scenery, and each player's own device moves them. Numbers
-- are provisional.
local FloodRules = require(script.Parent.FloodRules)

local FLAT = Vector3.new(1, 0, 1)

local DomeDebris = {}

-- The hole is this much either side of where the kaiju walked in, and this high.
DomeDebris.HoleHalfWidth = 66
DomeDebris.HoleLowest = 16
DomeDebris.HoleHighest = 104

-- How long the first and the last of them take to get to the hole.
local QUICKEST = 0.9
local SLOWEST = 2.6
-- It starts slowly and leaves like a cork.
local RUSH = 2.3
local SLOWEST_OUT = 130
local FASTEST_OUT = 235
-- This share of them is never seen again; the rest lie about outside.
DomeDebris.LostShare = 0.35
local LOST_CLIMB = 150
DomeDebris.LostSeconds = 4.5

export type Flight = {
	from: Vector3,
	-- What it is drawn past on the way, and where it goes through.
	bend: Vector3,
	hole: Vector3,
	-- Seconds until it is through, and how it is going then.
	reach: number,
	velocity: Vector3,
	gravity: number,
}

-- `across` runs from -1 to 1 and `up` from 0 to 1.
function DomeDebris.Hole(
	dome: FloodRules.Dome,
	breach: Vector3,
	across: number,
	up: number
): (Vector3, Vector3)
	local out = ((breach - dome.center) * FLAT).Unit
	local side = out:Cross(Vector3.yAxis)
	local height = DomeDebris.HoleLowest + (DomeDebris.HoleHighest - DomeDebris.HoleLowest) * up
	return Vector3.new(breach.X, dome.center.Y + height, breach.Z)
		+ side * (across * DomeDebris.HoleHalfWidth),
		out
end

-- `bend` is how high it is over the street half way. `isLost` ones go up rather than along.
function DomeDebris.Fly(
	dome: FloodRules.Dome,
	from: Vector3,
	hole: Vector3,
	out: Vector3,
	bend: number,
	gravity: number,
	isLost: boolean
): Flight
	local distance = (hole - from).Magnitude
	local far = math.clamp(distance / (dome.radius * 2), 0, 1)
	local reach = QUICKEST + (SLOWEST - QUICKEST) * far
	local middle = from:Lerp(hole, 0.45)
	local past = Vector3.new(middle.X, math.max(from.Y, dome.center.Y) + bend, middle.Z)
	-- As fast as the curve is going when it ends, within reason.
	local ends = (hole - past) * 2 * RUSH / reach
	local along = (ends * FLAT):Lerp(out * (ends * FLAT).Magnitude, 0.6)
	local speed = math.clamp(ends.Magnitude, SLOWEST_OUT, FASTEST_OUT)
	local way = if along.Magnitude > 0.1 then along.Unit else out
	local climb = if isLost then LOST_CLIMB else 26 + 34 * (1 - far)
	return {
		from = from,
		bend = past,
		hole = hole,
		reach = reach,
		velocity = way * speed + Vector3.new(0, climb, 0),
		gravity = gravity,
	}
end

function DomeDebris.At(flight: Flight, seconds: number): Vector3
	if seconds < flight.reach then
		local done = math.max(0, seconds / flight.reach) ^ RUSH
		local first = flight.from:Lerp(flight.bend, done)
		return first:Lerp(flight.bend:Lerp(flight.hole, done), done)
	end
	local free = seconds - flight.reach
	return flight.hole
		+ flight.velocity * free
		- Vector3.new(0, flight.gravity * free * free / 2, 0)
end

-- When it is back down at `height`.
function DomeDebris.Lands(flight: Flight, height: number): number
	local drop = math.max(0, flight.hole.Y - height)
	local climb = flight.velocity.Y
	return flight.reach
		+ (climb + math.sqrt(climb * climb + 2 * flight.gravity * drop)) / flight.gravity
end

-- How high something floats that sits this deep in the water: at the top of it, or against
-- the glass. The second answer is whether the glass is what stops it.
function DomeDebris.Float(
	dome: FloodRules.Dome,
	position: Vector3,
	seconds: number,
	deep: number
): (number, boolean)
	local away = ((position - dome.center) * FLAT).Magnitude / dome.radius
	local glass = dome.height * math.sqrt(math.max(0, 1 - away * away)) - deep * 1.6
	local water = FloodRules.Level(dome, seconds) - deep * 0.4
	return dome.center.Y + math.max(deep, math.min(glass, water)), glass <= water
end

return table.freeze(DomeDebris)
