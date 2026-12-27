--!strict

-- Standalone Lune tests for steering through the air and grabbing the kaiju's back on the
-- way past (FlightRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/flight_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector2, Vector3 = roblox.Vector2, roblox.Vector3

local function load(path: string, modules: { [string]: any }): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			math = math,
			table = table,
			assert = assert,
			Vector3 = Vector3,
			script = {
				Parent = setmetatable({}, {
					__index = function(_, name)
						return name
					end,
				}),
			},
			require = function(name: any): any
				return modules[name]
			end,
		} :: { [string]: any },
	})()
end

local LaunchRules = load("src/shared/LaunchRules.luau", {})
local FlightRules = load("src/shared/FlightRules.luau", { LaunchRules = LaunchRules })

local EARTH, MOON = 196.2, 65
local STEP = 1 / 60
local NONE = Vector3.new(0, 0, 0)
-- The glow on a kaiju that has just woken, and on one that has grown all it can. It looks
-- the other way, along -Z.
local BACKS = { Vector3.new(0, 73, 39), Vector3.new(0, 88, 47) }
-- Where a smash, a foot or a big attack finds somebody.
local PLACES = {
	Vector3.new(0, 3, -60),
	Vector3.new(25, 3, -35),
	Vector3.new(-30, 3, 5),
	Vector3.new(12, 3, 60),
	Vector3.new(70, 3, -70),
	Vector3.new(20, 40, -50),
}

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

local function flat(vector: any): any
	return Vector3.new(vector.X, 0, vector.Z)
end

local function turned(way: any, degrees: number): any
	local angle = math.rad(degrees)
	local cos, sin = math.cos(angle), math.sin(angle)
	return Vector3.new(way.X * cos + way.Z * sin, 0, way.Z * cos - way.X * sin)
end

-- How long the first push goes on for (BodyThrow), with no weight and no steering.
local PUSHED = 6 * STEP

-- Flies a chance the way the server does. Says for how long a press would have counted,
-- and when the flight was given up.
local function fly(at: any, back: any, side: number, gravity: number, steer: any, drift: any?)
	local moves = drift or NONE
	local plan = FlightRules.Plan(at, back, NONE, side, gravity)
	assert(plan, `no throw from {at}`)
	local position, velocity = at, plan.velocity
	local elapsed, nearAt, window = 0, -math.huge, 0
	while true do
		elapsed += STEP
		back += moves * STEP
		if FlightRules.IsWithin(position, velocity, back) then
			nearAt = elapsed
		end
		if FlightRules.Catches(elapsed - nearAt, 0) then
			window += STEP
		end
		if
			FlightRules.IsOver({
				elapsed = elapsed,
				sinceNear = elapsed - nearAt,
				struck = false,
				position = position,
				velocity = velocity,
				back = back,
			})
		then
			return window, elapsed
		end
		local way = steer(elapsed, flat(back - position))
		if elapsed > PUSHED then
			velocity += FlightRules.Push(way, position, velocity, gravity, true, back) * STEP
			velocity -= Vector3.new(0, FlightRules.Weight(gravity) * STEP, 0)
		end
		position += velocity * STEP
	end
end

local function each(run: (any, any, number, number, string) -> ())
	for _, gravity in { EARTH, MOON } do
		for _, back in BACKS do
			for _, at in PLACES do
				for _, side in { 1, -1 } do
					run(at, back, side, gravity, `from {at} past {back}, side {side}, {gravity}`)
				end
			end
		end
	end
end

local function towards(after: number, off: number)
	return function(elapsed: number, offset: any)
		return if elapsed < after or offset.Magnitude < 1 then NONE else turned(offset.Unit, off)
	end
end

test("nobody is saved without steering, or by steering away", function()
	each(function(at, back, side, gravity, where)
		local window = fly(at, back, side, gravity, function()
			return NONE
		end)
		assert(window == 0, `saved for nothing {where}`)
		assert(fly(at, back, side, gravity, towards(0, 180)) == 0, `saved going away {where}`)
	end)
end)

test("whoever steers for it has at least 0.6 seconds to press", function()
	each(function(at, back, side, gravity, where)
		for _, after in { 0.4, 0.8 } do
			for _, off in { 0, 35, -35 } do
				local window = fly(at, back, side, gravity, towards(after, off))
				assert(window >= 0.6, `{window} s, {after} s late and {off} off, {where}`)
			end
		end
	end)
end)

test("a kaiju that walks on is caught, and one that sprints gets away", function()
	for _, way in { Vector3.new(0, 0, -1), Vector3.new(0, 0, 1) } do
		local walks = fly(PLACES[1], BACKS[1], 1, EARTH, towards(0.6, 0), way * 30)
		assert(walks >= 0.6, `{walks} s at a walk, {way}`)
		local sprints = fly(PLACES[1], BACKS[1], 1, EARTH, towards(0.6, 0), way * 72)
		assert(sprints == 0, `caught a sprinting kaiju, {way}`)
	end
end)

test("the chance is over within five seconds whatever happens", function()
	each(function(at, back, side, gravity, where)
		for _, off in { 0, 60, 180 } do
			local _, elapsed = fly(at, back, side, gravity, towards(0.4, off))
			assert(elapsed <= FlightRules.LongestChance + STEP * 2, `{elapsed} s {where}`)
		end
		local _, plain = fly(at, back, side, gravity, function()
			return NONE
		end)
		assert(plain < (if gravity == EARTH then 3.4 else 4.6), `{plain} s {where}`)
	end)
end)

test("a throw with a chance is as fast as any other and no faster", function()
	each(function(at, back, side, gravity, where)
		local plan = FlightRules.Plan(at, back, NONE, side, gravity)
		assert(plan and plan.velocity.Magnitude <= LaunchRules.MaximumSpeed, where)
		assert(plan.velocity.Y > 0, `down {where}`)
		local there = FlightRules.At(plan, at, plan.seconds, gravity)
		assert((there - plan.goal).Magnitude < 0.5, `{there} is not {plan.goal}, {where}`)
	end)
end)

test("somebody far away has no chance", function()
	assert(FlightRules.Plan(Vector3.new(0, 3, -260), BACKS[1], NONE, 1, EARTH) == nil)
	-- Right underneath it, with no direction to speak of, still works.
	assert(FlightRules.Plan(Vector3.new(0, 3, 39), BACKS[1], NONE, 1, EARTH) ~= nil)
end)

test("one chance, only from close by, and never straight after a ride", function()
	local function may(change: { [string]: any }): boolean
		local blow = { kind = "Smash", isFree = true, hasUsed = false, mayHold = true } :: any
		for key, value in change do
			blow[key] = value
		end
		return FlightRules.MayHave(blow)
	end
	assert(may({}), "never")
	assert(not may({ hasUsed = true }), "twice")
	assert(not may({ mayHold = false }), "while they have to rest, or with no room on it")
	assert(not may({ isFree = false }), "out of a seat, or under a shield")
	for _, kind in { "Throw", "Beam", "Charge", "Ram", "Buck", "Boulder", "Eject", "Vacuum" } do
		assert(LaunchRules.Kinds[kind], `{kind} is no kind`)
		assert(not may({ kind = kind }), `{kind} is not from close by`)
	end
	for kind in FlightRules.Kinds do
		assert(LaunchRules.Kinds[kind], `{kind} is no kind`)
	end
end)

-- Over flat ground, with the stick held one way from start to end.
local function land(velocity: any, way: any, gravity: number): any
	local position = Vector3.new(0, 1, 0)
	repeat
		velocity += FlightRules.Push(way, position, velocity, gravity, false) * STEP
		velocity -= Vector3.new(0, gravity * STEP, 0)
		position += velocity * STEP
	until position.Y < 0
	return position, velocity
end

test("steering chooses between two streets and never turns anybody round", function()
	for kind, speeds in LaunchRules.Kinds do
		for _, throw in { { speeds.out, speeds.up }, { speeds.hurtOut, speeds.hurtUp } } do
			local out, up = throw[1], throw[2]
			if out == 0 then
				continue
			end
			for _, gravity in { EARTH, MOON } do
				local velocity = Vector3.new(out, up, 0)
				local straight = land(velocity, NONE, gravity)
				local aside = land(velocity, Vector3.new(0, 0, 1), gravity)
				local bent = math.deg(math.atan2(aside.Z, aside.X))
				assert(bent > 4 and bent < 30, `{kind} bends by {bent} degrees`)
				local short, still = land(velocity, Vector3.new(-1, 0, 0), gravity)
				assert(still.X > 0, `{kind} turns round`)
				assert(short.X > straight.X * 0.5, `{kind} stops in the air`)
			end
		end
	end
	local far = land(Vector3.new(118, 128, 0), Vector3.new(0, 0, 1), EARTH)
	assert(far.Z > 20 and far.Z < 60, `a smash can be steered {far.Z} studs aside`)
end)

test("the stick goes by what the player sees", function()
	local right, up = Vector3.new(1, 0, 0), Vector3.new(0, 1, 0)
	local ahead = FlightRules.Way(Vector2.new(0, 1), Vector3.new(0, -0.5, -0.8), right, up)
	assert((ahead - Vector3.new(0, 0, -1)).Magnitude < 0.01, `{ahead}`)
	local below =
		FlightRules.Way(Vector2.new(0, 1), Vector3.new(0, -1, 0), right, Vector3.new(0, 0, -1))
	assert((below - Vector3.new(0, 0, -1)).Magnitude < 0.01, `{below}`)
	local both = FlightRules.Way(Vector2.new(1, 1), Vector3.new(0, 0, -1), right, up)
	assert(both.Magnitude < 1.001, "faster across the corner")
	assert(FlightRules.Way(Vector2.new(0.1, 0.1), Vector3.new(0, 0, -1), right, up) == NONE)
end)

test("whatever a device sends, it is a direction and no more", function()
	local long = FlightRules.Clean(Vector3.new(900, 5000, 1200))
	assert(math.abs(long.Magnitude - 1) < 0.001 and long.Y == 0, `{long}`)
	assert(FlightRules.Clean(Vector3.new(0, 1, 0)).Magnitude == 0, "steered up")
	assert(FlightRules.Clean(Vector3.new(0 / 0, 0, 0)).Magnitude == 0, "not a number")
	assert(FlightRules.Clean(Vector3.new(math.huge, 0, 0)).Magnitude == 0, "without end")
	local soft = FlightRules.Clean(Vector3.new(0.3, 0, 0.4))
	assert(math.abs(soft.Magnitude - 0.5) < 0.001, "half a push is half a push")
end)

test("a press may be a little early or late, and not more", function()
	assert(FlightRules.Catches(0, 0) and FlightRules.Catches(0.5, 0))
	assert(FlightRules.Catches(0, 0.5), "a press just before is lost")
	assert(not FlightRules.Catches(1.2, 0), "long gone")
	assert(not FlightRules.Catches(0, 2), "an old press")
	assert(not FlightRules.Catches(-1 / 0 * -1, 0), "never near")
end)

test("falling is not hitting something, and a wall is", function()
	local velocity = Vector3.new(120, 40, 0)
	for _, seconds in { 1 / 240, 1 / 60, 1 / 15 } do
		local after = velocity - Vector3.new(0, EARTH * seconds, 0)
		assert(not FlightRules.Struck(velocity, after, seconds, EARTH), "it fell")
		assert(FlightRules.Struck(velocity, Vector3.new(-20, 0, 0), seconds, EARTH), "a wall")
	end
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
