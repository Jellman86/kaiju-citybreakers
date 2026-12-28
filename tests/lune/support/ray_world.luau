--!strict

-- Flat ground with plain solid shapes on it, to cast rays at as Roblox would: a ray that
-- starts inside a shape does not find it. A cylinder lies along X.

local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

export type Solid = { shape: string, size: any, frame: any }

local RayWorld = {}

-- How far along `way` a line from `from` gets into a shape `grow` bigger all round, and the
-- way that side of it faces. Both are seen from the shape itself.
local function enter(solid: Solid, from: any, way: any, grow: number): (number?, any)
	local half = solid.size / 2 + Vector3.one * grow
	local first, last, normal = -math.huge, math.huge, nil
	local function slab(at: number, along: number, reach: number, axis: any): boolean
		if math.abs(along) < 1e-9 then
			return math.abs(at) <= reach
		end
		local near, far = (-reach - at) / along, (reach - at) / along
		local side = -1
		if near > far then
			near, far, side = far, near, 1
		end
		if near > first then
			first, normal = near, axis * side
		end
		last = math.min(last, far)
		return first <= last
	end
	-- Where it goes into something round, square to `flat`.
	local function round(at: any, along: any, reach: number): boolean
		local a, b, c = along:Dot(along), at:Dot(along), at:Dot(at) - reach * reach
		if a < 1e-12 then
			return c <= 0
		end
		local root = b * b - a * c
		if root < 0 then
			return false
		end
		local near, far = (-b - math.sqrt(root)) / a, (-b + math.sqrt(root)) / a
		if near > first then
			first, normal = near, (at + along * near).Unit
		end
		last = math.min(last, far)
		return first <= last
	end
	local isHit: boolean
	if solid.shape == "Ball" then
		isHit = round(from, way, half.X)
	elseif solid.shape == "Cylinder" then
		local flat = Vector3.new(0, 1, 1)
		isHit = slab(from.X, way.X, half.X, Vector3.xAxis)
			and round(from * flat, way * flat, math.min(half.Y, half.Z))
	else
		isHit = slab(from.X, way.X, half.X, Vector3.xAxis)
			and slab(from.Y, way.Y, half.Y, Vector3.yAxis)
			and slab(from.Z, way.Z, half.Z, Vector3.zAxis)
	end
	if isHit and solid.shape == "Wedge" then
		-- Also under the slope, which goes up from the front to the back.
		local slope = Vector3.new(0, solid.size.Z, -solid.size.Y).Unit
		local at, along = from:Dot(slope) - grow, way:Dot(slope)
		if math.abs(along) < 1e-9 then
			isHit = at <= 0
		elseif along < 0 then
			if -at / along > first then
				first, normal = -at / along, slope
			end
		else
			last = math.min(last, -at / along)
		end
		isHit = isHit and first <= last
	end
	if isHit and first >= 0 and first <= 1 then
		return first, normal
	end
	return nil, nil
end

function RayWorld.Contains(solid: Solid, at: any): boolean
	local seen = solid.frame:PointToObjectSpace(at)
	local half = solid.size / 2
	if solid.shape == "Ball" then
		return seen.Magnitude < half.X
	elseif solid.shape == "Cylinder" then
		return math.abs(seen.X) < half.X
			and math.sqrt(seen.Y ^ 2 + seen.Z ^ 2) < math.min(half.Y, half.Z)
	end
	local isUnder = solid.shape ~= "Wedge" or seen.Y / half.Y < seen.Z / half.Z
	return isUnder
		and math.abs(seen.X) < half.X
		and math.abs(seen.Y) < half.Y
		and math.abs(seen.Z) < half.Z
end

-- `solids` can be swapped for others at any time.
function RayWorld.new(ground: number, solids: { Solid }): any
	local world = { solids = solids }
	local function cast(from: any, way: any, grow: number): any
		local first, normal = nil :: number?, nil
		if way.Y < 0 and from.Y >= ground and from.Y + way.Y <= ground then
			first, normal = (ground - from.Y) / way.Y, Vector3.yAxis
		end
		for _, solid in world.solids do
			local at, side = enter(
				solid,
				solid.frame:PointToObjectSpace(from),
				solid.frame:VectorToObjectSpace(way),
				grow
			)
			if at and (not first or at < first) then
				first, normal = at, solid.frame:VectorToWorldSpace(side)
			end
		end
		if not first then
			return nil
		end
		return {
			Position = from + way * first,
			Normal = normal,
			Distance = way.Magnitude * first,
			Material = "Slate",
		}
	end
	function world.Raycast(_: any, from: any, way: any): any
		return cast(from, way, 0)
	end
	function world.Spherecast(_: any, from: any, radius: number, way: any): any
		return cast(from, way, radius)
	end
	return world
end

return RayWorld
