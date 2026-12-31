--!strict

-- Prints what Sfx plays as JSON, for measure.py. Run from the root of the project with Lune.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local serde = require("@lune/serde")

-- Whatever Sfx asks for besides numbers is not needed to read its table.
local anything: any
anything = setmetatable({}, {
	__index = function()
		return anything
	end,
	__call = function()
		return anything
	end,
})

local Sfx: any = luau.load(fs.readFile("src/client/Effects/Sfx.luau"), {
	debugName = "Sfx",
	environment = {
		game = {
			GetService = function()
				return anything
			end,
		},
		-- Any sound has a level here, for one that has none yet.
		require = function()
			return {
				Of = setmetatable({}, {
					__index = function()
						return { measured = 0, wanted = 0 }
					end,
				}),
				VolumeFor = function()
					return 1
				end,
			}
		end,
		NumberRange = {
			new = function(low: number, high: number?)
				return { low = low, high = high or low }
			end,
		},
		Random = { new = function() end },
		Instance = anything,
		workspace = anything,
		math = math,
		table = table,
		string = string,
		type = type,
		setmetatable = setmetatable,
		os = os,
		task = anything,
	} :: any,
})()

print(serde.encode("json", { sounds = Sfx.Definitions, grows = Sfx.Grows, ranks = Sfx.Ranks }))
