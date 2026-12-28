--!strict

-- A red flare over the roofs, where a wave of the last stand sets out (LastStandRules): up
-- with a trail behind it, a flash, and then it hangs there and sinks, long enough to be seen
-- by somebody who has to turn round first. One ball, one trail and one light, moved by tweens.
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local Sfx = require(script.Parent.Sfx)

local SignalFlare = {}

local RED, HOT = Color3.fromRGB(255, 52, 40), Color3.fromRGB(255, 226, 190)
local UP, SINK = Vector3.new(0, 170, 0), Vector3.new(0, -34, 0)
local RISE_SECONDS, FLASH_SECONDS, HANG_SECONDS, FADE_SECONDS = 1.5, 0.4, 7, 0.8
-- Seen from 500 studs away on a phone.
local SMALL, FLASH, BURNING = 7, 44, 14
local TAIL_SECONDS = 2.4

function SignalFlare.Launch(from: Vector3)
	local ball = Instance.new("Part")
	ball.Name = "SignalFlare"
	ball.Shape = Enum.PartType.Ball
	ball.Anchored = true
	ball.CanCollide = false
	ball.CanQuery = false
	ball.CanTouch = false
	ball.CastShadow = false
	ball.Material = Enum.Material.Neon
	ball.Color = RED
	ball.Size = Vector3.one * SMALL
	ball.Position = from
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position, bottom.Position = Vector3.new(4, 0, 0), Vector3.new(-4, 0, 0)
	top.Parent, bottom.Parent = ball, ball
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.FaceCamera = true
	trail.Lifetime = TAIL_SECONDS
	trail.LightEmission = 0.7
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new(HOT, RED)
	trail.Transparency = NumberSequence.new(0.05, 1)
	trail.WidthScale = NumberSequence.new(1, 0.4)
	trail.Parent = ball
	local light = Instance.new("PointLight")
	light.Color = RED
	light.Range = 60
	light.Brightness = 3
	light.Parent = ball
	ball.Parent = workspace
	-- Whatever happens to the rest of this, it is gone after that.
	Debris:AddItem(ball, RISE_SECONDS + FLASH_SECONDS + HANG_SECONDS + FADE_SECONDS + 1)
	Sfx.Play("Rocket", from)

	local function to(seconds: number, style: Enum.EasingStyle, goal: { [string]: any })
		TweenService:Create(ball, TweenInfo.new(seconds, style, Enum.EasingDirection.Out), goal)
			:Play()
	end
	to(RISE_SECONDS, Enum.EasingStyle.Quad, { Position = from + UP })
	task.delay(RISE_SECONDS, function()
		ball.Color = HOT
		ball.Size = Vector3.one * FLASH
		to(FLASH_SECONDS, Enum.EasingStyle.Quad, { Size = Vector3.one * BURNING, Color = RED })
		to(HANG_SECONDS, Enum.EasingStyle.Sine, { Position = from + UP + SINK })
		task.wait(FLASH_SECONDS + HANG_SECONDS)
		to(FADE_SECONDS, Enum.EasingStyle.Linear, { Size = Vector3.one, Transparency = 1 })
	end)
end

return table.freeze(SignalFlare)
