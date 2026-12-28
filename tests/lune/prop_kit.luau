--!strict

-- Which model is drawn for each thing in the streets, before and after the moon's own
-- have been uploaded. Run via: lune run tests/lune/prop_kit.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3, Color3 = roblox.Vector3, roblox.Color3
local SOURCE = fs.readFile("src/shared/World/PropKit.luau")
local MAPS = { "island", "deep", "moon" }

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

local CarryRules = luau.load(fs.readFile("src/shared/CarryRules.luau"), {
	debugName = "CarryRules",
	environment = {
		math = math,
		table = table,
		string = string,
		type = type,
		Vector3 = Vector3,
	} :: { [string]: any },
})() :: any
local CrumpleRules = {
	Joints = function()
		return {}
	end,
}

-- As much of an Instance as PropKit asks of one.
local function thing(class: string): any
	local made = { class = class, children = {} } :: any
	function made.Clone(self: any): any
		local copy = thing(class)
		for key, value in self do
			if key ~= "children" and type(value) ~= "function" then
				copy[key] = value
			end
		end
		for _, child in self.children do
			copy:Adopt(child:Clone())
		end
		return copy
	end
	function made.Adopt(self: any, child: any)
		table.insert(self.children, child)
	end
	function made.FindFirstChildOfClass(self: any, wanted: string): any
		for _, child in self.children do
			if child.class == wanted then
				return child
			end
		end
		return nil
	end
	return setmetatable(made, {
		__newindex = function(self: any, key: string, value: any)
			if key == "Parent" then
				value:Adopt(self)
			else
				rawset(self, key, value)
			end
		end,
	})
end

-- `fetched` lists the meshes asked for, in order.
local function loadKit(source: string, hasSheet: boolean): (any, { string })
	local fetched = {}
	local factory = thing("MeshPart")
	if hasSheet then
		factory:Adopt(thing("SurfaceAppearance"))
	end
	local props = {
		FindFirstChild = function(_: any, name: string): any
			return if name == "MoonFactory" then factory else nil
		end,
	}
	local services: { [string]: any } = {
		AssetService = {
			CreateMeshPartAsync = function(_: any, mesh: string): any
				assert(mesh ~= "", "asked for a mesh without an id")
				table.insert(fetched, mesh)
				return thing("MeshPart")
			end,
		},
		ContentProvider = { PreloadAsync = function() end },
		ReplicatedStorage = {
			Shared = { CarryRules = CarryRules, CrumpleRules = CrumpleRules },
			FindFirstChild = function(_: any, name: string): any
				return if name == "Props" then props else nil
			end,
		},
	}
	local anything = setmetatable({}, {
		__index = function(_: any, key: string)
			return key
		end,
	})
	local kit = luau.load(source, {
		debugName = "PropKit",
		environment = {
			table = table,
			string = string,
			pcall = pcall,
			warn = warn,
			Vector3 = Vector3,
			Color3 = Color3,
			Content = {
				fromUri = function(uri: string): string
					return uri
				end,
			},
			Enum = setmetatable({}, {
				__index = function()
					return anything
				end,
			}),
			task = {
				spawn = function(body: (...any) -> (), ...: any)
					body(...)
				end,
				wait = function() end,
			},
			game = {
				GetService = function(_: any, name: string): any
					return services[name]
				end,
			},
			require = function(module: any): any
				return module
			end,
		} :: { [string]: any },
	})() :: any
	return kit, fetched
end

-- The same file with the ids of the moon's vehicles filled in, or taken out.
local function withMoonIds(filled: boolean): string
	local source = SOURCE
	for index, name in { "MoonBuggy", "MoonCab", "MoonHauler", "MoonTruck", "MoonBus", "MoonCargo" } do
		local count
		source, count = string.gsub(
			source,
			`(\n\t{name} = %\{\n\t\tmesh = )"[^"]*"`,
			`%1"{if filled then `mesh{index}` else ""}"`
		)
		assert(count == 1, `{name} is not where it was`)
	end
	return source
end

local function has(list: { string }, wanted: string): boolean
	return table.find(list, wanted) ~= nil
end

test("a map is drawn with its own things and no other map's", function()
	local kit = loadKit(SOURCE, true)
	for _, map in MAPS do
		local names = kit.NamesOn(map)
		for _, kind in CarryRules.CarsOn(map) do
			assert(has(names, kind), `{kind} is not loaded on {map}`)
		end
		assert(has(names, "Container") == (map ~= "moon"))
		assert(has(names, "Hatchback") == (map ~= "moon"))
		assert(has(names, "MoonCargoBerry") == (map == "moon"))
		for _, name in names do
			assert(kit.GetDefinition(name), `{map} asks for {name}, which there is none of`)
		end
		assert(#kit.TextureIds(names) > 0)
	end
end)

test("how big a clone will be is known before there is one", function()
	local kit = loadKit(SOURCE, true)
	assert(kit.SizeOf("Hatchback", 1) == nil, "not loaded yet, so there is no telling")
	kit.LoadEach(kit.NamesOn("island"))
	for _, scale in { 1, 0.8 } do
		for _, kind in { "Hatchback", "Bus" } do
			local part = kit.Clone(kind, scale)
			assert(part and part.Size == kit.SizeOf(kind, scale), `{kind} at {scale}`)
		end
	end
	assert(kit.SizeOf("Bus") == kit.Clone("Bus").Size)
end)

test("until it is uploaded, the moon borrows what each of them stands in for", function()
	local noIds = loadKit(withMoonIds(false), true)
	local noSheet = loadKit(withMoonIds(true), false)
	for _, kit in { noIds, noSheet } do
		kit.LoadEach(kit.NamesOn("moon"))
		for _, pair in
			{
				{ "MoonBuggyMango", "Hatchback" },
				{ "MoonCab", "Taxi" },
				{ "MoonBusBerry", "Bus" },
				{ "MoonCargoLagoon", "Container" },
			}
		do
			local lent = kit.GetDefinition(pair[2])
			assert(kit.GetDefinition(pair[1]) == lent)
			local part = kit.Clone(pair[1])
			-- It keeps its name, which is what the server is told when it is thrown.
			assert(part and part.Name == pair[1] and part.Size == lent.size)
			assert(part.TextureID == lent.texture)
		end
	end
end)

test("once it is, each is one mesh in four paints", function()
	local kit, fetched = loadKit(withMoonIds(true), true)
	kit.LoadEach(kit.NamesOn("moon"))
	local meshes = 0
	for _, mesh in fetched do
		if string.sub(mesh, 1, 4) == "mesh" then
			meshes += 1
		end
	end
	assert(meshes == 6, `{meshes} meshes were asked for`)
	local seen = {}
	for _, paint in CarryRules.MoonPaints do
		for _, thingName in { "MoonCab", "MoonCargo" } do
			local part = kit.Clone(thingName .. paint)
			local sheet = part and part:FindFirstChildOfClass("SurfaceAppearance")
			assert(sheet and sheet.AlphaMode == "TintMask", `{thingName}{paint} has no paint`)
			local colour = `{thingName} {sheet.Color}`
			assert(not seen[colour], `{thingName}{paint} looks like another`)
			seen[colour] = true
		end
	end
end)

test("the moon's are as long and as wide as what they stand in for", function()
	local real = loadKit(withMoonIds(true), true)
	for _, name in { "MoonBuggy", "MoonCab", "MoonHauler", "MoonTruck", "MoonBus", "MoonCargo" } do
		local own = real.GetDefinition(name)
		local earth = real.GetDefinition(own.standIn)
		assert(
			math.abs(own.size.X - earth.size.X) < 0.01
				and math.abs(own.size.Z - earth.size.Z) < 0.01,
			name
		)
	end
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
