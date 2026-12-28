--!strict

-- Run via: lune run tests/lune/own_things.luau
-- What a device looks through because it belongs to the player. It is asked for in every
-- frame, so the gun they are at is looked for only when it could be another one.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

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

local function newWorld(): any
	local world = { reads = 0, clock = 100, mode = "OnFoot", id = "", guns = {} } :: any
	local character = {
		FindFirstChildOfClass = function()
			return nil
		end,
	}
	world.character = character
	function world.gun(id: string): any
		local gun = { Parent = "somewhere" }
		function gun.GetAttribute()
			world.reads += 1
			return id
		end
		table.insert(world.guns, gun)
		return gun
	end
	world.things = luau.load(fs.readFile("src/client/OwnThings.luau"), {
		debugName = "OwnThings",
		environment = {
			math = math,
			table = table,
			script = { Parent = { ControlMode = "ControlMode" } },
			require = function(module: any): any
				return if module == "ControlMode"
					then {
						Get = function()
							return world.mode, world.id
						end,
					}
					else { Tag = "Turret", Attribute = { Id = "Id" } }
			end,
			os = {
				clock = function()
					return world.clock
				end,
			},
			game = {
				GetService = function(_: any, name: string): any
					if name == "Players" then
						return { LocalPlayer = { Character = character } }
					elseif name == "CollectionService" then
						return {
							GetTagged = function()
								return table.clone(world.guns)
							end,
						}
					end
					return { Shared = {} }
				end,
			},
		} :: any,
	})() :: any
	return world
end

test("On foot it is only the player", function()
	local world = newWorld()
	world.gun("a")
	local list = world.things.List()
	assert(#list == 1 and list[1] == world.character and world.reads == 0)
end)

test("At a gun it is that gun too, found once", function()
	local world = newWorld()
	for index = 1, 60 do
		world.gun(`gun{index}`)
	end
	world.mode, world.id = "Turret", "gun7"
	for _ = 1, 20 do
		world.clock += 1 / 60
		local list = world.things.List()
		assert(#list == 2 and list[2] == world.guns[7])
	end
	assert(world.reads == 60, `{world.reads} reads`)
end)

test("What a caller adds does not stay in it", function()
	local world = newWorld()
	world.gun("a")
	world.mode, world.id = "Turret", "a"
	table.insert(world.things.List(), "kaiju")
	assert(#world.things.List() == 2)
end)

test("Another gun, a new copy of it, and one that comes late are found at once", function()
	local world = newWorld()
	world.mode, world.id = "Turret", "a"
	assert(#world.things.List() == 1, "not here yet")
	local first, other = world.gun("a"), world.gun("b")
	assert(world.things.List()[2] == first)
	world.id = "b"
	assert(world.things.List()[2] == other)
	other.Parent = nil
	table.remove(world.guns, 2)
	local again = world.gun("b")
	assert(world.things.List()[2] == again)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
