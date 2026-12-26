--!strict

-- The path of a shell. A gun on a roof lobs it high, down onto the spot it was aimed
-- at; a tank sends it fast and nearly flat. The server flies it, clients draw the same
-- curve and raise the barrel to match.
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

-- From a tank: `speed` along the way it points, raised just enough to come down on
-- the target.
function ShellArc.Shoot(origin: Vector3, target: Vector3, speed: number): Vector3
	local offset = target - origin
	local distance = offset.Magnitude
	if distance < 0.01 then
		return Vector3.zAxis * -speed
	end
	local seconds = distance / math.max(speed, 1)
	return offset / seconds - ShellArc.Gravity * (seconds / 2)
end

function ShellArc.At(origin: Vector3, velocity: Vector3, seconds: number): Vector3
	return origin + velocity * seconds + ShellArc.Gravity * (seconds * seconds / 2)
end

return table.freeze(ShellArc)
