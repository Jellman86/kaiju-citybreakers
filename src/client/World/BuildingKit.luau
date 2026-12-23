--!strict

-- Assembles buildings out of native parts. Two tricks keep a whole facade cheap:
-- a floor band wraps all four walls with one part, and a pier spans the full
-- depth so one part draws a column on the front and the back at once.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropKit = require(ReplicatedStorage.Shared.World.PropKit)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type BuildingPlan = WorldPlan.BuildingPlan

local BuildingKit = {}

BuildingKit.Detail = table.freeze({ Far = 0, Mid = 1, Near = 2 })

local rgb = Color3.fromRGB
local Material = Enum.Material

type Finish = { color: Color3, material: Enum.Material }
type Palette = {
	walls: { Finish },
	trims: { Color3 },
	glass: { Color3 },
	roofs: { Color3 },
	accents: { Color3 },
}

local PALETTES: { [string]: Palette } = {
	Downtown = {
		walls = {
			{ color = rgb(214, 202, 180), material = Material.Limestone },
			{ color = rgb(176, 160, 138), material = Material.Limestone },
			{ color = rgb(150, 84, 62), material = Material.Brick },
			{ color = rgb(120, 130, 142), material = Material.Concrete },
			{ color = rgb(196, 188, 176), material = Material.Concrete },
			{ color = rgb(112, 74, 60), material = Material.Brick },
		},
		trims = { rgb(232, 226, 212), rgb(74, 80, 90), rgb(160, 140, 104) },
		glass = { rgb(46, 84, 112), rgb(38, 98, 106), rgb(62, 78, 104), rgb(92, 82, 70) },
		roofs = { rgb(84, 86, 92), rgb(104, 100, 96) },
		accents = { rgb(80, 200, 240), rgb(255, 190, 92), rgb(246, 96, 92) },
	},
	Harbour = {
		walls = {
			{ color = rgb(240, 234, 222), material = Material.Plaster },
			{ color = rgb(244, 208, 170), material = Material.Plaster },
			{ color = rgb(236, 170, 146), material = Material.Plaster },
			{ color = rgb(176, 214, 214), material = Material.Plaster },
			{ color = rgb(246, 226, 164), material = Material.Plaster },
			{ color = rgb(196, 214, 232), material = Material.Plaster },
		},
		trims = { rgb(255, 252, 244), rgb(58, 116, 140), rgb(226, 214, 192) },
		glass = { rgb(54, 122, 140), rgb(44, 100, 130), rgb(76, 138, 146) },
		roofs = { rgb(188, 96, 68), rgb(172, 82, 60), rgb(70, 126, 138) },
		accents = { rgb(64, 214, 214), rgb(255, 146, 104), rgb(255, 214, 110) },
	},
	Industrial = {
		walls = {
			{ color = rgb(138, 74, 56), material = Material.Brick },
			{ color = rgb(164, 100, 70), material = Material.Brick },
			{ color = rgb(144, 148, 150), material = Material.Metal },
			{ color = rgb(182, 170, 146), material = Material.Concrete },
			{ color = rgb(118, 92, 74), material = Material.Brick },
		},
		trims = { rgb(70, 74, 78), rgb(196, 178, 140), rgb(222, 156, 52) },
		glass = { rgb(70, 90, 98), rgb(96, 104, 92) },
		roofs = { rgb(92, 80, 74), rgb(110, 114, 116), rgb(134, 74, 52) },
		accents = { rgb(255, 176, 58), rgb(255, 116, 54), rgb(110, 226, 255) },
	},
	Fortress = {
		walls = {
			{ color = rgb(136, 138, 136), material = Material.Concrete },
			{ color = rgb(110, 116, 112), material = Material.Concrete },
			{ color = rgb(122, 124, 104), material = Material.Concrete },
			{ color = rgb(158, 154, 144), material = Material.Limestone },
		},
		trims = { rgb(76, 82, 84), rgb(202, 116, 52), rgb(92, 98, 82) },
		glass = { rgb(60, 80, 84), rgb(84, 100, 90) },
		roofs = { rgb(88, 94, 90), rgb(104, 104, 98) },
		accents = { rgb(255, 126, 60), rgb(150, 120, 255), rgb(120, 255, 190) },
	},
	Town = {
		walls = {
			{ color = rgb(238, 232, 216), material = Material.WoodPlanks },
			{ color = rgb(156, 62, 52), material = Material.WoodPlanks },
			{ color = rgb(164, 182, 156), material = Material.WoodPlanks },
			{ color = rgb(138, 164, 186), material = Material.WoodPlanks },
			{ color = rgb(226, 194, 140), material = Material.Plaster },
			{ color = rgb(170, 108, 82), material = Material.Brick },
		},
		trims = { rgb(248, 246, 240), rgb(92, 72, 56) },
		glass = { rgb(78, 112, 128) },
		roofs = { rgb(104, 62, 52), rgb(78, 84, 92), rgb(126, 88, 60) },
		accents = { rgb(255, 206, 120) },
	},
}

local LIT = { rgb(255, 206, 132), rgb(240, 176, 104), rgb(186, 206, 226) }

export type Built = { model: Model, parts: { BasePart }, core: { [BasePart]: boolean } }

type Builder = {
	model: Model,
	origin: CFrame,
	random: Random,
	detail: number,
	parts: { BasePart },
	core: { [BasePart]: boolean },
	wall: Finish,
	trim: Color3,
	glass: Color3,
	roof: Color3,
	accent: Color3,
	size: Vector3,
}

local function pick<T>(random: Random, list: { T }): T
	return list[random:NextInteger(1, #list)]
end

local function finishPart(builder: Builder, part: BasePart, color: Color3, material: Enum.Material)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	if material == Material.Neon then
		-- Neon brightness follows colour; dim it so windows read as rooms.
		color = color:Lerp(Color3.new(), 0.38)
	end
	part.Color = color
	part.Material = material
	if part:IsA("Part") then
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
	end
	part.Parent = builder.model
	table.insert(builder.parts, part)
end

local function box(
	builder: Builder,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Size = size
	part.CFrame = builder.origin * offset
	finishPart(builder, part, color, material)
	return part
end

local function trim(
	builder: Builder,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = box(builder, size, offset, color, material)
	part.CastShadow = false
	return part
end

local function wedge(
	builder: Builder,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): WedgePart
	local part = Instance.new("WedgePart")
	part.Size = size
	part.CFrame = builder.origin * offset
	finishPart(builder, part, color, material)
	return part
end

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)

local function cylinder(
	builder: Builder,
	diameter: number,
	height: number,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(height, diameter, diameter)
	part.CFrame = builder.origin * offset * UPRIGHT
	finishPart(builder, part, color, material)
	return part
end

local function ball(
	builder: Builder,
	diameter: number,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * diameter
	part.CFrame = builder.origin * offset
	finishPart(builder, part, color, material)
	return part
end

type FacadeOptions = {
	floor: number?,
	bay: number?,
	band: number?,
	pier: number?,
	wall: Color3?,
	material: Enum.Material?,
	glass: Color3?,
	lit: number?,
	maxFloors: number?,
	maxBays: number?,
	noPiers: boolean?,
}

-- Fills a box with a windowed facade on all four sides.
local function facade(
	builder: Builder,
	x: number,
	z: number,
	width: number,
	depth: number,
	y: number,
	height: number,
	options: FacadeOptions
)
	local near = builder.detail >= 2
	local wallColor = options.wall or builder.wall.color
	local wallMaterial = options.material or builder.wall.material
	local glassColor = options.glass or builder.glass
	local bandHeight = options.band or 3.4
	local pierWidth = options.pier or 2.4

	local core = box(
		builder,
		Vector3.new(width - 1.4, height, depth - 1.4),
		CFrame.new(x, y + height / 2, z),
		glassColor,
		Material.Glass
	)
	core.Reflectance = 0.12
	builder.core[core] = true

	local maxFloors = options.maxFloors or 18
	if not near then
		maxFloors = math.min(maxFloors, 9)
	end
	local floors = math.clamp(math.floor(height / (options.floor or 10)), 1, maxFloors)
	local step = height / floors
	for index = 0, floors do
		local thickness =
			math.min(if index == 0 or index == floors then bandHeight * 0.9 else bandHeight, height)
		local bandY = math.clamp(index * step, thickness / 2, height - thickness / 2)
		local band = box(
			builder,
			Vector3.new(width, thickness, depth),
			CFrame.new(x, y + bandY, z),
			wallColor,
			wallMaterial
		)
		band.CastShadow = index == floors
	end
	if options.noPiers then
		return
	end

	local bay = options.bay or 8.5
	local maxBays = if near then (options.maxBays or 7) else 2
	local baysX = math.clamp(math.round(width / bay), 1, maxBays)
	local baysZ = math.clamp(math.round(depth / bay), 1, maxBays)
	for index = 0, baysX do
		local px = -width / 2 + pierWidth / 2 + (width - pierWidth) * index / baysX
		trim(
			builder,
			Vector3.new(pierWidth, height, depth + 0.3),
			CFrame.new(x + px, y + height / 2, z),
			wallColor,
			wallMaterial
		)
	end
	for index = 1, baysZ - 1 do
		local pz = -depth / 2 + pierWidth / 2 + (depth - pierWidth) * index / baysZ
		trim(
			builder,
			Vector3.new(width + 0.3, height, pierWidth),
			CFrame.new(x, y + height / 2, z + pz),
			wallColor,
			wallMaterial
		)
	end

	-- Occupied rooms: each slab shows on two opposite faces.
	if near and step > bandHeight + 2 then
		for _ = 1, options.lit or 2 do
			local floorIndex = builder.random:NextInteger(0, floors - 1)
			local bayIndex = builder.random:NextInteger(0, baysX - 1)
			local pitch = (width - pierWidth) / baysX
			local room = trim(
				builder,
				Vector3.new(pitch - pierWidth, step - bandHeight, depth - 1.1),
				CFrame.new(
					x - width / 2 + pierWidth / 2 + pitch * (bayIndex + 0.5),
					y + step * (floorIndex + 0.5),
					z
				),
				pick(builder.random, LIT),
				Material.Neon
			)
			room.Transparency = 0.25
		end
	end
end

local function roofDeck(
	builder: Builder,
	x: number,
	z: number,
	width: number,
	depth: number,
	y: number,
	color: Color3?
)
	local lip = color or builder.trim
	box(
		builder,
		Vector3.new(width + 1.6, 1.8, depth + 1.6),
		CFrame.new(x, y + 0.9, z),
		lip,
		builder.wall.material
	)
	trim(
		builder,
		Vector3.new(width - 1.6, 0.3, depth - 1.6),
		CFrame.new(x, y + 1.85, z),
		builder.roof,
		Material.Concrete
	)
end

local function roofClutter(
	builder: Builder,
	x: number,
	z: number,
	width: number,
	depth: number,
	y: number,
	amount: number
)
	if builder.detail < 2 then
		return
	end
	local random = builder.random
	local usableX, usableZ = math.max(2, width / 2 - 6), math.max(2, depth / 2 - 6)
	local function spot(): CFrame
		return CFrame.new(
			x + random:NextNumber(-usableX, usableX),
			y + 1.8,
			z + random:NextNumber(-usableZ, usableZ)
		)
	end
	for _ = 1, amount do
		local roll = random:NextNumber()
		if roll < 0.55 then
			local size = Vector3.new(
				random:NextNumber(3, 6),
				random:NextNumber(2, 3.6),
				random:NextNumber(3, 6)
			)
			box(
				builder,
				size,
				spot() * CFrame.new(0, size.Y / 2, 0),
				rgb(168, 174, 178),
				Material.Metal
			)
		elseif roll < 0.8 and width > 24 and depth > 24 then
			box(
				builder,
				Vector3.new(9, 7, 7),
				spot() * CFrame.new(0, 3.5, 0),
				builder.wall.color,
				builder.wall.material
			)
		elseif width > 22 and depth > 22 then
			-- A tank on stilts reads instantly as a city skyline.
			local frame = spot()
			cylinder(
				builder,
				7,
				7.5,
				frame * CFrame.new(0, 8, 0),
				rgb(134, 94, 64),
				Material.WoodPlanks
			)
			cylinder(
				builder,
				7.8,
				0.8,
				frame * CFrame.new(0, 12, 0),
				rgb(84, 70, 62),
				Material.Metal
			)
			for _, sx in { -2, 2 } do
				for _, sz in { -2, 2 } do
					trim(
						builder,
						Vector3.new(0.5, 4.4, 0.5),
						frame * CFrame.new(sx, 2.2, sz),
						rgb(74, 78, 82),
						Material.Metal
					)
				end
			end
		end
	end
end

local function antenna(builder: Builder, x: number, z: number, y: number, height: number)
	cylinder(
		builder,
		1.6,
		height * 0.55,
		CFrame.new(x, y + height * 0.275, z),
		rgb(196, 200, 204),
		Material.Metal
	)
	cylinder(
		builder,
		0.7,
		height * 0.5,
		CFrame.new(x, y + height * 0.75, z),
		rgb(196, 200, 204),
		Material.Metal
	)
	ball(builder, 1.9, CFrame.new(x, y + height, z), rgb(255, 72, 64), Material.Neon).CastShadow =
		false
end

local function shopfront(builder: Builder, width: number, depth: number, height: number)
	-- Dark plinth, lit glazing on all sides, then an accent fascia.
	local glazing = box(
		builder,
		Vector3.new(width - 1, height, depth - 1),
		CFrame.new(0, height / 2, 0),
		rgb(255, 226, 170),
		Material.Glass
	)
	glazing.Reflectance = 0.05
	builder.core[glazing] = true
	trim(
		builder,
		Vector3.new(width + 0.4, 1.4, depth + 0.4),
		CFrame.new(0, 0.7, 0),
		rgb(66, 66, 70),
		Material.Concrete
	)
	trim(
		builder,
		Vector3.new(width + 0.8, 2, depth + 0.8),
		CFrame.new(0, height, 0),
		builder.trim,
		Material.Concrete
	)
	if builder.detail < 2 then
		return
	end
	local bays = math.clamp(math.round(width / 11), 1, 5)
	for index = 0, bays do
		trim(
			builder,
			Vector3.new(1.6, height, depth + 0.2),
			CFrame.new(-width / 2 + 0.8 + (width - 1.6) * index / bays, height / 2, 0),
			builder.wall.color,
			builder.wall.material
		)
	end
	if builder.random:NextNumber() < 0.75 then
		local awning = wedge(
			builder,
			Vector3.new(width * 0.86, 2.2, 5),
			CFrame.new(0, height - 2.4, -depth / 2 - 2.5),
			builder.accent,
			Material.Fabric
		)
		awning.CastShadow = false
	end
end

local function glassTower(builder: Builder)
	local size = builder.size
	local random = builder.random
	local podium = math.min(24, size.Y * 0.16)
	shopfront(builder, size.X, size.Z, math.min(13, podium * 0.6))
	facade(
		builder,
		0,
		0,
		size.X,
		size.Z,
		math.min(13, podium * 0.6) + 1,
		podium - 8,
		{ maxFloors = 2, lit = 1 }
	)
	local y = math.min(13, podium * 0.6) + podium - 7
	roofDeck(builder, 0, 0, size.X, size.Z, y)
	y += 1.8
	local remaining = size.Y - y
	local setbacks = if size.Y > 150 then 3 elseif size.Y > 90 then 2 else 1
	local width, depth = size.X * 0.86, size.Z * 0.86
	local frame = pick(random, { rgb(206, 212, 216), rgb(66, 74, 86), rgb(188, 170, 134) })
	for index = 1, setbacks do
		local share = if setbacks == 1 then 1 elseif index == 1 then 0.5 else 0.5 / (setbacks - 1)
		local height = remaining * share
		facade(builder, 0, 0, width, depth, y, height, {
			floor = 11,
			band = 1.5,
			pier = 1.1,
			bay = 13,
			maxBays = 4,
			maxFloors = 13,
			wall = frame,
			material = Material.Metal,
			lit = 4,
		})
		y += height
		roofDeck(builder, 0, 0, width, depth, y, frame)
		width *= 0.8
		depth *= 0.8
	end
	local crown = box(
		builder,
		Vector3.new(width * 0.7, 9, depth * 0.7),
		CFrame.new(0, y + 6, 0),
		frame,
		Material.Metal
	)
	crown.Reflectance = 0.05
	trim(
		builder,
		Vector3.new(width * 0.74, 1.2, depth * 0.74),
		CFrame.new(0, y + 9, 0),
		builder.accent,
		Material.Neon
	)
	if size.Y > 130 or random:NextNumber() < 0.4 then
		antenna(builder, 0, 0, y + 10, random:NextNumber(24, 46))
	end
end

local function decoTower(builder: Builder)
	local size = builder.size
	shopfront(builder, size.X, size.Z, 13)
	local y = 14
	local width, depth = size.X, size.Z
	local tiers = if size.Y > 140 then 4 elseif size.Y > 80 then 3 else 2
	local remaining = size.Y - y
	local shares = { { 0.7, 0.3 }, { 0.5, 0.3, 0.2 }, { 0.44, 0.27, 0.17, 0.12 } }
	for index = 1, tiers do
		local height = remaining * shares[tiers - 1][index]
		facade(builder, 0, 0, width, depth, y, height, {
			floor = 11,
			band = 3.2,
			pier = 2.6,
			bay = 8,
			maxBays = 5,
			maxFloors = 9,
			lit = if index == 1 then 4 else 2,
		})
		y += height
		roofDeck(builder, 0, 0, width, depth, y)
		if builder.detail >= 2 and index < tiers then
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					box(
						builder,
						Vector3.new(3, 7, 3),
						CFrame.new(sx * (width / 2 - 1.5), y + 5, sz * (depth / 2 - 1.5)),
						builder.trim,
						Material.Limestone
					)
				end
			end
		end
		width *= 0.76
		depth *= 0.76
	end
	local cap = math.min(width, depth)
	for step = 1, 3 do
		local shrink = cap * (1 - step * 0.24)
		box(
			builder,
			Vector3.new(shrink, 7, shrink),
			CFrame.new(0, y + step * 7 - 2, 0),
			builder.trim,
			Material.Metal
		)
	end
	antenna(builder, 0, 0, y + 22, 22)
end

local function officeSlab(builder: Builder)
	local size = builder.size
	shopfront(builder, size.X * 0.94, size.Z * 0.94, 12)
	facade(builder, 0, 0, size.X, size.Z, 13, size.Y - 13, {
		floor = 10,
		band = 4,
		pier = 1.6,
		bay = 7,
		maxFloors = 14,
		lit = 5,
	})
	roofDeck(builder, 0, 0, size.X, size.Z, size.Y)
	roofClutter(builder, 0, 0, size.X, size.Z, size.Y, 4)
	if builder.detail >= 2 and builder.random:NextNumber() < 0.4 then
		-- Rooftop billboard: colour blocks only, never brand names.
		local width = math.min(size.X * 0.7, 30)
		box(
			builder,
			Vector3.new(width, 12, 1),
			CFrame.new(0, size.Y + 11, -size.Z / 2 + 3),
			rgb(40, 44, 54),
			Material.Metal
		)
		trim(
			builder,
			Vector3.new(width - 2, 10, 0.4),
			CFrame.new(0, size.Y + 11, -size.Z / 2 + 2.4),
			builder.accent,
			Material.Neon
		).Transparency =
			0.15
		trim(
			builder,
			Vector3.new(width * 0.4, 5, 0.4),
			CFrame.new(-width * 0.18, size.Y + 12, -size.Z / 2 + 2.1),
			rgb(250, 250, 244),
			Material.SmoothPlastic
		)
	end
end

local function apartment(builder: Builder)
	local size = builder.size
	local ground = 12
	shopfront(builder, size.X * 0.97, size.Z * 0.97, ground)
	facade(builder, 0, 0, size.X, size.Z, ground + 1, size.Y - ground - 1, {
		floor = 10,
		band = 4.4,
		pier = 3.6,
		bay = 9,
		maxBays = 6,
		maxFloors = 10,
		lit = 4,
	})
	roofDeck(builder, 0, 0, size.X, size.Z, size.Y)
	roofClutter(builder, 0, 0, size.X, size.Z, size.Y, 3)
	if builder.detail >= 2 then
		-- Balcony or fire-escape stack down the front.
		local floors = math.clamp(math.floor((size.Y - ground) / 10), 1, 8)
		local column = builder.random:NextNumber(-0.25, 0.25) * size.X
		for index = 1, floors do
			local y = ground + index * (size.Y - ground) / floors - 7
			trim(
				builder,
				Vector3.new(9, 0.6, 4),
				CFrame.new(column, y, -size.Z / 2 - 2),
				builder.trim,
				Material.Metal
			)
			trim(
				builder,
				Vector3.new(9, 2.4, 0.4),
				CFrame.new(column, y + 1.4, -size.Z / 2 - 3.9),
				builder.trim,
				Material.Metal
			)
		end
	end
end

local function hotel(builder: Builder)
	local size = builder.size
	shopfront(builder, size.X, size.Z, 13)
	local width, depth = size.X * 0.92, size.Z * 0.7
	facade(
		builder,
		0,
		size.Z * 0.1,
		width,
		depth,
		14,
		size.Y - 14,
		{ floor = 10, band = 2.6, pier = 1.8, bay = 9, maxFloors = 12, lit = 5 }
	)
	if builder.detail >= 2 then
		local floors = math.clamp(math.floor((size.Y - 14) / 10), 1, 12)
		local step = (size.Y - 14) / floors
		for index = 1, floors do
			local z = size.Z * 0.1 - depth / 2 - 2.2
			trim(
				builder,
				Vector3.new(width * 0.94, 0.8, 5),
				CFrame.new(0, 14 + (index - 1) * step + 1.4, z),
				rgb(250, 248, 240),
				Material.Plaster
			)
			local rail = trim(
				builder,
				Vector3.new(width * 0.94, 2.6, 0.3),
				CFrame.new(0, 14 + (index - 1) * step + 3, z - 2.4),
				builder.glass,
				Material.Glass
			)
			rail.Transparency = 0.45
		end
	end
	roofDeck(builder, 0, size.Z * 0.1, width, depth, size.Y, rgb(250, 248, 240))
	-- Curved crown and rooftop pool colour give Azure its silhouette.
	cylinder(
		builder,
		math.min(width, depth) * 0.72,
		7,
		CFrame.new(0, size.Y + 5, size.Z * 0.1),
		builder.trim,
		Material.Plaster
	)
	trim(
		builder,
		Vector3.new(math.min(width, depth) * 0.74, 1, math.min(width, depth) * 0.74),
		CFrame.new(0, size.Y + 2.4, size.Z * 0.1),
		builder.accent,
		Material.Neon
	)
end

local function gable(
	builder: Builder,
	width: number,
	depth: number,
	y: number,
	rise: number,
	color: Color3,
	material: Enum.Material
)
	local half = depth / 2 + 1.4
	wedge(
		builder,
		Vector3.new(width + 2.4, rise, half),
		CFrame.new(0, y + rise / 2, -half / 2),
		color,
		material
	)
	wedge(
		builder,
		Vector3.new(width + 2.4, rise, half),
		CFrame.new(0, y + rise / 2, half / 2) * CFrame.Angles(0, math.pi, 0),
		color,
		material
	)
end

local function house(builder: Builder)
	local size = builder.size
	local walls = size.Y * 0.62
	box(
		builder,
		Vector3.new(size.X + 0.8, 1.6, size.Z + 0.8),
		CFrame.new(0, 0.8, 0),
		rgb(150, 146, 138),
		Material.Cobblestone
	)
	local body = box(
		builder,
		Vector3.new(size.X, walls, size.Z),
		CFrame.new(0, walls / 2 + 1, 0),
		builder.wall.color,
		builder.wall.material
	)
	builder.core[body] = true
	gable(builder, size.X, size.Z, walls + 1, size.Y - walls, builder.roof, Material.RoofShingles)
	if builder.detail < 2 then
		return
	end
	-- One slab per window row shows through both long walls.
	for _, wx in { -0.3, 0.3 } do
		trim(
			builder,
			Vector3.new(4.4, 4.4, size.Z + 0.3),
			CFrame.new(size.X * wx, walls * 0.55 + 1, 0),
			builder.trim,
			Material.Wood
		)
		trim(
			builder,
			Vector3.new(3.4, 3.4, size.Z + 0.6),
			CFrame.new(size.X * wx, walls * 0.55 + 1, 0),
			builder.glass,
			Material.Glass
		).Reflectance =
			0.15
	end
	trim(
		builder,
		Vector3.new(size.X + 0.5, 3.4, 4),
		CFrame.new(0, walls * 0.55 + 1, 0),
		builder.glass,
		Material.Glass
	).Reflectance =
		0.15
	trim(
		builder,
		Vector3.new(3.6, 6.6, 0.8),
		CFrame.new(0, 4.6, -size.Z / 2 - 0.2),
		builder.accent:Lerp(rgb(110, 60, 44), 0.7),
		Material.Wood
	)
	box(
		builder,
		Vector3.new(9, 0.8, 5),
		CFrame.new(0, 9, -size.Z / 2 - 2.4),
		builder.roof,
		Material.RoofShingles
	)
	for _, px in { -3.8, 3.8 } do
		trim(
			builder,
			Vector3.new(0.7, 8, 0.7),
			CFrame.new(px, 5, -size.Z / 2 - 4.2),
			builder.trim,
			Material.Wood
		)
	end
	box(
		builder,
		Vector3.new(3, 8, 3),
		CFrame.new(size.X * 0.28, size.Y - 1, size.Z * 0.18),
		rgb(140, 84, 66),
		Material.Brick
	)
end

local function shop(builder: Builder)
	local size = builder.size
	shopfront(builder, size.X, size.Z, 11)
	if size.Y > 21 then
		facade(
			builder,
			0,
			0,
			size.X,
			size.Z,
			12,
			size.Y - 12,
			{ floor = 10, band = 3.6, pier = 3, bay = 9, maxBays = 5, lit = 2 }
		)
	else
		box(
			builder,
			Vector3.new(size.X, size.Y - 12, size.Z),
			CFrame.new(0, 12 + (size.Y - 12) / 2, 0),
			builder.wall.color,
			builder.wall.material
		)
	end
	roofDeck(builder, 0, 0, size.X, size.Z, size.Y)
	roofClutter(builder, 0, 0, size.X, size.Z, size.Y, 3)
	if builder.detail >= 2 then
		trim(
			builder,
			Vector3.new(1, 9, 3.6),
			CFrame.new(size.X * 0.42, 17, -size.Z / 2 - 2),
			builder.accent,
			Material.Neon
		)
	end
end

local function warehouse(builder: Builder)
	local size = builder.size
	local walls = size.Y * 0.72
	local body = box(
		builder,
		Vector3.new(size.X, walls, size.Z),
		CFrame.new(0, walls / 2, 0),
		builder.wall.color,
		builder.wall.material
	)
	builder.core[body] = true
	trim(
		builder,
		Vector3.new(size.X + 0.8, 2.6, size.Z + 0.8),
		CFrame.new(0, 1.3, 0),
		rgb(96, 98, 100),
		Material.Concrete
	)
	-- Saw-tooth roof with north lights.
	local teeth = if builder.detail >= 2 then math.clamp(math.round(size.X / 14), 2, 5) else 2
	local pitch = size.X / teeth
	for index = 1, teeth do
		local x = -size.X / 2 + pitch * (index - 0.5)
		wedge(
			builder,
			Vector3.new(size.Z + 1, size.Y - walls, pitch),
			CFrame.new(x, walls + (size.Y - walls) / 2, 0) * CFrame.Angles(0, math.pi / 2, 0),
			builder.roof,
			Material.CorrodedMetal
		)
	end
	if builder.detail < 2 then
		return
	end
	trim(
		builder,
		Vector3.new(size.X + 0.5, 3.4, size.Z * 0.86),
		CFrame.new(0, walls * 0.74, 0),
		builder.glass,
		Material.Glass
	)
	for index = -1, 1 do
		if size.X > 34 or index == 0 then
			trim(
				builder,
				Vector3.new(9, 11, 0.8),
				CFrame.new(index * size.X * 0.3, 6.5, -size.Z / 2 - 0.2),
				rgb(178, 184, 186),
				Material.CorrodedMetal
			)
			trim(
				builder,
				Vector3.new(10.4, 1, 1.2),
				CFrame.new(index * size.X * 0.3, 12.6, -size.Z / 2 - 0.3),
				builder.accent,
				Material.SmoothPlastic
			)
		end
	end
	roofClutter(builder, 0, 0, size.X * 0.6, size.Z * 0.6, walls, 1)
end

local function silo(builder: Builder)
	local size = builder.size
	local diameter = size.X * 0.46
	for _, position in
		{
			Vector2.new(-0.25, -0.25),
			Vector2.new(0.25, -0.25),
			Vector2.new(-0.25, 0.25),
			Vector2.new(0.25, 0.25),
		}
	do
		local height = size.Y * builder.random:NextNumber(0.8, 0.95)
		local x, z = position.X * size.X, position.Y * size.Z
		cylinder(
			builder,
			diameter,
			height,
			CFrame.new(x, height / 2, z),
			rgb(204, 206, 200),
			Material.Metal
		)
		ball(
			builder,
			diameter * 0.98,
			CFrame.new(x, height - diameter * 0.12, z),
			rgb(182, 186, 184),
			Material.Metal
		)
		if builder.detail >= 2 then
			for ring = 1, 3 do
				cylinder(
					builder,
					diameter + 0.7,
					0.8,
					CFrame.new(x, height * ring / 4, z),
					builder.trim,
					Material.Metal
				).CastShadow =
					false
			end
		end
	end
	box(
		builder,
		Vector3.new(size.X * 0.5, 2, 2.4),
		CFrame.new(0, size.Y * 0.84, -size.Z * 0.25),
		rgb(222, 156, 52),
		Material.Metal
	)
	box(
		builder,
		Vector3.new(2.4, 2, size.Z * 0.5),
		CFrame.new(size.X * 0.25, size.Y * 0.8, 0),
		rgb(222, 156, 52),
		Material.Metal
	)
end

local function coolingTower(builder: Builder)
	local size = builder.size
	local rings = if builder.detail >= 2 then 9 else 5
	local step = size.Y / rings
	for index = 1, rings do
		local t = (index - 0.5) / rings
		-- Hyperbolic waist about two thirds of the way up.
		local radius = 0.62 + 0.38 * ((t - 0.68) / 0.68) ^ 2
		cylinder(
			builder,
			size.X * radius,
			step + 0.4,
			CFrame.new(0, step * (index - 0.5), 0),
			if index % 2 == 0 then rgb(196, 192, 184) else rgb(206, 202, 194),
			Material.Concrete
		)
	end
	local top = size.X * (0.62 + 0.38 * (0.32 / 0.68) ^ 2)
	cylinder(
		builder,
		top * 0.86,
		0.6,
		CFrame.new(0, size.Y + 0.1, 0),
		rgb(60, 62, 66),
		Material.Concrete
	)
	cylinder(
		builder,
		top + 1.4,
		2,
		CFrame.new(0, size.Y - 1.6, 0),
		rgb(196, 74, 58),
		Material.Concrete
	)
	if builder.detail >= 2 then
		local emitterPart = trim(
			builder,
			Vector3.new(top * 0.5, 1, top * 0.5),
			CFrame.new(0, size.Y, 0),
			rgb(255, 255, 255),
			Material.SmoothPlastic
		)
		emitterPart.Transparency = 1
		local steam = Instance.new("ParticleEmitter")
		steam.Texture = "rbxasset://textures/particles/smoke_main.dds"
		steam.Rate = 5
		steam.Lifetime = NumberRange.new(9, 13)
		steam.Speed = NumberRange.new(9, 14)
		steam.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, top * 0.4),
			NumberSequenceKeypoint.new(1, top * 1.3),
		})
		steam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.55),
			NumberSequenceKeypoint.new(0.5, 0.75),
			NumberSequenceKeypoint.new(1, 1),
		})
		steam.Color = ColorSequence.new(rgb(244, 246, 250))
		steam.LightInfluence = 0.8
		steam.EmissionDirection = Enum.NormalId.Top
		steam.SpreadAngle = Vector2.new(8, 8)
		steam.Rotation = NumberRange.new(0, 360)
		steam.RotSpeed = NumberRange.new(-8, 8)
		steam.Parent = emitterPart
	end
end

local function plant(builder: Builder)
	local size = builder.size
	local base = size.Y * 0.5
	facade(
		builder,
		0,
		0,
		size.X,
		size.Z,
		0,
		base,
		{ floor = 14, band = 4, pier = 3, bay = 9, maxBays = 5, lit = 3 }
	)
	roofDeck(builder, 0, 0, size.X, size.Z, base)
	box(
		builder,
		Vector3.new(size.X * 0.5, size.Y * 0.28, size.Z * 0.6),
		CFrame.new(-size.X * 0.18, base + size.Y * 0.14, 0),
		rgb(150, 154, 156),
		Material.CorrodedMetal
	)
	local stacks = if size.X > 30 then 3 else 2
	for index = 1, stacks do
		local x = size.X * (0.02 + index * 0.13)
		local height = size.Y * (1.25 - index * 0.1)
		cylinder(
			builder,
			5,
			height,
			CFrame.new(x, height / 2, size.Z * 0.24),
			rgb(172, 96, 72),
			Material.Brick
		)
		cylinder(
			builder,
			5.6,
			3,
			CFrame.new(x, height - 3, size.Z * 0.24),
			rgb(240, 236, 226),
			Material.Concrete
		)
	end
	if builder.detail < 2 then
		return
	end
	for index = 0, 2 do
		local pipe = Instance.new("Part")
		pipe.Shape = Enum.PartType.Cylinder
		pipe.Size = Vector3.new(size.X * 0.9, 2.2, 2.2)
		pipe.CFrame = builder.origin * CFrame.new(0, base * 0.3 + index * 3.4, -size.Z / 2 - 1.6)
		finishPart(
			builder,
			pipe,
			pick(builder.random, { rgb(222, 156, 52), rgb(98, 150, 160), rgb(168, 172, 174) }),
			Material.Metal
		)
	end
	trim(
		builder,
		Vector3.new(size.X * 0.36, 2, size.Z * 0.62),
		CFrame.new(-size.X * 0.18, base + size.Y * 0.2, 0),
		builder.accent,
		Material.Neon
	)
end

local function brutalTower(builder: Builder)
	local size = builder.size
	-- Buttressed slab with slit windows; heavy base, lighter shaft.
	box(
		builder,
		Vector3.new(size.X, 16, size.Z),
		CFrame.new(0, 8, 0),
		builder.wall.color,
		Material.Concrete
	)
	facade(
		builder,
		0,
		0,
		size.X * 0.8,
		size.Z * 0.8,
		16,
		size.Y - 16,
		{ floor = 12, band = 7, pier = 4.4, bay = 10, maxBays = 4, maxFloors = 11, lit = 3 }
	)
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local height = size.Y * 0.62
			wedge(
				builder,
				Vector3.new(5, height, size.Z * 0.24),
				CFrame.new(sx * size.X * 0.36, 16 + height / 2, sz * size.Z * 0.46)
					* CFrame.Angles(0, if sz > 0 then math.pi else 0, 0),
				builder.wall.color,
				Material.Concrete
			)
		end
	end
	box(
		builder,
		Vector3.new(size.X * 0.94, 9, size.Z * 0.94),
		CFrame.new(0, size.Y + 1, 0),
		builder.trim,
		Material.Concrete
	)
	trim(
		builder,
		Vector3.new(size.X * 0.96, 1.4, size.Z * 0.96),
		CFrame.new(0, size.Y + 1, 0),
		builder.accent,
		Material.Neon
	)
	roofClutter(builder, 0, 0, size.X * 0.8, size.Z * 0.8, size.Y + 4, 3)
	if builder.random:NextNumber() < 0.45 then
		antenna(builder, size.X * 0.2, 0, size.Y + 5, 26)
	end
end

local function bunker(builder: Builder)
	local size = builder.size
	local base = size.Y * 0.55
	local body = box(
		builder,
		Vector3.new(size.X, base, size.Z),
		CFrame.new(0, base / 2, 0),
		builder.wall.color,
		Material.Concrete
	)
	builder.core[body] = true
	for _, side in { 0, math.pi } do
		wedge(
			builder,
			Vector3.new(size.X * 0.96, base, 5),
			CFrame.Angles(0, side, 0) * CFrame.new(0, base / 2, -size.Z / 2 - 2.4),
			builder.wall.color,
			Material.Concrete
		)
	end
	box(
		builder,
		Vector3.new(size.X * 0.68, size.Y - base, size.Z * 0.68),
		CFrame.new(0, base + (size.Y - base) / 2, 0),
		builder.trim,
		Material.Concrete
	)
	trim(
		builder,
		Vector3.new(size.X * 0.7, 2, size.Z * 0.7),
		CFrame.new(0, base + (size.Y - base) * 0.6, 0),
		rgb(30, 36, 40),
		Material.Glass
	)
	if builder.detail >= 2 then
		trim(
			builder,
			Vector3.new(size.X * 0.7, 0.7, size.Z * 0.7),
			CFrame.new(0, size.Y - 0.8, 0),
			builder.accent,
			Material.Neon
		)
		trim(
			builder,
			Vector3.new(12, base * 0.7, 1),
			CFrame.new(0, base * 0.35, -size.Z / 2 - 5),
			rgb(72, 76, 78),
			Material.DiamondPlate
		)
		roofClutter(builder, 0, 0, size.X * 0.6, size.Z * 0.6, size.Y - 1.8, 2)
	end
end

local function radar(builder: Builder)
	local size = builder.size
	box(
		builder,
		Vector3.new(size.X, 14, size.Z),
		CFrame.new(0, 7, 0),
		builder.wall.color,
		Material.Concrete
	)
	roofDeck(builder, 0, 0, size.X, size.Z, 14)
	cylinder(
		builder,
		size.X * 0.42,
		size.Y * 0.4,
		CFrame.new(0, 14 + size.Y * 0.2, 0),
		builder.trim,
		Material.Concrete
	)
	local dome = math.min(size.X * 0.9, size.Y * 0.62)
	ball(
		builder,
		dome,
		CFrame.new(0, size.Y - dome * 0.38, 0),
		rgb(236, 238, 236),
		Material.SmoothPlastic
	)
	cylinder(
		builder,
		dome * 0.8,
		2.4,
		CFrame.new(0, size.Y - dome * 0.74, 0),
		builder.accent,
		Material.Metal
	)
end

local function coreDowntown(builder: Builder)
	local size = builder.size
	local y = 0
	local width = size.X
	box(
		builder,
		Vector3.new(width + 14, 4, width + 14),
		CFrame.new(0, 2, 0),
		rgb(206, 200, 188),
		Material.Marble
	)
	for index, share in { 0.3, 0.26, 0.22, 0.14 } do
		local height = (size.Y - 4) * share
		facade(builder, 0, 0, width, width, 4 + y, height, {
			floor = 11,
			band = 1.8,
			pier = 1.6,
			bay = 10,
			maxBays = 5,
			wall = rgb(236, 228, 208),
			material = Material.Limestone,
			glass = rgb(40, 92, 128),
			lit = 5,
		})
		y += height
		trim(
			builder,
			Vector3.new(width + 1.4, 1.6, width + 1.4),
			CFrame.new(0, 4 + y, 0),
			rgb(80, 214, 255),
			Material.Neon
		)
		if index < 4 then
			for _, sx in { -1, 1 } do
				for _, sz in { -1, 1 } do
					box(
						builder,
						Vector3.new(4, 16, 4),
						CFrame.new(sx * (width / 2 - 2), 4 + y + 6, sz * (width / 2 - 2)),
						rgb(214, 186, 118),
						Material.Metal
					)
				end
			end
		end
		width *= 0.78
	end
	ball(builder, 18, CFrame.new(0, y + 14, 0), rgb(96, 226, 255), Material.Neon)
	antenna(builder, 0, 0, y + 20, 46)
end

local function coreHarbour(builder: Builder)
	local size = builder.size
	-- Hangar base with a sail-shaped control tower.
	facade(builder, 0, 0, size.X, size.Z, 0, 34, {
		floor = 16,
		band = 4,
		pier = 2.4,
		bay = 10,
		wall = rgb(246, 244, 238),
		material = Material.Plaster,
		lit = 5,
	})
	roofDeck(builder, 0, 0, size.X, size.Z, 34, rgb(58, 116, 140))
	local rise = size.Y - 40
	for index, offset in { -7, 7 } do
		wedge(
			builder,
			Vector3.new(5, rise * (if index == 1 then 1 else 0.82), 44),
			CFrame.new(offset, 36 + rise * (if index == 1 then 0.5 else 0.41), 2),
			rgb(250, 250, 248),
			Material.SmoothPlastic
		)
	end
	facade(builder, 0, 12, 12, 20, 36, rise * 0.72, {
		floor = 10,
		band = 1.6,
		noPiers = true,
		wall = rgb(70, 206, 214),
		material = Material.Metal,
		maxFloors = 10,
	})
	trim(
		builder,
		Vector3.new(1.4, rise, 1.4),
		CFrame.new(-7, 36 + rise / 2, 24.4),
		rgb(86, 240, 236),
		Material.Neon
	)
	cylinder(builder, 30, 2, CFrame.new(18, 38, -14), rgb(66, 74, 84), Material.Asphalt)
	trim(
		builder,
		Vector3.new(3, 0.4, 14),
		CFrame.new(18, 39.2, -14),
		rgb(250, 250, 250),
		Material.SmoothPlastic
	)
	antenna(builder, -7, 22, size.Y - 6, 24)
end

local function coreIndustrial(builder: Builder)
	local size = builder.size
	cylinder(builder, size.X, 16, CFrame.new(0, 8, 0), rgb(120, 124, 128), Material.Concrete)
	cylinder(
		builder,
		size.X * 0.86,
		60,
		CFrame.new(0, 46, 0),
		rgb(190, 186, 176),
		Material.Concrete
	)
	ball(builder, size.X * 0.86, CFrame.new(0, 76, 0), rgb(206, 202, 192), Material.Concrete)
	for index = 0, 3 do
		cylinder(
			builder,
			size.X * 0.9,
			2,
			CFrame.new(0, 24 + index * 15, 0),
			rgb(255, 170, 60),
			Material.Neon
		).CastShadow =
			false
	end
	cylinder(
		builder,
		15,
		size.Y - 90,
		CFrame.new(0, 90 + (size.Y - 90) / 2, 0),
		rgb(84, 88, 94),
		Material.Metal
	)
	for index = 0, 4 do
		cylinder(
			builder,
			26 - index * 2,
			2.4,
			CFrame.new(0, 104 + index * (size.Y - 112) / 4, 0),
			rgb(104, 214, 255),
			Material.Neon
		).CastShadow =
			false
	end
	ball(builder, 17, CFrame.new(0, size.Y, 0), rgb(150, 236, 255), Material.Neon)
	for index = 0, 3 do
		local frame = CFrame.Angles(0, index * math.pi / 2 + math.pi / 4, 0)
		box(
			builder,
			Vector3.new(8, 104, 8),
			frame * CFrame.new(0, 52, -size.X * 0.56),
			rgb(138, 74, 56),
			Material.Brick
		)
		box(
			builder,
			Vector3.new(10, 5, 10),
			frame * CFrame.new(0, 105, -size.X * 0.56),
			rgb(222, 156, 52),
			Material.Metal
		)
		box(
			builder,
			Vector3.new(3, 3, size.X * 0.4),
			frame * CFrame.new(0, 88, -size.X * 0.42),
			rgb(84, 88, 94),
			Material.Metal
		)
	end
end

local function coreFortress(builder: Builder)
	local size = builder.size
	box(
		builder,
		Vector3.new(size.X, 18, size.Z),
		CFrame.new(0, 9, 0),
		rgb(112, 116, 112),
		Material.Concrete
	)
	box(
		builder,
		Vector3.new(size.X * 0.78, 16, size.Z * 0.78),
		CFrame.new(0, 26, 0),
		rgb(134, 136, 132),
		Material.Concrete
	)
	local height = size.Y - 40
	for index = 0, 3 do
		local frame = CFrame.Angles(0, index * math.pi / 2, 0)
		wedge(
			builder,
			Vector3.new(16, height, 15),
			frame * CFrame.new(0, 34 + height / 2, -14),
			rgb(88, 94, 98),
			Material.Slate
		)
	end
	box(
		builder,
		Vector3.new(9, height + 12, 9),
		CFrame.new(0, 34 + height / 2, 0) * CFrame.Angles(0, math.pi / 4, 0),
		rgb(166, 128, 255),
		Material.Neon
	)
	for index = 1, 3 do
		local y = 34 + height * (0.3 + index * 0.2)
		local ring = 50 - index * 7
		for side = 0, 7 do
			local frame = CFrame.Angles(0, side * math.pi / 4, 0)
			box(
				builder,
				Vector3.new(ring * 0.43, 3, 3),
				frame * CFrame.new(0, y, -ring / 2),
				rgb(74, 80, 86),
				Material.Metal
			)
		end
	end
	ball(builder, 15, CFrame.new(0, size.Y + 6, 0), rgb(196, 170, 255), Material.Neon)
end

local BUILDERS: { [string]: (builder: Builder) -> () } = {
	GlassTower = glassTower,
	DecoTower = decoTower,
	OfficeSlab = officeSlab,
	Apartment = apartment,
	Hotel = hotel,
	House = house,
	Barn = house,
	Shop = shop,
	Warehouse = warehouse,
	Silo = silo,
	CoolingTower = coolingTower,
	Plant = plant,
	BrutalTower = brutalTower,
	Bunker = bunker,
	Radar = radar,
	CoreDowntown = coreDowntown,
	CoreHarbour = coreHarbour,
	CoreIndustrial = coreIndustrial,
	CoreFortress = coreFortress,
}

local CYLINDRICAL = { CoolingTower = true, Silo = true, CoreIndustrial = true }

local function makeBuilder(plan: BuildingPlan, detail: number): Builder
	-- Colours come from their own stream so every detail level matches.
	local paint = Random.new(plan.seed)
	local palette = PALETTES[plan.style] or PALETTES.Downtown
	local model = Instance.new("Model")
	model.Name = plan.id
	return {
		model = model,
		origin = plan.cframe,
		random = Random.new(plan.seed + 17),
		detail = detail,
		parts = {},
		core = {},
		wall = pick(paint, palette.walls),
		trim = pick(paint, palette.trims),
		glass = pick(paint, palette.glass),
		roof = pick(paint, palette.roofs),
		accent = pick(paint, palette.accents),
		size = plan.size,
	}
end

function BuildingKit.Build(plan: BuildingPlan, detail: number): Built
	local builder = makeBuilder(plan, detail)
	local construct = BUILDERS[plan.kind] or officeSlab
	construct(builder)
	return { model = builder.model, parts = builder.parts, core = builder.core }
end

-- One or two parts that stand in for a building across the island.
function BuildingKit.BuildSilhouette(plan: BuildingPlan): Built
	local builder = makeBuilder(plan, 0)
	local size = plan.size
	local glassy = plan.kind == "GlassTower"
	local color = if glassy
		then builder.glass:Lerp(rgb(190, 200, 210), 0.35)
		else builder.wall.color:Lerp(builder.glass, 0.3)
	local function add(part: Part)
		part.CastShadow = false
	end
	if CYLINDRICAL[plan.kind] then
		add(
			cylinder(
				builder,
				size.X * 0.8,
				size.Y,
				CFrame.new(0, size.Y / 2, 0),
				if plan.kind == "CoreIndustrial" then rgb(190, 186, 176) else rgb(202, 200, 194),
				Material.Concrete
			)
		)
	elseif plan.kind == "House" or plan.kind == "Barn" then
		add(
			box(
				builder,
				Vector3.new(size.X, size.Y * 0.62, size.Z),
				CFrame.new(0, size.Y * 0.31, 0),
				builder.wall.color,
				Material.Concrete
			)
		)
		gable(
			builder,
			size.X,
			size.Z,
			size.Y * 0.62,
			size.Y * 0.38,
			builder.roof,
			Material.Concrete
		)
	elseif size.Y > 90 then
		add(
			box(
				builder,
				Vector3.new(size.X * 0.92, size.Y * 0.58, size.Z * 0.92),
				CFrame.new(0, size.Y * 0.29, 0),
				color,
				Material.Concrete
			)
		)
		add(
			box(
				builder,
				Vector3.new(size.X * 0.68, size.Y * 0.42, size.Z * 0.68),
				CFrame.new(0, size.Y * 0.79, 0),
				color,
				Material.Concrete
			)
		)
	else
		add(box(builder, size, CFrame.new(0, size.Y / 2, 0), color, Material.Concrete))
	end
	return { model = builder.model, parts = builder.parts, core = builder.core }
end

-- Slumped slabs, steel and dust-coloured spoil in the building's own colours.
function BuildingKit.BuildRubble(plan: BuildingPlan): Built
	local builder = makeBuilder(plan, 2)
	local random = Random.new(plan.seed + 91)
	local size = plan.size
	local pile = math.clamp(size.Y * 0.11, 3, 17)
	local count = math.clamp(math.floor(size.X * size.Z / 130), 6, 16)
	for index = 1, count do
		local ring = math.sqrt(random:NextNumber())
		local angle = random:NextNumber(0, math.pi * 2)
		local x = math.cos(angle) * ring * size.X * 0.46
		local z = math.sin(angle) * ring * size.Z * 0.46
		local height = pile * (1.15 - ring) * random:NextNumber(0.5, 1.1) + 1.5
		local slab = Vector3.new(random:NextNumber(5, 14), height, random:NextNumber(5, 13))
		local dusty = builder.wall.color:Lerp(rgb(128, 122, 114), random:NextNumber(0.25, 0.7))
		box(
			builder,
			slab,
			CFrame.new(x, height * 0.3, z)
				* CFrame.Angles(
					random:NextNumber(-0.5, 0.5),
					random:NextNumber(0, 6.28),
					random:NextNumber(-0.5, 0.5)
				),
			dusty,
			if index % 3 == 0 then Material.Rock else builder.wall.material
		)
	end
	for _ = 1, 5 do
		trim(
			builder,
			Vector3.new(0.6, random:NextNumber(9, 18), 0.6),
			CFrame.new(
				random:NextNumber(-0.4, 0.4) * size.X,
				pile * 0.5,
				random:NextNumber(-0.4, 0.4) * size.Z
			)
				* CFrame.Angles(random:NextNumber(-0.9, 0.9), 0, random:NextNumber(-0.9, 0.9)),
			rgb(108, 74, 60),
			Material.CorrodedMetal
		)
	end
	return { model = builder.model, parts = builder.parts, core = builder.core }
end

BuildingKit.PropKit = PropKit

return table.freeze(BuildingKit)
