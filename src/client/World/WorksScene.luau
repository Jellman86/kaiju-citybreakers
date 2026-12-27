--!strict

-- The inside of one factory hall, drawn on this device while somebody is near enough to
-- see it: a belt, a press that stamps the body out of a hot slab, a hoist, and arms that
-- weld the rest on. WorksRules says what the line is doing at any moment, so that everybody
-- sees the same thing. The hall itself is a building like any other (BuildingKit).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local WorksRules = require(ReplicatedStorage.Shared.WorksRules)

-- All of it seen from the middle of the hall's floor, as assets/blender/props/works.py puts
-- it together. The mouth is on the side it faces.
local FLOOR = 0.3
local BELT_Z, BELT_TOP = -6, 2.9
local PRESS_Z, RAM_TOP, RAM_HEIGHT = 9, 24.7, 7
local BELT_END = -17
local SLATS, SLAT_PITCH, SLAT_FIRST = 21, 2, 14
local SLAT_HEIGHT = 2.6
local ARM_X = 17
local ARM_ROWS = { 0, -11.5 }
local HOOK_REST, HOOK_Z, HOOK_Y = -9, -5, 27
-- From how far up a piece comes down on the hoist.
local HOISTED = 9
-- As good as back at rest.
local SETTLED = 0.01
local TIP = Vector3.new(0, -0.95, -10.6)

local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local HOT = Color3.fromRGB(255, 132, 44)
local COLD = Color3.fromRGB(96, 78, 70)
local IDLE_GLOW, BUSY_GLOW = Color3.fromRGB(92, 84, 70), Color3.fromRGB(255, 206, 120)
local DUST = Color3.fromRGB(170, 164, 154)

type Arm = {
	side: number,
	base: MeshPart,
	upper: MeshPart,
	fore: MeshPart,
	foot: CFrame,
	-- Where the torch is, where it is going and until when, seen from the hall.
	tip: Vector3,
	goal: Vector3,
	movesAt: number,
	sparks: ParticleEmitter,
	light: PointLight,
	welding: boolean,
	-- From the pivot of each piece to its middle, which never changes.
	baseBack: CFrame,
	upperBack: CFrame,
	foreBack: CFrame,
}
type Piece = { part: BasePart, offset: CFrame, size: Vector3, isLamp: boolean, isBody: boolean }
type Body = {
	from: number,
	pieces: { Piece },
	-- Of the whole machine, measured from where it stands.
	lowest: number,
	size: Vector3,
	slab: Part,
	flies: boolean,
	stamped: number,
	height: number,
	fitted: { [number]: boolean },
}
export type Job = {
	-- When it began and how long it takes, by the server's clock.
	from: number,
	seconds: number,
	body: Model,
	flies: boolean,
	-- Where it is going, once it is out of the hall.
	to: CFrame,
}
export type Scene = {
	frame: CFrame,
	wide: number,
	folder: Folder,
	slats: { MeshPart },
	ram: MeshPart,
	hook: MeshPart,
	slatBack: CFrame,
	ramBack: CFrame,
	hookBack: CFrame,
	hookAt: number,
	arms: { Arm },
	lamps: { BasePart },
	body: Body?,
	travelled: number,
	busy: boolean,
	-- Nothing on the line, and everything back where it rests: nothing to move.
	isStill: boolean,
	hum: Sfx.LoopHandle?,
	random: Random,
}

local WorksScene = {}

local function arm(scene: Scene, side: number, z: number)
	local folder = scene.folder
	local foot = CFrame.new(side * ARM_X * scene.wide, FLOOR, z)
	local fore = PropPieces.Place("WorksArmFore", scene.frame, folder)
	local tip = Instance.new("Attachment")
	tip.Name = "Torch"
	tip.CFrame = fore.PivotOffset * CFrame.new(TIP)
	tip.Parent = fore
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = SPARK
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Color = ColorSequence.new(Color3.fromRGB(255, 244, 214), Color3.fromRGB(255, 150, 50))
	sparks.Size = NumberSequence.new(0.7, 0)
	sparks.Speed = NumberRange.new(9, 24)
	sparks.SpreadAngle = Vector2.new(75, 75)
	sparks.Acceleration = Vector3.new(0, -52, 0)
	sparks.Lifetime = NumberRange.new(0.25, 0.6)
	sparks.Rate = 60
	sparks.Enabled = false
	sparks.Parent = tip
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(190, 220, 255)
	light.Range = 22
	light.Brightness = 4
	light.Shadows = false
	light.Enabled = false
	light.Parent = tip
	local rest = Vector3.new(side * (ARM_X * scene.wide - 8), FLOOR + 14, z)
	local base = PropPieces.Place("WorksArmBase", scene.frame, folder)
	local upper = PropPieces.Place("WorksArmUpper", scene.frame, folder)
	table.insert(scene.arms, {
		side = side,
		base = base,
		upper = upper,
		baseBack = base.PivotOffset:Inverse(),
		upperBack = upper.PivotOffset:Inverse(),
		foreBack = fore.PivotOffset:Inverse(),
		fore = fore,
		foot = foot,
		tip = rest,
		goal = rest,
		movesAt = 0,
		sparks = sparks,
		light = light,
		welding = false,
	})
end

-- `wide` is how much of its full width the hall has here. With `rich`, all of the arms.
function WorksScene.New(frame: CFrame, wide: number, parent: Instance, rich: boolean): Scene
	local folder = Instance.new("Folder")
	folder.Name = "WorksLine"
	local lamps = {}
	PropPieces.Place("WorksBelt", frame * CFrame.new(0, FLOOR, BELT_Z), folder)
	local press, lamp =
		PropPieces.PlaceLit("WorksPress", frame * CFrame.new(0, FLOOR, PRESS_Z), folder, IDLE_GLOW)
	press.CastShadow = false
	table.insert(lamps, lamp)
	if rich then
		for _, at in { Vector3.new(-19 * wide, FLOOR, -11), Vector3.new(19 * wide, FLOOR, 12) } do
			PropPieces.Place("WorksCrate", frame * CFrame.new(at), folder)
		end
	end
	local slats = {}
	for index = 1, SLATS do
		slats[index] = PropPieces.Place("WorksSlat", frame, folder)
		slats[index].CastShadow = false
	end
	local ram = PropPieces.Place("WorksPressHead", frame, folder)
	local hook = PropPieces.Place("WorksHook", frame, folder)
	local scene: Scene = {
		frame = frame,
		wide = wide,
		folder = folder,
		slats = slats,
		ram = ram,
		hook = hook,
		slatBack = slats[1].PivotOffset:Inverse(),
		ramBack = ram.PivotOffset:Inverse(),
		hookBack = hook.PivotOffset:Inverse(),
		hookAt = HOOK_REST,
		arms = {},
		lamps = lamps,
		body = nil,
		travelled = 0,
		busy = false,
		isStill = false,
		hum = nil,
		random = Random.new(),
	}
	for index, z in ARM_ROWS do
		if index == 1 or rich then
			arm(scene, 1, z)
			arm(scene, -1, z)
		end
	end
	folder.Parent = parent
	WorksScene.Step(scene, 1, nil)
	return scene
end

local function drop(scene: Scene)
	local body = scene.body
	if not body then
		return
	end
	scene.body = nil
	body.slab:Destroy()
	for _, piece in body.pieces do
		piece.part:Destroy()
	end
end

function WorksScene.Destroy(scene: Scene)
	drop(scene)
	if scene.hum then
		scene.hum:Stop()
		scene.hum = nil
	end
	scene.folder:Destroy()
end

local function take(scene: Scene, job: Job)
	drop(scene)
	local model = job.body:Clone()
	local pivot = model:GetPivot()
	local pieces = {} :: { Piece }
	local low, high = Vector3.one * math.huge, Vector3.one * -math.huge
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") or part.Transparency >= 1 then
			continue
		end
		local offset = pivot:ToObjectSpace(part.CFrame)
		local half = part.Size / 2
		low = low:Min(offset.Position - half)
		high = high:Max(offset.Position + half)
		local isLamp = part.Name == "Lights"
		table.insert(pieces, {
			part = part,
			offset = offset,
			size = part.Size,
			isLamp = isLamp,
			isBody = #pieces == 0 and not isLamp,
		})
	end
	if #pieces == 0 then
		model:Destroy()
		return
	end
	-- What lights up goes on last.
	table.sort(pieces, function(a, b)
		if a.isBody ~= b.isBody then
			return a.isBody
		elseif a.isLamp ~= b.isLamp then
			return b.isLamp
		end
		return a.offset.Y < b.offset.Y
	end)
	for _, piece in pieces do
		piece.part.Parent = scene.folder
		piece.part.LocalTransparencyModifier = 1
	end
	model:Destroy()
	local slab = Instance.new("Part")
	slab.Name = "Slab"
	slab.Anchored = true
	slab.CanCollide = false
	slab.CanQuery = false
	slab.CanTouch = false
	slab.Material = Enum.Material.Neon
	slab.Color = HOT
	slab.Size =
		Vector3.new(math.min(pieces[1].size.X * 0.8, 15), 1.1, math.min(pieces[1].size.Z * 0.8, 18))
	slab.Parent = scene.folder
	scene.body = {
		from = job.from,
		pieces = pieces,
		lowest = low.Y,
		size = high - low,
		slab = slab,
		flies = job.flies,
		stamped = 0,
		height = 0,
		fitted = {},
	}
end

-- Where the machine stands at this point of the work.
local function stand(scene: Scene, body: Body, job: Job, done: number): CFrame
	local along = WorksRules.Along(done)
	local z = PRESS_Z + (BELT_END - PRESS_Z) * along
	local onBelt = scene.frame * CFrame.new(0, BELT_TOP - body.lowest, z)
	local out = WorksRules.Out(done)
	if out <= 0 then
		return onBelt
	end
	local to = job.to
	if not body.flies then
		-- On its tracks, a stud or so under the marker, which is set over the ground.
		to = to * CFrame.new(0, -2 - body.lowest, 0)
		local slide = onBelt:Lerp(to, out)
		-- Down off the end of the belt before it is far.
		local fall = math.clamp(out * 2.2, 0, 1)
		return CFrame.new(slide.X, onBelt.Y + (to.Y - onBelt.Y) * fall * fall, slide.Z)
			* slide.Rotation
	end
	-- Out from under the roof first, and only then up.
	local forward = math.sqrt(out)
	local flat = onBelt.Position:Lerp(to.Position, forward)
	local over = (scene.frame * CFrame.new(0, 0, BELT_END - 26)).Position
	local mouth = onBelt.Position:Lerp(Vector3.new(over.X, onBelt.Y + 3, over.Z), forward)
	local position = mouth:Lerp(Vector3.new(flat.X, to.Y, flat.Z), out * out)
	return CFrame.new(position) * onBelt.Rotation:Lerp(to.Rotation, out)
end

local function stamp(scene: Scene, body: Body)
	local at = scene.frame * CFrame.new(0, BELT_TOP + 2, PRESS_Z)
	Sfx.Play("Press", at.Position)
	CameraShake.AddAt(at.Position, 0.16, 90)
	DustPool.Burst(at, {
		count = 10,
		size = 5,
		speed = 26,
		lifetime = 0.9,
		color = DUST,
		area = Vector3.new(18, 1, 8),
		opacity = 0.45,
		spread = 80,
	})
	body.slab.Color = HOT:Lerp(COLD, body.stamped / WorksRules.Stamps)
end

local function placeBody(
	scene: Scene,
	body: Body,
	at: CFrame,
	done: number,
	parts: { BasePart },
	frames: { CFrame }
)
	local stamped = WorksRules.Stamped(done)
	if stamped ~= body.stamped then
		body.stamped = stamped
		stamp(scene, body)
	end
	local height = WorksRules.Height(done)
	body.slab.LocalTransparencyModifier = if stamped >= 2 then 1 else 0
	table.insert(parts, body.slab)
	table.insert(frames, at * CFrame.new(0, body.lowest + 0.55, 0))
	local count = #body.pieces - 1
	for index, piece in body.pieces do
		local offset = piece.offset
		if piece.isBody then
			if height ~= body.height then
				piece.part.Size = piece.size * Vector3.new(1, height, 1)
				piece.part.LocalTransparencyModifier = if stamped >= 1 then 0 else 1
			end
			local foot = body.lowest
			offset = CFrame.new(0, (foot - offset.Y) * (1 - height), 0) * offset
		else
			local fitted = WorksRules.Fitted(done, index - 1, count)
			if fitted <= 0 then
				piece.part.LocalTransparencyModifier = 1
			elseif piece.isLamp then
				-- It flickers on.
				local lit = fitted >= 1 or scene.random:NextNumber() < fitted
				piece.part.LocalTransparencyModifier = if lit then 0 else 1
			else
				piece.part.LocalTransparencyModifier = 0
				offset = CFrame.new(0, HOISTED * (1 - fitted) ^ 1.6, 0) * offset
			end
			if fitted >= 1 and not body.fitted[index] then
				body.fitted[index] = true
				Sfx.Play(if piece.isLamp then "WorksReady" else "WorksClank", at.Position)
			end
		end
		table.insert(parts, piece.part)
		table.insert(frames, at * offset)
	end
	body.height = height
end

local function moveArm(
	scene: Scene,
	each: Arm,
	target: CFrame?,
	body: Body?,
	dt: number,
	parts: { BasePart },
	frames: { CFrame }
)
	local now = os.clock()
	local rest = each.foot.Position + Vector3.new(-each.side * 8, 14, 0)
	local reachable = false
	if target and body then
		-- Somewhere along its own side of the machine, if that is near enough.
		local middle = scene.frame:ToObjectSpace(target).Position
		reachable = math.abs(middle.Z - each.foot.Z) < body.size.Z / 2 + 5
		if reachable and now >= each.movesAt then
			each.movesAt = now + scene.random:NextNumber(0.5, 1.1)
			local low = middle.Y + body.lowest
			local z = middle.Z + scene.random:NextNumber(-0.42, 0.42) * body.size.Z
			each.goal = Vector3.new(
				each.side * math.min(body.size.X * 0.46, 8.4),
				low + body.size.Y * scene.random:NextNumber(0.25, 0.8),
				math.clamp(z, each.foot.Z - 9, each.foot.Z + 9)
			)
		end
	end
	if not reachable then
		each.goal = rest
	end
	each.tip = each.tip:Lerp(each.goal, 1 - math.exp(-dt * (if reachable then 9 else 3)))
	local welding = reachable and (each.tip - each.goal).Magnitude < 1.2
	if welding ~= each.welding then
		each.welding = welding
		each.sparks.Enabled = welding
		if welding then
			Sfx.Play("Weld", (scene.frame * CFrame.new(each.tip)).Position)
		end
	end
	each.light.Enabled = welding and scene.random:NextNumber() < 0.7
	local offset = each.tip - each.foot.Position
	local yaw = math.atan2(-offset.X, -offset.Z)
	local lean, climb =
		WorksRules.Bend(math.sqrt(offset.X ^ 2 + offset.Z ^ 2), offset.Y - WorksRules.Shoulder)
	local base = scene.frame * CFrame.new(each.foot.Position) * CFrame.Angles(0, yaw, 0)
	local upper = base * CFrame.new(0, WorksRules.Shoulder, 0) * CFrame.Angles(-lean, 0, 0)
	local elbow = (upper * CFrame.new(0, WorksRules.UpperArm, 0)).Position
	local fore = CFrame.new(elbow) * base.Rotation * CFrame.Angles(climb, 0, 0)
	table.insert(parts, each.base)
	table.insert(frames, base * each.baseBack)
	table.insert(parts, each.upper)
	table.insert(frames, upper * each.upperBack)
	table.insert(parts, each.fore)
	table.insert(frames, fore * each.foreBack)
end

local function setBusy(scene: Scene, busy: boolean)
	if scene.busy == busy then
		return
	end
	scene.busy = busy
	for _, lamp in scene.lamps do
		lamp.Color = if busy then BUSY_GLOW else IDLE_GLOW
	end
	if busy then
		scene.hum = Sfx.Loop("WorksHum", (scene.frame * CFrame.new(0, 8, 0)).Position)
	elseif scene.hum then
		scene.hum:Stop()
		scene.hum = nil
	end
end

-- `job` is what is on the line, or nothing. It stays drawn for as long as it is given,
-- standing where the real one is about to appear.
function WorksScene.Step(scene: Scene, dt: number, job: Job?)
	local body = scene.body
	if not job then
		drop(scene)
		body = nil
	elseif not body or body.from ~= job.from then
		take(scene, job)
		body = scene.body
	end
	setBusy(scene, body ~= nil)
	if body then
		scene.isStill = false
	elseif scene.isStill then
		return
	end
	local parts, frames = {} :: { BasePart }, {} :: { CFrame }
	local done, at = 1, nil :: CFrame?
	if body and job then
		done =
			math.clamp((workspace:GetServerTimeNow() - job.from) / math.max(job.seconds, 0.1), 0, 1)
		local frame = stand(scene, body, job, done)
		at = frame
		placeBody(scene, body, frame, done, parts, frames)
		scene.travelled = (PRESS_Z - BELT_END)
			* (WorksRules.Along(done) + 0.8 * WorksRules.Out(done))
	end

	local ram = if body then WorksRules.Ram(done) else 0
	-- It stops on what is lying there.
	local standing = if body then body.size.Y * WorksRules.Height(done) else 1
	local lowest = BELT_TOP + math.min(standing, 9) + RAM_HEIGHT
	table.insert(parts, scene.ram)
	table.insert(
		frames,
		scene.frame
			* CFrame.new(0, FLOOR + RAM_TOP + (lowest - FLOOR - RAM_TOP) * ram, PRESS_Z)
			* scene.ramBack
	)

	local isFitting = body ~= nil and done > WorksRules.StampedAt and done < WorksRules.DoneAt
	scene.hookAt += ((if isFitting then 0 else HOOK_REST) - scene.hookAt) * (1 - math.exp(-dt * 2.4))
	table.insert(parts, scene.hook)
	table.insert(frames, scene.frame * CFrame.new(scene.hookAt, HOOK_Y, HOOK_Z) * scene.hookBack)

	local shift = scene.travelled % SLAT_PITCH
	for index, slat in scene.slats do
		table.insert(parts, slat)
		table.insert(
			frames,
			scene.frame
				* CFrame.new(0, SLAT_HEIGHT, SLAT_FIRST - (index - 1) * SLAT_PITCH - shift)
				* scene.slatBack
		)
	end

	-- The arms keep off while it is moving.
	local isStill = isFitting and WorksRules.Along(done) == WorksRules.Along(done + 0.004)
	for _, each in scene.arms do
		moveArm(scene, each, if isStill then at else nil, body, dt, parts, frames)
	end
	if not body then
		local settled = math.abs(scene.hookAt - HOOK_REST) < SETTLED
		for _, each in scene.arms do
			settled = settled and (each.tip - each.goal).Magnitude < SETTLED
		end
		scene.isStill = settled
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return table.freeze(WorksScene)
