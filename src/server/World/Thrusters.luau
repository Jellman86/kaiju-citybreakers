--!strict

-- What holds a flyer up on the moon, where blades would have nothing to bite on: four
-- jets, one at each corner, each over a small flame.
local FLAME = Color3.fromRGB(120, 226, 255)

local Thrusters = {}

local function cylinder(model: Model, name: string, across: number, high: number, at: CFrame): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(high, across, across)
	part.CFrame = at * CFrame.Angles(0, 0, math.pi / 2)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Parent = model
	return part
end

-- `middle` is the middle of the craft, `half` how far out the jets stand from it.
function Thrusters.Add(model: Model, middle: CFrame, half: Vector2, scale: number)
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			local at = middle * CFrame.new(x * half.X * scale, 0, z * half.Y * scale)
			local arm = Instance.new("Part")
			arm.Name = "ThrusterArm"
			arm.Size = Vector3.new(half.X, 0.7, 1.1) * scale
			arm.CFrame = at * CFrame.new(-x * half.X * scale / 2, 0.3 * scale, 0)
			arm.Material = Enum.Material.Metal
			arm.Color = Color3.fromRGB(196, 200, 208)
			arm.Anchored = true
			arm.CanCollide = false
			arm.CanTouch = false
			arm.CanQuery = false
			arm.Parent = model
			local pod = cylinder(model, "ThrusterPod", 3 * scale, 3.4 * scale, at)
			pod.Material = Enum.Material.Metal
			pod.Color = Color3.fromRGB(70, 76, 88)
			local flame = cylinder(
				model,
				"ThrusterFlame",
				2.3 * scale,
				0.7 * scale,
				at * CFrame.new(0, -1.9 * scale, 0)
			)
			flame.Material = Enum.Material.Neon
			flame.Color = FLAME
			flame.CastShadow = false
		end
	end
end

return table.freeze(Thrusters)
