--!strict

-- Reversible organic distant-horizon massif & skyline clusters around the
-- authored KaijuFeelLab perimeter. All parts are anchored, non-colliding,
-- non-queryable, CastShadow = false so they sell massive scale at minimal
-- iPad render cost without touching src/world/.
local OuterHorizonService = {}
OuterHorizonService.__index = OuterHorizonService

function OuterHorizonService.new()
	local self = setmetatable({}, OuterHorizonService)
	self._folder = nil :: Folder?
	return self
end

local function makeSceneryPart(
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

function OuterHorizonService:Start()
	local existing = workspace:FindFirstChild("OuterHorizonScenery")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "OuterHorizonScenery"
	folder.Parent = workspace
	self._folder = folder

	local rng = Random.new(20261223)

	-- Organic distant mountain ridge ring surrounding the valley (1400..2100 studs).
	local ridgeCount = 26
	for i = 1, ridgeCount do
		local angle = (i / ridgeCount) * math.pi * 2 + rng:NextNumber(-0.08, 0.08)
		local radius = rng:NextNumber(1350, 2050)
		local x = math.cos(angle) * radius
		local z = math.sin(angle) * radius
		local height = rng:NextNumber(160, 420)
		local width = rng:NextNumber(260, 520)
		local depth = rng:NextNumber(240, 460)
		local tone = rng:NextInteger(54, 78)
		makeSceneryPart(
			folder,
			`HorizonRidge_{i}`,
			Vector3.new(width, height, depth),
			CFrame.new(x, height * 0.35 - 20, z)
				* CFrame.Angles(0, rng:NextNumber(0, math.pi), rng:NextNumber(-0.18, 0.18)),
			Color3.fromRGB(tone, tone + 8, tone + 16),
			Enum.Material.Slate,
			Enum.PartType.Block
		)
	end

	-- Three organic distant satellite-city silhouettes on the outer horizon.
	local skylineAngles = { 0.45, 2.35, -1.65 }
	for clusterIndex, baseAngle in skylineAngles do
		local dist = rng:NextNumber(1080, 1280)
		local cx = math.cos(baseAngle) * dist
		local cz = math.sin(baseAngle) * dist
		for b = 1, 9 do
			local bx = cx + rng:NextNumber(-170, 170)
			local bz = cz + rng:NextNumber(-170, 170)
			local bh = rng:NextNumber(90, 270)
			local bw = rng:NextNumber(34, 68)
			local bd = rng:NextNumber(34, 68)
			local shade = rng:NextInteger(62, 94)
			local yaw = rng:NextNumber(0, math.pi)
			makeSceneryPart(
				folder,
				`DistantTower_{clusterIndex}_{b}`,
				Vector3.new(bw, bh, bd),
				CFrame.new(bx, bh * 0.5 - 4, bz) * CFrame.Angles(0, yaw, 0),
				Color3.fromRGB(shade, shade + 10, shade + 22),
				Enum.Material.Concrete
			)
			-- Subtle warm rooftop aviation beacon (emissive material, zero dynamic light).
			makeSceneryPart(
				folder,
				`DistantBeacon_{clusterIndex}_{b}`,
				Vector3.new(6, 4, 6),
				CFrame.new(bx, bh - 2, bz),
				if b % 2 == 0 then Color3.fromRGB(255, 198, 92) else Color3.fromRGB(72, 212, 232),
				Enum.Material.Neon
			)
		end
	end
end

function OuterHorizonService:Stop()
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return OuterHorizonService
