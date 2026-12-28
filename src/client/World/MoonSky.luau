--!strict

-- The sky over the moon: black at midday and full of stars over the mountains where
-- Apollo 17 landed (assets/sky/moon_sky.py), with the blue planet it goes round hanging
-- over them.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MoonGrounds = require(ReplicatedStorage.Shared.World.MoonGrounds)
local SkySigns = require(script.Parent.SkySigns)

local MoonSky = {}

local FACES = {
	Up = "rbxassetid://0",
	Dn = "rbxassetid://0",
	Bk = "rbxassetid://0",
	Ft = "rbxassetid://0",
	Lf = "rbxassetid://0",
	Rt = "rbxassetid://0",
}
local PLANET_DISTANCE = 1800
-- A photograph from space, made ready by assets/sky/planet.py. The planet fills nine tenths of it, its glow the rest.
local PLANET = "rbxassetid://116865558258476"
local PLANET_WIDTH = 2 * 262 / 0.9
-- Away from the sun, so its lit side shows. Every dish on the moon looks there.
local PLANET_WAY = SkySigns.Way(MoonGrounds.PlanetUp, MoonGrounds.PlanetRound)

local takeDown: (() -> ())? = nil
local sky: Sky? = nil

local function buildPlanet(parent: Instance)
	local picture = Instance.new("ImageLabel")
	picture.BackgroundTransparency = 1
	picture.Size = UDim2.fromScale(1, 1)
	picture.Image = PLANET
	picture.Parent = SkySigns.Hang("Planet", PLANET_WAY, PLANET_DISTANCE, PLANET_WIDTH, parent)
end

function MoonSky.Show(isMoon: boolean)
	if not isMoon then
		if takeDown then
			takeDown()
			takeDown = nil
		end
		if sky then
			sky:Destroy()
			sky = nil
		end
		return
	elseif takeDown then
		return
	end
	-- Its stars are in the pictures.
	takeDown = SkySigns.Show("LocalMoonSky", buildPlanet, true)
	local around = Instance.new("Sky")
	around.Name = "MoonSky"
	for side, picture in FACES do
		(around :: any)[`Skybox{side}`] = picture
	end
	around.StarCount = 0
	around.CelestialBodiesShown = false
	around.Parent = Lighting
	sky = around
end

return table.freeze(MoonSky)
