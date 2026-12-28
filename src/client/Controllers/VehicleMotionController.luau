--!strict

-- The server's updates reach a client only 20-30 times a second. This draws other
-- people's vehicles slightly in the past (Playback), blended between two updates, so
-- they glide at the client's own frame rate; the one this player drives is moved
-- here and now by PilotedVehicle. It also adds the parts nobody else needs to know
-- about: rotors and wheels turning, guns following their target, leaning into turns
-- and sitting on the slope of the ground.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local EngineRules = require(ReplicatedStorage.Shared.EngineRules)
local GrabVisual = require(script.Parent.Parent.Effects.GrabVisual)
local InView = require(script.Parent.Parent.InView)
local JetVisual = require(script.Parent.Parent.Effects.JetVisual)
local LiftField = require(script.Parent.Parent.Effects.LiftField)
local PilotedVehicle = require(script.Parent.Parent.PilotedVehicle)
local Playback = require(ReplicatedStorage.Shared.Playback)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local ThrusterPuffs = require(script.Parent.Parent.Effects.ThrusterPuffs)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleAim = require(ReplicatedStorage.Shared.VehicleAim)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VehicleCrash = require(script.Parent.Parent.Effects.VehicleCrash)
local VehicleDrive = require(ReplicatedStorage.Shared.VehicleDrive)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

-- No news for this long means it was standing still, and that it set off so long before
-- there was some.
local PARKED_SECONDS = 0.3
local SET_OFF_SECONDS = 0.05
-- Enough of what the server said to go back as far as Playback ever does.
local MOST_SNAPSHOTS = 30
local WHEEL_RADIUS = 1.75
local MAX_WHEEL_STEER = math.rad(30)
local TELEPORT_DISTANCE = 60
-- A jet comes further than that between two late updates.
local JET_TELEPORT_DISTANCE = 170
local SETTLE_SECONDS = 0.6
local STILL_SECONDS = 3
local ROTOR_SPEED = 26
local DRAW_DISTANCE = 1400
-- A jet is fast enough to be seen to stutter from the other end of the island.
local JET_DRAW_DISTANCE = 4000
-- Past these, one on the ground is redrawn every second frame, and then every third.
local HALF_DISTANCE = 380
local SPARSE_DISTANCE = 800
-- Out of the picture, every third as well: nearer than this its shadow may still be in it.
local UNSEEN_DISTANCE = 70
-- The longest of them, wings and rotor and all, from its middle.
local REACH = 45
-- How often it looks which vehicles there are at all, besides whenever one comes or goes.
local LIST_SECONDS = 0.25
local MAX_PITCH = math.rad(20)
local MAX_BANK = math.rad(28)
-- How far something flying tips for its speed, for a change of speed, and for a turn.
local PITCH_FOR_PACE = math.rad(8) / 90
local TIP_FOR_PUSH = math.rad(15) / 90
local BANK_FOR_TURN = 0.16
-- What the wind does to the way it sits.
local DUST_COLOR = Color3.fromRGB(186, 172, 148)
local WIND_TIP = math.rad(1.7)
-- A tank's gun jumps back and the hull rocks when it fires.
local KICK_BACK = 2.4
local KICK_ROCK = math.rad(5)
local MAX_SLOPE = math.rad(32)
-- A car squats as it pulls away, dives as it brakes and rolls out of a bend.
local SQUAT_FOR_PUSH = math.rad(4) / 90
local ROLL_FOR_PUSH = math.rad(7) / 130
local MAX_SQUAT = math.rad(6)
local MAX_ROLL = math.rad(9)
-- Dust off the tracks and tyres.
local DUST_SECONDS = 0.13
local DUST_PACE = 30
local DUST_SEEN = 260
local WHEEL_LENGTH = 5
local WHEEL_WIDTH = 3.6
local GROUND_PROBE = 14
local PROBE_STEP = 1.5
-- How hard a rover must be going up for its thrusters to be what is doing it.
local ROVER_JUMP = 60
-- A helicopter that has not moved for this long has its engine off.
local ENGINE_IDLE_SECONDS = 1.5

-- What a part of a vehicle does besides going along with it.
local FIXED, SCREW, SIDE_ROTOR, ROTOR, WHEEL, STEERING, TURRET, BARREL = 0, 1, 2, 3, 4, 5, 6, 7

-- `at` is when it was there: by the server's clock if that says so, or else when it was heard.
type Snapshot = { at: number, frame: CFrame }
type Entry = {
	model: Model,
	root: BasePart,
	parts: { BasePart },
	offsets: { CFrame },
	-- Where this last put its root.
	written: CFrame,
	-- Time not yet drawn: one far away is not redrawn every frame.
	wait: number,
	-- Which frames are its own, so that they do not all fall on the same one.
	turn: number,
	kinds: { number },
	-- Those that go on turning while it stands still.
	turning: { number },
	hasWheels: boolean,
	-- Whether the rotor can be looked through; not known before the first time.
	isRotorClear: boolean?,
	wheelAngle: number,
	wheelSteer: number,
	-- A tank's gun, which follows its target by itself.
	turretIndex: number?,
	barrelIndex: number?,
	aim: Vector3?,
	flies: boolean,
	-- Drawn as the server flies it: its lean is part of its flying (AirWing).
	jet: JetVisual.Jet?,
	snapshots: { Snapshot },
	clock: Playback.Clock,
	-- Where the server has put it without having said when.
	untimed: CFrame?,
	rootIndex: number,
	drawn: CFrame,
	pitch: number,
	bank: number,
	slopePitch: number,
	slopeBank: number,
	-- Where the ground under it was last felt for.
	probedAt: CFrame?,
	lastChangeAt: number,
	-- How it has been moving over the ground, smoothed.
	flow: Vector3,
	-- Moon vehicles steer with puffs of gas.
	jets: { ThrusterPuffs.Jet },
	-- How it is being sped up, in its own directions, and how fast it is turning.
	push: Vector3,
	turnRate: number,
	turnPush: number,
	-- Its own place in the wind.
	sway: number,
	dustAt: number,
	-- Its middle above the ground it stands on.
	clearance: number,
	-- How far off the ground a Lift is holding it.
	lifted: number,
	-- Left of the last shot's kick, from 1 to 0, and which shot that was.
	kick: number,
	shot: number,
}

local VehicleMotionController = {}

local entries = {} :: { [Model]: Entry }
local rotorAngle = 0
local frameCount = 0
local turns = 0

-- When it was where it is, by the server's clock.
local function stampOf(model: Model): number?
	return tonumber(model:GetAttribute(VehicleContract.Attribute.At))
end

local function build(model: Model): Entry?
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local archetype = model:GetAttribute(VehicleContract.Attribute.Archetype)
	turns += 1
	local now = os.clock()
	local stamp = stampOf(model) or now
	local entry: Entry = {
		model = model,
		root = root,
		parts = {},
		offsets = {},
		written = root.CFrame,
		wait = 0,
		turn = turns,
		kinds = {},
		turning = {},
		hasWheels = false,
		isRotorClear = nil,
		wheelAngle = 0,
		wheelSteer = 0,
		turretIndex = nil,
		barrelIndex = nil,
		aim = nil,
		flies = VehicleContract.Flies(archetype),
		jet = if archetype == VehicleContract.Archetype.Jet
			then JetVisual.New(model, root)
			else nil,
		snapshots = { { at = stamp, frame = root.CFrame } },
		clock = Playback.New(stamp, now),
		untimed = nil,
		rootIndex = 0,
		drawn = root.CFrame,
		pitch = 0,
		bank = 0,
		slopePitch = 0,
		slopeBank = 0,
		probedAt = nil,
		lastChangeAt = now,
		flow = Vector3.zero,
		jets = ThrusterPuffs.Find(root),
		push = Vector3.zero,
		turnRate = 0,
		turnPush = 0,
		sway = math.random() * 40,
		dustAt = 0,
		clearance = if archetype == VehicleContract.Archetype.Tank
			then Config.Factories.TankDriverGroundClearance
			else VehicleDrive.BuggyClearance,
		lifted = 0,
		kick = 0,
		shot = tonumber(model:GetAttribute(VehicleContract.Attribute.AttackSequence)) or 0,
	}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Anchored then
			local index = #entry.parts + 1
			entry.parts[index] = part
			entry.offsets[index] = root.CFrame:ToObjectSpace(part.CFrame)
			local name = part.Name
			local kind = FIXED
			if name == "TailScrew" then
				kind = SCREW
			elseif name == "Rotor" then
				kind = ROTOR
			elseif name == "TailRotor" then
				kind = SIDE_ROTOR
			elseif name == "Wheel" or name == "SteeringWheel" then
				kind = if name == "Wheel" then WHEEL else STEERING
				entry.hasWheels = true
			elseif name == "Turret" then
				kind = TURRET
				entry.turretIndex = index
			elseif name == VehicleContract.Authoring.BarrelName then
				kind = BARREL
				entry.barrelIndex = index
			end
			entry.kinds[index] = kind
			if kind == ROTOR or kind == SIDE_ROTOR or kind == TURRET or kind == BARREL then
				table.insert(entry.turning, index)
			end
			if part == root then
				entry.rootIndex = index
			end
		end
	end
	return if entry.rootIndex > 0 then entry else nil
end

-- Anything that is not where this controller last put it was moved by the server.
local function readServer(entry: Entry, now: number)
	local root = entry.root.CFrame
	local heard = if root ~= entry.written then root else entry.untimed
	if not heard then
		return
	end
	local snapshots = entry.snapshots
	local newest = snapshots[#snapshots]
	local stamp = stampOf(entry.model) or now
	if stamp <= newest.at then
		-- The time comes by itself, and may be a frame later.
		entry.untimed = heard
		return
	end
	entry.untimed = nil
	local furthest = if entry.jet then JET_TELEPORT_DISTANCE else TELEPORT_DISTANCE
	if (heard.Position - newest.frame.Position).Magnitude > furthest then
		table.clear(snapshots)
		entry.drawn = heard
		entry.clock = Playback.New(stamp, now)
	elseif stamp - newest.at > PARKED_SECONDS then
		-- It was parked. Start the blend from now, not from when it stopped.
		table.insert(snapshots, { at = stamp - SET_OFF_SECONDS, frame = newest.frame })
		Playback.Rest(entry.clock, stamp, now)
	else
		Playback.Hear(entry.clock, stamp, now)
	end
	table.insert(snapshots, { at = stamp, frame = heard })
	entry.lastChangeAt = now
	while #snapshots > MOST_SNAPSHOTS do
		table.remove(snapshots, 1)
	end
end

local function sample(entry: Entry, at: number): CFrame
	local snapshots = entry.snapshots
	local newest, previous = snapshots[#snapshots], snapshots[#snapshots - 1]
	if at > newest.at and previous and entry.jet and stampOf(entry.model) then
		-- The news is late, but what flies does not stop for that.
		local way = (newest.frame.Position - previous.frame.Position)
			/ math.max(newest.at - previous.at, 1 / 240)
		return newest.frame + way * math.min(at - newest.at, Playback.Ahead)
	end
	for index = #snapshots, 2, -1 do
		local before = snapshots[index - 1]
		if before.at <= at then
			local after = snapshots[index]
			local span = math.max(after.at - before.at, 1 / 240)
			return before.frame:Lerp(after.frame, math.clamp((at - before.at) / span, 0, 1))
		end
	end
	return snapshots[1].frame
end

-- Wheels roll as far as the vehicle has gone, and the front ones turn into a bend.
local function rollWheels(entry: Entry, frame: CFrame, dt: number)
	if not entry.hasWheels then
		return
	end
	local rolled = -entry.drawn:PointToObjectSpace(frame.Position).Z
	local _, yaw = entry.drawn:ToObjectSpace(frame):ToOrientation()
	entry.wheelAngle = (entry.wheelAngle - rolled / WHEEL_RADIUS) % (math.pi * 2)
	local wanted = if math.abs(rolled) > 0.01
		then math.clamp(math.atan2(yaw * 9, rolled), -MAX_WHEEL_STEER, MAX_WHEEL_STEER)
		else 0
	if rolled < -0.01 then
		wanted = math.clamp(math.atan2(-yaw * 9, -rolled), -MAX_WHEEL_STEER, MAX_WHEEL_STEER)
	end
	entry.wheelSteer += (wanted - entry.wheelSteer) * (1 - math.exp(-dt * 10))
end

-- Where a tank's turret and barrel belong, swinging smoothly after the target.
local function aimGun(entry: Entry, frame: CFrame, dt: number): (CFrame?, CFrame?)
	local turretIndex, barrelIndex = entry.turretIndex, entry.barrelIndex
	local target = entry.model:GetAttribute(VehicleContract.Attribute.AimTargetPosition)
	if not turretIndex or not barrelIndex or typeof(target) ~= "Vector3" then
		return nil, nil
	end
	local seat = frame * entry.offsets[turretIndex].Position
	local offset = target - seat
	if offset.Magnitude < 1 then
		return nil, nil
	end
	local wanted = VehicleAim.Direction(seat, target)
	local aim = (entry.aim or frame.LookVector):Lerp(wanted, 1 - math.exp(-dt * 12))
	aim = if aim.Magnitude > 0.05 then aim.Unit else wanted
	entry.aim = aim
	local turret, barrel =
		VehicleAim.Pose(seat, entry.parts[turretIndex].Size, entry.parts[barrelIndex].Size, aim)
	return turret, barrel * CFrame.new(0, 0, entry.kick * KICK_BACK)
end

-- Every new shot is one more on the count the server keeps.
local function recoil(entry: Entry, frame: CFrame, dt: number): CFrame
	if not entry.turretIndex then
		return frame
	end
	local shot = tonumber(entry.model:GetAttribute(VehicleContract.Attribute.AttackSequence)) or 0
	if shot ~= entry.shot then
		entry.shot = shot
		entry.kick = 1
	end
	entry.kick *= math.exp(-dt * 6)
	if entry.kick < 0.01 then
		return frame
	end
	-- Back on its tracks, away from wherever the gun points.
	local aim = frame:VectorToObjectSpace(entry.aim or frame.LookVector)
	local rock = entry.kick * KICK_ROCK
	return frame * CFrame.Angles(-aim.Z * rock, 0, aim.X * rock)
end

local function lean(entry: Entry, frame: CFrame, dt: number): CFrame
	-- It tips into the way it is pushed: nose down to pick up speed, nose up to lose
	-- it, over on one side to slide or to come round.
	local travelled = (frame.Position - entry.drawn.Position) / dt
	local before = entry.flow
	entry.flow = before:Lerp(travelled, 1 - math.exp(-dt * 8))
	local pace = frame:VectorToObjectSpace(entry.flow)
	local push = frame:VectorToObjectSpace((entry.flow - before) / dt)
	entry.push = push
	local _, yaw = entry.drawn:ToObjectSpace(frame):ToOrientation()
	local pitch = pace.Z * PITCH_FOR_PACE + push.Z * TIP_FOR_PUSH
	local bank = -pace.X * PITCH_FOR_PACE - push.X * TIP_FOR_PUSH + yaw / dt * BANK_FOR_TURN
	local blend = 1 - math.exp(-dt * 4)
	entry.pitch += (math.clamp(pitch, -MAX_PITCH, MAX_PITCH) - entry.pitch) * blend
	entry.bank += (math.clamp(bank, -MAX_BANK, MAX_BANK) - entry.bank) * blend
	local at = os.clock() + entry.sway
	-- With its engine off it sits still, and on the moon there is no wind.
	local windy = if #entry.jets == 0
			and os.clock() - entry.lastChangeAt < ENGINE_IDLE_SECONDS
		then WIND_TIP
		else 0
	return frame
		* CFrame.Angles(
			entry.pitch + windy * (math.sin(at * 1.3) * 0.7 + math.sin(at * 2.9) * 0.3),
			0,
			entry.bank + windy * (math.sin(at * 0.9 + 1) + math.sin(at * 2.3) * 0.4)
		)
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { Workspace.Terrain }

local function groundHeight(point: Vector3): number?
	local hit = Workspace:Raycast(
		point + Vector3.new(0, GROUND_PROBE, 0),
		Vector3.new(0, -GROUND_PROBE * 2, 0),
		groundParams
	)
	return if hit then hit.Position.Y else nil
end

-- The server keeps wheeled vehicles level; the land under them is not.
local function settleOnGround(entry: Entry, frame: CFrame, dt: number): CFrame
	-- The slope only changes as the vehicle moves over it.
	local probed = entry.probedAt
	if
		not probed
		or (probed.Position - frame.Position).Magnitude > PROBE_STEP
		or probed.LookVector:Dot(frame.LookVector) < 0.98
	then
		entry.probedAt = frame
		local front = groundHeight((frame * CFrame.new(0, 0, -WHEEL_LENGTH)).Position)
		local back = groundHeight((frame * CFrame.new(0, 0, WHEEL_LENGTH)).Position)
		local left = groundHeight((frame * CFrame.new(-WHEEL_WIDTH, 0, 0)).Position)
		local right = groundHeight((frame * CFrame.new(WHEEL_WIDTH, 0, 0)).Position)
		entry.slopePitch = if front and back
			then math.clamp(math.atan2(front - back, WHEEL_LENGTH * 2), -MAX_SLOPE, MAX_SLOPE)
			else 0
		entry.slopeBank = if left and right
			then math.clamp(math.atan2(right - left, WHEEL_WIDTH * 2), -MAX_SLOPE, MAX_SLOPE)
			else 0
	end
	local before = entry.flow
	entry.flow = before:Lerp((frame.Position - entry.drawn.Position) / dt, 1 - math.exp(-dt * 10))
	local push = frame:VectorToObjectSpace((entry.flow - before) / dt)
	entry.push = push
	local squat = math.clamp(-push.Z * SQUAT_FOR_PUSH, -MAX_SQUAT, MAX_SQUAT)
	local roll = math.clamp(push.X * ROLL_FOR_PUSH, -MAX_ROLL, MAX_ROLL)
	local blend = 1 - math.exp(-dt * 9)
	entry.pitch += (entry.slopePitch + squat - entry.pitch) * blend
	entry.bank += (entry.slopeBank + roll - entry.bank) * blend
	return frame * CFrame.Angles(entry.pitch, 0, entry.bank)
end

-- How fast it has been going lately.
local function velocityOf(entry: Entry): Vector3
	local snapshots = entry.snapshots
	local newest, before = snapshots[#snapshots], snapshots[math.max(1, #snapshots - 4)]
	local span = newest.at - before.at
	return if span > 0.02
		then (newest.frame.Position - before.frame.Position) / span
		else Vector3.zero
end

-- Kicked up behind anything rolling along, and thrown out wide by one that slides.
local function raiseDust(entry: Entry, now: number, driven: boolean)
	local flat = entry.flow * Vector3.new(1, 0, 1)
	if
		flat.Magnitude < DUST_PACE * (if entry.turretIndex then 0.5 else 1)
		or now < entry.dustAt
	then
		return
	end
	entry.dustAt = now + DUST_SECONDS
	if driven and PilotedVehicle.Airborne() then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - entry.drawn.Position).Magnitude > DUST_SEEN then
		return
	end
	local sliding = math.abs(entry.drawn:VectorToObjectSpace(flat.Unit).X)
	local behind = entry.drawn * CFrame.new(0, 0.6 - entry.clearance, WHEEL_LENGTH)
	DustPool.Burst(behind, {
		count = if sliding > 0.18 then 5 else 2,
		size = if entry.turretIndex then 6 else 3.6 + sliding * 6,
		speed = 7,
		lifetime = 0.75,
		color = DUST_COLOR,
		area = Vector3.new(6, 0.4, 2),
		spread = 40,
		opacity = 0.32 + math.min(0.25, sliding),
	})
end

-- A rover only fires its thrusters to jump and to turn in the air; its wheels do the rest.
local function steerWithGas(entry: Entry, level: CFrame, dt: number, now: number, driven: boolean)
	if #entry.jets == 0 then
		return
	end
	local _, yaw = entry.drawn:ToObjectSpace(level):ToOrientation()
	local before = entry.turnRate
	entry.turnRate += (yaw / dt - before) * (1 - math.exp(-dt * 9))
	entry.turnPush = (entry.turnRate - before) / dt
	local camera = Workspace.CurrentCamera
	local distance = if camera
		then (camera.CFrame.Position - level.Position).Magnitude
		else math.huge
	if entry.flies then
		local idle = now - entry.lastChangeAt > ENGINE_IDLE_SECONDS
		ThrusterPuffs.Step(entry.jets, entry.push, entry.turnPush, not idle, distance, now)
	elseif entry.push.Y > ROVER_JUMP and (not driven or PilotedVehicle.Airborne()) then
		ThrusterPuffs.Step(entry.jets, Vector3.yAxis * entry.push.Y, 0, false, distance, now)
	end
end

local moveParts = {} :: { BasePart }
local moveFrames = {} :: { CFrame }
local moveCount = 0

local function place(
	entry: Entry,
	index: number,
	frame: CFrame,
	turret: CFrame?,
	barrel: CFrame?,
	rolling: CFrame,
	steering: CFrame
)
	local kind, offset = entry.kinds[index], entry.offsets[index]
	local target
	if kind == SCREW then
		target = frame * offset * CFrame.Angles(0, 0, rotorAngle)
	elseif kind == SIDE_ROTOR then
		target = frame * offset * CFrame.Angles(rotorAngle, 0, 0)
	elseif kind == ROTOR then
		-- About its own shaft: a submarine's screw lies on its back.
		target = frame * offset * CFrame.Angles(0, rotorAngle, 0)
	elseif kind == WHEEL or kind == STEERING then
		target = frame
			* CFrame.new(offset.Position)
			* (if kind == STEERING then steering else rolling)
			* offset.Rotation
	elseif kind == TURRET and turret then
		target = turret
	elseif kind == BARREL and barrel then
		target = barrel
	else
		target = frame * offset
	end
	moveCount += 1
	moveParts[moveCount] = entry.parts[index]
	moveFrames[moveCount] = target
end

local function draw(entry: Entry, dt: number, now: number)
	readServer(entry, now)
	local driven = PilotedVehicle.Step(entry.model, dt)
	-- In a kaiju's fist, thrown out of it, or on the way back down.
	local carried, share = GrabVisual.Step(entry.model, entry.drawn, now)
	local lifted = if carried then 0 else LiftField.HeightAt(entry.drawn.Position, entry.turn)
	-- Off the ground, or just back on it.
	local floats = lifted > 0 or entry.lifted > 0
	entry.lifted = lifted
	if driven or floats or carried then
		entry.lastChangeAt = now
	end
	if not entry.flies and not entry.turretIndex and now - entry.lastChangeAt > SETTLE_SECONDS then
		return
	end
	local at = Playback.At(entry.clock, now, dt)
	local level = driven or sample(entry, at)
	local frame
	if carried then
		level = level:Lerp(carried, share)
		frame = level
	else
		rollWheels(entry, level, dt)
		frame = if entry.jet
			then level
			elseif entry.flies then lean(entry, level, dt)
			else settleOnGround(entry, level, dt)
		steerWithGas(entry, level, dt, now, driven ~= nil)
	end
	entry.drawn = level
	frame = recoil(entry, frame, dt)
	if lifted > 0 then
		-- Nothing under its wheels, so it tips whichever way it likes.
		local tip = math.min(1, lifted / 12)
		frame = CFrame.new(0, lifted, 0)
			* frame
			* CFrame.Angles(
				tip * 0.28 * math.sin(now * 1.3 + entry.sway),
				tip * 0.2 * math.sin(now * 0.7 + entry.sway),
				tip * 0.36 * math.cos(now * 1.1 + entry.sway)
			)
	end
	if not entry.flies and lifted <= 0 and not carried then
		raiseDust(entry, now, driven ~= nil)
	end
	local turret, barrel = aimGun(entry, frame, dt)
	-- Whoever flies it looks down through the blades.
	local isRotorClear = driven ~= nil
	if entry.isRotorClear ~= isRotorClear then
		entry.isRotorClear = isRotorClear
		for index, kind in entry.kinds do
			if kind == ROTOR then
				entry.parts[index].LocalTransparencyModifier = if isRotorClear then 0.82 else 0
			end
		end
	end
	local rolling, steering = CFrame.identity, CFrame.identity
	if entry.hasWheels then
		rolling = CFrame.Angles(entry.wheelAngle, 0, 0)
		steering = CFrame.Angles(0, entry.wheelSteer, 0) * rolling
	end
	if not driven and now - entry.lastChangeAt > STILL_SECONDS and entry.kick < 0.01 then
		-- Parked, and done settling: only what still turns has to be moved.
		for _, index in entry.turning do
			place(entry, index, frame, turret, barrel, rolling, steering)
		end
		return
	end
	for index in entry.parts do
		place(entry, index, frame, turret, barrel, rolling, steering)
	end
end

local function remember(entry: Entry)
	-- Read back what the engine stored; it rounds, and the comparison is exact.
	entry.written = entry.root.CFrame
end

-- Those whose engine is heard, the nearest few of each kind (EngineRules).
type Note = {
	kind: EngineRules.Kind,
	name: string,
	-- How high this one is next to the others of its kind.
	pitch: number,
	isOwn: boolean,
	isWanted: boolean,
	sound: Sfx.LoopHandle?,
	level: number,
	-- What it was last told, so that nothing is told twice.
	told: number,
	last: Vector3?,
	pace: number,
	-- Since it was last seen to move: it is not drawn every frame.
	since: number,
	askAt: number,
}
local notes = {} :: { [Entry]: Note }
-- What this player sat in when it last looked.
local boarded: Entry? = nil
local CHOOSE_SECONDS = 0.2
local chooseClock = 0
-- Not having moved for this long, it is standing still.
local NOTE_STILL_SECONDS = 0.07
-- How fast one comes and goes, in shares a second.
local NOTE_FADE = 1.4
-- Faster than this many times flat out is a jump, not a drive.
local NOTE_JUMP = 4

local function newNote(entry: Entry): Note
	local model = entry.model
	local archetype = model:GetAttribute(VehicleContract.Attribute.Archetype)
	local x = entry.root.Position.X
	local name, pitch = EngineRules.SoundOf({
		archetype = archetype,
		unit = model:GetAttribute(UnitContract.VehicleAttribute.Unit),
		map = if WorldPlan.IsDeep(x) then "deep" elseif WorldPlan.IsMoon(x) then "moon" else "",
		jet = if entry.jet then entry.jet.sound else nil,
	})
	return {
		kind = EngineRules.KindOf(archetype),
		name = name,
		pitch = pitch,
		isOwn = false,
		isWanted = false,
		sound = nil,
		level = 0,
		told = -1,
		last = nil,
		pace = 0,
		since = 0,
		askAt = 0,
	}
end

-- What this player sits in stays as it is under a big blow; the rest makes way.
local function rankOf(note: Note): number
	return if note.isOwn then 3 else 2
end

-- The door, and whatever there is to start.
local function hearBoarding(own: Entry?)
	if own == boarded then
		return
	end
	local left = boarded
	boarded = own
	if own then
		local position = own.drawn.Position
		Sfx.Play("Board", position)
		local start = EngineRules.StartOf[(notes[own] or newNote(own)).name]
		if start then
			Sfx.Play(start, position)
		end
	elseif left and CollectionService:HasTag(left.model, VehicleContract.Tag) then
		Sfx.Play("Board", left.drawn.Position, 0.8)
	end
end

local function chooseNotes(entriesNear: { Entry }, eye: Vector3, now: number)
	local running, candidates = {} :: { Entry }, {} :: { EngineRules.Candidate }
	local own: Entry? = nil
	for _, entry in entriesNear do
		local isOwn = PilotedVehicle.Is(entry.model)
		if isOwn then
			own = entry
		end
		local archetype = entry.model:GetAttribute(VehicleContract.Attribute.Archetype)
		local driver = entry.model:GetAttribute(VehicleContract.Attribute.DriverUserId)
		local isManned = isOwn or (type(driver) == "number" and driver ~= 0)
		if
			entry.root.Parent
			and EngineRules.IsRunning(archetype, now - entry.lastChangeAt, isManned)
		then
			local note = notes[entry]
			table.insert(running, entry)
			table.insert(candidates, {
				kind = EngineRules.KindOf(archetype),
				distance = (entry.drawn.Position - eye).Magnitude,
				isOwn = isOwn,
				isOn = note ~= nil and note.isWanted,
			})
		end
	end
	hearBoarding(own)
	for _, note in notes do
		note.isWanted = false
	end
	for index in EngineRules.Choose(candidates) do
		local entry = running[index]
		local note = notes[entry] or newNote(entry)
		notes[entry] = note
		note.isWanted = true
		if note.isOwn ~= candidates[index].isOwn then
			note.isOwn = candidates[index].isOwn
			if note.sound then
				note.sound:SetRank(rankOf(note))
			end
		end
	end
end

local function updateNote(entry: Entry, note: Note, now: number, dt: number)
	local step = dt * NOTE_FADE
	note.level += math.clamp((if note.isWanted then 1 else 0) - note.level, -step, step)
	if note.level <= 0 then
		if note.sound then
			note.sound:Stop()
		end
		notes[entry] = nil
		return
	end
	local position = entry.drawn.Position
	if not note.sound and note.isWanted and now >= note.askAt then
		-- There may be no room for one more just now.
		note.askAt = now + 0.5
		note.sound = Sfx.Loop(note.name, position, rankOf(note))
	end
	local last = note.last or position
	note.since += dt
	local hasMoved = position ~= last
	if hasMoved or note.since > NOTE_STILL_SECONDS then
		-- It revs as it picks up speed.
		local pace = (position - last).Magnitude / note.since
		if pace < EngineRules.FlatOut[note.kind] * NOTE_JUMP then
			note.pace += (pace - note.pace) * math.min(1, note.since * 3)
		end
		note.since = 0
	end
	note.last = position
	local sound = note.sound
	if not sound then
		return
	end
	if hasMoved then
		sound:MoveTo(position)
	end
	local effort = EngineRules.Effort(note.kind, note.pace)
	local tell = note.level * EngineRules.LoudAt(note.kind, effort, note.isOwn) + effort * 0.01
	if math.abs(tell - note.told) > 0.004 then
		note.told = tell
		sound:SetRolling(effort)
		sound:SetVolume(note.level * EngineRules.LoudAt(note.kind, effort, note.isOwn))
		sound:SetPitch(note.pitch * EngineRules.PitchAt(note.kind, effort))
	end
end

-- Those near enough to be drawn.
local near, drawn = {} :: { Entry }, {} :: { Entry }
local listClock = math.huge

local function list(eye: Vector3)
	table.clear(near)
	for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
		if not model:IsA("Model") or not model:IsDescendantOf(Workspace) then
			continue
		end
		local body = model.PrimaryPart
		local isJet = model:GetAttribute(VehicleContract.Attribute.Archetype)
			== VehicleContract.Archetype.Jet
		local furthest = if isJet then JET_DRAW_DISTANCE else DRAW_DISTANCE
		if not body or (body.Position - eye).Magnitude > furthest then
			-- Too far to see it judder. Take the server's word for it.
			entries[model] = nil
			continue
		end
		local entry = entries[model]
		if not entry or not entry.root.Parent then
			local created = build(model)
			if not created then
				continue
			end
			entries[model] = created
			entry = created
		end
		table.insert(near, entry)
	end
end

function VehicleMotionController.Start()
	local function forget(instance: Instance)
		if not instance:IsA("Model") then
			return
		end
		listClock = math.huge
		local entry = entries[instance]
		entries[instance] = nil
		if not entry then
			return
		end
		-- One that is still there without its tag has been destroyed. What says so may
		-- arrive just after the tag goes.
		task.defer(function()
			local health = instance:GetAttribute(VehicleContract.Attribute.Health)
			if instance:IsDescendantOf(Workspace) and type(health) == "number" and health <= 0 then
				if entry.jet then
					JetVisual.PutOut(entry.root)
				end
				VehicleCrash.Begin(
					instance,
					GrabVisual.Crash(instance) or velocityOf(entry),
					entry.flies
				)
			end
		end)
	end
	CollectionService:GetInstanceRemovedSignal(VehicleContract.Tag):Connect(forget)
	CollectionService:GetInstanceAddedSignal(VehicleContract.Tag):Connect(function()
		listClock = math.huge
	end)

	-- Before the camera, so the view follows where the vehicle is drawn.
	local now = os.clock()
	RunService:BindToRenderStep("VehicleMotion", Enum.RenderPriority.Camera.Value - 5, function(dt)
		-- Frames are shown evenly even when this is reached sooner in one than in the next, and
		-- by the clock alone whatever is fast would shiver by the difference.
		local clock = os.clock()
		now += dt
		now += if math.abs(clock - now) > 0.25 then clock - now else (clock - now) * 0.08
		frameCount += 1
		rotorAngle = (rotorAngle + dt * ROTOR_SPEED) % (math.pi * 2)
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local view = InView.Of(camera)
		local eye = view.eye
		listClock += dt
		if listClock >= LIST_SECONDS then
			listClock = 0
			list(eye)
		end
		table.clear(moveParts)
		table.clear(moveFrames)
		table.clear(drawn)
		moveCount = 0
		for _, entry in near do
			if not entry.root.Parent then
				listClock = math.huge
				continue
			end
			entry.wait += dt
			local offset = entry.root.Position - eye
			local distance = offset.Magnitude
			local isJet = entry.jet ~= nil
			local every = if (distance > SPARSE_DISTANCE and not isJet)
					or (
						distance > UNSEEN_DISTANCE
						and not PilotedVehicle.Is(entry.model)
						and not InView.Sees(view, offset, REACH)
					)
				then 3
				elseif distance > HALF_DISTANCE and not isJet then 2
				else 1
			-- Where the server has just put it is ahead of where it is shown, so it must not be
			-- left there for a frame: it would jump on and back.
			if (frameCount + entry.turn) % every == 0 or entry.root.CFrame ~= entry.written then
				draw(entry, math.max(entry.wait, 1 / 240), now)
				entry.wait = 0
				table.insert(drawn, entry)
			end
		end
		if moveCount > 0 then
			Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		for _, entry in drawn do
			remember(entry)
		end
		chooseClock += dt
		if chooseClock >= CHOOSE_SECONDS then
			chooseClock = 0
			chooseNotes(near, eye, now)
		end
		for entry, note in notes do
			updateNote(entry, note, now, math.max(dt, 1 / 240))
		end
	end)
end

return VehicleMotionController
