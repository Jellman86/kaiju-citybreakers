--!strict

-- How a missile flies: out of the tube slowly, straight for a moment, then under
-- power and turning after whatever it was sent at. No Roblox services, so the
-- lune tests can fly one.
local MissileFlight = {}

MissileFlight.LaunchSpeed = 42
MissileFlight.TopSpeed = 195
MissileFlight.Acceleration = 170
MissileFlight.BoostSeconds = 0.2
MissileFlight.TurnDegreesPerSecond = 150
MissileFlight.LifeSeconds = 5.2
-- Close enough to a small target to go off beside it.
MissileFlight.FuseRadius = 6.5
MissileFlight.SteerIntervalSeconds = 0.12

-- A launcher at its top tier sends its missiles straight up. They tip over high above
-- the city, cross above the roofs and come down nearly on end. Provisional.
MissileFlight.Vertical = table.freeze({
	-- It is pushed out of its cell cold and nearly stops above the gun. Only then does
	-- its motor light, and it goes.
	PopSpeed = 76,
	PopSlowing = 105,
	PopSeconds = 0.64,
	Acceleration = 250,
	-- How high it climbs before it tips over, and how high above its target it crosses.
	Climb = 120,
	Cross = 140,
	-- With less sky than this overhead a gun fires the ordinary way.
	LeastRoom = 60,
	-- Where the dive starts: `Steepness` studs up for each stud still to go across.
	Steepness = 3,
	StraightDown = 10,
	TurnDegreesPerSecond = 255,
	LifeSeconds = 10,
	-- How far from the middle of the target each one of them comes down.
	Spread = 6,
})

-- Where a missile first points: at its target, but lobbed up and fanned out so a
-- salvo spreads and comes back together. `lane` is -1 to 1.
function MissileFlight.LaunchDirection(toTarget: Vector3, lane: number, loft: number): Vector3
	local direction = if toTarget.Magnitude > 0.001 then toTarget.Unit else -Vector3.zAxis
	local side = direction:Cross(Vector3.yAxis)
	side = if side.Magnitude > 0.001 then side.Unit else Vector3.xAxis
	return (direction + Vector3.yAxis * loft + side * (lane * loft * 0.75)).Unit
end

-- Out of an upright cell: up, fanned out just enough not to touch. `turn` is this
-- one's share of the way round, from 0 to 1.
function MissileFlight.UpwardDirection(turn: number): Vector3
	local angle = turn * math.pi * 2
	return (Vector3.yAxis + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 0.09).Unit
end

-- Where in a ring round its target this one of a salvo comes down.
function MissileFlight.Scatter(turn: number): Vector3
	local angle = turn * math.pi * 2
	return Vector3.new(math.cos(angle), 0, math.sin(angle)) * MissileFlight.Vertical.Spread
end

-- What a missile that has tipped over steers for: high over the target until it is
-- nearly there, then the target. `sky` is how high above it there is room for.
function MissileFlight.Overhead(position: Vector3, goal: Vector3, sky: number): Vector3
	local vertical = MissileFlight.Vertical
	local across = ((goal - position) * Vector3.new(1, 0, 1)).Magnitude
	local above = math.max(0, across - vertical.StraightDown) * vertical.Steepness
	return goal + Vector3.yAxis * math.min(above, sky)
end

local function turned(direction: Vector3, wanted: Vector3, mostRadians: number): Vector3
	local dot = math.clamp(direction:Dot(wanted), -1, 1)
	local angle = math.acos(dot)
	if angle <= mostRadians then
		return wanted
	end
	local axis = direction:Cross(wanted)
	if axis.Magnitude < 0.0001 then
		-- Exactly behind it: any way round will do, and up is prettiest.
		axis = direction:Cross(Vector3.yAxis)
		axis = if axis.Magnitude < 0.0001 then Vector3.xAxis else axis
	end
	axis = axis.Unit
	local sine, cosine = math.sin(mostRadians), math.cos(mostRadians)
	return (direction * cosine + axis:Cross(direction) * sine).Unit
end

-- One that has been pushed out of its cell and has no motor yet.
function MissileFlight.Coast(velocity: Vector3, dt: number): Vector3
	local speed = velocity.Magnitude
	if speed < 0.001 then
		return velocity
	end
	return velocity * (math.max(1, speed - MissileFlight.Vertical.PopSlowing * dt) / speed)
end

-- The missile's velocity after `dt` more seconds of flight towards `goal`.
function MissileFlight.Steer(
	position: Vector3,
	velocity: Vector3,
	age: number,
	goal: Vector3?,
	dt: number,
	turnDegrees: number?,
	acceleration: number?,
	topSpeed: number?
): Vector3
	local speed = velocity.Magnitude
	local direction = if speed > 0.001 then velocity / speed else -Vector3.zAxis
	local top = topSpeed or MissileFlight.TopSpeed
	if goal and age >= MissileFlight.BoostSeconds then
		local offset = goal - position
		if offset.Magnitude > 0.5 then
			local wanted = offset.Unit
			local agreement = direction:Dot(wanted)
			-- It has to slow down to come round hard, or it would circle its target
			-- for ever.
			if agreement < 0.8 then
				top *= math.clamp(0.45 + (agreement + 1) * 0.3, 0.45, 1)
			end
			local most = math.rad(turnDegrees or MissileFlight.TurnDegreesPerSecond) * dt
			direction = turned(direction, wanted, most)
		end
	end
	local change = (acceleration or MissileFlight.Acceleration) * dt
	speed = if speed < top
		then math.min(top, speed + change)
		else math.max(top, speed - change * 1.4)
	return direction * speed
end

-- How near the straight step from `from` to `to` passes to `point`, and how far
-- along the step that is, from 0 to 1.
function MissileFlight.Closest(from: Vector3, to: Vector3, point: Vector3): (number, number)
	local step = to - from
	local length = step:Dot(step)
	local along = if length < 0.0001 then 0 else math.clamp((point - from):Dot(step) / length, 0, 1)
	return (from + step * along - point).Magnitude, along
end

return table.freeze(MissileFlight)
