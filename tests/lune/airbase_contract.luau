--!strict

-- How long an airbase takes to take, and from where.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/airbase_contract.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local AirbaseContract = luau.load(fs.readFile("src/shared/AirbaseContract.luau"), {
	debugName = "AirbaseContract",
	environment = setmetatable({ Vector3 = Vector3 }, { __index = _G }) :: any,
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

test("it is taken after its time in the ring, and not before", function()
	local progress, seconds = 0, 0
	while progress < 1 do
		progress = AirbaseContract.Take(progress, true, 0.05)
		seconds += 0.05
		assert(seconds < 60, "never")
	end
	assert(math.abs(seconds - AirbaseContract.Seconds) < 0.11, `{seconds} seconds`)
end)

test("whoever steps out loses what they had, and never more than that", function()
	local half = AirbaseContract.Take(0, true, AirbaseContract.Seconds / 2)
	assert(math.abs(half - 0.5) < 0.001, `{half}`)
	assert(AirbaseContract.Take(half, false, 1) < half, "it stays")
	assert(AirbaseContract.Take(half, false, 100) == 0, "below nothing")
	assert(AirbaseContract.Take(half, true, 100) == 1, "above all of it")
end)

test("the ring is round, and nobody takes it from high up", function()
	local r = AirbaseContract.Radius
	assert(AirbaseContract.IsInRing(Vector3.new(r - 1, 3, 0)), "not at its edge")
	assert(not AirbaseContract.IsInRing(Vector3.new(r - 1, 3, r - 1)), "in a corner")
	assert(not AirbaseContract.IsInRing(Vector3.new(0, 60, 0)), "from the air")
end)

print(`airbase_contract: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
