--!strict

-- The sky over the island in a Night Raid: stars, and a full moon as big as a poster.
local SkySigns = require(script.Parent.SkySigns)

local NightSky = {}

local rgb = Color3.fromRGB
local MOON_DISTANCE = 1800
local MOON_WIDTH = 640
local MOON_WAY = SkySigns.Way(math.rad(20), math.rad(-20))
local MOON_COLOR = rgb(246, 240, 214)
local CRATER_COLOR = rgb(214, 206, 186)
-- The moon's share of its sign. The rest is glow.
local MOON_SHARE = 0.56
local GLOW_COLOR = rgb(170, 186, 255)
local GLOW_RINGS = 12
-- Across, down and wide, as shares of the moon.
local CRATERS = {
	{ 0.3, 0.32, 0.2 },
	{ 0.62, 0.24, 0.12 },
	{ 0.68, 0.56, 0.24 },
	{ 0.4, 0.66, 0.16 },
	{ 0.22, 0.58, 0.09 },
	{ 0.52, 0.44, 0.08 },
	{ 0.55, 0.84, 0.1 },
}

local takeDown: (() -> ())? = nil

local function disc(
	parent: Instance,
	x: number,
	y: number,
	wide: number,
	color: Color3,
	transparency: number
): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(x, y)
	frame.Size = UDim2.fromScale(wide, wide)
	frame.BackgroundColor3 = color
	frame.BackgroundTransparency = transparency
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	frame.Parent = parent
	return frame
end

local function buildMoon(parent: Instance)
	local sign = SkySigns.Hang("Moon", MOON_WAY, MOON_DISTANCE, MOON_WIDTH, parent)
	for ring = 1, GLOW_RINGS do
		local wide = MOON_SHARE + (1 - MOON_SHARE) * (ring / GLOW_RINGS)
		disc(sign, 0.5, 0.5, wide, GLOW_COLOR, 0.976)
	end
	local moon = disc(sign, 0.5, 0.5, MOON_SHARE, MOON_COLOR, 0)
	for _, crater in CRATERS do
		disc(moon, crater[1], crater[2], crater[3], CRATER_COLOR, 0.15)
	end
end

function NightSky.Show(isNight: boolean)
	if isNight == (takeDown ~= nil) then
		return
	elseif takeDown then
		takeDown()
		takeDown = nil
	else
		takeDown = SkySigns.Show("LocalNightSky", buildMoon)
	end
end

return table.freeze(NightSky)
