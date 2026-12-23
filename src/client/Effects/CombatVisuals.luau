--!strict

-- One-shot combat effects shared by the attacker's own prediction and by
-- everyone else watching the fight.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CameraShake = require(script.Parent.CameraShake)
local Config = require(ReplicatedStorage.Shared.Config)
local DustPool = require(script.Parent.DustPool)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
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

	local accent = KaijuRoster.Of(character).accent
	local pale = accent:Lerp(Color3.new(1, 1, 1), 0.8)
	Sfx.Play("Charge", rootPart.Position)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "ChargeEnergyBurst"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, pale),
		ColorSequenceKeypoint.new(0.35, accent),
		ColorSequenceKeypoint.new(1, accent:Lerp(Color3.new(), 0.45)),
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
	highlight.FillColor = accent
	highlight.FillTransparency = 0.72
	highlight.OutlineColor = pale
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

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }
groundParams.IgnoreWater = false

-- The ground under a point, and how it slopes. Nil over a drop.
local function groundAt(x: number, z: number, near: number): CFrame?
	local hit =
		workspace:Raycast(Vector3.new(x, near + 60, z), Vector3.new(0, -140, 0), groundParams)
	if not hit then
		return nil
	end
	return CFrame.lookAt(hit.Position, hit.Position + hit.Normal)
end

local function effectPart(name: string, size: Vector3, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = workspace
	return part
end

-- One tween after another. Two at once on the same property cancel each other,
-- even when the second has a delay.
local function appearThenGo(
	part: BasePart,
	delaySeconds: number,
	appear: TweenInfo,
	shown: { [string]: any },
	holdSeconds: number,
	leave: TweenInfo,
	gone: { [string]: any }
)
	task.delay(delaySeconds, function()
		TweenService:Create(part, appear, shown):Play()
		task.wait(appear.Time + holdSeconds)
		local last = TweenService:Create(part, leave, gone)
		last:Play()
		last.Completed:Wait()
		part:Destroy()
	end)
end

-- Fair warning: the ground glows under a kaiju that is about to bring its fists down.
-- Returns the spot, which is where the quake will land.
function CombatVisuals.QuakeWindup(character: Model): Vector3?
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return nil
	end
	local center = root.Position
	Sfx.Play("QuakeWindup", root.Position)
	local ground = groundAt(center.X, center.Z, center.Y)
	if not ground then
		return center
	end
	local accent = KaijuRoster.Of(character).accent
	local rings = Config.Combat.QuakeRings
	local warning = effectPart("QuakeWarning", Vector3.new(0.6, 8, 8), accent, Enum.Material.Neon)
	warning.Shape = Enum.PartType.Cylinder
	warning.Transparency = 0.86
	warning.CFrame = CFrame.new(ground.Position + Vector3.new(0, 0.6, 0))
		* CFrame.Angles(0, 0, math.rad(90))
	local reach = rings[#rings].radius * 2
	TweenService:Create(
		warning,
		TweenInfo.new(
			Config.Combat.QuakeWindupSeconds,
			Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out
		),
		{ Size = Vector3.new(0.6, reach, reach), Transparency = 0.93 }
	):Play()
	Debris:AddItem(warning, Config.Combat.QuakeWindupSeconds + 0.05)
	return center
end

-- Slabs of ground thrown up in widening rings, with glowing cracks between them.
function CombatVisuals.Quake(character: Model, center: Vector3?)
	if not center then
		return
	end
	local accent = KaijuRoster.Of(character).accent
	Sfx.Play("Quake", center)
	CameraShake.AddAt(center, 0.95, 700)
	local reduced = Players.LocalPlayer:GetAttribute("ReducedEffects") == true
	local random = Random.new()

	local cracks = if reduced then 5 else 9
	local outer = Config.Combat.QuakeRings[#Config.Combat.QuakeRings].radius
	for index = 1, cracks do
		local heading = (index + random:NextNumber(-0.25, 0.25)) / cracks * math.pi * 2
		local previous = groundAt(center.X, center.Z, center.Y)
		local distance = 10
		while previous and distance < outer * random:NextNumber(0.72, 1) do
			heading += random:NextNumber(-0.22, 0.22)
			distance += random:NextNumber(13, 21)
			local point = groundAt(
				center.X + math.cos(heading) * distance,
				center.Z + math.sin(heading) * distance,
				center.Y
			)
			if not point then
				break
			end
			local a, b = previous.Position, point.Position
			local width = 2.6 * (1 - distance / outer * 0.6)
			local crack = effectPart(
				"QuakeCrack",
				Vector3.new(width, 0.5, (b - a).Magnitude + 0.8),
				accent,
				Enum.Material.Neon
			)
			crack.CFrame = CFrame.lookAt(a:Lerp(b, 0.5) + Vector3.new(0, 0.15, 0), b)
			crack.Transparency = 1
			appearThenGo(
				crack,
				distance / outer * 0.3,
				TweenInfo.new(0.06),
				{ Transparency = 0.05 },
				0.7,
				TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Transparency = 1, Size = Vector3.new(0.1, 0.5, crack.Size.Z) }
			)
			previous = point
		end
	end

	for ringIndex, ring in Config.Combat.QuakeRings do
		task.delay((ringIndex - 1) * Config.Combat.QuakeRingIntervalSeconds, function()
			local slabs = if reduced then 6 else 9 + ringIndex * 3
			local radius = ring.radius * 0.86
			for index = 1, slabs do
				local heading = (index + random:NextNumber(-0.3, 0.3)) / slabs * math.pi * 2
				local x = center.X + math.cos(heading) * radius
				local z = center.Z + math.sin(heading) * radius
				local ground = groundAt(x, z, center.Y)
				if not ground then
					continue
				end
				local height = random:NextNumber(12, 22) * (1 - (ringIndex - 1) * 0.2)
				local slab = effectPart(
					"QuakeSlab",
					Vector3.new(random:NextNumber(7, 12), height, random:NextNumber(4, 6.5)),
					Color3.fromRGB(112, 94, 78)
						:Lerp(Color3.fromRGB(150, 128, 102), random:NextNumber()),
					Enum.Material.Slate
				)
				-- Leaning away from the blow, half buried.
				local up = CFrame.new(ground.Position)
					* CFrame.Angles(0, -heading - math.pi / 2, 0)
					* CFrame.Angles(
						math.rad(random:NextNumber(18, 38)),
						0,
						math.rad(random:NextNumber(-14, 14))
					)
				slab.CFrame = up * CFrame.new(0, -height, 0)
				appearThenGo(
					slab,
					0,
					TweenInfo.new(0.13, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
					{ CFrame = up * CFrame.new(0, height * 0.16, 0) },
					0.65,
					TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ CFrame = up * CFrame.new(0, -height, 0) }
				)
				if index % 2 == 0 then
					DustPool.Burst(CFrame.new(ground.Position), {
						count = 6,
						size = 17,
						speed = 26,
						lifetime = 1.5,
						color = Color3.fromRGB(168, 148, 122),
						area = Vector3.new(14, 2, 14),
						spread = 50,
						opacity = 0.5,
					})
				end
			end
		end)
	end
end

return table.freeze(CombatVisuals)
