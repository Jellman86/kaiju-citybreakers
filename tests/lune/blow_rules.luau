--!strict

-- The row of three blows, the slam out of a jump, and running into things.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/blow_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local function load(path: string): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = setmetatable({ Vector3 = Vector3 }, { __index = _G }) :: any,
	})()
end
local BlowRules = load("src/shared/BlowRules.luau")
local ShoveRules = load("src/shared/ShoveRules.luau")
local LeapRules = load("src/shared/LeapRules.luau")
local combat = load("src/shared/Config.luau").Combat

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

test("one fist, the other, both, and round again", function()
	local chain, blow = BlowRules.New(), nil
	local seen = {}
	for index = 1, 7 do
		chain, blow = BlowRules.Next(chain, index * combat.BasicAttackCooldownSeconds)
		table.insert(seen, blow)
	end
	assert(
		table.concat(seen, " ") == "Right Left Finish Right Left Finish Right",
		table.concat(seen, " ")
	)
end)

test("a pause starts it again, and the server is no stricter than the device", function()
	local chain = BlowRules.Next(BlowRules.New(), 10)
	local late = 10 + BlowRules.ChainSeconds + 0.2
	assert(select(2, BlowRules.Next(chain, late)) == "Right")
	assert(select(2, BlowRules.Next(chain, late, BlowRules.ChainGrace)) == "Left")
	assert(BlowRules.ChainSeconds > combat.BasicAttackCooldownSeconds * 1.6, "time to walk on")
end)

test("a row of three is worth more than three, but not twice as much", function()
	local whole = 2 + BlowRules.Finish.Times
	local share = whole
		/ 3
		* (3 * combat.BasicAttackCooldownSeconds)
		/ (3 * combat.BasicAttackCooldownSeconds + BlowRules.Finish.RestSeconds)
	assert(share > 1.15 and share < 1.6, share)
end)

test("only what the three blows are called is a blow", function()
	assert(BlowRules.IsBlow("Finish") and not BlowRules.IsBlow("Slam") and not BlowRules.IsBlow(3))
end)

test("a jump is high enough to slam out of, on the island and on the moon", function()
	for _, gravity in { 196.2, 60 } do
		assert(LeapRules.HeightIn(gravity) > BlowRules.Slam.LeastRise * 1.5)
		assert(BlowRules.Slam.DiveSpeed > LeapRules.Speed(gravity) * 1.3, "faster than it went up")
	end
	assert(BlowRules.Slam.Clearance < BlowRules.Slam.LeastRise)
end)

test("a slam is a street, not a district: weaker and shorter than the quake", function()
	local slam, quake = BlowRules.Slam.Ring, combat.QuakeRings
	assert(slam.radius < quake[2].radius)
	assert(BlowRules.Slam.CooldownSeconds < combat.QuakeCooldownSeconds / 2)
	assert(ShoveRules.Radius("Slam") < ShoveRules.Radius("Quake"))
	assert(ShoveRules.Radius("Slam") > slam.radius)
	assert(slam.humanDamage + ShoveRules.Damage < 60, "a commander lives through one")
	assert(ShoveRules.Stun("Slam") / BlowRules.Slam.CooldownSeconds < 0.25, "no endless daze")
	assert(ShoveRules.Stun("Quake") > ShoveRules.Stun("Slam"))
end)

test("running, it hits what is in front and sends it on and to its own side", function()
	local way = Vector3.new(0, 0, -1)
	local right = BlowRules.Rammed(Vector3.new(6, 3, -14), way, 1)
	assert(right and right.X > 0.2 and right.Z < -0.5, tostring(right))
	local left = BlowRules.Rammed(Vector3.new(-6, 3, -14), way, 1)
	assert(left and left.X < -0.2)
	assert(math.abs(left.Magnitude - 1) < 0.001 and left.Y == 0)
	assert(BlowRules.Rammed(Vector3.new(0, 0, -10), way, 1), "right in the middle too")
end)

test("what is behind it, beside it or further on is left alone", function()
	local way = Vector3.new(0, 0, -1)
	assert(not BlowRules.Rammed(Vector3.new(0, 0, 12), way, 1))
	assert(not BlowRules.Rammed(Vector3.new(24, 0, -5), way, 1))
	assert(not BlowRules.Rammed(Vector3.new(0, 0, -30), way, 1))
	assert(BlowRules.Rammed(Vector3.new(0, 0, -30), way, 1.65), "a bigger one reaches further")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
