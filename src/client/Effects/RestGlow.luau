--!strict

-- Green light rising off a kaiju that is getting its strength back (KaijuRest), so that whoever
-- drove it out of a city can see from there that it must not be left alone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuRest = require(ReplicatedStorage.Shared.KaijuRest)
local Rumble = require(script.Parent.Rumble)
local Sfx = require(script.Parent.Sfx)

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"
local GREEN = Color3.fromRGB(96, 232, 110)
local RATE = table.freeze({ Fast = 46, Slow = 12 }) :: { [string]: number }

local RestGlow = {}

local motes: ParticleEmitter? = nil
local healing: Model? = nil

local function build(chest: BasePart, scale: number): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Name = "RestGlow"
	made.Texture = SPARKLE
	made.Color = ColorSequence.new(GREEN)
	made.LightEmission = 0.8
	made.LightInfluence = 0
	made.Shape = Enum.ParticleEmitterShape.Sphere
	made.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	made.Speed = NumberRange.new(2, 7)
	made.Acceleration = Vector3.new(0, 26, 0)
	made.Lifetime = NumberRange.new(1.2, 2.2)
	made.Drag = 0.6
	made.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, 4 * scale),
		NumberSequenceKeypoint.new(1, 0),
	})
	made.Parent = chest
	return made
end

-- Call it a few times a second with whichever kaiju is about, if there is one.
function RestGlow.Update(character: Model?)
	local pace = if character then character:GetAttribute(KaijuRest.Attribute) else nil
	local chest = if character then character:FindFirstChild("UpperTorso") else nil
	local heals = if pace == "Fast" then character else nil
	if heals and heals ~= healing then
		Sfx.Play("HealStart", heals:GetPivot().Position)
		if heals == Players.LocalPlayer.Character then
			Rumble.Play("Heal")
		end
	end
	healing = heals
	local rate = if type(pace) == "string" then RATE[pace] else nil
	if not rate or not chest or not chest:IsA("BasePart") then
		if motes then
			motes.Enabled = false
			if not motes:IsDescendantOf(workspace) then
				motes = nil
			end
		end
		return
	end
	local made = motes
	if not made or made.Parent ~= chest then
		if made then
			made:Destroy()
		end
		made = build(chest, KaijuForm.Of(character).scale)
		motes = made
	end
	local shown = made :: ParticleEmitter
	shown.Rate = if Players.LocalPlayer:GetAttribute("ReducedEffects") == true
		then rate * 0.35
		else rate
	shown.Enabled = true
end

return table.freeze(RestGlow)
