--!strict

-- How every vehicle a player can drive moves. The player's own device runs this
-- each frame, so steering answers at once and stays smooth whatever its frame rate;
-- it then tells the server where the vehicle went. The server never takes that on
-- trust: `Check` gives back the furthest point it is prepared to believe.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

export type Kind = "Gunship" | "Tank" | "Buggy" | "Copter"
export type Spec = { kind: Kind, speed: number }
export type State = {
	position: Vector3,
	yaw: number,
	-- What something flying is really doing, whatever its stick says.
	velocity: Vector3,
	-- The same for wheels and tracks, along the way they roll. Theirs keeps the
	-- up and down of it in `velocity`.
	speed: number,
	-- The way a buggy is really going, which in a hard bend is not where it points.
	course: number,
	-- Off the ground, over the top of a rise.
	airborne: boolean,
	-- How fast it is coming round, in radians a second.
	turn: number,
	-- How long it has been flown for; the wind goes by it.
	clock: number,
	-- When a rover's thrusters last kicked, by the same clock.
	kickedAt: number,
}
export type Input = {
	throttle: number,
	steer: number,
	climb: number,
	-- For a gunship: where it should go and what it should face, in the world.
	move: Vector3,
	aim: Vector3,
	-- For a buggy: it is swinging right round to go back the way it came.
	comesRound: boolean?,
}
-- How far a vehicle may still go on the player's word alone.
export type Allowance = { flat: number, up: number, at: number }

local HORIZONTAL = Vector3.new(1, 0, 1)
local LONGEST_STEP = 1 / 30
local GUNSHIP_BODY = 7
-- Sent back to a pilot the server disagrees with.
local SLACK = 1.35
-- What a message that comes a little early may have on loan, and how fast a vehicle
-- may go up and down on top of its speed.
local LOAN_FLAT = 3
local LOAN_UP = 6
local CLIMB_SPEED = 60
-- The middle of the buggy's body above the street its wheels stand on.
local BUGGY_CLEARANCE = 3
local BUGGY_TURN = math.rad(112)
-- How soon the wheels, the tracks and a gunship's nose answer the stick.
local BUGGY_ANSWER = 9
local TANK_ANSWER = 7
local NOSE_ANSWER = 6
local WALL_TURN = math.rad(130)
-- How hard the tyres hold the road: gently, and at speed in a hard bend.
local GRIP = 11
local SLIDING_GRIP = 4.2
-- Over a crest, wheels leave the road; tracks barely do.
local FALL = 130
local BUGGY_LEAP = 42
local TANK_LEAP = 9
-- The furthest off the ground the server believes a buggy to be.
local AIRBORNE_LIMIT = 40
local MOON_AIRBORNE_LIMIT = 110
-- How far off the ground its thrusters still push, and how much of a climb goes into it.
local KICK_REACH = 9
local KICK_OFF_RAMP = 0.6
local BUMPER_HEIGHT = 3.6
local COPTER_CLIMB = 40
-- Climbing over a building it was flown into.
local COPTER_HOP = 8
local COPTER_FLOOR = 10
local COPTER_CEILING = 150

local VehicleDrive = {}

VehicleDrive.ResetAttribute = "DriveReset"
VehicleDrive.BuggySpeed = 78
VehicleDrive.BuggyClearance = BUGGY_CLEARANCE
VehicleDrive.CopterSpeed = 96
VehicleDrive.StillInput = table.freeze({
	throttle = 0,
	steer = 0,
	climb = 0,
	move = Vector3.zero,
	aim = Vector3.zero,
}) :: Input

function VehicleDrive.YawOf(look: Vector3): number
	return math.atan2(-look.X, -look.Z)
end

function VehicleDrive.Begin(frame: CFrame): State
	return {
		position = frame.Position,
		yaw = VehicleDrive.YawOf(frame.LookVector),
		velocity = Vector3.zero,
		speed = 0,
		course = VehicleDrive.YawOf(frame.LookVector),
		airborne = false,
		turn = 0,
		clock = 0,
		kickedAt = -math.huge,
	}
end

local function angleBetween(from: number, to: number): number
	return (to - from + math.pi) % (math.pi * 2) - math.pi
end

local function headed(yaw: number): Vector3
	return Vector3.new(-math.sin(yaw), 0, -math.cos(yaw))
end

-- The wind, or under the sea the current: it leans on whatever is flying and lets go
-- again. Every push is paid back, so a craft left to hover sways about one spot, and
-- never by more than a few studs.
function VehicleDrive.Gust(clock: number): Vector3
	return Vector3.new(
		4.2 * math.sin(0.9 * clock) + 2.6 * math.sin(2.3 * clock + 1.1),
		1.5 * math.sin(1.3 * clock + 0.7) + 1.1 * math.sin(2.9 * clock),
		3.8 * math.sin(0.7 * clock + 2) + 2.4 * math.sin(1.9 * clock + 0.4)
	)
end

-- An engine changes how fast something goes; it does not decide it. Pushed, it
-- gathers pace; let go, it glides on; pushed the other way, it brakes.
local function carry(velocity: Vector3, wanted: Vector3, push: number, dt: number): Vector3
	local config = Config.Factories
	local pace = config.FlightCoast
		+ (config.FlightThrust - config.FlightCoast) * math.clamp(push, 0, 1)
	local flat = (velocity * HORIZONTAL):Lerp(wanted * HORIZONTAL, 1 - math.exp(-dt * pace))
	local lift = 1 - math.exp(-dt * config.FlightLift)
	return flat + Vector3.yAxis * (velocity.Y + (wanted.Y - velocity.Y) * lift)
end

function VehicleDrive.Frame(state: State): CFrame
	return CFrame.new(state.position) * CFrame.Angles(0, state.yaw, 0)
end

function VehicleDrive.Params(ignored: { Instance }): RaycastParams
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignored
	params.IgnoreWater = false
	return params
end

function VehicleDrive.Flies(kind: Kind): boolean
	return kind == "Gunship" or kind == "Copter"
end

function VehicleDrive.TopSpeed(spec: Spec): number
	return if spec.kind == "Gunship"
		then spec.speed * Config.Factories.GunshipPlayerSpeedMultiplier
		else spec.speed
end

local function floorAndCeiling(kind: Kind): (number, number)
	if kind == "Gunship" then
		return Config.Factories.GunshipPlayerFloor, Config.Factories.GunshipPlayerCeiling
	end
	return COPTER_FLOOR, COPTER_CEILING
end

local function groundUnder(position: Vector3, params: RaycastParams): number?
	local below = Workspace:Raycast(position, Vector3.new(0, -900, 0), params)
	return if below then below.Position.Y else nil
end

-- Keeps something flying off the ground and within reach of what it is fighting.
local function holdHeight(
	kind: Kind,
	position: Vector3,
	sink: number,
	params: RaycastParams
): Vector3
	local floor, ceiling = floorAndCeiling(kind)
	local ground = groundUnder(position + Vector3.new(0, 4, 0), params)
	if not ground then
		return position
	end
	local height = math.max(position.Y, ground + floor)
	if height > ground + ceiling then
		-- Leaving a rooftop behind, it settles rather than drops.
		height = math.max(ground + ceiling, position.Y - sink)
	end
	return Vector3.new(position.X, height, position.Z)
end

-- The part of a move that is not into a wall, and whether anything was in the way.
local function slide(
	from: Vector3,
	velocity: Vector3,
	dt: number,
	radius: number,
	params: RaycastParams
): (Vector3, Vector3, boolean)
	local step = velocity * dt
	if step.Magnitude < 0.02 then
		return step, velocity, false
	end
	local hit = Workspace:Spherecast(from, radius, step.Unit * (step.Magnitude + 2), params)
	if not hit then
		return step, velocity, false
	end
	local into = velocity:Dot(hit.Normal)
	if into < 0 then
		velocity -= hit.Normal * into * 1.15
		step = velocity * dt
	end
	if step.Magnitude > 0.02 and Workspace:Raycast(from, step + step.Unit * radius, params) then
		return Vector3.zero, velocity * 0.3, true
	end
	return step, velocity, true
end

-- Puts it down at `position`, or as near to that as the ground and the ceiling let
-- it. What they stop no longer counts as climbing or sinking.
local function settle(
	kind: Kind,
	state: State,
	position: Vector3,
	dt: number,
	params: RaycastParams
)
	local held = holdHeight(kind, position, 30 * dt, params)
	local moved = held.Y - position.Y
	if moved * state.velocity.Y < 0 then
		state.velocity *= HORIZONTAL
	end
	state.position = held
end

local function stepGunship(
	spec: Spec,
	state: State,
	input: Input,
	dt: number,
	params: RaycastParams
)
	local config = Config.Factories
	local move = input.move
	local wanted = move * HORIZONTAL * VehicleDrive.TopSpeed(spec)
		+ Vector3.yAxis * (move.Y * config.GunshipPlayerClimbSpeed)
	local gust = VehicleDrive.Gust(state.clock)
	local velocity = carry(state.velocity, wanted, (move * HORIZONTAL).Magnitude, dt)
	local step, blocked
	step, velocity, blocked = slide(state.position, velocity + gust, dt, GUNSHIP_BODY, params)
	state.velocity = velocity - gust
	if blocked and (move * HORIZONTAL).Magnitude > 0.3 and move.Y > -0.1 then
		-- Pushed on into a building, it lifts over it.
		local lift = state.velocity.Y
		lift += (math.max(lift, config.GunshipPlayerClimbSpeed) - lift) * (1 - math.exp(
			-dt * COPTER_HOP
		))
		state.velocity = state.velocity * HORIZONTAL + Vector3.yAxis * lift
		step += Vector3.yAxis * math.max(0, lift * dt - step.Y)
	end
	settle("Gunship", state, state.position + step, dt, params)
	local aim = input.aim * HORIZONTAL
	if aim.Magnitude > 0.05 then
		local most = math.rad(config.GunshipPlayerTurnDegrees) * dt
		-- It eases on to where it was pointed instead of stopping there with a jerk.
		local difference = angleBetween(state.yaw, VehicleDrive.YawOf(aim))
		state.yaw += math.clamp(difference * (1 - math.exp(-dt * NOSE_ANSWER)), -most, most)
	end
end

local function stepCopter(spec: Spec, state: State, input: Input, dt: number, params: RaycastParams)
	-- The nose comes round at once; the rest of it swings wide and follows.
	state.turn += (BUGGY_TURN * input.steer - state.turn) * (1 - math.exp(-dt * 7))
	state.yaw -= state.turn * dt
	local look = CFrame.Angles(0, state.yaw, 0).LookVector
	local wanted = look * (input.throttle * spec.speed)
		+ Vector3.yAxis * (input.climb * COPTER_CLIMB)
	local gust = VehicleDrive.Gust(state.clock)
	local velocity = carry(state.velocity, wanted, math.abs(input.throttle), dt)
	local flat = (velocity + gust) * HORIZONTAL
	local step, slid, blocked = slide(state.position, flat, dt, 6, params)
	local lift = velocity.Y
	if blocked then
		-- Holding forward into a building climbs over it, so nobody has to juggle
		-- two controls to cross a city.
		lift += (math.max(lift, COPTER_CLIMB) - lift) * (1 - math.exp(-dt * COPTER_HOP))
		slid *= math.exp(-dt * 6)
	end
	state.velocity = (slid - gust) * HORIZONTAL + Vector3.yAxis * lift
	step = step * HORIZONTAL + Vector3.yAxis * ((lift + gust.Y) * dt)
	settle("Copter", state, state.position + step, dt, params)
end

local function clearanceOf(kind: Kind): number
	return if kind == "Tank" then Config.Factories.TankDriverGroundClearance else BUGGY_CLEARANCE
end

-- From the middle of a vehicle to the height at which walls are felt for.
local function bumperOf(kind: Kind): Vector3
	return Vector3.new(0, BUMPER_HEIGHT - clearanceOf(kind), 0)
end

-- Where the wheels or tracks would stand at this spot, if they can stand there.
local function standAt(kind: Kind, position: Vector3, params: RaycastParams): Vector3?
	local clearance = clearanceOf(kind)
	-- From just above it, so a street never snaps to a roof.
	local ground = Workspace:Raycast(
		position + Vector3.new(0, 9 - clearance, 0),
		Vector3.new(0, -400, 0),
		params
	)
	if not ground or ground.Material == Enum.Material.Water or ground.Position.Y < 0.5 then
		return nil
	end
	return Vector3.new(position.X, ground.Position.Y + clearance, position.Z)
end

local function stepGround(spec: Spec, state: State, input: Input, dt: number, params: RaycastParams)
	local tank = spec.kind == "Tank"
	local top = spec.speed
		* (
			if tank and input.throttle < 0
				then Config.Factories.TankPlayerReverseSpeedMultiplier
				else 1
		)
	-- Tonnes of it: it gathers way, rolls on when it is let go, and brakes hardest
	-- when it is pushed the other way.
	local rate = if input.throttle * state.speed < 0
		then (if tank then 2.6 else 2.4)
		elseif math.abs(input.throttle) < 0.05 then (if tank then 1.7 else 0.9)
		else (if tank then 1.5 else 1.3)
	local change = spec.speed * rate * dt
	state.speed += math.clamp(input.throttle * top - state.speed, -change, change)
	local wanted: number
	if tank then
		-- Tracks turn it on the spot, and swap sides when it backs up.
		wanted = math.rad(Config.Factories.TankPlayerTurnSpeedDegrees)
			* input.steer
			* (if input.throttle < -0.05 then -1 else 1)
	else
		-- Wheels only turn it while they are rolling, unless it is swinging right round:
		-- then they spin, so that it needs no more room than a street and never sits with
		-- its nose to a wall.
		wanted = BUGGY_TURN
			* input.steer
			* (if input.comesRound then 1 else math.clamp(state.speed / (spec.speed * 0.35), -1, 1))
	end
	local answer = if tank then TANK_ANSWER else BUGGY_ANSWER
	-- In the air there is nothing to steer against.
	state.turn += (wanted - state.turn) * (1 - math.exp(
		-dt * (if state.airborne then 1 else answer)
	))
	state.yaw -= state.turn * dt
	local pace = math.abs(state.speed) / spec.speed
	if tank or pace < 0.05 then
		state.course = state.yaw
	elseif not state.airborne then
		-- Thrown into a bend at speed it slides wide before the tyres bite.
		local bend = math.clamp(math.abs(state.turn) / BUGGY_TURN * pace * 1.4 - 0.4, 0, 1)
		local slip = angleBetween(state.course, state.yaw)
		state.course += slip * (1 - math.exp(-dt * (GRIP + (SLIDING_GRIP - GRIP) * bend)))
		state.speed *= 1 - math.min(1, math.abs(math.sin(slip)) * dt * 0.7)
	end
	-- On the moon a rover's thrusters throw it up, also when it stands still or is up
	-- against a ledge.
	local kick = if tank or input.climb < 0.5 then nil else MoonRules.KickAt(state.position)
	if kick and state.airborne then
		-- Every bump lifts the wheels up there. A kick just off one still counts.
		local under = standAt(spec.kind, state.position, params)
		if not under or state.position.Y - under.Y > KICK_REACH then
			kick = nil
		end
	end
	if kick and state.clock - state.kickedAt > MoonRules.RoverRest then
		state.kickedAt = state.clock
		-- Off a ramp or the rim of a crater it goes higher still.
		state.velocity = Vector3.yAxis * (kick + math.max(state.velocity.Y, 0) * KICK_OFF_RAMP)
		state.airborne = true
	end
	local travel = headed(state.course) * state.speed * dt
	if travel.Magnitude < 0.001 and not state.airborne then
		return
	end
	local ahead = if travel.Magnitude < 0.001
		then nil
		else Workspace:Raycast(
			state.position + bumperOf(spec.kind),
			travel.Unit * (travel.Magnitude + 9),
			params
		)
	if ahead and ahead.Normal.Y < 0.6 then
		-- Scrape along the wall instead of stopping dead, and let the driver steer
		-- out of it.
		local wall = (ahead.Normal * HORIZONTAL).Unit
		local along = travel - wall * travel:Dot(wall)
		state.speed *= math.exp(-dt * 5 * (1 - along.Magnitude / travel.Magnitude))
		if math.abs(input.steer) < 0.3 and input.throttle > 0.1 then
			-- Nose first against it, it comes round by itself to whichever side is
			-- nearer, so nobody is ever stuck pushing at a building.
			local look = headed(state.yaw)
			local side = if look:Cross(Vector3.yAxis):Dot(wall) >= 0 then 1 else -1
			state.yaw -= side * WALL_TURN * math.max(0, -look:Dot(wall)) * dt
		end
		if ahead.Distance < 5 then
			along += wall * 6 * dt
		end
		travel = along
		if
			travel.Magnitude < 0.001
			or Workspace:Raycast(
				state.position + bumperOf(spec.kind),
				travel.Unit * (travel.Magnitude + 5),
				params
			)
		then
			if not state.airborne then
				return
			end
			-- It goes on rising or falling along the wall.
			travel = Vector3.zero
		end
	end
	local stand = standAt(spec.kind, state.position + travel, params)
	local steep = stand and stand.Y - state.position.Y > travel.Magnitude * 1.6 + 1.2
	if state.airborne and (not stand or steep) then
		-- Not high enough to get over it yet, or never.
		travel = Vector3.zero
		stand = standAt(spec.kind, state.position, params)
		steep = false
	end
	-- Water, a drop into nothing, or too steep to climb.
	if not stand or steep then
		state.speed = 0
		state.velocity = Vector3.zero
		if state.airborne then
			-- Never left hanging against a cliff.
			local under = standAt(spec.kind, state.position, params)
			state.position = under or state.position
			state.airborne = false
		end
		return
	end
	-- It keeps the climb it had, so it flies on where the ground drops away.
	-- On the moon it falls slower.
	local climb = state.velocity.Y - FALL * MoonRules.PullAt(state.position) * dt
	local height = state.position.Y + climb * dt
	-- Thrown up, it is off the ground from the first moment, however short that is and
	-- however steeply the ground rises with it.
	if climb > 0 and state.clock - state.kickedAt < 0.25 then
		height = math.max(height, stand.Y + 0.7)
	end
	state.airborne = height > stand.Y + 0.6
	if state.airborne then
		state.velocity = Vector3.yAxis * climb
		state.position = Vector3.new(stand.X, height, stand.Z)
		return
	end
	-- A kerb is a bump, not a ramp: only a steady rise throws it.
	local rise = (stand.Y - state.position.Y) / dt
	local steady = state.velocity.Y + (rise - state.velocity.Y) * (1 - math.exp(-dt * 9))
	state.velocity = Vector3.yAxis * math.clamp(steady, -60, if tank then TANK_LEAP else BUGGY_LEAP)
	state.position = stand
end

function VehicleDrive.Step(
	spec: Spec,
	state: State,
	input: Input,
	dt: number,
	params: RaycastParams
)
	-- A slow device takes several short steps instead of one that jumps a wall.
	local left = math.min(dt, 0.25)
	while left > 0.0005 do
		local step = math.min(left, LONGEST_STEP)
		left -= step
		state.clock += step
		if spec.kind == "Gunship" then
			stepGunship(spec, state, input, step, params)
		elseif spec.kind == "Copter" then
			stepCopter(spec, state, input, step, params)
		else
			stepGround(spec, state, input, step, params)
		end
		state.position = WorldPlan.KeepInside(state.position)
	end
end

function VehicleDrive.NewAllowance(now: number): Allowance
	return { flat = 0, up = 0, at = now }
end

-- Whether the server believes a vehicle got from one place to another: no faster
-- than it can go, not through a wall, and still on or over the island. Returns the
-- place it accepts, or nil to leave the vehicle where it was.
function VehicleDrive.Check(
	spec: Spec,
	allowance: Allowance,
	from: Vector3,
	to: Vector3,
	now: number,
	params: RaycastParams
): Vector3?
	local top = VehicleDrive.TopSpeed(spec) * SLACK
	local elapsed = now - allowance.at
	allowance.at = now
	-- Saved up while messages are late, but never more than a second's worth.
	local climb = top + CLIMB_SPEED
	allowance.flat = math.min(allowance.flat + top * elapsed, top)
	allowance.up = math.min(allowance.up + climb * elapsed, climb)
	local flies = VehicleDrive.Flies(spec.kind)
	-- Off a crest a buggy is above the ground for a moment. The rest of the world is
	-- told where it is over; only where it can go over a house, on the moon or in a round of
	-- LOW GRAVITY, how high too.
	local stand = if flies then nil else standAt(spec.kind, to, params)
	if not flies then
		local limit = if MoonRules.PullAt(to) < 1 then MOON_AIRBORNE_LIMIT else AIRBORNE_LIMIT
		if not stand or to.Y - stand.Y > limit then
			return nil
		end
		-- Under a dome that keeps its weight a rover still has its thrusters.
		local hops = MoonRules.PullAt(to) < 1 or MoonRules.KickAt(to) ~= nil
		if spec.kind ~= "Buggy" or not hops or to.Y < stand.Y + 1 then
			to = stand
		end
	end
	local offset = to - from
	local flat, up = (offset * HORIZONTAL).Magnitude, math.abs(offset.Y)
	if flat > allowance.flat + LOAN_FLAT or up > allowance.up + LOAN_UP then
		return nil
	end
	if WorldPlan.KeepInside(to) ~= to and (WorldPlan.KeepInside(to) - to).Magnitude > 2 then
		return nil
	end
	if flat > 0.5 then
		local lift = if flies then Vector3.zero else bumperOf(spec.kind)
		local wall = Workspace:Raycast(from + lift, offset, params)
		if wall and wall.Normal.Y < 0.6 then
			return nil
		end
	end
	-- What was lent has to be earned back, or every message would bring a little more.
	allowance.flat -= flat
	allowance.up -= up
	if flies then
		local held = holdHeight(spec.kind, to, 0, params)
		return if math.abs(held.Y - to.Y) > 25 then nil else to
	end
	return to
end

return table.freeze(VehicleDrive)
