--!strict

-- Standalone Lune tests for what it costs to mend a gun or put its wreck up again
-- (EconomyContract). Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/gun_repair.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local EconomyContract = luau.load(fs.readFile("src/shared/EconomyContract.luau"), {
	debugName = "EconomyContract",
	environment = {
		math = math,
		table = table,
		string = string,
		type = type,
		ipairs = ipairs,
		pairs = pairs,
		Color3 = roblox.Color3,
	} :: { [string]: any },
})()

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

local KINDS = { "MachineGun", "Minigun", "Cannon", "Rocket" }

test("mending costs more the more of the gun is gone", function()
	for _, kind in KINDS do
		for tier = 1, EconomyContract.MaxTurretTier do
			local before = 0
			for left = 0.9, 0, -0.1 do
				local cost = EconomyContract.GetRepairCost(kind, tier, left)
				assert(cost and cost >= before, `{kind} at tier {tier} got cheaper`)
				before = cost
			end
		end
	end
end)

test("mending never costs as much as the gun and its upgrades did", function()
	for _, kind in KINDS do
		local value = EconomyContract.GetPlacementCost(kind)
		for tier = 1, EconomyContract.MaxTurretTier do
			value += EconomyContract.GetUpgradeCost(kind, tier) or 0
			assert(EconomyContract.GetRepairCost(kind, tier, 0) <= value / 2, `{kind} {tier}`)
		end
	end
end)

test("a wreck costs less than a new gun and more than saving it would have", function()
	for _, kind in KINDS do
		local cost = EconomyContract.GetRebuildCost(kind)
		assert(cost < EconomyContract.GetPlacementCost(kind), `{kind} is no bargain`)
		assert(cost > EconomyContract.GetRepairCost(kind, 1, 0), `{kind}: letting it go is cheaper`)
	end
end)

test("every price is a whole number a player can add up, and never free", function()
	for _, kind in KINDS do
		for _, left in { 0, 0.33, 0.899, 1, 2 } do
			local cost = EconomyContract.GetRepairCost(kind, 1, left)
			assert(cost >= 5 and cost % 5 == 0, `{kind}: {cost}`)
		end
		assert(EconomyContract.GetRebuildCost(kind) % 5 == 0, kind)
	end
end)

test("something that is not a gun has no price", function()
	assert(EconomyContract.GetRepairCost("Tank", 1, 0.5) == nil)
	assert(EconomyContract.GetRebuildCost(nil) == nil)
end)

print(`gun_repair: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
