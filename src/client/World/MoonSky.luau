--!strict

-- The sky over the moon: black at midday, full of stars, with the blue planet it goes
-- round hanging over the horizon. All of it is made of parts, so it needs no pictures.
-- What is far off is not drawn at all on a small device, so they are near and small
-- instead, and go wherever the camera goes.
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
local PLANET_RADIUS = 262
-- Up from the horizon, and round from north. Away from the sun, so its lit side shows.
local PLANET_UP = math.rad(21)
local PLANET_ROUND = math.rad(38)
local SEA = rgb(38, 104, 214)
local LAND = { rgb(84, 156, 84), rgb(122, 166, 88), rgb(190, 172, 112) }
local CLOUD = rgb(244, 250, 255)
local STAR_COLORS = { rgb(255, 255, 255), rgb(206, 224, 255), rgb(255, 236, 208) }

local folder: Folder? = nil
local follow: RBXScriptConnection? = nil
local sky: Sky? = nil

local function ball(
	name: string,
	at: Vector3,
	across: number,
	color: Color3,
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Color = color
	part.Size = Vector3.one * across
	part.Position = at
	part.Parent = parent
	return part
end

-- A smaller ball that only just comes through the surface is a patch of land, and a row
-- of them a coast. Nobody sees where they go on inside.
local function patch(center: Vector3, way: Vector3, across: number, over: number): (Vector3, number)
	local radius = across / 2
	-- Its rim meets the sphere where it is `radius` wide.
	local deep = math.sqrt(math.max(0, PLANET_RADIUS ^ 2 - radius ^ 2))
	-- `over` is how far its middle stands out of the sphere.
	local high = PLANET_RADIUS - deep + over
	local bulge = (radius * radius + high * high) / (2 * high)
	return center + way * (deep + high - bulge), bulge * 2
end

local function buildPlanet(parent: Instance)
	local flat = math.cos(PLANET_UP)
	local toPlanet = Vector3.new(
		math.sin(PLANET_ROUND) * flat,
		math.sin(PLANET_UP),
		-math.cos(PLANET_ROUND) * flat
	)
	local center = toPlanet * PLANET_DISTANCE
	ball("Planet", center, PLANET_RADIUS * 2, SEA, parent)
	local random = Random.new(41)
	local facing = CFrame.lookAt(Vector3.zero, -toPlanet)
	local function towards(across: number, up: number): Vector3
		return (facing * CFrame.Angles(up, across, 0)).LookVector
	end
	local function strew(across: number, up: number, color: Color3, size: number, count: number)
		for _ = 1, count do
			local way =
				towards(across + random:NextNumber(-0.26, 0.26), up + random:NextNumber(-0.2, 0.2))
			local at, wide = patch(center, way, size * random:NextNumber(0.6, 1.2), 3)
			ball("Land", at, wide, color, parent)
		end
	end
	strew(-0.55, 0.35, LAND[1], 96, 7)
	strew(-0.35, -0.35, LAND[2], 78, 6)
	strew(0.45, 0.2, LAND[2], 92, 7)
	strew(0.62, -0.25, LAND[3], 76, 5)
	strew(0.1, 1.15, CLOUD, 96, 4)
	strew(0, -1.2, CLOUD, 96, 4)
	for band = -2, 2 do
		for _ = 1, 5 do
			local way =
				towards(random:NextNumber(-1.1, 1.1), band * 0.36 + random:NextNumber(-0.06, 0.06))
			local at, wide = patch(center, way, random:NextNumber(34, 74), 5)
			local cloud = ball("Cloud", at, wide, CLOUD, parent)
			cloud.Transparency = 0.25
		end
	end
	-- Its air, as a thin blue rim.
	local air = ball("Air", center, PLANET_RADIUS * 2.07, rgb(132, 194, 255), parent)
	air.Transparency = 0.82
end

-- A ball as small as a star is not drawn from this far, so they are dots on signs, a
-- handful to a sign, and every sign hangs on the same part.
local function buildStars(parent: Instance)
	local random = Random.new(7)
	local middle = ball("Stars", Vector3.zero, 1, Color3.new(), parent)
	middle.Transparency = 1
	for _ = 1, STAR_SIGNS do
		local way = random:NextUnitVector()
		way = Vector3.new(way.X, math.abs(way.Y) + STAR_LOWEST, way.Z).Unit
		local spot = Instance.new("Attachment")
		spot.Position = way * STAR_DISTANCE
		spot.Parent = middle
		local sign = Instance.new("BillboardGui")
		sign.Size = UDim2.fromScale(STAR_SIGN_WIDTH, STAR_SIGN_WIDTH)
		sign.LightInfluence = 0
		sign.MaxDistance = math.huge
		sign.Adornee = spot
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
		sign.Parent = spot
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
	buildStars(made)
	buildPlanet(made)
	made.Parent = workspace
	folder = made
	local parts, places = {}, {}
	for _, part in made:GetChildren() do
		if part:IsA("BasePart") then
			table.insert(parts, part)
			table.insert(places, part.Position)
		end
	end
	local at = Vector3.zero
	follow = RunService.PreRender:Connect(function()
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else at
		if (eye - at).Magnitude > FOLLOW then
			at = eye
			local frames = table.create(#parts)
			for index, place in places do
				frames[index] = CFrame.new(eye + place)
			end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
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
