--!strict

-- How driven vehicles carry their weight, and how a tank's shell flies (VehicleDrive,
-- ShellArc). Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/vehicle_drive.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame

local function load(path: string, environment: any): any
	environment.math, environment.table = math, table
	environment.Vector3, environment.CFrame = Vector3, CFrame
	return luau.load(fs.readFile(path), { debugName = path, environment = environment })() :: any
end

local Config = load("src/shared/Config.luau", {
	Color3 = roblox.Color3,
	Enum = roblox.Enum,
	setmetatable = setmetatable,
})
-- How hard the ground pulls: 1 is Earth.
local pull = 1
local modules: { [any]: any } = {
	moon = {
		RoverRest = 2.2,
		PullAt = function()
			return pull
		end,
		KickAt = function()
			return if pull < 1 then 50 else nil
		end,
	},
	config = Config,
	plan = {
		KeepInside = function(position: any)
			return position
		end,
	},
}
-- Open sky over flat ground, just above the sea.
local GROUND = 1
local groundAt: (z: number) -> number = function()
	return GROUND
end
-- A wall right across the way north, if there is one.
local wallAt: number? = nil
local ground = {
	Raycast = function(_: any, from: any, along: any)
		if wallAt and along.Y == 0 and from.Z > wallAt and from.Z + along.Z < wallAt then
			local share = (wallAt - from.Z) / along.Z
			return {
				Position = from + along * share,
				Normal = Vector3.zAxis,
				Distance = along.Magnitude * share,
				Material = "Concrete",
			}
		end
		local height = groundAt(from.Z)
		if along.Y >= 0 or from.Y + along.Y > height then
			return nil
		end
		return {
			Position = Vector3.new(from.X, height, from.Z),
			Normal = Vector3.yAxis,
			Distance = from.Y - height,
			Material = "Grass",
		}
	end,
	Spherecast = function()
		return nil
	end,
}
local services: { [string]: any } = {
	ReplicatedStorage = {
		Shared = { Config = "config", MoonRules = "moon", World = { WorldPlan = "plan" } },
	},
	Workspace = ground,
}
local VehicleDrive = load("src/shared/VehicleDrive.luau", {
	Enum = roblox.Enum,
	game = {
		GetService = function(_: any, name: string)
			return services[name]
		end,
	},
	require = function(name: any)
		return modules[name]
	end,
})
local ShellArc = load("src/shared/ShellArc.luau", {})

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

local STEP = 1 / 30
local FLAT = Vector3.new(1, 0, 1)
local GUNSHIP = { kind = "Gunship", speed = 56 }
local COPTER = { kind = "Copter", speed = 96 }
local TANK = { kind = "Tank", speed = 34 }
local BUGGY = { kind = "Buggy", speed = 78 }

local function input(changes: any): any
	local made = table.clone(VehicleDrive.StillInput)
	for key, value in changes do
		made[key] = value
	end
	return made
end

local function run(spec: any, state: any, wanted: any, seconds: number, each: (() -> ())?)
	for _ = 1, math.round(seconds / STEP) do
		VehicleDrive.Step(spec, state, wanted, STEP, nil)
		if each then
			each()
		end
	end
end

local AHEAD: { [string]: any } = {
	Gunship = { move = Vector3.new(0, 0, -1) },
	Copter = { throttle = 1 },
}

test("something flying gathers pace and glides on when it is let go", function()
	for _, spec in { GUNSHIP, COPTER } do
		local top = VehicleDrive.TopSpeed(spec)
		local state = VehicleDrive.Begin(CFrame.new(0, 60, 0))
		run(spec, state, input(AHEAD[spec.kind]), 0.25)
		local early = (state.velocity * FLAT).Magnitude
		assert(early < top * 0.6, `{spec.kind}: at {early} after a quarter of a second`)
		run(spec, state, input(AHEAD[spec.kind]), 3)
		assert((state.velocity * FLAT).Magnitude > top * 0.95, `{spec.kind}: never got going`)
		local from = state.position
		run(spec, state, input({}), 0.5)
		local left = (state.velocity * FLAT).Magnitude
		assert(left > top * 0.4, `{spec.kind}: stopped on a dime ({left})`)
		run(spec, state, input({}), 4)
		assert((state.velocity * FLAT).Magnitude < 2, `{spec.kind}: never stops`)
		local glide = ((state.position - from) * FLAT).Magnitude
		assert(glide > 30 and glide < 110, `{spec.kind}: glided {glide} studs`)
	end
end)

test("pushing the other way stops it sooner than letting go", function()
	local function timeToStop(after: any): number
		local state = VehicleDrive.Begin(CFrame.new(0, 60, 0))
		run(GUNSHIP, state, input(AHEAD.Gunship), 3)
		local seconds = 0
		while state.velocity.Z < -5 and seconds < 9 do
			run(GUNSHIP, state, after, STEP)
			seconds += STEP
		end
		return seconds
	end
	local coasting, braking =
		timeToStop(input({})), timeToStop(input({ move = Vector3.new(0, 0, 1) }))
	assert(braking < 0.8 and coasting > braking * 2, `{braking}, {coasting}`)
end)

test("the wind moves a hovering craft, but never carries it off", function()
	for _, spec in { GUNSHIP, COPTER } do
		local start = Vector3.new(0, 60, 0)
		local state = VehicleDrive.Begin(CFrame.new(start))
		local furthest = 0
		run(spec, state, input({}), 120, function()
			furthest = math.max(furthest, (state.position - start).Magnitude)
		end)
		assert(furthest > 3 and furthest < 20, `{spec.kind}: swayed {furthest} studs`)
	end
end)

test("the server believes a pilot in the wind", function()
	for _, spec in { GUNSHIP, COPTER } do
		local state = VehicleDrive.Begin(CFrame.new(0, 60, 0))
		local allowance = VehicleDrive.NewAllowance(0)
		local at, now = state.position, 0
		for turn = 1, 600 do
			local wanted = AHEAD[spec.kind]
			if turn % 120 > 60 then
				wanted = { climb = 1, throttle = -1, move = Vector3.new(0.7, 1, 0.7) }
			end
			VehicleDrive.Step(spec, state, input(wanted), 0.05, nil)
			now += 0.05
			local accepted = VehicleDrive.Check(spec, allowance, at, state.position, now, nil)
			assert(accepted, `{spec.kind}: refused message {turn}`)
			at = accepted
		end
	end
end)

test("a tank takes a moment to roll and a moment to stop", function()
	local state = VehicleDrive.Begin(CFrame.new(0, GROUND + 0.25, 0))
	run(TANK, state, input({ throttle = 1 }), 0.2)
	assert(state.speed > 3 and state.speed < TANK.speed * 0.5, `{state.speed}`)
	run(TANK, state, input({ throttle = 1 }), 2)
	assert(state.speed > TANK.speed * 0.99, `{state.speed}`)
	run(TANK, state, input({}), 0.2)
	assert(state.speed > TANK.speed * 0.4, `stopped dead at {state.speed}`)
	run(TANK, state, input({}), 1)
	assert(math.abs(state.speed) < 0.1, `{state.speed}`)
end)

test("a buggy sent back the way it came swings round, also with its nose to a wall", function()
	for _, case in
		{
			{ name = "parked", wall = nil, before = 0 },
			{ name = "at full speed", wall = nil, before = 2 },
			{ name = "nose to a wall", wall = -12, before = 0 },
			{ name = "rolling backwards", wall = nil, before = -1 },
		} :: { any }
	do
		wallAt = case.wall
		local state = VehicleDrive.Begin(CFrame.new(0, GROUND + 3, 0))
		run(BUGGY, state, input({ throttle = math.sign(case.before) }), math.abs(case.before))
		local start = state.position
		local round = input({ throttle = 0.2, steer = 1, comesRound = true })
		run(BUGGY, state, round, 1.8)
		local turned = math.deg(-state.yaw)
		local away = ((state.position - start) * FLAT).Magnitude
		wallAt = nil
		assert(turned > 160 and turned < 215, `{case.name}: it turned {turned} degrees`)
		assert(away < 45, `{case.name}: it took {away} studs`)
	end
end)

test("a rover can kick itself up on the moon, and only there", function()
	local function highest(share: number, spec: any): (number, number)
		pull = share
		local state = VehicleDrive.Begin(CFrame.new(0, GROUND + 3, 0))
		run(spec, state, input({ throttle = 1 }), 1)
		local top, seconds = 0, 0
		run(spec, state, input({ throttle = 1, climb = 1 }), STEP * 2)
		run(spec, state, input({ throttle = 1 }), 5, function()
			top = math.max(top, state.position.Y - GROUND - 3)
			seconds += if state.airborne then STEP else 0
		end)
		pull = 1
		return top, seconds
	end
	local top, seconds = highest(1 / 3, BUGGY)
	assert(top > 20 and top < 40, `{top} studs up`)
	assert(seconds > 1.5 and seconds < 3, `{seconds} seconds in the air`)
	assert(highest(1, BUGGY) < 1, "a buggy flies on Earth")
	assert(highest(1 / 3, TANK) < 1, "a tank flies")
end)

test("a rover's kick works parked, uphill and on a fast screen, and is believed", function()
	pull = 1 / 3
	local uphill = function(z: number): number
		return 1 - math.min(z, 0) * 0.4
	end
	local flat = groundAt
	for _, case in
		{
			{ name = "parked", ground = flat, throttle = 0, step = STEP },
			{ name = "uphill", ground = uphill, throttle = 1, step = STEP },
			{ name = "fast screen", ground = flat, throttle = 1, step = 1 / 120 },
		}
	do
		groundAt = case.ground
		local state = VehicleDrive.Begin(CFrame.new(0, GROUND + 3, 0))
		local allowance = VehicleDrive.NewAllowance(0)
		local at, now, top, seen = state.position, 0, 0, 0
		for turn = 1, math.round(6 / case.step) do
			local kicking = now > 1.5 and now < 1.6
			VehicleDrive.Step(
				BUGGY,
				state,
				input({ throttle = case.throttle, climb = if kicking then 1 else 0 }),
				case.step,
				nil
			)
			now += case.step
			top = math.max(top, state.position.Y - 3 - groundAt(state.position.Z))
			if case.step > 0.03 or turn % 6 == 0 then
				local accepted = VehicleDrive.Check(BUGGY, allowance, at, state.position, now, nil)
				assert(accepted, `{case.name}: refused at {now}`)
				at = accepted
				seen = math.max(seen, at.Y - 3 - groundAt(at.Z))
			end
		end
		assert(top > 14, `{case.name}: only {top} studs up`)
		assert(seen > top - 2, `{case.name}: the others see it {seen} up, not {top}`)
		assert(not state.airborne, `{case.name}: never came down`)
	end
	groundAt, pull = flat, 1
end)

test("a kick is not lost while the wheels are just off a bump", function()
	pull = 1 / 3
	local state = VehicleDrive.Begin(CFrame.new(0, GROUND + 3, 0))
	run(BUGGY, state, input({ throttle = 1 }), 2.5)
	local function topAfterKick(up: number): number
		state.position = Vector3.new(0, GROUND + 3 + up, 0)
		state.velocity, state.airborne = Vector3.zero, true
		run(BUGGY, state, input({ throttle = 1, climb = 1 }), STEP * 2)
		local top = 0
		run(BUGGY, state, input({ throttle = 1 }), 5, function()
			top = math.max(top, state.position.Y - GROUND - 3)
		end)
		return top
	end
	local near, high = topAfterKick(4), topAfterKick(20)
	pull = 1
	assert(near > 20, `only {near} from just off the ground`)
	assert(high < 21, `it kicked in mid-air, to {high}`)
end)

test("a rover can kick itself up onto a ledge it is pushing against", function()
	pull = 1 / 3
	local flat = groundAt
	groundAt = function(z: number): number
		return if z < -60 then 16 else GROUND
	end
	local state = VehicleDrive.Begin(CFrame.new(0, GROUND + 3, 0))
	run(BUGGY, state, input({ throttle = 1 }), 3)
	assert(state.position.Y < 5, "it drove up a cliff")
	run(BUGGY, state, input({ throttle = 1, climb = 1 }), STEP * 3)
	run(BUGGY, state, input({ throttle = 1 }), 4)
	groundAt, pull = flat, 1
	assert(math.abs(state.position.Y - 19) < 0.1, `it is at {state.position}`)
end)

test("a buggy slides wide in a hard bend and then grips", function()
	local state = VehicleDrive.Begin(CFrame.new(0, GROUND + 3, 0))
	run(BUGGY, state, input({ throttle = 1 }), 2)
	run(BUGGY, state, input({ throttle = 1, steer = 1 }), 0.8)
	local slip = math.deg(math.abs(state.course - state.yaw))
	assert(slip > 8 and slip < 32, `slid {slip} degrees`)
	run(BUGGY, state, input({ throttle = 1 }), 0.7)
	assert(math.deg(math.abs(state.course - state.yaw)) < 2, "never gripped again")
end)

test("a buggy leaves the ground over a crest, lands, and is believed", function()
	-- Up a ramp, and off the end of it.
	groundAt = function(z: number): number
		return if z > -100 then 1 elseif z > -140 then 1 + (-100 - z) * 0.5 else 1
	end
	local state = VehicleDrive.Begin(CFrame.new(0, GROUND + 3, 0))
	local allowance = VehicleDrive.NewAllowance(0)
	local at, now, highest, flown = state.position, 0, 0, 0
	for turn = 1, 100 do
		VehicleDrive.Step(BUGGY, state, input({ throttle = 1 }), 0.05, nil)
		now += 0.05
		highest = math.max(highest, state.position.Y - 3)
		flown += if state.airborne then 0.05 else 0
		local accepted = VehicleDrive.Check(BUGGY, allowance, at, state.position, now, nil)
		assert(accepted, `refused message {turn}`)
		at = accepted
	end
	groundAt = function()
		return GROUND
	end
	assert(highest > 23, `only reached {highest}`)
	assert(flown > 0.5 and flown < 2, `flew for {flown} seconds`)
	assert(not state.airborne and math.abs(state.position.Y - 4) < 0.01, "never came down")
end)

test("driving straight at a wall turns along it instead of sticking", function()
	local open = ground.Raycast
	-- A wall across the way at z = -60.
	ground.Raycast = function(self: any, from: any, along: any)
		if along.Y == 0 and along.Z < 0 and from.Z > -60 and from.Z + along.Z < -60 then
			local share = (-60 - from.Z) / along.Z
			return {
				Position = from + along * share,
				Normal = Vector3.zAxis,
				Distance = along.Magnitude * share,
				Material = "Brick",
			}
		end
		return open(self, from, along)
	end
	for _, spec in { BUGGY, TANK } do
		local state = VehicleDrive.Begin(CFrame.new(0, GROUND + 3, 0))
		run(spec, state, input({ throttle = 1 }), 6)
		assert(state.position.Z > -60, `{spec.kind}: went through`)
		assert(math.abs(state.position.X) > 40, `{spec.kind}: stuck at {state.position}`)
	end
	ground.Raycast = open
end)

test("a tank's shell comes down on what it was aimed at, by a shallow arc", function()
	local speed = Config.Factories.TankProjectileSpeed
	local origin = Vector3.new(0, 7, 0)
	for _, target in
		{
			Vector3.new(0, 25, -40),
			Vector3.new(60, 30, -200),
			Vector3.new(0, 4, -300),
			Vector3.new(-90, 80, -440),
		}
	do
		-- Flown the way the server flies it, twenty steps a second.
		local position, velocity = origin, ShellArc.Shoot(origin, target, speed)
		local nearest, highest, seconds = math.huge, 0, 0
		local flat = (target - origin).Unit
		while seconds < Config.Factories.TankProjectileLifetimeSeconds do
			local step = velocity * 0.05 + ShellArc.Gravity * (0.05 * 0.05 / 2)
			for part = 0, 1, 0.05 do
				local at = position + step * part
				nearest = math.min(nearest, (at - target).Magnitude)
				local along = (at - origin):Dot(flat)
				if along < (target - origin).Magnitude then
					highest = math.max(highest, (at - origin - flat * along).Magnitude)
				end
			end
			position += step
			velocity += ShellArc.Gravity * 0.05
			seconds += 0.05
		end
		local distance = (target - origin).Magnitude
		assert(nearest < 1.5, `{distance} studs: missed by {nearest}`)
		assert(highest < 25, `{distance} studs: lobbed {highest} studs high`)
	end
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
