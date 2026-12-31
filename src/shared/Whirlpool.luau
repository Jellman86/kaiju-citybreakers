--!strict

-- Where Maelgrim's whirlpool goes and how hard it pulls. The server decides what it
-- does to things; each commander's own device drags that commander, because that is
-- where their character is moved from.
local Config = require(script.Parent.Config)

local Whirlpool = {}

local combat = Config.Combat
local GROUND_SEARCH = 420

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }
groundParams.IgnoreWater = false

-- On the ground below the sights, no further off than it can be thrown.
function Whirlpool.Center(from: Vector3, aimPoint: Vector3): Vector3
	local offset = (aimPoint - from) * Vector3.new(1, 0, 1)
	if offset.Magnitude > combat.WhirlpoolRange then
		offset = offset.Unit * combat.WhirlpoolRange
	end
	local at = from + offset
	-- From above both to well below both: the sights may be on open sky.
	local top = math.max(from.Y, aimPoint.Y) + 60
	local bottom = math.min(from.Y, aimPoint.Y) - GROUND_SEARCH
	local hit = workspace:Raycast(
		Vector3.new(at.X, top, at.Z),
		Vector3.new(0, bottom - top, 0),
		groundParams
	)
	return if hit then hit.Position else Vector3.new(at.X, from.Y, at.Z)
end

-- It is a column of water, not a ball: what matters is how far off its middle
-- something is, and whether it is above the top.
function Whirlpool.Reaches(center: Vector3, position: Vector3, radius: number): boolean
	local offset = position - center
	return offset.Y > -30
		and offset.Y < combat.WhirlpoolHeight
		and (offset * Vector3.new(1, 0, 1)).Magnitude <= radius
end

-- Studs a second towards the middle, and round it.
function Whirlpool.Pull(center: Vector3, position: Vector3): Vector3
	if not Whirlpool.Reaches(center, position, combat.WhirlpoolRadius) then
		return Vector3.zero
	end
	local inward = (center - position) * Vector3.new(1, 0, 1)
	local distance = inward.Magnitude
	if distance < 3 then
		return Vector3.zero
	end
	local depth = 1 - distance / combat.WhirlpoolRadius
	local direction = inward / distance
	local round = Vector3.new(direction.Z, 0, -direction.X)
	local speed = combat.WhirlpoolPull * (0.3 + 0.7 * depth)
	return direction * math.min(speed, distance * 4) + round * speed * 0.7
end

return table.freeze(Whirlpool)
