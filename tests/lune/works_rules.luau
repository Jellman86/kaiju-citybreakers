--!strict

-- Standalone Lune tests for the line that builds units in a factory (WorksRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/works_rules.luau

local process = require("@lune/process")
local Rules = require("../../src/shared/WorksRules")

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

local UNITS = { "Scout", "Tank", "Gunship", "SiegeTank" }

test("a better unit takes longer, a better factory less, and nobody waits long", function()
	for tier = 1, 3 do
		local before = 0
		for _, unit in UNITS do
			local seconds = Rules.Seconds(unit, tier)
			assert(seconds > before and seconds >= 2 and seconds <= 11, `{unit} {tier}: {seconds}`)
			assert(tier == 1 or seconds < Rules.Seconds(unit, tier - 1))
			before = seconds
		end
	end
end)

test("the press comes down three times and the body is taller after each", function()
	local hits, wasDown, before = 0, false, 0
	for step = 0, 1000 do
		local done = step / 1000
		local ram = Rules.Ram(done)
		assert(ram >= 0 and ram <= 1.0001, ram)
		if ram > 0.95 and not wasDown then
			hits += 1
		end
		wasDown = ram > 0.95 or (wasDown and ram > 0.2)
		local height = Rules.Height(done)
		assert(height >= before and height <= 1.0001)
		before = height
	end
	assert(hits == Rules.Stamps, hits)
	assert(math.abs(before - 1) < 1e-6)
	assert(Rules.Height(0) < 0.2)
end)

test("it grows only under the ram", function()
	local before = Rules.Stamped(0)
	for step = 1, 3000 do
		local done = step / 3000
		local now = Rules.Stamped(done)
		if now > before then
			local down = math.max(Rules.Ram(done - 0.004), Rules.Ram(done), Rules.Ram(done + 0.004))
			assert(down > 0.6, `{done}: {down}`)
		end
		before = now
	end
end)

test("it stays under the press until it is stamped and is at the end when it is done", function()
	local before = 0
	for step = 0, 1000 do
		local done = step / 1000
		local along = Rules.Along(done)
		assert(along >= before - 1e-6 and along <= 1)
		if done < Rules.StampedAt then
			assert(along == 0)
		end
		before = along
	end
	assert(Rules.Along(Rules.DoneAt) == 1 and Rules.Out(Rules.DoneAt) == 0 and Rules.Out(1) == 1)
end)

test("every piece is on before it leaves", function()
	for count = 1, 7 do
		for index = 1, count do
			assert(Rules.Fitted(Rules.StampedAt, index, count) == 0)
			assert(Rules.Fitted(Rules.DoneAt, index, count) == 1, `{index} of {count}`)
		end
	end
end)

test("the arm bends so that its torch is where it should be", function()
	for ahead = 6, 18, 2 do
		for up = -4, 10, 2 do
			local lean, climb = Rules.Bend(ahead, up)
			local rest = climb - Rules.TorchDroop
			local x = Rules.UpperArm * math.sin(lean) + Rules.ForeArm * math.cos(rest)
			local y = Rules.UpperArm * math.cos(lean) + Rules.ForeArm * math.sin(rest)
			assert(math.abs(x - ahead) < 0.01 and math.abs(y - up) < 0.01, `{ahead},{up}: {x},{y}`)
			-- The elbow is above both ends, never through the floor.
			assert(Rules.UpperArm * math.cos(lean) > -1, lean)
		end
	end
	local lean, climb = Rules.Bend(60, 0)
	assert(lean == lean and climb == climb, "out of reach it is not a number")
end)

test("whoever waits for theirs is on the list, and nobody else", function()
	assert(Rules.RiderList({}) == nil)
	local list = Rules.RiderList({ 812, 81, -2 })
	assert(Rules.IsRider(list, 812) and Rules.IsRider(list, 81) and Rules.IsRider(list, -2))
	assert(
		not Rules.IsRider(list, 8) and not Rules.IsRider(list, 12) and not Rules.IsRider(list, 2)
	)
	assert(not Rules.IsRider(nil, 81))
	assert(list == Rules.RiderList({ -2, 81, 812 }), "the order changes the attribute")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
