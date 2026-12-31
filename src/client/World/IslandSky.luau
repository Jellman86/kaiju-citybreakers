--!strict

-- The sky over the island by day, at sunset and in a night round, made from photographs
-- (assets/sky/day_sky.py) in which the sun stands where the light comes from. The big moon
-- of a night is NightSky's.
local ContentProvider = game:GetService("ContentProvider")
local Lighting = game:GetService("Lighting")

local IslandSky = {}

export type Time = "Day" | "Evening" | "Night"

local FACES: { [Time]: { [string]: string } } = table.freeze({
	Day = {
		Ft = "rbxassetid://101100145150429",
		Bk = "rbxassetid://95132755084592",
		Rt = "rbxassetid://139936386395671",
		Lf = "rbxassetid://73933151506477",
		Up = "rbxassetid://83494116746092",
		-- Nobody sees under the sea.
		Dn = "rbxassetid://101100145150429",
	},
	Evening = {
		Ft = "rbxassetid://140293638923020",
		Bk = "rbxassetid://96701237666268",
		Rt = "rbxassetid://94343142451198",
		Lf = "rbxassetid://98573580730241",
		Up = "rbxassetid://109892246989526",
		Dn = "rbxassetid://140293638923020",
	},
	Night = {
		Ft = "rbxassetid://100966586515172",
		Bk = "rbxassetid://125563422476034",
		Rt = "rbxassetid://129968044738800",
		Lf = "rbxassetid://97234126368659",
		Up = "rbxassetid://133225871318805",
		Dn = "rbxassetid://100966586515172",
	},
})

local skies = {} :: { [Time]: Sky }
local shown: Time? = nil

local function get(time: Time): Sky
	local sky = skies[time]
	if not sky then
		sky = Instance.new("Sky")
		sky.Name = `{time}Sky`
		for side, picture in FACES[time] do
			(sky :: any)[`Skybox{side}`] = picture
		end
		sky.CelestialBodiesShown = false
		sky.StarCount = 0
		skies[time] = sky
	end
	return sky
end

-- So that a new sky does not come up black, one side after the other.
function IslandSky.Warm(time: Time)
	if not skies[time] then
		local sky = get(time)
		task.spawn(function()
			ContentProvider:PreloadAsync({ sky })
		end)
	end
end

function IslandSky.Show(time: Time?)
	if time == shown then
		return
	end
	if shown then
		skies[shown].Parent = nil
	end
	shown = time
	if time then
		get(time).Parent = Lighting
	end
end

function IslandSky.IsNight(): boolean
	return shown == "Night"
end

return table.freeze(IslandSky)
