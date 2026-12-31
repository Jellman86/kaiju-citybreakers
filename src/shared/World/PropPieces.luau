--!strict

-- Hands out copies of the hero props made in Blender (assets/blender/props, and reef for
-- what grows in the sea). Each has its origin at its foot or its middle, faces LookVector,
-- and may have a second mesh that glows, called <name>_Glow. Corals come in more than one
-- colour, called <name>_2 and so on: where one stands decides which it is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropPieces = {}

local props = ReplicatedStorage:WaitForChild("Props")
local reef = ReplicatedStorage:WaitForChild("Reef")

-- Painted in the shipyard's colours, and then forty years under the sea.
local RUST = Color3.fromRGB(206, 176, 150)
local WORN: { [string]: Color3 } = { WarshipBow = RUST, WarshipStern = RUST, Shipwreck = RUST }

local kinds = {} :: { [string]: { Instance } }
local function reefKinds(name: string): { Instance }
	local found = kinds[name]
	if not found then
		found = {}
		local piece = reef:FindFirstChild(name)
		while piece do
			table.insert(found, piece)
			piece = reef:FindFirstChild(`{name}_{#found + 1}`)
		end
		kinds[name] = found
	end
	return found
end

function PropPieces.Has(name: string): boolean
	return #reefKinds(name) > 0 or props:FindFirstChild(name) ~= nil
end

-- `scale` resizes about the origin, so a prop stays where it was put.
function PropPieces.Place(name: string, frame: CFrame, parent: Instance?, scale: number?): MeshPart
	local colours = reefKinds(name)
	local source = if #colours > 0
		then colours[math.floor(math.abs(frame.X * 0.37 + frame.Z * 0.53)) % #colours + 1]
		else props:WaitForChild(name, 10)
	assert(source and source:IsA("MeshPart"), `there is no prop called {name}`)
	local part = source:Clone()
	local sheet = if WORN[name] then part:FindFirstChildWhichIsA("SurfaceAppearance") else nil
	if sheet then
		sheet.Color = WORN[name]
	end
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
