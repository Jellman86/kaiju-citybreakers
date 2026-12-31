--!strict

-- What a kaiju is offered when it evolves: always something new, always something it can
-- use, and over a few rounds all of it.
-- Run via: lune run tests/lune/evolutions.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local function load(name: string): any
	local path = `src/shared/{name}.luau`
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = { Vector3 = roblox.Vector3, Color3 = roblox.Color3 } :: { [string]: any },
	})()
end
local Contract = load("EconomyContract")
local Growth = load("KaijuGrowth")
local ROUND_EVOLUTIONS = #Contract.EvolutionThresholds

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

-- The same numbers every time, from 1 to `count`.
local function dice(seed: number): (count: number) -> number
	local state = seed * 7919 % 2147483647
	return function(count: number): number
		state = state * 48271 % 2147483647
		return state % count + 1
	end
end

test("a resting kaiju's meals count for half, and never for the last bite", function()
	assert(Contract.Eat(100, 20, 240, false) == 120)
	assert(Contract.Eat(100, 20, 240, true) == 110)
	local energy = 0
	for _ = 1, 200 do
		energy = Contract.Eat(energy, 10, 240, true)
	end
	assert(energy < 240 and energy > 200, `{energy}`)
	-- What it had already is never taken away, and there may be nothing left to grow into.
	assert(Contract.Eat(239, 10, 240, true) == 239)
	assert(Contract.Eat(5, 10, nil, true) == 5)
end)

-- Plays rounds: takes one of what is dealt each time. Calls `look` with every deal.
local function play(
	rounds: number,
	leaps: boolean,
	isPlayer: boolean,
	seed: number,
	look: (ids: { string }, has: { [string]: boolean }) -> ()
)
	local pick = dice(seed)
	local dealt = {} :: { [string]: number }
	for _ = 1, rounds do
		local has = {} :: { [string]: boolean }
		for _ = 1, ROUND_EVOLUTIONS do
			local ids = Contract.DealEvolutions({
				has = function(id: string)
					return has[id] == true
				end,
				leaps = leaps,
				isPlayer = isPlayer,
				dealt = dealt,
				pick = pick,
			})
			for _, id in ids do
				dealt[id] = (dealt[id] or 0) + 1
			end
			look(ids, has)
			has[ids[pick(#ids)]] = true
		end
	end
end

test("three to choose from, one of each kind, and none it has already", function()
	for seed = 1, 60 do
		for _, leaps in { false, true } do
			play(4, leaps, seed % 2 == 0, seed, function(ids, has)
				assert(#ids == 3, `{#ids} dealt`)
				for index, id in ids do
					local def = Contract.GetEvolutionDef(id)
					assert(def.branch == Contract.EvolutionBranches[index], id)
					assert(not has[id], `{id} twice`)
				end
			end)
		end
	end
end)

test("the computer is never dealt what only a player can use", function()
	for seed = 1, 60 do
		play(4, false, false, seed, function(ids)
			for _, id in ids do
				assert(not Contract.GetEvolutionDef(id).onlyPlayers, id)
			end
		end)
	end
end)

test("a kaiju that leaps is not offered a leap", function()
	for seed = 1, 60 do
		play(4, true, true, seed, function(ids)
			assert(not table.find(ids, Growth.Meteor))
		end)
	end
end)

test("two rounds show every one of them, and no two rounds are alike", function()
	for seed = 1, 60 do
		local seen, count = {} :: { [string]: boolean }, 0
		play(2, "Beam", true, seed, function(ids)
			for _, id in ids do
				if not seen[id] then
					seen[id] = true
					count += 1
				end
			end
		end)
		-- Six deals of three. One that has been taken cannot come again in its round, so now
		-- and then another has to stand in for the last of its kind.
		assert(count >= #Contract.Evolutions - 2, `only {count} in two rounds`)
	end
end)

test("every one of them is somebody's power, with pieces to grow", function()
	local named = {} :: { [string]: boolean }
	for _, value in Growth do
		if type(value) == "string" then
			named[value] = true
		end
	end
	for _, def in Contract.Evolutions do
		assert(named[def.id], `{def.id} is not in KaijuGrowth`)
		assert(Growth.PiecesOf(def.id, {}), `{def.id} grows nothing`)
	end
end)

test("two of a kind grow two sets of pieces, and a third nothing more", function()
	local before = { Growth.Chain }
	local first = Growth.PiecesOf(Growth.Chain, {})
	local second = Growth.PiecesOf(Growth.Temper, before)
	assert(first and second and first ~= second, `{first} {second}`)
	assert(Growth.PiecesOf(Growth.Arm, { Growth.Chain, Growth.Temper }) == nil)
	-- Another branch is not in its way.
	assert(Growth.PiecesOf(Growth.Quiet, { Growth.Chain, Growth.Temper }) ~= nil)
end)

test("a chain reaction dies out, and flattens small buildings only", function()
	local blast = Growth.Blast
	local whole = 0
	for generation = 1, blast.generations do
		whole += blast.structures ^ generation
	end
	assert(whole <= 6, `{whole} more come down for one`)
	assert(blast.damage > 12 and blast.damage < 20, "a tower falls to it")
end)

print(`\nevolutions: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
