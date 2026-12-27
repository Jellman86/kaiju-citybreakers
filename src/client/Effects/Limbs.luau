--!strict

-- Posing a person's body from code, joint by joint, on top of what the animator has done with
-- it. A joint is a Motor6D or, on a newer body, an AnimationConstraint.
local Limbs = {}

function Limbs.Joint(character: Model, name: string): any
	local found = character:FindFirstChild(name, true)
	return if found and (found:IsA("Motor6D") or found:IsA("AnimationConstraint"))
		then found
		else nil
end

-- Turns one joint so that the part it carries ends up facing the way asked.
function Limbs.Face(motor: any, rotation: CFrame, blend: number)
	local parent: CFrame, child: CFrame
	if motor:IsA("Motor6D") then
		if not motor.Part0 then
			return
		end
		parent, child = motor.Part0.CFrame * motor.C0, motor.C1
	else
		if not motor.Attachment0 or not motor.Attachment1 then
			return
		end
		parent, child = motor.Attachment0.WorldCFrame, motor.Attachment1.CFrame
	end
	local wanted = parent.Rotation:Inverse() * rotation * child.Rotation
	motor.Transform = motor.Transform:Lerp(wanted, blend)
end

-- Points a limb along something. It hangs down its own -Y, and its front goes with the way it
-- bends.
function Limbs.Reach(motor: any, along: Vector3, front: Vector3, blend: number)
	local down = along.Unit
	local side = down:Cross(front)
	if side.Magnitude > 0.05 then
		Limbs.Face(motor, CFrame.fromMatrix(Vector3.zero, side.Unit, -down), blend)
	end
end

return table.freeze(Limbs)
