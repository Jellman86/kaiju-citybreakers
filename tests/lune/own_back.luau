--!strict

-- Run via: lune run tests/lune/own_back.luau
-- What has grown on a kaiju's back fades only while its player aims through it.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local folder = "src/client/Effects/"
local GrowthSolid = luau.load(fs.readFile(folder .. "GrowthSolid.luau"))()
local OwnBack = luau.load(fs.readFile(folder .. "OwnBack.luau"), {
	debugName = "OwnBack",
	environment = {
		Vector3 = Vector3,
		game = {
			GetService = function()
				return { Shared = {} }
			end,
		},
		script = { Parent = { GrowthSolid = "GrowthSolid", Parent = {} } },
		require = function(module: any)
			return if module == "GrowthSolid" then GrowthSolid else {}
		end,
	} :: any,
})()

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

local FROM, LINE = Vector3.new(0, 0, 200), Vector3.new(0, 0, -420)
local function piece(name: string, size: any, at: any): any
	return { Name = "Growth_" .. name, Size = size, CFrame = CFrame.new(at) }
end

test("the gap between a pair of antlers is not in the way, and an antler is", function()
	local size = Vector3.new(145, 67, 30)
	local across = {}
	for x = -70, 70, 4 do
		-- Moving the piece one way is aiming the other way.
		local hit = OwnBack.IsInWay(piece("BrontideFormA", size, Vector3.new(-x, 0, 0)), FROM, LINE)
		table.insert(across, if hit then "#" else ".")
	end
	local row = table.concat(across)
	assert(string.find(row, "#%.%.%.%.%.%.+#"), row)
	assert(not OwnBack.IsInWay(piece("BrontideFormA", size, Vector3.zero), FROM, LINE), row)
end)

test("nothing beside the box is in the way, and a small piece is as good as its box", function()
	local size = Vector3.new(20, 20, 20)
	assert(OwnBack.IsInWay(piece("GrowthCore", size, Vector3.new(9, 0, 0)), FROM, LINE))
	assert(not OwnBack.IsInWay(piece("GrowthCore", size, Vector3.new(40, 0, 0)), FROM, LINE))
	assert(not OwnBack.IsInWay(piece("GrowthCore", size, Vector3.new(0, 0, 400)), FROM, LINE))
end)

test("there is an outline for every shape a kaiju grows into", function()
	for _, kaiju in { "Brontide", "Tecton", "Maelgrim", "Perigon" } do
		for _, letter in { "A", "B", "C" } do
			for _, glow in { "", "_Glow" } do
				local solid = GrowthSolid[`{kaiju}Form{letter}{glow}`]
				assert(solid, `{kaiju}Form{letter}{glow}`)
				assert(#solid.cells == math.ceil(solid.x * solid.y * solid.z / 4))
			end
		end
	end
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
