--!strict

-- Client-side organic distant skyline, stepped coastal mountains, water rim,
-- and warm-window satellite city clusters. Runs locally with zero server
-- memory/replication cost and stays visible regardless of StreamingEnabled
-- target radius. Also gates Bloom behind ReducedEffects. Never modifies
-- src/world/.
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")

local HorizonController = {}
HorizonController.__index = HorizonController

function HorizonController.new()
	local self = setmetatable({}, HorizonController)
	self._folder = nil :: Folder?
	self._reducedConn = nil :: RBXScriptConnection?
	return self
end

function HorizonController:_syncBloom()
	local reduced = Players.LocalPlayer:GetAttribute("ReducedEffects") == true
	local bloom = Lighting:FindFirstChildOfClass("BloomEffect")
	if bloom then
		bloom.Enabled = not reduced
	end
end

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Shape = shape or Enum.PartType.Block
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function HorizonController:Start()
	local existing = workspace:FindFirstChild("OuterHorizonScenery")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "OuterHorizonScenery"
	folder.Parent = workspace
	self._folder = folder

	local rng = Random.new(20261223)

	-- Distant ocean apron framing the bay so the world never ends at a hard cliff.
	makePart(
		folder,
		"HorizonBayWater",
		Vector3.new(5600, 2, 5600),
		CFrame.new(0, -14, 0),
		Color3.fromRGB(36, 98, 134),
		Enum.Material.SmoothPlastic
	)

	-- Layered organic coastal mountain silhouettes (two staggered rings built
	-- from broad overlapping WedgePart ridge slopes rather than spheres).
	for ring = 1, 2 do
		local count = if ring == 1 then 16 else 20
		for i = 1, count do
			local angle = (i / count) * math.pi * 2 + rng:NextNumber(-0.08, 0.08) + ring * 0.18
			local radius = if ring == 1
				then rng:NextNumber(1380, 1580)
				else rng:NextNumber(1850, 2320)
			local x = math.cos(angle) * radius
			local z = math.sin(angle) * radius
			local span = rng:NextNumber(460, 740)
			local height = if ring == 1 then rng:NextNumber(115, 225) else rng:NextNumber(195, 360)
			local depth = rng:NextNumber(260, 440)
			local tone = if ring == 1 then rng:NextInteger(64, 82) else rng:NextInteger(88, 108)
			local blueShift = if ring == 1 then 24 else 38
			local ridgeCf = CFrame.lookAt(Vector3.new(x, height * 0.4 - 22, z), Vector3.zero)
				* CFrame.Angles(0, rng:NextNumber(-0.3, 0.3), 0)
			for _, side in { -1, 1 } do
				local wedge = Instance.new("WedgePart")
				wedge.Name = `CoastalRidge_{ring}_{i}_{if side < 0 then "L" else "R"}`
				wedge.Size = Vector3.new(depth, height, span * 0.52)
				wedge.CFrame = ridgeCf
					* CFrame.new(side * span * 0.26, 0, 0)
					* CFrame.Angles(0, if side < 0 then math.pi / 2 else -math.pi / 2, 0)
				wedge.Color = Color3.fromRGB(tone, tone + 10, tone + blueShift)
				wedge.Material = Enum.Material.Slate
				wedge.Anchored = true
				wedge.CanCollide = false
				wedge.CanTouch = false
				wedge.CanQuery = false
				wedge.CastShadow = false
				wedge.TopSurface = Enum.SurfaceType.Smooth
				wedge.BottomSurface = Enum.SurfaceType.Smooth
				wedge.Parent = folder
			end
		end
	end

	-- Four stepped satellite-city skyline clusters with podium setbacks, warm
	-- lit horizontal window bands, and rooftop aviation beacons.
	local clusterAngles = { 0.42, 1.98, 3.55, 5.10 }
	for cIdx, baseAngle in clusterAngles do
		local dist = rng:NextNumber(960, 1180)
		local cx = math.cos(baseAngle) * dist
		local cz = math.sin(baseAngle) * dist
		-- Subtle headland island pad under each cluster.
		makePart(
			folder,
			`HeadlandPad_{cIdx}`,
			Vector3.new(520, 28, 460),
			CFrame.new(cx, -12, cz) * CFrame.Angles(0, baseAngle, 0),
			Color3.fromRGB(64, 84, 68),
			Enum.Material.Grass
		)
		for b = 1, 10 do
			local bx = cx + rng:NextNumber(-190, 190)
			local bz = cz + rng:NextNumber(-170, 170)
			local bw = rng:NextNumber(36, 66)
			local bd = rng:NextNumber(36, 66)
			local bh = rng:NextNumber(85, 250)
			local yaw = rng:NextNumber(0, math.pi)
			local shade = rng:NextInteger(68, 104)
			local cf = CFrame.new(bx, bh * 0.5 - 2, bz) * CFrame.Angles(0, yaw, 0)
			makePart(
				folder,
				`SkylineTower_{cIdx}_{b}`,
				Vector3.new(bw, bh, bd),
				cf,
				Color3.fromRGB(shade, shade + 10, shade + 22),
				Enum.Material.Concrete
			)
			-- Stepped upper crown setback for real skyline silhouettes.
			local crownH = bh * 0.24
			makePart(
				folder,
				`SkylineCrown_{cIdx}_{b}`,
				Vector3.new(bw * 0.72, crownH, bd * 0.72),
				CFrame.new(bx, bh + crownH * 0.5 - 3, bz) * CFrame.Angles(0, yaw, 0),
				Color3.fromRGB(shade - 10, shade, shade + 12),
				Enum.Material.Concrete
			)
			-- Warm lit window ribbons (Neon material, zero dynamic shadow light).
			for band = 1, 2 do
				local bandY = bh * (0.34 + band * 0.25)
				makePart(
					folder,
					`SkylineWin_{cIdx}_{b}_{band}`,
					Vector3.new(bw + 1.2, 4, bd + 1.2),
					CFrame.new(bx, bandY, bz) * CFrame.Angles(0, yaw, 0),
					if (b + band) % 3 == 0
						then Color3.fromRGB(118, 214, 232)
						else Color3.fromRGB(255, 206, 118),
					Enum.Material.Neon
				)
			end
			-- Rooftop aviation mast beacon.
			makePart(
				folder,
				`SkylineBeacon_{cIdx}_{b}`,
				Vector3.new(4, 14, 4),
				CFrame.new(bx, bh + crownH + 4, bz),
				if b % 2 == 0 then Color3.fromRGB(255, 86, 68) else Color3.fromRGB(78, 224, 236),
				Enum.Material.Neon
			)
		end
	end

	-- Two stylized suspension-bridge silhouettes connecting the horizon headlands.
	for _, spanAngle in { 1.18, 4.30 } do
		local r = 980
		local bx = math.cos(spanAngle) * r
		local bz = math.sin(spanAngle) * r
		local deckCf = CFrame.new(bx, 18, bz) * CFrame.Angles(0, -spanAngle, 0)
		makePart(
			folder,
			`DistantBridgeDeck_{spanAngle}`,
			Vector3.new(26, 4, 380),
			deckCf,
			Color3.fromRGB(84, 92, 102),
			Enum.Material.Concrete
		)
		for _, off in { -110, 110 } do
			makePart(
				folder,
				`DistantBridgePylon_{spanAngle}_{off}`,
				Vector3.new(30, 115, 10),
				deckCf * CFrame.new(0, 44, off),
				Color3.fromRGB(142, 150, 162),
				Enum.Material.Concrete
			)
		end
	end

	self._reducedConn = Players.LocalPlayer
		:GetAttributeChangedSignal("ReducedEffects")
		:Connect(function()
			self:_syncBloom()
		end)
	self:_syncBloom()
end

function HorizonController:Destroy()
	if self._reducedConn then
		self._reducedConn:Disconnect()
		self._reducedConn = nil
	end
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return HorizonController
