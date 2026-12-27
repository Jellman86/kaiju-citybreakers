--!strict

-- The sky over the moon: black at midday, full of stars, with the blue planet it goes
-- round hanging over the horizon.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local MoonGrounds = require(ReplicatedStorage.Shared.World.MoonGrounds)
local SkySigns = require(script.Parent.SkySigns)

local MoonSky = {}

-- It comes with every copy of Roblox.
local BLACK = "rbxasset://textures/blackBkg_square.png"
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
	takeDown = SkySigns.Show("LocalMoonSky", buildPlanet)
	local black = Instance.new("Sky")
	black.Name = "MoonSky"
	for _, side in { "Up", "Dn", "Bk", "Ft", "Lf", "Rt" } do
		(black :: any)[`Skybox{side}`] = BLACK
	end
	black.StarCount = 0
	black.CelestialBodiesShown = false
	black.Parent = Lighting
	sky = black
end

return table.freeze(MoonSky)
