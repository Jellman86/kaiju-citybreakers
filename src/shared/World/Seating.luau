--!strict

-- Imported models keep their pivot wherever their author left it. This measures
-- how far the pivot sits above the lowest visible part, so a model can be stood
-- on the ground by server placement and client previews alike.
local Seating = {}

function Seating.PivotHeight(model: Model): number
	local lowest = math.huge
	for _, descendant in model:GetDescendants() do
		if
			descendant:IsA("BasePart")
			and descendant.Transparency < 0.95
			and descendant.Name ~= "CaptureZone"
		then
			local half = descendant.Size / 2
			local frame = descendant.CFrame
			local extent = math.abs(frame.RightVector.Y) * half.X
				+ math.abs(frame.UpVector.Y) * half.Y
				+ math.abs(frame.LookVector.Y) * half.Z
			lowest = math.min(lowest, frame.Position.Y - extent)
		end
	end
	return if lowest == math.huge then 0 else model:GetPivot().Position.Y - lowest
end

return table.freeze(Seating)
