--!strict

-- A ring on the ground that fills up as somebody stands in it, made of short bars.
local Workspace = game:GetService("Workspace")

local SEGMENTS = 40
-- How long to leave ground that has not streamed in before trying it again.
local RETRY_SECONDS = 0.5

export type Ring = {
	-- Puts it down again if it has moved, or if the ground had not streamed in yet.
	Lay: (center: Vector3, radius: number) -> (),
	-- The first `share` of it in one colour and the rest in the other.
	Paint: (share: number, taken: Color3, rest: Color3, restTransparency: number) -> (),
	Hide: () -> (),
}

local GroundRing = {}

function GroundRing.Part(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Transparency = 1
	part.Parent = parent
	return part
end

function GroundRing.new(name: string, parent: Instance): Ring
	local segments = {} :: { Part }
	for _ = 1, SEGMENTS do
		table.insert(segments, GroundRing.Part(name, parent))
	end
	-- What it looks like now. Every one of these is asked for many times a second, and
	-- nearly always is what it was.
	local laidCenter: Vector3?, laidRadius, isWhole, laidAt = nil, 0, false, 0
	local colors, transparencies = {} :: { Color3 }, table.create(SEGMENTS, 1)
	return {
		Lay = function(center: Vector3, radius: number)
			if
				laidCenter == center
				and laidRadius == radius
				and (isWhole or os.clock() - laidAt < RETRY_SECONDS)
			then
				return
			end
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { Workspace.Terrain }
			local length = 2 * math.pi * radius / SEGMENTS * 0.72
			local found = 0
			for index, segment in segments do
				local angle = (index - 0.5) / SEGMENTS * math.pi * 2
				local out = Vector3.new(math.sin(angle), 0, -math.cos(angle))
				local spot = center + out * radius
				local hit =
					Workspace:Raycast(spot + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), params)
				found += if hit then 1 else 0
				local height = (if hit then hit.Position.Y else spot.Y) + 0.5
				segment.Size = Vector3.new(length, 0.7, 2.4)
				segment.CFrame = CFrame.lookAlong(Vector3.new(spot.X, height, spot.Z), out)
			end
			laidCenter, laidRadius, isWhole, laidAt = center, radius, found == SEGMENTS, os.clock()
		end,
		Paint = function(share: number, taken: Color3, rest: Color3, restTransparency: number)
			for index, segment in segments do
				local isTaken = index <= share * SEGMENTS
				local color = if isTaken then taken else rest
				local transparency = if isTaken then 0 else restTransparency
				if colors[index] ~= color then
					colors[index] = color
					segment.Color = color
				end
				if transparencies[index] ~= transparency then
					transparencies[index] = transparency
					segment.Transparency = transparency
				end
			end
		end,
		Hide = function()
			for index, segment in segments do
				if transparencies[index] ~= 1 then
					transparencies[index] = 1
					segment.Transparency = 1
				end
			end
		end,
	}
end

return table.freeze(GroundRing)
