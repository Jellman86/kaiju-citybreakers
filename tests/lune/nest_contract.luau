--!strict

-- When a sky nest hatches and what its razorwings go for (NestContract), and whether one that
-- flies by RazorFlight gets where it is going.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/nest_contract.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local function load(name: string, siblings: { [string]: any }): any
	local parent = setmetatable({}, {
		__index = function(_, key)
			return siblings[key]
		end,
	})
	return luau.load(fs.readFile(`src/shared/{name}.luau`), {
		debugName = name,
		environment = setmetatable({
			Vector3 = Vector3,
			CFrame = CFrame,
			script = { Parent = parent },
			require = function(module: any): any
				return module
			end,
		}, { __index = _G }) :: any,
	})() :: any
end
local NestContract = load("NestContract", {})
local AirWing = load("AirWing", {})
local RazorFlight = load("RazorFlight", { AirWing = AirWing })

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}\n        {problem}`)
	end
end

test("a kaiju wakes it by standing there, and loses it slowly when it steps off", function()
	local progress, seconds = 0, 0
	while progress < 1 do
		progress = NestContract.Wake(progress, true, 0.1)
		seconds += 0.1
	end
	assert(math.abs(seconds - NestContract.Seconds) < 0.15, `{seconds}`)
	local left = NestContract.Wake(0.5, false, 1)
	assert(left < 0.5 and left > 0.5 - 1 / NestContract.Seconds, `{left}`)
	assert(NestContract.Wake(0.05, false, 5) == 0)
end)

test("each egg can be broken by itself, and slows the nest down", function()
	local eggs = NestContract.AllEggs
	assert(NestContract.CountWhole(eggs) == NestContract.EggCount)
	local before = NestContract.HatchAfter(NestContract.CountWhole(eggs))
	assert(before == NestContract.HatchSeconds)
	for index = 1, NestContract.EggCount do
		assert(NestContract.IsWhole(eggs, index))
		eggs = NestContract.Without(eggs, index)
		assert(not NestContract.IsWhole(eggs, index))
		assert(NestContract.CountWhole(eggs) == NestContract.EggCount - index)
		if index < NestContract.EggCount then
			local after = NestContract.HatchAfter(NestContract.CountWhole(eggs))
			assert(after > before)
			before = after
		end
	end
	assert(NestContract.Without(eggs, 1) == 0, "one that is broken stays broken")
end)

test("the eggs lie apart, on a ring in the bowl", function()
	for index = 1, NestContract.EggCount do
		local at = NestContract.EggAt(index)
		assert(math.abs(Vector3.new(at.X, 0, at.Z).Magnitude - NestContract.EggRing) < 0.01)
		for other = 1, index - 1 do
			assert((at - NestContract.EggAt(other)).Magnitude > 9)
		end
	end
end)

test("no more hatch than may fly", function()
	assert(NestContract.MayHatch(3, 0, 0))
	assert(not NestContract.MayHatch(0, 0, 0))
	assert(not NestContract.MayHatch(3, NestContract.PerNest, NestContract.PerNest))
	assert(not NestContract.MayHatch(3, 0, NestContract.MostFlying))
end)

test("what flies at the kaiju comes first", function()
	local function score(kind, home, own, isCurrent: boolean?, isShared: boolean?)
		return NestContract.Score(kind, home, own, isCurrent == true, isShared == true)
	end
	assert(score("Air", 300, 300) < score("Human", 100, 200), "a gunship before somebody on foot")
	assert(score("Human", 100, 100) < score("Turret", 100, 100), "and those before a gun")
	assert(score("Human", 900, 10) == nil, "nobody who is far from the kaiju")
	assert(score("Air", 800, 100) ~= nil)
	assert(score("Air", 200, 200, false, true) > score("Air", 260, 260), "each its own")
	assert(score("Air", 300, 300, true) < score("Air", 250, 250), "and stays with it")
end)

local STEP = 1 / 15
local function flat(_x: number, _z: number): number
	return 0
end
local function fly(flight, world, seconds: number, each: ((number) -> ())?)
	for index = 1, math.floor(seconds / STEP) do
		RazorFlight.Step(flight, world, STEP)
		if each then
			each(index * STEP)
		end
	end
end

test("it rises out of the nest and circles over its kaiju", function()
	local flight = RazorFlight.New(Vector3.new(0, 6, 0), 1)
	local world = { home = Vector3.new(300, 0, 0), tall = 60, floor = flat }
	local lowest = math.huge
	fly(flight, world, 1.4)
	assert(flight.craft.position.Y > 40, `{flight.craft.position.Y}`)
	fly(flight, world, 10)
	local nearest, furthest = math.huge, 0
	fly(flight, world, 20, function()
		local at = flight.craft.position
		local out = Vector3.new(at.X - 300, 0, at.Z).Magnitude
		nearest, furthest = math.min(nearest, out), math.max(furthest, out)
		lowest = math.min(lowest, at.Y)
	end)
	assert(nearest > 40 and furthest < 170, `{nearest} to {furthest}`)
	assert(lowest > 60, `{lowest}`)
end)

-- How often it is near enough to spit in a minute, how near it comes and how low it gets.
local function hunt(
	target: (seconds: number) -> (any, any),
	seconds: number
): (number, number, number)
	local flight = RazorFlight.New(Vector3.new(0, 90, 0), 1)
	local passes, nearest, lowest = 0, math.huge, math.huge
	local shots = 0
	local clock = 0
	local world = { home = Vector3.zero, tall = 60, floor = flat } :: any
	while clock < seconds do
		clock += STEP
		local at, velocity = target(clock)
		world.target, world.velocity = at, velocity
		RazorFlight.Step(flight, world, STEP)
		local craft = flight.craft
		nearest = math.min(nearest, (craft.position - at).Magnitude)
		lowest = math.min(lowest, craft.position.Y)
		if RazorFlight.CanStrike(flight, at) then
			shots += 1
			if shots >= 5 then
				shots = 0
				passes += 1
				RazorFlight.PullAway(flight)
			end
		end
	end
	return passes, nearest, lowest
end

test("it comes back at a gunship again and again", function()
	local passes, nearest = hunt(function(clock)
		return Vector3.new(200, 90, 0), Vector3.new(0, 0, math.sin(clock) * 20)
	end, 60)
	print(`        {passes} passes in a minute, {math.floor(nearest)} studs at the nearest`)
	assert(passes >= 6 and passes <= 20, `{passes} passes`)
end)

test("it can catch a jet that flies past, but not one that keeps on going", function()
	local passes = hunt(function(clock)
		local angle = clock * 0.32
		return Vector3.new(math.cos(angle) * 420, 150, math.sin(angle) * 420),
			Vector3.new(-math.sin(angle) * 134, 0, math.cos(angle) * 134)
	end, 60)
	print(`        {passes} passes at a circling jet`)
	assert(passes >= 2, `{passes} passes`)
end)

test("it swoops on somebody on foot without hitting the ground", function()
	local passes, _, lowest = hunt(function()
		return Vector3.new(160, 3, 40), Vector3.zero
	end, 60)
	print(`        {passes} passes, {math.floor(lowest)} studs off the ground at the lowest`)
	assert(passes >= 5 and passes <= 18, `{passes} passes`)
	assert(lowest > 12, `{lowest}`)
end)

test("a knock throws it off, and it breaks away", function()
	local flight = RazorFlight.New(Vector3.new(0, 90, 0), 1)
	local world = {
		home = Vector3.zero,
		tall = 60,
		target = Vector3.new(0, 90, 400),
		velocity = Vector3.zero,
		floor = flat,
	}
	fly(flight, world, 3)
	assert(flight.phase == "Attack", flight.phase)
	RazorFlight.Tumble(flight)
	assert(flight.phase == "Break", flight.phase)
	assert(not RazorFlight.CanStrike(flight, world.target))
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
