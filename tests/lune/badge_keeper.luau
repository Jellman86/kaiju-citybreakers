--!strict

-- Who gets which badge (BadgeBook), and how the server gives them out and knows by them who
-- has been here before (BadgeKeeper).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/badge_keeper.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local task = require("@lune/task")

local Book = luau.load(fs.readFile("src/server/Services/BadgeBook.luau"), {
	debugName = "BadgeBook",
})() :: any

-- The same with every badge made, whether they are or not.
local NUMBERS: { [string]: number } = {}
do
	local at = 100
	for key in Book.Ids do
		at += 1
		NUMBERS[key] = at
	end
end
local TestBook = {
	Ids = NUMBERS,
	ForRound = Book.ForRound,
	Made = function()
		local made = {}
		for _, id in NUMBERS do
			table.insert(made, id)
		end
		return made
	end,
	KeyOf = function(id: number): string?
		for key, other in NUMBERS do
			if other == id then
				return key
			end
		end
		return nil
	end,
}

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

-- A server with Roblox behind it. `mishaps` is how many calls go wrong before one works.
local function server(owned: { [number]: { string } }?, mishaps: number?): any
	local here = {} :: { any }
	local Players = {
		PlayerAdded = event(),
		PlayerRemoving = event(),
		GetPlayers = function()
			return here
		end,
	}
	local left = mishaps or 0
	local given, known, warned = {} :: { string }, {} :: { string }, 0
	local function stumble()
		if left > 0 then
			left -= 1
			error("Roblox is away")
		end
	end
	local Keeper = luau.load(fs.readFile("src/server/Services/BadgeKeeper.luau"), {
		debugName = "BadgeKeeper",
		environment = {
			script = { Parent = { BadgeBook = "BadgeBook" } },
			game = {
				GetService = function(_: any, name: string): any
					return if name == "Players"
						then Players
						else { Shared = { PlayerRole = "PlayerRole" } }
				end,
			},
			require = function(name: string): any
				return if name == "BadgeBook"
					then TestBook
					else {
						IsKaiju = function(player: any)
							return player.role == "Kaiju"
						end,
						IsHuman = function(player: any)
							return player.role == "Human"
						end,
					}
			end,
			task = {
				spawn = task.spawn,
				wait = function() end,
			},
			warn = function()
				warned += 1
			end,
		} :: { [string]: any },
	})() :: any
	local keeper = Keeper.new(function(player)
		table.insert(known, player.name)
	end, {
		owned = function(userId: number, ids: { number }): { number }
			stumble()
			assert(#ids == 10, "it has to ask for all of them")
			local list = {}
			for _, key in (owned or {})[userId] or {} do
				table.insert(list, NUMBERS[key])
			end
			return list
		end,
		award = function(userId: number, id: number)
			stumble()
			table.insert(given, `{userId}:{TestBook.KeyOf(id)}`)
		end,
	})
	keeper:Start()
	return {
		keeper = keeper,
		join = function(id: number, name: string, role: string?): any
			local player = { UserId = id, name = name, role = role, Parent = Players }
			table.insert(here, player)
			Players.PlayerAdded.Fire(player)
			return player
		end,
		leave = function(player: any)
			table.remove(here, assert(table.find(here, player)))
			player.Parent = nil
			Players.PlayerRemoving.Fire(player)
		end,
		stumble = function(times: number)
			left = times
		end,
		given = function(): string
			table.sort(given)
			return table.concat(given, " ")
		end,
		known = function(): string
			return table.concat(known, " ")
		end,
		warned = function(): number
			return warned
		end,
	}
end

test("ten badges, and no number twice", function()
	local count, seen = 0, {}
	for key, id in Book.Ids do
		count += 1
		assert(id == 0 or not seen[id], key)
		seen[id] = true
		assert(id == 0 or Book.KeyOf(id) == key, key)
	end
	assert(count == 10, `{count}`)
	assert(Book.KeyOf(0) == nil, "one that has not been made is nobody's")
end)

test("what a round is worth", function()
	local function worth(...: any): string
		return table.concat(Book.ForRound(...), " ")
	end
	assert(worth(true, true, "island") == "First Smashed")
	assert(worth(true, false, "island") == "First")
	assert(worth(false, false, "deep") == "First Saved Deep")
	assert(worth(false, true, "moon") == "First Moon")
end)

test("everybody who played gets theirs, and nobody who watched", function()
	local on = server()
	on.join(1, "Ann", "Kaiju")
	on.join(2, "Bo", "Human")
	on.join(3, "Cy")
	on.keeper:Finished(true, "moon")
	assert(on.given() == "1:First 1:Moon 1:Smashed 2:First 2:Moon", on.given())
	-- The next round only brings what is new.
	on.keeper:Finished(false, "island")
	assert(on.given() == "1:First 1:Moon 1:Smashed 2:First 2:Moon 2:Saved", on.given())
end)

test("nobody is given what they have", function()
	local on = server({ [1] = { "First", "Nest" } })
	local ann = on.join(1, "Ann", "Kaiju")
	on.keeper:Earn(ann, "Nest")
	on.keeper:Earn(ann, "Grown")
	on.keeper:Earn(ann, "Grown")
	on.keeper:Earn(nil, "Grown")
	assert(on.given() == "1:Grown", on.given())
end)

test("whoever has the first one has played before, and nobody else", function()
	local on = server({ [1] = { "Moon", "First" }, [2] = { "Treasure" } })
	on.join(1, "Ann")
	on.join(2, "Bo")
	on.join(3, "Cy")
	assert(on.known() == "Ann", on.known())
end)

test("it asks again when Roblox does not answer", function()
	local on = server({ [1] = { "First" } }, 2)
	local ann = on.join(1, "Ann")
	assert(on.known() == "Ann" and on.warned() == 0)
	on.stumble(2)
	on.keeper:Earn(ann, "Pilot")
	assert(on.given() == "1:Pilot" and on.warned() == 0)
end)

test("without an answer they are new, and what they missed they can still earn", function()
	local on = server({ [1] = { "First" } }, 3)
	local ann = on.join(1, "Ann")
	assert(on.known() == "" and on.warned() == 1)
	on.stumble(3)
	on.keeper:Earn(ann, "Pilot")
	assert(on.given() == "" and on.warned() == 2)
	on.keeper:Earn(ann, "Pilot")
	assert(on.given() == "1:Pilot", on.given())
end)

test("nothing is kept of somebody who left", function()
	local on = server()
	local ann = on.join(1, "Ann")
	on.leave(ann)
	assert(next(on.keeper._has) == nil)
	on.keeper:Earn(ann, "Pilot")
	assert(on.given() == "")
end)

print(`badge keeper: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
