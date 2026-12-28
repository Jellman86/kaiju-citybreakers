--!strict

-- Position-only trauma shake. Leaving rotation alone means it composes with both
-- the scripted mouse camera and Roblox's touch and gamepad camera.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Rumble = require(script.Parent.Rumble)

local CameraShake = {}

local RENDER_STEP = "CitybreakersCameraShake"
local DECAY_PER_SECOND = 1.35
local MAXIMUM_OFFSET = 3.2
local FELT_FROM = 0.35

local trauma = 0
local sustained = 0
local clock = 0
local started = false

function CameraShake.Start()
	if started then
		return
	end
	started = true
	RunService:BindToRenderStep(RENDER_STEP, Enum.RenderPriority.Camera.Value + 5, function(dt)
		if trauma <= 0 and sustained <= 0 then
			return
		end
		clock += dt * 17
		trauma = math.max(sustained, trauma - DECAY_PER_SECOND * dt)
		local camera = workspace.CurrentCamera
		if not camera or Players.LocalPlayer:GetAttribute("ReducedEffects") == true then
			return
		end
		local strength = trauma * trauma * MAXIMUM_OFFSET
		camera.CFrame *= CFrame.new(
			math.noise(clock, 0.3) * strength * 2,
			math.noise(0.7, clock) * strength * 2,
			0
		)
	end)
end

-- `feel` is what it is like in the hands, if that is not only a matter of how hard it is
-- (RumbleRules.Kinds).
function CameraShake.Add(amount: number, feel: string?)
	trauma = math.clamp(trauma + amount, 0, 1)
	if feel then
		Rumble.Play(feel)
	else
		Rumble.Hit(amount)
	end
end

-- A rumble that goes on until it is set back to zero.
function CameraShake.Sustain(level: number)
	sustained = math.clamp(level, 0, 1)
	Rumble.Hum(sustained > 0)
end

-- Strength falls off linearly to nothing at `radius` studs from the camera.
-- What is hardly there any more has no feel of its own either.
function CameraShake.AddAt(position: Vector3, amount: number, radius: number, feel: string?)
	local camera = workspace.CurrentCamera
	if camera then
		local distance = (camera.CFrame.Position - position).Magnitude
		local share = math.clamp(1 - distance / radius, 0, 1)
		CameraShake.Add(amount * share, if share >= FELT_FROM then feel else nil)
	end
end

return table.freeze(CameraShake)
