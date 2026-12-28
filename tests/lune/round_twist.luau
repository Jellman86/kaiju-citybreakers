--!strict

-- What is different about a round: nothing in a first one, never the same twice running, all
-- of them in turn, pairs that go together, and never one where it makes no sense.
-- Run via: lune run tests/lune/round_twist.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local attributes = {} :: { [string]: any }
local storage = {}
function storage:GetAttribute(name: string): any
	return attributes[name]
end
function storage:SetAttribute(name: string, value: any)
	attributes[name] = value
end
local function load(name: string): any
	local path = `src/shared/{name}.luau`
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			Vector3 = roblox.Vector3,
			Color3 = roblox.Color3,
			game = {
				GetService = function()
					return storage
				end,
			},
		} :: { [string]: any },
	})()
end
local Twists = load("RoundTwist")
local Contract = load("EconomyContract")
local Look = fs.readFile("src/client/LookSheet.luau")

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

local function dice(seed: number): (count: number) -> number
	local state = seed * 7919 % 2147483647
	return function(count: number): number
		state = state * 48271 % 2147483647
		return state % count + 1
	end
end

local MAPS = { "island", "deep", "moon" }

local function draw(changes: { [string]: any }): { any }
	local whole = {
		map = "island",
		kind = "One",
		last = {},
		drawn = {},
		pick = dice(3),
	} :: { [string]: any }
	for name, value in changes do
		whole[name] = value
	end
	return Twists.Draw(whole)
end

local function has(twists: { any }, id: string): boolean
	for _, twist in twists do
		if twist.id == id then
			return true
		end
	end
	return false
end

test("a warm-up has none, and the big one all that fit the map", function()
	for _, map in MAPS do
		assert(#draw({ map = map, kind = "WarmUp" }) == 0)
		local all = draw({ map = map, kind = "Big", last = { "gold" } })
		assert(#all == #Twists.AllOn(map) and #all >= 5, `{#all} on {map}`)
		-- What the lobby card promises.
		assert(has(all, "headstart"), map)
	end
end)

test("no twist twice running, and all of them before one comes back", function()
	for _, map in MAPS do
		local many = #Twists.AllOn(map)
		for seed = 1, 20 do
			local drawn, last = {} :: { [string]: number }, "" :: string
			local pick = dice(seed)
			for round = 1, many * 3 do
				local twists = draw({ map = map, drawn = drawn, last = { last }, pick = pick })
				assert(#twists == 1 and twists[1].id ~= last, `{last} came twice`)
				last = twists[1].id
				drawn[last] = (drawn[last] or 0) + 1
				if round == many then
					for _, twist in Twists.AllOn(map) do
						assert(drawn[twist.id] == 1, `{twist.id} on {map}`)
					end
				end
			end
		end
	end
end)

test("a promise fits every map the round may be on, and is no recent one", function()
	for seed = 1, 60 do
		local pick = dice(seed)
		for _, last in { "gold", "pack", "headstart" } do
			local twists = draw({ map = "island", also = MAPS, last = { last }, pick = pick })
			assert(#twists == 1 and twists[1].id ~= last, last)
			assert(Twists.FitsAll(twists[1], MAPS), twists[1].id)
		end
	end
	local night = Twists.Get("night")
	assert(Twists.FitsAll(night, { "island" }) and not Twists.FitsAll(night, { "island", "moon" }))
	Twists.Promise(night)
	assert(Twists.Promised() == night and #Twists.InPlay() == 0, "it is not in play yet")
	Twists.Promise(nil)
	assert(Twists.Promised() == nil)
end)

test("a pair goes together, on every map and whatever came before", function()
	for _, map in MAPS do
		local seen = {} :: { [string]: boolean }
		for seed = 1, 300 do
			local pick = dice(seed)
			local before = draw({ map = map, pick = pick })[1]
			local pair = draw({ map = map, kind = "Double", last = { before.id }, pick = pick })
			assert(#pair == 2, `{#pair} on {map}`)
			local a, b = pair[1], pair[2]
			assert(a.id ~= b.id and Twists.GoTogether(a, b), `{a.id} {b.id}`)
			assert(not (a.helpsKaiju and b.helpsKaiju), `{a.id} {b.id} both help the kaiju`)
			assert(not has(pair, "lowgravity") or not has(pair, "megafling"))
			seen[a.id], seen[b.id] = true, true
		end
		for _, twist in Twists.AllOn(map) do
			assert(seen[twist.id], `{twist.id} is never in a pair on {map}`)
		end
	end
end)

test("none makes no sense where it comes", function()
	for _, map in MAPS do
		local all = Twists.AllOn(map)
		assert(not has(all, "night") or map == "island", `night on {map}`)
		assert(not has(all, "meteors") or map ~= "deep", "meteors under water")
		assert(not has(all, "lowgravity") or map == "island", `low gravity on {map}`)
		assert(not has(all, "megafling") or map ~= "moon", "a fling off the moon")
	end
end)

local function play(kind: string, ...: string)
	local twists = {} :: { any }
	for _, id in { ... } do
		table.insert(twists, Twists.Get(id))
	end
	Twists.SetInPlay(twists, kind)
end

test("what is in play is what the server said, and nothing when it said nothing", function()
	play("WarmUp")
	assert(#Twists.InPlay() == 0 and not Twists.Is("gold") and not Twists.Gives("jug_pack"))
	assert(Twists.Kind() == "WarmUp")
	play("Double", "pack", "gold")
	assert(#Twists.InPlay() == 2 and Twists.Is("pack") and Twists.Is("gold"))
	assert(Twists.Gives("jug_pack") and not Twists.Gives("siege_chain"))
	assert(Twists.Kind() == "Double")
	attributes.TwistInPlay = "nonsense"
	assert(#Twists.InPlay() == 0)
	play("WarmUp")
	assert(attributes.TwistInPlay == nil and attributes.TwistKind == nil)
end)

test("with nothing in play every number is the usual one", function()
	play("WarmUp")
	assert(Twists.HitTimes() == 1 and Twists.PackPointTimes() == 1 and Twists.PointTimes() == 1)
	assert(Twists.EnergyTimes() == 1 and Twists.Sight() == 1 and Twists.KaijuHealth() == 1)
	assert(Twists.GunSees(100, 100, math.huge, math.huge, error))
	assert(Twists.Gravity(196) == 196 and Twists.FlingTimes() == 1 and Twists.FlightPay(80) == 0)
	assert(Twists.MostYoung() == math.huge and Twists.MostBlasts() == math.huge)
end)

test("in the dark a gun has to be near, be hit, know where it is, or see it at the city", function()
	local function sees(distance: number, sinceSeen: number, sinceHit: number, isLit: boolean?)
		return Twists.GunSees(distance, 100, sinceSeen, sinceHit, function()
			return isLit == true
		end)
	end
	play("One", "night")
	local never = math.huge
	assert(sees(50, never, never) and not sees(51, never, never), "half as far, as it says")
	assert(sees(100, 1, never) and not sees(100, 30, never), "had it in its sights")
	assert(sees(100, never, 1) and not sees(100, never, 30), "was hit")
	assert(sees(100, never, never, true), "lit up at a power station or core")
	play("Big", "night", "gold")
	assert(sees(70, never, never) and not sees(80, never, never), "a little further in the finale")
	play("WarmUp")
end)

test("two that both pay do not multiply out of hand", function()
	play("One", "boom")
	assert(Twists.HitTimes() * Twists.PointTimes() == 2)
	play("Double", "boom", "gold")
	assert(Twists.HitTimes() * Twists.PointTimes() == 3)
	play("Double", "pack", "gold")
	assert(Twists.PackPointTimes() * Twists.PointTimes() == 3)
end)

test("the big one is kinder to commanders and to an iPad", function()
	play("One", "night")
	local dark = Twists.Sight()
	play("Big", "night", "gold", "boom", "pack", "headstart", "lowgravity", "megafling")
	assert(Twists.Sight() > dark and Twists.Sight() < 1)
	assert(Twists.KaijuHealth() < 1 and Twists.ExtraPoints() > Twists.StartPoints)
	assert(Twists.MostYoung() < 24 and Twists.MostBlasts() <= 3)
	local seconds, most = Twists.RockPace()
	assert(seconds > Twists.Rock.everySeconds and most < Twists.Rock.mostAtOnce)
	-- With nothing pulling them down they fly far enough already.
	assert(Twists.FlingTimes() == 1)
	play("Double", "boom", "gold")
	assert(Twists.MostBlasts() > 3 and Twists.MostBlasts() < math.huge)
end)

test("low gravity never pulls harder than the map does", function()
	play("One", "lowgravity")
	assert(Twists.Gravity(196) < 100 and Twists.Gravity(32) == 32)
end)

test("a flight pays by the metre, and only so much", function()
	play("One", "megafling")
	assert(Twists.FlingTimes() > 1 and Twists.FlightPay(80.9) == 80 and Twists.FlightPay(0) == 0)
	assert(Twists.FlightPay(100000) == Twists.FlightPointsMost)
	play("WarmUp")
end)

test("each says what it does to both sides, in few words, with a picture there is", function()
	for _, twist in Twists.Order do
		assert(#twist.title <= 14, twist.title)
		for _, words in { twist.kaiju, twist.commander } do
			assert(#words > 10 and #words <= 66, `{#words}: {words}`)
		end
		assert(string.find(Look, `{twist.icon} = `, 1, true), `no picture called {twist.icon}`)
	end
end)

test("a power that comes for nothing is one there is", function()
	for _, twist in Twists.Order do
		if twist.gives then
			local found = false
			for _, def in Contract.Evolutions do
				found = found or def.id == twist.gives
			end
			assert(found, twist.gives)
		end
	end
end)

print(`round_twist: {passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
