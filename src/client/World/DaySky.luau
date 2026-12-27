--!strict

-- The sky over the island by day: a photograph (assets/sky/day_sky.py), whose sun stands
-- where the light comes from. It is taken down for the sunset and for a night round, and
-- Roblox's own sky, which follows the clock, is there behind it.
local Lighting = game:GetService("Lighting")

local DaySky = {}

local FACES = table.freeze({
	Ft = "rbxassetid://101100145150429",
	Bk = "rbxassetid://95132755084592",
	Rt = "rbxassetid://139936386395671",
	Lf = "rbxassetid://73933151506477",
	Up = "rbxassetid://83494116746092",
	-- Nobody sees under the sea.
	Dn = "rbxassetid://101100145150429",
})

local sky: Sky? = nil

function DaySky.Show(isDay: boolean)
	if not isDay then
		if sky then
			sky:Destroy()
			sky = nil
		end
		return
	elseif sky then
		return
	end
	local day = Instance.new("Sky")
	day.Name = "DaySky"
	for side, picture in FACES do
		(day :: any)[`Skybox{side}`] = picture
	end
	day.CelestialBodiesShown = false
	day.StarCount = 0
	day.Parent = Lighting
	sky = day
end

return table.freeze(DaySky)
