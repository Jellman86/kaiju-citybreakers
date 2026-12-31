--!strict

-- Who gets which card at the end of a round, and what the server remembers from one to
-- the next (TallyService). What is on a card is tested in round_tally.luau.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/tally_service.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local task = require("@lune/task")

local RoundTally = luau.load(fs.readFile("src/shared/RoundTally.luau"), {
	debugName = "RoundTally",
})() :: any

-- An event that is fired by hand.
local function event(): any
	local listeners = {} :: { (...any) -> () }
	return {
		Connect = function(_: any, run: (...any) -> ())
			table.insert(listeners, run)
			return { Disconnect = function() end }
		end,
		Fire = function(...: any)
			for _, run in listeners do
				run(...)
			end
		end,
	}
end

local here = {} :: { any }
local Players = {
	PlayerAdded = event(),
	PlayerRemoving = event(),
	GetPlayers = function()
		return here
	end,
}

-- Somebody in the server, and the body they have.
local function person(id: number, name: string, role: string): any
	local flung = event()
	local body = { from = nil :: any, at = 0, Parent = true, flung = flung }
	function body.GetAttribute(_: any, attribute: string): any
		return if attribute == "FlungFrom" then body.from else true
	end
	function body.GetAttributeChangedSignal(): any
		return flung
	end
	local one =
		{ UserId = id, DisplayName = name, role = role, Character = body, CharacterAdded = event() }
	table.insert(here, one)
	Players.PlayerAdded.Fire(one)
	return one
end

local MODULES = {
	RoundTally = RoundTally,
	LaunchRules = {
		FlungAttribute = "FlungFrom",
		GoneAttribute = "FlungGone",
		LongestFlight = 6,
		Longest = function(seconds: number)
			return seconds
		end,
		Distance = function(from: any, to: any)
			return to - from.x
		end,
	},
	BodyThrow = {
		Middle = function(body: any)
			return { Position = body.at }
		end,
	},
	FlightBook = { Claim = function() end },
	PlayerRole = {
		IsKaiju = function(who: any)
			return who.role == "Kaiju"
		end,
	},
} :: { [string]: any }
local TallyService = luau.load(fs.readFile("src/server/Services/TallyService.luau"), {
	debugName = "TallyService",
	environment = {
		task = task,
		game = {
			GetService = function(_: any, name: string): any
				if name == "Players" then
					return Players
				end
				return {
					Shared = setmetatable({}, {
						__index = function(_, key)
							return key
						end,
					}),
				}
			end,
		},
		workspace = { Gravity = 196.2 },
		require = function(name: string)
			return MODULES[name]
		end,
		typeof = function(value: any)
			return if type(value) == "table" and value.x then "Vector3" else type(value)
		end,
	} :: { [string]: any },
})() :: any

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	table.clear(here)
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

local function tile(card: any, stat: string): any
	for _, one in card.tiles do
		if one.stat == stat then
			return one
		end
	end
	return nil
end

test("what is counted ends up on the card of whoever did it", function()
	local tally = TallyService.new()
	local a, b = person(1, "Ann", "Kaiju"), person(2, "Bo", "Human")
	tally:Begin()
	tally:Count(a, "Buildings")
	tally:Count(a, "Buildings", 2)
	tally:Most(a, "Chain", 6)
	tally:Most(a, "Chain", 4)
	tally:Count(b, "Damage", 40.5)
	-- The computer's kaiju is nobody.
	tally:Count(nil, "Buildings")
	tally:Settle({ [a] = "Kaiju", [b] = "Commander" }, 3, false)
	assert(tile(tally:CardFor(a), "Buildings").value == 3)
	assert(tile(tally:CardFor(a), "Chain").value == 6)
	assert(tile(tally:CardFor(b), "Damage").value == 41)
	assert(tile(tally:CardFor(b), "Standing").value == 3)
	assert(tile(tally:CardFor(a), "Standing") == nil)
end)

test("a round its kaiju walked out of sets no record and has none to beat", function()
	local tally = TallyService.new()
	local a = person(1, "Ann", "Human")
	local function round(damage: number, isForfeit: boolean)
		tally:Begin()
		tally:Count(a, "Damage", damage)
		tally:Settle({ [a] = "Commander" }, 1, false, "Commander", isForfeit)
		return tile(tally:CardFor(a), "Damage")
	end
	assert(round(900, true).isBest == false and not tally:HasPlayed(a, "Commander"))
	assert(round(100, false).isBest == false and tally:HasPlayed(a, "Commander"))
	assert(round(900, true).isBest == false)
	-- The 100 is still what there is to beat.
	assert(round(200, false).isBest == true)
end)

test("nothing counts before a round or once it is decided", function()
	local tally = TallyService.new()
	local a = person(1, "Ann", "Kaiju")
	tally:Count(a, "Buildings")
	tally:Begin()
	tally:Count(a, "Buildings")
	tally:Settle({ [a] = "Kaiju" }, 0, false)
	tally:Count(a, "Buildings", 50)
	assert(tile(tally:CardFor(a), "Buildings").value == 1)
	tally:Begin()
	assert(tally:CardFor(a) == nil, "last round's card is still there")
end)

test("a record needs a round before it, on the same side", function()
	local tally = TallyService.new()
	local a = person(1, "Ann", "Kaiju")
	local function play(side: string, stat: string, amount: number): any
		tally:Begin()
		tally:Count(a, stat, amount)
		tally:Settle({ [a] = side }, 0, false)
		return tile(tally:CardFor(a), stat)
	end
	assert(play("Kaiju", "Guns", 5).isBest == false)
	assert(play("Kaiju", "Guns", 6).isBest == true)
	assert(play("Kaiju", "Guns", 6).isBest == false)
	assert(play("Commander", "Built", 9).isBest == false)
	-- A worse round in between changes nothing.
	assert(play("Kaiju", "Guns", 2).isBest == false)
	assert(play("Kaiju", "Guns", 6).isBest == false)
	assert(play("Kaiju", "Guns", 7).isBest == true)
end)

test("somebody has only played the side they were on", function()
	local tally = TallyService.new()
	local a = person(1, "Ann", "Kaiju")
	assert(not tally:HasPlayed(a) and not tally:HasPlayed(a, "Kaiju"))
	tally:Begin()
	tally:Settle({ [a] = "Kaiju" }, 0, false)
	assert(tally:HasPlayed(a) and tally:HasPlayed(a, "Kaiju"))
	assert(not tally:HasPlayed(a, "Commander"))
end)

test("an abandoned round leaves no card and no record", function()
	local tally = TallyService.new()
	local a = person(1, "Ann", "Kaiju")
	tally:Begin()
	tally:Count(a, "Guns", 40)
	tally:Clear()
	tally:Settle({ [a] = "Kaiju" }, 0, false)
	assert(tally:CardFor(a) == nil and tally:StarsFor(a) == nil)
	tally:Begin()
	tally:Count(a, "Guns", 3)
	tally:Settle({ [a] = "Kaiju" }, 0, false)
	assert(tile(tally:CardFor(a), "Guns").isBest == false)
end)

test("whoever leaves the server starts again", function()
	local tally = TallyService.new()
	tally:Start()
	local a = person(1, "Ann", "Kaiju")
	for round = 1, 2 do
		tally:Begin()
		tally:Count(a, "Guns", round)
		tally:Settle({ [a] = "Kaiju" }, 0, false)
	end
	assert(tile(tally:CardFor(a), "Guns").isBest)
	Players.PlayerRemoving.Fire(a)
	tally:Begin()
	tally:Count(a, "Guns", 9)
	tally:Settle({ [a] = "Kaiju" }, 0, false)
	assert(tile(tally:CardFor(a), "Guns").isBest == false)
end)

test("the best of each side is for company and for whoever was watching", function()
	local tally = TallyService.new()
	local a, b = person(1, "Ann", "Kaiju"), person(2, "Bo", "Human")
	local c, watcher = person(3, "Cy", "Human"), person(4, "Di", "Spectator")
	tally:Begin()
	tally:Count(b, "Built", 2)
	tally:Count(c, "Built", 8)
	tally:Settle({ [a] = "Kaiju", [b] = "Commander", [c] = "Commander" }, 1, false)
	local stars = tally:StarsFor(b)
	assert(stars.kaiju.name == "Ann" and stars.kaiju.title == "GENTLE GIANT")
	assert(stars.commander.name == "Cy" and stars.commander.title == "GUN BUILDER")
	assert(tally:CardFor(watcher) == nil and tally:StarsFor(watcher) == stars)

	tally:Begin()
	tally:Settle({ [b] = "Commander" }, 1, false)
	assert(tally:StarsFor(b) == nil, "somebody alone is told they were the best")
	assert(tally:StarsFor(watcher).commander.name == "Bo")
	assert(tally:StarsFor(watcher).kaiju == nil)
end)

test("a flight counts for both of them, and the furthest is kept", function()
	local tally = TallyService.new()
	tally:Start()
	local a, b = person(1, "Ann", "Kaiju"), person(2, "Bo", "Human")
	local function fly(distance: number)
		b.Character.from, b.Character.at = { x = 10 }, 10 + distance
		b.Character.flung.Fire()
	end
	fly(300)
	tally:Begin()
	fly(120)
	fly(80)
	tally:Settle({ [a] = "Kaiju", [b] = "Commander" }, 0, false)
	assert(tile(tally:CardFor(a), "Flung").value == 2)
	assert(tile(tally:CardFor(b), "Furthest").value == 120)
end)

-- With the real clock, because it is the next look at the body that ends it.
test("a flight that ends in a save, or in another flight, is over and paid once", function()
	local tally = TallyService.new()
	tally:Start()
	local a, b = person(1, "Ann", "Kaiju"), person(2, "Bo", "Human")
	local body, paid = b.Character, {} :: { number }
	local seen = body.GetAttribute
	function body.GetAttribute(self: any, attribute: string): any
		return if attribute == "FlungFrom" then seen(self, attribute) else nil
	end
	tally:SetFlightCallback(function(_, metres: number)
		table.insert(paid, metres)
	end)
	tally:Begin()
	local function fly(from: number, to: number)
		body.from, body.at = { x = from }, to
		task.spawn(body.flung.Fire)
	end
	fly(10, 60)
	-- They have got hold of its back, which carries them off.
	body.from, body.at = nil, 900
	task.wait(0.4)
	assert(#paid == 1 and paid[1] == 50, `{#paid} paid, {paid[1]} metres`)
	-- Shaken off and thrown again before anybody has looked.
	fly(20, 50)
	fly(300, 340)
	task.wait(0.4)
	assert(#paid == 2 and paid[2] == 30, `{#paid} paid, {paid[2]} metres`)
	body.from = nil
	task.wait(0.4)
	assert(#paid == 3 and paid[3] == 40, `{#paid} paid, {paid[3]} metres`)
	tally:Settle({ [a] = "Kaiju", [b] = "Commander" }, 0, false)
	assert(tile(tally:CardFor(a), "Flung").value == 3)
	assert(tile(tally:CardFor(b), "Furthest").value == 50)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
