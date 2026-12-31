--!strict

-- What an aircraft of a city's own leaves behind it (AirWing): fire and two white lines off
-- the wing tips on the island, a wake of bubbles in The Deep, blue flame on the moon.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

export type Jet = { sound: string }

local JetVisual = {}

local rgb = Color3.fromRGB
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local BUBBLE = "rbxassetid://97802141678799"
local MARK = "JetTrail"

type Look = {
	sound: string,
	nozzles: { Vector3 },
	-- Of the flame, where there is one: its width, and its colour near and far.
	flame: number,
	hot: Color3,
	cold: Color3,
	tips: { Vector3 },
	line: Color3,
	lineWidth: number,
	lineSeconds: number,
	bubbles: boolean,
}
local LOOKS: { [string]: Look } = {
	island = {
		sound = "Jets",
		nozzles = { Vector3.new(0, 0.2, 21) },
		flame = 3.4,
		hot = rgb(255, 236, 190),
		cold = rgb(255, 120, 40),
		tips = { Vector3.new(-16.4, 0.4, 9), Vector3.new(16.4, 0.4, 9) },
		line = rgb(240, 246, 252),
		lineWidth = 0.5,
		lineSeconds = 0.8,
		bubbles = false,
	},
	deep = {
		sound = "JetSub",
		nozzles = { Vector3.new(0, 0.2, 21) },
		flame = 0,
		hot = rgb(220, 250, 255),
		cold = rgb(120, 200, 230),
		tips = { Vector3.new(-14, 0, 6), Vector3.new(14, 0, 6) },
		line = rgb(196, 240, 250),
		lineWidth = 0.8,
		lineSeconds = 0.8,
		bubbles = true,
	},
	moon = {
		sound = "JetStar",
		nozzles = { Vector3.new(-11.4, -0.6, 18.8), Vector3.new(11.4, -0.6, 18.8) },
		flame = 3.8,
		hot = rgb(226, 242, 255),
		cold = rgb(70, 130, 255),
		tips = {},
		line = rgb(255, 255, 255),
		lineWidth = 0.6,
		lineSeconds = 0.6,
		bubbles = false,
	},
}

local function streak(
	root: BasePart,
	at: Vector3,
	width: number,
	seconds: number,
	colors: ColorSequence,
	glow: number
)
	local inner, outer = Instance.new("Attachment"), Instance.new("Attachment")
	inner.Position = at - Vector3.new(width / 2, 0, 0)
	outer.Position = at + Vector3.new(width / 2, 0, 0)
	inner.Parent = root
	outer.Parent = root
	local trail = Instance.new("Trail")
	trail.Name = MARK
	trail.Attachment0 = inner
	trail.Attachment1 = outer
	trail.Lifetime = seconds
	trail.FaceCamera = true
	trail.LightEmission = glow
	trail.LightInfluence = 1 - glow
	trail.Color = colors
	trail.Transparency = NumberSequence.new(if glow > 0.5 then 0.35 else 0.55, 1)
	trail.WidthScale = NumberSequence.new(1, if glow > 0.5 then 0.25 else 1.4)
	trail.Parent = root
end

local function plume(root: BasePart, at: Vector3, look: Look)
	local mark = Instance.new("Attachment")
	mark.Name = MARK
	-- Its own up axis is the way the jet blows.
	mark.CFrame = CFrame.new(at) * CFrame.Angles(math.pi / 2, 0, 0)
	mark.Parent = root
	local made = Instance.new("ParticleEmitter")
	made.EmissionDirection = Enum.NormalId.Top
	made.Rotation = NumberRange.new(0, 360)
	if look.bubbles then
		made.Texture = BUBBLE
		made.Color = ColorSequence.new(look.hot)
		made.Size = NumberSequence.new(1.2, 2.6)
		made.Transparency = NumberSequence.new(0.15, 1)
		made.Lifetime = NumberRange.new(0.8, 1.5)
		made.Speed = NumberRange.new(4, 14)
		made.SpreadAngle = Vector2.new(24, 24)
		made.Acceleration = Vector3.new(0, 7, 0)
		made.Rate = 60
	else
		made.Texture = FIRE
		made.LightEmission = 1
		made.LightInfluence = 0
		made.Brightness = 2.4
		made.Color = ColorSequence.new(look.hot, look.cold)
		made.Size = NumberSequence.new(look.flame, look.flame * 0.35)
		made.Transparency = NumberSequence.new(0.1, 1)
		made.Lifetime = NumberRange.new(0.16, 0.3)
		made.Speed = NumberRange.new(34, 52)
		made.SpreadAngle = Vector2.new(4, 4)
		-- It is blown out of something that flies, and not left hanging where it was.
		made.LockedToPart = true
		made.Rate = 70
	end
	made.Parent = mark
end

function JetVisual.New(_model: Model, root: BasePart): Jet
	local look = LOOKS[WorldPlan.RegionAt(root.Position.X).id]
	if not root:FindFirstChild(MARK) then
		for _, at in look.nozzles do
			plume(root, at, look)
			if look.flame > 0 then
				streak(root, at, look.flame * 0.7, 0.07, ColorSequence.new(look.hot, look.cold), 1)
			end
		end
		for _, at in look.tips do
			streak(root, at, look.lineWidth, look.lineSeconds, ColorSequence.new(look.line), 0.2)
		end
	end
	return { sound = look.sound }
end

-- One that has been shot down has no engine left.
function JetVisual.PutOut(root: BasePart)
	for _, thing in root:GetChildren() do
		if thing.Name == MARK then
			local emitter = thing:FindFirstChildOfClass("ParticleEmitter")
			if emitter then
				emitter.Enabled = false
			elseif thing:IsA("Trail") then
				thing.Enabled = false
			end
		end
	end
end

return table.freeze(JetVisual)
