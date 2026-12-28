--!strict

-- What an area attack catches out of the air (AirReach, and the heights in Config).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/air_reach.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local function load(path: string): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = setmetatable({ Vector3 = Vector3, CFrame = CFrame }, { __index = _G }) :: any,
	})() :: any
end
local AirReach = load("src/shared/AirReach.luau")
local config = load("src/shared/Config.luau")
local combat = config.Combat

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

local v3 = Vector3.new
-- A kaiju's middle is about this far off the ground, and a commander can fly a gunship
-- this high over a street (VehicleDrive).
local MIDDLE, CEILING = 30, config.Factories.GunshipPlayerCeiling
local center = v3(500, MIDDLE, -200)

test("a ring catches a gunship at any height a commander can fly over a street", function()
	local overhead = CEILING - MIDDLE
	for name, reach in
		{
			clap = AirReach.Ring(center, combat.ClapRadius, combat.ClapAirReach),
			-- A quake starts at the soles, more or less.
			quake = AirReach.Ring(center - v3(0, 20, 0), 104, combat.QuakeAirReach),
			whirlpool = AirReach.Ring(
				center - v3(0, MIDDLE, 0),
				combat.WhirlpoolBurstRadius,
				combat.WhirlpoolAirReach
			),
		}
	do
		assert(reach(center), `{name}: right on it`)
		assert(reach(center + v3(0, overhead, 0)), `{name}: straight above`)
		assert(reach(center + v3(40, overhead, 0)), `{name}: above, to one side`)
		assert(not reach(center + v3(0, CEILING + 40, 0)), `{name}: no limit above`)
	end
end)

test("the ring is as wide up there as on the ground", function()
	local reach = AirReach.Ring(center, 96, 125)
	assert(reach(center + v3(96, 80, 0)), "at the edge")
	assert(not reach(center + v3(96 + AirReach.Pad + 1, 80, 0)), "past the edge")
	assert(not reach(center + v3(80, 80, 80)), "outside, across the corner")
end)

test("a smash catches what hovers by its head, in front of it only", function()
	local facing = CFrame.lookAt(center, center + v3(1, 0, 0)) * CFrame.new(0, 0, -32)
	local reach = AirReach.Box(facing, v3(75, 60, 65), combat.SmashAirReach)
	assert(reach(center + v3(32, 50, 0)), "above the fists")
	assert(not reach(center + v3(32, 70, 0)), "too high")
	assert(not reach(center + v3(-30, 40, 0)), "behind it")
	assert(not reach(center + v3(32, 40, 60)), "to one side")
end)

test("specials take two, smashes three", function()
	for _, name in { "ChargeFlierShare", "WhirlpoolFlierShare" } do
		assert(combat[name] * 2 >= 1 and combat[name] < 1, name)
	end
	assert(combat.SmashFlierShare * 3 >= 1 and combat.SmashFlierShare * 2 < 1, "smash")
	-- Even with the upgrade against vehicles, nothing downs a whole gunship in one.
	local worst = math.max(
		combat.ChargeFlierShare,
		combat.WhirlpoolFlierShare,
		combat.ClapFlierShare,
		combat.SmashFlierShare,
		combat.SmashFlierShare + combat.ShockFlierShare,
		combat.QuakeFlierShares[1]
	)
	assert(worst * combat.FlierPulseScale < 1, "one blow is never the end of one")
	assert(#combat.QuakeFlierShares == #combat.QuakeRings, "a share for every ring")
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
