--!strict

-- One-shot combat effects shared by the attacker's own prediction and by
-- everyone else watching the fight.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CameraShake = require(script.Parent.CameraShake)
local BlowRules = require(ReplicatedStorage.Shared.BlowRules)
local Config = require(ReplicatedStorage.Shared.Config)
local DustPool = require(script.Parent.DustPool)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local Homing = require(script.Parent.Homing)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local Look = require(script.Parent.Parent.Look)
local Sfx = require(script.Parent.Sfx)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local ShoveRules = require(ReplicatedStorage.Shared.ShoveRules)

-- assets/sky/sea_sky.py
local STREAKS = "rbxassetid://111704995833487"

local CombatVisuals = {}

-- One right by the camera is a wall of light with an edge to it, so it may not take up more
-- of the view than this.
local FLASH_SHARE = 0.1
-- What a shove drives before it.
local AIR, DUST = Color3.fromRGB(236, 240, 246), Color3.fromRGB(186, 176, 160)

function CombatVisuals.Flash(position: Vector3, color: Color3, size: number)
	local camera = workspace.CurrentCamera
	if camera then
		size = math.min(size, (camera.CFrame.Position - position).Magnitude * FLASH_SHARE)
	end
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

	local accent = KaijuForm.Of(character).accent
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
	CombatVisuals.Wake(character, rootPart)
end

function CombatVisuals.SmashImpact(
	character: Model?,
	position: Vector3,
	hit: boolean,
	-- Which blow of the row it was (BlowRules).
	blow: string?
)
	if blow == "Finish" then
		CombatVisuals.Finish(character, position)
	else
		Sfx.Play(if hit then "SmashHit" else "SmashMiss", position)
	end
	local growth = KaijuGrowth.Size(character)
	if KaijuGrowth.Has(character, KaijuGrowth.Smash) then
		CombatVisuals.Crack(character, position)
	end
	CombatVisuals.SmashBloom(character, position)
	DustPool.Burst(CFrame.new(position), {
		count = if hit then 16 else 7,
		size = 13 * growth,
		speed = 30 * growth,
		lifetime = 1.3,
		color = if hit then Color3.fromRGB(176, 158, 134) else Color3.fromRGB(150, 152, 150),
		area = Vector3.new(10, 8, 10),
		spread = 80,
		opacity = 0.55,
	})
end

function CombatVisuals.ChargeImpact(character: Model?, target: Vector3)
	local growth = KaijuGrowth.Size(character)
	CombatVisuals.Flash(target, Color3.fromRGB(255, 147, 61), 5 * growth)
	local form, level = KaijuForm.Of(character), KaijuForm.Level(character)
	if KaijuGrowth.Has(character, KaijuGrowth.Stride) then
		CombatVisuals.Shockring(target, 30, form.accent)
	elseif level > 0 then
		CombatVisuals.Shockring(target, 14 + 5 * level, form.accent)
	end
	if level > 1 then
		CombatVisuals.Sparks(target, form.accent, 10 * level, 50)
	end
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

-- Focused Power carries a quake further.
local function quakeReach(character: Model): number
	return if KaijuGrowth.Has(character, KaijuGrowth.Power)
		then Config.Combat.OverbeamRangeScale
		else 1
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
	local accent = KaijuForm.Of(character).accent
	local rings = Config.Combat.QuakeRings
	local warning = effectPart("QuakeWarning", Vector3.new(0.6, 8, 8), accent, Enum.Material.Neon)
	warning.Shape = Enum.PartType.Cylinder
	warning.Transparency = 0.86
	warning.CFrame = CFrame.new(ground.Position + Vector3.new(0, 0.6, 0))
		* CFrame.Angles(0, 0, math.rad(90))
	local reach = rings[#rings].radius * 2 * quakeReach(character)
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
	local form, level = KaijuForm.Of(character), KaijuForm.Level(character)
	local accent = form.accent
	Sfx.Play("Quake", center)
	CameraShake.AddAt(center, 0.95, 700)
	local reduced = Players.LocalPlayer:GetAttribute("ReducedEffects") == true
	local random = Random.new()

	local cracks = if reduced then 5 else 9
	local reachScale = quakeReach(character)
	local sizeScale = KaijuGrowth.Size(character) * reachScale
	local outer = Config.Combat.QuakeRings[#Config.Combat.QuakeRings].radius * reachScale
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
			local radius = ring.radius * 0.86 * reachScale
			-- What it throws up reaches anything flying over the ring.
			local jets = if reduced then 2 else 2 + ringIndex
			for index = 1, jets do
				local heading = (index + ringIndex * 0.4) / jets * math.pi * 2
				CombatVisuals.Surge(
					character,
					center + Vector3.new(math.cos(heading) * radius, 0, math.sin(heading) * radius),
					120,
					5 + level
				)
			end
			for index = 1, slabs do
				local heading = (index + random:NextNumber(-0.3, 0.3)) / slabs * math.pi * 2
				local x = center.X + math.cos(heading) * radius
				local z = center.Z + math.sin(heading) * radius
				local ground = groundAt(x, z, center.Y)
				if not ground then
					continue
				end
				local height = random:NextNumber(12, 22) * (1 - (ringIndex - 1) * 0.2) * sizeScale
				-- The further it has come, the less of what breaks out is only stone.
				local burns = level > 0 and index % (5 - level) == 0
				local slab = effectPart(
					"QuakeSlab",
					Vector3.new(
						random:NextNumber(7, 12) * sizeScale * (if burns then 0.45 else 1),
						height * (if burns then 1.5 else 1),
						random:NextNumber(4, 6.5) * sizeScale * (if burns then 0.7 else 1)
					),
					if burns
						then accent
						else Color3.fromRGB(112, 94, 78)
							:Lerp(Color3.fromRGB(150, 128, 102), random:NextNumber())
							:Lerp(form.stone, 0.22 * level),
					if burns then Enum.Material.Neon else Enum.Material.Slate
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
	material: Enum.Material?,
	-- How fast they go up, if that is not as fast as they go out.
	lift: number?
)
	local random = Random.new()
	local up = lift or speed
	local parts, frames = {} :: { BasePart }, {} :: { CFrame }
	local lumps = {} :: { { velocity: Vector3, spin: CFrame } }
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
		table.insert(parts, lump)
		table.insert(frames, lump.CFrame)
		table.insert(lumps, {
			velocity = Vector3.new(
				math.cos(heading) * speed * random:NextNumber(0.4, 1),
				up * random:NextNumber(0.6, 1.3),
				math.sin(heading) * speed * random:NextNumber(0.4, 1)
			),
			spin = CFrame.Angles(random:NextNumber(-0.2, 0.2), 0, random:NextNumber(-0.2, 0.2)),
		})
	end
	animate(1.5, function(elapsed, dt)
		for index, lump in lumps do
			lump.velocity -= Vector3.new(0, 120 * dt, 0)
			frames[index] = (frames[index] + lump.velocity * dt) * lump.spin
			if elapsed > 1.1 then
				parts[index].Transparency = math.min(1, (elapsed - 1.1) / 0.4)
			end
		end
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end, function()
		for _, part in parts do
			part:Destroy()
		end
	end)
end

-- A ring of light running out over the ground, or through the air.
function CombatVisuals.Shockring(position: Vector3, radius: number, color: Color3)
	local count = if reducedEffects() then 14 else 20
	local seconds = 0.32 + radius / 260
	local parts = {} :: { Part }
	for index = 1, count do
		parts[index] = effectPart("Shockring", Vector3.one, color, Enum.Material.Neon)
	end
	animate(seconds, function(elapsed)
		local alpha = elapsed / seconds
		local out = radius * (1 - (1 - alpha) ^ 2.4)
		local thick = math.max(0.15, radius * 0.045 * (1 - alpha))
		local length = out * math.pi * 2 / count * 1.06
		for index, part in parts do
			local turned = CFrame.new(position) * CFrame.Angles(0, index / count * math.pi * 2, 0)
			part.Size = Vector3.new(length, thick * 1.6, thick)
			part.CFrame = turned * CFrame.new(0, 0, -out)
			part.Transparency = 0.1 + 0.9 * alpha * alpha
		end
	end, function()
		for _, part in parts do
			part:Destroy()
		end
	end)
end

-- The wave of air after a big area attack: a wall of dust that runs out along the ground, as
-- far as it throws things.
function CombatVisuals.Shove(character: Model?, center: Vector3, power: string)
	local radius = ShoveRules.Radius(power)
	local ground = groundAt(center.X, center.Z, center.Y)
	local foot = if ground then ground.Position else center
	local accent = KaijuForm.Of(character).accent
	CombatVisuals.Shockring(foot + Vector3.new(0, 3, 0), radius, AIR)
	task.delay(
		0.07,
		CombatVisuals.Shockring,
		foot + Vector3.new(0, 16, 0),
		radius * 0.86,
		accent:Lerp(AIR, 0.5)
	)
	CameraShake.AddAt(foot, 0.7, radius * 2.4)
	local waves, count = 3, if reducedEffects() then 5 else 11
	local random = Random.new()
	for wave = 1, waves do
		-- Along with the ring, which slows down on its way out.
		local out = radius * (0.28 + 0.62 * wave / waves)
		task.delay(0.05 + 0.16 * (wave - 1), function()
			for index = 1, count do
				local heading = (index + wave * 0.5 + random:NextNumber(-0.2, 0.2))
					/ count
					* math.pi
					* 2
				local spot = groundAt(
					center.X + math.cos(heading) * out,
					center.Z + math.sin(heading) * out,
					center.Y
				)
				if spot then
					DustPool.Burst(spot, {
						count = 5,
						size = 17,
						speed = 46,
						lifetime = 1.1,
						color = DUST,
						area = Vector3.new(16, 3, 16),
					})
				end
			end
		end)
	end
end

-- A roar: what comes out of its mouth, and the street's dust running away from it as far as it
-- is felt. Perigon has rings of its own light instead, one above the other.
function CombatVisuals.Bellow(character: Model, center: Vector3, isVictory: boolean)
	local form = KaijuForm.Of(character)
	local radius = RoarRules.Reach
	local ground = groundAt(center.X, center.Z, center.Y)
	local foot = if ground then ground.Position else center
	local color = form.accent:Lerp(AIR, 0.45)
	local isCall = KaijuRoster.Of(character).id == "perigon"
	CombatVisuals.Shockring(foot + Vector3.new(0, 3, 0), radius, color)
	for ring = 1, (if isVictory then 2 else 1) + (if isCall then 1 else 0) do
		task.delay(
			0.28 * ring,
			CombatVisuals.Shockring,
			foot + Vector3.new(0, 3 + (if isCall then 22 * ring else 0), 0),
			radius * (1 - 0.18 * ring),
			color
		)
	end
	local head = character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		local out = head.CFrame.LookVector + Vector3.new(0, 0.5, 0)
		-- They leave through the top of the box.
		local mouth = CFrame.lookAlong(head.Position, out) * CFrame.Angles(-math.pi / 2, 0, 0)
		DustPool.Burst(mouth, {
			-- Thin enough to see the face through: the opening shot looks straight into it.
			count = if reducedEffects() then 6 else 13,
			size = 7 * form.scale,
			speed = 70,
			lifetime = 0.8,
			color = color,
			spread = 16,
			opacity = 0.22,
			glow = 0.25,
			acceleration = Vector3.zero,
		})
	end
	if isCall then
		return
	end
	local count = if reducedEffects() then 5 else 9
	for wave = 1, 2 do
		local out = radius * (0.12 + 0.36 * wave)
		task.delay(0.05 + 0.18 * (wave - 1), function()
			for index = 1, count do
				local heading = (index + wave * 0.5) / count * math.pi * 2
				local spot = groundAt(
					center.X + math.cos(heading) * out,
					center.Z + math.sin(heading) * out,
					center.Y
				)
				if spot then
					DustPool.Burst(spot, {
						count = 4,
						size = 12,
						speed = 34,
						lifetime = 1,
						color = DUST,
						area = Vector3.new(14, 2, 14),
						opacity = 0.5,
					})
				end
			end
		end)
	end
end

-- Where something is about to land: a red ring on the ground that closes in.
function CombatVisuals.DangerRing(position: Vector3, radius: number, seconds: number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local character = Players.LocalPlayer.Character
	params.FilterDescendantsInstances = if character then { character } else {}
	local ground = workspace:Raycast(position, Vector3.new(0, -160, 0), params)
	local center = (if ground then ground.Position else position) + Vector3.new(0, 0.5, 0)
	local red = Color3.fromRGB(255, 58, 44)
	local isCalm = reducedEffects()
	local count = if isCalm then 12 else 18
	local parts = {} :: { Part }
	for index = 1, count * 2 do
		parts[index] = effectPart("DangerRing", Vector3.one, red, Enum.Material.Neon)
	end
	animate(seconds, function(elapsed)
		local alpha = elapsed / seconds
		local blink = if isCalm then 0.2 else 0.25 + 0.3 * math.sin(elapsed * 14)
		for index, part in parts do
			-- One ring marks the place, the other shrinks on to it as time runs out.
			local closing = index > count
			local out = if closing then radius * (2.2 - 1.2 * alpha) else radius
			part.Size = Vector3.new(out * math.pi * 2 / count * 0.7, 0.4, 0.9)
			part.CFrame = CFrame.new(center)
				* CFrame.Angles(0, index / count * math.pi * 2, 0)
				* CFrame.new(0, 0, -out)
			part.Transparency = if closing then 0.35 else blink
		end
	end, function()
		for _, part in parts do
			part:Destroy()
		end
	end)
end

function CombatVisuals.Sparks(position: Vector3, color: Color3, count: number, speed: number)
	local holder = Instance.new("Attachment")
	holder.Name = "Sparks"
	holder.WorldPosition = position
	holder.Parent = workspace.Terrain
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.6), color)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Speed = NumberRange.new(speed * 0.4, speed)
	emitter.Lifetime = NumberRange.new(0.5, 1.1)
	emitter.Drag = 1.2
	emitter.Acceleration = Vector3.new(0, -34, 0)
	emitter.Size = NumberSequence.new(math.clamp(speed * 0.06, 1, 5), 0)
	emitter.Enabled = false
	emitter.Parent = holder
	emitter:Emit(if reducedEffects() then count // 2 else count)
	Debris:AddItem(holder, 1.4)
end

-- Slabs of the ground jump up inside a circle and sink again.
local function throwSlabs(at: Vector3, radius: number, count: number, tallest: number)
	local random = Random.new()
	for index = 1, count do
		local heading = (index + random:NextNumber(-0.3, 0.3)) / count * math.pi * 2
		local distance = radius * random:NextNumber(0.3, 0.85)
		local spot =
			groundAt(at.X + math.cos(heading) * distance, at.Z + math.sin(heading) * distance, at.Y)
		if not spot then
			continue
		end
		local height = tallest * random:NextNumber(0.55, 1)
		local slab = effectPart(
			"ShockSlab",
			Vector3.new(random:NextNumber(4, 8), height, random:NextNumber(2.5, 4)),
			Color3.fromRGB(126, 108, 90),
			Enum.Material.Slate
		)
		local up = CFrame.new(spot.Position)
			* CFrame.Angles(0, -heading - math.pi / 2, 0)
			* CFrame.Angles(math.rad(random:NextNumber(16, 36)), 0, random:NextNumber(-0.2, 0.2))
		slab.CFrame = up * CFrame.new(0, -height, 0)
		appearThenGo(
			slab,
			distance / radius * 0.16,
			TweenInfo.new(0.1, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ CFrame = up * CFrame.new(0, height * 0.1, 0) },
			0.35,
			TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ CFrame = up * CFrame.new(0, -height, 0) }
		)
	end
end

-- The ground jumps in a wide ring round where something heavy came down.
function CombatVisuals.GroundShock(character: Model?, position: Vector3)
	local accent = KaijuForm.Of(character).accent
	local ground = groundAt(position.X, position.Z, position.Y)
	local at = if ground then ground.Position else position
	local radius = 58
	CombatVisuals.Shockring(at + Vector3.new(0, 2.5, 0), radius, accent)
	Sfx.Play("BoulderHit", at)
	CameraShake.AddAt(at, 0.4, 320)
	fling(at + Vector3.new(0, 2, 0), 9, 62, 3, Color3.fromRGB(116, 98, 82))
	throwSlabs(at, radius, if reducedEffects() then 5 else 10, 13)
end

-- Both fists at once: the street jumps round them.
function CombatVisuals.Finish(character: Model?, position: Vector3)
	local ground = groundAt(position.X, position.Z, position.Y)
	local at = if ground then ground.Position else position
	CombatVisuals.Shockring(at + Vector3.new(0, 2.5, 0), 44, KaijuForm.Of(character).accent)
	Sfx.Play("SmashFinish", at)
	fling(at + Vector3.new(0, 2, 0), 7, 54, 2.6, Color3.fromRGB(116, 98, 82), nil, 78)
	throwSlabs(at, 36, if reducedEffects() then 4 else 7, 11)
end

-- The end of a jump, with everything it weighs. The wave of air goes out after it (Shove).
function CombatVisuals.Slam(character: Model?, position: Vector3)
	local accent = KaijuForm.Of(character).accent
	local ground = groundAt(position.X, position.Z, position.Y)
	local at = if ground then ground.Position else position
	local radius = BlowRules.Slam.Ring.radius
	Sfx.Play("Slam", at)
	CombatVisuals.Shockring(at + Vector3.new(0, 2.5, 0), radius, accent)
	CombatVisuals.Flash(at + Vector3.new(0, 6, 0), accent, 12)
	fling(at + Vector3.new(0, 2, 0), 16, 74, 3.4, Color3.fromRGB(116, 98, 82), nil, 104)
	throwSlabs(at, radius, if reducedEffects() then 6 else 14, 17)
	CameraShake.AddAt(at, 0.7, 520)
	DustPool.Burst(CFrame.new(at + Vector3.new(0, 2, 0)), {
		count = 30,
		size = 20,
		speed = 62,
		lifetime = 2.2,
		color = DUST,
		area = Vector3.new(24, 2, 24),
		spread = 75,
		opacity = 0.6,
	})
end

-- It has run into a vehicle, which leaves in a shower of sparks.
function CombatVisuals.Ram(character: Model?, from: Vector3, at: Vector3)
	Sfx.Play("Crunch", at)
	Sfx.Play("BoulderHit", at)
	local hit = from:Lerp(at, 0.7) * Vector3.new(1, 0, 1) + Vector3.new(0, at.Y + 5, 0)
	CombatVisuals.Sparks(hit, Color3.fromRGB(255, 196, 96), 26, 62)
	CombatVisuals.Flash(hit, Color3.fromRGB(255, 220, 160), 7)
	CombatVisuals.Shockring(hit, 20, KaijuForm.Of(character).accent)
	CameraShake.AddAt(at, 0.4, 260)
end

local CRACK_CLIMB = 24

-- Seismic Smash: the street splits open from the fist onwards. A glowing crack runs along
-- it and the ground bursts up out of it, further off each time.
function CombatVisuals.Crack(character: Model?, position: Vector3)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		CombatVisuals.GroundShock(character, position)
		return
	end
	local crack = KaijuGrowth.Crack
	local accent = KaijuForm.Of(character).accent
	local forward = (position - root.Position) * Vector3.new(1, 0, 1)
	forward = if forward.Magnitude > 1
		then forward.Unit
		else root.CFrame.LookVector * Vector3.new(1, 0, 1)
	local across = forward:Cross(Vector3.yAxis)
	local random = Random.new()
	local from: Vector3? = nil
	local isOver = false
	for index = 0, crack.bursts - 1 do
		task.delay(index * crack.seconds, function()
			local along = position + forward * index * crack.step
			local ground = groundAt(along.X, along.Z, position.Y)
			-- It ends at the foot of a cliff, or at the edge of one.
			if
				isOver
				or not ground
				or (from and math.abs(ground.Position.Y - from.Y) > CRACK_CLIMB)
			then
				isOver = true
				return
			end
			local at = ground.Position
			-- Crooked, or it is a road marking.
			local bend = at + across * random:NextNumber(-9, 9) + Vector3.new(0, 0.5, 0)
			local last: Vector3 = from or at - forward * crack.step * 0.6
			for _, width in { 7, 2.6 } do
				local length = (bend - last).Magnitude
				local seam = effectPart(
					"SeismicSeam",
					Vector3.new(width, 0.5, length + width),
					if width > 5 then Color3.fromRGB(34, 26, 22) else accent,
					if width > 5 then Enum.Material.Slate else Enum.Material.Neon
				)
				seam.CFrame = CFrame.lookAt(last:Lerp(bend, 0.5), bend)
					+ Vector3.new(0, if width > 5 then 0 else 0.15, 0)
				TweenService:Create(
					seam,
					TweenInfo.new(
						1.1,
						Enum.EasingStyle.Quad,
						Enum.EasingDirection.In,
						0,
						false,
						0.5
					),
					{ Transparency = 1, Size = Vector3.new(0.2, 0.5, length + width) }
				):Play()
				Debris:AddItem(seam, 1.7)
			end
			from = bend
			Sfx.Play("BoulderHit", at, 0.8)
			CameraShake.AddAt(at, 0.32, 300)
			CombatVisuals.Shockring(at + Vector3.new(0, 2.5, 0), crack.radius, accent)
			fling(at + Vector3.new(0, 2, 0), 5, 58, 3, Color3.fromRGB(116, 98, 82))
			throwSlabs(at, crack.radius * 0.8, if reducedEffects() then 3 else 5, 16)
			DustPool.Burst(CFrame.new(at + Vector3.new(0, 2, 0)), {
				count = 9,
				size = 14,
				speed = 34,
				lifetime = 1.4,
				color = Color3.fromRGB(168, 152, 132),
				area = Vector3.new(16, 2, 16),
				spread = 60,
				opacity = 0.5,
			})
		end)
	end
end

-- Second Wind: it was as good as beaten, and it is not.
function CombatVisuals.SecondWind(character: Model)
	CombatVisuals.Evolve(character, "Second Wind")
	CombatVisuals.Clap(character)
end

-- A kaiju coming down on its feet. Dust and noise only: it is not an attack, so it has
-- none of the light they do.
function CombatVisuals.Land(ground: Vector3, inWater: boolean)
	CameraShake.AddAt(ground, 0.5, 520)
	Sfx.Play("Land", ground)
	if inWater or ground.Y < -3 then
		Sfx.Play("Splash", ground)
	else
		fling(ground + Vector3.new(0, 2, 0), 8, 44, 2.4, Color3.fromRGB(116, 98, 82))
	end
	DustPool.Burst(CFrame.new(ground + Vector3.new(0, 1, 0)), {
		count = 26,
		size = 15,
		speed = 38,
		lifetime = 1.7,
		color = Color3.fromRGB(168, 158, 142),
		area = Vector3.new(20, 1, 20),
		opacity = 0.55,
	})
end

-- A kaiju in the middle of its long leap draws a streak across the sky.
function CombatVisuals.MeteorTrail(character: Model, seconds: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local accent = KaijuForm.Of(character).accent
	local made = {} :: { Instance }
	for _, side in { -1, 1 } do
		local high, low = Instance.new("Attachment"), Instance.new("Attachment")
		high.Position = Vector3.new(side * 8, 3, 3)
		low.Position = Vector3.new(side * 8, -1.5, 3)
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = high, low
		trail.Color = ColorSequence.new(Color3.new(1, 1, 1), accent)
		trail.LightEmission = 1
		trail.LightInfluence = 0
		trail.Lifetime = 0.55
		trail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.45),
			NumberSequenceKeypoint.new(0.35, 0.75),
			NumberSequenceKeypoint.new(1, 1),
		})
		trail.WidthScale = NumberSequence.new(1, 0)
		trail.FaceCamera = true
		for _, instance in { high, low, trail } :: { Instance } do
			instance.Parent = root
			table.insert(made, instance)
		end
	end
	for _, instance in made do
		Debris:AddItem(instance, seconds)
	end
end

-- And comes down like one.
function CombatVisuals.MeteorLand(character: Model?, position: Vector3)
	local accent = KaijuForm.Of(character).accent
	CombatVisuals.GroundShock(character, position)
	CombatVisuals.Shockring(
		position + Vector3.new(0, 3, 0),
		MoonRules.Landing.splash * 1.5,
		Color3.fromRGB(236, 240, 255)
	)
	CombatVisuals.Flash(position + Vector3.new(0, 8, 0), accent, 16)
	Sfx.Play("Slam", position, 1.2)
	Sfx.Play("BigExplosion", position)
	CameraShake.AddAt(position, 0.9, 800, "Slam")
	DustPool.Burst(CFrame.new(position + Vector3.new(0, 2, 0)), {
		count = 44,
		size = 22,
		speed = 74,
		lifetime = 2.8,
		color = Color3.fromRGB(202, 202, 210),
		area = Vector3.new(26, 2, 26),
		spread = 70,
		opacity = 0.6,
	})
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

-- Fire, a hard flash, rolling smoke and a thump that reaches the camera. `sound` is for what
-- has a bang of its own.
function CombatVisuals.Explosion(position: Vector3, radius: number, sound: string?)
	Sfx.Play(sound or "BigExplosion", position, math.clamp(radius / 20, 0.6, 1.3))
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

-- Draws a line through these points: a thin white-hot core inside a soft glow.
local function boltLine(anchor: BasePart, points: { Vector3 }, color: Color3, thickness: number)
	local beams = {} :: { Beam }
	local previous: Attachment? = nil
	for index, point in points do
		local joint = Instance.new("Attachment")
		joint.Position = point - anchor.Position
		joint.Parent = anchor
		if previous then
			-- It thins out towards the end.
			local before = 1 - (index - 2) / (#points - 1) * 0.55
			local after = 1 - (index - 1) / (#points - 1) * 0.55
			for layer = 1, 2 do
				local beam = Instance.new("Beam")
				local width = if layer == 1 then thickness * 4.5 else thickness * 0.55
				beam.Attachment0, beam.Attachment1 = previous, joint
				beam.Width0, beam.Width1 = width * before, width * after
				beam.FaceCamera = true
				beam.Segments = 1
				beam.LightEmission = 1
				beam.LightInfluence = 0
				beam.Brightness = if layer == 1 then 2.5 else 4
				beam.Color = ColorSequence.new(
					if layer == 1 then color else color:Lerp(Color3.new(1, 1, 1), 0.8)
				)
				if layer == 1 then
					beam.Texture = STREAKS
					beam.TextureMode = Enum.TextureMode.Stretch
					beam.TextureSpeed = 0
				end
				beam.ZOffset = layer * 0.4
				beam.Parent = anchor
				table.insert(beams, beam)
			end
		end
		previous = joint
	end
	return beams
end

-- A crooked bolt that flickers and is over in a blink. A big one splits on its way.
local SPLITS_FROM = 1.6
local function crookedBolt(
	origin: Vector3,
	target: Vector3,
	color: Color3,
	thickness: number,
	steps: number,
	seconds: number
)
	local random = Random.new()
	local away = target - origin
	if away.Magnitude < 0.5 then
		return
	end
	local anchor = effectPart("Zap", Vector3.one * 0.2, color, Enum.Material.SmoothPlastic)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(origin)
	local points = { origin }
	for index = 1, steps do
		local point = origin:Lerp(target, index / steps)
		if index < steps then
			point += random:NextUnitVector() * away.Magnitude * 0.5 / steps
		end
		table.insert(points, point)
	end
	local beams = boltLine(anchor, points, color, thickness)
	if thickness > SPLITS_FROM and not reducedEffects() then
		for _ = 1, 2 do
			local start = points[random:NextInteger(2, #points - 1)]
			local tip = start + (away.Unit + random:NextUnitVector() * 0.9) * away.Magnitude * 0.24
			local bend = start:Lerp(tip, 0.5) + random:NextUnitVector() * away.Magnitude * 0.03
			for _, beam in boltLine(anchor, { start, bend, tip }, color, thickness * 0.45) do
				table.insert(beams, beam)
			end
		end
	end
	animate(seconds, function(elapsed)
		-- Full, nearly out, full again, then gone.
		local left = 1 - elapsed / seconds
		local lit = if elapsed / seconds > 0.22 and elapsed / seconds < 0.36
			then 0.25
			else math.min(1, left * 1.7)
		local clear = NumberSequence.new(1 - lit)
		for _, beam in beams do
			beam.Transparency = clear
		end
	end, function()
		anchor:Destroy()
	end)
end

-- A stroke of lightning out of a cloud.
function CombatVisuals.Lightning(cloud: Vector3, ground: Vector3, color: Color3, thickness: number)
	crookedBolt(cloud, ground, color, thickness, 9, 0.4)
	-- A fork that does not reach the ground.
	local fork = cloud:Lerp(ground, 0.45)
	local aside = Vector3.new(ground.Z - cloud.Z, 0, cloud.X - ground.X)
	if aside.Magnitude < 1 then
		aside = Vector3.xAxis
	end
	crookedBolt(
		fork,
		fork + aside.Unit * 60 + Vector3.new(0, -70, 0),
		color,
		thickness * 0.5,
		4,
		0.26
	)
	CombatVisuals.Flash(ground + Vector3.new(0, 4, 0), color, thickness * 9)
	Sfx.Play("Thunder", ground)
end

function CombatVisuals.Zap(origin: Vector3, target: Vector3, color: Color3)
	Sfx.Play("Blaster", origin, 0.7)
	crookedBolt(origin, target, color, 0.45, 4, 0.22)
	CombatVisuals.Flash(target, color, 3.5)
end

-- A bolt that a razorwing spits: it flies there, and is gone.
function CombatVisuals.Spit(origin: Vector3, target: Vector3, color: Color3)
	local way = target - origin
	if way.Magnitude < 1 then
		return
	end
	Sfx.Play("RazorSpit", origin)
	local seconds = way.Magnitude / 460
	local bolt = effectPart("Spit", Vector3.new(0.9, 0.9, 7), color, Enum.Material.Neon)
	bolt.CFrame = CFrame.lookAt(origin, target)
	TweenService:Create(
		bolt,
		TweenInfo.new(seconds, Enum.EasingStyle.Linear),
		{ CFrame = CFrame.lookAt(target - way.Unit * 3, target) }
	):Play()
	Debris:AddItem(bolt, seconds)
	CombatVisuals.Flash(origin, color, 2.4)
	task.delay(seconds, function()
		CombatVisuals.Flash(target, color, 4)
		CombatVisuals.Sparks(target, color, 5, 18)
	end)
end

-- One that hurts nobody and makes no noise: something broken, still trying to work.
function CombatVisuals.Arc(from: Vector3, to: Vector3, color: Color3, thickness: number)
	crookedBolt(from, to, color, thickness, 7, 0.22)
	CombatVisuals.Flash(from, color, thickness * 5)
	CombatVisuals.Flash(to, color, thickness * 5)
end

-- What an attack sends up out of the ground, high enough to reach something flying over
-- it: a bolt for Brontide, burning rock for Tecton, a spout of water for Maelgrim.
-- A power station letting go of everything it held: it blows, and bolts jump from it to
-- the ground all round.
function CombatVisuals.PowerBlast(source: Vector3, reach: number, color: Color3)
	CombatVisuals.Explosion(source, reach * 0.45)
	CombatVisuals.Flash(source, color, reach * 0.8)
	local ground = groundAt(source.X, source.Z, source.Y - 60)
	CombatVisuals.Shockring(
		if ground then ground.Position else source - Vector3.new(0, 60, 0),
		reach * 1.5,
		color
	)
	if reducedEffects() then
		return
	end
	Sfx.Play("Thunder", source)
	CombatVisuals.Sparks(source, color, 26, reach)
	for index = 1, 9 do
		task.delay((index - 1) * 0.09, function()
			local angle = (index * 0.382 + math.random() * 0.1) * math.pi * 2
			local out = reach * (0.55 + math.random() * 0.45)
			local x, z = source.X + math.cos(angle) * out, source.Z + math.sin(angle) * out
			local target = groundAt(x, z, source.Y - 60)
			local tip = if target then target.Position else Vector3.new(x, source.Y - 60, z)
			crookedBolt(source, tip, color, 1.5, 6, 0.3)
			CombatVisuals.Flash(tip, color, 9)
		end)
	end
end

function CombatVisuals.Surge(character: Model?, position: Vector3, height: number, width: number)
	local form = KaijuForm.Of(character)
	local id = KaijuRoster.Of(character).id
	local ground = groundAt(position.X, position.Z, position.Y)
	local foot = if ground then ground.Position else position
	local top = foot + Vector3.new(0, height, 0)
	if id == "brontide" then
		local random = Random.new()
		local lean = Vector3.new(random:NextNumber(-0.16, 0.16), 0, random:NextNumber(-0.16, 0.16))
		crookedBolt(top + lean * height, foot, form.accent, width * 0.3, 9, 0.42)
		CombatVisuals.Flash(foot + Vector3.new(0, 2, 0), form.core, width * 0.9)
		return
	end
	local isWater = id == "maelgrim"
	local anchor = effectPart("Surge", Vector3.one, form.accent, Enum.Material.SmoothPlastic)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.new(foot)
	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	low.Parent, high.Parent = anchor, anchor
	local streams = {} :: { { beam: Beam, bottom: number, top: number } }
	-- Streaks racing up, round a hot middle: width below, width above, and the colour.
	for index, look in
		{
			{
				width * 3.4,
				width * 5,
				if isWater then form.accent:Lerp(form.core, 0.3) else form.accent,
			},
			{ width * 1.5, width * 2.4, form.accent },
			{ width * 0.8, width * 0.3, form.core },
		} :: { { any } }
	do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = low, high
		beam.FaceCamera = true
		beam.Segments = 1
		beam.LightEmission = if isWater then 0.6 else 1
		beam.LightInfluence = 0
		beam.Brightness = if isWater then 1.2 else 2.5
		beam.Color = ColorSequence.new(look[3])
		if index < 3 then
			beam.Texture = STREAKS
			beam.TextureMode = Enum.TextureMode.Stretch
			beam.TextureLength = 1
			beam.TextureSpeed = 2.4 + index
		end
		beam.ZOffset = index * 0.5
		beam.Parent = anchor
		streams[index] = { beam = beam, bottom = look[1], top = look[2] }
	end
	animate(0.75, function(elapsed)
		local rise = 1 - (1 - math.min(1, elapsed / 0.2)) ^ 3
		local left = 1 - math.clamp((elapsed - 0.3) / 0.45, 0, 1)
		high.Position = Vector3.new(0, math.max(1, height * rise), 0)
		-- It lets go of the ground as it dies away.
		low.Position = Vector3.new(0, height * 0.35 * (1 - left) ^ 2, 0)
		for index, stream in streams do
			stream.beam.Width0 = stream.bottom * (0.3 + 0.7 * left)
			stream.beam.Width1 = stream.top * (0.5 + 0.5 * rise)
			local clear = 1 - left * (if index == 1 then 0.75 else 0.95)
			stream.beam.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, clear),
				NumberSequenceKeypoint.new(0.65, 1 - (1 - clear) * 0.75),
				NumberSequenceKeypoint.new(1, 1),
			})
		end
	end, function()
		anchor:Destroy()
	end)
	CombatVisuals.Flash(foot + Vector3.new(0, 2, 0), form.core, width * 0.8)
	-- Fire or spray, thrown up through the whole height of it.
	DustPool.Burst(CFrame.new(foot), {
		count = if reducedEffects() then 3 else 9,
		size = width * 1.5,
		speed = height * 1.9,
		lifetime = 0.9,
		color = if isWater then form.core else form.accent,
		area = Vector3.new(width, 1, width),
		spread = 5,
		glow = if isWater then 0.35 else 1,
		opacity = 0.7,
	})
	if not isWater then
		-- A lump thrown to this height left the ground at this speed.
		fling(
			foot,
			2,
			22,
			width * 0.7,
			Color3.fromRGB(104, 90, 80):Lerp(form.stone, 0.4),
			nil,
			math.sqrt(240 * height) * 0.85
		)
	end
end

-- What every plain smash adds, more of it with each evolution.
function CombatVisuals.SmashBloom(character: Model?, position: Vector3)
	local form, level = KaijuForm.Of(character), KaijuForm.Level(character)
	local ground = groundAt(position.X, position.Z, position.Y)
	local at = if ground then ground.Position else position
	CombatVisuals.Surge(character, at, 84, 3 + level * 1.4)
	if level == 0 then
		return
	end
	CombatVisuals.Shockring(at + Vector3.new(0, 2, 0), 18 + 8 * level, form.accent)
	CombatVisuals.Sparks(at + Vector3.new(0, 6, 0), form.accent, 10 * level, 30 + 14 * level)
	if level < 2 or reducedEffects() then
		return
	end
	-- Jets either side of the fists, then all the way round them.
	local jets = if level == 2 then 2 else 3
	local turn = math.random() * math.pi
	for index = 1, jets do
		local heading = turn + index / jets * math.pi * 2
		CombatVisuals.Surge(
			character,
			at + Vector3.new(math.cos(heading) * 26, 0, math.sin(heading) * 26),
			34 + 10 * level,
			2 + level
		)
	end
end

-- The ground still burning where an evolved kaiju charged over it.
function CombatVisuals.Wake(character: Model, root: BasePart)
	local form, level = KaijuForm.Of(character), KaijuForm.Level(character)
	if level == 0 then
		return
	end
	local times = KaijuGrowth.ChargeTimes(character)
	local steps = (if reducedEffects() then 4 else 8) * times
	for index = 1, steps do
		task.delay((index - 1) / steps * Config.Combat.ChargeDurationSeconds * times, function()
			if not root.Parent then
				return
			end
			local at = root.Position
			local ground = groundAt(at.X, at.Z, at.Y)
			if not ground then
				return
			end
			local across = 12 + 4 * level
			local patch = effectPart(
				"ChargeWake",
				Vector3.new(0.4, across, across),
				form.accent,
				Enum.Material.Neon
			)
			patch.Shape = Enum.PartType.Cylinder
			patch.CFrame = CFrame.new(ground.Position + Vector3.new(0, 0.3, 0))
				* CFrame.Angles(0, 0, math.rad(90))
			patch.Transparency = 0.3
			TweenService:Create(
				patch,
				TweenInfo.new(1.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				{ Transparency = 1, Size = Vector3.new(0.4, across * 0.5, across * 0.5) }
			):Play()
			Debris:AddItem(patch, 1.5)
			if level > 1 and index % 2 == 0 and not reducedEffects() then
				CombatVisuals.Surge(character, ground.Position, 16 + 12 * level, 2 + level)
			end
		end)
	end
end

-- Skybreaker Pulse: a great bolt off the kaiju's horns into whatever flies too near.
function CombatVisuals.Pulse(character: Model?, origin: Vector3, target: Vector3)
	local accent = KaijuForm.Of(character).accent
	Sfx.Play("Pulse", origin)
	CombatVisuals.Flash(origin, accent, 9)
	for index = 1, if reducedEffects() then 1 else 3 do
		crookedBolt(origin, target, accent, if index == 1 then 2.2 else 0.8, 9, 0.38)
	end
	CombatVisuals.Shockring(target, 20, accent)
	CombatVisuals.Sparks(target, accent, 24, 44)
	CombatVisuals.Flash(target, accent:Lerp(Color3.new(1, 1, 1), 0.5), 8)
	CameraShake.AddAt(target, 0.35, 260)
end

local BOULDER_COLOR = Color3.fromRGB(116, 98, 82)

local function createBoulder(form: KaijuForm.Form, level: number, scale: number): Model
	local accent = form.accent
	local rock = BOULDER_COLOR:Lerp(form.stone, 0.25 * level)
	local model = Instance.new("Model")
	model.Name = "Boulder"
	local core = effectPart("Rock", Vector3.new(13, 12, 14), rock, Enum.Material.Slate)
	core.Parent = model
	model.PrimaryPart = core
	-- A few slabs at odd angles read as one rough rock.
	for index, tilt in
		{ Vector3.new(38, 20, 12), Vector3.new(-24, 58, 40), Vector3.new(70, -30, 25) }
	do
		local slab = effectPart(
			"Rock",
			Vector3.new(12.5, 11, 12) * (1 - index * 0.03),
			rock:Lerp(Color3.new(), index * 0.07),
			Enum.Material.Slate
		)
		slab.CFrame = CFrame.fromOrientation(math.rad(tilt.X), math.rad(tilt.Y), math.rad(tilt.Z))
			+ Vector3.new((index - 2) * 1.6, (index % 2) * 1.2, (2 - index) * 1.1)
		slab.Parent = model
	end
	local seam = effectPart("Seam", Vector3.new(14.4, 1, 6), accent, Enum.Material.Neon)
	seam.CFrame = CFrame.Angles(math.rad(24), 0.7, math.rad(16))
	seam.Parent = model
	-- Another vein of fire through it for every evolution.
	for index = 1, level do
		local vein = effectPart("Seam", Vector3.new(14.6, 0.9, 7), accent, Enum.Material.Neon)
		vein.CFrame = CFrame.Angles(math.rad(24 + index * 58), 0.7 + index, math.rad(16))
		vein.Parent = model
	end
	if level >= 3 then
		local fire = effectPart("Fire", Vector3.one * 19, accent, Enum.Material.ForceField)
		fire.Shape = Enum.PartType.Ball
		fire.Transparency = 0.2
		fire.Parent = model
	end
	model:ScaleTo(scale)
	model.Parent = workspace
	return model
end

-- Rocks waiting round each kaiju to be thrown.
local hovering = setmetatable({} :: { [Model]: { Model } }, { __mode = "k" })

local function rockScale(character: Model?): number
	return 0.8 * KaijuGrowth.Size(character)
end

function CombatVisuals.BarrageDrop(character: Model)
	local rocks = hovering[character]
	hovering[character] = nil
	for _, rock in rocks or {} do
		rock:Destroy()
	end
end

-- Torn out of the street all round it, and held in the air over its shoulders
-- until each one's turn comes.
function CombatVisuals.BarrageLift(character: Model, count: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	CombatVisuals.BarrageDrop(character)
	local combat = Config.Combat
	local form, level = KaijuForm.Of(character), KaijuForm.Level(character)
	local accent = form.accent
	local scale = rockScale(character)
	local rocks = {} :: { Model }
	for index = 1, count do
		rocks[index] = createBoulder(form, level, scale)
	end
	hovering[character] = rocks
	Sfx.Play("Heave", root.Position)
	CameraShake.AddAt(root.Position, 0.4, 380)
	local ground = groundAt(root.Position.X, root.Position.Z, root.Position.Y)
	local low = if ground then ground.Position.Y - root.Position.Y else -30 * form.scale
	CombatVisuals.Shockring(root.Position + Vector3.new(0, low + 2, 0), 44, accent)
	DustPool.Burst(root.CFrame * CFrame.new(0, low, 0), {
		count = 18,
		size = 14,
		speed = 34,
		lifetime = 1.3,
		color = Color3.fromRGB(150, 128, 102),
		area = Vector3.new(36, 2, 36),
		spread = 60,
		opacity = 0.6,
	})
	local lift = combat.BarrageWindupSeconds
	animate(lift + count * combat.BarrageIntervalSeconds + 1, function(elapsed)
		for index, rock in rocks do
			if not rock.Parent then
				continue
			end
			local late = (index - 1) / count * lift * 0.4
			local alpha = math.clamp((elapsed - late) / (lift * 0.6), 0, 1)
			local risen = 1 - (1 - alpha) ^ 3
			local heading = index / count * math.pi * 2 + elapsed * 1.1
			local reach = (27 - 5 * risen) * form.scale
			local over = (30 + index % 3 * 7) * form.scale
			local height = low + (over - low) * risen + math.sin(elapsed * 3 + index)
			rock:PivotTo(
				CFrame.new(root.Position)
					* CFrame.new(math.cos(heading) * reach, height, math.sin(heading) * reach)
					* CFrame.Angles(elapsed * 1.4 + index, index, 0)
			)
		end
	end, function()
		if hovering[character] == rocks then
			CombatVisuals.BarrageDrop(character)
		end
	end)
end

-- The throw itself, along the same curve the server worked out.
function CombatVisuals.Boulder(
	character: Model?,
	origin: Vector3,
	velocity: Vector3,
	target: Vector3,
	seconds: number,
	-- What it follows, and where that was going.
	lock: Model?,
	lead: Vector3?
)
	local path = Homing.After(lock, lead, target, seconds, "Rocks")
	local rocks = if character then hovering[character] else nil
	if rocks then
		-- The one nearest the hand is the one it throws.
		local nearest, best = nil :: number?, math.huge
		for index, rock in rocks do
			local distance = (rock:GetPivot().Position - origin).Magnitude
			if rock.Parent and distance < best then
				nearest, best = index, distance
			end
		end
		if nearest then
			rocks[nearest]:Destroy()
		end
	end
	Sfx.Play("Hurl", origin)
	local growth = KaijuGrowth.Size(character)
	local form, level = KaijuForm.Of(character), KaijuForm.Level(character)
	local boulder = createBoulder(form, level, rockScale(character))
	local fall = Vector3.new(0, -Config.Combat.BoulderGravity / 2, 0)
	local trailAt = 0
	animate(seconds, function(elapsed)
		boulder:PivotTo(
			CFrame.new(origin + velocity * elapsed + fall * elapsed * elapsed + path(elapsed))
				* CFrame.Angles(elapsed * 5, elapsed * 2, 0)
		)
		if elapsed >= trailAt then
			trailAt = elapsed + 0.07
			DustPool.Burst(boulder:GetPivot(), {
				count = 2,
				size = 7,
				speed = 4,
				lifetime = 0.8,
				color = if level > 0 then form.accent else Color3.fromRGB(162, 142, 118),
				area = Vector3.one * 6,
				spread = 180,
				opacity = 0.4 + 0.1 * level,
				glow = if level > 0 then 1 else nil,
			})
		end
	end, function()
		boulder:Destroy()
		target += path(seconds)
		Sfx.Play("BoulderHit", target)
		CameraShake.AddAt(target, 0.45, 340)
		DustPool.Burst(CFrame.new(target), {
			count = 12,
			size = 17 * growth,
			speed = 46,
			lifetime = 1.8,
			color = Color3.fromRGB(170, 150, 124),
			area = Vector3.new(18, 6, 18),
			spread = 85,
			opacity = 0.65,
		})
		fling(target + Vector3.new(0, 3, 0), 6, 70, 3 * growth, BOULDER_COLOR)
		if reducedEffects() then
			return
		end
		if level > 0 then
			CombatVisuals.Shockring(target + Vector3.new(0, 2, 0), 12 + 5 * level, form.accent)
		end
		if level > 1 then
			CombatVisuals.Surge(character, target, 30 + 20 * level, 3 + level)
		end
	end)
end

-- Two huge hands meet: a wall of air and light rolls out along the ground.
function CombatVisuals.Clap(character: Model)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local form, level = KaijuForm.Of(character), KaijuForm.Level(character)
	local accent = form.accent
	local center = (root.CFrame * CFrame.new(Vector3.new(0, 14, -13) * form.scale)).Position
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
	-- It fills the air over it as well, so there is no hiding straight above.
	for tier = 1, if reducedEffects() then 2 else 2 + math.min(level, 2) do
		task.delay(
			tier * 0.05,
			CombatVisuals.Shockring,
			center + Vector3.new(0, tier * 28, 0),
			radius,
			if tier % 2 == 0 then form.core else accent
		)
	end
	local strikes = if reducedEffects() then 2 else 3 + level
	for index = 1, strikes do
		local heading = (index + random:NextNumber(-0.3, 0.3)) / strikes * math.pi * 2
		local reach = radius * random:NextNumber(0.35, 0.95)
		local over = center + Vector3.new(math.cos(heading) * reach, 0, math.sin(heading) * reach)
		task.delay(random:NextNumber(0, 0.2), function()
			CombatVisuals.Surge(character, over, 150, 4 + level * 1.5)
		end)
	end
	local count = if reducedEffects() then 5 else 9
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
			crookedBolt(center, ground.Position, accent, 0.8, 6, 0.36)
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

-- The moment it grows: a roar, a wave of light and its new strength by name.
function CombatVisuals.Evolve(character: Model, title: string)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local form, level = KaijuForm.Of(character), KaijuForm.Level(character)
	local accent = form.accent
	local at = root.Position
	Sfx.Roar(KaijuRoster.Of(character).id, at)
	Sfx.Play("Evolve", at)
	CameraShake.AddAt(at, 0.7, 700, "Evolve")
	-- Bright enough to hide the moment one body turns into the next.
	local chest = at + Vector3.new(0, 14, 0) * form.scale
	CombatVisuals.Flash(chest, form.core, 38)
	CombatVisuals.Flash(chest, accent, 55)
	local jets = if reducedEffects() then 4 else 4 + level * 2
	for index = 1, jets do
		local heading = index / jets * math.pi * 2
		task.delay(0.1 + index * 0.05, function()
			CombatVisuals.Surge(
				character,
				at + Vector3.new(math.cos(heading) * 46, 0, math.sin(heading) * 46),
				110 + level * 25,
				5 + level * 2
			)
		end)
	end
	CombatVisuals.Shockring(at - Vector3.new(0, 27, 0) * form.scale, 96, accent)
	task.delay(0.16, CombatVisuals.Shockring, at + Vector3.new(0, 12, 0), 60, accent)
	CombatVisuals.Sparks(at + Vector3.new(0, 16, 0), accent, 60, 74)
	local glow = Instance.new("Highlight")
	glow.Name = "EvolveGlow"
	glow.Adornee = character
	glow.DepthMode = Enum.HighlightDepthMode.Occluded
	glow.FillColor = accent
	glow.FillTransparency = 0.1
	glow.OutlineColor = Color3.new(1, 1, 1)
	glow.OutlineTransparency = 0
	glow.Parent = character
	TweenService:Create(
		glow,
		TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ FillTransparency = 1, OutlineTransparency = 1 }
	):Play()
	Debris:AddItem(glow, 1.7)

	if character == Players.LocalPlayer.Character then
		-- It has a whole scene to itself (EvolveScene).
		return
	end
	local sign = Instance.new("BillboardGui")
	sign.Name = "EvolveName"
	sign.Adornee = root
	sign.Size = UDim2.fromScale(76, 13)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 44 * form.scale, 0)
	sign.AlwaysOnTop = true
	sign.LightInfluence = 0
	sign.MaxDistance = 900
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Look.Face.Shout
	label.Text = string.upper(title)
	label.TextScaled = true
	label.TextColor3 = accent:Lerp(Color3.new(1, 1, 1), 0.35)
	local ink = Look.Outline(label, 5)
	label.Parent = sign
	sign.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	TweenService:Create(
		sign,
		TweenInfo.new(2.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ StudsOffsetWorldSpace = Vector3.new(0, 56 * form.scale, 0) }
	):Play()
	TweenService:Create(
		label,
		TweenInfo.new(0.7, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 1.9),
		{ TextTransparency = 1 }
	):Play()
	TweenService:Create(
		ink,
		TweenInfo.new(0.7, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, 1.9),
		{ Transparency = 1 }
	):Play()
	Debris:AddItem(sign, 2.7)
end

-- What only one commander in a round can have. Nothing else fires like any of them.
local RAIL, STORM, RAY =
	Color3.fromRGB(150, 220, 255), Color3.fromRGB(70, 255, 196), Color3.fromRGB(176, 84, 255)

-- Two rails of light with a ring at every so many studs, all the way through the city.
local function railShot(origin: Vector3, target: Vector3, hit: boolean)
	local delta = target - origin
	if delta.Magnitude < 0.5 then
		return
	end
	Sfx.Play("Railgun", origin)
	local along = CFrame.lookAt(origin, target)
	for _, width in { 1.1, 0.35 } do
		local streak = effectPart(
			"RailStreak",
			Vector3.new(width, width, delta.Magnitude),
			if width > 1 then RAIL else Color3.new(1, 1, 1),
			Enum.Material.Neon
		)
		streak.CFrame = along * CFrame.new(0, 0, -delta.Magnitude / 2)
		streak.Transparency = if width > 1 then 0.35 else 0
		TweenService:Create(
			streak,
			TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Transparency = 1, Size = Vector3.new(0.05, 0.05, delta.Magnitude) }
		):Play()
		Debris:AddItem(streak, 0.6)
	end
	local rings = if reducedEffects() then 3 else 9
	for index = 1, rings do
		local ring = effectPart("RailRing", Vector3.one, RAIL, Enum.Material.Neon)
		ring.Shape = Enum.PartType.Cylinder
		ring.Size = Vector3.new(0.12, 1, 1)
		ring.Transparency = 0.45
		ring.CFrame = along
			* CFrame.new(0, 0, -math.min(delta.Magnitude, 200) * (index - 0.5) / rings)
			* CFrame.Angles(0, math.pi / 2, 0)
		TweenService:Create(
			ring,
			TweenInfo.new(0.35 + index * 0.03, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Transparency = 1, Size = Vector3.new(0.05, 7, 7) }
		):Play()
		Debris:AddItem(ring, 0.8)
	end
	CombatVisuals.Flash(target, RAIL, if hit then 6 else 3)
end

-- A short bolt that flies there rather than being there at once.
local function rayShot(origin: Vector3, target: Vector3, hit: boolean)
	local delta = target - origin
	if delta.Magnitude < 0.5 then
		return
	end
	Sfx.Play("RayGun", origin)
	local bolt = effectPart("RayBolt", Vector3.new(0.7, 0.7, 7), RAY, Enum.Material.Neon)
	local along = CFrame.lookAt(origin, target)
	bolt.CFrame = along * CFrame.new(0, 0, -3)
	local seconds = math.clamp(delta.Magnitude / 1100, 0.04, 0.3)
	local flight = TweenService:Create(
		bolt,
		TweenInfo.new(seconds, Enum.EasingStyle.Linear),
		{ CFrame = along * CFrame.new(0, 0, -delta.Magnitude) }
	)
	flight.Completed:Once(function()
		bolt:Destroy()
		CombatVisuals.Flash(target, RAY, if hit then 2.6 else 1)
	end)
	flight:Play()
	Debris:AddItem(bolt, seconds + 0.2)
end

function CombatVisuals.CommanderShot(
	weaponId: string?,
	origin: Vector3,
	target: Vector3,
	hit: boolean,
	chain: { Vector3 }?
)
	if weaponId == "Launcher" then
		-- The rocket is drawn by whoever draws all the missiles.
		return
	elseif weaponId == "Railgun" then
		railShot(origin, target, hit)
		return
	elseif weaponId == "RayGun" then
		rayShot(origin, target, hit)
		return
	elseif weaponId == "Trident" then
		Sfx.Play("Trident", origin)
		crookedBolt(origin, target, STORM, 1.1, 7, 0.28)
		CombatVisuals.Flash(target, STORM, if hit then 4.5 else 2)
		local from = target
		for index, onward in chain or {} do
			local start = from
			task.delay(index * 0.07, function()
				crookedBolt(start, onward, STORM, 0.8, 4, 0.26)
				CombatVisuals.Flash(onward, STORM, 4)
			end)
			from = onward
		end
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
