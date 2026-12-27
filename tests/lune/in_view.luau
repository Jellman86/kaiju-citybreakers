--!strict

-- Run via: lune run tests/lune/in_view.luau
-- What counts as out of the picture. Wrongly out would be seen to stutter, so every point
-- that is on the screen has to be in; what is well behind the camera has to be out.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local InView = luau.load(fs.readFile("src/client/InView.luau"), {
	debugName = "InView",
	environment = { Vector3 = Vector3 } :: any,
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

local FORWARD = Vector3.new(0, 0, -1)
-- An iPad, a television, and a phone, with the widest and the narrowest the game uses.
local SCREENS = { { 70, 4 / 3 }, { 70, 16 / 9 }, { 80, 19.5 / 9 }, { 30, 16 / 9 } }

test("Everything on the screen is in view, right into its corners", function()
	for _, screen in SCREENS do
		local fov, aspect = screen[1], screen[2]
		local view = InView.New(Vector3.new(5, 6, 7), FORWARD, fov, aspect)
		local tall = math.tan(math.rad(fov) / 2)
		for x = -1, 1, 0.25 do
			for y = -1, 1, 0.25 do
				for _, depth in { 1, 80, 1400 } do
					local offset = Vector3.new(x * tall * aspect, y * tall, -1) * depth
					assert(InView.Sees(view, offset, 0), `{fov} {x},{y} at {depth}`)
				end
			end
		end
	end
end)

test("What is behind the camera is not, unless it reaches round it", function()
	local view = InView.New(Vector3.zero, FORWARD, 70, 16 / 9)
	assert(not InView.Sees(view, Vector3.new(0, 0, 200), 45), "straight behind")
	assert(not InView.Sees(view, Vector3.new(200, 0, 60), 45), "over the shoulder")
	assert(InView.Sees(view, Vector3.new(0, 0, 30), 45), "round the camera")
end)

test("Something wide shows before its middle does", function()
	local view = InView.New(Vector3.zero, FORWARD, 70, 16 / 9)
	local beside = Vector3.new(200, 0, -80)
	assert(not InView.Sees(view, beside, 0), "its middle")
	assert(InView.Sees(view, beside, 60), "its near side")
end)

print(`in_view: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
