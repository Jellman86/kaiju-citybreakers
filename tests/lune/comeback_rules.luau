--!strict

-- Run via: lune run tests/lune/comeback_rules.luau
local process = require("@lune/process")
local ComebackRules = require("../../src/shared/ComebackRules")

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

test("one lost round is just a lost round", function()
	assert(ComebackRules.Level(0) == 0)
	assert(ComebackRules.Level(1) == 0)
	assert(ComebackRules.KaijuHealth(0) == 1)
	assert(ComebackRules.Points(0, 1) == 0)
end)

test("two in a row get a boost, three a bigger one, and then no more", function()
	assert(ComebackRules.Level(2) == 1)
	assert(ComebackRules.Level(3) == 2)
	assert(ComebackRules.Level(9) == 2)
	assert(ComebackRules.KaijuHealth(2) > ComebackRules.KaijuHealth(1))
	assert(ComebackRules.KaijuHealth(2) <= 1.3 + 1e-6)
end)

test("a lone commander gets more than each of a team", function()
	assert(ComebackRules.Points(1, 1) > ComebackRules.Points(1, 3))
	assert(ComebackRules.Points(2, 1) == 2 * ComebackRules.Points(1, 1))
end)

print(`\ncomeback_rules: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
