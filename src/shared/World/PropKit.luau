--!strict

-- Original props generated for this project with Roblox's own mesh generator.
-- Every prop is a single textured mesh facing -Z, so hundreds of copies batch
-- into very few draw calls. See assets/ASSET_REGISTER.md for provenance.
local AssetService = game:GetService("AssetService")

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
	BoxTruck = {
		mesh = "rbxassetid://109822339416189",
		texture = "rbxassetid://91651967267103",
		size = Vector3.new(8, 10.8, 17.4),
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
		table.insert(ids, definition.texture)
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

-- Paint for the vehicles whose texture is plain white. Scripts may tint a surface
-- but not give it a texture, so the coats themselves ship in CarPaint. Each kind keeps to a few
-- colours because every extra one is another draw call.
local PAINTS: { [string]: { Color3 } } = {
	Hatchback = {
		Color3.fromRGB(214, 74, 62),
		Color3.fromRGB(94, 158, 132),
		Color3.fromRGB(238, 238, 232),
		Color3.fromRGB(226, 172, 74),
	},
	Sedan = {
		Color3.fromRGB(72, 112, 168),
		Color3.fromRGB(150, 58, 66),
		Color3.fromRGB(108, 114, 122),
		Color3.fromRGB(196, 178, 142),
	},
	Van = {
		Color3.fromRGB(240, 238, 230),
		Color3.fromRGB(232, 142, 62),
		Color3.fromRGB(86, 150, 176),
	},
	BoxTruck = {
		Color3.fromRGB(236, 236, 230),
		Color3.fromRGB(122, 164, 112),
		Color3.fromRGB(206, 92, 74),
	},
}

function PropKit.ClonePainted(name: string, scale: number?, random: Random): MeshPart?
	local part = PropKit.Clone(name, scale)
	local paints = PAINTS[name]
	local template = script.Parent.CarPaint:FindFirstChild(name)
	if part and paints and template then
		local coat = template:Clone() :: SurfaceAppearance
		coat.Color = paints[random:NextInteger(1, #paints)]
		coat.Parent = part
	end
	return part
end

return table.freeze(PropKit)
