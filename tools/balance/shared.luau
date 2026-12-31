--!strict

-- The game's own shared modules, loaded without Studio, so that every number the balance
-- scripts print is the one the game uses. Whatever a module asks of Roblox that has no bearing
-- on numbers gets an empty answer.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local loadPlan = require("../../tests/lune/support/plan")

local FOLDER = "src/shared"
local loaded = {} :: { [string]: any }

-- Other numbers than the game's, to see what they would do: compare.luau passes them on.
local tries: { { string } } = if process.env.BALANCE_TRY
	then serde.decode("json", process.env.BALANCE_TRY)
	else {}

local function read(name: string): string
	local source = fs.readFile(`{FOLDER}/{name}.luau`)
	for _, change in tries do
		if change[1] == name then
			local from, to = string.find(source, change[2], 1, true)
			assert(from and to, `{name} does not say "{change[2]}"`)
			source = string.sub(source, 1, from - 1) .. change[3] .. string.sub(source, to + 1)
		end
	end
	return source
end

-- `script.Parent.Name` and `ReplicatedStorage.Shared.Name` both come to a name here.
local shelf: any = setmetatable({}, {
	__index = function(_self: any, name: string): any
		return if name == "World" then { WorldPlan = "WorldPlan" } else name
	end,
})

-- An instance on which nothing has been set, but for what the modules set themselves: which
-- twists are in play (RoundTwist).
local blank = {}
local attributes = {} :: { [string]: any }
function blank.GetAttribute(_self: any, name: string): any
	return attributes[name]
end
function blank.SetAttribute(_self: any, name: string, value: any)
	attributes[name] = value
end
function blank.GetPlayers(_self: any): { any }
	return {}
end
function blank.IsServer(_self: any): boolean
	return true
end
blank.Shared = shelf

local game = {}
function game.GetService(_self: any, _name: string): any
	return blank
end

local function load(name: string): any
	if name == "WorldPlan" and not loaded[name] then
		loaded[name] = loadPlan()
	elseif loaded[name] == nil then
		loaded[name] = luau.load(read(name), {
			debugName = name,
			environment = {
				game = game,
				workspace = blank,
				script = { Parent = shelf },
				require = load,
				Vector2 = roblox.Vector2,
				Vector3 = roblox.Vector3,
				CFrame = roblox.CFrame,
				Color3 = roblox.Color3,
				Enum = roblox.Enum,
				NumberRange = roblox.NumberRange,
			} :: { [string]: any },
		})()
	end
	return loaded[name]
end

return load
