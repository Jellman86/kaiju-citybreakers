--!strict

-- Hands out ready-to-place copies of the Blender city kit. The meshes and their
-- texture sheets come from assets/blender/citykit; one mesh works with any sheet
-- that shares its bay and floor layout, so pairs are made on demand and cloned.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KitPieces = {}

KitPieces.BayWidth = 8
KitPieces.FloorHeight = 10
KitPieces.StreetHeight = 13

type Prototype = { part: MeshPart, size: Vector3, pivot: Vector3 }

-- Roblox's importer turned every mesh half a circle about its own middle.
local IMPORT_TURN = CFrame.Angles(0, math.pi, 0)

local kit = ReplicatedStorage:WaitForChild("CityKit")
local meshes = kit:WaitForChild("Meshes")
local sheets = kit:WaitForChild("Sheets")
local prototypes = {} :: { [string]: Prototype }

local glow = 1

-- How brightly lit windows burn. Applies to pieces placed from now on; pieces
-- already out need `Light` called on them.
function KitPieces.SetGlow(strength: number)
	glow = strength
	for _, made in prototypes do
		KitPieces.Light(made.part)
	end
end

function KitPieces.Light(part: BasePart)
	local appearance = part:FindFirstChildOfClass("SurfaceAppearance")
	if appearance then
		appearance.EmissiveStrength = glow
	end
end

local function prototype(mesh: string, sheet: string?): Prototype
	local key = if sheet then `{mesh}|{sheet}` else mesh
	local known = prototypes[key]
	if known then
		return known
	end
	local source = meshes:FindFirstChild(mesh)
	assert(source and source:IsA("MeshPart"), `city kit has no mesh {mesh}`)
	local part = source:Clone()
	if sheet then
		local appearance = sheets:FindFirstChild(sheet)
		assert(appearance, `city kit has no sheet {sheet}`)
		appearance:Clone().Parent = part
	end
	KitPieces.Light(part)
	local made = { part = part, size = part.Size, pivot = part.PivotOffset.Position }
	part.PivotOffset = CFrame.identity
	prototypes[key] = made
	return made
end

-- `frame` is where the piece's own origin goes: the foot of the wall line for
-- panels, the middle of the underside for everything else. Fronts face +Z.
function KitPieces.Place(
	mesh: string,
	sheet: string?,
	frame: CFrame,
	scale: Vector3,
	color: Color3?
): MeshPart
	local from = prototype(mesh, sheet)
	local part = from.part:Clone()
	part.Size = from.size * scale
	part.CFrame = frame * CFrame.new(-from.pivot * scale) * IMPORT_TURN
	if color then
		-- The sheets mask their own tint, and that mask reads the appearance's
		-- colour rather than the part's.
		local appearance = part:FindFirstChildOfClass("SurfaceAppearance")
		if appearance then
			appearance.Color = color
		else
			part.Color = color
		end
	end
	return part
end

local SPLITS: { [number]: { number } } = {
	[2] = { 2 },
	[3] = { 3 },
	[4] = { 4 },
	[5] = { 3, 2 },
	[6] = { 6 },
	[7] = { 4, 3 },
	[8] = { 4, 4 },
	[9] = { 6, 3 },
	[10] = { 6, 4 },
	[11] = { 4, 4, 3 },
	[12] = { 6, 6 },
}

-- Panel widths, in bays, that fill a wall, and how many bays that is in total.
function KitPieces.SplitBays(length: number): ({ number }, number)
	local count = math.clamp(math.round(length / KitPieces.BayWidth), 2, 12)
	return SPLITS[count], count
end

-- The nearest width the four-sided boxes come in.
function KitPieces.BoxBays(length: number): number
	local bays = length / KitPieces.BayWidth
	return if bays < 2.5 then 2 elseif bays < 3.5 then 3 elseif bays < 5 then 4 else 6
end

-- Splits a storey count into the stack heights the kit has, tallest first.
function KitPieces.SplitFloors(floors: number, tallest: number): { number }
	local stacks = {}
	local height = tallest
	while floors > 0 do
		while height > floors do
			height /= 2
		end
		table.insert(stacks, height)
		floors -= height
	end
	return stacks
end

return table.freeze(KitPieces)
