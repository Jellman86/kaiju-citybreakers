--!strict

-- One-shot combat effects shared by the attacker's own prediction and by
-- everyone else watching the fight.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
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

local function reducedEffects(): boolean
	return Players.LocalPlayer:GetAttribute("ReducedEffects") == true
end

-- Runs `step` every frame for `seconds`, then `finish`.
local function animate(
	seconds: number,
	step: (elapsed: number, dt: number) -> (),
	finish: (() -> ())?
)
	local startedAt = os.clock()
	local connection: RBXScriptConnection
	connection = RunService.PreRender:Connect(function(dt)
		local elapsed = os.clock() - startedAt
		if elapsed >= seconds then
			connection:Disconnect()
			if finish then
				finish()
			end
			return
		end
		step(elapsed, dt)
	end)
end

-- Lumps thrown out of a blow, falling back under their own weight.
local function fling(
	center: Vector3,
	count: number,
	speed: number,
	size: number,
	color: Color3,
	material: Enum.Material?
)
	local random = Random.new()
	local lumps = {} :: { { part: Part, velocity: Vector3, spin: CFrame } }
	for _ = 1, if reducedEffects() then count // 2 else count do
		local heading = random:NextNumber(0, math.pi * 2)
		local lump = effectPart(
			"FlungRock",
			Vector3.new(1, random:NextNumber(0.6, 1), random:NextNumber(0.7, 1.2))
				* size
				* random:NextNumber(0.5, 1.2),
			color:Lerp(Color3.new(), random:NextNumber(0, 0.35)),
			material or Enum.Material.Slate
		)
		lump.CFrame = CFrame.new(center)
			* CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0)
		table.insert(lumps, {
			part = lump,
			velocity = Vector3.new(
				math.cos(heading) * speed * random:NextNumber(0.4, 1),
				speed * random:NextNumber(0.6, 1.3),
				math.sin(heading) * speed * random:NextNumber(0.4, 1)
			),
			spin = CFrame.Angles(random:NextNumber(-0.2, 0.2), 0, random:NextNumber(-0.2, 0.2)),
		})
	end
	animate(1.5, function(elapsed, dt)
		for _, lump in lumps do
			lump.velocity -= Vector3.new(0, 120 * dt, 0)
			lump.part.CFrame = (lump.part.CFrame + lump.velocity * dt) * lump.spin
			lump.part.Transparency = math.clamp((elapsed - 1.1) / 0.4, 0, 1)
		end
	end, function()
		for _, lump in lumps do
			lump.part:Destroy()
		end
	end)
end

-- Bits of machine, thrown a long way.
function CombatVisuals.Scrap(
	center: Vector3,
	count: number,
	speed: number,
	size: number,
	color: Color3
)
	fling(center, count, speed, size, color, Enum.Material.CorrodedMetal)
end

-- Fire, a hard flash, rolling smoke and a thump that reaches the camera.
function CombatVisuals.Explosion(position: Vector3, radius: number)
	Sfx.Play("BigExplosion", position, math.clamp(radius / 20, 0.6, 1.3))
	CameraShake.AddAt(position, math.clamp(radius / 40, 0.2, 0.6), radius * 14)
	local flash = effectPart(
		"ExplosionFlash",
		Vector3.one * radius * 0.5,
		Color3.fromRGB(255, 232, 178),
		Enum.Material.Neon
	)
	flash.Shape = Enum.PartType.Ball
	flash.CFrame = CFrame.new(position)
	flash.Transparency = 0.05
	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 176, 92)
	glow.Range = math.min(60, radius * 3)
	glow.Brightness = 3.5
	glow.Parent = flash
	TweenService:Create(
		flash,
		TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.one * radius * 1.15, Transparency = 1 }
	):Play()
	TweenService:Create(glow, TweenInfo.new(0.35), { Brightness = 0 }):Play()
	Debris:AddItem(flash, 0.4)
	DustPool.Burst(CFrame.new(position), {
		count = 14,
		size = radius * 0.62,
		speed = radius * 1.5,
		lifetime = 0.5,
		color = Color3.fromRGB(255, 140, 52),
		area = Vector3.one * radius * 0.2,
		spread = 180,
		glow = 1,
		opacity = 0.75,
	})
	DustPool.Burst(CFrame.new(position + Vector3.new(0, radius * 0.2, 0)), {
		count = if reducedEffects() then 5 else 11,
		size = radius * 0.8,
		speed = radius * 0.8,
		lifetime = 2.1,
		color = Color3.fromRGB(66, 62, 62),
		area = Vector3.one * radius * 0.4,
		spread = 120,
		opacity = 0.7,
		acceleration = Vector3.new(0, 9, 0),
	})
	fling(position, 5, radius * 2.6, math.clamp(radius * 0.1, 0.7, 2.4), Color3.fromRGB(94, 86, 80))
end

-- A small crooked bolt, over in a blink.
function CombatVisuals.Zap(origin: Vector3, target: Vector3, color: Color3)
	Sfx.Play("Blaster", origin, 0.7)
	local random = Random.new()
	local from = origin
	local steps = 4
	for index = 1, steps do
		local to = origin:Lerp(target, index / steps)
		if index < steps then
			to += random:NextUnitVector() * (target - origin).Magnitude * 0.08
		end
		local length = (to - from).Magnitude
		if length > 0.1 then
			local bolt = effectPart(
				"Zap",
				Vector3.new(0.45, 0.45, length),
				color:Lerp(Color3.new(1, 1, 1), 0.45),
				Enum.Material.Neon
			)
			bolt.CFrame = CFrame.lookAt(from:Lerp(to, 0.5), to)
			TweenService:Create(bolt, TweenInfo.new(0.22), { Transparency = 1 }):Play()
			Debris:AddItem(bolt, 0.25)
		end
		from = to
	end
	CombatVisuals.Flash(target, color, 3.5)
end

local BOULDER_COLOR = Color3.fromRGB(116, 98, 82)

local function createBoulder(accent: Color3): Model
	local model = Instance.new("Model")
	model.Name = "Boulder"
	local core = effectPart("Rock", Vector3.new(13, 12, 14), BOULDER_COLOR, Enum.Material.Slate)
	core.Parent = model
	model.PrimaryPart = core
	-- A few slabs at odd angles read as one rough rock.
	for index, tilt in
		{ Vector3.new(38, 20, 12), Vector3.new(-24, 58, 40), Vector3.new(70, -30, 25) }
	do
		local slab = effectPart(
			"Rock",
			Vector3.new(12.5, 11, 12) * (1 - index * 0.03),
			BOULDER_COLOR:Lerp(Color3.new(), index * 0.07),
			Enum.Material.Slate
		)
		slab.CFrame = CFrame.fromOrientation(math.rad(tilt.X), math.rad(tilt.Y), math.rad(tilt.Z))
			+ Vector3.new((index - 2) * 1.6, (index % 2) * 1.2, (2 - index) * 1.1)
		slab.Parent = model
	end
	local seam = effectPart("Seam", Vector3.new(14.4, 1, 6), accent, Enum.Material.Neon)
	seam.CFrame = CFrame.Angles(math.rad(24), 0.7, math.rad(16))
	seam.Parent = model
	model.Parent = workspace
	return model
end

-- Torn out of the ground and heaved overhead, ready to throw.
function CombatVisuals.BoulderLift(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local seconds = Config.Combat.BoulderWindupSeconds
	Sfx.Play("Heave", root.Position)
	local boulder = createBoulder(KaijuRoster.Of(character).accent)
	local low = Vector3.new(0, -root.Size.Y * 0.9, -17)
	local high = Vector3.new(0, 31, -2)
	local away = Vector3.new(0, 27, -13)
	DustPool.Burst(root.CFrame * CFrame.new(low), {
		count = 14,
		size = 12,
		speed = 30,
		lifetime = 1.2,
		color = Color3.fromRGB(150, 128, 102),
		area = Vector3.new(12, 2, 12),
		spread = 70,
		opacity = 0.6,
	})
	animate(seconds, function(elapsed)
		local alpha = elapsed / seconds
		local offset = if alpha < 0.36
			then low
			elseif alpha < 0.84 then low:Lerp(
				high,
				math.sin((alpha - 0.36) / 0.48 * math.pi / 2)
			)
			else high:Lerp(away, (alpha - 0.84) / 0.16)
		boulder:PivotTo(root.CFrame * CFrame.new(offset) * CFrame.Angles(alpha, 0.4, 0))
	end, function()
		boulder:Destroy()
	end)
end

-- The throw itself, along the same curve the server worked out.
function CombatVisuals.Boulder(
	character: Model?,
	origin: Vector3,
	velocity: Vector3,
	target: Vector3,
	seconds: number
)
	local boulder = createBoulder(KaijuRoster.Of(character).accent)
	local fall = Vector3.new(0, -Config.Combat.BoulderGravity / 2, 0)
	local trailAt = 0
	animate(seconds, function(elapsed)
		boulder:PivotTo(
			CFrame.new(origin + velocity * elapsed + fall * elapsed * elapsed)
				* CFrame.Angles(elapsed * 5, elapsed * 2, 0)
		)
		if elapsed >= trailAt then
			trailAt = elapsed + 0.07
			DustPool.Burst(boulder:GetPivot(), {
				count = 2,
				size = 7,
				speed = 4,
				lifetime = 0.8,
				color = Color3.fromRGB(162, 142, 118),
				area = Vector3.one * 6,
				spread = 180,
				opacity = 0.4,
			})
		end
	end, function()
		boulder:Destroy()
		Sfx.Play("BoulderHit", target)
		CameraShake.AddAt(target, 0.7, 380)
		DustPool.Burst(CFrame.new(target), {
			count = 20,
			size = 20,
			speed = 46,
			lifetime = 1.8,
			color = Color3.fromRGB(170, 150, 124),
			area = Vector3.new(18, 6, 18),
			spread = 85,
			opacity = 0.65,
		})
		fling(target + Vector3.new(0, 3, 0), 12, 74, 3.6, BOULDER_COLOR)
	end)
end

-- Two huge hands meet: a wall of air and light rolls out along the ground.
function CombatVisuals.Clap(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local accent = KaijuRoster.Of(character).accent
	local center = (root.CFrame * CFrame.new(0, 14, -13)).Position
	local radius = Config.Combat.ClapRadius
	Sfx.Play("Thunder", center)
	CameraShake.AddAt(center, 0.8, 520)
	CombatVisuals.Flash(center, accent:Lerp(Color3.new(1, 1, 1), 0.6), 14)
	local dome = effectPart("ThunderDome", Vector3.one * 16, accent, Enum.Material.ForceField)
	dome.Shape = Enum.PartType.Ball
	dome.CFrame = CFrame.new(center)
	dome.Transparency = 0.3
	TweenService:Create(
		dome,
		TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.one * radius * 2, Transparency = 1 }
	):Play()
	Debris:AddItem(dome, 0.5)
	local random = Random.new()
	local count = if reducedEffects() then 6 else 12
	for index = 1, count do
		local heading = index / count * math.pi * 2 + random:NextNumber(-0.2, 0.2)
		local out = Vector3.new(math.cos(heading), 0, math.sin(heading))
		task.delay(random:NextNumber(0, 0.16), function()
			local reach = radius * random:NextNumber(0.5, 0.95)
			local ground =
				groundAt(center.X + out.X * reach, center.Z + out.Z * reach, root.Position.Y)
			if not ground then
				return
			end
			-- A jagged bolt from the hands to the ground.
			local previous = center
			local segments = 5
			for segment = 1, segments do
				local along = segment / segments
				local spread = if segment == segments then 0 else 7
				local point = center:Lerp(ground.Position, along)
					+ Vector3.new(
						random:NextNumber(-spread, spread),
						random:NextNumber(-spread, spread) + math.sin(along * math.pi) * 9,
						random:NextNumber(-spread, spread)
					)
				local bolt = effectPart(
					"ThunderBolt",
					Vector3.new(0.7, 0.7, (point - previous).Magnitude),
					accent:Lerp(Color3.new(1, 1, 1), 0.2),
					Enum.Material.Neon
				)
				bolt.CFrame = CFrame.lookAt(previous:Lerp(point, 0.5), point)
				TweenService:Create(
					bolt,
					TweenInfo.new(0.32, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
					{ Transparency = 1, Size = Vector3.new(0.1, 0.1, bolt.Size.Z) }
				):Play()
				Debris:AddItem(bolt, 0.4)
				previous = point
			end
			DustPool.Burst(ground, {
				count = 5,
				size = 13,
				speed = 40,
				lifetime = 0.9,
				color = Color3.fromRGB(186, 178, 196),
				area = Vector3.new(8, 2, 8),
				spread = 70,
				opacity = 0.45,
			})
		end)
	end
end

function CombatVisuals.CommanderShot(
	weaponId: string?,
	origin: Vector3,
	target: Vector3,
	hit: boolean
)
	if weaponId == "Launcher" then
		-- The rocket is drawn by whoever draws all the missiles.
		return
	elseif weaponId ~= "Longshot" then
		CombatVisuals.BlasterShot(origin, target, hit)
		return
	end
	local delta = target - origin
	if delta.Magnitude < 0.1 then
		return
	end
	Sfx.Play("Longshot", origin)
	local streak = effectPart(
		"LongshotStreak",
		Vector3.new(0.5, 0.5, delta.Magnitude),
		Color3.fromRGB(255, 232, 150),
		Enum.Material.Neon
	)
	streak.CFrame = CFrame.lookAt(origin + delta * 0.5, target)
	TweenService:Create(
		streak,
		TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1, Size = Vector3.new(0.05, 0.05, delta.Magnitude) }
	):Play()
	Debris:AddItem(streak, 0.45)
	CombatVisuals.Flash(target, Color3.fromRGB(255, 226, 140), if hit then 2.4 else 1)
end

return table.freeze(CombatVisuals)
