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

test("the fewer commanders, the more help, and none for three or against the computer", function()
	local one, two = CityHelp.For(1, true), CityHelp.For(2, true)
	assert(one and two, "help for one and for two")
	assert(one.UnitSeconds < two.UnitSeconds and one.GunSeconds < two.GunSeconds, "sooner")
	assert(one.PlateShare / one.PlateSeconds > two.PlateShare / two.PlateSeconds, "plates")
	assert(one.Armour < two.Armour and two.Armour < 1, "harder to break")
	for commanders = 0, 5 do
		assert(CityHelp.For(commanders, false) == nil, "the computer's kaiju")
		assert(commanders == 1 or commanders == 2 or CityHelp.For(commanders, true) == nil, "many")
	end
end)

test("the kaiju is never softer for it", function()
	for commanders = 1, 2 do
		assert(CityHelp.For(commanders, true).KaijuHealth >= 1, `{commanders}`)
	end
end)

test("crews do not undo a siege: a whole building takes them minutes", function()
	for commanders = 1, 2 do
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

print(`city_help: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
