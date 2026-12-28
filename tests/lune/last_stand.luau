--!strict

-- The last act of a round (LastStandRules): when it comes, what comes with it, from where.
-- How often each side wins with it is in tools/balance/last_stand.luau.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/last_stand.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
-- What the server has written for everybody to read.
local written = {} :: { [string]: any }
local storage = {
	GetAttribute = function(_, name: string): any
		return written[name]
	end,
	SetAttribute = function(_, name: string, value: any)
		written[name] = value
	end,
}
local game = {
	GetService = function()
		return storage
	end,
}
local function load(name: string): any
	return luau.load(fs.readFile(`src/shared/{name}.luau`), {
		debugName = name,
		environment = { game = game, Vector3 = Vector3 } :: any,
	})()
end
local Rules = load("LastStandRules")
local UnitContract = load("UnitContract")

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

test("it comes when one of several cities is left, and there is time for it", function()
	assert(Rules.IsDue(3, 1, 300))
	assert(Rules.IsDue(2, 1, Rules.LeastLeft))
	assert(not Rules.IsDue(3, 2, 300), "two are left")
	assert(not Rules.IsDue(3, 0, 300), "none is left")
	assert(not Rules.IsDue(1, 1, 300), "there was only ever one")
	assert(not Rules.IsDue(3, 1, Rules.LeastLeft - 1), "it is nearly over")
	-- The last minute has a word of its own.
	assert(Rules.LeastLeft > 60)
end)

test("the more commanders, the less they get for nothing", function()
	local function count(kind: string): number
		local units = 0
		for _, wave in Rules.Waves[kind] do
			units += #wave
		end
		return units
	end
	assert(Rules.KindOf(true, 0) == "Alone")
	assert(Rules.KindOf(true, 1) == "People" and Rules.KindOf(true, 2) == "People")
	assert(Rules.KindOf(true, 3) == "Crowd" and Rules.KindOf(true, 5) == "Crowd")
	assert(Rules.KindOf(false, 1) == "Computer" and Rules.KindOf(false, 4) == "Computer")
	assert(count("Alone") > count("People") and count("People") > count("Crowd"))
	for kind in Rules.Waves do
		assert(count(kind) <= Rules.MostAlive, kind)
	end
end)

test("two or three waves of units that there are, a few seconds apart", function()
	for kind, waves in Rules.Waves do
		assert(#waves == 2 or #waves == 3, kind)
		for _, wave in waves do
			assert(#wave * Rules.UnitSeconds < Rules.WaveSeconds, "one is out before the next")
			for _, unitId in wave do
				local unit = UnitContract.Get(unitId)
				assert(unit and unit.range > 0, unitId)
			end
		end
		assert(Rules.WavesBy(kind, -1) == 0)
		assert(Rules.WavesBy(kind, 0) == 1)
		assert(Rules.WavesBy(kind, Rules.WaveSeconds - 0.1) == 1)
		assert(Rules.WavesBy(kind, Rules.WaveSeconds) == 2)
		assert(Rules.WavesBy(kind, 600) == #waves, "and no more after that")
	end
end)

test("a tank sets out on the kaiju's side, where nobody sees it appear", function()
	local streets = {}
	for x = -400, 400, 100 do
		table.insert(streets, Vector3.new(x, 0, 0))
	end
	local kaiju = Vector3.new(1000, 0, 0)
	assert(Rules.SetOut(streets, kaiju, {}, {}).X == 400, "the nearest")
	assert(Rules.SetOut(streets, kaiju, {}, { Vector3.new(400, 5, 0) }).X == 300, "one is there")
	assert(Rules.SetOut(streets, kaiju, { Vector3.new(400, 0, 0) }, {}).X == 200, "somebody looks")
	-- With the kaiju in the middle of the city, at the edge of it.
	local edge = Rules.SetOut(streets, Vector3.zero, {}, {})
	assert(math.abs(edge.X) == 400)
	assert(Rules.SetOut({ Vector3.zero }, Vector3.zero, {}, {}) == nil, "nowhere to hide")
	assert(Rules.SetOut({}, kaiju, {}, {}) == nil)
end)

test("the kaiju gets something for it, only while it lasts", function()
	assert(not Rules.IsOn() and Rules.Chain() == 1 and Rules.Wait() == 1)
	assert(not Rules.IsAt("a"))
	written[Rules.Attribute.At], written[Rules.Attribute.City] = 12, "a"
	assert(Rules.IsOn() and Rules.IsAt("a") and not Rules.IsAt("b"))
	assert(Rules.Chain() == 2 and Rules.Wait() < 1 and Rules.Wait() > 0.4)
	table.clear(written)
	assert(not Rules.IsOn() and Rules.Chain() == 1)
end)

test("what is said can be read in the middle of a fight", function()
	for side, words in Rules.Say do
		assert(#words <= 60, side)
	end
	assert(#Rules.Coming <= 20)
end)

-- The service itself, through whole rounds, with something simple in place of the rest -------

local now = 100
local cores, cities, secondsLeft, phase = 3, 3, 400, "Active"
local alive, marched, recharged, told = 0, {} :: { string }, 0, 0
local raised, wrecks = 0, 4
local kaijuPlayer: any = {}
local people = {} :: { any }
local body = {
	GetPivot = function()
		return { Position = Vector3.new(900, 0, 0) }
	end,
}
local modules: { [string]: any } = {
	LastStandRules = Rules,
	KaijuLocator = {
		Character = function()
			return body
		end,
	},
	PlayerRole = {
		IsHuman = function(player: any)
			return player.isHuman
		end,
	},
}
local function path(name: string): any
	return setmetatable({ last = name }, {
		__index = function(_, key: string)
			return path(key)
		end,
	})
end
local beat: ((dt: number) -> ())? = nil
local services: { [string]: any } = {
	Players = {
		GetPlayers = function()
			return people
		end,
	},
	RunService = {
		Heartbeat = {
			Connect = function(_, run: (dt: number) -> ())
				beat = run
				return { Disconnect = function() end }
			end,
		},
	},
	Workspace = {
		GetServerTimeNow = function()
			return now
		end,
	},
	ReplicatedStorage = setmetatable({}, {
		__index = function(_, key: string)
			return (storage :: any)[key] or path(key)
		end,
	}),
}
local Service = luau.load(fs.readFile("src/server/Services/LastStandService.luau"), {
	debugName = "LastStandService",
	environment = {
		game = {
			GetService = function(_, name: string)
				return services[name]
			end,
		},
		os = {
			clock = function()
				return now
			end,
		},
		typeof = roblox.typeof or typeof,
		require = function(at: any)
			return modules[rawget(at, "last")]
		end,
	} :: any,
})()
local service = Service.new({
	roundService = {
		GetPhase = function()
			return phase
		end,
		GetActiveSeconds = function()
			return 0, secondsLeft
		end,
	},
	cityCoreService = {
		GetActiveCityCount = function()
			return cities
		end,
		GetAliveCoreCount = function()
			return cores
		end,
		GetActiveCityIds = function()
			return { "a", "b", "c" }
		end,
		IsCityStanding = function(_, cityId: string)
			return cityId == "c" and cores > 0
		end,
	},
	turretService = {
		WrecksOf = function()
			return table.create(wrecks, "wreck")
		end,
		RaiseWreck = function()
			raised += 1
			return true
		end,
	},
	factoryService = {
		CountAlive = function()
			return alive
		end,
		MarchAll = function() end,
		March = function(_, cityId: string, unitId: string)
			assert(cityId == "c")
			table.insert(marched, unitId)
			alive += 1
			return true
		end,
		TellMarchers = function()
			told += 1
		end,
		MarchersAt = function()
			return if #marched > 0 then Vector3.new(500, 0, 0) else nil
		end,
	},
	combatService = {
		Recharge = function()
			recharged += 1
		end,
	},
	getKaijuPlayer = function()
		return kaijuPlayer
	end,
})
service:Start()

local function pass(seconds: number)
	for _ = 1, math.round(seconds / 0.1) do
		now += 0.1
		secondsLeft -= 0.1
		assert(beat)(0.1)
	end
end
local function newRound()
	service:Clear()
	cores, cities, secondsLeft, phase = 3, 3, 400, "Active"
	alive, recharged, told, raised = 0, 0, 0, 0
	table.clear(marched)
	service:Begin()
end

test("round after round it comes once, with all its waves, and leaves nothing behind", function()
	for _ = 1, 10 do
		newRound()
		pass(20)
		assert(not Rules.IsOn(), "three cities stand")
		cores = 1
		pass(Rules.AfterSeconds - 1)
		assert(not Rules.IsOn(), "the last one is still falling")
		pass(2)
		assert(Rules.IsAt("c") and recharged == 1)
		pass(1.5)
		assert(#marched >= 1 and #marched <= 3, "the first wave comes one by one")
		pass(40)
		assert(#marched == 9 and raised == wrecks and recharged == 1, `{#marched} {raised}`)
		assert(told > 5 and written[Rules.Attribute.Front] ~= nil)
		service:Clear()
		assert(next(written) == nil, "all of it is gone")
		pass(30)
		assert(#marched == 9 and not Rules.IsOn(), "and it does not start again")
	end
end)

test("nothing comes once a round is decided, or late, or with one city from the start", function()
	newRound()
	cores = 1
	pass(3)
	service:Clear()
	pass(20)
	assert(not Rules.IsOn() and #marched == 0, "decided while the city was falling")
	newRound()
	cores, secondsLeft = 1, Rules.LeastLeft + 3
	pass(20)
	assert(not Rules.IsOn(), "no time for it")
	newRound()
	cores, cities = 1, 1
	pass(20)
	assert(not Rules.IsOn(), "one city")
end)

test("no more units than there may be, and they come once there is room", function()
	newRound()
	cores, alive = 1, Rules.MostAlive
	pass(40)
	assert(Rules.IsOn() and #marched == 0)
	alive = Rules.MostAlive - 2
	pass(10)
	assert(#marched == 2)
	alive = 0
	pass(20)
	assert(#marched == 9)
end)

test("the computer's kaiju gets the smaller waves and needs no buttons made ready", function()
	kaijuPlayer = nil
	people = { { isHuman = true, GetAttribute = function() end } }
	newRound()
	cores = 1
	pass(40)
	assert(Rules.IsOn() and #marched == 4 and recharged == 0)
	service:Clear()
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
