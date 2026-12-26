--!strict

-- The sky over the moon: black at midday, full of stars, with the blue planet it goes
-- round hanging over the horizon. All of it hangs on one part that goes wherever the
-- camera goes, as signs: a solid thing this far off is not drawn on a small device, but
-- a sign is.
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")

local MoonSky = {}

local rgb = Color3.fromRGB
local STAR_SIGNS = 46
local STARS_TO_A_SIGN = 12
local STAR_SIGN_WIDTH = 900
-- How far up the lowest sign hangs, so that no star shines through a hill.
local STAR_LOWEST = 0.24
-- It comes with every copy of Roblox.
local BLACK = "rbxasset://textures/blackBkg_square.png"
-- The sky follows in steps this big, which nobody can see from in here.
local FOLLOW = 0.5
local STAR_DISTANCE = 1900
local PLANET_DISTANCE = 1800
-- Painted by assets/sky/planet.py. The planet fills nine tenths of it, its glow the rest.
local PLANET = "rbxassetid://139196524885931"
local PLANET_WIDTH = 2 * 262 / 0.9
-- Up from the horizon, and round from north. Away from the sun, so its lit side shows.
local PLANET_UP = math.rad(21)
local PLANET_ROUND = math.rad(38)
local STAR_COLORS = { rgb(255, 255, 255), rgb(206, 224, 255), rgb(255, 236, 208) }

local folder: Folder? = nil
local follow: RBXScriptConnection? = nil
local sky: Sky? = nil

local function hang(
	name: string,
	way: Vector3,
	away: number,
	width: number,
	parent: Instance
): BillboardGui
	local spot = Instance.new("Attachment")
	spot.Position = way * away
	spot.Parent = parent
	local sign = Instance.new("BillboardGui")
	sign.Name = name
	sign.Size = UDim2.fromScale(width, width)
	sign.LightInfluence = 0
	sign.MaxDistance = math.huge
	sign.Adornee = spot
	sign.Parent = spot
	return sign
end

local function buildPlanet(parent: Instance)
	local flat = math.cos(PLANET_UP)
	local way = Vector3.new(
		math.sin(PLANET_ROUND) * flat,
		math.sin(PLANET_UP),
		-math.cos(PLANET_ROUND) * flat
	)
	local picture = Instance.new("ImageLabel")
	picture.BackgroundTransparency = 1
	picture.Size = UDim2.fromScale(1, 1)
	picture.Image = PLANET
	picture.Parent = hang("Planet", way, PLANET_DISTANCE, PLANET_WIDTH, parent)
end

-- A handful to a sign.
local function buildStars(parent: Instance)
	local random = Random.new(7)
	for _ = 1, STAR_SIGNS do
		local way = random:NextUnitVector()
		way = Vector3.new(way.X, math.abs(way.Y) + STAR_LOWEST, way.Z).Unit
		local sign = hang("Stars", way, STAR_DISTANCE, STAR_SIGN_WIDTH, parent)
		for _ = 1, STARS_TO_A_SIGN do
			local wide = 1 + math.floor(3.2 * random:NextNumber() ^ 1.6)
			local star = Instance.new("Frame")
			star.BorderSizePixel = 0
			star.Size = UDim2.fromOffset(wide, wide)
			star.Position = UDim2.fromScale(random:NextNumber(), random:NextNumber())
			star.BackgroundColor3 = STAR_COLORS[random:NextInteger(1, #STAR_COLORS)]
			star.BackgroundTransparency = random:NextNumber(0, 0.35)
			star.Parent = sign
		end
	end
end

function MoonSky.Show(isMoon: boolean)
	if not isMoon then
		if folder then
			folder:Destroy()
			folder = nil
		end
		if follow then
			follow:Disconnect()
			follow = nil
		end
		if sky then
			sky:Destroy()
			sky = nil
		end
		return
	elseif folder then
		return
	end
	local made = Instance.new("Folder")
	made.Name = "LocalMoonSky"
	local middle = Instance.new("Part")
	middle.Name = "Middle"
	middle.Anchored = true
	middle.CanCollide = false
	middle.CanQuery = false
	middle.CanTouch = false
	middle.CastShadow = false
	middle.Transparency = 1
	middle.Size = Vector3.one
	middle.Parent = made
	buildStars(middle)
	buildPlanet(middle)
	made.Parent = workspace
	folder = made
	follow = RunService.PreRender:Connect(function()
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else middle.Position
		if (eye - middle.Position).Magnitude > FOLLOW then
			middle.Position = eye
		end
	end)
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
