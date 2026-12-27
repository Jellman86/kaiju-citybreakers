--!strict

-- A dome on the moon losing its air: everything loose in the streets goes for the hole,
-- and a white plume stands out of it until there is none left. The other way round from
-- FloodVisual, and kept to the same clock (FloodRules).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraShake = require(script.Parent.CameraShake)
local DustPool = require(script.Parent.DustPool)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local Sfx = require(script.Parent.Sfx)

local FROST = Color3.fromRGB(232, 242, 255)
local DUST = Color3.fromRGB(196, 196, 204)
local PLUME_SECONDS = 6.4
local GUST_SECONDS = 0.1
local FLAT = Vector3.new(1, 0, 1)

export type Leak = {
	dome: FloodRules.Dome,
	breach: Vector3,
	outward: Vector3,
	part: Part,
	plume: ParticleEmitter,
	sound: Sfx.LoopHandle?,
	gustAt: number,
	random: Random,
}

local AirVisual = {}

function AirVisual.Begin(dome: FloodRules.Dome, breach: Vector3): Leak
	local outward = ((breach - dome.center) * FLAT).Unit
	local hole = breach + Vector3.new(0, 60, 0)
	local part = Instance.new("Part")
	part.Name = "LocalLeak"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(170, 110, 20)
	part.CFrame = CFrame.lookAlong(hole - outward * 30, outward)
	local plume = Instance.new("ParticleEmitter")
	plume.Texture = "rbxasset://textures/particles/smoke_main.dds"
	plume.EmissionDirection = Enum.NormalId.Front
	plume.Color = ColorSequence.new(FROST)
	plume.LightInfluence = 0.5
	plume.LightEmission = 0.25
	plume.Rate = if game:GetService("Players").LocalPlayer:GetAttribute("ReducedEffects")
			== true
		then 30
		else 95
	plume.Speed = NumberRange.new(210, 340)
	plume.SpreadAngle = Vector2.new(13, 13)
	plume.Lifetime = NumberRange.new(1, 1.8)
	plume.Rotation = NumberRange.new(0, 360)
	plume.RotSpeed = NumberRange.new(-60, 60)
	plume.Size = NumberSequence.new(26, 105)
	plume.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(0.4, 0.68),
		NumberSequenceKeypoint.new(1, 1),
	})
	plume.Parent = part
	part.Parent = workspace
	CameraShake.AddAt(breach, 1.15, 850)
	return {
		dome = dome,
		breach = breach,
		outward = outward,
		part = part,
		plume = plume,
		sound = Sfx.Loop("Jetpack", hole),
		gustAt = 0,
		random = Random.new(),
	}
end

function AirVisual.End(leak: Leak)
	if leak.sound then
		leak.sound:Stop()
		leak.sound = nil
	end
	leak.part:Destroy()
end

-- Says whether there is anything left to draw.
function AirVisual.Step(leak: Leak, seconds: number): boolean
	if seconds >= PLUME_SECONDS + 1.8 then
		return false
	end
	local left = math.clamp((PLUME_SECONDS - seconds) / PLUME_SECONDS, 0, 1)
	leak.plume.Enabled = left > 0
	leak.plume.TimeScale = 0.45 + 0.55 * left
	if leak.sound then
		leak.sound:SetVolume(left)
	end
	if seconds < FloodRules.LeavingSeconds and seconds - leak.gustAt > GUST_SECONDS then
		leak.gustAt = seconds
		-- Street dust, streaming for the hole from as far in as it has begun to pull.
		local back = FloodRules.Rush(leak.dome, seconds) * leak.random:NextNumber(0.25, 1)
		local way = CFrame.Angles(0, leak.random:NextNumber(-0.8, 0.8), 0)
			:VectorToWorldSpace(-leak.outward)
		local at = leak.breach + way * back + Vector3.new(0, leak.random:NextNumber(6, 40), 0)
		if FloodRules.IsInside(leak.dome, at) then
			DustPool.Burst(CFrame.lookAlong(at, -way) * CFrame.Angles(-math.pi / 2, 0, 0), {
				count = 9,
				size = 14,
				speed = 150,
				lifetime = 1.1,
				color = DUST,
				area = Vector3.new(60, 8, 30),
				opacity = 0.5,
				spread = 10,
			})
		end
	end
	return true
end

return table.freeze(AirVisual)
