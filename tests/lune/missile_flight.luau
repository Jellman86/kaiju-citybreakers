--!strict

-- Standalone Lune test: flies missiles in time steps and checks they behave like
-- missiles: they leave slowly, turn after a moving target, arrive, and never circle.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/missile_flight.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

local MissileFlight = luau.load(fs.readFile("src/shared/MissileFlight.luau"), {
	debugName = "MissileFlight",
	environment = { math = math, table = table, Vector3 = Vector3 } :: { [string]: any },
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

type Flight = { hit: boolean, age: number, nearest: number, sharpest: number }

-- `STEP` is what a phone at 30 frames a second would do.
local STEP = 1 / 30

local function fly(start: any, targetAt: (number) -> any, lane: number, aim: any?): Flight
	local position = start
	local first = aim or (targetAt(0) - start)
	local velocity = MissileFlight.LaunchDirection(first, lane, 0.35) * MissileFlight.LaunchSpeed
	local age, nearest, sharpest = 0, math.huge, 0
	while age < MissileFlight.LifeSeconds do
		local goal = targetAt(age)
		local before = velocity.Unit
		velocity = MissileFlight.Steer(position, velocity, age, goal, STEP)
		sharpest =
			math.max(sharpest, math.deg(math.acos(math.clamp(before:Dot(velocity.Unit), -1, 1))))
		local after = position + velocity * STEP
		local miss = MissileFlight.Closest(position, after, goal)
		nearest = math.min(nearest, miss)
		position = after
		age += STEP
		if miss <= MissileFlight.FuseRadius then
			return { hit = true, age = age, nearest = nearest, sharpest = sharpest }
		end
	end
	return { hit = false, age = age, nearest = nearest, sharpest = sharpest }
end

local function still(at: any): (number) -> any
	return function()
		return at
	end
end

test("a whole salvo reaches a target that stands still", function()
	for _, distance in { 60, 120, 260, 420 } do
		for _, lane in { -1, -0.5, 0, 0.5, 1 } do
			local flight = fly(Vector3.new(0, 10, 0), still(Vector3.new(0, 30, -distance)), lane)
			assert(flight.hit, `{distance} studs, lane {lane}: missed by {flight.nearest}`)
		end
	end
end)

test("it chases something running across it", function()
	for _, speed in { 16, 30, 55 } do
		local flight = fly(Vector3.new(0, 10, 0), function(age)
			return Vector3.new(-80 + speed * age, 20, -220)
		end, 0.5)
		assert(flight.hit, `speed {speed}: missed by {flight.nearest}`)
	end
end)

test("it chases a gunship that climbs and turns", function()
	local flight = fly(Vector3.new(0, 10, 0), function(age)
		return Vector3.new(math.sin(age * 0.8) * 70, 60 + age * 12, -200)
	end, -1)
	assert(flight.hit, `missed by {flight.nearest}`)
end)

test("sent off the wrong way, it comes round instead of circling", function()
	local flight = fly(Vector3.zero, still(Vector3.new(0, 20, -160)), 0, Vector3.new(0, 0, 1))
	assert(flight.hit, `missed by {flight.nearest}`)
end)

test("it never snaps round faster than its fins allow", function()
	local flight = fly(Vector3.zero, still(Vector3.new(0, 20, -160)), 1, Vector3.new(1, 0, 1))
	local most = MissileFlight.TurnDegreesPerSecond * STEP
	assert(flight.sharpest <= most + 0.1, `turned {flight.sharpest} degrees in a frame`)
end)

test("it leaves slowly and speeds up, and stops at its top speed", function()
	local velocity = Vector3.new(0, 0, -MissileFlight.LaunchSpeed)
	local last = velocity.Magnitude
	for index = 1, 60 do
		velocity = MissileFlight.Steer(Vector3.zero, velocity, index * STEP, nil, STEP)
		assert(velocity.Magnitude >= last - 0.01, "it slowed down in a straight line")
		last = velocity.Magnitude
	end
	assert(math.abs(last - MissileFlight.TopSpeed) < 0.5, `ended at {last}`)
end)

test("a fast step cannot jump over its target", function()
	local miss, along =
		MissileFlight.Closest(Vector3.zero, Vector3.new(0, 0, -20), Vector3.new(0, 0, -9))
	assert(miss < 0.01 and math.abs(along - 0.45) < 0.01, `{miss}, {along}`)
end)

-- The top-tier launcher: up, over the roofs, and down on the target's head.
local function flyUpward(targetAt: (number) -> any, turn: number): (boolean, number, number, number)
	local vertical = MissileFlight.Vertical
	local start = Vector3.new(0, 10, 0)
	local position = start
	local velocity = MissileFlight.UpwardDirection(turn) * vertical.PopSpeed
	local age, over, highest = 0, false, 0
	while age < vertical.LifeSeconds do
		local goal = targetAt(age) + MissileFlight.Scatter(turn)
		over = over or position.Y >= start.Y + vertical.Climb
		local towards = if over
			then MissileFlight.Overhead(position, goal, vertical.Cross)
			else position + velocity
		velocity = if age < vertical.PopSeconds
			then MissileFlight.Coast(velocity, STEP)
			else MissileFlight.Steer(
				position,
				velocity,
				age,
				towards,
				STEP,
				vertical.TurnDegreesPerSecond,
				vertical.Acceleration
			)
		local after = position + velocity * STEP
		highest = math.max(highest, after.Y)
		age += STEP
		local miss = MissileFlight.Closest(position, after, goal)
		position = after
		if miss < 8 then
			return true, age, highest, math.deg(math.asin(-velocity.Unit.Y))
		end
	end
	return false, age, highest, 0
end

test("pushed out cold, it clears the gun and all but stops before its motor lights", function()
	local vertical = MissileFlight.Vertical
	local velocity = MissileFlight.UpwardDirection(0.5) * vertical.PopSpeed
	local height, age = 0, 0
	while age < vertical.PopSeconds do
		velocity = MissileFlight.Coast(velocity, STEP)
		height += velocity.Y * STEP
		age += STEP
	end
	assert(height > 16 and height < 34, `it was {height} studs up`)
	assert(velocity.Y > 0 and velocity.Y < 16, `it was still doing {velocity.Y}`)
end)

test("fired straight up, it comes down on its target from above", function()
	for _, distance in { 30, 60, 120, 260, 420, 520, 650, 780 } do
		for _, turn in { 0.25, 0.5, 0.75, 1 } do
			local hit, age, highest, dive = flyUpward(still(Vector3.new(0, 25, -distance)), turn)
			assert(hit, `{distance} studs, {turn}: missed`)
			assert(age < 7.5, `{distance} studs took {age} seconds`)
			assert(highest > 130 and highest < 230, `{distance} studs: climbed to {highest}`)
			assert(dive > 60, `{distance} studs: came in at {dive} degrees`)
		end
	end
end)

test("a kaiju that runs is still under it", function()
	for _, speed in { 30, 55, 80 } do
		local hit = flyUpward(function(age)
			return Vector3.new(-60 + speed * age, 25, -200)
		end, 0.5)
		assert(hit, `speed {speed}: missed`)
	end
end)

print(`\nSummary: {passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
