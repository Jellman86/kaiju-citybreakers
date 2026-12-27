--!strict

-- A missile as a player sees it: a finned body on a tongue of flame that lights,
-- gathers speed, leans into its turns and leaves its path hanging in the air. The
-- server flies the real one and says where it is a few times a second; this fills
-- in the rest and closes the gap a little every frame, so it never jumps.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CombatVisuals = require(script.Parent.CombatVisuals)
local DustPool = require(script.Parent.DustPool)
local MissileFlight = require(ReplicatedStorage.Shared.MissileFlight)
local Sfx = require(script.Parent.Sfx)

local MissileVisual = {}

export type Missile = {
	root: Part,
	flame: Part,
	light: PointLight,
	band: Part,
	trail: Trail,
	smoke: ParticleEmitter,
	position: Vector3,
	velocity: Vector3,
	-- Which way the server last said it was going.
	course: Vector3,
	heading: Vector3,
	-- What is still to be made up between here and where the server has it.
	gap: Vector3,
	roll: number,
	age: number,
	-- Until the flame next changes size.
	flicker: number,
	-- Out of its cell and coasting, with its motor still to light.
	cold: boolean,
	token: number,
	size: number,
}

local BODY = Color3.fromRGB(226, 230, 236)
local DARK = Color3.fromRGB(52, 58, 70)
local GAP_RATE = 7
-- It comes round to a new course in a curve, not a corner.
local COURSE_RATE = 13
local TURN_RATE = 13
-- Long enough for the trail to fade before the body is used again.
local REST_SECONDS = 1.3
local FLICKER_SECONDS = 1 / 18

-- Ones that are not flying, by how big they are.
local pools = {} :: { [number]: { Missile } }

local function piece(root: Part, size: Vector3, offset: CFrame, color: Color3): Part
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	part.CFrame = root.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = root
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	part.Parent = root
	return part
end

local function ball(part: Part): Part
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	return part
end

local function build(size: number): Missile
	local root = Instance.new("Part")
	root.Name = "Missile"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CastShadow = false

	local along = CFrame.Angles(0, math.pi / 2, 0)
	local tube = piece(root, Vector3.new(4.8, 1.15, 1.15) * size, along, BODY)
	tube.Shape = Enum.PartType.Cylinder
	ball(piece(root, Vector3.new(1.15, 1.15, 2.6) * size, CFrame.new(0, 0, -2.4 * size), DARK))
	local band =
		piece(root, Vector3.new(0.5, 1.24, 1.24) * size, CFrame.new(0, 0, -size) * along, DARK)
	band.Shape = Enum.PartType.Cylinder
	for _, tilt in { 45, 135 } do
		local turned = CFrame.Angles(0, 0, math.rad(tilt))
		piece(root, Vector3.new(3.6, 0.14, 1.3) * size, CFrame.new(0, 0, 1.9 * size) * turned, DARK)
	end
	local flame = ball(
		piece(
			root,
			Vector3.new(1.1, 1.1, 4) * size,
			CFrame.new(0, 0, 4 * size),
			Color3.fromRGB(255, 196, 96)
		)
	)
	flame.Material = Enum.Material.Neon
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 84)
	light.Range = 16
	light.Brightness = 1.4
	light.Shadows = false
	light.Parent = flame

	local left = Instance.new("Attachment")
	left.Position = Vector3.new(-1.1, 0, 2.6) * size
	left.Parent = root
	local right = Instance.new("Attachment")
	right.Position = Vector3.new(1.1, 0, 2.6) * size
	right.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = left
	trail.Attachment1 = right
	trail.FaceCamera = true
	trail.Lifetime = 1.1
	trail.LightEmission = 0.15
	trail.LightInfluence = 0.6
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 188, 104)),
		ColorSequenceKeypoint.new(0.1, Color3.fromRGB(226, 220, 214)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 156)),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(0.3, 0.4),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 1.6),
	})
	trail.Enabled = false
	trail.Parent = root

	local tail = Instance.new("Attachment")
	tail.Position = Vector3.new(0, 0, 3) * size
	tail.Orientation = Vector3.new(0, 180, 0)
	tail.Parent = root
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(190, 188, 188))
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.4 * size),
		NumberSequenceKeypoint.new(1, 5 * size),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.45),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Lifetime = NumberRange.new(0.6, 1)
	smoke.Rate = 26
	smoke.Speed = NumberRange.new(2, 6)
	smoke.SpreadAngle = Vector2.new(14, 14)
	smoke.EmissionDirection = Enum.NormalId.Front
	smoke.Enabled = false
	smoke.Parent = tail

	return {
		root = root,
		flame = flame,
		light = light,
		band = band,
		trail = trail,
		smoke = smoke,
		position = Vector3.zero,
		velocity = Vector3.zero,
		course = Vector3.zero,
		heading = -Vector3.zAxis,
		gap = Vector3.zero,
		roll = 0,
		age = 0,
		flicker = 0,
		cold = false,
		token = 0,
		size = size,
	}
end

function MissileVisual.Launch(
	origin: Vector3,
	velocity: Vector3,
	team: Color3,
	cold: boolean?,
	size: number?
): Missile
	local big = size or 1
	local missile = table.remove(pools[big] or {}) or build(big)
	missile.token += 1
	missile.position = origin
	missile.velocity = velocity
	missile.course = velocity
	missile.heading = if velocity.Magnitude > 0.1 then velocity.Unit else Vector3.yAxis
	missile.gap = Vector3.zero
	missile.roll = math.random() * math.pi * 2
	missile.age = 0
	missile.band.Color = team
	missile.root.CFrame = CFrame.lookAt(origin, origin + missile.heading)
	for _, part in missile.root:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = 0
		end
	end
	missile.cold = cold == true
	missile.flame.Transparency = if missile.cold then 1 else 0
	missile.light.Enabled = not missile.cold
	missile.root.Parent = Workspace
	missile.trail:Clear()
	missile.trail.Enabled = not missile.cold
	missile.smoke.Enabled = true
	return missile
end

local function ignite(missile: Missile)
	missile.cold = false
	missile.age = MissileFlight.BoostSeconds
	missile.flame.Transparency = 0
	missile.light.Enabled = true
	missile.trail:Clear()
	missile.trail.Enabled = true
	local tail = missile.position - missile.heading * 4 * missile.size
	Sfx.Play("Rocket", tail)
	CombatVisuals.Flash(tail, Color3.fromRGB(255, 190, 104), 3.5 * missile.size)
	-- What comes out of the back of it, knocked straight down.
	DustPool.Burst(CFrame.new(tail) * CFrame.Angles(math.pi, 0, 0), {
		count = 9,
		size = 7 * missile.size,
		speed = 46,
		lifetime = 0.9,
		color = Color3.fromRGB(214, 206, 198),
		area = Vector3.one * 1.5,
		spread = 24,
		opacity = 0.6,
	})
end

-- The flame lights with a cough, then roars as the missile picks up speed.
local function burn(missile: Missile, dt: number)
	missile.flicker -= dt
	if missile.flicker <= 0 then
		missile.flicker = FLICKER_SECONDS
		local strength = math.clamp(missile.age / 0.25, 0.25, 1) * (0.8 + math.random() * 0.4)
		missile.flame.Size = Vector3.new(1.1, 1.1, 4.4) * strength * missile.size
		missile.light.Brightness = 1.4 * strength
	end
end

function MissileVisual.Steer(missile: Missile, position: Vector3, velocity: Vector3)
	missile.gap = position - missile.position
	missile.course = velocity
end

function MissileVisual.Step(missile: Missile, dt: number)
	missile.age += dt
	if missile.cold then
		if missile.age >= MissileFlight.Vertical.PopSeconds then
			ignite(missile)
		else
			missile.course = MissileFlight.Coast(missile.course, dt)
		end
	end
	missile.velocity = missile.velocity:Lerp(missile.course, 1 - math.exp(-COURSE_RATE * dt))
	local speed = missile.course.Magnitude
	if speed < 0.1 then
		return
	end
	if not missile.cold and missile.age > MissileFlight.BoostSeconds then
		speed = math.min(MissileFlight.TopSpeed, speed + MissileFlight.Acceleration * dt)
	end
	local direction = if missile.velocity.Magnitude > 0.1
		then missile.velocity.Unit
		else missile.course.Unit
	missile.course = missile.course.Unit * speed
	missile.velocity = direction * speed
	local closing = missile.gap * (1 - math.exp(-GAP_RATE * dt))
	missile.gap -= closing
	missile.position += missile.velocity * dt + closing
	local before = missile.heading
	local blended = before:Lerp(direction, 1 - math.exp(-TURN_RATE * dt))
	missile.heading = if blended.Magnitude > 0.01 then blended.Unit else direction
	missile.roll += dt * 1.6
	missile.root.CFrame = CFrame.lookAt(missile.position, missile.position + missile.heading)
		* CFrame.Angles(0, 0, missile.roll)
	burn(missile, dt)
end

-- For one whose way is worked out somewhere else: it is put here, nose first. Its motor
-- lights as soon as `lit`.
function MissileVisual.Follow(missile: Missile, position: Vector3, lit: boolean, dt: number)
	missile.age += dt
	local moved = position - missile.position
	missile.position = position
	if moved.Magnitude > 0.01 then
		local blended = missile.heading:Lerp(moved.Unit, 1 - math.exp(-TURN_RATE * dt))
		missile.heading = if blended.Magnitude > 0.01 then blended.Unit else moved.Unit
	end
	missile.roll += dt * 1.6
	missile.root.CFrame = CFrame.lookAt(position, position + missile.heading)
		* CFrame.Angles(0, 0, missile.roll)
	if missile.cold and lit then
		ignite(missile)
	end
	burn(missile, dt)
end

function MissileVisual.Release(missile: Missile)
	missile.trail.Enabled = false
	missile.smoke.Enabled = false
	missile.light.Enabled = false
	for _, part in missile.root:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = 1
		end
	end
	local token = missile.token
	task.delay(REST_SECONDS, function()
		if missile.token == token then
			missile.root.Parent = nil
			local pool = pools[missile.size] or {}
			pools[missile.size] = pool
			table.insert(pool, missile)
		end
	end)
end

return table.freeze(MissileVisual)
