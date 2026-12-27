--!strict

-- Loads MoonGrounds on a WorldPlan that has been loaded (plan.luau).

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

return function(WorldPlan: any): any
	return luau.load(fs.readFile("src/shared/World/MoonGrounds.luau"), {
		debugName = "MoonGrounds",
		environment = {
			Vector3 = roblox.Vector3,
			CFrame = roblox.CFrame,
			Color3 = roblox.Color3,
			script = { Parent = { WorldPlan = "WorldPlan" } },
			require = function(_name: any): any
				return WorldPlan
			end,
		} :: { [string]: any },
	})()
end
