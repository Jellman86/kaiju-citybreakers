--!strict

-- Which buildings fall over, which way, and what is under them (TimberRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/timber_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local CFrame, Vector3 = roblox.CFrame, roblox.Vector3
local v3 = Vector3.new
local TimberRules = luau.load(fs.readFile("src/shared/TimberRules.luau"), {
	debugName = "TimberRules",
	environment = {
		math = math,
		table = table,
		Vector3 = Vector3,
		CFrame = CFrame,
	} :: { [string]: any },
})() :: any
local WorldPlan = require("./support/plan")()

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

local function near(a: number, b: number): boolean
	return math.abs(a - b) < 0.01
end

test("towers go over, and huts and sheds do not", function()
	assert(TimberRules.IsTall(v3(30, 60, 30)))
	assert(not TimberRules.IsTall(v3(30, 40, 30)), "a hut")
	assert(not TimberRules.IsTall(v3(90, 60, 90)), "a hall")
	assert(not TimberRules.IsTall(v3(30, 60, 120)), "a long wall")
end)

test("every map has enough of them to learn from, and not everything is one", function()
	local tall, all = {} :: { [string]: number }, {} :: { [string]: number }
	for _, plan in WorldPlan.Get().buildings do
		local map = WorldPlan.RegionAt(plan.cframe.Position.X).id
		all[map] = (all[map] or 0) + 1
		tall[map] = (tall[map] or 0) + (if TimberRules.IsTall(plan.size) then 1 else 0)
	end
	for _, map in { "island", "deep", "moon" } do
		print(`        {map}: {tall[map]} of {all[map]}`)
		assert(tall[map] >= 25, `{map} has {tall[map]}`)
		assert(tall[map] / all[map] < 0.6, `{map} is nothing but towers`)
	end
end)

test("it falls away from the kaiju, whatever is up or down", function()
	local way = TimberRules.Way(v3(0, 90, 0), v3(100, 3, 0), v3(0, 0, 1))
	assert(way == v3(1, 0, 0), `{way}`)
	assert(TimberRules.Way(v3(0, 90, 0), v3(1, 3, 0), v3(0, 0.4, 2)) == v3(0, 0, 1), "on top")
	assert(TimberRules.Way(v3(0, 0, 0), v3(0, 0, 0), v3(0, 1, 0)).Magnitude == 1, "no way at all")
end)

test("there is always time to get out of the way", function()
	for height = 45, 260, 5 do
		local seconds = TimberRules.Seconds(height)
		assert(seconds >= 1.2 and seconds <= 3, `{height}: {seconds}`)
	end
	assert(TimberRules.Seconds(120) > TimberRules.Seconds(60), "a bigger one takes longer")
end)

test("it hangs, and then it goes", function()
	assert(near(TimberRules.Tilt(0), 0))
	assert(TimberRules.Tilt(0.5) < math.rad(16), "slow at first")
	assert(TimberRules.Tilt(1) > math.rad(80) and TimberRules.Tilt(1) < math.rad(90))
	for step = 1, 20 do
		local before = TimberRules.Tilt((step - 1) / 20)
		assert(TimberRules.Tilt(step / 20) > before, "never back up")
	end
end)

test("the roof comes down where the line ends", function()
	local base = CFrame.new(40, 10, -20) * CFrame.Angles(0, 0.7, 0)
	local size = v3(30, 90, 40)
	local way = TimberRules.Way(v3(0, 0, 0), base.Position, v3(0, 0, 1))
	local line = TimberRules.Line(base, size, way)
	assert(near(line.foot.Y, 10) and line.thick >= 30, "the foot is on the ground")
	local lying = TimberRules.Turn(line, TimberRules.Tilt(1))
	local roof = lying * v3(line.foot.X, line.foot.Y + size.Y, line.foot.Z)
	local out = (roof - line.foot):Dot(way)
	assert(out > size.Y * 0.95 and out <= size.Y, `the roof is {out} out`)
	assert(roof.Y > 10 and roof.Y < 25, `the roof is at {roof.Y}`)
	local foot = lying * line.foot
	assert((foot - line.foot).Magnitude < 0.01, "it turns about its edge")
end)

test("what is under it is hit, and what is behind or beside it is not", function()
	local line = TimberRules.Line(CFrame.new(0, 0, 0), v3(30, 100, 40), v3(0, 0, 1))
	assert(near(line.foot.Z, 20) and near(line.half, 15) and near(line.thick, 40))
	assert(TimberRules.Along(line, v3(0, 3, 70)) == 50, "in the middle of the line")
	assert(TimberRules.Along(line, v3(20, 3, 70)), "just beside the wall")
	assert(TimberRules.Along(line, v3(0, 60, 70)), "a gunship in its way")
	for name, at in
		{
			behind = v3(0, 3, -40),
			beside = v3(30, 3, 70),
			beyond = v3(0, 3, 130),
			above = v3(0, 95, 80),
			under = v3(0, -60, 70),
		}
	do
		assert(not TimberRules.Along(line, at), name)
	end
end)

test("one thing is said, and the best one", function()
	local function best(gun: number, vehicle: number, commander: number, building: number): any
		return TimberRules.Best({
			gun = gun,
			vehicle = vehicle,
			commander = commander,
			building = building,
		})
	end
	assert(best(1, 2, 1, 3) == "gun")
	assert(best(0, 2, 1, 3) == "vehicle")
	assert(best(0, 0, 1, 3) == "commander")
	assert(best(0, 0, 0, 3) == "building")
	assert(best(0, 0, 0, 0) == "" and TimberRules.Say("", 0) == "")
	assert(TimberRules.Say("gun", 1) == "CRUSHED: GUN")
	assert(TimberRules.Say("gun", 2) == "CRUSHED: 2 GUNS")
end)

-- A kaiju as it wakes is some 102 studs high (61.7 before KaijuForm.Stature) and looked at
-- from 220 studs behind and about as high as its head. The end of a tower lies 160 beyond it.
test("whoever stands behind the kaiju sees where it came down", function()
	local BEHIND, BEYOND, HEAD, EYE, HALF_WIDE = 220, 160, 102, 108, 42
	local share = (BEHIND + BEYOND) / BEHIND
	local hiddenUpTo = EYE + (HEAD - EYE) * share
	local top = TimberRules.Carries(TimberRules.Plume)
	assert(top + TimberRules.Plume.size / 2 > hiddenUpTo + 15, `{top} over {hiddenUpTo}`)
	local out = TimberRules.Carries(TimberRules.Roll)
	assert(out > HALF_WIDE * share, `{out} beside {HALF_WIDE * share}`)
	-- Not so far that a street two blocks away is in the dust.
	assert(top < 130 and out < 100)
end)

test("the one who did it feels it, on a phone too, and a bigger one more", function()
	assert(TimberRules.Thump(TimberRules.Tall) >= 0.3, "phones start at 0.3 (Rumble)")
	assert(TimberRules.Thump(120) > TimberRules.Thump(60))
	assert(TimberRules.Thump(400) < 1, "less than a city")
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
