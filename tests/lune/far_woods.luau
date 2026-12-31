--!strict

-- Run via: lune run tests/lune/far_woods.luau
-- The woods on the far hills are gone through a few squares each frame. Once all of them
-- stand there is nothing left to do until the camera moves on, or more ground arrives.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local QUALITY = 0.4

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

-- `here` is how far east the ground has streamed in.
local function newWorld(): any
	local world = { rays = 0, clock = 100, here = math.huge, standing = {} } :: any
	local grass = {}
	local workspace = {
		Terrain = {},
		Raycast = function(_: any, from: any): any
			world.rays += 1
			return if from.X < world.here
				then {
					Position = Vector3.new(from.X, 40, from.Z),
					Normal = Vector3.yAxis,
					Material = grass,
				}
				else nil
		end,
	}
	local function wood(): any
		local values = { Size = Vector3.new(60, 40, 60) } :: any
		return setmetatable({
			Destroy = function(self: any)
				world.standing[self] = nil
			end,
		}, {
			__index = values,
			__newindex = function(self, key, value)
				values[key] = value
				if key == "Parent" then
					world.standing[self] = value and true or nil
				end
			end,
		})
	end
	local function always(value: any): () -> any
		return function()
			return value
		end
	end
	local plan = {
		Lairs = { StormPeak = { outerRadius = 0 }, Quarry = { rimRadius = 0 } },
		Woods = always(1),
		LairReach = always(1e6),
		WildAt = always(false),
		NestAt = always(false),
		AirbaseAt = always(false),
		OutpostAt = always(false),
		IsOpenCountry = always(true),
	}
	local Random = {
		new = function(): any
			return {
				NextNumber = function(_: any, low: number?, high: number?): number
					return ((low or 0) + (high or 1)) / 2
				end,
			}
		end,
	}
	local module = luau.load(fs.readFile("src/client/World/Woodland.luau"), {
		debugName = "Woodland",
		environment = {
			math = math,
			table = table,
			setmetatable = setmetatable,
			Vector2 = roblox.Vector2,
			Vector3 = Vector3,
			CFrame = roblox.CFrame,
			Random = Random,
			workspace = workspace,
			Enum = {
				Material = setmetatable({ Grass = grass }, {
					__index = function(self: any, key: string)
						local made = {}
						rawset(self, key, made)
						return made
					end,
				}),
				RaycastFilterType = {},
			},
			RaycastParams = { new = always({}) },
			os = {
				clock = function()
					return world.clock
				end,
			},
			game = {
				GetService = function()
					return {
						Shared = { World = { PropKit = { Clone = wood }, WorldPlan = plan } },
					}
				end,
			},
			require = function(module: any)
				return module
			end,
		} :: any,
	})() :: any
	world.woods = module.NewFar({})
	function world.run(seconds: number, camera: any, near: number)
		for _ = 1, seconds * 60 do
			world.clock += 1 / 60
			world.woods:Step(camera, near, QUALITY)
		end
	end
	function world.count(): number
		local count = 0
		for _ in world.standing do
			count += 1
		end
		return count
	end
	return world
end

local HERE = Vector3.new(10, 50, 10)

test("All of them come to stand, and then it rests", function()
	local world = newWorld()
	world.run(8, HERE, 300)
	local count = world.count()
	assert(count > 300, `{count} stand`)
	assert(world.woods._restsUntil == math.huge, "it goes on looking")
	world.run(3, HERE + Vector3.new(20, 5, -4), 300)
	assert(world.count() == count and world.woods._index == 1, "a few steps are nothing")
end)

test("Walking on brings the next ones and takes the last ones away", function()
	local world = newWorld()
	world.run(8, HERE, 300)
	local count = world.count()
	local far = HERE + Vector3.new(740, 0, 0)
	world.run(8, far, 300)
	assert(math.abs(world.count() - count) < 90, `{world.count()} where {count} stood`)
	for wood in world.standing do
		local away = ((wood.CFrame.Position - far) * Vector3.new(1, 0, 1)).Magnitude
		assert(away > 200 and away < 2300 * QUALITY + 74 * 5, `one stands {away} off`)
	end
end)

test("One is left of a move part of the way through", function()
	local world = newWorld()
	world.run(8, HERE, 300)
	local far = HERE + Vector3.new(148, 0, 0)
	-- Two moves close together, the second in the middle of what the first one started.
	world.run(0.05, far, 300)
	assert(world.woods._index > 1, "it has begun")
	world.run(8, HERE, 300)
	local fresh = newWorld()
	fresh.run(8, HERE, 300)
	local near = 0
	for wood in world.standing do
		local away = ((wood.CFrame.Position - HERE) * Vector3.new(1, 0, 1)).Magnitude
		near += if away < 300 - 74 * 1.5 then 1 else 0
	end
	assert(near == 0, `{near} stand where there are trees`)
	assert(world.count() >= fresh.count(), "some are missing")
end)

test("Real trees reaching further out take the place of the nearest", function()
	local world = newWorld()
	world.run(8, HERE, 300)
	local count = world.count()
	world.run(3, HERE, 600)
	assert(world.count() < count)
	world.run(3, HERE, 300)
	assert(world.count() == count)
end)

test("Ground that comes late gets its woods, without a ray for it in every frame", function()
	local world = newWorld()
	world.here = 0
	world.run(8, HERE, 300)
	local count = world.count()
	local rays = world.rays
	world.run(1, HERE, 300)
	local cells = math.pi * (2300 * QUALITY / 74) ^ 2 / 2
	assert(world.rays - rays < cells * 2.5, `{world.rays - rays} rays in a second`)
	world.here = math.huge
	world.run(6, HERE, 300)
	assert(world.count() > count * 1.7, `{count}, then {world.count()}`)
end)

test("Started afresh, it does all of it again", function()
	local world = newWorld()
	world.run(8, HERE, 300)
	local count = world.count()
	world.woods:Clear()
	assert(world.count() == 0)
	world.run(8, HERE, 300)
	assert(world.count() == count)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
