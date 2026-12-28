--!strict

-- Moves the vehicles nobody is driving. Tanks keep to the roads and leave them
-- only in open country; aircraft fly straight, over whatever is in the way, and
-- circle what they are sent to.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local RoadNavigator = require(script.Parent.RoadNavigator)
local UnitTactics = require(script.Parent.UnitTactics)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local HORIZONTAL = Vector3.new(1, 0, 1)
local ARRIVE = 12
local REPLAN_DISTANCE = 90
local REPLAN_SECONDS = 2.5
local TURN_RATE = math.rad(140)
local STEEPEST = 0.62
-- How close behind another tank one of them waits.
local FOLLOW_GAP = 30
-- A tank is 17 studs wide and 24 long. No step brings two closer than the first
-- of these, and tanks that have stopped shuffle apart to the second.
local BODY = 17.5
local PARKED_GAP = 25
local SHUFFLE_SPEED = 9
local SHUFFLE_CLEARANCE = 11
-- Nose to nose at a junction neither can move, so in the end they squeeze by.
local GIVE_UP_SECONDS = 6
local CLIMB_RATE = 42
local LOOK_AHEAD = 50
local DRIFT_RATE = 2.2

export type Pilot = {
	model: Model,
	speed: number,
	-- How an aircraft is really moving over the ground.
	drift: Vector3,
	-- Offset from the middle of the road, so a column does not drive in one line.
	lane: number,
	route: { Vector3 },
	routeIndex: number,
	routeGoal: Vector3?,
	routeAt: number,
	-- When it started waiting behind another tank, and until when it is passing one.
	queuedAt: number?,
	passUntil: number,
	-- Since when another tank has kept it from moving at all.
	stuckAt: number?,
	orbit: number,
}

export type Flight = {
	center: Vector3,
	radius: number,
	clearance: number,
	-- What the nose points at. Along the flight path when nil.
	face: Vector3?,
}

local UnitPilot = {}

local function flat(vector: Vector3): Vector3
	return vector * HORIZONTAL
end

function UnitPilot.new(model: Model, speed: number, sequence: number): Pilot
	return {
		model = model,
		speed = speed,
		drift = Vector3.zero,
		-- Far enough out for two to pass on the narrowest street.
		lane = 9 + sequence % 3,
		route = {},
		routeIndex = 1,
		routeGoal = nil,
		routeAt = -math.huge,
		queuedAt = nil,
		passUntil = -math.huge,
		stuckAt = nil,
		-- The golden angle keeps any number of aircraft spread round the circle.
		orbit = sequence * 2.4,
	}
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.IgnoreWater = false
local bridges: Instance? = nil

local function groundAt(position: Vector3): RaycastResult?
	if not bridges or not bridges.Parent then
		local world = Workspace:FindFirstChild(Config.Prototype.WorldName)
		bridges = if world then world:FindFirstChild("Bridges") else nil
		groundParams.FilterDescendantsInstances = if bridges
			then { Workspace.Terrain, bridges }
			else { Workspace.Terrain }
	end
	return Workspace:Raycast(position + Vector3.new(0, 24, 0), Vector3.new(0, -90, 0), groundParams)
end

-- The same spot with a tank's tracks on the ground.
function UnitPilot.Seat(frame: CFrame): CFrame
	local ground = groundAt(frame.Position)
	local height = if ground then ground.Position.Y else frame.Position.Y
	return frame.Rotation
		+ Vector3.new(
			frame.Position.X,
			height + Config.Factories.TankDriverGroundClearance,
			frame.Position.Z
		)
end

local function turnTowards(current: CFrame, direction: Vector3, dt: number): Vector3
	local look = flat(current.LookVector)
	look = if look.Magnitude > 0.01 then look.Unit else direction
	local angle = math.atan2(look:Cross(direction).Y, look:Dot(direction))
	local turn = math.clamp(angle, -TURN_RATE * dt, TURN_RATE * dt)
	return CFrame.Angles(0, turn, 0):VectorToWorldSpace(look)
end

local function positionsOf(others: { Model }, own: Model): { Vector3 }
	local positions = {}
	for _, other in others do
		if other ~= own then
			table.insert(positions, other:GetPivot().Position)
		end
	end
	return positions
end

-- True when another ground vehicle is just ahead and going the same way.
local function isQueued(
	position: Vector3,
	direction: Vector3,
	others: { Model },
	own: Model
): boolean
	for _, other in others do
		if other ~= own then
			local offset = flat(other:GetPivot().Position - position)
			if
				offset.Magnitude < FOLLOW_GAP
				and offset.Magnitude > 0.1
				and offset.Unit:Dot(direction) > 0.75
				and flat(other:GetPivot().LookVector):Dot(direction) > 0
			then
				return true
			end
		end
	end
	return false
end

-- Drives towards the goal and stops `standoff` studs short of it. Returns true
-- once it has got as near as it can.
function UnitPilot.Drive(
	pilot: Pilot,
	goal: Vector3,
	standoff: number,
	others: { Model },
	dt: number,
	now: number
): boolean
	local current = pilot.model:GetPivot()
	local position = current.Position
	if flat(goal - position).Magnitude <= standoff then
		return true
	end
	local planned = pilot.routeGoal
	if
		not planned
		or (
			flat(goal - planned).Magnitude > REPLAN_DISTANCE
			and now - pilot.routeAt > REPLAN_SECONDS
		)
	then
		pilot.route = RoadNavigator.Route(position, goal)
		pilot.routeIndex = 1
		pilot.routeGoal = goal
		pilot.routeAt = now
	end

	local waypoint = pilot.route[pilot.routeIndex]
	local target: Vector3
	if waypoint then
		local following = pilot.route[pilot.routeIndex + 1]
		local along = flat((following or waypoint) - (if following then waypoint else position))
		local side = if along.Magnitude > 1
			then along.Unit:Cross(Vector3.yAxis) * pilot.lane
			else Vector3.zero
		target = waypoint + side
		if flat(target - position).Magnitude <= ARRIVE then
			pilot.routeIndex += 1
			return false
		end
	elseif WorldPlan.IsOpenCountry(position, 0) then
		target = goal
	else
		-- The end of the road, and buildings on every side of it.
		return true
	end

	local offset = flat(target - position)
	local direction = offset.Unit
	local travelled = position + direction * math.min(offset.Magnitude, pilot.speed * dt)
	local passing = now < pilot.passUntil
	local clear =
		UnitTactics.StepIsClear(position, travelled, positionsOf(others, pilot.model), BODY)
	if clear then
		pilot.stuckAt = nil
	else
		local stuckAt = pilot.stuckAt or now
		pilot.stuckAt = stuckAt
		clear = now - stuckAt > GIVE_UP_SECONDS
	end
	if not clear or (not passing and isQueued(position, direction, others, pilot.model)) then
		local queuedAt = pilot.queuedAt or now
		pilot.queuedAt = queuedAt
		-- The one in front may have parked to shoot. Pull out onto the other side.
		if now - queuedAt > Config.Factories.TankQueueSeconds then
			pilot.lane = -pilot.lane
			pilot.passUntil = now + Config.Factories.TankPassSeconds
			pilot.queuedAt = nil
		end
		return false
	end
	pilot.queuedAt = nil
	local ground = groundAt(travelled)
	if not ground or ground.Material == Enum.Material.Water then
		return true
	elseif not waypoint and ground.Normal.Y < STEEPEST then
		return true
	end
	local seated = Vector3.new(
		travelled.X,
		ground.Position.Y + Config.Factories.TankDriverGroundClearance,
		travelled.Z
	)
	pilot.model:PivotTo(CFrame.lookAt(seated, seated + turnTowards(current, direction, dt)))
	return false
end

-- Sends the tank along a route chosen elsewhere. Drive follows it while the goal
-- it is given stays near the end of that route.
function UnitPilot.SetRoute(pilot: Pilot, route: { Vector3 }, now: number)
	pilot.route = route
	pilot.routeIndex = 1
	pilot.routeGoal = route[#route]
	pilot.routeAt = now
	-- Whoever is in the way gets driven round, not waited for.
	pilot.passUntil = now + Config.Factories.TankPassSeconds
	pilot.queuedAt = nil
end

local obstacleParams = RaycastParams.new()
obstacleParams.FilterType = Enum.RaycastFilterType.Exclude
obstacleParams.IgnoreWater = true

-- Turns a halted tank's hull toward `target`, and moves it only if it stopped too
-- close to another one.
function UnitPilot.Face(pilot: Pilot, target: Vector3, others: { Model }, dt: number)
	local current = pilot.model:GetPivot()
	local position = current.Position
	local toTarget = flat(target - position)
	local look = if toTarget.Magnitude > 0.5
		then turnTowards(current, toTarget.Unit, dt)
		else flat(current.LookVector).Unit
	local way = UnitTactics.WayToRoom(
		position,
		current.RightVector,
		positionsOf(others, pilot.model),
		PARKED_GAP
	)
	if way then
		local moved = position + way * SHUFFLE_SPEED * dt
		-- Only walls count: another tank in the way is what it is moving off.
		obstacleParams.FilterDescendantsInstances = others
		local blocked = Workspace:Raycast(
			position + Vector3.new(0, Config.Factories.TankDriverObstacleProbeHeight, 0),
			way * SHUFFLE_CLEARANCE,
			obstacleParams
		)
		local ground = groundAt(moved)
		if
			not (blocked and blocked.Normal.Y < 0.7)
			and ground
			and ground.Material ~= Enum.Material.Water
			and ground.Normal.Y >= STEEPEST
		then
			position = Vector3.new(
				moved.X,
				ground.Position.Y + Config.Factories.TankDriverGroundClearance,
				moved.Z
			)
		end
	end
	pilot.model:PivotTo(CFrame.lookAt(position, position + look))
end

-- Backs a tank toward `destination` while keeping its front pointed at `faceTarget`.
-- Stops cleanly at water, steep slopes or solid obstacles behind it.
function UnitPilot.Reverse(
	pilot: Pilot,
	destination: Vector3,
	faceTarget: Vector3,
	others: { Model },
	dt: number
): boolean
	local current = pilot.model:GetPivot()
	local position = current.Position
	local offset = flat(destination - position)
	local toFace = flat(faceTarget - position)
	local faceDir = if toFace.Magnitude > 0.5 then toFace.Unit else flat(current.LookVector).Unit
	local look = turnTowards(current, faceDir, dt)
	if offset.Magnitude <= 4 then
		pilot.model:PivotTo(CFrame.lookAt(position, position + look))
		return true
	end

	local direction = offset.Unit
	-- Avoid backing straight into another friendly tank.
	for _, other in others do
		if other ~= pilot.model then
			local gap = flat(other:GetPivot().Position - position)
			if
				gap.Magnitude < FOLLOW_GAP * 0.75
				and gap.Magnitude > 0.1
				and gap.Unit:Dot(direction) > 0.7
			then
				pilot.model:PivotTo(CFrame.lookAt(position, position + look))
				return false
			end
		end
	end

	local reverseSpeed = pilot.speed * Config.Factories.TankPlayerReverseSpeedMultiplier
	local step = math.min(offset.Magnitude, reverseSpeed * dt)
	local probeOrigin = position + Vector3.new(0, Config.Factories.TankDriverObstacleProbeHeight, 0)
	obstacleParams.FilterDescendantsInstances = { pilot.model }
	local blocked = Workspace:Raycast(
		probeOrigin,
		direction * (step + Config.Factories.TankDriverObstaclePadding + 3),
		obstacleParams
	)
	if blocked and blocked.Normal.Y < 0.7 then
		pilot.model:PivotTo(CFrame.lookAt(position, position + look))
		return true
	end

	local travelled = position + direction * step
	local ground = groundAt(travelled)
	if not ground or ground.Material == Enum.Material.Water or ground.Normal.Y < STEEPEST then
		pilot.model:PivotTo(CFrame.lookAt(position, position + look))
		return true
	end

	-- Clear any cached forward route so resuming forward travel replans cleanly.
	pilot.routeGoal = nil
	local seated = Vector3.new(
		travelled.X,
		ground.Position.Y + Config.Factories.TankDriverGroundClearance,
		travelled.Z
	)
	pilot.model:PivotTo(CFrame.lookAt(seated, seated + look))
	return false
end

local skyParams = RaycastParams.new()
skyParams.FilterType = Enum.RaycastFilterType.Exclude
skyParams.IgnoreWater = false

local function roofAt(position: Vector3): number
	local hit = Workspace:Raycast(
		Vector3.new(position.X, 900, position.Z),
		Vector3.new(0, -1000, 0),
		skyParams
	)
	return if hit then hit.Position.Y else 0
end

-- An aircraft leans into a new heading and glides out of the old one.
local function drifted(pilot: Pilot, offset: Vector3, dt: number): Vector3
	local distance = offset.Magnitude
	local wanted = if distance > 0.5
		then offset.Unit * math.min(pilot.speed, distance * 1.5)
		else Vector3.zero
	pilot.drift = pilot.drift:Lerp(wanted, 1 - math.exp(-dt * DRIFT_RATE))
	return pilot.drift * dt
end

-- Flies an aircraft smoothly toward `goal` at `clearance` above roofs and terrain.
-- Returns true once horizontally close enough to the waypoint.
function UnitPilot.FlyTo(
	pilot: Pilot,
	goal: Vector3,
	clearance: number,
	face: Vector3?,
	ignore: { Instance },
	dt: number
): boolean
	local current = pilot.model:GetPivot()
	local position = current.Position
	local offset = flat(goal - position)
	local arrived = offset.Magnitude <= ARRIVE
	local direction = if offset.Magnitude > 0.5 then offset.Unit else flat(current.LookVector).Unit
	local travelled = position + drifted(pilot, offset, dt)

	skyParams.FilterDescendantsInstances = ignore
	local floor = math.max(roofAt(travelled), roofAt(travelled + direction * LOOK_AHEAD))
	local height = floor + clearance
	local climbSpeed = if height > position.Y then CLIMB_RATE * 1.35 else CLIMB_RATE
	local climb = math.clamp(height - position.Y, -climbSpeed * dt, climbSpeed * dt)
	local at = Vector3.new(travelled.X, position.Y + climb, travelled.Z)
	local faceOffset = if face then flat(face - at) else direction
	local look =
		turnTowards(current, if faceOffset.Magnitude > 0.5 then faceOffset.Unit else direction, dt)
	pilot.model:PivotTo(CFrame.lookAt(at, at + look))
	return arrived
end

-- Flies to the circle round `center` and then along it.
function UnitPilot.Fly(pilot: Pilot, flight: Flight, ignore: { Instance }, dt: number)
	local current = pilot.model:GetPivot()
	local position = current.Position
	local fromCenter = flat(position - flight.center)
	local target: Vector3
	if fromCenter.Magnitude > flight.radius * 1.5 then
		-- Join the circle at this aircraft's own place on it.
		pilot.orbit = math.atan2(fromCenter.Z, fromCenter.X)
		target = flight.center + fromCenter.Unit * flight.radius
	else
		pilot.orbit += pilot.speed * 0.7 / flight.radius * dt
		target = flight.center
			+ Vector3.new(math.cos(pilot.orbit), 0, math.sin(pilot.orbit)) * flight.radius
	end
	local offset = flat(target - position)
	local direction = if offset.Magnitude > 0.5 then offset.Unit else flat(current.LookVector).Unit
	local travelled = position + drifted(pilot, offset, dt)

	skyParams.FilterDescendantsInstances = ignore
	local floor = math.max(roofAt(travelled), roofAt(travelled + direction * LOOK_AHEAD))
	local height = floor + flight.clearance
	local climb = math.clamp(height - position.Y, -CLIMB_RATE * dt, CLIMB_RATE * dt)
	local at = Vector3.new(travelled.X, position.Y + climb, travelled.Z)
	local face = if flight.face then flat(flight.face - at) else direction
	local look = turnTowards(current, if face.Magnitude > 0.5 then face.Unit else direction, dt)
	pilot.model:PivotTo(CFrame.lookAt(at, at + look))
end

return table.freeze(UnitPilot)
