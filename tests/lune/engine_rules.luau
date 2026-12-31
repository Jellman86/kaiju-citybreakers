--!strict

-- Standalone Lune tests for which engines are heard and what each sounds like (EngineRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/engine_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

-- A path is only good for the last name in it.
local function path(name: string): any
	return setmetatable({ last = name }, {
		__index = function(_self: any, key: string)
			return path(key)
		end,
	})
end

local loaded: { [string]: any } = {}
local function import(at: any): any
	local name = rawget(at, "last")
	if loaded[name] == nil then
		loaded[name] = luau.load(fs.readFile(`src/shared/{name}.luau`), {
			debugName = name,
			environment = {
				math = math,
				table = table,
				string = string,
				type = type,
				Vector3 = roblox.Vector3,
				CFrame = roblox.CFrame,
				NumberRange = roblox.NumberRange,
				Color3 = roblox.Color3,
				Enum = roblox.Enum,
				game = {
					GetService = function(_self: any, service: string)
						return path(service)
					end,
				},
				script = path("script"),
				require = import,
			} :: { [string]: any },
		})()
	end
	return loaded[name]
end

local Rules = import(path("EngineRules"))
local Levels = import(path("SoundLevels"))
local Units = import(path("UnitContract"))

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

local function same(got: any, wanted: any, what: string?)
	assert(got == wanted, `{what or "it"} is {got}, not {wanted}`)
end

local MAPS = { "", "deep", "moon" }

test("everything that drives or flies has an engine, on every map", function()
	local kinds = { { "Recon" }, { "ArcadeHeli" }, { "Jet" } } :: { { string } }
	for _, unit in Units.Units do
		table.insert(kinds, { unit.archetype, unit.id })
	end
	assert(#kinds > 6, `only {#kinds}`)
	for _, map in MAPS do
		for _, kind in kinds do
			local name, pitch = Rules.SoundOf({ archetype = kind[1], unit = kind[2], map = map })
			assert(Levels.Of[name], `{kind[1]} {kind[2] or ""} on {map}: there is no {name}`)
			assert(pitch >= 0.5 and pitch <= 2, `{pitch}`)
		end
	end
	for engine, start in Rules.StartOf do
		assert(Levels.Of[engine] and Levels.Of[start], start)
	end
end)

test("only what has a rotor sounds like a helicopter", function()
	same((Rules.SoundOf({ archetype = "ArcadeHeli", map = "" })), "Rotor")
	same((Rules.SoundOf({ archetype = "Helicopter", unit = "Gunship", map = "" })), "Rotor")
	same((Rules.SoundOf({ archetype = "Helicopter", unit = "Gunship", map = "deep" })), "Screw")
	same((Rules.SoundOf({ archetype = "ArcadeHeli", map = "moon" })), "Thrusters")
	same((Rules.SoundOf({ archetype = "Tank", unit = "Tank", map = "deep" })), "EngineTank")
	same((Rules.SoundOf({ archetype = "Jet", map = "", jet = "JetSub" })), "JetSub")
end)

test("one that hovers in one place goes on, and a parked one does not", function()
	same(Rules.IsRunning("Helicopter", 500, false), true)
	same(Rules.IsRunning("Tank", 5, false), true)
	same(Rules.IsRunning("Tank", 20, false), false)
	same(Rules.IsRunning("ArcadeHeli", 20, false), false)
	same(Rules.IsRunning("ArcadeHeli", 500, true), true, "with somebody in it")
	same(Rules.IsRunning("Recon", 500, true), true)
end)

local function at(kind: string, distance: number, with: { [string]: any }?): any
	local made: { [string]: any } =
		{ kind = kind, distance = distance, isOwn = false, isOn = false }
	for key, value in with or {} do
		made[key] = value
	end
	return made
end

test("the nearest few of each kind are heard, and always this player's own", function()
	local list = {
		at("Air", 300),
		at("Air", 100),
		at("Air", 200),
		at("Air", 50),
		at("Ground", 60),
		at("Ground", 40),
		at("Ground", 20),
		-- The camera may be a long way behind it.
		at("Air", 5000, { isOwn = true }),
	}
	local chosen = Rules.Choose(list)
	same(chosen[8], true)
	same(chosen[4], true)
	same(chosen[2], true)
	same(chosen[1], nil)
	same(chosen[3], nil)
	same(chosen[6] and chosen[7], true)
	same(chosen[5], nil)
	local count = 0
	for _ in chosen do
		count += 1
	end
	same(count, Rules.Most.Air + Rules.Most.Ground)
end)

test("nothing is heard from the other side of the map", function()
	local list = { at("Air", 900), at("Ground", 500), at("Jet", 1500) }
	same(next(Rules.Choose(list)), nil)
	same(next(Rules.Choose({})), nil)
end)

test("two side by side do not take turns", function()
	local list = { at("Jet", 100, { isOn = true }), at("Jet", 95) }
	same(Rules.Choose(list)[1], true)
	list[2].distance = 60
	same(Rules.Choose(list)[2], true)
end)

test("it revs as it picks up speed", function()
	for kind in Rules.Most do
		local last, loud = 0, 0
		for pace = 0, Rules.FlatOut[kind] * 2, 5 do
			local effort = Rules.Effort(kind, pace)
			local pitch = Rules.PitchAt(kind, effort)
			local now = Rules.LoudAt(kind, effort, false)
			assert(pitch >= last and now >= loud and now <= 1)
			last, loud = pitch, now
		end
		assert(Rules.LoudAt(kind, 0, false) >= 0.5, "one that stands still is heard")
		assert(Rules.LoudAt(kind, 1, true) < Rules.LoudAt(kind, 1, false))
	end
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
