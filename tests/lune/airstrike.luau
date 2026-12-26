--!strict

-- Standalone Lune test: checks that a laser pointer has to be held on the kaiju,
-- that standing still under the bombs hurts, and that dodging them works.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/airstrike.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

local Rules = luau.load(fs.readFile("src/shared/AirstrikeRules.luau"), {
	debugName = "AirstrikeRules",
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

local STEP = 0.1
-- How far from its middle the server counts a kaiju as hit.
local REACH = Rules.Radius + 11
local NORTH = Vector3.new(0, 0, 1)

-- Bombs that hit a kaiju walking at `before` until they drop and `after` from then on.
local function hits(before: any, after: any): number
	local middle = Rules.Lead(before)
	local count = 0
	for index = 1, Rules.Bombs do
		local offset, delay = Rules.Bomb(index, NORTH)
		local kaiju = after * (Rules.FallSeconds + delay)
		if (middle + offset - kaiju).Magnitude <= REACH then
			count += 1
		end
	end
	return count
end

test("holding it on the kaiju calls the bombers in the time it says", function()
	local progress, seconds = 0, 0
	while progress < 1 do
		progress = Rules.Progress(progress, true, STEP)
		seconds += STEP
	end
	assert(math.abs(seconds - Rules.PaintSeconds) < 0.2, `took {seconds}`)
end)

test("a laser that is on it less than a third of the time never gets there", function()
	local progress = 0
	for step = 1, 600 do
		progress = Rules.Progress(progress, step % 10 < 3, STEP)
		assert(progress < 1, `full after {step} steps`)
	end
end)

test("the pattern is centred on the kaiju", function()
	local total = Vector3.new(0, 0, 0)
	for index = 1, Rules.Bombs do
		total += (Rules.Bomb(index, NORTH))
	end
	assert(math.abs(total.X) < 0.01, "it is off to one side")
	assert(math.abs(total.Z / Rules.Bombs) < 8, "it is long or short")
end)

test("a kaiju that stands still is hit by most of them", function()
	local count = hits(Vector3.zero, Vector3.zero)
	assert(count >= 5 and count <= Rules.Bombs, `{count} hit`)
end)

test("running in a straight line does not get away", function()
	local run = NORTH * 57
	assert(hits(run, run) >= 4, `{hits(run, run)} hit`)
end)

test("turning back when they drop gets away from most of them", function()
	local run = NORTH * 57
	local back = hits(run, run * -1)
	assert(back <= 2, `{back} hit`)
end)

test("running once the marks appear gets away from some of them", function()
	local still = hits(Vector3.zero, Vector3.zero)
	local ran = hits(Vector3.zero, Vector3.new(57, 0, 0))
	assert(ran < still, `{ran} hit, against {still} standing still`)
end)

test("the planes are over the kaiju when the bombs land and far off when called", function()
	local over = Rules.Plane(2, Vector3.zero, NORTH, 0)
	assert(math.abs(over.X) < 0.01 and math.abs(over.Z) < 0.01, "they miss it")
	local start = Rules.Plane(2, Vector3.zero, NORTH, -Rules.InboundSeconds - Rules.FallSeconds)
	assert(start.Magnitude > 1500, `only {start.Magnitude} studs off`)
end)

test("a hit throws the kaiju on along the bombers' way, whichever side it was on", function()
	for _, offset in { Vector3.new(25, 0, 0), Vector3.new(-25, 0, 0), NORTH * -30, Vector3.zero } do
		local thrown = Rules.Throw(offset, NORTH)
		local seconds = 2 * thrown.Y / 196.2
		local along = thrown:Dot(NORTH) * seconds
		local far = Vector3.new(thrown.X, 0, thrown.Z).Magnitude * seconds
		assert(along > 60 and far < 130, `{far} studs, {along} of them forwards`)
		assert(seconds > 1 and seconds < 1.8, `{seconds} seconds in the air`)
	end
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
