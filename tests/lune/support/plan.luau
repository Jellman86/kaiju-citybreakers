--!strict

-- Loads WorldPlan, and the land under it, without Studio.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local VALUES = buffer.create(256)
for index = 1, 64 do
	buffer.writeu8(VALUES, string.byte(LETTERS, index), index - 1)
end

local encoding = {}
function encoding.Base64Decode(_self: any, text: buffer): buffer
	local size = buffer.len(text)
	local padding = 0
	while padding < 2 and buffer.readu8(text, size - 1 - padding) == 61 do
		padding += 1
	end
	local out = buffer.create(size // 4 * 3)
	local at = 0
	for index = 0, size - 1, 4 do
		local word = 0
		for place = 0, 3 do
			word = word * 64 + buffer.readu8(VALUES, buffer.readu8(text, index + place))
		end
		buffer.writeu8(out, at, word // 65536)
		buffer.writeu8(out, at + 1, word // 256 % 256)
		buffer.writeu8(out, at + 2, word % 256)
		at += 3
	end
	return buffer.fromstring(buffer.readstring(out, 0, at - padding))
end
function encoding.DecompressBuffer(_self: any, data: buffer, _how: any): buffer
	return buffer.fromstring(serde.decompress("zstd" :: any, buffer.tostring(data)))
end

local FOLDER = "src/shared/World/Land"
local Land = luau.load(fs.readFile(`{FOLDER}/init.luau`), {
	debugName = "Land",
	environment = {
		game = {
			GetService = function(_self: any, _name: string): any
				return encoding
			end,
		},
		Enum = { CompressionAlgorithm = { Zstd = "zstd" } },
		script = {
			FindFirstChild = function(_self: any, name: string): any
				local path = `{FOLDER}/{name}.txt`
				return if fs.isFile(path) then { Value = fs.readFile(path) } else nil
			end,
		},
	} :: { [string]: any },
})()

-- With the text of a changed WorldPlan, or with the real one. Gives back the land as well.
return function(source: string?): (any, any)
	local WorldPlan = luau.load(source or fs.readFile("src/shared/World/WorldPlan.luau"), {
		debugName = "WorldPlan",
		environment = {
			Vector2 = roblox.Vector2,
			Vector3 = roblox.Vector3,
			CFrame = roblox.CFrame,
			script = { Parent = { Land = "Land" } },
			require = function(_name: any): any
				return Land
			end,
		} :: { [string]: any },
	})()
	return WorldPlan, Land
end
