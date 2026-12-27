--!strict

-- A kaiju's own roar: what is in its reach, when it is a victory roar, and when the
-- computer's kaiju lets one out.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/roar_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local RoarRules = luau.load(fs.readFile("src/shared/RoarRules.luau"), {
	debugName = "RoarRules",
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

test("a roar soon after something went down is a victory", function()
	assert(RoarRules.IsVictory(100, 100) and RoarRules.IsVictory(100, 104))
	assert(not RoarRules.IsVictory(100, 104.1))
	assert(not RoarRules.IsVictory(-math.huge, 5), "nothing has gone down yet")
end)

test("reach is measured along the ground, so what flies hears it too", function()
	local from = Vector3.new(10, 20, 30)
	assert(RoarRules.IsInReach(from, from + Vector3.new(169, 120, 0), RoarRules.Reach))
	assert(not RoarRules.IsInReach(from, from + Vector3.new(0, 0, 171), RoarRules.Reach))
end)

test("whoever flinches backs straight off, and never up or down", function()
	local from, at = Vector3.new(0, 50, 0), Vector3.new(30, 4, 40)
	local back = RoarRules.BackTo(from, at)
	assert(back.Y == at.Y)
	assert(math.abs((back - at).Magnitude - RoarRules.BackOff) < 0.01)
	assert((back - from).Magnitude > (at - from).Magnitude)
	-- Right underneath it there is no way that is away.
	local under = RoarRules.BackTo(from, from)
	assert(under.X == under.X and (under - from).Magnitude > 1)
end)

test("a car goes up once and is back where it was", function()
	assert(RoarRules.HopAt(0, 1) == 0)
	local top = RoarRules.HopAt(RoarRules.HopSeconds / 2, 1)
	assert(math.abs(top - RoarRules.HopHeight) < 0.01)
	assert(RoarRules.HopAt(RoarRules.HopSeconds / 2, 0.5) < top)
	assert(RoarRules.HopAt(RoarRules.HopSeconds, 1) == nil)
	assert(RoarRules.HopAt(-0.1, 1) == 0, "it waits on the street until the roar gets there")
end)

test("the computer's roars once at each city it comes to", function()
	local temper = RoarRules.NewTemper()
	RoarRules.Look(temper, "A", 2000, 340, 10)
	assert(not RoarRules.LetOut(temper, true, 10), "too far away to see")
	RoarRules.Look(temper, "A", 500, 340, 20)
	assert(RoarRules.LetOut(temper, true, 20))
	RoarRules.Look(temper, "A", 400, 340, 100)
	assert(not RoarRules.LetOut(temper, true, 100), "it knows this one")
	RoarRules.Look(temper, "B", 400, 340, 100)
	assert(RoarRules.LetOut(temper, true, 100))
end)

test("it waits until it has its hands free, and not for long", function()
	local temper = RoarRules.NewTemper()
	RoarRules.Want(temper, "Won", 50)
	assert(not RoarRules.LetOut(temper, false, 51))
	assert(RoarRules.LetOut(temper, true, 53))
	RoarRules.Want(temper, "Won", 200)
	assert(not RoarRules.LetOut(temper, false, 203))
	assert(not RoarRules.LetOut(temper, true, 205), "that is an old story by now")
	assert(not RoarRules.LetOut(temper, true, 206))
end)

test("never more than once in forty seconds, whatever happens", function()
	local temper = RoarRules.NewTemper()
	local last, count = -math.huge, 0
	for tick = 0, 6000 do
		local now = tick / 10
		RoarRules.Look(temper, `city{tick % 7}`, 0, 340, now)
		RoarRules.Want(temper, if tick % 2 == 0 then "Won" else "Back", now)
		if RoarRules.LetOut(temper, tick % 3 == 0, now) then
			assert(now - last >= RoarRules.AiRestSeconds - 1e-6, `{now - last}`)
			last = now
			count += 1
		end
	end
	assert(count > 10, `only {count} in ten minutes`)
end)

test("it is no substitute for an attack", function()
	assert(RoarRules.FlinchSeconds < RoarRules.CooldownSeconds / 4)
	assert(RoarRules.PackSeconds < RoarRules.CooldownSeconds / 2)
	assert(RoarRules.PackPace > 1 and RoarRules.PackPace < 1.6)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
