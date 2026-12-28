--!strict

-- Standalone Lune tests for how much is drawn on a slow device (QualityRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/quality_rules.luau

local process = require("@lune/process")
local QualityRules = require("../../src/shared/QualityRules")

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

-- Runs at `rate(state)` frames a second for `seconds`.
local function run(
	state: QualityRules.State,
	seconds: number,
	rate: (QualityRules.State) -> number,
	isSettled: boolean?
)
	local left = seconds
	while left > 0 do
		local dt = 1 / rate(state)
		QualityRules.Step(state, dt, isSettled ~= false)
		left -= dt
	end
end

local function at(rate: number): (QualityRules.State) -> number
	return function()
		return rate
	end
end

test("a smooth device draws more and stops at its most", function()
	local state = QualityRules.New(1, 1.2)
	run(state, 5, at(60))
	assert(state.quality == 1, "it waits a while first")
	run(state, 60, at(60))
	assert(state.quality == 1.2, `reached {state.quality}`)
	assert(state.hasShadows)
end)

test("50 frames a second gives up a little and no more", function()
	local state = QualityRules.New(1, 1)
	run(state, 10, at(50))
	assert(state.quality < 0.8 and state.quality > 0.65, `{state.quality}`)
	run(state, 120, at(50))
	assert(state.quality > 0.65, `{state.quality}`)
	assert(state.hasShadows)
end)

test("a struggling device draws less within a few seconds", function()
	local state = QualityRules.New(1, 1)
	run(state, 8, at(28))
	assert(state.quality < 0.55, `{state.quality}`)
	run(state, 60, at(28))
	assert(state.quality == QualityRules.Least, "and never less than the least")
end)

test("one long frame is not a slow device", function()
	local state = QualityRules.New(1, 1)
	run(state, 5, at(60))
	QualityRules.Step(state, 3, true)
	run(state, 5, at(60))
	assert(state.quality > 0.95, `{state.quality}`)
end)

test("shadows go last, and not while the map is still going up", function()
	local state = QualityRules.New(1, 1)
	run(state, 60, at(30), false)
	assert(state.hasShadows, "not yet")
	assert(state.quality == QualityRules.LeastUneven, `{state.quality} while it loads`)
	run(state, 10, at(30))
	assert(not state.hasShadows, "now they do")
end)

test("a hitch now and then does not keep the picture poor", function()
	for _, every in { 3, 5, 15 } do
		local state = QualityRules.New(1, 1)
		run(state, 20, at(28))
		assert(state.quality < 0.5, `{state.quality}`)
		for _ = 1, 150 / every do
			run(state, every, at(60))
			QualityRules.Step(state, 0.05, true)
		end
		assert(state.quality > 0.95, `one every {every} s: {state.quality}`)
	end
end)

test("a map going up is not blamed on the shadows having gone", function()
	local state = QualityRules.New(1, 1)
	run(state, 20, function(now)
		return if now.hasShadows then 36 else 60
	end)
	assert(not state.hasShadows)
	run(state, 15, at(30), false)
	run(state, 30, at(60))
	assert(not state.hasShadows and not state.needsShadows, "they stay off")
end)

test("a device that only copes without shadows settles without them", function()
	local state = QualityRules.New(1, 1)
	local changes, had = 0, true
	for _ = 1, 900 do
		run(state, 1, function(now)
			return if now.hasShadows then 36 else 60
		end)
		if state.hasShadows ~= had then
			had = state.hasShadows
			changes += 1
		end
	end
	assert(not state.hasShadows, "without them at the end")
	assert(changes == 3, `off, one more try, off again: {changes}`)
	-- The second time it had to fall a long way first, and climb again afterwards.
	assert(state.quality > 0.9, `{state.quality}`)
end)

test("where something else is the matter the shadows come back and stay", function()
	local state = QualityRules.New(1, 1)
	local changes, had = 0, true
	for _ = 1, 400 do
		run(state, 1, at(33))
		if state.hasShadows ~= had then
			had = state.hasShadows
			changes += 1
		end
	end
	assert(state.hasShadows and changes == 2, `{changes} changes`)
end)

test("it does not swing up and down where more is too much", function()
	-- 60 up to 0.8, and too slow above it.
	local state = QualityRules.New(1, 1)
	local least, turns, isRising = 1, 0, false
	local last = state.quality
	for _ = 1, 600 do
		run(state, 1, function(now)
			return if now.quality > 0.8 then 48 else 60
		end)
		local rises = state.quality > last + 1e-6
		if rises ~= isRising and math.abs(state.quality - last) > 1e-6 then
			isRising = rises
			turns += 1
		end
		last = state.quality
		least = math.min(least, state.quality)
	end
	assert(least > 0.7, `fell to {least}`)
	assert(turns < 24, `turned {turns} times in ten minutes`)
	assert(state.hasShadows)
end)

test("cars and trees lose their shadows from far to near", function()
	assert(QualityRules.PropShadowReach(1.2) == 180)
	assert(QualityRules.PropShadowReach(0.9) == 180)
	assert(math.abs(QualityRules.PropShadowReach(0.7) - 90) < 1e-6)
	assert(QualityRules.PropShadowReach(0.45) == 0)
end)

print(`QualityRules: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
