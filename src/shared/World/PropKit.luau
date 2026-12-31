--!strict

-- Original props generated for this project with Roblox's own mesh generator.
-- Every prop is a single textured mesh facing -Z, so hundreds of copies batch
-- into very few draw calls. See assets/ASSET_REGISTER.md for provenance.
local AssetService = game:GetService("AssetService")
local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local CrumpleRules = require(ReplicatedStorage.Shared.CrumpleRules)

-- A prop with no texture is painted by its part colour. `bent` is the same mesh hung
-- on the bones that CrumpleRules moves, made by assets/studio/bend_cars.luau.
export type Definition = {
	mesh: string,
	bent: string?,
	texture: string,
	size: Vector3,
	-- Drawn in its place for as long as it has no mesh of its own.
	standIn: string?,
	-- Which of ReplicatedStorage.PropSheets it wears, for only a sheet can cut a picture out.
	-- It has the same picture as `texture`. Both sides of these are seen.
	sheet: string?,
}

local PropKit = {
	Trees = { "Broadleaf", "BroadleafWide", "Maple", "Pine", "PineTall", "Palm", "Bush" },
	Woods = { "WoodLeaf", "WoodMixed", "WoodPine" },
}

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
	-- The trees, as tall as they are in a forest: assets/blender/trees. Cards with a
	-- picture of leaves on them, which is cut out along the edges of the leaves.
	Broadleaf = {
		mesh = "rbxassetid://83106374978131",
		texture = "rbxassetid://95712656426035",
		size = Vector3.new(31.393, 37.394, 29.53),
		sheet = "Leaves",
	},
	BroadleafWide = {
		mesh = "rbxassetid://130757746855150",
		texture = "rbxassetid://95712656426035",
		size = Vector3.new(35.083, 32.938, 36.751),
		sheet = "Leaves",
	},
	Maple = {
		mesh = "rbxassetid://114365862908542",
		texture = "rbxassetid://95712656426035",
		size = Vector3.new(23.082, 33.97, 26.742),
		sheet = "Leaves",
	},
	Palm = {
		mesh = "rbxassetid://77675995470182",
		texture = "rbxassetid://95712656426035",
		size = Vector3.new(26.819, 38.907, 28.035),
		sheet = "Leaves",
	},
	Pine = {
		mesh = "rbxassetid://78621533168974",
		texture = "rbxassetid://95712656426035",
		size = Vector3.new(24.05, 52.344, 25.836),
		sheet = "Leaves",
	},
	PineTall = {
		mesh = "rbxassetid://131683940876378",
		texture = "rbxassetid://95712656426035",
		size = Vector3.new(25.211, 64.74, 25.525),
		sheet = "Leaves",
	},
	Bush = {
		mesh = "rbxassetid://114343655951706",
		texture = "rbxassetid://95712656426035",
		size = Vector3.new(12.284, 12.185, 14.103),
		sheet = "Leaves",
	},
	-- Seven or so of them seen from far away, two crossed pictures each.
	WoodLeaf = {
		mesh = "rbxassetid://114300453586697",
		texture = "rbxassetid://89446439818044",
		size = Vector3.new(73.923, 44, 76.052),
		sheet = "FarTrees",
	},
	WoodMixed = {
		mesh = "rbxassetid://135570017930576",
		texture = "rbxassetid://89446439818044",
		size = Vector3.new(67.808, 58, 59.173),
		sheet = "FarTrees",
	},
	WoodPine = {
		mesh = "rbxassetid://73445805126905",
		texture = "rbxassetid://89446439818044",
		size = Vector3.new(61.74, 66, 57.849),
		sheet = "FarTrees",
	},
	-- Modelled in Blender: assets/blender/citykit/container.py.
	Container = {
		mesh = "rbxassetid://80565834495587",
		texture = "",
		size = Vector3.new(8, 8.06, 20.12),
	},
	-- The moon's, modelled in Blender: the `moonstreet` set of assets/blender/props/moon.py.
	MoonBuggy = {
		mesh = "rbxassetid://138115879840481",
		bent = "rbxassetid://81371982907579",
		texture = "",
		size = Vector3.new(6.955, 6.269, 10.399),
		standIn = "Hatchback",
	},
	MoonCab = {
		mesh = "rbxassetid://94966294643702",
		bent = "rbxassetid://102400974111009",
		texture = "",
		size = Vector3.new(5.786, 6.015, 8.57),
		standIn = "Taxi",
	},
	MoonHauler = {
		mesh = "rbxassetid://73086012658586",
		bent = "rbxassetid://135510007195714",
		texture = "",
		size = Vector3.new(6.784, 7.36, 11.974),
		standIn = "Pickup",
	},
	MoonTruck = {
		mesh = "rbxassetid://117299538517546",
		bent = "rbxassetid://97659819101478",
		texture = "",
		size = Vector3.new(7.4, 8.671, 12.6),
		standIn = "RedTruck",
	},
	MoonBus = {
		mesh = "rbxassetid://133495693854842",
		bent = "rbxassetid://119803357470583",
		texture = "",
		size = Vector3.new(9, 8.3, 31.424),
		standIn = "Bus",
	},
	MoonCargo = {
		mesh = "rbxassetid://110723138031902",
		texture = "",
		size = Vector3.new(8, 8.06, 20.12),
		standIn = "Container",
	},
}

-- What the moon's are painted. White is how they were made.
local PAINTS: { [string]: Color3 } = {
	Mango = Color3.fromRGB(255, 146, 62),
	Lagoon = Color3.fromRGB(104, 204, 214),
	Berry = Color3.fromRGB(226, 112, 146),
}
local EARTH_CARGO = table.freeze({ "Container" }) :: { string }
local MOON_CARGO = table.freeze({
	"MoonCargo",
	"MoonCargoMango",
	"MoonCargoLagoon",
	"MoonCargoBerry",
}) :: { string }
-- "MoonCabMango" is a MoonCab in that colour.
local PAINTED: { [string]: { plain: string, colour: Color3 } } = {}
for name, definition in DEFINITIONS do
	if definition.standIn then
		for paint, colour in PAINTS do
			PAINTED[name .. paint] = { plain = name, colour = colour }
		end
	end
end

-- What is stacked in the yards of a map.
function PropKit.CargoOn(mapId: string): { string }
	return if mapId == "moon" then MOON_CARGO else EARTH_CARGO
end

-- All that the streets, yards and parks of a map are drawn with. What belongs to the
-- other maps is not loaded, for the sake of an iPad's memory.
function PropKit.NamesOn(mapId: string): { string }
	local names = if mapId == "moon"
		then { "Broadleaf", "Maple", "Bush" }
		else table.clone(PropKit.Trees)
	if mapId == "island" then
		table.move(PropKit.Woods, 1, #PropKit.Woods, #names + 1, names)
	end
	for _, more in { CarryRules.CarsOn(mapId), PropKit.CargoOn(mapId) } do
		table.move(more, 1, #more, #names + 1, names)
	end
	return names
end

-- The moon's all share the sheet of their factory. A script in the game cannot make one,
-- so theirs is copied from there.
local SHEET_OWNER = "MoonFactory"

local function moonSheet(): SurfaceAppearance?
	local props = ReplicatedStorage:FindFirstChild("Props")
	local owner = props and props:FindFirstChild(SHEET_OWNER)
	return owner and owner:FindFirstChildOfClass("SurfaceAppearance")
end

local templates = {} :: { [string]: MeshPart }
local bendable = {} :: { [string]: MeshPart }
local loading = {} :: { [string]: boolean }
-- By mesh. Four paints of one car should not each wait for what is not coming.
local broken = {} :: { [string]: boolean }

-- What is really drawn for a name, which may be painted or waiting for its mesh.
function PropKit.GetDefinition(name: string): Definition?
	local painted = PAINTED[name]
	local definition = DEFINITIONS[if painted then painted.plain else name]
	if definition and definition.standIn and (definition.mesh == "" or not moonSheet()) then
		return DEFINITIONS[definition.standIn]
	end
	return definition
end

-- Those of the props named, for a loading screen to wait for.
function PropKit.TextureIds(names: { string }): { string }
	local ids = {}
	for _, name in names do
		local definition = PropKit.GetDefinition(name)
		local texture = if definition then definition.texture else ""
		if texture ~= "" and not table.find(ids, texture) then
			table.insert(ids, texture)
		end
	end
	return ids
end

local function dress(part: MeshPart, name: string, definition: Definition)
	part.Name = name
	part.TextureID = definition.texture
	part.Size = definition.size
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	if definition.sheet then
		local sheets = ReplicatedStorage:FindFirstChild("PropSheets")
		local sheet = sheets and sheets:FindFirstChild(definition.sheet)
		if sheet then
			sheet:Clone().Parent = part
		end
		part.DoubleSided = true
	end
	local source = if definition.standIn then moonSheet() else nil
	if source then
		local sheet = source:Clone()
		-- The sheet says how much paint there is where, and this what colour it is.
		sheet.AlphaMode = Enum.AlphaMode.TintMask
		sheet.Color = Color3.new(1, 1, 1)
		sheet.Parent = part
	end
end

-- Yields. Nil when the mesh cannot be had, which has been said in the log.
local function fetch(name: string, mesh: string, definition: Definition, trouble: string): MeshPart?
	if broken[mesh] then
		return nil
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
			dress(part, name, definition)
			return part
		elseif attempt == 3 then
			broken[mesh] = true
			warn(`[PropKit] {name} {trouble}: {result}`)
		else
			task.wait(attempt)
		end
	end
	return nil
end

-- The same again in another colour.
local function repaint(plain: MeshPart, name: string): MeshPart
	local part = plain:Clone()
	part.Name = name
	local sheet = part:FindFirstChildOfClass("SurfaceAppearance")
	if sheet then
		sheet.Color = PAINTED[name].colour
	end
	return part
end

-- Yields. Returns nil when the asset cannot load so callers can fall back.
function PropKit.Load(name: string): MeshPart?
	if templates[name] then
		return templates[name]
	end
	local painted = PAINTED[name]
	if painted then
		local plain = PropKit.Load(painted.plain)
		if plain and not templates[name] then
			templates[name] = repaint(plain, name)
		end
		return templates[name]
	end
	local definition = PropKit.GetDefinition(name)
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
	local part = fetch(name, definition.mesh, definition, "is unavailable")
	if part then
		templates[name] = part
	end
	loading[name] = nil
	return templates[name]
end

-- Yields until every one of them is here, or cannot be had.
function PropKit.LoadEach(names: { string })
	local waiting = #names
	for _, name in names do
		task.spawn(function()
			PropKit.Load(name)
			waiting -= 1
		end)
	end
	while waiting > 0 do
		task.wait()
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

-- How big a clone of it would be, for whoever has to find room for it first.
function PropKit.SizeOf(name: string, scale: number?): Vector3?
	local template = templates[name]
	return if template then template.Size * (scale or 1) else nil
end

-- Yields. The kind that can crumple; without it a wreck is only squashed flat.
function PropKit.LoadBent(name: string)
	if bendable[name] then
		return
	end
	local painted = PAINTED[name]
	if painted then
		PropKit.LoadBent(painted.plain)
		local plain = bendable[painted.plain]
		if plain then
			bendable[name] = repaint(plain, name)
		end
		return
	end
	local definition = PropKit.GetDefinition(name)
	local mesh = if definition then definition.bent else nil
	if not definition or not mesh or mesh == "" then
		return
	end
	local part = fetch(name, mesh, definition, "cannot crumple")
	if part then
		-- It takes the place of a car that is already on the screen, so everything
		-- it is drawn with has to be here before it does.
		ContentProvider:PreloadAsync({ part })
		bendable[name] = part
	end
end

-- Non-yielding; nil for anything that has not loaded or has no bones. The bones do
-- not grow with the part, so they are put in for the size asked for.
function PropKit.CloneBent(name: string, size: Vector3): MeshPart?
	local template = bendable[name]
	local definition = PropKit.GetDefinition(name)
	if not template or not definition then
		return nil
	end
	local part = template:Clone()
	part.Size = size
	for _, joint in CrumpleRules.Joints(definition.size) do
		local bone = Instance.new("Bone")
		bone.Name = joint.name
		bone.CFrame = CFrame.new(size * joint.at)
		bone.Parent = part
	end
	return part
end

return table.freeze(PropKit)
