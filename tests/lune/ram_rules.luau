--!strict

-- Standalone Lune tests for driving into the kaiju on purpose (RamRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/ram_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local Ram = luau.load(fs.readFile("src/shared/RamRules.luau"), {
	debugName = "RamRules",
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

local KAIJU = { middle = Vector3.new(0, 60, 0), radius = 16.5, feet = 0, head = 95 }
local FREE, BOUGHT, HELI = Ram.Craft.Recon, Ram.Craft.Helicopter, Ram.Craft.ArcadeHeli
local STEP = 1 / 30

type Run = {
	from: any,
	speed: number,
	-- Which way it drives, or straight at the kaiju.
	way: any?,
	craft: any?,
	-- Its health so many seconds in.
	health: ((number) -> number)?,
	-- How often the driver's device says where it is.
	told: number?,
	seconds: number?,
}

-- Drives it, and says whether it touched the kaiju while that was a ram, and for how long
-- the sign had been up by then.
local function drive(run: Run): (boolean, number)
	local track = Ram.Track(0, 100)
	local offset = KAIJU.middle - run.from
	local way = run.way or Vector3.new(offset.X, 0, offset.Z).Unit
	local at, shown = run.from, run.from
	local readyFor, told = 0, 0
	for index = 1, math.floor((run.seconds or 6) / STEP) do
		local now = index * STEP
		at += way * run.speed * STEP
		if now - told >= (run.told or 0) then
			told, shown = now, at
		end
		local health = if run.health then run.health(now) else 100
		local ready =
			Ram.Look(track, now, shown, health, 100, KAIJU, Ram.HoldFor(run.craft or FREE))
		readyFor = if ready then readyFor + STEP else 0
		if Ram.IsLevel(shown, KAIJU) and Ram.Gap(shown, KAIJU) <= 0 then
			return ready, readyFor
		end
	end
	return false, readyFor
end

test("a buggy, a helicopter and a gunship with a run-up all ram it", function()
	for speed, craft in { [78] = FREE, [96] = HELI, [84] = BOUGHT } :: any do
		for _, told in { 0, 0.05, 0.1 } do
			local did, warned =
				drive({ from = Vector3.new(200, 5, 0), speed = speed, craft = craft, told = told })
			assert(did, `{speed} studs a second, told every {told} s`)
			assert(warned > 0.5, `the kaiju had only {warned} s`)
		end
	end
end)

test("a tank is too slow, and so is whoever creeps up", function()
	assert(Ram.CraftOf("Tank") == nil and Ram.CraftOf(nil) == nil)
	assert(not drive({ from = Vector3.new(120, 5, 0), speed = 40 }))
end)

test("a jet that is flown rams it at any speed it can have", function()
	-- From as far off as its pilot needs to line up: it is there in little over a second.
	for _, speed in { 90, 132, 196 } do
		local did, warned = drive({
			from = Vector3.new(420, 60, 0),
			speed = speed,
			craft = Ram.Craft.Jet,
			told = 0.05,
		})
		assert(did, `{speed} studs a second`)
		assert(warned > 0.05, `the kaiju had only {warned} s`)
	end
end)

test("without a run-up it is only a bump", function()
	-- From beside its foot, and just turning towards it.
	assert(not drive({ from = Vector3.new(50, 5, 0), speed = 78 }))
	assert(not drive({ from = Vector3.new(70, 5, 0), speed = 84, craft = BOUGHT }))
end)

test("driving past it is no ram", function()
	local way = Vector3.new(-1, 0, 0)
	assert(not drive({ from = Vector3.new(160, 5, 42), speed = 78, way = way }))
end)

test("flying high over its head is no run-up", function()
	local way = Vector3.new(-96, 0, 0)
	assert(not Ram.IsLined(Vector3.new(100, 145, 0), way, KAIJU))
	assert(Ram.IsLined(Vector3.new(100, 110, 0), way, KAIJU))
end)

test("a kaiju that jumps or is far above is not hit", function()
	assert(not Ram.IsLevel(Vector3.new(0, 5, 0), { feet = 20, head = 115 }))
	assert(not Ram.IsLevel(Vector3.new(0, 130, 0), KAIJU))
	assert(Ram.IsLevel(Vector3.new(0, 0, 0), KAIJU))
end)

test("a vehicle it has smashed on the way is not one", function()
	local did = drive({
		from = Vector3.new(150, 5, 0),
		speed = 78,
		health = function(now)
			return if now > 0.9 then 60 else 100
		end,
	})
	assert(not did)
	-- A scratch does not stop anybody.
	assert(drive({
		from = Vector3.new(150, 5, 0),
		speed = 78,
		health = function(now)
			return if now > 0.9 then 92 else 100
		end,
	}))
end)

test("one that was put there by the server is not going fast", function()
	local track = Ram.Track(0, 100)
	for index = 1, 40 do
		local at = Vector3.new(if index < 20 then 900 else 40, 5, 0)
		assert(not Ram.Look(track, index * STEP, at, 100, 100, KAIJU, 0.1), `step {index}`)
	end
end)

test("a bought one costs the kaiju more, and doing it all the time less", function()
	local free, points = Ram.Worth(FREE, 0)
	local bought = Ram.Worth(BOUGHT, 0)
	local tired, fewer = Ram.Worth(BOUGHT, Ram.FreshRams)
	assert(bought > free and free > tired and points > fewer)
end)

test("four commanders ramming all the time are no way to win", function()
	-- One every ten seconds is the most there can be, and each has only so many good ones.
	local share = 0
	for index = 0, 5 do
		share += Ram.Worth(FREE, math.floor(index / 4))
	end
	assert(share * 60 / (6 * Ram.RestSeconds) <= 0.121, `{share} a minute`)
end)

test("the driver goes up and to their own side, never through the kaiju", function()
	local heading = Vector3.new(-1, 0, 0)
	for _, gravity in { 196.2, 65 } do
		for _, beside in { 6, -6 } do
			local at = Vector3.new(30, 5, beside)
			local throw = Ram.Throw(heading, at, KAIJU.middle, gravity)
			assert(throw.Z * beside > 0, "across its front")
			assert(throw.X > 0, "into its legs")
			assert(throw.Y > 0 and throw.Magnitude <= 200)
			local seconds = 2 * throw.Y / gravity
			assert(seconds >= 1.4 and seconds <= Ram.FlightSeconds + 0.01, `{seconds} s`)
			assert(seconds < Ram.LongestTumble)
			local out = Vector3.new(throw.X, 0, throw.Z).Magnitude * seconds
			assert(out > 150 and out < Ram.FurthestMetres, `{out} studs`)
		end
	end
	assert(Ram.Throw(Vector3.zero, KAIJU.middle, KAIJU.middle, 196).Magnitude > 50)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
