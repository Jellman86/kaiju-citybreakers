--!strict

-- How a jet flies in a player's hands: bank, and pull to turn. It is quickest round at a middling
-- speed, pays for every hard turn, and falls if it is pulled about too slowly. Whoever lets go
-- comes level, and is helped up from the ground unless they push at it. No Roblox services, so
-- the lune tests can fly it. The computer's own pilots fly by AirWing. All numbers are
-- provisional.
local JetFlight = {}

-- Studs a second: hands off, flat out, and with the brakes on.
JetFlight.Cruise = 132
JetFlight.Top = 196
JetFlight.Slowest = 84
-- Under the first it falls, until it is over the second again.
JetFlight.Stall = 66
JetFlight.StallOver = 88
-- Seconds of boost in a full tank, and how long it takes to fill again.
JetFlight.BoostSeconds = 5.5
JetFlight.BoostRefill = 8.5
-- The help near the ground looks this many seconds ahead.
JetFlight.HelpSeconds = 1.35
-- Shoved by the kaiju: once round its own length, with hardly any say in it.
JetFlight.KnockSeconds = 1.1
JetFlight.KnockCost = 38
-- Nothing carries it further than this into the top of the sky, however steeply it came.
JetFlight.OverCeiling = 60

-- Degrees a second.
local ROLL = 205
local PULL = 82
local PUSH = 46
local RUDDER = 17
-- How far a bank alone brings it round, wings straight up and down.
local BANK_TURN = 24
-- How soon it answers the stick, each way it turns.
local ROLL_ANSWER, PULL_ANSWER, RUDDER_ANSWER = 8, 6, 4
-- The speed it turns best at, and how fast that is lost on either side of it.
local BEST = 128
local THRUST, BOOST_THRUST, DRAG = 26, 46, 52
-- What a hard pull takes off its speed, and what a climb does.
local PULL_COST = 42
local CLIMB_COST = 34
local LEVELS_AFTER = 0.25
local LEVELLING = 1.6
local FALL = math.rad(80)
local LONGEST_STEP = 1 / 30
local LEVEL = Vector3.new(1, 0, 1)

export type Input = {
	-- From -1 to 1: nose up, over to the right, nose to the right, and brake or boost.
	pitch: number,
	roll: number,
	yaw: number,
	throttle: number,
}
export type State = {
	frame: CFrame,
	speed: number,
	-- How fast it is turning, in radians a second: over to the right, nose up, nose right.
	rolling: number,
	pulling: number,
	yawing: number,
	-- Left in the tank, from 0 to 1. An empty one has to fill a little before it gives again.
	boost: number,
	isDry: boolean,
	stalled: boolean,
	-- Since the stick was last over to a side.
	idle: number,
	-- Being helped up, or turned back at the edge of the map: what the screen warns about.
	isHelped: boolean,
	isLeaving: boolean,
	-- What is left of being shoved, and which way round it goes.
	knocked: number,
	knockSide: number,
}
export type World = {
	-- The top of whatever stands in a place.
	floor: (x: number, z: number) -> number,
	ceiling: number,
	-- The nearest place that is still on the map.
	keep: (position: Vector3) -> Vector3,
}

local function clean(value: number): number
	return if value ~= value then 0 else math.clamp(value, -1, 1)
end

function JetFlight.Begin(frame: CFrame, speed: number): State
	return {
		frame = frame,
		speed = speed,
		rolling = 0,
		pulling = 0,
		yawing = 0,
		boost = 1,
		isDry = false,
		stalled = false,
		idle = 0,
		isHelped = false,
		isLeaving = false,
		knocked = 0,
		knockSide = 1,
	}
end

function JetFlight.Knock(state: State)
	state.knocked = JetFlight.KnockSeconds
	state.knockSide = if state.rolling < 0 then -1 else 1
	state.speed = math.max(JetFlight.Stall + 8, state.speed - JetFlight.KnockCost)
end

-- How well it turns at a speed, from 0 to 1.
function JetFlight.PullAt(speed: number): number
	local off = if speed < BEST
		then (BEST - speed) / (BEST - JetFlight.Stall)
		else (speed - BEST) / (JetFlight.Top - BEST) * 0.75
	return math.clamp(1 - off * off * 0.72, 0.24, 1)
end

local function flatUnit(vector: Vector3): Vector3?
	local level = vector * LEVEL
	return if level.Magnitude > 0.01 then level.Unit else nil
end

local function near(from: number, to: number, rate: number, dt: number): number
	return from + (to - from) * (1 - math.exp(-rate * dt))
end

-- How far over it leans, to the right: 0 is level, and more than a quarter turn on its back.
function JetFlight.Bank(frame: CFrame): number
	return math.atan2(-frame.RightVector.Y, frame.UpVector.Y)
end

local function step(state: State, input: Input, world: World, dt: number)
	local pitch, roll = clean(input.pitch), clean(input.roll)
	local yaw, throttle = clean(input.yaw), clean(input.throttle)
	state.knocked = math.max(0, state.knocked - dt)
	if state.knocked > 0 then
		pitch, roll, yaw = pitch * 0.25, 0, 0
	end
	local frame = state.frame
	local look = frame.LookVector

	-- Off the map it comes about, whatever it is told: over on the side the middle is.
	local at = frame.Position
	local inside = world.keep(at)
	local back = flatUnit(inside - at)
	state.isLeaving = back ~= nil and ((inside - at) * LEVEL).Magnitude > 4
	-- Near the ground whoever is not pushing is pulled up, wings level first.
	local low = math.huge
	for ahead = 0.3, JetFlight.HelpSeconds, 0.35 do
		local there = at + look * state.speed * ahead
		low = math.min(low, there.Y - world.floor(there.X, there.Z))
	end
	state.isHelped = low < 34 and look.Y < 0.35 and pitch > -0.25 and not state.isLeaving

	local grip = JetFlight.PullAt(state.speed) * (if state.stalled then 0.35 else 1)
	local bank = JetFlight.Bank(frame)
	if state.isLeaving and back then
		local flat = flatUnit(look) or back
		local off = math.atan2(-flat:Cross(back).Y, flat:Dot(back))
		local lean = math.clamp(off * 2, -1, 1) * math.rad(62)
		roll = math.clamp((lean - bank) * 1.6, -1, 1)
		pitch = math.clamp(math.abs(off), 0, 0.9) - look.Y * 0.5
		yaw = 0
	elseif state.isHelped then
		roll = math.clamp(roll * 0.4 - bank * 1.4, -1, 1)
		pitch = math.max(pitch, if math.abs(bank) < 1.2 then 1 else 0)
	end

	state.idle = if math.abs(roll) > 0.12 then 0 else state.idle + dt
	local rolling = math.rad(ROLL) * roll * math.max(grip, 0.5)
	if state.idle > LEVELS_AFTER and math.abs(pitch) < 0.2 and not state.stalled then
		-- Nobody is steering: it comes level, the short way.
		rolling = math.clamp(-bank * LEVELLING, -1.4, 1.4)
	end
	if state.knocked > 0 then
		-- As fast as it takes to be the right way up again at the end of it.
		local share = state.knocked / JetFlight.KnockSeconds
		rolling = state.knockSide * math.pi * 2 / JetFlight.KnockSeconds * share * 2
	end
	state.rolling = near(state.rolling, rolling, ROLL_ANSWER, dt)
	local pulling = math.rad(if pitch > 0 then PULL else PUSH) * pitch * grip
	state.pulling = near(state.pulling, pulling, PULL_ANSWER, dt)
	state.yawing = near(state.yawing, math.rad(RUDDER) * yaw, RUDDER_ANSWER, dt)

	-- The nose goes up and to the side as the pilot sees it.
	local turned = CFrame.Angles(state.pulling * dt, -state.yawing * dt, -state.rolling * dt)
	frame = CFrame.new(at) * (frame - at) * turned
	-- A bank brings it round by itself, about what is really up.
	local lean = math.sin(JetFlight.Bank(frame)) * (1 - math.abs(frame.LookVector.Y))
	local drift = CFrame.Angles(0, -math.rad(BANK_TURN) * lean * grip * dt, 0)
	frame = CFrame.new(at) * drift * (frame - at)

	if state.stalled then
		-- Straight down is where its nose wants to go.
		local down = frame.LookVector:Cross(-Vector3.yAxis)
		if down.Magnitude > 0.02 and frame.LookVector.Y > -0.7 then
			frame = CFrame.new(at) * CFrame.fromAxisAngle(down.Unit, FALL * dt) * (frame - at)
		end
	end
	-- The top of the sky is soft: it noses over.
	local over = at.Y - world.ceiling
	if over > 0 and frame.LookVector.Y > -0.05 then
		local right = frame.LookVector:Cross(Vector3.yAxis)
		if right.Magnitude > 0.02 then
			local ease = math.rad(95) * math.clamp(over / 40, 0.15, 1)
			frame = CFrame.new(at) * CFrame.fromAxisAngle(right.Unit, -ease * dt) * (frame - at)
		end
	end
	look = frame.LookVector

	-- What the engine and the brakes ask for, and what turning and climbing take.
	local isBoosting = throttle > 0.1 and not state.isDry
	if isBoosting then
		state.boost = math.max(0, state.boost - dt / JetFlight.BoostSeconds * throttle)
		state.isDry = state.boost <= 0
	elseif throttle <= 0.1 then
		-- It only fills with the button let go, so an empty tank does not stutter.
		state.boost = math.min(1, state.boost + dt / JetFlight.BoostRefill)
		state.isDry = state.isDry and state.boost < 0.15
	end
	local wanted = JetFlight.Cruise
	if isBoosting then
		wanted += (JetFlight.Top - JetFlight.Cruise) * throttle
	elseif throttle < -0.1 then
		wanted += (JetFlight.Cruise - JetFlight.Slowest) * throttle
	end
	local gap = wanted - state.speed
	local rate = if gap < 0 then DRAG * 0.55 elseif isBoosting then BOOST_THRUST else THRUST
	if throttle < -0.1 and gap < 0 then
		rate = DRAG
	end
	local speed = state.speed + math.clamp(gap * 1.6, -rate, rate) * dt
	speed -= math.max(state.pulling, 0) / math.rad(PULL) * PULL_COST * dt
	speed -= look.Y * CLIMB_COST * dt
	state.speed = math.clamp(speed, 40, JetFlight.Top)
	if state.stalled then
		state.stalled = state.speed < JetFlight.StallOver
	else
		state.stalled = state.speed < JetFlight.Stall
	end
	-- Orthonormal again: a long flight is a great many small turns.
	local there = at + look * state.speed * dt
	local highest = math.max(world.ceiling + JetFlight.OverCeiling, at.Y - 40 * dt)
	if there.Y > highest then
		there = Vector3.new(there.X, highest, there.Z)
	end
	state.frame = CFrame.lookAlong(there, look, frame.UpVector)
end

function JetFlight.Step(state: State, input: Input, world: World, dt: number)
	-- A slow device takes the same steps, only more of them at a time.
	local count = math.max(1, math.ceil(math.min(dt, 0.25) / LONGEST_STEP))
	local part = math.min(dt, 0.25) / count
	for _ = 1, count do
		step(state, input, world, part)
	end
end

return table.freeze(JetFlight)
