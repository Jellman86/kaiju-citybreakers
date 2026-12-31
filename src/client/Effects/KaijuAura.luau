--!strict

-- What hangs about a kaiju once it has evolved, whatever it is doing: sparks, embers or
-- drips in its own colour, a glow on the street round it, and from the second evolution
-- the odd discharge into the ground at its feet. Nobody has to see it attack to know
-- how far it has come.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatVisuals = require(script.Parent.CombatVisuals)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local FIRST_DISCHARGE = 2
-- Further off than this nobody would see them.
local DISCHARGE_RANGE = 600

type Aura = { character: Model, level: number, glow: PointLight, motes: ParticleEmitter }
type Style = {
	speed: NumberRange,
	acceleration: Vector3,
	size: number,
	seconds: NumberRange,
	-- How much of its light falls on its own body. Pale skin takes on the colour of any
	-- light, so what shines on Perigon is weak and nearly white, and it stays grey.
	shine: number?,
}

-- Brontide crackles, Tecton throws embers up, Maelgrim drips. What comes off Perigon
-- just hangs there and slowly rises.
local STYLES: { [string]: Style } = {
	brontide = {
		speed = NumberRange.new(14, 34),
		acceleration = Vector3.zero,
		size = 2.6,
		seconds = NumberRange.new(0.25, 0.6),
	},
	tecton = {
		speed = NumberRange.new(4, 12),
		acceleration = Vector3.new(0, 22, 0),
		size = 2.2,
		seconds = NumberRange.new(1, 1.9),
	},
	maelgrim = {
		speed = NumberRange.new(2, 8),
		acceleration = Vector3.new(0, -26, 0),
		size = 2.8,
		seconds = NumberRange.new(0.8, 1.4),
	},
	perigon = {
		speed = NumberRange.new(0.5, 2.5),
		acceleration = Vector3.new(0, 5, 0),
		size = 2.4,
		seconds = NumberRange.new(2, 3.6),
		shine = 0.3,
	},
}

local KaijuAura = {}

local current: Aura? = nil
local dischargesAt = 0

-- The colour and strength of the light a kaiju gives off, for a strength of 1.
function KaijuAura.Shine(character: Model): (Color3, number)
	local accent = KaijuForm.Of(character).accent
	local style = STYLES[KaijuRoster.Of(character).id] or STYLES.brontide
	local shine = style.shine
	if shine then
		return accent:Lerp(Color3.new(1, 1, 1), 0.8), shine
	end
	return accent, 1
end

local function clear()
	local aura = current
	if aura then
		aura.glow:Destroy()
		aura.motes:Destroy()
		current = nil
	end
end

local function build(character: Model, chest: BasePart, level: number): Aura
	local form = KaijuForm.Of(character)
	local style = STYLES[KaijuRoster.Of(character).id] or STYLES.brontide
	local glow = Instance.new("PointLight")
	glow.Name = "AuraGlow"
	local color, shine = KaijuAura.Shine(character)
	glow.Color = color
	glow.Range = 60
	glow.Brightness = 1.1 * level * shine
	glow.Shadows = false
	glow.Parent = chest
	local motes = Instance.new("ParticleEmitter")
	motes.Name = "AuraMotes"
	motes.Texture = SPARKLE
	motes.Color = ColorSequence.new(form.core, form.accent)
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Shape = Enum.ParticleEmitterShape.Sphere
	motes.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Speed = style.speed
	motes.Acceleration = style.acceleration
	motes.Lifetime = style.seconds
	motes.Drag = 1
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.25, style.size * (1 + 0.2 * level)),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.Parent = chest
	return { character = character, level = level, glow = glow, motes = motes }
end

-- Call it a few times a second with whichever kaiju is about, if there is one.
function KaijuAura.Update(character: Model?)
	local level = KaijuForm.Level(character)
	local chest = if character then character:FindFirstChild("UpperTorso") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if
		not character
		or not chest
		or not chest:IsA("BasePart")
		or level == 0
		or not humanoid
		or humanoid.Health <= 0
	then
		clear()
		return
	end
	local aura = current
	if
		not aura
		or aura.character ~= character
		or aura.level ~= level
		or aura.motes.Parent ~= chest
	then
		clear()
		aura = build(character, chest, level)
		current = aura
	end
	local calm = Players.LocalPlayer:GetAttribute("ReducedEffects") == true
	local shown = aura :: Aura
	shown.motes.Rate = if calm then 4 * level else 14 * level
	local now = os.clock()
	if calm or level < FIRST_DISCHARGE or now < dischargesAt then
		return
	end
	dischargesAt = now
		+ (if level == FIRST_DISCHARGE then 2.6 else 1.3) * (0.7 + math.random() * 0.6)
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - chest.Position).Magnitude > DISCHARGE_RANGE then
		return
	end
	local heading = math.random() * math.pi * 2
	CombatVisuals.Surge(
		character,
		chest.Position
			+ Vector3.new(math.cos(heading), 0, math.sin(heading))
				* 24
				* KaijuForm.Of(character).scale,
		22 + 6 * level,
		1 + 0.5 * level
	)
end

return table.freeze(KaijuAura)
