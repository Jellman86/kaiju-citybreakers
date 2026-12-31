--!strict

-- How a car folds up when it hits something. Its mesh hangs on a cage of bones, and
-- this says where each of those goes for a blow from any side: pushed in where it was
-- hit, bulging beside that, and creased at random so that no two wrecks are alike.
-- Looks only; nothing here is part of the damage. assets/studio/bend_cars.luau builds
-- the same cage into the meshes, so the two have to change together.
local CrumpleRules = {}

-- How far the side that was hit is pushed in, as a share of the length that way.
CrumpleRules.Depth = 0.5
CrumpleRules.Bulge = 0.24
-- Creases, in shares of the shortest side.
CrumpleRules.Crease = 0.11
CrumpleRules.Twist = 0.75

-- `at` runs from -0.5 to 0.5 along each side of the car.
export type Joint = { name: string, at: Vector3 }

local function rows(size: Vector3): number
	return math.clamp(math.round(size.Z / 2.6), 4, 9)
end

function CrumpleRules.Joints(size: Vector3): { Joint }
	local joints = {}
	local long = rows(size)
	for x = 0, 2 do
		for y = 0, 2 do
			for z = 0, long - 1 do
				-- Nothing hangs on the ones right in the middle.
				if x == 1 and y == 1 and z > 0 and z < long - 1 then
					continue
				end
				table.insert(joints, {
					name = `J{x}{y}{z}`,
					at = Vector3.new(x / 2 - 0.5, y / 2 - 0.5, z / (long - 1) - 0.5),
				})
			end
		end
	end
	return joints
end

-- How far round it a bone pulls on the bodywork.
function CrumpleRules.Reach(size: Vector3): number
	return math.max(size.X / 2, size.Y / 2, size.Z / (rows(size) - 1)) * 1.35
end

-- How far a bone at `at` moves, on top of however far it `has` already. `blow` is a unit vector, in the car's own space, from
-- its middle towards what it hit; `strength` runs from 0 to 1.
function CrumpleRules.Bend(
	size: Vector3,
	at: Vector3,
	has: Vector3,
	blow: Vector3,
	strength: number,
	random: Random
): CFrame
	local position = size * at + has
	local half = (math.abs(blow.X) * size.X + math.abs(blow.Y) * size.Y + math.abs(blow.Z) * size.Z)
		/ 2
	-- 1 at the side that was hit and 0 at the far one.
	local near = math.clamp((position:Dot(blow) / half + 1) / 2, 0, 1)
	near = near * near * (3 - 2 * near)
	local along = blow * position:Dot(blow)
	local crease =
		Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
	local shortest = math.min(size.X, size.Y, size.Z)
	local push = -blow * half * 2 * CrumpleRules.Depth * near * random:NextNumber(0.75, 1.15)
	local bulge = (position - along) * CrumpleRules.Bulge * near
	local jag = crease * shortest * CrumpleRules.Crease * (0.4 + near)
	local twist = crease * CrumpleRules.Twist * (0.2 + near)
	return CFrame.new((push + bulge + jag) * strength)
		* CFrame.Angles(twist.X * strength, twist.Y * strength, twist.Z * strength)
end

-- The side of a wreck that is nearest to facing down, for which way up it comes to
-- rest, as a unit vector in its own space. `down` is straight down in that space.
function CrumpleRules.Underside(down: Vector3): Vector3
	local x, y, z = math.abs(down.X), math.abs(down.Y), math.abs(down.Z)
	-- Nothing stands on its nose for long.
	if x > y and x > z * 0.5 then
		return Vector3.new(if down.X > 0 then 1 else -1, 0, 0)
	end
	return Vector3.new(0, if down.Y > 0 then 1 else -1, 0)
end

return table.freeze(CrumpleRules)
