--!strict

-- The one thing that is different about a round: not in a first one, never the same twice
-- running, all of them in turn, and never where it makes no sense.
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

local function draw(changes: { [string]: any }): any
	local whole = {
		map = "island",
		players = 1,
		veterans = 1,
		last = nil,
		drawn = {},
		pick = dice(3),
	} :: { [string]: any }
	for name, value in changes do
		whole[name] = value
	end
	return Twists.Draw(whole)
end

test("somebody's first round is an ordinary one", function()
	assert(draw({ veterans = 0 }) == nil)
	assert(draw({ players = 5, veterans = 0 }) == nil)
end)

test("a crowd of newcomers is spared, one new friend is not", function()
	assert(draw({ players = 5, veterans = 2 }) == nil)
	assert(draw({ players = 2, veterans = 1 }) ~= nil)
	assert(draw({ players = 5, veterans = 3 }) ~= nil)
end)

test("no twist twice running, and all of them before one comes back", function()
	for seed = 1, 20 do
		local drawn, last = {} :: { [string]: number }, nil :: string?
		local seen, count = {} :: { [string]: boolean }, 0
		local pick = dice(seed)
		for _ = 1, #Twists.Order * 3 do
			local twist = draw({ drawn = drawn, last = last, pick = pick })
			assert(twist and twist.id ~= last, `{last} came twice`)
			drawn[twist.id] = (drawn[twist.id] or 0) + 1
			last = twist.id
			if not seen[twist.id] then
				seen[twist.id] = true
				count += 1
			end
			if _ == #Twists.Order then
				assert(count == #Twists.Order, `{count} of them in {_} rounds`)
			end
		end
	end
end)

test("every map has a choice of them, and none that makes no sense there", function()
	for _, map in { "island", "deep", "moon" } do
		local found = {} :: { [string]: boolean }
		local pick = dice(11)
		for _ = 1, 200 do
			found[draw({ map = map, pick = pick }).id] = true
		end
		local count = 0
		for _ in found do
			count += 1
		end
		assert(count >= 4, `{count} on {map}`)
		assert(not found.night or map == "island", `night on {map}`)
		assert(not found.meteors or map ~= "deep", "meteors under water")
	end
end)

test("what is in play is what the server said, and nothing when it said nothing", function()
	Twists.SetInPlay(nil)
	assert(Twists.InPlay() == nil and not Twists.Is("gold") and not Twists.Gives("jug_pack"))
	Twists.SetInPlay(Twists.Get("pack"))
	assert(Twists.InPlay().id == "pack" and Twists.Is("pack") and Twists.Gives("jug_pack"))
	assert(not Twists.Gives("siege_chain"))
	attributes.TwistInPlay = "nonsense"
	assert(Twists.InPlay() == nil)
	Twists.SetInPlay(nil)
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
