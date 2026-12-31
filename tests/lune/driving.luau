--!strict

-- Which way a vehicle goes when a stick points somewhere. The first players kept flying the
-- helicopters backwards.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/driving.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector2, Vector3 = roblox.Vector2, roblox.Vector3
-- What is in the player's hands, and where the camera looks.
local hands = "Gamepad"
local view: any = { CFrame = { LookVector = Vector3.new(0, 0, -1) } }
local Driving = luau.load(fs.readFile("src/client/Driving.luau"), {
	debugName = "Driving",
	environment = setmetatable({
		Vector3 = Vector3,
		Vector2 = Vector2,
		Enum = {
			PreferredInput = {
				Gamepad = "Gamepad",
				Touch = "Touch",
				KeyboardAndMouse = "KeyboardAndMouse",
			},
		},
		game = {
			GetService = function()
				return { CurrentCamera = view }
			end,
		},
		script = { Parent = {} },
		require = function()
			return {
				Get = function()
					return hands
				end,
			}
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

-- The same with a stick and a camera: what it is turned to, how often it went backwards, and
-- how often the view was free to swing round behind it while it was still coming round.
local function drive(
	from: number,
	look: number,
	stick: any,
	wheels: boolean
): (number, number, number)
	view.CFrame.LookVector = at(look)
	local yaw, reversing, backwards, loose = from, false, 0, 0
	local wanted = look + math.deg(math.atan2(stick.X, stick.Y))
	for _ = 1, 60 * 4 do
		local throttle, steer, now =
			Driving.Steer(stick, at(yaw), reversing, wheels, if wheels then 0.5 else nil)
		reversing = now
		backwards += if throttle < 0 then 1 else 0
		local off = math.abs((yaw - wanted + 180) % 360 - 180)
		loose += if off > 100 and not Driving.ComesTowards() then 1 else 0
		yaw += steer * (if throttle < 0 then -1 else 1) * 112 / 60
	end
	return (yaw - wanted + 180) % 360 - 180, backwards, loose
end

test("pushed forwards it turns round and goes where the player looks, never backwards", function()
	for _, device in { "Gamepad", "Touch" } do
		hands = device
		for from = 0, 345, 15 do
			for _, stick in { Vector2.new(0, 1), Vector2.new(0.4, 0.9), Vector2.new(-1, 0) } do
				for _, wheels in { true, false } do
					local off, backwards, loose = drive(from, 0, stick, wheels)
					local case = `{device} from {from}, stick {stick}`
					assert(backwards == 0, `{case}: it went backwards`)
					assert(math.abs(off) < 3, `{case}: {off} off`)
					assert(loose == 0, `{case}: the view turned away while it came round`)
				end
			end
		end
	end
	hands = "Gamepad"
end)

test("pulled back it still backs up, and looking behind it drives on", function()
	local _, backwards = drive(0, 0, Vector2.new(0, -1), true)
	assert(backwards == 60 * 4, `it backed up for {backwards} frames`)
	local off, turned = drive(180, 0, Vector2.new(0, -1), true)
	assert(turned == 0 and math.abs(off) < 3, `{off} off, {turned} frames backwards`)
end)

test("on the keys forwards is the way the bonnet points, as in any car", function()
	hands = "KeyboardAndMouse"
	view.CFrame.LookVector = at(180)
	local throttle, steer, reversing = Driving.Steer(Vector2.new(0, 1), at(0), false, true, 0.5)
	hands = "Gamepad"
	assert(throttle == 1 and steer == 0 and not reversing)
end)

test("nothing asked for, nothing done", function()
	local throttle, steer, reversing = Driving.Towards(Vector3.zero, at(0), true, true, 0.5)
	assert(throttle == 0 and steer == 0 and not reversing)
end)

print(`\nSummary: {passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
