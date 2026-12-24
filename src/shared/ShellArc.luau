--!strict

-- The path of a cannon shell: lobbed high, down onto the spot it was aimed at. The
-- server flies it, clients draw the same curve and raise the barrel to match.
local ShellArc = {}

ShellArc.Gravity = Vector3.new(0, -85, 0)
local SHORTEST_FLIGHT = 0.55
local LONGEST_FLIGHT = 3

-- `speed` is how fast it covers the ground, whatever its height.
function ShellArc.Launch(origin: Vector3, target: Vector3, speed: number): Vector3
	local offset = target - origin
	local flat = Vector3.new(offset.X, 0, offset.Z).Magnitude
	local seconds = math.clamp(flat / math.max(speed, 1), SHORTEST_FLIGHT, LONGEST_FLIGHT)
	return offset / seconds - ShellArc.Gravity * (seconds / 2)
end

function ShellArc.At(origin: Vector3, velocity: Vector3, seconds: number): Vector3
	return origin + velocity * seconds + ShellArc.Gravity * (seconds * seconds / 2)
end

return table.freeze(ShellArc)
