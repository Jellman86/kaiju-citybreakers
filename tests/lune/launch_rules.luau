--!strict

-- Standalone Lune tests for sending commanders flying (LaunchRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/launch_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

local LaunchRules = luau.load(fs.readFile("src/shared/LaunchRules.luau"), {
	debugName = "LaunchRules",
	environment = { math = math, table = table, assert = assert, Vector3 = Vector3 } :: { [string]: any },
})() :: any

local GRAVITY = 196.2
local HERE = Vector3.new(100, 10, 100)
local KAIJU = Vector3.new(60, 40, 100)
local AHEAD = Vector3.new(0, 0, -1)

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

-- How far it goes over flat ground before it first touches down.
local function reach(velocity: any): number
	local _, along = LaunchRules.Arc(velocity, GRAVITY)
	return along
end

test("nothing is thrown faster than the limit, or downwards", function()
	for kind in LaunchRules.Kinds do
		for _, knockedOut in { true, false } do
			local velocity = LaunchRules.Velocity(kind, KAIJU, HERE, AHEAD, knockedOut)
			if velocity then
				assert(velocity.Magnitude <= LaunchRules.MaximumSpeed + 0.01, `{kind} is too fast`)
				assert(velocity.Y > 0, `{kind} drives them into the ground`)
			end
		end
	end
end)

test("everybody flies away from what hit them", function()
	for kind in LaunchRules.Kinds do
		local velocity = LaunchRules.Velocity(kind, KAIJU, HERE, AHEAD, true)
		if velocity then
			assert(velocity.X > 0 and math.abs(velocity.Z) < 0.01, `{kind} goes the wrong way`)
		end
	end
end)

test("right on top of each other, it is the way the kaiju faces", function()
	local velocity = LaunchRules.Velocity("Smash", HERE, HERE, AHEAD, true)
	assert(velocity.Z < 0 and math.abs(velocity.X) < 0.01, "not ahead of it")
	local nowhere = LaunchRules.Velocity("Smash", HERE, HERE, Vector3.new(0, 1, 0), true)
	assert(nowhere.Magnitude > 1 and nowhere.Magnitude < 500, "no direction broke it")
end)

-- Moves that are there to throw people, and the air going out of a dome. The rest only knock
-- a survivor down.
local THROWS = {
	Clap = true,
	Whirlpool = true,
	Lift = true,
	Quake = true,
	Shove = true,
	Vacuum = true,
	Ram = true,
	Buck = true,
}

test("a knock-out is a proper flight and a hit you live through a shorter one", function()
	for kind in LaunchRules.Kinds do
		local out = LaunchRules.Velocity(kind, KAIJU, HERE, AHEAD, true)
		local hurt = LaunchRules.Velocity(kind, KAIJU, HERE, AHEAD, false)
		if out then
			assert(reach(out) > 80, `{kind} hardly goes anywhere: {reach(out)}`)
			assert(reach(out) < 260, `{kind} leaves the district: {reach(out)}`)
		end
		if hurt then
			local most = if THROWS[kind] then 115 else 70
			assert(reach(hurt) < most, `{kind} throws a survivor too far: {reach(hurt)}`)
			assert(out == nil or reach(hurt) < reach(out), `{kind} throws the living furthest`)
			local airborne = 2 * hurt.Y / GRAVITY
			assert(
				airborne < LaunchRules.LongestTumble,
				`{kind} leaves a survivor limp in the air for {airborne}`
			)
		end
	end
end)

test("walking into somebody only sends them flying if it finishes them", function()
	assert(LaunchRules.Velocity("Kick", KAIJU, HERE, AHEAD, false) == nil, "thrown by a nudge")
	assert(LaunchRules.Velocity("Kick", KAIJU, HERE, AHEAD, true) ~= nil, "not kicked")
end)

test("a body turns head over heels the way it is going", function()
	local spin = LaunchRules.Spin(Vector3.new(50, 80, 0), 1)
	-- The top of the body has to move the way it flies.
	assert(spin:Cross(Vector3.new(0, 1, 0)).X > 0, "it turns backwards")
	assert(math.abs(spin.Magnitude - 2 * math.pi) < 0.01, "not one turn a second")
	assert(LaunchRules.Spin(Vector3.new(0, 90, 0), 1).Magnitude > 1, "straight up broke it")
end)

test("it knows how high and how far a throw goes", function()
	local velocity, position = Vector3.new(60, 100, 80), Vector3.new(0, 0, 0)
	local highest, step = 0, 1 / 960
	repeat
		position += velocity * step
		velocity -= Vector3.new(0, GRAVITY * step, 0)
		highest = math.max(highest, position.Y)
	until position.Y < 0
	local top, along = LaunchRules.Arc(Vector3.new(60, 100, 80), GRAVITY)
	assert(math.abs(top - highest) < 0.5, `{top} is not {highest}`)
	assert(math.abs(along - flat(position).Magnitude) < 0.5, `{along} is not the distance`)
end)

test("straight away from the blow is tried first", function()
	assert(LaunchRules.Turns[1] == 0, "it turns for no reason")
	for _, degrees in LaunchRules.Turns do
		assert(math.abs(degrees) <= 60, "thrown sideways or back at the kaiju")
	end
end)

test("height does not count as distance", function()
	local from = Vector3.new(0, 0, 0)
	assert(LaunchRules.Distance(from, Vector3.new(30, 500, 40)) == 50, "not 50")
end)

test("where less pulls at them they have longer, up to a limit", function()
	assert(LaunchRules.Longest(6, GRAVITY) == 6 and LaunchRules.Longest(6, 400) == 6)
	assert(math.abs(LaunchRules.Longest(6, GRAVITY / 1.5) - 9) < 0.001)
	assert(LaunchRules.Longest(6, 65) == 12 and LaunchRules.Longest(6, 0.001) == 12)
end)

test("a throw on the moon is over the ground before it is over", function()
	for kind in LaunchRules.Kinds do
		local velocity = LaunchRules.Velocity(kind, KAIJU, HERE, AHEAD, false)
		if velocity then
			local longest = LaunchRules.Longest(LaunchRules.LongestTumble, 65)
			local up = 2 * velocity.Y / 65
			assert(up <= longest, `{kind} is up for {up} of {longest} seconds`)
		end
	end
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
