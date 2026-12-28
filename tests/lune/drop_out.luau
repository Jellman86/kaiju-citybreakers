--!strict

-- Whoever drops out of a round and comes back while it is still going has not played it to
-- the end, unless they join in again. Runs the real RoundService with stand-ins around it.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/drop_out.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local function event(): any
	local listeners = {} :: { (...any) -> () }
	return {
		Connect = function(_self: any, run: (...any) -> ())
			table.insert(listeners, run)
			return { Disconnect = function() end }
		end,
		Fire = function(_self: any, ...: any)
			for _, run in listeners do
				run(...)
			end
		end,
	}
end

local here = {} :: { any }
local Players: any = { PlayerAdded = event(), PlayerRemoving = event() }
function Players.GetPlayers(): { any }
	return here
end
function Players.GetPlayerByUserId(_self: any, id: number): any
	for _, one in here do
		if one.UserId == id then
			return one
		end
	end
	return nil
end

local function arrive(id: number, name: string): any
	local one = { UserId = id, DisplayName = name }
	table.insert(here, one)
	Players.PlayerAdded:Fire(one)
	return one
end
local function leave(one: any)
	table.remove(here, table.find(here, one))
	Players.PlayerRemoving:Fire(one)
end

-- What the cards and the run are told at the end.
local settled: { [any]: string } = {}
local finished: any = nil

local function nothing() end
local quiet = {
	__index = function()
		return nothing
	end,
}
local modules: { [string]: any } = {
	TallyService = {
		new = function()
			return setmetatable({
				Settle = function(_self: any, sides: any)
					settled = sides
				end,
			}, quiet)
		end,
	},
	RunBook = {
		new = function()
			return setmetatable({
				Finish = function(_self: any, result: any)
					finished = result
				end,
			}, quiet)
		end,
	},
}
local function path(name: string): any
	return setmetatable({ last = name }, {
		__index = function(_self: any, key: string)
			return path(key)
		end,
	})
end

local RoundService = luau.load(fs.readFile("src/server/Services/RoundService.luau"), {
	debugName = "RoundService",
	environment = {
		-- Its own loop is left out: a round is put in its middle by hand.
		task = { spawn = nothing, wait = nothing },
		workspace = {
			GetServerTimeNow = function()
				return 1000
			end,
		},
		game = {
			GetService = function(_self: any, name: string): any
				return if name == "Players" then Players else path(name)
			end,
		},
		script = path("script"),
		require = function(at: any): any
			return modules[rawget(at, "last")] or setmetatable({}, quiet)
		end,
	} :: { [string]: any },
})() :: any

local function begin(): (any, any, any)
	table.clear(here)
	local service = RoundService.new({ FireClient = nothing, FireAllClients = nothing })
	service._shareRun = nothing
	service._publish = nothing
	service._sendToPlayer = nothing
	service:Start()
	local kaiju, joe = arrive(1, "Kim"), arrive(2, "Joe")
	service._kaijuUserId = 1
	service._assignedCities = { ["2"] = "Harbor" }
	service._winnerTeam = "Kaiju"
	service._phase = "Active"
	return service, kaiju, joe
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

test("both who stay have played it", function()
	local service, kaiju, joe = begin()
	service:_settleTally()
	assert(settled[kaiju] == "Kaiju" and settled[joe] == "Commander")
	assert(finished.sides[2] == "Commander" and not finished.isBroken)
end)

test("back in the lobby is not back in the round", function()
	local service, kaiju, joe = begin()
	leave(joe)
	local again = arrive(2, "Joe")
	service:_settleTally()
	assert(settled[kaiju] == "Kaiju" and settled[again] == nil, "a card for half a round")
	assert(finished.sides[2] == nil, "a loss for half a round")
	assert(finished.isBroken)
end)

test("whoever takes a city again has a part in it again", function()
	local service, _kaiju, joe = begin()
	leave(joe)
	local again = arrive(2, "Joe")
	service:RecordLateDefender(again, "Harbor")
	service:_settleTally()
	assert(settled[again] == "Commander" and finished.sides[2] == "Commander")
end)

test("leaving once it is decided takes nothing away", function()
	local service, _kaiju, joe = begin()
	service._phase = "Results"
	leave(joe)
	assert(next(service._quitters) == nil)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
