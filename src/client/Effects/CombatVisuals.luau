--!strict

-- One-shot combat effects shared by the attacker's own prediction and by
-- everyone else watching the fight.
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local DustPool = require(script.Parent.DustPool)
local Sfx = require(script.Parent.Sfx)

local CombatVisuals = {}

function CombatVisuals.Flash(position: Vector3, color: Color3, size: number)
	local flash = Instance.new("Part")
	flash.Name = "KaijuImpactFlash"
	flash.Shape = Enum.PartType.Ball
	flash.Size = Vector3.new(size, size, size)
	flash.CFrame = CFrame.new(position)
	flash.Color = color
	flash.Material = Enum.Material.Neon
	flash.Transparency = 0.08
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanTouch = false
	flash.CanQuery = false
	flash.CastShadow = false
	flash.Parent = workspace

	TweenService:Create(
		flash,
		TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(size * 2.8, size * 2.8, size * 2.8), Transparency = 1 }
	):Play()
	Debris:AddItem(flash, 0.25)
end

function CombatVisuals.Charge(character: Model?)
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not rootPart or not rootPart:IsA("BasePart") then
		return
	end

	Sfx.Play("Charge", rootPart.Position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "ChargeEnergyBurst"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(224, 255, 251)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(53, 225, 211)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(31, 126, 155)),
	})
	emitter.LightEmission = 0.9
	emitter.Lifetime = NumberRange.new(0.28, 0.48)
	emitter.Speed = NumberRange.new(16, 28)
	emitter.Drag = 4
	emitter.SpreadAngle = Vector2.new(28, 28)
	emitter.EmissionDirection = Enum.NormalId.Back
	emitter.Rate = 0
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.8),
		NumberSequenceKeypoint.new(0.45, 1.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.7, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Parent = rootPart
	emitter:Emit(28)
	Debris:AddItem(emitter, 1)

	local highlight = Instance.new("Highlight")
	highlight.Name = "ChargeEnergyHighlight"
	highlight.Adornee = character
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.FillColor = Color3.fromRGB(53, 225, 211)
	highlight.FillTransparency = 0.72
	highlight.OutlineColor = Color3.fromRGB(224, 255, 251)
	highlight.OutlineTransparency = 0.08
	highlight.Parent = character

	TweenService:Create(
		highlight,
		TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ FillTransparency = 1, OutlineTransparency = 1 }
	):Play()
	Debris:AddItem(highlight, 0.45)
end

function CombatVisuals.SmashImpact(position: Vector3, hit: boolean)
	Sfx.Play(if hit then "SmashHit" else "SmashMiss", position)
	DustPool.Burst(CFrame.new(position), {
		count = if hit then 16 else 7,
		size = 13,
		speed = 30,
		lifetime = 1.3,
		color = if hit then Color3.fromRGB(176, 158, 134) else Color3.fromRGB(150, 152, 150),
		area = Vector3.new(10, 8, 10),
		spread = 80,
		opacity = 0.55,
	})
end

function CombatVisuals.BlasterShot(origin: Vector3, target: Vector3, hit: boolean)
	local delta = target - origin
	local length = delta.Magnitude
	if length < 0.1 then
		return
	end

	Sfx.Play("Blaster", origin)
	local tracer = Instance.new("Part")
	tracer.Name = "HumanBlasterTracer"
	tracer.Size = Vector3.new(0.18, 0.18, length)
	tracer.CFrame = CFrame.lookAt(origin + delta * 0.5, target)
	tracer.Color = if hit then Color3.fromRGB(255, 211, 84) else Color3.fromRGB(86, 190, 255)
	tracer.Material = Enum.Material.Neon
	tracer.Transparency = 0.05
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanTouch = false
	tracer.CanQuery = false
	tracer.CastShadow = false
	tracer.Parent = workspace

	TweenService:Create(
		tracer,
		TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1 }
	):Play()
	Debris:AddItem(tracer, 0.15)
	CombatVisuals.Flash(target, tracer.Color, if hit then 0.8 else 0.35)
end

return table.freeze(CombatVisuals)
