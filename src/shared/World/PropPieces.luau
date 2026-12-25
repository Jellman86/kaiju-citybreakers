--!strict

-- Hands out copies of the hero props made in Blender (assets/blender/props). Each
-- has its origin at its foot or its middle, faces LookVector, and may have a second
-- mesh that glows, called <name>_Glow.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropPieces = {}

local props = ReplicatedStorage:WaitForChild("Props")

function PropPieces.Has(name: string): boolean
	return props:FindFirstChild(name) ~= nil
end

-- `scale` resizes about the origin, so a prop stays where it was put.
function PropPieces.Place(name: string, frame: CFrame, parent: Instance?, scale: number?): MeshPart
	local source = props:WaitForChild(name, 10)
	assert(source and source:IsA("MeshPart"), `there is no prop called {name}`)
	local part = source:Clone()
	local by = scale or 1
	if by ~= 1 then
		local pivot = part.PivotOffset
		part.Size *= by
		part.PivotOffset = pivot.Rotation + pivot.Position * by
	end
	part:PivotTo(frame)
	part.Parent = parent
	return part
end

-- The prop and its lit half, which takes the given colour.
function PropPieces.PlaceLit(
	name: string,
	frame: CFrame,
	parent: Instance,
	glow: Color3,
	scale: number?
): (MeshPart, MeshPart)
	local body = PropPieces.Place(name, frame, parent, scale)
	local lit = PropPieces.Place(`{name}_Glow`, frame, parent, scale)
	lit.Color = glow
	return body, lit
end

return table.freeze(PropPieces)
