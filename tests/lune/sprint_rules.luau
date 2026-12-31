--!strict

-- Run via: lune run tests/lune/sprint_rules.luau
local process = require("@lune/process")
local SprintRules = require("../../src/shared/SprintRules")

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

local function ask(changes: { [string]: any }?): SprintRules.Ask
	local base =
		{ stick = 1, held = false, touch = false, busy = false, dt = 0.1 } :: { [string]: any }
	for key, value in changes or {} do
		base[key] = value
	end
	return base :: any
end

test("a run is quicker than a walk and slower than any kaiju", function()
	assert(SprintRules.Speed > 16 * 1.5 and SprintRules.Speed < 31)
end)

test("holding the key runs, and letting go walks", function()
	local state = SprintRules.New()
	assert(SprintRules.Step(state, ask({ held = true })))
	assert(not SprintRules.Step(state, ask()))
end)

test("one press of the stick runs until the stick is let off", function()
	local state = SprintRules.New()
	assert(not SprintRules.Step(state, ask()))
	SprintRules.Press(state)
	assert(SprintRules.Step(state, ask()) and SprintRules.Step(state, ask({ stick = 0.7 })))
	assert(not SprintRules.Step(state, ask({ stick = 0.1 })))
	assert(not SprintRules.Step(state, ask()), "it has to be pressed again")
end)

test("a press just before the push counts, and one long before does not", function()
	local state = SprintRules.New()
	SprintRules.Press(state)
	assert(not SprintRules.Step(state, ask({ stick = 0 })), "nobody runs on the spot")
	assert(SprintRules.Step(state, ask()))
	assert(not SprintRules.Step(state, ask({ stick = 0 })))
	assert(not SprintRules.Step(state, ask()), "letting go still ends a run")
	SprintRules.Press(state)
	for _ = 1, 6 do
		SprintRules.Step(state, ask({ stick = 0 }))
	end
	assert(not SprintRules.Step(state, ask()))
end)

test("pressing it again goes back to a walk", function()
	local state = SprintRules.New()
	SprintRules.Press(state)
	SprintRules.Press(state)
	assert(not SprintRules.Step(state, ask()))
end)

test("shooting pauses a run and does not end it", function()
	local state = SprintRules.New()
	SprintRules.Press(state)
	assert(not SprintRules.Step(state, ask({ busy = true })))
	assert(SprintRules.Step(state, ask()))
end)

test("a thumb pushed right over runs after a moment", function()
	local state = SprintRules.New()
	assert(not SprintRules.Step(state, ask({ touch = true })))
	for _ = 1, 6 do
		SprintRules.Step(state, ask({ touch = true }))
	end
	assert(SprintRules.Step(state, ask({ touch = true })))
	assert(not SprintRules.Step(state, ask({ touch = true, stick = 0 })))
	for _ = 1, 20 do
		assert(not SprintRules.Step(state, ask({ touch = true, stick = 0.8 })), "only a full push")
	end
end)

test("a keyboard always pushes all the way, and that alone is a walk", function()
	local state = SprintRules.New()
	for _ = 1, 30 do
		assert(not SprintRules.Step(state, ask()))
	end
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
