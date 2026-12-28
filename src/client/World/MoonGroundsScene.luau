--!strict

-- Draws what lies between the streets and the glass in the cities of the moon (MoonGrounds):
-- cosmetic, local, built when the camera comes near and trodden down like all other decor.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MoonGrounds = require(ReplicatedStorage.Shared.World.MoonGrounds)
local PropKit = require(ReplicatedStorage.Shared.World.PropKit)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

export type Tools = {
	addChunk: (
		center: Vector3,
		reach: number,
		range: number,
		build: (chunk: any, model: Model) -> ()
	) -> (),
	addProp: (
		chunk: any,
		kind: string,
		position: Vector3,
		parts: { BasePart },
		reach: number?
	) -> (),
	-- Something the server says is standing or not, by its name there.
	addCover: (
		chunk: any,
		kind: string,
		position: Vector3,
		parts: { BasePart },
		id: string
	) -> (),
	isDown: (id: string) -> boolean,
}

local MoonGroundsScene = {}

-- Only what is at least this big throws a shadow.
local SHADOW_SIZE = 9
local SHAPES: { [string]: Enum.PartType } = {
	Block = Enum.PartType.Block,
	Cylinder = Enum.PartType.Cylinder,
	Ball = Enum.PartType.Ball,
}
local MATERIALS = {} :: { [string]: Enum.Material }
for _, material in Enum.Material:GetEnumItems() do
	MATERIALS[material.Name] = material
end

local function plain(piece: MoonGrounds.Piece): BasePart
	local part: BasePart
	if piece.shape == "Wedge" then
		part = Instance.new("WedgePart")
	else
		local made = Instance.new("Part")
		made.Shape = SHAPES[piece.shape]
		made.TopSurface = Enum.SurfaceType.Smooth
		made.BottomSurface = Enum.SurfaceType.Smooth
		part = made
	end
	part.Size = piece.size
	part.CFrame = piece.frame
	part.Color = piece.colour
	part.Material = MATERIALS[piece.material] or Enum.Material.SmoothPlastic
	part.Transparency = piece.clear or 0
	part.Reflectance = piece.shine or 0
	local thin = math.min(piece.size.X, piece.size.Y, piece.size.Z)
	part.CastShadow = piece.material ~= "Neon" and thin > 1 and piece.size.Magnitude > SHADOW_SIZE
	return part
end

-- What a kit has is made standing on its foot. Nil while it has not come yet.
local function fromKit(name: string, piece: MoonGrounds.Piece, sink: number): BasePart?
	local part = PropKit.Clone(name, piece.size.X)
	if part then
		part.CFrame = piece.frame * CFrame.new(0, part.Size.Y / 2 - sink, 0)
	end
	return part
end

-- Every part one piece takes: most are one, and a prop with a lit half is two.
function MoonGroundsScene.Make(piece: MoonGrounds.Piece, parent: Instance): { BasePart }
	local parts = {} :: { BasePart }
	local name = piece.name
	if piece.shape == "Mesh" and name then
		if not PropPieces.Has(name) then
			return parts
		end
		if piece.glow then
			local body, lit =
				PropPieces.PlaceLit(name, piece.frame, parent, piece.glow, piece.size.X)
			parts = { body, lit }
		else
			local body = PropPieces.Place(name, piece.frame, parent, piece.size.X)
			local sheet = body:FindFirstChildWhichIsA("SurfaceAppearance")
			if sheet then
				sheet.Color = piece.colour
			end
			parts = { body }
		end
		for _, part in parts do
			part.CastShadow = part.Size.Magnitude > SHADOW_SIZE * 2
		end
	elseif piece.shape == "Tree" and name then
		parts = { fromKit(name, piece, 0.4) } :: { BasePart }
	elseif piece.shape == "Cargo" then
		local kinds = PropKit.CargoOn(WorldPlan.Moon.id)
		local which = math.floor(math.abs(piece.frame.X * 0.37 + piece.frame.Y)) % #kinds + 1
		parts = { fromKit(kinds[which], piece, 0) } :: { BasePart }
	else
		parts = { plain(piece) }
	end
	for _, part in parts do
		part.Anchored = true
		part.CanTouch = false
		part.CanQuery = false
		-- What is solid is a part of the server's in the same place (MoonCoverService).
		part.CanCollide = false
		part.Parent = parent
	end
	if piece.light and parts[1] then
		local light = Instance.new("PointLight")
		light.Color = piece.colour
		light.Range = piece.light.range
		light.Brightness = piece.light.brightness
		light.Shadows = false
		light.Parent = parts[1]
	end
	return parts
end

-- One chunk for every plot and for every stretch of the promenade. `breathe` waits for the
-- next frame when it has taken long enough.
function MoonGroundsScene.Plan(tools: Tools, breathe: () -> ())
	for _, city in WorldPlan.CitiesOf(WorldPlan.Moon.id) do
		for _, group in MoonGrounds.Of(city, breathe) do
			tools.addChunk(group.center, group.reach, group.range, function(chunk, model)
				for _, thing in group.things do
					local parts = {} :: { BasePart }
					if thing.id and tools.isDown(thing.id) then
						-- Trodden down while nobody was near enough to have it drawn.
						tools.addCover(chunk, thing.kind, thing.at, parts, thing.id)
						continue
					end
					for _, piece in thing.pieces do
						for _, part in MoonGroundsScene.Make(piece, model) do
							table.insert(parts, part)
						end
					end
					if thing.id then
						tools.addCover(chunk, thing.kind, thing.at, parts, thing.id)
					elseif thing.kind ~= "Fixed" and #parts > 0 then
						tools.addProp(chunk, thing.kind, thing.at, parts, thing.reach)
					end
				end
			end)
		end
	end
end

return table.freeze(MoonGroundsScene)
