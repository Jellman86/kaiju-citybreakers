--!strict

-- The server moves vehicles, and its updates reach a client only 20-30 times a
-- second. This draws them slightly in the past, blended between the last two
-- updates, so they glide at the client's own frame rate. It also adds the parts
-- nobody else needs to know about: spinning rotors, leaning into turns and sitting
-- on the slope of the ground.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Sfx = require(script.Parent.Parent.Effects.Sfx)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local DELAY_SECONDS = 0.1
local TELEPORT_DISTANCE = 60
local SETTLE_SECONDS = 0.6
local ROTOR_SPEED = 26
local DRAW_DISTANCE = 1400
local MAX_PITCH = math.rad(11)
local MAX_BANK = math.rad(16)
local MAX_SLOPE = math.rad(32)
local WHEEL_LENGTH = 5
local WHEEL_WIDTH = 3.6
local GROUND_PROBE = 14
local PROBE_STEP = 1.5
local ROTOR_HEARD = 400
-- A helicopter that has not moved for this long has its engine off.
local ENGINE_IDLE_SECONDS = 1.5

type Snapshot = { at: number, frame: CFrame }
type Entry = {
	model: Model,
	root: BasePart,
	parts: { BasePart },
	offsets: { CFrame },
	written: { CFrame },
	rotors: { [number]: boolean },
	flies: boolean,
	snapshots: { Snapshot },
	rootIndex: number,
	drawn: CFrame,
	pitch: number,
	bank: number,
	slopePitch: number,
	slopeBank: number,
	-- Where the ground under it was last felt for.
	probedAt: CFrame?,
	lastChangeAt: number,
}

local VehicleMotionController = {}

local entries = {} :: { [Model]: Entry }
local rotorAngle = 0

local function build(model: Model): Entry?
	local root = model.PrimaryPart
	if not root then
		return nil
	end
	local archetype = model:GetAttribute(VehicleContract.Attribute.Archetype)
	local entry: Entry = {
		model = model,
		root = root,
		parts = {},
		offsets = {},
		written = {},
		rotors = {},
		flies = archetype == "ArcadeHeli" or archetype == VehicleContract.Archetype.Helicopter,
		snapshots = { { at = os.clock(), frame = root.CFrame } },
		rootIndex = 0,
		drawn = root.CFrame,
		pitch = 0,
		bank = 0,
		slopePitch = 0,
		slopeBank = 0,
		probedAt = nil,
		lastChangeAt = os.clock(),
	}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Anchored then
			local index = #entry.parts + 1
			entry.parts[index] = part
			entry.offsets[index] = root.CFrame:ToObjectSpace(part.CFrame)
			entry.written[index] = part.CFrame
			if part.Name == "Rotor" then
				entry.rotors[index] = true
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
	local snapshots = entry.snapshots
	if root ~= entry.written[entry.rootIndex] then
		local newest = snapshots[#snapshots]
		if (root.Position - newest.frame.Position).Magnitude > TELEPORT_DISTANCE then
			table.clear(snapshots)
			entry.drawn = root
		elseif now - newest.at > DELAY_SECONDS then
			-- It was parked. Start the blend from now, not from when it stopped.
			table.insert(snapshots, { at = now - 0.04, frame = newest.frame })
		end
		table.insert(snapshots, { at = now, frame = root })
		entry.lastChangeAt = now
		while #snapshots > 8 do
			table.remove(snapshots, 1)
		end
	end
	local serverRoot = snapshots[#snapshots].frame
	for index, part in entry.parts do
		if not entry.rotors[index] and part.CFrame ~= entry.written[index] then
			entry.offsets[index] = serverRoot:ToObjectSpace(part.CFrame)
			entry.lastChangeAt = now
		end
	end
end

local function sample(snapshots: { Snapshot }, at: number): CFrame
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

local function lean(entry: Entry, frame: CFrame, dt: number): CFrame
	local travelled = entry.drawn:VectorToObjectSpace(frame.Position - entry.drawn.Position) / dt
	local turn = entry.drawn:ToObjectSpace(frame)
	local _, yaw = turn:ToOrientation()
	local blend = 1 - math.exp(-dt * 5)
	local pitch = math.clamp(travelled.Z / 96, -1, 1) * MAX_PITCH
	local bank = math.clamp(yaw / dt / math.rad(100), -1, 1) * MAX_BANK
	entry.pitch += (pitch - entry.pitch) * blend
	entry.bank += (bank - entry.bank) * blend
	entry.drawn = frame
	return frame * CFrame.Angles(entry.pitch, 0, entry.bank)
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
	local blend = 1 - math.exp(-dt * 9)
	entry.pitch += (entry.slopePitch - entry.pitch) * blend
	entry.bank += (entry.slopeBank - entry.bank) * blend
	entry.drawn = frame
	return frame * CFrame.Angles(entry.pitch, 0, entry.bank)
end

local moveParts = {} :: { BasePart }
local moveFrames = {} :: { CFrame }

local function draw(entry: Entry, dt: number, now: number)
	readServer(entry, now)
	if not entry.flies and now - entry.lastChangeAt > SETTLE_SECONDS then
		return
	end
	local frame = sample(entry.snapshots, now - DELAY_SECONDS)
	frame = if entry.flies then lean(entry, frame, dt) else settleOnGround(entry, frame, dt)
	for index, part in entry.parts do
		local offset = entry.offsets[index]
		local target = if entry.rotors[index]
			then frame * CFrame.new(offset.Position) * CFrame.Angles(0, rotorAngle, 0) * offset.Rotation
			else frame * offset
		table.insert(moveParts, part)
		table.insert(moveFrames, target)
	end
end

local function remember(entry: Entry)
	-- Read back what the engine stored; it rounds, and the comparison is exact.
	for index, part in entry.parts do
		entry.written[index] = part.CFrame
	end
end

local rotorSound: Sfx.LoopHandle? = nil
local rotorLevel = 0

-- One engine note, for whichever flying helicopter is nearest.
local function updateRotorSound(nearest: Entry?, dt: number)
	local wanted = if nearest then 1 else 0
	rotorLevel += math.clamp(wanted - rotorLevel, -dt * 1.4, dt * 1.4)
	local sound = rotorSound
	if nearest then
		local position = nearest.drawn.Position
		if not sound then
			sound = Sfx.Loop("Rotor", position)
			rotorSound = sound
		end
		if sound then
			sound:MoveTo(position)
		end
	end
	if sound then
		sound:SetVolume(rotorLevel)
		if rotorLevel <= 0 then
			sound:Stop()
			rotorSound = nil
		end
	end
end

function VehicleMotionController.Start()
	local function forget(instance: Instance)
		if instance:IsA("Model") then
			entries[instance] = nil
		end
	end
	CollectionService:GetInstanceRemovedSignal(VehicleContract.Tag):Connect(forget)

	-- Before the camera, so the view follows where the vehicle is drawn.
	RunService:BindToRenderStep("VehicleMotion", Enum.RenderPriority.Camera.Value - 5, function(dt)
		local now = os.clock()
		rotorAngle = (rotorAngle + dt * ROTOR_SPEED) % (math.pi * 2)
		table.clear(moveParts)
		table.clear(moveFrames)
		local camera = Workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else Vector3.zero
		local drawn = {} :: { Entry }
		for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
			if not model:IsA("Model") or not model:IsDescendantOf(Workspace) then
				continue
			end
			local body = model.PrimaryPart
			if not body or (body.Position - eye).Magnitude > DRAW_DISTANCE then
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
			draw(entry, math.max(dt, 1 / 240), now)
			table.insert(drawn, entry)
		end
		if #moveParts > 0 then
			Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		local nearest: Entry? = nil
		local nearestDistance = ROTOR_HEARD
		for _, entry in drawn do
			remember(entry)
			if entry.flies and now - entry.lastChangeAt < ENGINE_IDLE_SECONDS then
				local distance = (entry.drawn.Position - eye).Magnitude
				if distance < nearestDistance then
					nearest, nearestDistance = entry, distance
				end
			end
		end
		updateRotorSound(nearest, dt)
	end)
end

return VehicleMotionController
