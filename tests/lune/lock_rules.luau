--!strict

-- What the sights take hold of, who gets which rock, and what a rock can still follow.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/lock_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local LockRules = luau.load(fs.readFile("src/shared/LockRules.luau"), {
	debugName = "LockRules",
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

local v3 = Vector3.new
local function seen(degrees: number, more: { [string]: any }?): any
	local made: { [string]: any } = {
		angle = math.rad(degrees),
		distance = 200,
		range = 420,
		flies = true,
		crewed = false,
		held = false,
	}
	for key, value in more or {} do
		made[key] = value
	end
	return made
end

test("rocks find gunships over most of the view, and tanks only under the sights", function()
	assert(LockRules.Score("Rocks", seen(18)))
	assert(not LockRules.Score("Rocks", seen(24)))
	assert(LockRules.Score("Stars", seen(24)), "stars look wider")
	assert(LockRules.Score("Rocks", seen(4, { flies = false })))
	assert(not LockRules.Score("Rocks", seen(8, { flies = false })))
	assert(not LockRules.Score("Rocks", seen(2, { distance = 430 })), "out of range")
	assert(not LockRules.Score("Rocks", seen(0 / 0)), "no direction at all")
end)

test("the beam takes hold of less than the rocks do", function()
	assert(LockRules.Score("Beam", seen(11)))
	assert(not LockRules.Score("Beam", seen(15)))
	assert(LockRules.Weapons.Beam.most == 1 and LockRules.Weapons.Throw.most == 1)
	assert(LockRules.Weapons.Rocks.most >= 3)
end)

test("anything that flies comes before anything that does not", function()
	local far = LockRules.Score("Rocks", seen(21, { distance = 415 }))
	local near = LockRules.Score("Rocks", seen(0, { flies = false, distance = 40, crewed = true }))
	assert(far < near)
end)

test("what is held is not let go of at the edge", function()
	assert(not LockRules.Score("Rocks", seen(23)))
	assert(LockRules.Score("Rocks", seen(23, { held = true })))
	assert(LockRules.Score("Rocks", seen(10, { held = true })) < LockRules.Score("Rocks", seen(10)))
end)

test("the rocks are shared out, two each, and the rest go to the sights", function()
	local thrown: { [string]: number } = {}
	local order = {}
	for index = 1, 9 do
		local lock = LockRules.Next({ "a", "b", "c" }, thrown)
		order[index] = lock or "-"
		if lock then
			thrown[lock] = (thrown[lock] or 0) + 1
		end
	end
	assert(table.concat(order) == "abcabc---", table.concat(order))
	-- One that comes into view halfway has its own share.
	assert(LockRules.Next({ "a", "d" }, thrown) == "d")
	assert(LockRules.Next({}, {}) == nil)
end)

test("nothing is thrown over the shoulder", function()
	local hands, aim = v3(0, 40, 0), v3(0, 40, -300)
	assert(LockRules.IsAhead(hands, aim, v3(100, 140, -200)))
	assert(not LockRules.IsAhead(hands, aim, v3(0, 80, 200)))
	assert(not LockRules.IsAhead(hands, aim, v3(200, 80, 20)))
	-- Right overhead there is no forwards.
	assert(LockRules.IsAhead(hands, aim, v3(0, 140, 10)))
end)

local BEND = LockRules.Weapons.Rocks.bend

test("whoever flies straight on is hit, and whoever turns hard from far off is not", function()
	local lead, landing = v3(60, 0, 0), v3(400, 90, 0)
	local function endsUp(target: any): any
		return landing + LockRules.Follow(landing, lead, target, 0, 1, BEND)
	end
	assert((endsUp(landing) - landing).Magnitude < 0.01)
	local swerved = landing + v3(0, 0, 40)
	assert((endsUp(swerved) - swerved).Magnitude < 0.01, "a small turn changes nothing")
	-- Two seconds of flying back the way it came.
	local turned = landing - lead * 4
	assert((endsUp(turned) - turned).Magnitude > 100, "it cannot be dodged")
	assert((endsUp(turned) - landing).Magnitude <= BEND + 0.01)
end)

test("on its way a rock does not jump about", function()
	local lead, landing = v3(60, 0, 0), v3(400, 90, 0)
	local seconds = 2
	local last = v3(0, 0, 0)
	for step = 0, 40 do
		local share = step / 40
		local left = seconds * (1 - share)
		-- Flying on, and weaving as it goes.
		local target = landing - lead * left + v3(0, math.sin(share * 9) * 12, 0)
		local off = LockRules.Follow(landing, lead, target, left, share, BEND)
		assert((off - last).Magnitude < 4, `at {share}`)
		last = off
	end
	assert(LockRules.Follow(landing, lead, v3(0, 0, 0), seconds, 0, BEND).Magnitude == 0)
end)

test("the locked beam lets a gunship that crosses close by at full speed get away", function()
	-- Fifty-six studs a second, half as fast again with a player in it (UnitContract, Config).
	local speed = 56 * 1.5
	assert(math.deg(speed / 150) > LockRules.BeamChaseDegrees, "close")
	assert(math.deg(speed / 260) < LockRules.BeamChaseDegrees, "far off")
	assert(LockRules.BeamChaseDegrees < 62, "slower than by hand")
end)

test("a city's own aircraft do not get away from anything", function()
	-- AirWing: the fastest of them, going by overhead.
	assert(math.deg(135 / 100) < LockRules.BeamChaseJetDegrees, "the beam keeps up")
	assert(LockRules.JetFrailty * 0.5 >= 1, "one good hit is enough (Config.FlierHitShare)")
	-- It turns as hard as it can for as long as a star takes to come from far off.
	local seconds, turn = 480 / 330, math.rad(70)
	local lead = v3(0, 0, 135)
	local at, heading = v3(400, 90, 0), 0
	for _ = 1, 60 do
		heading += turn * seconds / 60
		at += v3(math.sin(heading), 0, math.cos(heading)) * 135 * seconds / 60
	end
	local landing = v3(400, 90, 0) + lead * seconds
	local off = LockRules.Follow(landing, lead, at, 0, 1, LockRules.Weapons.Stars.bend)
	assert((landing + off - at).Magnitude < 1, "a star keeps up")
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
