--!strict

-- Standalone Lune test: plays a pack of hatchlings against one commander and one
-- gun, in time steps, and checks the fight is neither a walkover nor a wipe-out.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/brood_balance.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local function load(path: string): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			math = math,
			table = table,
			string = string,
			Vector3 = roblox.Vector3,
			Color3 = roblox.Color3,
			tostring = tostring,
			type = type,
		} :: { [string]: any },
	})()
end

local BroodContract = load("src/shared/BroodContract.luau")
local TurretDefinitions = load("src/shared/TurretDefinitions.luau")
local BLASTER = { damage = 6, cooldown = 0.35 }
local GUN_HEALTH = 300
local COMMANDER_HEALTH = 100
local START = 170
local STEP = 0.05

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

type Result = { seconds: number, gun: number, commander: number, cleared: boolean }

-- Everything runs at the gun; the commander stands beside it and shoots the
-- nearest. Whoever arrives bites whichever its kind prefers.
local function fight(pack: { any }, hitShare: number, strength: number, might: number): Result
	local alive = {}
	for _, mob in pack do
		table.insert(alive, {
			mob = mob,
			health = mob.health * strength,
			distance = START,
			nextBite = 0,
		})
	end
	local gun, commander, clock, aim = GUN_HEALTH, COMMANDER_HEALTH, 0, 0
	while #alive > 0 and clock < 60 and commander > 0 do
		clock += STEP
		aim += STEP
		table.sort(alive, function(a, b)
			return a.distance < b.distance
		end)
		if aim >= BLASTER.cooldown then
			aim = 0
			alive[1].health -= BLASTER.damage * hitShare
		end
		for index = #alive, 1, -1 do
			local each = alive[index]
			local mob = each.mob
			each.distance = math.max(mob.reach, each.distance - mob.speed * STEP)
			if each.health <= 0 then
				table.remove(alive, index)
			elseif each.distance <= mob.reach and clock >= each.nextBite then
				each.nextBite = clock + mob.biteSeconds
				if (mob.taste.Human or 1) < (mob.taste.Turret or 1) then
					commander -= mob.bite.human * might
				else
					gun -= mob.bite.turret * might
				end
				if mob.blastRadius then
					commander -= mob.bite.human * might * 0.5
					table.remove(alive, index)
				end
			end
		end
	end
	return {
		seconds = clock,
		gun = math.max(0, gun) / GUN_HEALTH,
		commander = math.max(0, commander) / COMMANDER_HEALTH,
		cleared = #alive == 0,
	}
end

-- A kaiju that has evolved once is facing somebody with a better gun by then.
test("grown young are tougher and worth more, but one commander still copes", function()
	for _, kaiju in { "brontide", "tecton", "maelgrim", "perigon" } do
		local young = BroodContract.Pack(kaiju, 0)
		for level = 1, 3 do
			local pack = BroodContract.Pack(kaiju, level)
			assert(#pack == BroodContract.PerCall, `{kaiju} {level}: {#pack} in a call`)
			for index, mob in pack do
				local before = young[index]
				local isGrown = mob.id ~= before.id
				local first = before.id == young[1].id
				assert(isGrown == (first or level >= 2), `{kaiju} {level}: {mob.id}`)
				if isGrown then
					assert(mob.elderOf == before.id and mob.trick, `{mob.id} has no trick`)
					assert(mob.health > before.health and mob.points > before.points, mob.id)
					assert(mob.health < before.health * 1.4, `{mob.id} is far tougher`)
					assert(BroodContract.GetMob(mob.id) == mob, `{mob.id} is not listed`)
				end
			end
			local toughness, might = BroodContract.Strength(1, level, 0)
			local result = fight(pack, 0.9, toughness, might)
			print(
				string.format(
					"        %s %d: %.1f s, gun %d%%, commander %d%%",
					kaiju,
					level,
					result.seconds,
					result.gun * 100,
					result.commander * 100
				)
			)
			assert(result.cleared, `{kaiju} {level} was not cleared`)
		end
	end
end)

test("what comes out of a Splitstone is small, and does not split again", function()
	for _, mob in BroodContract.Mobs do
		if mob.pieces then
			local piece = BroodContract.GetMob(mob.pieces)
			assert(piece.id == mob.pieces and not piece.pieces, mob.pieces)
			local whole = mob.health
			assert(piece.health * BroodContract.Trick.SplitCount < whole, "more left than before")
		end
	end
end)

for _, kaiju in { "brontide", "tecton", "maelgrim", "perigon" } do
	local pack = BroodContract.Pack(kaiju)
	test(`{kaiju}: six creatures of two kinds in a call`, function()
		local kinds = {}
		for _, mob in pack do
			kinds[mob.id] = true
		end
		local count = 0
		for _ in kinds do
			count += 1
		end
		assert(#pack == BroodContract.PerCall, `{#pack} in a call`)
		assert(count == 2, `{count} kinds`)
	end)
	test(`{kaiju}: an average commander clears a call without losing the gun`, function()
		local result = fight(pack, 0.6, 1, 1)
		print(
			string.format(
				"        %.1f s, gun %d%%, commander %d%%",
				result.seconds,
				result.gun * 100,
				result.commander * 100
			)
		)
		assert(result.cleared, "not cleared")
		assert(result.seconds >= 8 and result.seconds <= 18, `took {result.seconds}`)
		assert(result.gun >= 0.5, `gun left with {result.gun}`)
		assert(result.commander >= 0.5, `commander left with {result.commander}`)
	end)
	test(`{kaiju}: ignored, a call costs a gun most of its health`, function()
		local gun = GUN_HEALTH
		for _, mob in pack do
			local bites = if mob.blastRadius then 1 else 12 // mob.biteSeconds
			gun -= mob.bite.turret * bites
		end
		assert(gun < GUN_HEALTH * 0.45, `still had {gun} after 12 seconds`)
	end)
	test(`{kaiju}: a beginner on the easiest level still copes`, function()
		local strength, might = BroodContract.Strength(1, 0, -4)
		local result = fight(pack, 0.38, strength, might)
		assert(result.cleared and result.commander > 0.3, `commander {result.commander}`)
	end)
end

-- Those that fly go for gunships, and gunships for those that fly. One of each side's
-- purchases: neither should be a waste of what it cost.
test("the fliers of one call and one gunship are about a match", function()
	local GUNSHIP = { health = 125, damage = 4, every = 0.42, hits = 0.6 }
	local lasted = {} :: { string }
	for _, kaiju in { "brontide", "maelgrim", "perigon" } do
		for level = 0, 2 do
			local toughness, might = BroodContract.Strength(1, level, 0)
			local fliers = {} :: { any }
			for _, mob in BroodContract.Pack(kaiju, level) do
				if mob.move == "Fly" then
					assert(mob.taste.Gunship < mob.taste.Turret, `{mob.id} would sooner have a gun`)
					assert(mob.bite.gunship > mob.bite.unit, `{mob.id} bites it like a tank`)
					table.insert(fliers, { mob = mob, health = mob.health * toughness, next = 0 })
				end
			end
			assert(#fliers > 0, `{kaiju} has none`)
			local gunship, clock = GUNSHIP.health, 0
			while #fliers > 0 and gunship > 0 do
				clock += STEP
				fliers[1].health -= GUNSHIP.damage * GUNSHIP.hits * STEP / GUNSHIP.every
				if fliers[1].health <= 0 then
					table.remove(fliers, 1)
				end
				for _, flier in fliers do
					if clock >= flier.next then
						flier.next = clock + flier.mob.biteSeconds
						gunship -= flier.mob.bite.gunship * might
					end
				end
			end
			local left = math.max(0, gunship) / GUNSHIP.health
			table.insert(
				lasted,
				`{kaiju} {level}: {math.round(left * 100)}% in {math.round(clock)} s`
			)
			assert(left < 0.65, `{kaiju} {level}: the gunship hardly noticed, {left} left`)
			assert(level > 0 or left > 0.05, `{kaiju}: the young win outright`)
		end
	end
	print("        " .. table.concat(lasted, ", "))
end)

-- A minigun goes for the pack before the kaiju, so it has to be good at it without
-- wiping out what 90 energy bought before any of it has arrived.
test("one minigun on its own beats a call, but not before some of it bites", function()
	local SWING = 0.4
	local HEALTH = { 300, 450, 600 }
	for _, kaiju in { "brontide", "tecton", "maelgrim", "perigon" } do
		local lines = {} :: { string }
		for level = 0, 2 do
			local tier = level + 1
			local profile = TurretDefinitions.Get("Minigun", tier)
			local toughness, might = BroodContract.Strength(1, level, 0)
			local alive = {} :: { any }
			for _, mob in BroodContract.Pack(kaiju, level) do
				table.insert(
					alive,
					{ mob = mob, health = mob.health * toughness, away = START, next = 0 }
				)
			end
			local gun, clock, ready = HEALTH[tier], 0, SWING
			while #alive > 0 and gun > 0 and clock < 60 do
				clock += STEP
				table.sort(alive, function(a, b)
					return a.away < b.away
				end)
				if clock >= ready then
					ready = clock + profile.FireIntervalSeconds
					alive[1].health -= profile.PackDamage
					if alive[1].health <= 0 then
						table.remove(alive, 1)
						ready = clock + SWING
					end
				end
				for index = #alive, 1, -1 do
					local each = alive[index]
					each.away = math.max(each.mob.reach, each.away - each.mob.speed * STEP)
					if each.away <= each.mob.reach and clock >= each.next then
						each.next = clock + each.mob.biteSeconds
						gun -= each.mob.bite.turret * might
						if each.mob.blastRadius then
							table.remove(alive, index)
						end
					end
				end
			end
			local left = math.max(0, gun) / HEALTH[tier]
			table.insert(
				lines,
				`{level}: {math.round(clock * 10) / 10} s, {math.round(left * 100)}%`
			)
			assert(#alive == 0, `{kaiju} {level}: {#alive} left over a dead gun`)
			assert(clock >= 5, `{kaiju} {level}: gone in {clock} s`)
			assert(left < 1, `{kaiju} {level}: never reached it`)
		end
		print(`        {kaiju} {table.concat(lines, ", ")}`)
	end
end)

test("Tecton has nothing that flies", function()
	for _, mob in BroodContract.Pack("tecton", 3) do
		assert(mob.move ~= "Fly", mob.id)
	end
end)

test("every kaiju's call is worth about the same", function()
	local least, most = math.huge, 0
	for _, kaiju in { "brontide", "tecton", "maelgrim", "perigon" } do
		local seconds = fight(BroodContract.Pack(kaiju), 0.6, 1, 1).seconds
		least, most = math.min(least, seconds), math.max(most, seconds)
	end
	assert(most - least < 5, `from {least} to {most} seconds`)
end)

test("packs grow with the round, within limits", function()
	local one, oneBite = BroodContract.Strength(1, 0, 0)
	local four, fourBite = BroodContract.Strength(4, 0, 0)
	-- The solo level only ever applies to a lone commander.
	local late = BroodContract.Strength(4, 9, 0)
	local alone = BroodContract.Strength(1, 9, 3)
	assert(one == 1 and oneBite == 1, "a plain round changes nothing")
	assert(four > one and fourBite == oneBite, "more commanders make them tougher, not fiercer")
	assert(late < 3, `{late} times as tough`)
	assert(alone < 2.2, `{alone} times as tough for one commander`)
	assert(BroodContract.Problem(0, 0) ~= nil and BroodContract.Problem(90, 0) == nil, "price")
	local full = BroodContract.MaximumAlive - BroodContract.PerCall + 1
	assert(BroodContract.Problem(360, full) ~= nil, "room")
	assert(BroodContract.Problem(BroodContract.Cost / 2, 0) == "50%", "half way there")
end)

test("a pack spreads out, and goes for whoever hurts its parent", function()
	local score = BroodContract.PreyScore
	local plain = score(100, 1, false, 0, false)
	assert(score(100, 1, true, 0, false) < plain, "it stays with what it is after")
	assert(score(100, 1, false, 2, false) > plain, "two on it already is enough")
	assert(score(100, 1, true, 1, false) < score(105, 1, false, 0, false), "but it does not dither")
	assert(score(400, 1, false, 1, true) < score(200, 1, false, 0, false), "the one who did it")
	-- Three on the same thing leave the fourth to look elsewhere, within reason.
	assert(score(60, 1, false, 3, false) > score(100, 1, false, 0, false), "no pile")
	assert(score(60, 1, false, 3, false) < score(300, 1, false, 0, false), "nothing else near")
end)

test("a pack goes for what it is sent after, however far off that is", function()
	local score, pull = BroodContract.PreyScore, BroodContract.Pull
	for _, kaiju in { "brontide", "tecton", "maelgrim", "perigon" } do
		for _, mob in BroodContract.Pack(kaiju, 0) do
			local gun = score(150, mob.taste.Turret * pull("Commanders", "Turret"), true, 0, false)
			local person =
				score(1500, mob.taste.Human * pull("Commanders", "Human"), false, 0, false)
			local tank =
				score(1500, mob.taste.Unit * pull("Commanders", "Unit", true), false, 0, false)
			assert(person < gun, `{mob.id} stops for a gun`)
			assert(tank < gun, `{mob.id} does not mind who is driving`)
			local core = score(900, mob.taste.Core * pull("City", "Core"), false, 0, false)
			assert(core < score(150, mob.taste.Turret * pull("City", "Turret"), true, 0, false))
			assert(pull("Guns", "Human") == 1 and pull(nil, "Core") == 1)
		end
	end
	assert(BroodContract.IsOrder("City") and not BroodContract.IsOrder("Dance"))
end)

test("the first few that somebody new meets are over soon and finish nobody off", function()
	for _, id in { "brontide", "tecton", "maelgrim", "perigon" } do
		local one = BroodContract.Greeter(id)
		assert(one.move == "Walk" and not one.blastRadius and not one.stunSeconds, id)
		-- One shot in two, as on a touch screen.
		local result = fight({ one, one, one }, 0.5, 1, 1)
		assert(result.cleared and result.seconds < 14, `{id}: {result.seconds} s`)
		assert(result.commander > 0.6, `{id}: {result.commander} left`)
	end
	assert(BroodContract.GreeterSpares >= 0.3)
end)

print(`\nSummary: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
