--!strict

-- What a mine is made of: a dark disc with warning stripes and a red lamp. In The Deep it is
-- a ball on a chain, with the same stripes round it. Plain parts, few of them, and big enough
-- to be made out from up beside a kaiju's head.
local MineShape = {}

MineShape.LampName = "Lamp"

local DARK = Color3.fromRGB(38, 40, 46)
local STRIPE = Color3.fromRGB(255, 200, 10)
local LAMP = Color3.fromRGB(255, 38, 24)
local ACROSS = 11

local function part(parent: Model, name: string, size: Vector3, at: CFrame, color: Color3): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.CFrame = at
	made.Color = color
	made.Material = Enum.Material.SmoothPlastic
	made.Anchored = true
	made.CanCollide = false
	made.CanTouch = false
	made.CanQuery = false
	made.CastShadow = false
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Parent = parent
	return made
end

local UPRIGHT = CFrame.Angles(0, 0, math.rad(90))

local function lamp(parent: Model, at: Vector3, across: number)
	local made = part(parent, MineShape.LampName, Vector3.one * across, CFrame.new(at), LAMP)
	made.Shape = Enum.PartType.Ball
	made.Material = Enum.Material.Neon
	local light = Instance.new("PointLight")
	light.Color = LAMP
	light.Range = 22
	light.Brightness = 2
	light.Shadows = false
	light.Parent = made
end

-- Puts one together round the origin, standing on it.
function MineShape.Build(isDeep: boolean): Model
	local model = Instance.new("Model")
	model.Name = "Mine"
	-- All of it reaches a device at once, or none of it.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	if isDeep then
		local up = 11
		local foot =
			part(model, "Foot", Vector3.new(1, 6, 6), CFrame.new(0, 0.5, 0) * UPRIGHT, DARK)
		foot.Shape = Enum.PartType.Cylinder
		local chain = part(
			model,
			"Chain",
			Vector3.new(up, 0.7, 0.7),
			CFrame.new(0, up / 2, 0) * UPRIGHT,
			DARK
		)
		chain.Shape = Enum.PartType.Cylinder
		local ball = part(model, "Ball", Vector3.one * 7, CFrame.new(0, up, 0), DARK)
		ball.Shape = Enum.PartType.Ball
		local band = part(
			model,
			"Stripe",
			Vector3.new(1.3, 7.3, 7.3),
			CFrame.new(0, up, 0) * UPRIGHT,
			STRIPE
		)
		band.Shape = Enum.PartType.Cylinder
		lamp(model, Vector3.new(0, up + 4, 0), 2.6)
	else
		local disc = part(
			model,
			"Disc",
			Vector3.new(1, ACROSS, ACROSS),
			CFrame.new(0, 0.5, 0) * UPRIGHT,
			DARK
		)
		disc.Shape = Enum.PartType.Cylinder
		for index, aside in { -3.3, 0, 3.3 } do
			-- As long as the disc is there, so nothing sticks out over its edge.
			local long = 2 * math.sqrt((ACROSS / 2) ^ 2 - (math.abs(aside) + 0.7) ^ 2)
			part(
				model,
				`Stripe{index}`,
				Vector3.new(1.4, 0.16, long - 0.3),
				CFrame.new(aside, 1.04, 0),
				STRIPE
			)
		end
		lamp(model, Vector3.new(0, 1.5, 0), 3)
	end
	model.WorldPivot = CFrame.identity
	return model
end

return table.freeze(MineShape)
