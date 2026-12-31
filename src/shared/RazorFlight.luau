--!strict

-- How a razorwing flies (NestContract). It circles over its kaiju until there is something to
-- go for, comes at it fast, spits as it goes by, and pulls away for the next pass. It turns and
-- leans as aircraft do (AirWing). No Roblox services, so that the lune tests can fly it. All
-- numbers are provisional.
local AirWing = require(script.Parent.AirWing)

local RazorFlight = {}

-- Rise: up out of its egg. Escort: round its kaiju. Attack: at something. Break: past it and
-- away.
export type Phase = "Rise" | "Escort" | "Attack" | "Break"
export type Flight = {
	craft: AirWing.Craft,
	phase: Phase,
	age: number,
	-- The way round it goes, 1 or -1.
	side: number,
	away: Vector3,
}
export type World = {
	-- What it guards, and how tall that is.
	home: Vector3,
	tall: number,
	target: Vector3?,
	velocity: Vector3?,
	floor: (x: number, z: number) -> number,
}

RazorFlight.EscortSpeed = 74
RazorFlight.AttackSpeed = 138
-- A pass at somebody on foot is slower, so that they can do something about it.
RazorFlight.SwoopSpeed = 92
local GAIN = 70
local TURN = { Rise = 90, Escort = 74, Attack = 118, Break = 96 }
local BANK = 58
RazorFlight.RiseSeconds = 1.5
RazorFlight.BreakSeconds = 1.7
-- How near it has to be to spit, and how far off its nose that may go.
RazorFlight.Reach = 88
RazorFlight.Degrees = 44
-- Round the kaiju, and over its head.
local CIRCLE, OVER = 92, 46
-- Over whatever is not in the air.
local SWOOP = 30
local LEVEL = Vector3.new(1, 0, 1)
local LEAD_SECONDS = 1.1
-- What goes faster than this is followed, this far behind it.
local FAST, TRAIL = 45, 38
-- It is past what it was after once it has been this near and has it behind its shoulder.
local PASSED, BEHIND = 130, -0.1
-- Straight up and straight down it cannot spit: so much of the way has to be across.
local STEEP = 0.42

function RazorFlight.New(at: Vector3, side: number): Flight
	return {
		craft = {
			shape = {
				kind = "Fighter",
				speed = 34,
				turn = TURN.Rise,
				bank = BANK,
				stands = {},
				leaves = {},
				approach = Vector3.zero,
				touches = {},
				launchSeconds = 0,
				landSeconds = 0,
			},
			berth = 1,
			position = at,
			forward = Vector3.new(side * 0.34, 0.9, 0.26).Unit,
			roll = 0,
			phase = "Climb",
			age = 0,
			side = side,
			passes = 0,
			goal = at,
			hasFired = false,
			isNearing = false,
			isLined = false,
			tumble = 0,
		},
		phase = "Rise",
		age = 0,
		side = side,
		away = Vector3.zero,
	}
end

local function enter(flight: Flight, phase: Phase)
	flight.phase = phase
	flight.age = 0
end

-- The next place on its way round the kaiju.
local function escortGoal(flight: Flight, world: World): Vector3
	local out = (flight.craft.position - world.home) * LEVEL
	local angle = math.atan2(out.Z, out.X) + flight.side * 0.95
	return Vector3.new(
		world.home.X + math.cos(angle) * CIRCLE,
		world.home.Y + world.tall + OVER,
		world.home.Z + math.sin(angle) * CIRCLE
	)
end

local function attackGoal(flight: Flight, world: World, target: Vector3): Vector3
	local craft = flight.craft
	local distance = (target - craft.position).Magnitude
	local way = world.velocity or Vector3.zero
	-- Behind whatever flies off, not in front of it.
	local trail = if way.Magnitude > FAST then way.Unit * TRAIL else Vector3.zero
	return target
		+ way * math.min(LEAD_SECONDS, distance / craft.shape.speed)
		- trail
		+ Vector3.new(0, if RazorFlight.IsAloft(world) then 4 else SWOOP, 0)
end

-- Whether what it is after is in the air as well.
function RazorFlight.IsAloft(world: World): boolean
	local target = world.target
	return target ~= nil and target.Y > world.floor(target.X, target.Z) + 34
end

function RazorFlight.Step(flight: Flight, world: World, dt: number)
	flight.age += dt
	local craft = flight.craft
	craft.tumble = math.max(0, craft.tumble - dt)
	local target = world.target
	if flight.phase == "Rise" then
		if flight.age >= RazorFlight.RiseSeconds then
			enter(flight, "Escort")
		end
	elseif flight.phase == "Break" then
		if flight.age >= RazorFlight.BreakSeconds then
			enter(flight, if target then "Attack" else "Escort")
		end
	else
		enter(flight, if target then "Attack" else "Escort")
	end
	local phase = flight.phase
	local shape = craft.shape
	local wanted = if phase == "Attack" or phase == "Break"
		then (if target and not RazorFlight.IsAloft(world)
			then RazorFlight.SwoopSpeed
			else RazorFlight.AttackSpeed)
		else RazorFlight.EscortSpeed
	shape.speed += math.clamp(wanted - shape.speed, -GAIN * dt, GAIN * dt)
	shape.turn = TURN[phase]
	if phase == "Rise" then
		-- Straight up out of the nest, whatever its claws would say about that.
		craft.position += craft.forward * shape.speed * dt
		return
	end
	local goal = if phase == "Attack" and target
		then attackGoal(flight, world, target)
		elseif phase == "Break" then flight.away
		else escortGoal(flight, world)
	AirWing.Steer(craft, goal, world, dt)
	if phase == "Attack" and target then
		-- It does not go round and round what it cannot turn in to. It comes in again.
		local offset = target - craft.position
		local distance = offset.Magnitude
		if distance < PASSED and craft.forward:Dot(offset) < BEHIND * distance then
			RazorFlight.PullAway(flight)
		end
	end
end

-- Whether it is near enough to spit at what it is after, with its nose on it. How far it looks
-- up or down for that hardly matters: it has a neck.
function RazorFlight.CanStrike(flight: Flight, target: Vector3): boolean
	local craft = flight.craft
	local offset = target - craft.position
	local distance = offset.Magnitude
	if flight.phase ~= "Attack" or distance > RazorFlight.Reach then
		return false
	end
	local flat, ahead = offset * LEVEL, craft.forward * LEVEL
	if flat.Magnitude < distance * STEEP or ahead.Magnitude < 0.05 then
		return false
	end
	return ahead.Unit:Dot(flat.Unit) > math.cos(math.rad(RazorFlight.Degrees))
end

-- It has had its go: past what it was after, up and to one side.
function RazorFlight.PullAway(flight: Flight)
	local craft = flight.craft
	local ahead = craft.forward * LEVEL
	ahead = if ahead.Magnitude > 0.05 then ahead.Unit else Vector3.zAxis
	flight.away = craft.position
		+ (ahead + ahead:Cross(Vector3.yAxis) * flight.side * 0.75).Unit * 420
		+ Vector3.new(0, 120, 0)
	-- The other way round the next time.
	flight.side = -flight.side
	craft.side = flight.side
	enter(flight, "Break")
end

function RazorFlight.Tumble(flight: Flight)
	flight.craft.tumble = AirWing.TumbleSeconds
	if flight.phase == "Attack" then
		RazorFlight.PullAway(flight)
	end
end

function RazorFlight.Frame(flight: Flight): CFrame
	return AirWing.Frame(flight.craft)
end

return table.freeze(RazorFlight)
