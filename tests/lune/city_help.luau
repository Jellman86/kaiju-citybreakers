--!strict

-- What a city does for its commanders against a person's kaiju (CityHelp), and how the
-- computer's cities get better against a lone one (CityGrowth).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/city_help.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local function load(name: string): any
	return luau.load(fs.readFile(`src/shared/{name}.luau`), { debugName = name })()
end
local CityGrowth, CityHelp = load("CityGrowth"), load("CityHelp")
local SoloTuning, UnitContract = load("SoloTuning"), load("UnitContract")
local CoreShield, HeartRules = load("CoreShield"), load("HeartRules")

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

test("the fewer commanders, the more help, and none against the computer", function()
	for commanders = 1, 4 do
		local help, more = CityHelp.For(commanders, true), CityHelp.For(commanders + 1, true)
		assert(help and help.CrateTiers == 1, `{commanders}: parts in every crate`)
		assert(CityHelp.For(commanders, false) == nil, "the computer's kaiju")
		if more then
			local plates = help.PlateShare / help.PlateSeconds
			assert(help.UnitSeconds < more.UnitSeconds, `{commanders}: units`)
			assert(help.GunSeconds < more.GunSeconds, `{commanders}: guns`)
			assert(plates >= more.PlateShare / more.PlateSeconds, `{commanders}: plates`)
			assert(help.Armour < more.Armour, `{commanders}: harder to break`)
		end
	end
	assert(CityHelp.For(0, true) == nil and CityHelp.For(5, true) == nil, "nobody, too many")
end)

test(
	"a fist on a core counts for more the more commanders there are, and never for nothing",
	function()
		local before = 0
		for commanders = 1, 4 do
			local help = CityHelp.For(commanders, true)
			local share = CoreShield.DamageShare(commanders, commanders)
				* (if help then help.Armour else 1)
			assert(share > before, `{commanders}: {share}`)
			before = share
			-- What is not a fist, on a core of 170, by somebody who lands about four and a half
			-- points of it a second (tools/balance/cores.luau): under a minute and a half to the heart.
			local seconds = 170 * (1 - HeartRules.Share) / (4.6 * CoreShield.OtherShare(share))
			assert(seconds < 90, `{commanders}: {seconds}`)
		end
	end
)

test("the kaiju is never softer for it, nor for having more of them to face", function()
	local before = 1
	for commanders = 1, 4 do
		local health = CityHelp.For(commanders, true).KaijuHealth
		assert(health >= before, `{commanders}`)
		before = health
	end
end)

test("crews do not undo a siege: a whole building takes them minutes", function()
	for commanders = 1, 4 do
		local help = CityHelp.For(commanders, true)
		assert(help.PlateSeconds / help.PlateShare >= 180, `{commanders}`)
		assert(help.GunShare <= 0.5, "a gun is not as good as new at once")
	end
end)

test("there is always a place left in the squad for something they want themselves", function()
	for tier, capacity in UnitContract.Capacity do
		local units = 0
		while CityHelp.HasRoom(units, capacity) do
			units += 1
		end
		assert(units == capacity - 1 and units >= 2, `tier {tier}: {units}`)
	end
end)

test("the news of a unit reads back as it was written", function()
	for _, unitId in UnitContract.Shelf do
		local id, at = CityHelp.ReadSent(CityHelp.Sent(unitId, 1798329323.25))
		assert(id == unitId and at == 1798329323.25, unitId)
	end
	for _, rubbish in { nil :: any, 4, "", "Tank", "|", "Tank|x" } do
		assert(CityHelp.ReadSent(rubbish) == nil, tostring(rubbish))
	end
end)

test("the computer's cities wait, then get better one step at a time", function()
	for level = SoloTuning.Easiest, SoloTuning.Hardest do
		local pace = SoloTuning.CityPace(level)
		assert(CityGrowth.Steps(CityGrowth.From - 1, pace) == 0, "not yet")
		assert(CityGrowth.Room(CityGrowth.RoomFrom - 1, pace) == 0, "no room yet")
		local before = 0
		for seconds = 0, 1500 do
			local steps = CityGrowth.Steps(seconds, pace)
			assert(steps == before or steps == before + 1, `{level}, {seconds}`)
			before = steps
			assert(CityGrowth.Room(seconds, pace) <= CityGrowth.RoomMost, "room")
		end
	end
end)

test("and sooner for a kaiju that keeps winning", function()
	for level = SoloTuning.First, SoloTuning.Hardest - 1 do
		assert(
			CityGrowth.Steps(600, SoloTuning.CityPace(level + 1))
				> CityGrowth.Steps(600, SoloTuning.CityPace(level)),
			`{level}`
		)
	end
end)

test("a city that falls is a warning to the next, once", function()
	local pace = SoloTuning.CityPace(SoloTuning.First)
	local fall = CityGrowth.AfterFall
	assert(fall.Steps >= 1 and fall.Room >= 1, "a warning")
	for _, seconds in { 0, 200, 400, 900 } do
		local steps, room = CityGrowth.Steps(seconds, pace), CityGrowth.Room(seconds, pace)
		assert(CityGrowth.Steps(seconds, pace, 0) == steps, "none has fallen")
		assert(CityGrowth.Steps(seconds, pace, 1) == steps + fall.Steps, `{seconds}: guns`)
		assert(CityGrowth.Room(seconds, pace, 1) == room + fall.Room, `{seconds}: room`)
		assert(CityGrowth.Steps(seconds, pace, 2) == steps + fall.Steps, "the last has its own")
	end
	assert(CityGrowth.Steps(900, 0, 1) == 0 and CityGrowth.Room(900, 0, 1) == 0, "spared")
end)

print(`city_help: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
