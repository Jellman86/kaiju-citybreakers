--!strict

-- Gets a commander safely out of a gun or a vehicle. Only being blown out earns a
-- short shield. Stepping out by choice never does, on the ground or in mid-air, or
-- hopping in and out would be a way to never be hit. If the kaiju did it, they are
-- thrown clear of it as well.
local Launch = require(script.Parent.Launch)

local SHIELD_NAME = "EjectionShield"
local SHIELD_SECONDS = 3
local AIRBORNE_HEIGHT = 14
local DESCENT_SPEED = 24
local BRAKE_FORCE = 45000
local BRAKE_SECONDS = 16

local SafeDescent = {}

local function heightAboveGround(character: Model, root: BasePart): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local ground = workspace:Raycast(root.Position, Vector3.new(0, -500, 0), params)
	return if ground then ground.Distance else math.huge
end

-- For somebody who has yet to be got out of a wreck: the blow that wrecked it often goes on
-- to whoever is standing there, and must not have them as well.
function SafeDescent.Shield(character: Model)
	local existing = character:FindFirstChild(SHIELD_NAME)
	if existing then
		existing:Destroy()
	end
	local forceField = Instance.new("ForceField")
	forceField.Name = SHIELD_NAME
	forceField.Parent = character
	task.delay(SHIELD_SECONDS, function()
		if forceField.Parent then
			forceField:Destroy()
		end
	end)
end

local function parachute(character: Model, root: BasePart)
	local existing = root:FindFirstChild("ParachuteBrake")
	if existing then
		existing:Destroy()
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "ParachuteAttach"
	attachment.Parent = root
	local brake = Instance.new("LinearVelocity")
	brake.Name = "ParachuteBrake"
	brake.Attachment0 = attachment
	brake.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
	brake.LineDirection = Vector3.yAxis
	brake.LineVelocity = -DESCENT_SPEED
	brake.MaxForce = 0
	brake.Parent = root
	task.spawn(function()
		local startedAt = os.clock()
		while brake.Parent and root.Parent and os.clock() - startedAt < BRAKE_SECONDS do
			brake.MaxForce = if root.AssemblyLinearVelocity.Y < -DESCENT_SPEED
				then BRAKE_FORCE
				else 0
			task.wait(0.1)
			if os.clock() - startedAt > 1 and heightAboveGround(character, root) < 6 then
				break
			end
		end
		brake:Destroy()
		attachment:Destroy()
	end)
end

function SafeDescent.Begin(character: Model?, blownOut: boolean)
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	local airborne = heightAboveGround(character, root) > AIRBORNE_HEIGHT
	local isFlung = false
	if blownOut then
		SafeDescent.Shield(character)
		isFlung = Launch.Eject(character, root)
	end
	if airborne and not isFlung then
		parachute(character, root)
	end
end

return table.freeze(SafeDescent)
