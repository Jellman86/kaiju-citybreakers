--!strict

-- Run via: lune run tests/lune/ground_ring.luau
-- The ring round a treasure is asked for fifteen times a second. It has to look right after
-- every change, and cost nothing in between.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3, CFrame, Color3 = roblox.Vector3, roblox.CFrame, roblox.Color3
local BLUE, GOLD = Color3.new(0, 0, 1), Color3.new(1, 0.8, 0)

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

type World =
	{ ring: any, parts: { any }, writes: number, rays: number, clock: number, here: number }

-- `here` is how far east the ground has streamed in.
local function newWorld(): World
	local world = { parts = {}, writes = 0, rays = 0, clock = 100, here = math.huge } :: World
	local anything
	anything = setmetatable({}, {
		__index = function()
			return anything
		end,
	})
	local workspace = { Terrain = {} } :: any
	function workspace.Raycast(_: any, from: any): any
		world.rays += 1
		return if from.X < world.here then { Position = Vector3.new(from.X, 7, from.Z) } else nil
	end
	local module = luau.load(fs.readFile("src/client/World/GroundRing.luau"), {
		debugName = "GroundRing",
		environment = {
			math = math,
			table = table,
			Vector3 = Vector3,
			CFrame = CFrame,
			Enum = anything,
			RaycastParams = {
				new = function()
					return {}
				end,
			},
			Instance = {
				new = function()
					local values = {}
					local part = setmetatable({}, {
						__index = values,
						__newindex = function(_, key, value)
							world.writes += 1
							values[key] = value
						end,
					})
					table.insert(world.parts, part)
					return part
				end,
			},
			os = {
				clock = function()
					return world.clock
				end,
			},
			game = {
				GetService = function()
					return workspace
				end,
			},
		} :: any,
	})() :: any
	world.ring = module.new("Test", {})
	world.writes = 0
	return world
end

test("It is painted as far round as it has been taken", function()
	local world = newWorld()
	for _, share in { 0.5, 0.25, 1, 0 } do
		world.ring.Paint(share, BLUE, GOLD, 0.3)
		for index, part in world.parts do
			local isTaken = index <= share * #world.parts
			assert(part.Color == if isTaken then BLUE else GOLD, `colour of {index} at {share}`)
			assert(part.Transparency == if isTaken then 0 else 0.3, `{index} at {share}`)
		end
	end
end)

test("Hidden, it is gone, and it comes back as it was", function()
	local world = newWorld()
	world.ring.Paint(0.5, BLUE, GOLD, 0.3)
	world.ring.Hide()
	for _, part in world.parts do
		assert(part.Transparency == 1)
	end
	world.ring.Paint(0.5, BLUE, GOLD, 0.3)
	assert(world.parts[1].Transparency == 0 and world.parts[40].Transparency == 0.3)
end)

test("Nothing is written while nothing changes", function()
	local world = newWorld()
	local center = Vector3.new(10, 0, 20)
	world.ring.Hide()
	assert(world.writes == 0, "it starts out hidden")
	world.ring.Lay(center, 30)
	world.ring.Paint(0.5, BLUE, GOLD, 0.3)
	local writes, rays = world.writes, world.rays
	for _ = 1, 15 do
		world.clock += 1 / 15
		world.ring.Lay(Vector3.new(10, 0, 20), 30)
		world.ring.Paint(0.5, BLUE, GOLD, 0.3)
	end
	assert(world.writes == writes and world.rays == rays)
end)

test("It is laid again for another place, another size, and ground that comes late", function()
	local world = newWorld()
	local center = Vector3.new(0, 0, 0)
	world.here = 5
	world.ring.Lay(center, 30)
	assert(world.parts[10].CFrame.Position.Y == 0.5, "no ground there yet")
	world.here = math.huge
	world.ring.Lay(center, 30)
	assert(world.rays == 40, "not at once")
	world.clock += 0.6
	world.ring.Lay(center, 30)
	assert(world.parts[10].CFrame.Position.Y == 7.5, "now there is")
	world.clock += 60
	world.ring.Lay(center, 30)
	assert(world.rays == 80, "and that is that")
	world.ring.Lay(center, 44)
	assert(world.rays == 120, "another size")
	world.ring.Lay(center + Vector3.new(500, 0, 0), 44)
	assert(world.rays == 160, "another place")
	assert(world.parts[1].CFrame.Position.X > 400)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
