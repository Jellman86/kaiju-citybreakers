--!strict

-- How many guns a commander may build and where: a full set in any city that is in the round
-- and still stands, on top of what its own commander has there (TurretPlacementRules, CityPlay).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/gun_limits.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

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

local Vector3 = roblox.Vector3
local HARBOUR, CENTRE, TITAN =
	Vector3.new(0, 0, 0), Vector3.new(1000, 0, 0), Vector3.new(2000, 0, 0)
local CITIES = {
	{ cityId = "Harbour", at = HARBOUR },
	{ cityId = "Centre", at = CENTRE },
	{ cityId = "Titan", at = TITAN },
}
local TURRET = {
	Tag = "Turret",
	Attribute = {
		OwnerUserId = "OwnerUserId",
		CaptureState = "CaptureState",
		IsRuntimePlaced = "IsRuntimePlaced",
	},
	State = { Destroyed = "Destroyed", Owned = "Owned" },
}

local homes: { [number]: string } = {}
local guns: { any } = {}
local shared: { [string]: any } = {}

local SERVICES: { [string]: any } = {
	CollectionService = {
		GetTagged = function(_: any, _tag: string)
			return guns
		end,
	},
	Players = {
		GetPlayerByUserId = function(_: any, userId: number): any
			local home = homes[userId]
			return if home
				then {
					GetAttribute = function()
						return home
					end,
				}
				else nil
		end,
	},
	ReplicatedStorage = {
		GetAttribute = function(_: any, name: string)
			return shared[name]
		end,
		SetAttribute = function(_: any, name: string, value: any)
			shared[name] = value
		end,
	},
}
local function names(): any
	return setmetatable({}, {
		__index = function(_: any, name: string): any
			return if name == "World" or name == "Shared" or name == "Parent" then names() else name
		end,
	}) :: any
end
local modules: { [string]: any } = {
	WorldPlan = {
		CityAt = function(position: any): any
			for _, city in CITIES do
				if (city.at - position).Magnitude < 400 then
					return city
				end
			end
			return nil
		end,
	},
	TurretContract = TURRET,
}
local function load(path: string): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = setmetatable({
			game = {
				GetService = function(_: any, name: string)
					return SERVICES[name]
				end,
			},
			script = names(),
			workspace = {},
			OverlapParams = {
				new = function(): any
					return {}
				end,
			},
			require = function(name: string): any
				return modules[name] or {}
			end,
			Vector3 = Vector3,
			CFrame = roblox.CFrame,
			Color3 = roblox.Color3,
			Enum = roblox.Enum,
		}, { __index = _G }) :: any,
	})() :: any
end
modules.Config = load("src/shared/Config.luau")
modules.CityPlay = load("src/shared/CityPlay.luau")
local CityPlay = modules.CityPlay
local Rules = load("src/shared/TurretPlacementRules.luau")
local limits = modules.Config.Turrets
local EACH, MOST = limits.MaximumPlacedPerPlayer, limits.MaximumPlacedPerCity

local function build(owner: number, at: any, count: number, state: string?)
	for _ = 1, count do
		table.insert(guns, {
			IsA = function()
				return true
			end,
			IsDescendantOf = function()
				return true
			end,
			GetAttribute = function(_: any, name: string): any
				if name == "OwnerUserId" then
					return owner
				elseif name == "CaptureState" then
					return state or "Owned"
				end
				return true
			end,
			GetPivot = function()
				return { Position = at }
			end,
		})
	end
end
local function begin()
	table.clear(guns)
	homes = { [1] = "Harbour", [2] = "Centre", [3] = "Titan", [4] = "Titan" }
end

test("a commander has a full set of guns in a city, and no more", function()
	begin()
	build(1, HARBOUR, EACH - 1)
	assert(Rules.FullProblem(1, HARBOUR) == nil)
	build(1, HARBOUR, 1)
	assert(Rules.FullProblem(1, HARBOUR) ~= nil)
end)

test("and another one in somebody else's, however many that commander has there", function()
	begin()
	build(1, HARBOUR, EACH)
	build(2, CENTRE, EACH)
	for _ = 1, EACH do
		assert(Rules.FullProblem(1, CENTRE) == nil)
		build(1, CENTRE, 1)
	end
	assert(Rules.FullProblem(1, CENTRE) ~= nil)
end)

test("a wreck takes nobody's place", function()
	begin()
	build(1, HARBOUR, EACH, "Destroyed")
	assert(Rules.FullProblem(1, HARBOUR) == nil)
end)

test("whoever comes to help leaves room for a city's own commander", function()
	begin()
	local helpers = 0
	for _, helper in { 1, 3, 4 } do
		while Rules.FullProblem(helper, CENTRE) == nil do
			build(helper, CENTRE, 1)
			helpers += 1
		end
	end
	assert(helpers == MOST - EACH, `{helpers} from those who help`)
	for _ = 1, EACH do
		assert(Rules.FullProblem(2, CENTRE) == nil)
		build(2, CENTRE, 1)
	end
	assert(#guns == MOST)
	assert(Rules.FullProblem(2, CENTRE) ~= nil)
end)

test("only a city that is in the round and stands can be built in", function()
	CityPlay.Set("Harbour", "Standing")
	CityPlay.Set("Centre", "Fallen")
	assert(CityPlay.BuildProblem("Harbour") == nil)
	assert(CityPlay.BuildProblem("Centre") == "THIS CITY HAS FALLEN")
	assert(CityPlay.BuildProblem("Titan") == "THE KAIJU IS NOT AFTER THIS CITY")
	assert(CityPlay.BuildProblem(nil) == "ONLY IN A CITY")
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
