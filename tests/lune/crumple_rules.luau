--!strict

-- Run via: lune run tests/lune/crumple_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local CrumpleRules = luau.load(fs.readFile("src/shared/CrumpleRules.luau"), {
	debugName = "CrumpleRules",
	environment = {
		math = math,
		table = table,
		string = string,
		type = type,
		tostring = tostring,
		Vector3 = Vector3,
		CFrame = roblox.CFrame,
	} :: { [string]: any },
})() :: any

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

-- Straight down the middle of its range, so only the shape of the rule is measured.
local steady = {
	NextNumber = function(_: any, low: number, high: number): number
		return (low + high) / 2
	end,
}
local CAR = Vector3.new(6, 5, 10)
local BUS = Vector3.new(9, 8.3, 31.4)
local NONE = Vector3.new(0, 0, 0)

test("every bone has a name of its own and sits on the car", function()
	for _, size in { CAR, BUS } do
		local names = {}
		for _, joint in CrumpleRules.Joints(size) do
			assert(not names[joint.name], joint.name)
			names[joint.name] = true
			for _, along in { joint.at.X, joint.at.Y, joint.at.Z } do
				assert(math.abs(along) <= 0.5, joint.name)
			end
		end
	end
	assert(#CrumpleRules.Joints(BUS) > #CrumpleRules.Joints(CAR), "a bus needs more")
end)

test("the side that was hit gives way and the far side does not", function()
	local nose = Vector3.new(0, 0, -1)
	local front = CrumpleRules.Bend(CAR, Vector3.new(0, 0, -0.5), NONE, nose, 1, steady)
	local back = CrumpleRules.Bend(CAR, Vector3.new(0, 0, 0.5), NONE, nose, 1, steady)
	assert(front.Position.Z > 3, `the nose only went in {front.Position.Z}`)
	assert(back.Position.Magnitude < 0.01, "the boot moved")
end)

test("no blow turns a car inside out, however often it is hit", function()
	local nose = Vector3.new(0, 0, -1)
	for _, size in { CAR, BUS } do
		local front, back = Vector3.new(0, 0, -0.5), Vector3.new(0, 0, 0.5)
		local moved, stayed = NONE, NONE
		for _ = 1, 4 do
			moved += CrumpleRules.Bend(size, front, moved, nose, 1, steady).Position
			stayed += CrumpleRules.Bend(size, back, stayed, nose, 1, steady).Position
			local length = (size.Z / 2 + stayed.Z) - (-size.Z / 2 + moved.Z)
			assert(length > 0, `{length} long`)
		end
	end
end)

test("a lighter knock does less", function()
	local roof = Vector3.new(0, 1, 0)
	local top = Vector3.new(0, 0.5, 0)
	local soft = CrumpleRules.Bend(CAR, top, NONE, roof, 0.3, steady).Position.Magnitude
	local hard = CrumpleRules.Bend(CAR, top, NONE, roof, 1, steady).Position.Magnitude
	assert(soft > 0 and soft < hard * 0.5, `{soft} against {hard}`)
end)

test("it comes to rest on its wheels, its roof or a door, never on its nose", function()
	local down = CrumpleRules.Underside
	assert(down(Vector3.new(0, -1, 0)) == Vector3.new(0, -1, 0), "wheels")
	assert(down(Vector3.new(0.1, 0.9, 0.3)) == Vector3.new(0, 1, 0), "roof")
	assert(down(Vector3.new(-0.9, 0.2, 0.3)) == Vector3.new(-1, 0, 0), "door")
	assert(down(Vector3.new(0.05, -0.1, 0.99)).Z == 0, "nose")
end)

print(`crumple_rules: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
