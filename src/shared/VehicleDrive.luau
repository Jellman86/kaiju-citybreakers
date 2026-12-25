--!strict

-- How every vehicle a player can drive moves. The player's own device runs this
-- each frame, so steering answers at once and stays smooth whatever its frame rate;
-- it then tells the server where the vehicle went. The server never takes that on
-- trust: `Check` gives back the furthest point it is prepared to believe.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

export type Kind = "Gunship" | "Tank" | "Buggy" | "Copter"
export type Spec = { kind: Kind, speed: number }
export type State = { position: Vector3, yaw: number, velocity: Vector3, speed: number }
export type Input = {
	throttle: number,
	steer: number,
	climb: number,
	-- For a gunship: where it should go and what it should face, in the world.
	move: Vector3,
	aim: Vector3,
}
-- How far a vehicle may still go on the player's word alone.
export type Allowance = { flat: number, up: number, at: number }

local HORIZONTAL = Vector3.new(1, 0, 1)
local LONGEST_STEP = 1 / 30
local GUNSHIP_BODY = 7
-- Sent back to a pilot the server disagrees with.
local SLACK = 1.35
-- The middle of the buggy's body above the street its wheels stand on.
-- What a message that comes a little early may have on loan, and how fast a vehicle
-- may go up and down on top of its speed.
local LOAN_FLAT = 3
local LOAN_UP = 6
local CLIMB_SPEED = 60
local BUGGY_CLEARANCE = 3
local BUGGY_TURN = math.rad(105)
local BUMPER_HEIGHT = 3.6
local COPTER_CLIMB = 40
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
	}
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
	local velocity = state.velocity:Lerp(wanted, 1 - math.exp(-dt * config.GunshipPlayerResponse))
	local step
	step, velocity = slide(state.position, velocity, dt, GUNSHIP_BODY, params)
	state.velocity = velocity
	state.position = holdHeight("Gunship", state.position + step, 30 * dt, params)
	local aim = input.aim * HORIZONTAL
	if aim.Magnitude > 0.05 then
		local most = math.rad(config.GunshipPlayerTurnDegrees) * dt
		local difference = (VehicleDrive.YawOf(aim) - state.yaw + math.pi) % (math.pi * 2) - math.pi
		state.yaw += math.clamp(difference, -most, most)
	end
end

local function stepCopter(spec: Spec, state: State, input: Input, dt: number, params: RaycastParams)
	-- Gathers pace over about half a second instead of snapping to full speed.
	local change = spec.speed * 2.2 * dt
	state.speed += math.clamp(input.throttle * spec.speed - state.speed, -change, change)
	state.yaw -= BUGGY_TURN * input.steer * dt
	local look = CFrame.Angles(0, state.yaw, 0).LookVector
	local velocity = look * state.speed
	local step, _, blocked = slide(state.position, velocity, dt, 6, params)
	local climb = input.climb
	if blocked then
		-- Holding forward into a building climbs over it, so nobody has to juggle
		-- two controls to cross a city.
		climb = math.max(climb, 1)
		state.speed *= math.exp(-dt * 6)
	end
	local position = state.position + step + Vector3.new(0, climb * COPTER_CLIMB * dt, 0)
	state.position = holdHeight("Copter", position, 30 * dt, params)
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
	local change = spec.speed * (if tank then 3 else 1.6) * dt
	state.speed += math.clamp(input.throttle * top - state.speed, -change, change)
	local turn: number
	if tank then
		-- Tracks turn it on the spot, and swap sides when it backs up.
		turn = math.rad(Config.Factories.TankPlayerTurnSpeedDegrees)
			* input.steer
			* (if input.throttle < -0.05 then -1 else 1)
	else
		-- Wheels only turn it while they are rolling.
		turn = BUGGY_TURN * input.steer * math.clamp(state.speed / (spec.speed * 0.35), -1, 1)
	end
	state.yaw -= turn * dt
	local look = CFrame.Angles(0, state.yaw, 0).LookVector
	local travel = look * state.speed * dt
	if travel.Magnitude < 0.001 then
		return
	end
	local ahead = Workspace:Raycast(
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
			return
		end
	end
	local stand = standAt(spec.kind, state.position + travel, params)
	-- Water, a drop into nothing, or too steep to climb.
	if not stand or stand.Y - state.position.Y > travel.Magnitude * 1.6 + 1.2 then
		state.speed = 0
		return
	end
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
	local offset = to - from
	local flat, up = (offset * HORIZONTAL).Magnitude, math.abs(offset.Y)
	if flat > allowance.flat + LOAN_FLAT or up > allowance.up + LOAN_UP then
		return nil
	end
	if WorldPlan.KeepInside(to) ~= to and (WorldPlan.KeepInside(to) - to).Magnitude > 2 then
		return nil
	end
	if flat > 0.5 then
		local lift = if VehicleDrive.Flies(spec.kind) then Vector3.zero else bumperOf(spec.kind)
		local wall = Workspace:Raycast(from + lift, offset, params)
		if wall and wall.Normal.Y < 0.6 then
			return nil
		end
	end
	-- What was lent has to be earned back, or every message would bring a little more.
	allowance.flat -= flat
	allowance.up -= up
	if VehicleDrive.Flies(spec.kind) then
		local held = holdHeight(spec.kind, to, 0, params)
		return if math.abs(held.Y - to.Y) > 25 then nil else to
	end
	return standAt(spec.kind, to, params)
end

return table.freeze(VehicleDrive)
