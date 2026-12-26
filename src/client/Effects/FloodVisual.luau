--!strict

-- The sea bursting into a dome: water and froth driven in through the hole, and the
-- surface climbing over the rooftops until there is no air left. What it is like to be
-- in it afterwards is UnderwaterController's business.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraShake = require(script.Parent.CameraShake)
local DustPool = require(script.Parent.DustPool)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local Sfx = require(script.Parent.Sfx)

-- assets/sky/sea_foam.py
local FOAM_PICTURE = "rbxassetid://71379803221196"
local WATER = Color3.fromRGB(38, 126, 150)
local FROTH = Color3.fromRGB(226, 246, 250)
local SURFACE_CLEAR = 0.3
-- The picture of foam covers this many studs.
local FOAM_STUDS = 130

-- Jets through the hole: where each starts, across and up, and how far in it gets.
local JETS = {
	Vector3.new(-70, 60, 250),
	Vector3.new(0, 34, 330),
	Vector3.new(66, 72, 260),
	Vector3.new(-34, 130, 220),
	Vector3.new(38, 150, 200),
}
-- By then the water is over them.
local JET_SECONDS = 3
local FROTH_SECONDS = 0.12
local FLAT = Vector3.new(1, 0, 1)

export type Flood = {
	dome: FloodRules.Dome,
	breach: Vector3,
	inward: Vector3,
	folder: Folder,
	surface: Part,
	foam: { Texture },
	jets: { Beam },
	sound: Sfx.LoopHandle?,
	frothedAt: number,
	hasHit: boolean,
	random: Random,
}

local FloodVisual = {}

-- Fetches the picture before it is needed.
function FloodVisual.Preload()
	local foam = Instance.new("Texture")
	foam.Texture = FOAM_PICTURE
	ContentProvider:PreloadAsync({ foam })
	foam:Destroy()
end

local function plainPart(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Transparency = 1
	part.Parent = parent
	return part
end

local function jetsOf(breach: Vector3, inward: Vector3, folder: Folder): { Beam }
	local beams = {}
	local anchor = plainPart("Jets", folder)
	anchor.Size = Vector3.one
	-- Looking into the city.
	anchor.CFrame = CFrame.lookAlong(breach, inward)
	for index, spot in JETS do
		local from = Instance.new("Attachment")
		-- A beam leaves along its attachment's X axis.
		from.CFrame = CFrame.fromMatrix(
			-- The glass leans in as it goes up.
			Vector3.new(spot.X, spot.Y, -spot.Y * 0.35 + 6),
			-Vector3.zAxis,
			Vector3.yAxis
		)
		from.Parent = anchor
		local to = Instance.new("Attachment")
		to.CFrame = CFrame.fromMatrix(
			Vector3.new(spot.X * 1.9, 4, -spot.Z),
			Vector3.new(0, -0.5, -1).Unit,
			Vector3.new(0, 1, -0.5).Unit
		)
		to.Parent = anchor
		local beam = Instance.new("Beam")
		beam.Attachment0 = from
		beam.Attachment1 = to
		beam.Texture = FOAM_PICTURE
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = 70
		beam.TextureSpeed = 3.4 + index * 0.21
		beam.Color = ColorSequence.new(FROTH, Color3.fromRGB(150, 214, 224))
		beam.LightInfluence = 0.6
		beam.LightEmission = 0.2
		beam.Width0 = 44
		beam.Width1 = 110
		beam.CurveSize0 = spot.Z * 0.55
		beam.CurveSize1 = spot.Z * 0.2
		beam.Segments = 14
		beam.FaceCamera = true
		beam.Transparency = NumberSequence.new(1)
		beam.Parent = anchor
		table.insert(beams, beam)
	end
	return beams
end

function FloodVisual.Begin(dome: FloodRules.Dome, breach: Vector3): Flood
	local folder = Instance.new("Folder")
	folder.Name = "LocalFlood"
	local surface = plainPart("Surface", folder)
	surface.Shape = Enum.PartType.Cylinder
	surface.Color = WATER
	surface.Reflectance = 0.08
	local foam = {}
	-- Seen from above and from below.
	for _, face in { Enum.NormalId.Right, Enum.NormalId.Left } do
		local texture = Instance.new("Texture")
		texture.Texture = FOAM_PICTURE
		texture.Face = face
		texture.StudsPerTileU = FOAM_STUDS
		texture.StudsPerTileV = FOAM_STUDS
		texture.Transparency = 1
		texture.Parent = surface
		table.insert(foam, texture)
	end
	folder.Parent = workspace
	local inward = ((dome.center - breach) * FLAT).Unit
	local hole = breach + Vector3.new(0, 40, 0)
	Sfx.Play("FloodCrash", hole)
	CameraShake.AddAt(breach, 0.9, 700)
	return {
		dome = dome,
		breach = breach,
		inward = inward,
		folder = folder,
		surface = surface,
		foam = foam,
		jets = jetsOf(breach, inward, folder),
		sound = Sfx.Loop("FloodRun", hole),
		frothedAt = 0,
		hasHit = false,
		random = Random.new(),
	}
end

function FloodVisual.End(flood: Flood)
	if flood.sound then
		flood.sound:Stop()
		flood.sound = nil
	end
	flood.folder:Destroy()
end

local function stepSurface(flood: Flood, seconds: number)
	local dome = flood.dome
	local level = FloodRules.Level(dome, seconds)
	local width = FloodRules.Width(dome, level)
	local surface = flood.surface
	surface.Size = Vector3.new(1, width * 2, width * 2)
	surface.CFrame = CFrame.new(dome.center + Vector3.new(0, level - 0.5, 0))
		* CFrame.Angles(0, 0, math.pi / 2)
	-- It is all froth at first, and gone once it meets the top of the glass.
	local fade = math.clamp(seconds / 0.4, 0, 1)
		* math.clamp((FloodRules.FillSeconds - seconds) / 0.8, 0, 1)
	surface.Transparency = 1 - (1 - SURFACE_CLEAR) * fade
	for index, foam in flood.foam do
		foam.Transparency = 1 - 0.75 * fade
		foam.OffsetStudsU = seconds * 26 * (if index == 1 then 1 else -1)
		foam.OffsetStudsV = seconds * 14
	end
end

local function stepJets(flood: Flood, seconds: number)
	local shown = math.min(seconds / 0.25, 1) * math.clamp((JET_SECONDS - seconds) / 1.4, 0, 1)
	for _, beam in flood.jets do
		beam.Enabled = shown > 0
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1 - 0.8 * shown),
			NumberSequenceKeypoint.new(0.55, 1 - 0.6 * shown),
			NumberSequenceKeypoint.new(1, 1),
		})
	end
end

-- Froth where the front of the rush is, tearing down the streets.
local function stepFroth(flood: Flood, seconds: number, rush: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local dome = flood.dome
	local eye = camera.CFrame.Position
	if not flood.hasHit and rush >= (eye - flood.breach).Magnitude then
		flood.hasHit = true
		if FloodRules.IsInside(dome, eye) then
			CameraShake.Add(1.1 * FloodRules.Strength(dome, (eye - flood.breach).Magnitude))
		end
	end
	if
		Players.LocalPlayer:GetAttribute("ReducedEffects") == true
		or seconds > FloodRules.RushSeconds
		or seconds - flood.frothedAt < FROTH_SECONDS
	then
		return
	end
	flood.frothedAt = seconds
	local strength = FloodRules.Strength(dome, rush)
	for _ = 1, 2 do
		local way = CFrame.Angles(0, flood.random:NextNumber(-0.9, 0.9), 0)
			:VectorToWorldSpace(flood.inward)
		local at = flood.breach + way * rush + Vector3.new(0, 14 + 26 * strength, 0)
		if FloodRules.IsInside(dome, at) then
			DustPool.Burst(CFrame.lookAlong(at, way) * CFrame.Angles(-math.pi / 2, 0, 0), {
				count = 12,
				size = 22 + 34 * strength,
				speed = 40 + 90 * strength,
				lifetime = 1.8,
				color = FROTH,
				area = Vector3.new(90, 10, 40),
				opacity = 0.55,
				spread = 35,
				acceleration = Vector3.new(0, 16, 0),
			})
		end
	end
end

-- Says whether there is anything left to draw.
function FloodVisual.Step(flood: Flood, seconds: number): boolean
	if seconds >= FloodRules.FillSeconds then
		return false
	end
	stepSurface(flood, seconds)
	stepJets(flood, seconds)
	stepFroth(flood, seconds, FloodRules.Rush(flood.dome, seconds))
	if flood.sound then
		flood.sound:SetVolume(math.clamp((FloodRules.FillSeconds - seconds) / 3, 0, 1))
	end
	return true
end

return table.freeze(FloodVisual)
