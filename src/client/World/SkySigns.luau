--!strict

-- Things that hang in the sky: stars, a planet, a moon. All of them hang on one part
-- that goes wherever the camera goes, as signs: a solid thing this far off is not drawn
-- on a small device, but a sign is.
local RunService = game:GetService("RunService")

local SkySigns = {}

local rgb = Color3.fromRGB
local STAR_SIGNS = 46
local STARS_TO_A_SIGN = 12
local STAR_SIGN_WIDTH = 900
-- How far up the lowest sign hangs, so that no star shines through a hill.
local STAR_LOWEST = 0.24
-- The sky follows in steps this big, which nobody can see from in here.
local FOLLOW = 0.5
local STAR_DISTANCE = 1900
local STAR_COLORS = { rgb(255, 255, 255), rgb(206, 224, 255), rgb(255, 236, 208) }

-- `up` from the horizon and `round` from north.
function SkySigns.Way(up: number, round: number): Vector3
	local flat = math.cos(up)
	return Vector3.new(math.sin(round) * flat, math.sin(up), -math.cos(round) * flat)
end

function SkySigns.Hang(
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

-- A handful to a sign.
local function buildStars(parent: Instance)
	local random = Random.new(7)
	for _ = 1, STAR_SIGNS do
		local way = random:NextUnitVector()
		way = Vector3.new(way.X, math.abs(way.Y) + STAR_LOWEST, way.Z).Unit
		local sign = SkySigns.Hang("Stars", way, STAR_DISTANCE, STAR_SIGN_WIDTH, parent)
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

-- A sky of stars with whatever `add` hangs in it, or without the stars. The function it
-- gives back takes it all away.
function SkySigns.Show(name: string, add: ((Instance) -> ())?, isBare: boolean?): () -> ()
	local folder = Instance.new("Folder")
	folder.Name = name
	local middle = Instance.new("Part")
	middle.Name = "Middle"
	middle.Anchored = true
	middle.CanCollide = false
	middle.CanQuery = false
	middle.CanTouch = false
	middle.CastShadow = false
	middle.Transparency = 1
	middle.Size = Vector3.one
	middle.Parent = folder
	if not isBare then
		buildStars(middle)
	end
	if add then
		add(middle)
	end
	folder.Parent = workspace
	local follow = RunService.PreRender:Connect(function()
		local camera = workspace.CurrentCamera
		local eye = if camera then camera.CFrame.Position else middle.Position
		if (eye - middle.Position).Magnitude > FOLLOW then
			middle.Position = eye
		end
	end)
	return function()
		follow:Disconnect()
		folder:Destroy()
	end
end

return table.freeze(SkySigns)
