--!strict

-- Original props generated for this project with Roblox's own mesh generator.
-- Every prop is a single textured mesh facing -Z, so hundreds of copies batch
-- into very few draw calls. See assets/ASSET_REGISTER.md for provenance.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrumpleRules = require(ReplicatedStorage.Shared.CrumpleRules)

-- A prop with no texture is painted by its part colour. `bent` is the same mesh hung
-- on the bones that CrumpleRules moves, made by assets/studio/bend_cars.luau.
export type Definition = { mesh: string, bent: string?, texture: string, size: Vector3 }

local PropKit = {}

local DEFINITIONS: { [string]: Definition } = {
	Hatchback = {
		mesh = "rbxassetid://116584887586455",
		bent = "rbxassetid://83953577747025",
		texture = "rbxassetid://80599901545860",
		size = Vector3.new(6.955, 5.5, 10.399),
	},
	Taxi = {
		mesh = "rbxassetid://124949599231809",
		bent = "rbxassetid://79284044191107",
		texture = "rbxassetid://81849872458894",
		size = Vector3.new(5.786, 5.5, 8.57),
	},
	Pickup = {
		mesh = "rbxassetid://73632426462487",
		bent = "rbxassetid://124083308006187",
		texture = "rbxassetid://120731061695790",
		size = Vector3.new(6.784, 7, 11.974),
	},
	Sedan = {
		mesh = "rbxassetid://96108089945810",
		bent = "rbxassetid://130140757662251",
		texture = "rbxassetid://91064165676643",
		size = Vector3.new(6.6, 4.8, 10.8),
	},
	Van = {
		mesh = "rbxassetid://127343086938340",
		bent = "rbxassetid://123291440472572",
		texture = "rbxassetid://70732677170209",
		size = Vector3.new(7.2, 7.9, 12.6),
	},
	RedCar = {
		mesh = "rbxassetid://104637287129407",
		bent = "rbxassetid://109720127240546",
		texture = "rbxassetid://129127412145273",
		size = Vector3.new(6, 5.6, 8.4),
	},
	TealSedan = {
		mesh = "rbxassetid://123326608481380",
		bent = "rbxassetid://96686823251828",
		texture = "rbxassetid://91034270116873",
		size = Vector3.new(6.5, 4.9, 10.8),
	},
	OrangeVan = {
		mesh = "rbxassetid://107295647567989",
		bent = "rbxassetid://100455045801814",
		texture = "rbxassetid://113406093551146",
		size = Vector3.new(7, 6.9, 10.6),
	},
	CreamCar = {
		mesh = "rbxassetid://78561160435065",
		bent = "rbxassetid://80856260065833",
		texture = "rbxassetid://110574142711663",
		size = Vector3.new(5.6, 5.3, 8),
	},
	RedTruck = {
		mesh = "rbxassetid://78320869157913",
		bent = "rbxassetid://70957183368308",
		texture = "rbxassetid://77257074691976",
		size = Vector3.new(7.4, 10.6, 12.6),
	},
	Bus = {
		mesh = "rbxassetid://72263804102852",
		bent = "rbxassetid://137743544244023",
		texture = "rbxassetid://134412478979179",
		size = Vector3.new(9, 8.275, 31.424),
	},
	Broadleaf = {
		mesh = "rbxassetid://96625328809801",
		texture = "rbxassetid://87904335980323",
		size = Vector3.new(19.4, 20, 16.97),
	},
	Maple = {
		mesh = "rbxassetid://99685268874183",
		texture = "rbxassetid://85445429920095",
		size = Vector3.new(14.1, 19, 15.2),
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
}

local templates = {} :: { [string]: MeshPart }
local bendable = {} :: { [string]: MeshPart }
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

-- Yields. The kind that can crumple; without it a wreck is only squashed flat.
function PropKit.LoadBent(name: string)
	local definition = DEFINITIONS[name]
	local mesh = definition and definition.bent
	if not mesh or bendable[name] then
		return
	end
	for attempt = 1, 3 do
		local succeeded, result = pcall(function()
			return AssetService:CreateMeshPartAsync(Content.fromUri(mesh), {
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
			-- It takes the place of a car that is already on the screen, so everything
			-- it is drawn with has to be here before it does.
			ContentProvider:PreloadAsync({ part })
			bendable[name] = part
			return
		elseif attempt == 3 then
			warn(`[PropKit] {name} cannot crumple: {result}`)
		else
			task.wait(attempt)
		end
	end
end

-- Non-yielding; nil for anything that has not loaded or has no bones. The bones do
-- not grow with the part, so they are put in for the size asked for.
function PropKit.CloneBent(name: string, size: Vector3): MeshPart?
	local template = bendable[name]
	if not template then
		return nil
	end
	local part = template:Clone()
	part.Size = size
	for _, joint in CrumpleRules.Joints(DEFINITIONS[name].size) do
		local bone = Instance.new("Bone")
		bone.Name = joint.name
		bone.CFrame = CFrame.new(size * joint.at)
		bone.Parent = part
	end
	return part
end

return table.freeze(PropKit)
