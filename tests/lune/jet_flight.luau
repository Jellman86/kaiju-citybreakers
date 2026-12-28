--!strict

-- How a jet flies in a player's hands (JetFlight): what banking and pulling do, what it costs,
-- and that somebody who has never flown one stays in the air.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/jet_flight.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local JetFlight = luau.load(fs.readFile("src/shared/JetFlight.luau"), {
	debugName = "JetFlight",
	environment = setmetatable({ Vector3 = Vector3, CFrame = CFrame }, { __index = _G }) :: any,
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

local FLAT = {
	floor = function()
		return 0
	end,
	ceiling = 900,
	keep = function(position: any)
		return position
	end,
}
local STEP = 1 / 60
local HANDS_OFF = { pitch = 0, roll = 0, yaw = 0, throttle = 0 }

local function begin(height: number?, speed: number?): any
	return JetFlight.Begin(CFrame.new(0, height or 400, 0), speed or JetFlight.Cruise)
end

local function fly(state: any, input: any, seconds: number, world: any?): any
	for _ = 1, math.round(seconds / STEP) do
		JetFlight.Step(state, input, world or FLAT, STEP)
	end
	return state
end

local function heading(state: any): number
	local look = state.frame.LookVector
	return math.deg(math.atan2(-look.X, -look.Z))
end

local function turnedBy(from: number, to: number): number
	return math.abs((to - from + 180) % 360 - 180)
end

test("left alone it flies on, level and at one pace", function()
	local state = fly(begin(), HANDS_OFF, 5)
	assert(math.abs(state.speed - JetFlight.Cruise) < 2, `at {state.speed}`)
	assert(math.abs(state.frame.Position.Y - 400) < 6, `at {state.frame.Position.Y}`)
	assert(state.frame.Position.Z < -JetFlight.Cruise * 4.8, "it went nowhere")
end)

test("banked and pulled it turns hard; only banked it hardly turns", function()
	local pulled = begin()
	fly(pulled, { pitch = 0, roll = 1, yaw = 0, throttle = 0 }, 0.5)
	local banked = begin()
	fly(banked, { pitch = 0, roll = 1, yaw = 0, throttle = 0 }, 0.5)
	assert(pulled.frame.UpVector.Y < 0.75, "it did not bank")
	local a, b = heading(pulled), heading(banked)
	fly(pulled, { pitch = 1, roll = 0.2, yaw = 0, throttle = 0 }, 1)
	fly(banked, { pitch = 0, roll = 0.2, yaw = 0, throttle = 0 }, 1)
	local hard, soft = turnedBy(a, heading(pulled)), turnedBy(b, heading(banked))
	assert(hard > 35, `pulled it turned {hard}`)
	assert(soft < hard * 0.55, `and only banked {soft}`)
	assert(soft > 4, `a bank by itself still brings it round: {soft}`)
end)

test("right is right and up is up", function()
	local right = fly(begin(), { pitch = 0, roll = 1, yaw = 0, throttle = 0 }, 0.4)
	assert(right.frame.RightVector.Y < -0.3, "the right wing goes down")
	fly(right, { pitch = 0.6, roll = 0, yaw = 0, throttle = 0 }, 1)
	assert(right.frame.LookVector.X > 0.2, `and it goes right: {right.frame.LookVector.X}`)
	local up = fly(begin(), { pitch = 1, roll = 0, yaw = 0, throttle = 0 }, 0.7)
	assert(up.frame.LookVector.Y > 0.4, "the nose comes up")
	local rudder = fly(begin(), { pitch = 0, roll = 0, yaw = 1, throttle = 0 }, 1)
	assert(rudder.frame.LookVector.X > 0.1, "and the rudder goes right")
end)

test("it turns tightest in the middle of its speeds", function()
	local function rate(throttle: number): number
		local state = begin(500)
		fly(state, { pitch = 0, roll = 0, yaw = 0, throttle = throttle }, 4)
		return JetFlight.PullAt(state.speed)
	end
	local slow, middle, fast = rate(-1), rate(0), rate(1)
	assert(middle > slow and middle > fast, `{slow} {middle} {fast}`)
end)

test("pulling costs speed, and a dive brings it back", function()
	local state = fly(begin(700), { pitch = 1, roll = 0, yaw = 0, throttle = 0 }, 0.6)
	local bled = begin(700)
	for _ = 1, 4 do
		fly(bled, { pitch = 0, roll = 1, yaw = 0, throttle = 0 }, 0.35)
		fly(bled, { pitch = 1, roll = 0, yaw = 0, throttle = 0 }, 0.9)
	end
	assert(bled.speed < JetFlight.Cruise - 8, `still at {bled.speed}`)
	assert(state.speed < JetFlight.Cruise, "going up is work")
	local dive = begin(800)
	fly(dive, { pitch = -1, roll = 0, yaw = 0, throttle = 0 }, 1.2)
	assert(dive.speed > JetFlight.Cruise + 5, `only {dive.speed}`)
end)

test("the throttle is worth having, and boost runs out and comes back", function()
	local fast = begin()
	fly(fast, { pitch = 0, roll = 0, yaw = 0, throttle = 1 }, 2.5)
	assert(fast.speed > JetFlight.Cruise * 1.3, `boosted to {fast.speed}`)
	fly(fast, { pitch = 0, roll = 0, yaw = 0, throttle = 1 }, 8)
	assert(fast.boost < 0.12, `boost left {fast.boost}`)
	assert(fast.speed < JetFlight.Top * 0.97, "nobody flies flat out for ever")
	fly(fast, HANDS_OFF, 8)
	assert(fast.boost > 0.7, `boost back to {fast.boost}`)
	local slow = begin()
	fly(slow, { pitch = 0, roll = 0, yaw = 0, throttle = -1 }, 3)
	assert(slow.speed < JetFlight.Cruise * 0.75, `braked to {slow.speed}`)
	assert(not slow.stalled, "holding the brake alone does not drop it out of the sky")
end)

test("too slow and pulling it stalls, drops its nose and is flown out of it", function()
	local state = begin(800)
	local didStall = false
	for _ = 1, math.round(5 / STEP) do
		JetFlight.Step(state, { pitch = 1, roll = 0, yaw = 0, throttle = -1 }, FLAT, STEP)
		didStall = didStall or state.stalled
		if state.stalled then
			break
		end
	end
	assert(didStall, `it hung there at {state.speed}`)
	fly(state, { pitch = 0, roll = 0, yaw = 0, throttle = 1 }, 1)
	assert(state.frame.LookVector.Y < 0.2, "its nose falls")
	fly(state, { pitch = 0, roll = 0, yaw = 0, throttle = 1 }, 3)
	assert(not state.stalled, "and it flies again")
	assert(state.frame.Position.Y > 150, `from 800 it was down to {state.frame.Position.Y}`)
end)

test("let go of, it comes level by itself, but not while it is flown", function()
	local state = begin()
	fly(state, { pitch = 0, roll = 1, yaw = 0, throttle = 0 }, 0.35)
	local leaned = state.frame.UpVector.Y
	fly(state, HANDS_OFF, 3)
	assert(leaned < 0.85, `it leaned {leaned}`)
	assert(state.frame.UpVector.Y > 0.97, `it came back to {state.frame.UpVector.Y}`)
	local held = begin()
	fly(held, { pitch = 0, roll = 1, yaw = 0, throttle = 0 }, 0.45)
	local before = held.frame.UpVector.Y
	fly(held, { pitch = 1, roll = 0, yaw = 0, throttle = 0 }, 0.4)
	assert(held.frame.UpVector.Y < before + 0.15, "a turn is not taken out of anybody's hands")
end)

test("loops and rolls work, all the way round", function()
	local loop = begin(500)
	local wasOver = false
	for _ = 1, math.round(9 / STEP) do
		JetFlight.Step(loop, { pitch = 1, roll = 0, yaw = 0, throttle = 1 }, FLAT, STEP)
		wasOver = wasOver or loop.frame.UpVector.Y < -0.7
	end
	assert(wasOver, "it never got over the top")
	local roll = begin(500)
	local wentRound = false
	for _ = 1, math.round(2.6 / STEP) do
		JetFlight.Step(roll, { pitch = 0, roll = 1, yaw = 0, throttle = 0 }, FLAT, STEP)
		wentRound = wentRound or roll.frame.UpVector.Y < -0.9
	end
	assert(wentRound, "it never went over")
end)

test("somebody who flies at the ground without pushing is helped up", function()
	local state = begin(260)
	state.frame = CFrame.lookAt(Vector3.new(0, 260, 0), Vector3.new(0, 60, -300))
	local lowest = math.huge
	for _ = 1, math.round(5 / STEP) do
		JetFlight.Step(state, HANDS_OFF, FLAT, STEP)
		lowest = math.min(lowest, state.frame.Position.Y)
	end
	assert(lowest > 12, `down to {lowest}`)
end)

test("and somebody who pushes is let hit it", function()
	local state = begin(160)
	local lowest = math.huge
	for _ = 1, math.round(4 / STEP) do
		JetFlight.Step(state, { pitch = -1, roll = 0, yaw = 0, throttle = 0 }, FLAT, STEP)
		lowest = math.min(lowest, state.frame.Position.Y)
		if lowest < 0 then
			break
		end
	end
	assert(lowest < 0, `only down to {lowest}`)
end)

test("it cannot leave the sky or the map", function()
	local state = begin(850)
	local highest = 0
	for _ = 1, math.round(12 / STEP) do
		JetFlight.Step(state, { pitch = 0.4, roll = 0, yaw = 0, throttle = 1 }, FLAT, STEP)
		highest = math.max(highest, state.frame.Position.Y)
	end
	assert(highest < 960, `up to {highest}`)
	local edge = {
		floor = FLAT.floor,
		ceiling = 900,
		keep = function(position: any)
			return Vector3.new(position.X, position.Y, math.max(position.Z, -1000))
		end,
	}
	local out = begin(400)
	local furthest = 0
	for _ = 1, math.round(20 / STEP) do
		JetFlight.Step(out, HANDS_OFF, edge, STEP)
		furthest = math.min(furthest, out.frame.Position.Z)
	end
	assert(furthest > -1500, `out to {furthest}`)
	assert(out.frame.Position.Z > -1100, `and is still out there at {out.frame.Position.Z}`)
end)

test("the steepest climb with the boost on stays under the top of the sky", function()
	local world = { floor = FLAT.floor, ceiling = 430, keep = FLAT.keep }
	for nose = 35, 90, 5 do
		local state = JetFlight.Begin(
			CFrame.new(0, 300, 0) * CFrame.Angles(math.rad(nose), 0, 0),
			JetFlight.Top
		)
		local highest = 0
		for _ = 1, math.round(6 / STEP) do
			JetFlight.Step(state, { pitch = 0.3, roll = 0, yaw = 0, throttle = 1 }, world, STEP)
			highest = math.max(highest, state.frame.Position.Y)
		end
		assert(highest <= 430 + JetFlight.OverCeiling + 0.01, `{nose} degrees: up to {highest}`)
		-- And it comes away from there by itself.
		fly(state, HANDS_OFF, 4, world)
		assert(state.frame.Position.Y < 430 + JetFlight.OverCeiling - 5, `{nose}: stuck up there`)
	end
end)

test("a slow device flies the same line as a quick one", function()
	local function route(step: number): any
		local state = begin(500)
		local parts = {
			{ input = { pitch = 0, roll = 1, yaw = 0, throttle = 1 }, seconds = 0.4 },
			{ input = { pitch = 1, roll = 0, yaw = 0, throttle = 1 }, seconds = 1.6 },
			{ input = { pitch = 0, roll = -1, yaw = 0, throttle = 0 }, seconds = 0.4 },
			{ input = HANDS_OFF, seconds = 1.2 },
		}
		for _, part in parts do
			for _ = 1, math.round(part.seconds / step) do
				JetFlight.Step(state, part.input, FLAT, step)
			end
		end
		return state.frame.Position
	end
	local apart = (route(1 / 20) - route(1 / 120)).Magnitude
	assert(apart < 45, `{apart} studs apart`)
end)

test("nonsense from outside is no input", function()
	local state = begin()
	JetFlight.Step(state, { pitch = 0 / 0, roll = 9, yaw = -math.huge, throttle = 5 }, FLAT, STEP)
	local at = state.frame.Position
	assert(at.X == at.X and at.Y == at.Y and at.Z == at.Z, "it is nowhere")
	assert(state.speed == state.speed and state.speed <= JetFlight.Top, "and at no speed")
end)

print(`jet_flight: {passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
