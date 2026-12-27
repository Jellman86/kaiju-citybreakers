--!strict

-- Every upgrade of a gun has to be a better gun, and no two kinds the same one.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/turret_tiers.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local TurretDefinitions = luau.load(fs.readFile("src/shared/TurretDefinitions.luau"), {
	debugName = "TurretDefinitions",
	environment = { math = math, table = table } :: { [string]: any },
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

local KINDS = { "MachineGun", "Minigun", "Cannon", "Rocket" }

test("each tier hits harder and has a name of its own", function()
	local names = {} :: { [string]: boolean }
	for _, kind in KINDS do
		local before = 0
		for tier = 1, 3 do
			local profile = TurretDefinitions.Get(kind, tier)
			assert(profile and profile.Tier == tier, `{kind} {tier}: missing`)
			assert(not names[profile.Name], `{profile.Name} twice`)
			names[profile.Name] = true
			local damage = TurretDefinitions.DamagePerSecond(profile)
			-- Upgrading has to be worth more than building another small one.
			assert(damage > before * 1.6, `{profile.Name}: {damage} after {before}`)
			before = damage
		end
	end
end)

test("each kind keeps to what it is for", function()
	local function top(kind: string, tier: number): any
		return TurretDefinitions.Get(kind, tier)
	end
	for tier = 1, 3 do
		local minigun, machineGun = top("Minigun", tier), top("MachineGun", tier)
		local cannon, rocket = top("Cannon", tier), top("Rocket", tier)
		-- A minigun shreds what is close, a cannon and a launcher reach.
		assert(minigun.Range < machineGun.Range, `tier {tier}: the minigun outreaches`)
		assert(
			TurretDefinitions.DamagePerSecond(minigun)
				> TurretDefinitions.DamagePerSecond(machineGun),
			`tier {tier}: the minigun is the weaker`
		)
		assert(cannon.Range > machineGun.Range and rocket.Range > machineGun.Range)
	end
	assert(top("Rocket", 3).Range >= top("Rocket", 2).Range * 1.5, "the silo reaches much further")
	assert(top("Rocket", 3).Range > top("Cannon", 3).Range, "further than anything else")
	assert(top("Rocket", 3).Upright and not top("Rocket", 2).Upright, "only the silo stands on end")
end)

test("a minigun is for the pack, rockets are for what flies, the rest for the kaiju", function()
	for tier = 1, 3 do
		assert(TurretDefinitions.Get("Minigun", tier).First == "Pack", `minigun {tier}`)
		assert(TurretDefinitions.Get("Rocket", tier).First == "Fliers", `rockets {tier}`)
		assert(TurretDefinitions.Get("Cannon", tier).First == nil, `cannon {tier}`)
		assert(TurretDefinitions.Get("MachineGun", tier).First == nil, `machine gun {tier}`)
	end
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
