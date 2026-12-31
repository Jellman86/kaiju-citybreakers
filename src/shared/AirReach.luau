--!strict

-- Whether an area attack catches something that is flying. What a kaiju does to the
-- ground goes up as well as out: lightning, burning rock or a spout of water, drawn as
-- high as it hurts (see CombatVisuals.Surge). So for a gunship an attack is a column,
-- as wide as the ring on the ground, and hovering over a kaiju is not a hiding place.
local AirReach = {}

-- About half of a gunship: it is caught by its body, not by the point in its middle.
AirReach.Pad = 9
-- Something flying in a dip below the kaiju is still over the ring.
AirReach.Below = 70

export type Reaches = (position: Vector3) -> boolean

local function between(height: number, top: number): boolean
	return height >= -AirReach.Below and height <= top
end

-- A ring of this radius, `top` studs up from its middle.
function AirReach.Ring(center: Vector3, radius: number, top: number): Reaches
	local reach = radius + AirReach.Pad
	return function(position)
		local offset = position - center
		return between(offset.Y, top) and offset.X ^ 2 + offset.Z ^ 2 <= reach * reach
	end
end

-- The same for an attack that is a box in front of a kaiju.
function AirReach.Box(frame: CFrame, size: Vector3, top: number): Reaches
	return function(position)
		local offset = frame:PointToObjectSpace(position)
		return between(offset.Y, top)
			and math.abs(offset.X) <= size.X / 2 + AirReach.Pad
			and math.abs(offset.Z) <= size.Z / 2 + AirReach.Pad
	end
end

return table.freeze(AirReach)
