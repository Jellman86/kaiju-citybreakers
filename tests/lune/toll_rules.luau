--!strict

local process = require("@lune/process")

local TollRules = require("../../src/shared/TollRules")

local passed, failed = 0, 0

local function test(name: string, run: () -> ())
	local ok, problem = pcall(run)
	if ok then
		passed += 1
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

test("only what somebody planned is shouted about", function()
	for _, kind in { "Strike", "Bomb", "Mine", "Ram" } do
		assert(TollRules.IsWorthSaying(kind), kind)
	end
	for _, kind in { "Shot", "Gun", "Units", "Rock" } do
		assert(not TollRules.IsWorthSaying(kind), kind)
	end
end)

test("it is in whole percent, and nothing is nothing", function()
	assert(TollRules.Percent(600, 12000) == 5)
	assert(TollRules.Percent(20, 12000) == 0)
	assert(TollRules.Percent(0, 12000) == 0)
	assert(TollRules.Percent(-5, 12000) == 0)
	assert(TollRules.Percent(5, 0) == 0)
end)

print(`\ntoll_rules: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
