--!strict

-- Which map a new server builds next, and which one wins the vote (MapRoster).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/map_roster.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local attributes = {} :: { [string]: any }
local storage = {
	Shared = { KaijuRoster = "KaijuRoster" },
	GetAttribute = function(_: any, name: string): any
		return attributes[name]
	end,
	SetAttribute = function(_: any, name: string, value: any)
		attributes[name] = value
	end,
}
local MapRoster = luau.load(fs.readFile("src/shared/MapRoster.luau"), {
	debugName = "MapRoster",
	environment = {
		Color3 = roblox.Color3,
		game = {
			GetService = function()
				return storage
			end,
		},
		require = function()
			return {}
		end,
	} :: { [string]: any },
})() :: any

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

local ALL = { "island", "deep", "moon" }

test("with nobody asking, the maps are built in their own order", function()
	assert(MapRoster.BuildNext(ALL, {}) == 1)
	assert(MapRoster.BuildNext({ "deep", "moon" }, {}) == 1)
end)

test("the map people have voted for is built before one nobody wants", function()
	assert(MapRoster.BuildNext({ "deep", "moon" }, { "moon" }) == 2)
	assert(MapRoster.BuildNext(ALL, { "island", "moon", "moon" }) == 3)
end)

test("a vote for a finished map, or for nothing, changes nothing", function()
	assert(MapRoster.BuildNext({ "deep", "moon" }, { "island", 7, "?" }) == 1)
end)

test("a level vote goes to the one that comes first", function()
	assert(MapRoster.BuildNext(ALL, { "moon", "deep" }) == 2)
end)

test("with nobody asking it is the same map again, once there is one", function()
	assert(MapRoster.Usual().id == "island", "nothing is finished yet")
	MapRoster.SetReady("deep")
	assert(MapRoster.Usual().id == "deep", "the only one there is")
	MapRoster.SetReady("island")
	assert(MapRoster.Usual().id == "island")
	MapRoster.SetReady("moon")
	MapRoster.SetInPlay(MapRoster.Get("moon"))
	assert(MapRoster.Usual().id == "moon")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
