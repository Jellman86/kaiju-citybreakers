--!strict

-- Standalone Lune tests for what counts as a hit on a glowing spot (WeakSpotContract).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/weak_spot.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local WeakSpot = luau.load(fs.readFile("src/shared/WeakSpotContract.luau"), {
	debugName = "WeakSpotContract",
	environment = { math = math, table = table, Color3 = roblox.Color3 } :: { [string]: any },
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

local SIZE = Vector3.new(12, 12, 7.5)

test("inside a spot there is no gap, beside it there is", function()
	assert(WeakSpot.Gap(Vector3.new(5, -5, 3), SIZE) == 0, "inside")
	assert(WeakSpot.Gap(Vector3.new(10, 0, 0), SIZE) == 4, "beside")
	assert(WeakSpot.Gap(Vector3.new(9, 10, 0), SIZE) == 5, "past a corner")
end)

test("a kaiju that stands still has to be hit on the spot itself", function()
	assert(WeakSpot.Leeway(0) == 0, "leeway for nothing")
end)

test("a good shot at one walking across counts, a poor one does not", function()
	local leeway = WeakSpot.Leeway(31)
	-- Aimed at the middle, it lands as far off as the kaiju walked in 0.2 to 0.35 s.
	for _, late in { 0.2, 0.35 } do
		assert(WeakSpot.Gap(Vector3.new(31 * late, 0, 0), SIZE) <= leeway, `{late} s late`)
	end
	assert(WeakSpot.Gap(Vector3.new(20, 0, 0), SIZE) > leeway, "a shot at its arm counted")
end)

test("a charge does not make the whole body a spot", function()
	assert(WeakSpot.Leeway(500) == WeakSpot.MostLateStuds, "no limit")
end)

test("a shot at the spot as it is drawn in the middle of a smash counts", function()
	-- The deepest bend measured in Studio: 9 studs down and 3 forward at a smash.
	assert(WeakSpot.Gap(Vector3.new(4, 9, 3), SIZE) <= WeakSpot.PoseStuds)
	assert(WeakSpot.Gap(Vector3.new(18, 0, 0), SIZE) > WeakSpot.PoseStuds, "its arm counted")
end)

test("a broken spot floors a kaiju that stands, but not twice in a row", function()
	assert(WeakSpot.Floors(math.huge, true))
	assert(not WeakSpot.Floors(math.huge, false), "in the air")
	assert(not WeakSpot.Floors(WeakSpot.FallSeconds + 1, true), "just got up")
	assert(WeakSpot.Floors(WeakSpot.FallRestSeconds, true))
end)

test("it is on its feet far longer than it is down, however many are shooting", function()
	assert(WeakSpot.FallSeconds / WeakSpot.FallRestSeconds < 0.25)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
