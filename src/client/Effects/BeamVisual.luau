--!strict

-- The beam: Brontide's lightning, or the cold light Maelgrim keeps in its throat. It
-- gathers in the mouth, bursts out, then pours along a white-hot core inside a glow of
-- whatever colour the kaiju has come to, scorching what it is dragged across. Every
-- evolution adds a fork to it, and knots of light that race along it.
-- Each firing kaiju on screen owns one of these, drawn every frame from the live
-- mouth, so the beam stays attached to the jaw however the body moves.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BeamAim = require(ReplicatedStorage.Shared.BeamAim)
local Config = require(ReplicatedStorage.Shared.Config)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local DustPool = require(script.Parent.DustPool)
local Sfx = require(script.Parent.Sfx)

-- Asked every frame where the beam lands: the point, which way that surface faces
-- if there is one, and whether anything stopped it.
export type Trace = (dt: number, mouth: Vector3) -> (Vector3, Vector3?, boolean)
type Phase = "Idle" | "Charge" | "Fire" | "Fade"
type Scorch = { part: Part, startedAt: number }
type Vfx = {
	folder: Folder,
	mouth: Attachment,
	impact: Attachment,
	beams: { Beam },
	ball: Part,
	halo: Part,
	gather: ParticleEmitter,
	spray: ParticleEmitter,
	stream: ParticleEmitter,
	sparks: ParticleEmitter,
	smoke: ParticleEmitter,
	mouthLight: PointLight,
	impactLight: PointLight,
	forks: { Part },
	knots: { Part },
	scorches: { Scorch },
}

local rgb = Color3.fromRGB
local WIDTHS = { 21, 11, 5 }
-- As it leaves the mouth: a flat end that shows past the ball of light is a square one.
local STARTS = { 0.36, 0.5, 0.72 }
-- To begin with, and with everything.
local FORKS, MOST_FORKS = 2, 5
local KNOTS_PER_LEVEL = 3
local MOST_KNOTS = KNOTS_PER_LEVEL * KaijuForm.Last
local KNOT_SPEED = 240
local FORK_SEGMENTS = 9
local FORK_REACH = 7
local FORK_INTERVAL = 0.05
local WHITE = Color3.new(1, 1, 1)
local SCORCHES = 26
local SCORCH_SPACING = 7
local SCORCH_SECONDS = 4.5
-- The beam swells past its width as it leaves the mouth, then settles.
local BURST_SECONDS = 0.28
local FADE_SECONDS = 0.34
local THUMP_SECONDS = 0.16
local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local BeamVisual = {}
BeamVisual.__index = BeamVisual

function BeamVisual.new(onThump: (() -> ())?)
	return setmetatable({
		_onThump = onThump,
		_vfx = nil :: Vfx?,
		_phase = "Idle" :: Phase,
		_startedAt = 0,
		_firesAt = 0,
		_character = nil :: Model?,
		-- Bigger with every evolution, and with Focused Power.
		_scale = 1,
		_forks = FORKS,
		_knots = 0,
		_trace = nil :: Trace?,
		_origin = Vector3.zero,
		_target = Vector3.zero,
		_wanted = nil :: Vector3?,
		_wantedHit = false,
		_forkedAt = 0,
		_thumpAt = 0,
		_scorchedAt = Vector3.zero,
		_scorchIndex = 0,
		_sound = nil :: Sfx.LoopHandle?,
		_connection = nil :: RBXScriptConnection?,
	}, BeamVisual)
end

local function part(name: string, color: Color3, parent: Instance): Part
	local created = Instance.new("Part")
	created.Name = name
	created.Anchored = true
	created.CanCollide = false
	created.CanQuery = false
	created.CanTouch = false
	created.CastShadow = false
	created.Material = Enum.Material.Neon
	created.Color = color
	created.Transparency = 1
	created.Parent = parent
	return created
end

local function sizes(...: number): NumberSequence
	local values = { ... }
	local keys = {}
	for index, value in values do
		table.insert(keys, NumberSequenceKeypoint.new((index - 1) / (#values - 1), value))
	end
	return NumberSequence.new(keys)
end

local function particles(name: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = SPARKLE
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Transparency = sizes(0.05, 0.3, 1)
	emitter.Enabled = false
	emitter.Parent = parent
	return emitter
end

local function light(parent: Instance): PointLight
	local created = Instance.new("PointLight")
	created.Brightness = 0
	created.Range = 60
	created.Shadows = false
	created.Parent = parent
	return created
end

function BeamVisual:_ensure(): Vfx
	local existing = self._vfx
	if existing and existing.folder.Parent and existing.mouth.Parent then
		return existing
	end
	local folder = Instance.new("Folder")
	folder.Name = "KaijuBeam"
	folder.Parent = workspace
	local mouth = Instance.new("Attachment")
	mouth.Name = "BeamMouth"
	mouth.Parent = workspace.Terrain
	local impact = Instance.new("Attachment")
	impact.Name = "BeamImpact"
	impact.Parent = workspace.Terrain

	local beams = {} :: { Beam }
	-- How clear, how far in front, how much light, how bright. Only the core is all light:
	-- against a daytime sky light on light is white, and the colour would be lost.
	for index, look in
		{
			{ 0.48, 0, 0.6, 3 },
			{ 0.1, 0.02, 0.7, 3 },
			{ 0, 0.04, 1, 5 },
		}
	do
		local beam = Instance.new("Beam")
		beam.Name = `Layer{index}`
		beam.Attachment0 = mouth
		beam.Attachment1 = impact
		beam.Transparency = NumberSequence.new(look[1])
		beam.LightEmission = look[3]
		beam.LightInfluence = 0
		beam.Brightness = look[4]
		beam.FaceCamera = true
		beam.Segments = 12
		beam.ZOffset = look[2]
		beam.Enabled = false
		beam.Parent = mouth
		beams[index] = beam
	end

	local ball = part("BeamBall", rgb(255, 246, 255), folder)
	ball.Shape = Enum.PartType.Ball
	local halo = part("BeamHalo", WHITE, folder)
	halo.Shape = Enum.PartType.Ball

	-- Drawn in towards the mouth while the beam builds up.
	local gather = particles("Gather", mouth)
	gather.Rate = 90
	gather.Speed = NumberRange.new(-46, -30)
	gather.Lifetime = NumberRange.new(0.3, 0.5)
	gather.Size = sizes(0.6, 2.6, 0.4)
	gather.Transparency = sizes(1, 0.1, 0)
	local spray = particles("Spray", mouth)
	spray.Rate = 46
	spray.Speed = NumberRange.new(4, 14)
	spray.Lifetime = NumberRange.new(0.12, 0.28)
	spray.Size = sizes(6.5, 3, 0)
	local stream = particles("Stream", mouth)
	stream.EmissionDirection = Enum.NormalId.Front
	stream.Orientation = Enum.ParticleOrientation.VelocityParallel
	stream.SpreadAngle = Vector2.new(4, 4)
	stream.Rate = 34
	stream.Size = sizes(4.4, 2.8, 0)
	local sparks = particles("Sparks", impact)
	sparks.Rate = 40
	sparks.Speed = NumberRange.new(30, 84)
	sparks.Drag = 1.5
	sparks.Acceleration = Vector3.new(0, -70, 0)
	sparks.Lifetime = NumberRange.new(0.3, 0.7)
	sparks.Size = sizes(3.2, 1.6, 0)
	local smoke = particles("Smoke", impact)
	smoke.Texture = SMOKE
	smoke.Color = ColorSequence.new(rgb(255, 190, 84), rgb(62, 66, 78))
	smoke.LightEmission = 0.35
	smoke.LightInfluence = 0.4
	smoke.Rate = 16
	smoke.Lifetime = NumberRange.new(0.7, 1.4)
	smoke.Speed = NumberRange.new(8, 22)
	smoke.Drag = 2
	smoke.Acceleration = Vector3.new(0, 14, 0)
	smoke.SpreadAngle = Vector2.new(100, 100)
	smoke.Size = sizes(5, 13, 18)
	smoke.Transparency = sizes(0.3, 0.6, 1)

	local forks = {} :: { Part }
	for index = 1, MOST_FORKS * FORK_SEGMENTS do
		forks[index] = part("BeamFork", WHITE, folder)
	end
	local knots = {} :: { Part }
	for index = 1, MOST_KNOTS do
		local knot = part("BeamKnot", WHITE, folder)
		knot.Shape = Enum.PartType.Ball
		knots[index] = knot
	end
	local scorches = {} :: { Scorch }
	for index = 1, SCORCHES do
		local mark = part("BeamScorch", rgb(255, 150, 70), folder)
		mark.Shape = Enum.PartType.Cylinder
		scorches[index] = { part = mark, startedAt = -math.huge }
	end

	local vfx: Vfx = {
		folder = folder,
		mouth = mouth,
		impact = impact,
		beams = beams,
		ball = ball,
		halo = halo,
		gather = gather,
		spray = spray,
		stream = stream,
		sparks = sparks,
		smoke = smoke,
		mouthLight = light(mouth),
		impactLight = light(impact),
		forks = forks,
		knots = knots,
		scorches = scorches,
	}
	self._vfx = vfx
	return vfx
end

local function paint(vfx: Vfx, form: KaijuForm.Form)
	local accent, core = form.accent, form.core
	local layers = {
		{ accent, accent },
		{ accent, accent:Lerp(core, 0.25) },
		{ WHITE, core },
	}
	for index, beam in vfx.beams do
		beam.Color = ColorSequence.new(layers[index][1], layers[index][2])
	end
	for _, emitter in { vfx.gather, vfx.spray, vfx.stream, vfx.sparks } do
		emitter.Color = ColorSequence.new(core, accent)
	end
	for _, glow in { vfx.mouthLight, vfx.impactLight } do
		glow.Color = accent
	end
	vfx.ball.Color = core
	vfx.halo.Color = accent
	for _, fork in vfx.forks do
		fork.Color = accent
	end
	for _, knot in vfx.knots do
		knot.Color = core
	end
end

-- Redraws the forks along new jagged paths that start and end on the beam.
local function drawForks(vfx: Vfx, origin: Vector3, target: Vector3, count: number, scale: number)
	local frame = CFrame.lookAt(origin, target)
	local length = (target - origin).Magnitude
	local reach = math.min(FORK_REACH * scale, length * 0.08)
	for fork = 1, count do
		local previous = origin
		for segment = 1, FORK_SEGMENTS do
			local along = segment / FORK_SEGMENTS
			local spread = if segment == FORK_SEGMENTS then 0 else reach
			local point = (frame * CFrame.new(
				(math.random() * 2 - 1) * spread,
				(math.random() * 2 - 1) * spread,
				-length * along
			)).Position
			local bolt = vfx.forks[(fork - 1) * FORK_SEGMENTS + segment]
			local thickness = (0.4 + math.random() * 0.6) * scale
			bolt.Size =
				Vector3.new(thickness, thickness, math.max(0.1, (point - previous).Magnitude))
			bolt.CFrame = CFrame.lookAt(previous:Lerp(point, 0.5), point + Vector3.new(0, 1e-3, 0))
			bolt.Transparency = 0
			previous = point
		end
	end
end

-- Knots of light, evenly spaced, racing down the beam.
local function drawKnots(vfx: Vfx, origin: Vector3, target: Vector3, count: number, size: number)
	local offset = target - origin
	local length = offset.Magnitude
	local along = os.clock() * KNOT_SPEED / length
	for index = 1, count do
		local knot = vfx.knots[index]
		local share = (along + index / count) % 1
		-- They swell out of the mouth and come apart where it lands.
		knot.Size = Vector3.one * size * math.min(1, share * 6, (1 - share) * 8 + 0.2)
		knot.CFrame = CFrame.new(origin + offset * share)
		knot.Transparency = 0.25
	end
end

-- Leaves a glowing burn that cools to soot.
function BeamVisual:_scorch(vfx: Vfx, position: Vector3, normal: Vector3)
	if (position - self._scorchedAt).Magnitude < SCORCH_SPACING then
		return
	end
	self._scorchedAt = position
	self._scorchIndex = self._scorchIndex % SCORCHES + 1
	local mark = vfx.scorches[self._scorchIndex]
	local width = 6 + math.random() * 3
	mark.startedAt = os.clock()
	mark.part.Size = Vector3.new(0.35, width, width)
	mark.part.CFrame = CFrame.lookAt(position + normal * 0.12, position + normal)
		* CFrame.Angles(0, math.rad(90), 0)
end

local function coolScorches(vfx: Vfx, now: number): boolean
	local any = false
	for _, mark in vfx.scorches do
		local age = now - mark.startedAt
		if age < SCORCH_SECONDS then
			any = true
			local heat = math.clamp(1 - age / 1.3, 0, 1)
			mark.part.Color = rgb(34, 28, 34):Lerp(rgb(255, 176, 92), heat)
			mark.part.Material = if heat > 0 then Enum.Material.Neon else Enum.Material.Slate
			-- See-through, because on a front with balconies the mark hangs in the air.
			mark.part.Transparency = 0.45
				+ 0.55 * math.clamp((age - 2.8) / (SCORCH_SECONDS - 2.8), 0, 1)
		elseif mark.part.Transparency < 1 then
			mark.part.Transparency = 1
		end
	end
	return any
end

function BeamVisual:_showBall(vfx: Vfx, size: number, clear: number)
	local flicker = 1 + math.sin(os.clock() * 47) * 0.07
	vfx.ball.Size = Vector3.one * math.max(0.1, size * flicker)
	vfx.halo.Size = Vector3.one * math.max(0.1, size * 1.9 * flicker)
	vfx.ball.CFrame = CFrame.new(self._origin)
	vfx.halo.CFrame = vfx.ball.CFrame
	vfx.ball.Transparency = clear
	vfx.halo.Transparency = 0.68 + 0.32 * clear
end

function BeamVisual:_ignite(vfx: Vfx, now: number)
	self._phase = "Fire"
	self._firesAt = now
	vfx.gather.Enabled = false
	vfx.spray.Enabled = true
	vfx.spray:Emit(24)
	vfx.stream.Enabled = true
	for _, beam in vfx.beams do
		beam.Enabled = true
	end
	Sfx.Play("BeamStart", self._origin)
	if not self._sound then
		self._sound = Sfx.Loop("Beam", self._origin)
	end
	-- The blast kicks up whatever is lying under the kaiju's chin.
	DustPool.Burst(CFrame.new(self._origin - Vector3.new(0, 28, 0)), {
		count = 14,
		size = 15,
		speed = 44,
		lifetime = 1.1,
		color = rgb(170, 162, 176),
		area = Vector3.new(16, 2, 16),
		spread = 85,
		opacity = 0.4,
	})
end

function BeamVisual:_step(dt: number)
	local vfx = self:_ensure()
	local now = os.clock()
	local burning = coolScorches(vfx, now)
	if self._phase == "Idle" then
		if not burning and self._connection then
			self._connection:Disconnect()
			self._connection = nil
		end
		return
	end
	local character = self._character
	local mouth = if character and character.Parent then BeamAim.Mouth(character) else nil
	if mouth then
		self._origin = mouth
	end
	local origin = self._origin

	if self._phase == "Charge" then
		local alpha = math.clamp(
			(now - self._startedAt) / math.max(0.05, self._firesAt - self._startedAt),
			0,
			1
		)
		vfx.mouth.CFrame = CFrame.new(origin)
		self:_showBall(vfx, (1.5 + 6.5 * alpha * alpha) * self._scale, 0.15)
		vfx.mouthLight.Brightness = 1.4 * alpha
		if now >= self._firesAt then
			self:_ignite(vfx, now)
		end
		return
	end

	local normal: Vector3? = nil
	local hit = self._wantedHit
	if self._phase == "Fire" then
		local trace = self._trace
		if trace then
			self._target, normal, hit = trace(dt, origin)
		elseif self._wanted then
			-- Told five times a second; glide between the answers.
			self._target = self._target:Lerp(self._wanted, 1 - math.exp(-dt * 13))
		end
	end
	local target = self._target
	local length = (target - origin).Magnitude
	if length < 0.5 then
		return
	end
	local age = now - self._firesAt
	local swell = self._scale * (1 + 0.9 * math.exp(-age / BURST_SECONDS * 3))
	-- A slow throb and a fast shimmer keep it from looking like a painted line.
	local pulse = swell * (1 + math.sin(now * 23) * 0.07 + math.sin(now * 61) * 0.05)
	if self._phase == "Fade" then
		local left = 1 - (now - self._startedAt) / FADE_SECONDS
		if left <= 0 then
			self:_hide(vfx)
			self._phase = "Idle"
			return
		end
		pulse *= left * left
	end
	vfx.mouth.CFrame = CFrame.lookAt(origin, target)
	vfx.impact.WorldPosition = target
	local wave = math.sin(now * 18) * math.min(3.5, length * 0.012)
	for index, beam in vfx.beams do
		beam.Width0 = WIDTHS[index] * pulse * STARTS[index]
		beam.Width1 = WIDTHS[index] * pulse
		beam.CurveSize0 = if index == 3 then 0 else wave
		beam.CurveSize1 = if index == 3 then 0 else -wave * 0.7
	end
	self:_showBall(vfx, 7.5 * pulse, if self._phase == "Fade" then 0.4 else 0.05)
	vfx.mouthLight.Brightness = 1.6 * pulse
	if self._phase == "Fade" then
		return
	end
	if self._sound then
		self._sound:MoveTo(origin)
	end
	if now - self._forkedAt >= FORK_INTERVAL then
		self._forkedAt = now
		drawForks(vfx, origin, target, self._forks, self._scale)
	end
	drawKnots(vfx, origin, target, self._knots, 8.5 * self._scale)
	local seconds = math.clamp(length / 380, 0.18, 1.1)
	vfx.stream.Lifetime = NumberRange.new(seconds * 0.8, seconds)
	vfx.stream.Speed = NumberRange.new(length / seconds * 0.9, length / seconds)
	vfx.sparks.Enabled = hit
	vfx.smoke.Enabled = hit
	vfx.impactLight.Brightness = if hit then 5 * pulse else 0
	if hit then
		if normal then
			self:_scorch(vfx, target, normal)
		end
		if now - self._thumpAt >= THUMP_SECONDS then
			self._thumpAt = now
			vfx.sparks:Emit(10)
			vfx.smoke:Emit(3)
			if self._onThump then
				self._onThump()
			end
		end
	end
end

function BeamVisual:_hide(vfx: Vfx)
	for _, beam in vfx.beams do
		beam.Enabled = false
	end
	for _, bolt in vfx.forks do
		bolt.Transparency = 1
	end
	for _, knot in vfx.knots do
		knot.Transparency = 1
	end
	for _, emitter in { vfx.gather, vfx.spray, vfx.stream, vfx.sparks, vfx.smoke } do
		emitter.Enabled = false
	end
	vfx.ball.Transparency = 1
	vfx.halo.Transparency = 1
	vfx.mouthLight.Brightness = 0
	vfx.impactLight.Brightness = 0
end

function BeamVisual:_run()
	if not self._connection then
		-- After the camera and the aim have moved the head for this frame.
		self._connection = RunService.PreRender:Connect(function(dt)
			self:_step(dt)
		end)
	end
end

-- Starts a beam: it builds up for `seconds`, then fires until Finish. The player
-- who fires it says where it lands; for everybody else, Track does.
function BeamVisual:Charge(character: Model, seconds: number, trace: Trace?)
	local vfx = self:_ensure()
	self:_hide(vfx)
	self._character = character
	local hot = KaijuGrowth.Has(character, KaijuGrowth.Power)
	local level = KaijuForm.Level(character)
	self._scale = KaijuGrowth.Size(character) * (if hot then 1.35 else 1)
	local calm = Players.LocalPlayer:GetAttribute("ReducedEffects") == true
	self._forks = if calm then FORKS else math.min(FORKS + level, MOST_FORKS)
	self._knots = if calm then 0 else level * KNOTS_PER_LEVEL
	paint(vfx, KaijuForm.Of(character))
	vfx.sparks.Size = sizes(3.2 * self._scale, 1.6 * self._scale, 0)
	vfx.smoke.Size = sizes(5 * self._scale, 13 * self._scale, 18 * self._scale)
	self._trace = trace
	self._wanted = nil
	self._wantedHit = false
	self._origin = BeamAim.Mouth(character) or character:GetPivot().Position
	local root = character.PrimaryPart
	self._target = self._origin
		+ (if root then root.CFrame.LookVector else Vector3.zAxis)
			* Config.Combat.BeamRange
			* 0.4
	self._phase = "Charge"
	self._startedAt = os.clock()
	self._firesAt = self._startedAt + seconds
	vfx.mouth.CFrame = CFrame.new(self._origin)
	vfx.gather.Enabled = true
	Sfx.Play("BeamCharge", self._origin)
	self:_run()
end

-- Where somebody else's beam has got to.
function BeamVisual:Track(character: Model?, target: Vector3, hit: boolean)
	if character and self._phase ~= "Fire" and self._phase ~= "Charge" then
		-- Joined halfway through.
		self:Charge(character, 0)
	end
	if not self._wanted then
		self._target = target
	end
	self._wanted = target
	self._wantedHit = hit
end

function BeamVisual:Finish()
	if self._sound then
		self._sound:Stop()
		self._sound = nil
	end
	local vfx = self._vfx
	if not vfx or self._phase == "Idle" or self._phase == "Fade" then
		return
	end
	local fired = self._phase == "Fire"
	self:_hide(vfx)
	if not fired then
		self._phase = "Idle"
		return
	end
	for _, beam in vfx.beams do
		beam.Enabled = true
	end
	self._phase = "Fade"
	self._startedAt = os.clock()
	-- Breath left over.
	DustPool.Burst(CFrame.new(self._origin), {
		count = 9,
		size = 9,
		speed = 12,
		lifetime = 1.5,
		color = rgb(206, 196, 220),
		area = Vector3.new(4, 2, 4),
		spread = 60,
		opacity = 0.4,
		acceleration = Vector3.new(0, 12, 0),
	})
end

function BeamVisual:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	if self._sound then
		self._sound:Stop()
		self._sound = nil
	end
	local vfx = self._vfx
	self._vfx = nil
	self._phase = "Idle"
	if vfx then
		vfx.folder:Destroy()
		vfx.mouth:Destroy()
		vfx.impact:Destroy()
	end
end

return BeamVisual
