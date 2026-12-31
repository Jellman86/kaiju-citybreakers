--!strict

-- Sends every part of a body off together, turning as one. Whoever simulates the
-- body has to do this: the server for somebody knocked out, their own device for
-- somebody who is still playing.
local RunService = game:GetService("RunService")

local LaunchRules = require(script.Parent.LaunchRules)

local BodyThrow = {}

local TURNS_PER_SECOND = 1.3
-- A body going limp loses its first push, so it is given for a few steps.
local PUSH_STEPS = 6

local function push(character: Model, root: BasePart, velocity: Vector3, spin: Vector3)
	local centre = root.Position
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and not part.Anchored then
			part.AssemblyLinearVelocity = velocity + spin:Cross(part.Position - centre)
			part.AssemblyAngularVelocity = spin
		end
	end
end

-- The part to watch: the root is left behind by a body that has gone limp.
function BodyThrow.Middle(character: Model?): BasePart?
	local middle = character
		and (
			character:FindFirstChild("UpperTorso")
			or character:FindFirstChild("Torso")
			or character:FindFirstChild("HumanoidRootPart")
		)
	return if middle and middle:IsA("BasePart") then middle else nil
end

function BodyThrow.Parts(character: Model): { BasePart }
	local parts = {} :: { BasePart }
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
		end
	end
	return parts
end

-- Speeds all of a body up alike for one step, so that no limb pulls on another.
function BodyThrow.Lean(parts: { BasePart }, acceleration: Vector3, seconds: number)
	for _, part in parts do
		if part.AssemblyRootPart == part and not part.Anchored then
			part:ApplyImpulse(acceleration * (part.AssemblyMass * seconds))
		end
	end
end

-- Yields for the few steps it takes.
function BodyThrow.Send(character: Model, velocity: Vector3)
	local spin = LaunchRules.Spin(velocity, TURNS_PER_SECOND)
	for _ = 1, PUSH_STEPS do
		local middle = BodyThrow.Middle(character)
		if not middle or not character:IsDescendantOf(workspace) then
			return
		end
		push(character, middle, velocity, spin)
		RunService.PreSimulation:Wait()
	end
end

return table.freeze(BodyThrow)
