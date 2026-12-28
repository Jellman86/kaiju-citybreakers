--!strict

-- How a city's own aircraft fly: out of their hangar, up and away, in at the kaiju, past it,
-- round, and in again, and home when they have fired all they carry. They fly as aircraft do.
-- One never stops in the air, turns only as fast as its wings let it, and leans into the
-- turn. No Roblox services, so the lune tests can fly a whole sortie. All numbers are
-- provisional.
local AirWing = {}

export type Kind = "Fighter" | "Dart" | "Star"
-- Launch: along the runway, out of the dock or up the rails. Climb: away from the base.
-- Attack: at the kaiju. Extend: past it, for room to turn. Home: back to the far end of the
-- runway. Land: down it and in at the door. Inside: gone until the next time.
export type Phase = "Launch" | "Climb" | "Attack" | "Extend" | "Home" | "Land" | "Inside"

export type Shape = {
	kind: Kind,
	speed: number,
	-- Degrees a second at that speed.
	turn: number,
	bank: number,
	-- Where one stands before it goes and where it leaves the ground, the dock or the rail,
	-- seen from the middle of the base. Two of them have a place each, if there are two.
	stands: { Vector3 },
	leaves: { Vector3 },
	-- From here it comes in in a straight line, and this is where each touches down.
	approach: Vector3,
	touches: { Vector3 },
	launchSeconds: number,
	landSeconds: number,
}

local function shape(from: Shape): Shape
	table.freeze(from.stands)
	table.freeze(from.leaves)
	table.freeze(from.touches)
	return table.freeze(from) :: Shape
end

AirWing.Shapes = table.freeze({
	-- Its wheels are up from the start: it stands and rolls on its jet's own breath.
	island = shape({
		kind = "Fighter",
		speed = 135,
		turn = 62,
		bank = 64,
		-- Side by side in the hangar, and one after the other on the runway.
		stands = { Vector3.new(-19, 6.6, 138), Vector3.new(19, 6.6, 138) },
		leaves = { Vector3.new(0, 7.4, -150), Vector3.new(0, 7.4, -150) },
		approach = Vector3.new(0, 96, -640),
		touches = { Vector3.new(0, 6.8, -160), Vector3.new(0, 6.8, -160) },
		launchSeconds = 3.6,
		landSeconds = 4,
	}),
	deep = shape({
		kind = "Dart",
		speed = 118,
		turn = 66,
		bank = 58,
		stands = { Vector3.new(-22, 10, 46), Vector3.new(22, 10, 46) },
		leaves = { Vector3.new(-22, 24, -84), Vector3.new(22, 24, -84) },
		approach = Vector3.new(0, 90, -420),
		touches = { Vector3.new(-22, 14, -20), Vector3.new(22, 14, -20) },
		launchSeconds = 2.4,
		landSeconds = 2.4,
	}),
	moon = shape({
		kind = "Star",
		speed = 135,
		turn = 70,
		bank = 60,
		stands = { Vector3.new(-22, 14.2, 61), Vector3.new(22, 14.2, 61) },
		leaves = { Vector3.new(-22, 39.6, 6.6), Vector3.new(22, 39.6, 6.6) },
		approach = Vector3.new(0, 130, -460),
		touches = { Vector3.new(-22, 30, -24), Vector3.new(22, 30, -24) },
		launchSeconds = 1.5,
		landSeconds = 2.2,
	}),
}) :: { [string]: Shape }

-- How many a base sends up at once, and how long after the first the second goes.
AirWing.Craft = 2
AirWing.GapSeconds = 2.4
-- One that came back is ready again after this long, and a new one stands in the place of
-- one that did not.
AirWing.TurnaroundSeconds = 14
AirWing.ReplaceSeconds = 40
AirWing.Health = 95
-- A pair of missiles each time it comes in, and then home.
AirWing.Passes = 4
AirWing.MissileDamage = 28
-- It fires between these two distances, if what it is after is this nearly ahead of it.
AirWing.FireNear, AirWing.FireFar = 130, 420
AirWing.FireDegrees = 32
-- They keep this far above whatever is under them, and pass this far above and beside the
-- middle of the kaiju: over open ground within reach of its fists (Config.SmashAirReach), and
-- anywhere within reach of a leap or an area attack. They are there to be caught.
AirWing.Clearance = 26
AirWing.Above, AirWing.Beside = 54, 40
-- They only go up for a kaiju this near their city's last houses, or this near their base.
-- One that has pulled back to rest is left in peace.
AirWing.CityMargin = 60
AirWing.BaseReach = 420

local EXTEND = 430
local PAST = 95
-- After something that flies: it is past sooner, and goes for the middle of it.
local PAST_FLYING = 60
local OVER_FLYING = Vector3.new(0, 8, 0)
-- How much less it goes on, and how much more to the side, with the other one right ahead.
local CROWDED_ON, CROWDED_OUT = 0.65, 0.85
-- Nose up or down, at most, once it flies.
local STEEPEST = math.rad(34)
local STEEPEST_CLIMB = math.rad(56)
-- How far ahead it looks for roofs, in seconds.
local AHEAD = { 0, 0.35, 0.8, 1.4, 2.1, 3, 4 }
local LEVEL = Vector3.new(1, 0, 1)
local ROLL_RATE = math.rad(170)
-- How long one that was hit by a shove takes to get itself straight again.
AirWing.TumbleSeconds = 1.1

export type Craft = {
	shape: Shape,
	phase: Phase,
	-- Seconds in it.
	age: number,
	-- Which of the places at its base is its own.
	berth: number,
	position: Vector3,
	forward: Vector3,
	roll: number,
	-- Which side of the kaiju it passes, and how often it has.
	side: number,
	passes: number,
	hasFired: boolean,
	-- What it is after has been ahead of it since it came round.
	isNearing: boolean,
	-- On its way home, and turning on to the line it lands on.
	isLined: boolean,
	-- Where it is making for while it gets away.
	goal: Vector3,
	tumble: number,
}

-- The world as one step sees it. `floor` is the top of whatever stands in a place.
export type World = {
	base: CFrame,
	target: Vector3?,
	floor: (x: number, z: number) -> number,
	-- Where to turn round, when it can only be seen from that side: out past the hole in the
	-- glass it came in by.
	outlet: Vector3?,
	-- The other one that is after the same thing: they come at it from different sides.
	mate: Vector3?,
	-- What it is after flies as well, so it goes straight at that, and not over it.
	isFlying: boolean?,
}

export type Ground = { floor: (x: number, z: number) -> number }

local function flatUnit(vector: Vector3): Vector3?
	local level = vector * LEVEL
	return if level.Magnitude > 0.01 then level.Unit else nil
end

function AirWing.New(mapId: string, berth: number, base: CFrame): Craft
	local own = AirWing.Shapes[mapId] or AirWing.Shapes.island
	return {
		shape = own,
		phase = "Launch",
		age = 0,
		berth = berth,
		position = base * own.stands[berth],
		forward = (base * own.leaves[berth] - base * own.stands[berth]).Unit,
		roll = 0,
		side = if berth % 2 == 0 then 1 else -1,
		passes = 0,
		hasFired = false,
		isNearing = false,
		isLined = false,
		goal = base.Position,
		tumble = 0,
	}
end

-- One that somebody else has been flying up to now, on its way home from where they left it.
function AirWing.Adopt(mapId: string, berth: number, base: CFrame, frame: CFrame): Craft
	local craft = AirWing.New(mapId, berth, base)
	craft.phase = "Home"
	craft.position = frame.Position
	craft.forward = frame.LookVector
	craft.roll = math.atan2(frame.RightVector.Y, frame.UpVector.Y)
	return craft
end

local function enter(craft: Craft, phase: Phase)
	craft.phase = phase
	craft.age = 0
	craft.isNearing = false
	craft.isLined = false
	if phase == "Attack" then
		craft.hasFired = false
	end
end

-- Turns the nose towards a place, no faster than it can, and never into the ground.
local function steer(craft: Craft, goal: Vector3, world: Ground, dt: number)
	local own = craft.shape
	local from = craft.position
	local wanted = flatUnit(goal - from) or craft.forward
	local heading = flatUnit(craft.forward) or wanted
	local off = math.atan2(heading:Cross(wanted).Y, heading:Dot(wanted))
	local most = math.rad(own.turn) * dt
	local turned = math.clamp(off, -most, most)
	heading = CFrame.Angles(0, turned, 0):VectorToWorldSpace(heading)

	-- To the height it is meant to be at, or as steeply as whatever stands in its way asks.
	local across = math.max(((goal - from) * LEVEL).Magnitude, own.speed * 0.9)
	local pitch = math.clamp(math.atan2(goal.Y - from.Y, across), -STEEPEST, STEEPEST)
	for _, seconds in AHEAD do
		local out = own.speed * seconds
		local at = from + heading * out
		local over = world.floor(at.X, at.Z) + AirWing.Clearance - from.Y
		pitch = math.max(pitch, math.atan2(over, math.max(out, own.speed * 0.3)))
	end
	pitch = math.min(pitch, STEEPEST_CLIMB)
	local now = math.asin(math.clamp(craft.forward.Y, -1, 1))
	local pull = math.rad(own.turn * 0.9) * dt
	now += math.clamp(pitch - now, -pull, pull)
	craft.forward = (heading * math.cos(now) + Vector3.yAxis * math.sin(now)).Unit

	-- Over on the side it turns to, as far as it turns hard.
	local hard = math.clamp(off / math.rad(24), -1, 1)
	local lean = hard * math.rad(own.bank)
	craft.roll += math.clamp(lean - craft.roll, -ROLL_RATE * dt, ROLL_RATE * dt)
	craft.position = from + craft.forward * own.speed * dt
	-- Whatever happens it does not go through the ground.
	local lowest = world.floor(craft.position.X, craft.position.Z) + 8
	if craft.position.Y < lowest then
		craft.position = Vector3.new(craft.position.X, lowest, craft.position.Z)
	end
end

-- Where one makes for once it has gone past: on and to one side, or, if that is where the other
-- one is, further round to the side that is free.
local function wayOut(craft: Craft, ahead: Vector3, across: Vector3, world: World): Vector3
	local side, on, out = craft.side, 1, 0.45
	local theirs = if world.mate and world.target then flatUnit(world.mate - world.target) else nil
	if theirs then
		local crowd = math.max(0, ahead:Dot(theirs))
		side = if across:Dot(theirs) > 0 then -1 else 1
		on -= CROWDED_ON * crowd
		out += CROWDED_OUT * crowd
	end
	return (ahead * on + across * side * out).Unit
end

-- For whatever else flies as they do (RazorFlight).
function AirWing.Steer(craft: Craft, goal: Vector3, world: Ground, dt: number)
	steer(craft, goal, world, dt)
end

-- One that has been knocked about goes round its own length once, and breaks off.
function AirWing.Tumble(craft: Craft)
	if craft.phase == "Attack" or craft.phase == "Extend" or craft.phase == "Climb" then
		craft.tumble = AirWing.TumbleSeconds
		if craft.phase == "Attack" then
			local ahead = flatUnit(craft.forward) or Vector3.zAxis
			craft.goal = craft.position + ahead * EXTEND
			enter(craft, "Extend")
		end
	end
end

-- Moves it on by `dt` seconds.
function AirWing.Step(craft: Craft, world: World, dt: number)
	craft.age += dt
	craft.tumble = math.max(0, craft.tumble - dt)
	local own, base = craft.shape, world.base
	if craft.phase == "Launch" then
		-- From a standstill: twice as fast at the end as on the whole of the way.
		local from, to = base * own.stands[craft.berth], base * own.leaves[craft.berth]
		local share = math.min(1, craft.age / own.launchSeconds)
		craft.position = from:Lerp(to, share * share)
		craft.forward = (to - from).Unit
		if share >= 1 then
			enter(craft, "Climb")
		end
	elseif craft.phase == "Climb" then
		steer(craft, base * Vector3.new(0, 150, -760), world, dt)
		if craft.age > 1.6 then
			enter(craft, "Attack")
		end
	elseif craft.phase == "Attack" then
		local target = world.target
		if not target then
			enter(craft, "Home")
			return
		end
		local offset = (target - craft.position) * LEVEL
		local ahead = flatUnit(craft.forward) or Vector3.zAxis
		local across = ahead:Cross(Vector3.yAxis)
		local goal = if world.isFlying
			then target + OVER_FLYING
			else target + across * craft.side * AirWing.Beside + Vector3.new(
				0,
				AirWing.Above,
				0
			)
		steer(craft, goal, world, dt)
		local isAhead = offset:Dot(ahead) > 0
		craft.isNearing = craft.isNearing or offset:Dot(ahead) > offset.Magnitude * 0.8
		local past = if world.isFlying then PAST_FLYING else PAST
		if offset.Magnitude < past or (craft.isNearing and not isAhead) then
			craft.passes += 1
			craft.goal = if world.outlet
				then world.outlet + across * craft.side * AirWing.Beside
				else craft.position + wayOut(craft, ahead, across, world) * EXTEND + Vector3.new(
					0,
					40,
					0
				)
			craft.side = -craft.side
			enter(craft, "Extend")
		end
	elseif craft.phase == "Extend" then
		steer(craft, craft.goal, world, dt)
		local gone = ((craft.goal - craft.position) * LEVEL).Magnitude
		if gone < 110 or craft.age > (if world.outlet then 9 else EXTEND / own.speed * 1.4) then
			if craft.passes >= AirWing.Passes or not world.target then
				enter(craft, "Home")
			else
				enter(craft, "Attack")
			end
		end
	elseif craft.phase == "Home" then
		local at = base:PointToObjectSpace(craft.position)
		local approach = own.approach
		if not craft.isLined then
			-- Out along one side of the line it will come in on, far enough from it to turn
			-- round on to it in one go.
			local radius = own.speed / math.rad(own.turn)
			local side = if at.X >= 0 then 1 else -1
			local gate = Vector3.new(side * radius * 1.9, approach.Y + 30, approach.Z - 60)
			steer(craft, base * gate, world, dt)
			local heading = base:VectorToObjectSpace(craft.forward)
			craft.isLined = at.Z < gate.Z + 40
				and math.abs(at.X - gate.X) < radius * 1.2
				and heading.Z < 0.5
		else
			steer(craft, base * Vector3.new(0, approach.Y, at.Z + own.speed * 1.1), world, dt)
			local heading = base:VectorToObjectSpace(craft.forward)
			if at.Z > approach.Z and heading.Z > 0.9 and math.abs(at.X) < 40 then
				craft.goal = craft.position
				enter(craft, "Land")
			end
		end
		if craft.age > 32 then
			-- It cannot find its way in: it goes off over the horizon.
			enter(craft, "Inside")
		end
	elseif craft.phase == "Land" then
		local touch = base * own.touches[craft.berth]
		local stand = base * own.stands[craft.berth]
		local glide = (touch - craft.goal).Magnitude / own.speed
		local before = craft.position
		if craft.age < glide then
			craft.position = craft.goal:Lerp(touch, craft.age / glide)
		else
			local share = math.min(1, (craft.age - glide) / own.landSeconds)
			craft.position = touch:Lerp(stand, 1 - (1 - share) ^ 2)
			if share >= 1 then
				enter(craft, "Inside")
			end
		end
		local moved = craft.position - before
		if moved.Magnitude > 0.01 then
			local blend = math.min(1, dt * 5)
			local along = craft.forward:Lerp(moved.Unit, blend)
			craft.forward = if along.Magnitude > 0.05 then along.Unit else moved.Unit
		end
		craft.roll += math.clamp(-craft.roll, -ROLL_RATE * dt, ROLL_RATE * dt)
	end
end

-- Where to draw it. One that has been hit goes once round its own length.
function AirWing.Frame(craft: Craft): CFrame
	local spin = craft.tumble / AirWing.TumbleSeconds
	return CFrame.lookAlong(craft.position, craft.forward)
		* CFrame.Angles(0, 0, craft.roll + spin * spin * math.pi * 2 * craft.side)
end

-- Whether it should let go of a pair of missiles now, as far as flying goes. Whether it can
-- see what it is after is for the server to say.
function AirWing.IsLinedUp(craft: Craft, target: Vector3): boolean
	if craft.phase ~= "Attack" or craft.hasFired or craft.tumble > 0 then
		return false
	end
	local offset = target - craft.position
	local distance = offset.Magnitude
	return distance > AirWing.FireNear
		and distance < AirWing.FireFar
		and craft.forward:Dot(offset / distance) > math.cos(math.rad(AirWing.FireDegrees))
end

-- Whether a kaiju that stands there is worth going up for. `toCity` is how far it is from the
-- last houses of the city they belong to, and `toBase` from the middle of their base.
function AirWing.IsNear(toCity: number, toBase: number): boolean
	return toCity <= AirWing.CityMargin or toBase <= AirWing.BaseReach
end

return table.freeze(AirWing)
