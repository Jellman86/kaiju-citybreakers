--!strict

-- One of the submarine's torpedoes as a player sees it: as long as a bus, with a red nose, a
-- screw that spins and a thick rope of bubbles behind it. Where it is at any moment is worked
-- out by whoever has it fly (StrikeShots).
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local BUBBLE = "rbxassetid://97802141678799"
local rgb = Color3.fromRGB
local BODY = rgb(74, 88, 98)
local NOSE = rgb(232, 62, 48)
local BRASS = rgb(204, 158, 74)
local FOAM = rgb(226, 246, 252)
local LAMP = rgb(255, 96, 72)
local LENGTH, WIDTH = 30, 6.4
-- Until the last of its wake has gone.
local REST_SECONDS = 2.2
local TURN_RATE = 9
local BLINK = 5
local BLAST_BUBBLES = 80

export type Torpedo = {
	root: Part,
	screw: BasePart,
	screwWeld: Weld,
	lamp: PointLight,
	trails: { Trail },
	foam: ParticleEmitter,
	position: Vector3,
	heading: Vector3,
	age: number,
}

local TorpedoVisual = {}

local function piece(
	root: Part,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): (Part, Weld)
	local part = Instance.new("Part")
	part.Size = size
	part.Color = color
	part.Material = material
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
	return part, weld
end

local function wake(root: Part, turn: number): Trail
	local side = CFrame.Angles(0, 0, turn)
	local left, right = Instance.new("Attachment"), Instance.new("Attachment")
	left.Position = side * Vector3.new(-2.6, 0, LENGTH / 2)
	right.Position = side * Vector3.new(2.6, 0, LENGTH / 2)
	left.Parent = root
	right.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = left
	trail.Attachment1 = right
	trail.FaceCamera = turn == 0
	trail.Lifetime = 1.7
	trail.LightEmission = 0.35
	trail.LightInfluence = 0.4
	trail.Color = ColorSequence.new(FOAM)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.4, 0.6),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new(0.7, 3)
	trail.Parent = root
	return trail
end

function TorpedoVisual.Launch(start: CFrame): Torpedo
	local root = Instance.new("Part")
	root.Name = "Torpedo"
	root.Size = Vector3.one * 0.2
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = start
	local along = CFrame.Angles(0, math.pi / 2, 0)
	local plastic, metal = Enum.Material.SmoothPlastic, Enum.Material.Metal
	local hull = piece(root, Vector3.new(LENGTH, WIDTH, WIDTH), along, BODY, plastic)
	hull.Shape = Enum.PartType.Cylinder
	local nose = piece(root, Vector3.one * WIDTH, CFrame.new(0, 0, -LENGTH / 2), NOSE, plastic)
	nose.Shape = Enum.PartType.Ball
	for _, place in { -LENGTH * 0.34, LENGTH * 0.3 } do
		local band = piece(
			root,
			Vector3.new(1.4, WIDTH + 0.5, WIDTH + 0.5),
			CFrame.new(0, 0, place) * along,
			if place < 0 then NOSE else BRASS,
			plastic
		)
		band.Shape = Enum.PartType.Cylinder
	end
	for _, turn in { 0, math.pi / 2 } do
		piece(
			root,
			Vector3.new(WIDTH * 2.1, 0.7, 5),
			CFrame.new(0, 0, LENGTH / 2 - 2) * CFrame.Angles(0, 0, turn + math.pi / 4),
			BRASS,
			metal
		)
	end
	local screw, screwWeld = piece(
		root,
		Vector3.new(WIDTH * 1.2, 1.5, 0.8),
		CFrame.new(0, 0, LENGTH / 2 + 1.6),
		BRASS,
		metal
	)
	local lamp = Instance.new("PointLight")
	lamp.Color = LAMP
	lamp.Range = 46
	lamp.Brightness = 3
	lamp.Shadows = false
	lamp.Parent = nose

	local tail = Instance.new("Attachment")
	tail.CFrame = CFrame.new(0, 0, LENGTH / 2 + 2) * CFrame.Angles(0, math.pi, 0)
	tail.Parent = root
	local foam = Instance.new("ParticleEmitter")
	foam.Texture = BUBBLE
	foam.Color = ColorSequence.new(FOAM)
	foam.Size = NumberSequence.new(1.6, 4.6)
	foam.Transparency = NumberSequence.new(0.1, 1)
	foam.Lifetime = NumberRange.new(1, 1.9)
	foam.Rate = 70
	foam.Speed = NumberRange.new(3, 12)
	foam.SpreadAngle = Vector2.new(34, 34)
	foam.Acceleration = Vector3.new(0, 7, 0)
	foam.EmissionDirection = Enum.NormalId.Front
	foam.Parent = tail

	local made: Torpedo = {
		root = root,
		screw = screw,
		screwWeld = screwWeld,
		lamp = lamp,
		trails = { wake(root, 0), wake(root, math.pi / 2) },
		foam = foam,
		position = start.Position,
		heading = start.LookVector,
		age = 0,
	}
	root.Parent = Workspace
	return made
end

-- It is here now, nose first. `tumble` is how far it has turned over, if it has been hit.
function TorpedoVisual.Follow(torpedo: Torpedo, position: Vector3, dt: number, tumble: number?)
	torpedo.age += dt
	local moved = position - torpedo.position
	torpedo.position = position
	if moved.Magnitude > 0.01 then
		local blended = torpedo.heading:Lerp(moved.Unit, 1 - math.exp(-TURN_RATE * dt))
		torpedo.heading = if blended.Magnitude > 0.01 then blended.Unit else moved.Unit
	end
	torpedo.root.CFrame = CFrame.lookAlong(position, torpedo.heading)
		* CFrame.Angles(tumble or 0, 0, 0)
	torpedo.screwWeld.C0 = CFrame.new(0, 0, LENGTH / 2 + 1.6)
		* CFrame.Angles(0, 0, torpedo.age * 26)
	torpedo.lamp.Brightness = if torpedo.age * BLINK % 1 < 0.5 then 4 else 0.6
end

-- It has gone off. Its wake stays a moment.
function TorpedoVisual.Release(torpedo: Torpedo)
	for _, part in torpedo.root:GetChildren() do
		if part:IsA("BasePart") then
			part.Transparency = 1
		end
	end
	torpedo.lamp.Enabled = false
	torpedo.foam.Enabled = false
	for _, trail in torpedo.trails do
		trail.Enabled = false
	end
	task.delay(REST_SECONDS, torpedo.root.Destroy, torpedo.root)
end

-- A blast under water: a bubble that swells as wide as `radius` in no time, holds for a blink
-- and falls in on itself, and a great cloud of small ones that boils up out of it.
function TorpedoVisual.Blast(at: Vector3, radius: number)
	local bubble = Instance.new("Part")
	bubble.Name = "TorpedoBlast"
	bubble.Shape = Enum.PartType.Ball
	bubble.Material = Enum.Material.ForceField
	bubble.Color = FOAM
	bubble.Size = Vector3.one * radius * 0.4
	bubble.Anchored = true
	bubble.CanCollide = false
	bubble.CanQuery = false
	bubble.CanTouch = false
	bubble.CastShadow = false
	bubble.CFrame = CFrame.new(at)
	local glow = Instance.new("PointLight")
	glow.Color = rgb(255, 214, 150)
	glow.Range = 60
	glow.Brightness = 6
	glow.Shadows = false
	glow.Parent = bubble
	local middle = Instance.new("Attachment")
	middle.Parent = bubble
	local boil = Instance.new("ParticleEmitter")
	boil.Texture = BUBBLE
	boil.Color = ColorSequence.new(FOAM)
	boil.LightEmission = 0.4
	boil.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.5, 1),
		NumberSequenceKeypoint.new(0.3, 8, 4),
		NumberSequenceKeypoint.new(1, 11, 5),
	})
	boil.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.6, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	boil.Lifetime = NumberRange.new(1.2, 2.6)
	boil.Speed = NumberRange.new(radius * 0.5, radius * 2.6)
	boil.Drag = 2.6
	boil.SpreadAngle = Vector2.new(180, 180)
	boil.Acceleration = Vector3.new(0, 26, 0)
	boil.Enabled = false
	boil.Parent = middle
	bubble.Parent = Workspace
	boil:Emit(BLAST_BUBBLES)

	local swell = TweenInfo.new(0.3, Enum.EasingStyle.Quint, Enum.EasingDirection.Out)
	TweenService:Create(bubble, swell, { Size = Vector3.one * radius * 2 }):Play()
	TweenService:Create(glow, TweenInfo.new(0.5), { Brightness = 0 }):Play()
	task.delay(0.36, function()
		local fall = TweenInfo.new(0.34, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		TweenService:Create(bubble, fall, { Size = Vector3.one * radius * 0.7, Transparency = 1 })
			:Play()
	end)
	Debris:AddItem(bubble, 3.2)
end

return table.freeze(TorpedoVisual)
