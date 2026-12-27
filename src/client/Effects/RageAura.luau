--!strict

-- A kaiju on a rampage steams and glows, whoever plays it, so that commanders can see it
-- coming and know to wait it out. The server says until when, on its body (RampageService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraShake = require(script.Parent.CameraShake)
local CombatVisuals = require(script.Parent.CombatVisuals)
local KaijuAura = require(script.Parent.KaijuAura)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local Sfx = require(script.Parent.Sfx)

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
-- It comes off all of the upper body.
local VENTS = table.freeze({ "Head", "UpperTorso", "LeftUpperArm", "RightUpperArm" })
local RATE, CALM_RATE = 22, 6

type Rage = { character: Model, made: { Instance } }

local RageAura = {}

local current: Rage? = nil

local function clear()
	local rage = current
	if not rage then
		return
	end
	current = nil
	for _, made in rage.made do
		if made:IsA("ParticleEmitter") then
			-- What is in the air already drifts away by itself.
			made.Enabled = false
			task.delay(made.Lifetime.Max, function()
				made:Destroy()
			end)
		else
			made:Destroy()
		end
	end
end

local function steam(vent: BasePart, form: KaijuForm.Form, calm: boolean): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name = "RageSteam"
	made.Texture = SMOKE
	made.Color = ColorSequence.new(form.core, form.accent)
	made.LightEmission = 0.7
	made.LightInfluence = 0
	made.EmissionDirection = Enum.NormalId.Top
	made.SpreadAngle = Vector2.new(35, 35)
	made.Speed = NumberRange.new(16, 30)
	made.Acceleration = Vector3.new(0, 14, 0)
	made.Drag = 1.2
	made.Lifetime = NumberRange.new(0.8, 1.5)
	made.Rotation = NumberRange.new(0, 360)
	made.RotSpeed = NumberRange.new(-60, 60)
	made.Size = NumberSequence.new(5, 17)
	made.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	made.Rate = if calm then CALM_RATE else RATE
	made.Parent = vent
	return made
end

-- Call it a few times a second with whichever kaiju is about, if there is one.
function RageAura.Update(character: Model?)
	local ends = character and character:GetAttribute(RampageRules.RageAttribute)
	local chest = character and character:FindFirstChild("UpperTorso")
	if
		not character
		or type(ends) ~= "number"
		or workspace:GetServerTimeNow() >= ends
		or not chest
		or not chest:IsA("BasePart")
	then
		clear()
		return
	end
	if current and current.character == character then
		return
	end
	clear()
	local calm = Players.LocalPlayer:GetAttribute("ReducedEffects") == true
	local form = KaijuForm.Of(character)
	local glow = Instance.new("PointLight")
	glow.Name = "RageGlow"
	local color, shine = KaijuAura.Shine(character)
	glow.Color = color
	glow.Range = 60
	glow.Brightness = (if calm then 2 else 4.5) * shine
	glow.Shadows = false
	glow.Parent = chest
	local made: { Instance } = { glow }
	for _, name in VENTS do
		local vent = character:FindFirstChild(name)
		if vent and vent:IsA("BasePart") then
			table.insert(made, steam(vent, form, calm))
		end
	end
	current = { character = character, made = made }
	Sfx.Roar(KaijuRoster.Of(character).id, chest.Position)
	CombatVisuals.Shockring(chest.Position - Vector3.new(0, 18, 0) * form.scale, 70, form.accent)
	if not calm then
		CameraShake.AddAt(chest.Position, 0.4, 260)
	end
end

return table.freeze(RageAura)
