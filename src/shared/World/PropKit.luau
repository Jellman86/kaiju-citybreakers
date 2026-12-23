--!strict

-- Original props generated for this project with Roblox's own mesh generator.
-- Every prop is a single textured mesh facing -Z, so hundreds of copies batch
-- into very few draw calls. See assets/ASSET_REGISTER.md for provenance.
local AssetService = game:GetService("AssetService")

-- A prop with no texture is painted by its part colour.
export type Definition = { mesh: string, texture: string, size: Vector3 }

local PropKit = {}

local DEFINITIONS: { [string]: Definition } = {
	Hatchback = {
		mesh = "rbxassetid://116584887586455",
		texture = "rbxassetid://80599901545860",
		size = Vector3.new(6.955, 5.5, 10.399),
	},
	Taxi = {
		mesh = "rbxassetid://124949599231809",
		texture = "rbxassetid://81849872458894",
		size = Vector3.new(5.786, 5.5, 8.57),
	},
	Pickup = {
		mesh = "rbxassetid://73632426462487",
		texture = "rbxassetid://120731061695790",
		size = Vector3.new(6.784, 7, 11.974),
	},
	Sedan = {
		mesh = "rbxassetid://96108089945810",
		texture = "rbxassetid://91064165676643",
		size = Vector3.new(6.6, 4.8, 10.8),
	},
	Van = {
		mesh = "rbxassetid://127343086938340",
		texture = "rbxassetid://70732677170209",
		size = Vector3.new(7.2, 7.9, 12.6),
	},
	RedCar = {
		mesh = "rbxassetid://104637287129407",
		texture = "rbxassetid://129127412145273",
		size = Vector3.new(6, 5.6, 8.4),
	},
	TealSedan = {
		mesh = "rbxassetid://123326608481380",
		texture = "rbxassetid://91034270116873",
		size = Vector3.new(6.5, 4.9, 10.8),
	},
	OrangeVan = {
		mesh = "rbxassetid://107295647567989",
		texture = "rbxassetid://113406093551146",
		size = Vector3.new(7, 6.9, 10.6),
	},
	CreamCar = {
		mesh = "rbxassetid://78561160435065",
		texture = "rbxassetid://110574142711663",
		size = Vector3.new(5.6, 5.3, 8),
	},
	RedTruck = {
		mesh = "rbxassetid://78320869157913",
		texture = "rbxassetid://77257074691976",
		size = Vector3.new(7.4, 10.6, 12.6),
	},
	Bus = {
		mesh = "rbxassetid://72263804102852",
		texture = "rbxassetid://134412478979179",
		size = Vector3.new(9, 8.275, 31.424),
	},
	Broadleaf = {
		mesh = "rbxassetid://96625328809801",
		texture = "rbxassetid://87904335980323",
		size = Vector3.new(19.4, 20, 16.97),
	},
	Maple = {
		mesh = "rbxassetid://124412934146704",
		texture = "rbxassetid://105218344466063",
		size = Vector3.new(16.44, 19, 15.42),
	},
	Palm = {
		mesh = "rbxassetid://85802540320324",
		texture = "rbxassetid://70417289135198",
		size = Vector3.new(17.263, 21, 17.323),
	},
	Pine = {
		mesh = "rbxassetid://87062153773398",
		texture = "rbxassetid://126411084876084",
		size = Vector3.new(14.902, 17.883, 15),
	},
	-- Modelled in Blender: assets/blender/citykit/container.py.
	Container = {
		mesh = "rbxassetid://80565834495587",
		texture = "",
		size = Vector3.new(8, 8.06, 20.12),
	},
	HarbourCrane = {
		mesh = "rbxassetid://82136912771260",
		texture = "rbxassetid://117931726936817",
		size = Vector3.new(26.738, 90, 105.649),
	},
	CargoShip = {
		mesh = "rbxassetid://91405767889163",
		texture = "rbxassetid://99884255388467",
		size = Vector3.new(46, 58.091, 71.621),
	},
	HeliBody = {
		mesh = "rbxassetid://88641150934596",
		texture = "rbxassetid://130278658604467",
		size = Vector3.new(6.087, 8.318, 15.894),
	},
	HeliTailRotor = {
		mesh = "rbxassetid://129094388885947",
		texture = "rbxassetid://139772067334614",
		size = Vector3.new(3.636, 4.465, 0.557),
	},
	ReconBuggy = {
		mesh = "rbxassetid://103268988374479",
		texture = "rbxassetid://119179830966049",
		size = Vector3.new(8.797, 8, 14.18),
	},
	WaterTank = {
		mesh = "rbxassetid://104128969513715",
		texture = "rbxassetid://140214298282177",
		size = Vector3.new(7.467, 18, 7.509),
	},
	Sailboat = {
		mesh = "rbxassetid://112577083169921",
		texture = "rbxassetid://103431785210181",
		size = Vector3.new(10, 19.83, 15.236),
	},
	TankHull = {
		mesh = "rbxassetid://93472674188066",
		texture = "rbxassetid://76360745038210",
		size = Vector3.new(10.247, 5.31, 11.32),
	},
	TankTurret = {
		mesh = "rbxassetid://133256999620871",
		texture = "rbxassetid://137434045584333",
		size = Vector3.new(7.062, 4.326, 7.008),
	},
	TankBarrel = {
		mesh = "rbxassetid://108616672377046",
		texture = "rbxassetid://79341696747960",
		size = Vector3.new(1.29, 1.33, 6.581),
	},
}

local templates = {} :: { [string]: MeshPart }
local loading = {} :: { [string]: boolean }

function PropKit.GetDefinition(name: string): Definition?
	return DEFINITIONS[name]
end

function PropKit.TextureIds(): { string }
	local ids = {}
	for _, definition in DEFINITIONS do
		if definition.texture ~= "" then
			table.insert(ids, definition.texture)
		end
	end
	return ids
end

-- Yields. Returns nil when the asset cannot load so callers can fall back.
function PropKit.Load(name: string): MeshPart?
	if templates[name] then
		return templates[name]
	end
	local definition = DEFINITIONS[name]
	if not definition then
		return nil
	end
	while loading[name] do
		task.wait(0.05)
	end
	if templates[name] then
		return templates[name]
	end
	loading[name] = true
	for attempt = 1, 3 do
		local succeeded, result = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(definition.mesh), {
				CollisionFidelity = Enum.CollisionFidelity.Box,
				RenderFidelity = Enum.RenderFidelity.Automatic,
			})
		end)
		if succeeded then
			local part = result :: MeshPart
			part.Name = name
			part.TextureID = definition.texture
			part.Size = definition.size
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			templates[name] = part
			break
		elseif attempt == 3 then
			warn(`[PropKit] {name} is unavailable: {result}`)
		else
			task.wait(attempt)
		end
	end
	loading[name] = nil
	return templates[name]
end

function PropKit.LoadAll()
	for name in DEFINITIONS do
		task.spawn(PropKit.Load, name)
	end
end

-- Non-yielding; returns nil until the prop has loaded.
function PropKit.Clone(name: string, scale: number?): MeshPart?
	local template = templates[name]
	if not template then
		return nil
	end
	local part = template:Clone()
	if scale and scale ~= 1 then
		part.Size = template.Size * scale
	end
	return part
end

return table.freeze(PropKit)
