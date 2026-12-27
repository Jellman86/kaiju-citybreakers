--!strict

-- Which way a vehicle goes when a stick points somewhere. The first players kept flying the
-- helicopters backwards.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/driving.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local Driving = luau.load(fs.readFile("src/client/Driving.luau"), {
	debugName = "Driving",
	environment = setmetatable({
		Vector3 = Vector3,
		Vector2 = roblox.Vector2,
		Enum = roblox.Enum,
		game = {
			GetService = function()
				return {}
			end,
		},
		script = { Parent = {} },
		require = function()
			return {}
		end,
	}, { __index = _G }) :: any,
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

local function at(degrees: number): any
	local angle = math.rad(degrees)
	return Vector3.new(math.sin(angle), 0, -math.cos(angle))
end

-- Turns it for a while at the rate a helicopter does, and says where the nose ends up.
local function fly(from: number, wanted: number, canReverse: boolean): (number, number)
	local yaw, reversing, backwards = from, false, 0
	for _ = 1, 60 * 4 do
		local throttle, steer, now =
			Driving.Towards(at(wanted), at(yaw), reversing, canReverse, nil)
		reversing = now
		if throttle < 0 then
			backwards += 1
		end
		yaw += steer * 112 / 60
	end
	return (yaw - wanted + 180) % 360 - 180, backwards
end

test("a flier always comes round to go where it is sent, nose first", function()
	for from = 0, 345, 15 do
		for _, wanted in { 0, 90, 179, 181, 270 } do
			local off, backwards = fly(from, wanted, false)
			assert(math.abs(off) < 3, `from {from} to {wanted}: {off} off`)
			assert(backwards == 0, `from {from} to {wanted}: it flew backwards`)
		end
	end
end)

test("something on wheels backs up when it is sent straight back", function()
	local throttle, _, reversing = Driving.Towards(at(180), at(0), false, true, 0.5)
	assert(throttle < 0 and reversing)
	local ahead = Driving.Towards(at(60), at(0), false, true, 0.5)
	assert(ahead > 0)
end)

test("nothing asked for, nothing done", function()
	local throttle, steer, reversing = Driving.Towards(Vector3.zero, at(0), true, true, 0.5)
	assert(throttle == 0 and steer == 0 and not reversing)
end)

print(`\nSummary: {passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
