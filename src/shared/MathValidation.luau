--!strict

-- Shared finite-number and direction validation helpers so NaN/Inf inputs
-- can never slip past Magnitude range checks on any client-facing remote.
local MathValidation = {}

function MathValidation.IsFiniteNumber(value: any): boolean
	return typeof(value) == "number" and value == value and math.abs(value) < math.huge
end

function MathValidation.IsFinitePositiveNumber(value: any): boolean
	return typeof(value) == "number" and value == value and value > 0 and value < math.huge
end

function MathValidation.IsFiniteVector3(value: any): boolean
	return typeof(value) == "Vector3"
		and value.X == value.X
		and value.Y == value.Y
		and value.Z == value.Z
		and math.abs(value.X) < math.huge
		and math.abs(value.Y) < math.huge
		and math.abs(value.Z) < math.huge
end

function MathValidation.IsFiniteCFrame(value: any): boolean
	return typeof(value) == "CFrame"
		and MathValidation.IsFiniteVector3(value.Position)
		and MathValidation.IsFiniteVector3(value.LookVector)
end

function MathValidation.NormalizeFiniteDirection(value: any): Vector3?
	if not MathValidation.IsFiniteVector3(value) then
		return nil
	end
	local mag = value.Magnitude
	if mag < 0.001 or mag ~= mag or mag == math.huge then
		return nil
	end
	local unit = value / mag
	if not MathValidation.IsFiniteVector3(unit) then
		return nil
	end
	return unit
end

return table.freeze(MathValidation)
