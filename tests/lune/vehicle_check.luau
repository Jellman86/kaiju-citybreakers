--!strict

-- Standalone Lune tests for how far the server believes a driver (VehicleDrive.Check).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/vehicle_check.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
-- Open sky: nothing for a ray to hit and no edge to the map.
local MODULES: { [any]: any } = {
	config = { StarterKaiju = {}, Combat = {}, Units = {} },
	plan = {
		KeepInside = function(position: any)
			return position
		end,
	},
}
local shared = { Config = "config", World = { WorldPlan = "plan" } }
local services: { [string]: any } = {
	ReplicatedStorage = { Shared = shared },
	Workspace = {
		Raycast = function()
			return nil
		end,
	},
}
local VehicleDrive = luau.load(fs.readFile("src/shared/VehicleDrive.luau"), {
	debugName = "VehicleDrive",
	environment = {
		math = math,
		table = table,
		Vector3 = Vector3,
		CFrame = roblox.CFrame,
		game = {
			GetService = function(_: any, name: string)
				return services[name]
			end,
		},
		require = function(name: any)
			return MODULES[name]
		end,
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

local SPEC = { kind = "Copter", speed = 96 }

-- How fast somebody gets on who asks for `stride` studs with every message.
local function speedOf(stride: any, every: number): (number, number)
	local allowance = VehicleDrive.NewAllowance(0)
	local at = Vector3.new(0, 80, 0)
	local refused, now = 0, 0
	while now < 20 do
		now += every
		local accepted = VehicleDrive.Check(SPEC, allowance, at, at + stride, now, nil)
		if accepted then
			at = accepted
		else
			refused += 1
		end
	end
	return (at - Vector3.new(0, 80, 0)).Magnitude / now, refused
end

test("an honest driver is never refused", function()
	local speed, refused = speedOf(Vector3.new(96 * 0.05, 0, 0), 0.05)
	assert(refused == 0, `{refused} refused`)
	assert(math.abs(speed - 96) < 1, `{speed} studs a second`)
end)

test("nor is one whose messages come in bunches", function()
	local allowance = VehicleDrive.NewAllowance(0)
	local at = Vector3.new(0, 80, 0)
	for second = 1, 10 do
		for _ = 1, 10 do
			local to = at + Vector3.new(9.6, 0, 0)
			at = VehicleDrive.Check(SPEC, allowance, at, to, second, nil)
			assert(at, `refused in second {second}`)
		end
	end
end)

test("many small steps are no faster than the vehicle", function()
	for stride = 2, 10 do
		local speed = speedOf(Vector3.new(stride, 0, 0), 0.025)
		assert(speed <= 96 * 1.4, `{stride} studs a message made {speed} a second`)
	end
end)

test("nor is climbing in many small steps", function()
	local speed = speedOf(Vector3.new(0, 7, 0), 0.025)
	assert(speed <= 96 * 1.35 + 65, `climbed {speed} studs a second`)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
