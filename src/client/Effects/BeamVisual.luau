--!strict

-- Brontide's lightning beam: a solid white-hot core in a violet glow, with forks
-- that jump around it. Each firing kaiju on screen owns one of these, so the
-- caster and every other player draw exactly the same effect.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local Sfx = require(script.Parent.Sfx)

type BeamVfx = {
	forks: { Part },
	originAttachment: Attachment,
	impactAttachment: Attachment,
	beams: { Beam },
	streamParticles: ParticleEmitter,
	mouthParticles: ParticleEmitter,
	impactSparks: ParticleEmitter,
	impactSmoke: ParticleEmitter,
	impactLight: PointLight,
}

local WIDTHS = { 15, 7.5, 3 }
local FORKS = 2
local FORK_SEGMENTS = 9
local FORK_REACH = 5.5
local FORK_INTERVAL = 0.05
local FORK_COLOR = Color3.fromRGB(160, 108, 255)

local BeamVisual = {}
BeamVisual.__index = BeamVisual

function BeamVisual.new(onImpact: (() -> ())?)
	local self = setmetatable({}, BeamVisual)
	self._onImpact = onImpact
	self._vfx = nil :: BeamVfx?
	self._fadeTweens = {} :: { Tween }
	self._token = 0
	self._lastImpactAt = -math.huge
	self._forkedAt = -math.huge
	self._sound = nil :: Sfx.LoopHandle?
	return self
end

function BeamVisual:_ensure(): BeamVfx
	local existing = self._vfx
	if existing and existing.originAttachment.Parent and existing.impactAttachment.Parent then
		return existing
	end

	local originAttachment = Instance.new("Attachment")
	originAttachment.Name = "BrontideBeamOrigin"
	originAttachment.Parent = workspace.Terrain
	local impactAttachment = Instance.new("Attachment")
	impactAttachment.Name = "BrontideBeamImpact"
	impactAttachment.Parent = workspace.Terrain

	local beams = {} :: { Beam }
	local function createBeam(
		name: string,
		width: number,
		color: ColorSequence,
		transparency: NumberSequence,
		zOffset: number
	): Beam
		local beam = Instance.new("Beam")
		beam.Name = name
		beam.Attachment0 = originAttachment
		beam.Attachment1 = impactAttachment
		beam.Width0 = width
		beam.Width1 = width * 0.82
		beam.Color = color
		beam.Transparency = transparency
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = 5
		beam.FaceCamera = true
		beam.Segments = 10
		beam.ZOffset = zOffset
		beam.Enabled = false
		beam.Parent = originAttachment
		table.insert(beams, beam)
		return beam
	end

	createBeam(
		"EnergyCorona",
		WIDTHS[1],
		ColorSequence.new(Color3.fromRGB(86, 24, 168), Color3.fromRGB(198, 86, 255)),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9),
			NumberSequenceKeypoint.new(0.5, 0.82),
			NumberSequenceKeypoint.new(1, 0.88),
		}),
		0
	)
	createBeam(
		"EnergyFlow",
		WIDTHS[2],
		ColorSequence.new(Color3.fromRGB(168, 78, 255), Color3.fromRGB(232, 176, 255)),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.62),
			NumberSequenceKeypoint.new(0.5, 0.5),
			NumberSequenceKeypoint.new(1, 0.58),
		}),
		0.02
	)
	createBeam(
		"EnergyCore",
		WIDTHS[3],
		ColorSequence.new(Color3.fromRGB(255, 248, 255), Color3.fromRGB(246, 218, 255)),
		NumberSequence.new(0.02),
		0.04
	)

	local streamParticles = Instance.new("ParticleEmitter")
	streamParticles.Name = "BeamStreamParticles"
	streamParticles.Color =
		ColorSequence.new(Color3.fromRGB(250, 226, 255), Color3.fromRGB(148, 58, 236))
	streamParticles.LightEmission = 1
	streamParticles.LightInfluence = 0
	streamParticles.Orientation = Enum.ParticleOrientation.VelocityParallel
	streamParticles.EmissionDirection = Enum.NormalId.Front
	streamParticles.SpreadAngle = Vector2.new(4, 4)
	streamParticles.Rate = 30
	streamParticles.Speed = NumberRange.new(200, 220)
	streamParticles.Lifetime = NumberRange.new(0.3, 0.45)
	streamParticles.Drag = 0
	streamParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.8),
		NumberSequenceKeypoint.new(0.65, 2.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	streamParticles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.8, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	streamParticles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	streamParticles.Enabled = false
	streamParticles.Parent = originAttachment

	local mouthParticles = streamParticles:Clone()
	mouthParticles.Name = "BeamMouthParticles"
	mouthParticles.Orientation = Enum.ParticleOrientation.FacingCamera
	mouthParticles.EmissionDirection = Enum.NormalId.Top
	mouthParticles.SpreadAngle = Vector2.new(180, 180)
	mouthParticles.Rate = 42
	mouthParticles.Speed = NumberRange.new(2, 8)
	mouthParticles.Lifetime = NumberRange.new(0.12, 0.28)
	mouthParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 5.5),
		NumberSequenceKeypoint.new(0.45, 2.4),
		NumberSequenceKeypoint.new(1, 0),
	})
	mouthParticles.Enabled = false
	mouthParticles.Parent = originAttachment

	local impactSparks = streamParticles:Clone()
	impactSparks.Name = "BeamImpactSparks"
	impactSparks.Orientation = Enum.ParticleOrientation.FacingCamera
	impactSparks.EmissionDirection = Enum.NormalId.Top
	impactSparks.SpreadAngle = Vector2.new(180, 180)
	impactSparks.Rate = 22
	impactSparks.Speed = NumberRange.new(22, 58)
	impactSparks.Lifetime = NumberRange.new(0.2, 0.48)
	impactSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	impactSparks.Enabled = false
	impactSparks.Parent = impactAttachment

	local impactSmoke = Instance.new("ParticleEmitter")
	impactSmoke.Name = "BeamImpactSmoke"
	impactSmoke.Color = ColorSequence.new(Color3.fromRGB(255, 190, 84), Color3.fromRGB(62, 78, 88))
	impactSmoke.LightEmission = 0.45
	impactSmoke.LightInfluence = 0.25
	impactSmoke.Rate = 10
	impactSmoke.Lifetime = NumberRange.new(0.45, 0.8)
	impactSmoke.Speed = NumberRange.new(5, 14)
	impactSmoke.Drag = 3
	impactSmoke.SpreadAngle = Vector2.new(120, 120)
	impactSmoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3),
		NumberSequenceKeypoint.new(0.55, 8),
		NumberSequenceKeypoint.new(1, 0),
	})
	impactSmoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	impactSmoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	impactSmoke.Enabled = false
	impactSmoke.Parent = impactAttachment

	local impactLight = Instance.new("PointLight")
	impactLight.Name = "BeamImpactLight"
	impactLight.Color = Color3.fromRGB(204, 128, 255)
	impactLight.Brightness = 4
	impactLight.Range = 28
	impactLight.Shadows = false
	impactLight.Enabled = false
	impactLight.Parent = impactAttachment

	local forks = {} :: { Part }
	for _ = 1, FORKS * FORK_SEGMENTS do
		local part = Instance.new("Part")
		part.Name = "BeamFork"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = FORK_COLOR
		table.insert(forks, part)
	end

	local vfx: BeamVfx = {
		forks = forks,
		originAttachment = originAttachment,
		impactAttachment = impactAttachment,
		beams = beams,
		streamParticles = streamParticles,
		mouthParticles = mouthParticles,
		impactSparks = impactSparks,
		impactSmoke = impactSmoke,
		impactLight = impactLight,
	}
	self._vfx = vfx
	return vfx
end

function BeamVisual:_cancelFades()
	for _, tween in self._fadeTweens do
		tween:Cancel()
	end
	table.clear(self._fadeTweens)
end

-- Redraws the forks along new jagged paths that start and end on the beam.
function BeamVisual:_fork(vfx: BeamVfx, origin: Vector3, target: Vector3)
	local now = os.clock()
	if now - self._forkedAt < FORK_INTERVAL then
		return
	end
	self._forkedAt = now
	local frame = CFrame.lookAt(origin, target)
	local length = (target - origin).Magnitude
	local reach = math.min(FORK_REACH, length * 0.08)
	for fork = 1, FORKS do
		local previous = origin
		for segment = 1, FORK_SEGMENTS do
			local along = segment / FORK_SEGMENTS
			local spread = if segment == FORK_SEGMENTS then 0 else reach
			local point = (frame * CFrame.new(
				(math.random() * 2 - 1) * spread,
				(math.random() * 2 - 1) * spread,
				-length * along
			)).Position
			local part = vfx.forks[(fork - 1) * FORK_SEGMENTS + segment]
			local thickness = 0.35 + math.random() * 0.55
			part.Size = Vector3.new(thickness, thickness, (point - previous).Magnitude)
			part.CFrame = CFrame.lookAt(previous:Lerp(point, 0.5), point)
			part.Parent = workspace
			previous = point
		end
	end
end

local function hideForks(vfx: BeamVfx)
	for _, part in vfx.forks do
		part.Parent = nil
	end
end

function BeamVisual:Emit(origin: Vector3, target: Vector3, hit: boolean)
	local delta = target - origin
	local length = delta.Magnitude
	if length < 0.1 then
		return
	end

	self._token += 1
	self:_cancelFades()
	local vfx = self:_ensure()
	if not self._sound then
		self._sound = Sfx.Loop("Beam", origin)
	end
	if self._sound then
		self._sound:MoveTo(origin)
	end
	vfx.originAttachment.CFrame = CFrame.lookAt(origin, target)
	vfx.impactAttachment.Position = target
	self:_fork(vfx, origin, target)
	local wave = math.sin(os.clock() * 18) * math.min(3.5, length * 0.012)
	for index, beam in vfx.beams do
		beam.Width0 = WIDTHS[index]
		beam.Width1 = WIDTHS[index] * 0.82
		beam.CurveSize0 = if index == 3 then 0 else wave
		beam.CurveSize1 = if index == 3 then 0 else -wave * 0.7
		beam.Enabled = true
	end
	local particleLifetime = math.clamp(length / 360, 0.22, 1.1)
	local particleSpeed = length / particleLifetime
	vfx.streamParticles.Lifetime = NumberRange.new(particleLifetime * 0.82, particleLifetime)
	vfx.streamParticles.Speed = NumberRange.new(particleSpeed * 0.9, particleSpeed)
	vfx.streamParticles.Enabled = true
	vfx.mouthParticles.Enabled = true
	vfx.impactSparks.Enabled = hit
	vfx.impactSmoke.Enabled = hit
	vfx.impactLight.Enabled = hit

	local now = os.clock()
	if hit and now - self._lastImpactAt >= Config.Combat.BeamSampleIntervalSeconds * 0.9 then
		self._lastImpactAt = now
		if self._onImpact then
			self._onImpact()
		end
		vfx.impactSparks:Emit(12)
		vfx.impactSmoke:Emit(4)
	end
end

function BeamVisual:Finish()
	if self._sound then
		self._sound:Stop()
		self._sound = nil
	end
	local vfx = self._vfx
	if not vfx then
		return
	end
	self._token += 1
	local visualToken = self._token
	self:_cancelFades()
	hideForks(vfx)
	vfx.streamParticles.Enabled = false
	vfx.mouthParticles.Enabled = false
	vfx.impactSparks.Enabled = false
	vfx.impactSmoke.Enabled = false
	vfx.impactLight.Enabled = false
	for _, beam in vfx.beams do
		local tween = TweenService:Create(
			beam,
			TweenInfo.new(
				Config.Combat.BeamVisualSeconds,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			),
			{ Width0 = 0, Width1 = 0 }
		)
		table.insert(self._fadeTweens, tween)
		tween:Play()
	end
	task.delay(Config.Combat.BeamVisualSeconds, function()
		if self._token ~= visualToken then
			return
		end
		for _, beam in vfx.beams do
			beam.Enabled = false
		end
		vfx.streamParticles:Clear()
		vfx.mouthParticles:Clear()
		vfx.impactSparks:Clear()
		vfx.impactSmoke:Clear()
	end)
end

function BeamVisual:Destroy()
	if self._sound then
		self._sound:Stop()
		self._sound = nil
	end
	self:_cancelFades()
	local vfx = self._vfx
	self._vfx = nil
	if not vfx then
		return
	end
	for _, part in vfx.forks do
		part:Destroy()
	end
	vfx.originAttachment:Destroy()
	vfx.impactAttachment:Destroy()
end

return BeamVisual
