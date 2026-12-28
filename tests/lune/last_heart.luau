--!strict

-- The heart of the last city (RoundService.HoldWin): the round is won as it comes out and over
-- when it lands, and nothing in between changes that or keeps it from ending.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/last_heart.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

-- Turned by hand, a quarter of a second for each time the round waits.
local now = 0
local onTick: (at: number) -> () = function() end
local attributes = {} :: { [string]: any }

local Storage = { Shared = {} :: any }
setmetatable(Storage.Shared, {
	__index = function(_: any, name: string)
		return name
	end,
})
function Storage.GetAttribute(_: any, name: string): any
	return attributes[name]
end
function Storage.SetAttribute(_: any, name: string, value: any)
	attributes[name] = value
end

local loaded = {} :: { [string]: any }
local environment = {
	game = {
		GetService = function(_: any, name: string): any
			return if name == "Players"
				then {
					GetPlayers = function()
						return {}
					end,
					GetPlayerByUserId = function()
						return nil
					end,
				}
				else Storage
		end,
	},
	script = {
		Parent = {
			PlayerReadiness = "PlayerReadiness",
			RunBook = "RunBook",
			TallyService = "TallyService",
			Parent = { World = { LastBlow = "LastBlow" } },
		},
	},
	workspace = {
		GetServerTimeNow = function()
			return now
		end,
	},
	os = {
		clock = function()
			return now
		end,
	},
	task = {
		wait = function(seconds: number)
			now += seconds
			onTick(now)
		end,
	},
	print = function() end,
	require = function(name: string): any
		return loaded[name] or {}
	end,
} :: { [string]: any }

local function load(path: string, name: string): any
	loaded[name] = luau.load(fs.readFile(path), {
		debugName = name,
		environment = environment,
	})()
	return loaded[name]
end

local HeartRules = load("src/shared/HeartRules.luau", "HeartRules")
load("src/shared/FinishRules.luau", "FinishRules")
load("src/shared/RunRules.luau", "RunRules")
load("src/shared/LastMinute.luau", "LastMinute")
local LastBlow = load("src/server/World/LastBlow.luau", "LastBlow")
loaded.Config = { Round = { Stage1MobilizationSeconds = 1e6 } }
loaded.CoreShield = {
	IsUnderAttack = function()
		return false
	end,
}
loaded.GameMode = {
	IsRuin = function()
		return false
	end,
}
loaded.PlayerReadiness = { ClearAwake = function() end, NoteAwake = function() end }
loaded.RoundLength = {
	For = function()
		return 100
	end,
}
loaded.TallyService = {
	new = function()
		return { Begin = function() end, Count = function() end }
	end,
}
loaded.RunBook = {
	new = function()
		return {}
	end,
}
local RoundService = load("src/server/Services/RoundService.luau", "RoundService")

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

type Game = { service: any, cities: { string }, isEmpty: boolean, falls: number }

-- A round of a hundred seconds with this many cities still up.
local function begin(standing: number): Game
	now = 0
	table.clear(attributes)
	LastBlow.Clear()
	local own: Game = {
		service = RoundService.new({ FireAllClients = function() end }),
		cities = table.create(standing, "Critical"),
		isEmpty = false,
		falls = 0,
	}
	own.service:SetHooks({
		onActiveStart = function() end,
		onActiveEnd = function() end,
		hasParticipants = function()
			return not own.isEmpty
		end,
		getKaijuHealth = function()
			return 100, 100
		end,
		getCoreSnapshots = function()
			local list = {}
			for _, state in own.cities do
				table.insert(list, { state = state })
			end
			return list
		end,
		areAllCoresDestroyed = function()
			for _, state in own.cities do
				if state ~= "Destroyed" then
					return false
				end
			end
			return true
		end,
	})
	own.service._running = true
	return own
end

-- As a core coming down does it (CityCoreService).
local function fall(own: Game)
	own.falls += 1
	own.cities[#own.cities] = "Destroyed"
	LastBlow.NoteCity("Heart")
	own.service:RecordCoreDestroyed(nil)
end

-- Plays it to the end, with the heart torn out after `at` seconds and `next` asked each time.
local function play(own: Game, at: number, next: ((since: number) -> ())?): number
	onTick = function(time)
		if time == at then
			assert(
				own.service:HoldWin(function()
					fall(own)
				end),
				"it is the last"
			)
		elseif time > at and next then
			next(time - at)
		end
		assert(time < 200, "it never ended")
	end
	own.service:_runActive()
	return now
end

local function assertWon(own: Game)
	assert(own.service._winnerTeam == "Kaiju", own.service._winnerTeam)
	assert(own.service._finish and own.service._finish.kind == "Heart", "with the heart")
	assert(own.falls == 1, `the city fell {own.falls} times`)
	assert(not own.service._forfeit and not own.service._isTimeUp)
	assert(not own.service:IsWinHeld() and attributes[HeartRules.LastAttribute] == nil)
end

test("the round goes on until the heart has landed, and is over then", function()
	local own = begin(1)
	local ended = play(own, 20, function(since)
		assert(own.falls == 0 and attributes[HeartRules.LastAttribute] == true)
		if since == 4 then
			own.service:LandHeart()
			own.service:LandHeart()
		end
	end)
	assert(ended == 24, `{ended}`)
	assertWon(own)
end)

test("one that never lands ends it all the same", function()
	local own = begin(1)
	local ended = play(own, 20)
	assert(ended <= 20 + HeartRules.LastLimitSeconds + 0.5, `{ended}`)
	assertWon(own)
end)

test("the clock does not take it away", function()
	local own = begin(1)
	assert(play(own, 99, function(since)
		if since == 4 then
			own.service:LandHeart()
		end
	end) == 103)
	assertWon(own)
end)

test("nothing hurts the kaiju, and losing it or its player is too late", function()
	for _, forfeits in { false, true } do
		local own = begin(1)
		local body = { Health = 10, TakeDamage = function() end }
		play(own, 20, function(since)
			assert(LastBlow.Strike(body, 50, "Shot") == 0)
			if since == 2 then
				own.service:EndRoundEarly("Defenders", "gone", forfeits)
			end
		end)
		assert(now == 22)
		assertWon(own)
	end
end)

test("a city that will not fall is won too", function()
	local own = begin(1)
	onTick = function(time)
		if time == 20 then
			own.service:HoldWin(function()
				error("stuck")
			end)
		end
		assert(time < 200, "it never ended")
	end
	own.service:_runActive()
	assert(own.service._winnerTeam == "Kaiju" and own.service._finish.kind == "Heart")
end)

test("with everybody gone there is nobody to wait for", function()
	local own = begin(1)
	assert(play(own, 20, function()
		own.isEmpty = true
	end) < 21)
	assert(own.service._abandoned and not own.service:IsWinHeld())
end)

test("only the last city, once, and only while there is a round", function()
	local own = begin(2)
	local function never() end
	assert(not own.service:HoldWin(never), "no round yet")
	onTick = function(time)
		if time == 10 then
			assert(not own.service:HoldWin(never), "there is another city")
			own.cities[2] = "Destroyed"
			assert(own.service:HoldWin(function()
				own.cities[1] = "Destroyed"
				own.service:RecordCoreDestroyed(nil)
			end))
			assert(not own.service:HoldWin(never), "it is out already")
			own.service:LandHeart()
			assert(not own.service:HoldWin(never), "it is over")
		end
		assert(time < 200, "it never ended")
	end
	own.service:_runActive()
	assert(own.service._winnerTeam == "Kaiju")
end)

print(`last_heart: {passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
