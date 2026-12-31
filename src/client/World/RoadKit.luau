--!strict

-- Draws roads, kerbs, pavements and markings from WorldPlan with crisp flat
-- parts. The base layer (asphalt, block footprints, centre lines) is built once
-- and stays, because roads are what makes a city readable from a helicopter.
-- Detail (rounded kerbs, dashes, crossings) is built per chunk near the camera.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local RoadKit = {}

local rgb = Color3.fromRGB
local Material = Enum.Material

-- Heights above the settlement's ground. Each layer clears the one below by
-- enough to stay solid at long range.
local ROAD_TOP = 0.26
local PAINT_TOP = 0.34
local FAR_PAVEMENT_TOP = 0.5
local KERB_TOP = 0.7
local PAVEMENT_TOP = 0.76
local VERGE_WIDTH = 5
local KERB_WIDTH = 1.2
local FAR_INSET = 4
-- Zebra crossing: gap after the junction, then depth, then the stop line.
local CROSSING_GAP = 2
local CROSSING_DEPTH = 8
local STOP_GAP = 2.5
local STOP_DEPTH = 1.6

RoadKit.PavementTop = PAVEMENT_TOP
RoadKit.ParkingLane = 6

-- Kerb to middle, less any row of parked cars: one lane, or on an avenue two.
function RoadKit.LaneWidth(halfWidth: number, avenue: boolean): number
	if avenue then
		return if halfWidth > 20 then (halfWidth - RoadKit.ParkingLane - 1) / 2 else 7.6
	end
	return math.max(7.3, halfWidth - RoadKit.ParkingLane - 1.5)
end

local ASPHALT = rgb(66, 69, 75)
local ASPHALT_SMALL = rgb(74, 77, 82)
local KERB = rgb(196, 194, 186)
local WHITE = rgb(232, 232, 226)
local YELLOW = rgb(240, 186, 62)

local PAVEMENT_BY_STYLE: { [string]: Color3 } = {
	Downtown = rgb(168, 166, 160),
	Harbour = rgb(196, 182, 158),
	Industrial = rgb(150, 150, 146),
	Fortress = rgb(142, 146, 144),
	Town = rgb(172, 164, 150),
	Reef = rgb(206, 214, 212),
	Foundry = rgb(142, 142, 146),
	Outpost = rgb(168, 176, 172),
	MoonGarden = rgb(196, 196, 206),
	MoonPort = rgb(158, 158, 168),
	MoonMine = rgb(142, 140, 148),
	MoonStation = rgb(184, 190, 204),
	MoonCamp = rgb(150, 150, 160),
}

local function slab(
	size: Vector3,
	frame: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = material
	part.Parent = parent
	return part
end

-- A flat rectangle whose top face sits `top` above `frame`.
local function sheet(
	frame: CFrame,
	x: number,
	z: number,
	width: number,
	depth: number,
	top: number,
	thickness: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance
): Part
	return slab(
		Vector3.new(width, thickness, depth),
		frame * CFrame.new(x, top - thickness / 2, z),
		color,
		material,
		parent
	)
end

local function paint(
	frame: CFrame,
	x: number,
	z: number,
	width: number,
	depth: number,
	color: Color3,
	parent: Instance
)
	sheet(frame, x, z, width, depth, PAINT_TOP, 0.2, color, Material.SmoothPlastic, parent)
end

-- A rectangle with rounded or cut corners.
function RoadKit.Plate(
	frame: CFrame,
	size: Vector2,
	radius: number,
	cut: boolean,
	top: number,
	thickness: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance,
	collide: boolean?
)
	radius = math.clamp(radius, 0, math.min(size.X, size.Y) / 2 - 0.5)
	local parts = {} :: { BasePart }
	table.insert(
		parts,
		sheet(frame, 0, 0, size.X, size.Y - radius * 2, top, thickness, color, material, parent)
	)
	if radius > 0.2 then
		for _, side in { -1, 1 } do
			table.insert(
				parts,
				sheet(
					frame,
					0,
					side * (size.Y - radius) / 2,
					size.X - radius * 2,
					radius,
					top,
					thickness,
					color,
					material,
					parent
				)
			)
			for _, across in { -1, 1 } do
				local corner = frame
					* CFrame.new(
						across * (size.X / 2 - radius),
						top - thickness / 2,
						side * (size.Y / 2 - radius)
					)
				if cut then
					local wedge = Instance.new("WedgePart")
					wedge.Anchored = true
					wedge.CanCollide = false
					wedge.CanQuery = false
					wedge.CanTouch = false
					wedge.CastShadow = false
					wedge.Size = Vector3.new(thickness, radius, radius)
					-- The wedge's right angle points at the middle of the block.
					local up = corner:VectorToWorldSpace(Vector3.new(across, 0, 0))
					local back = corner:VectorToWorldSpace(Vector3.new(0, 0, -side))
					wedge.CFrame = CFrame.fromMatrix(
						(corner * CFrame.new(across * radius / 2, 0, side * radius / 2)).Position,
						up:Cross(back),
						up,
						back
					)
					wedge.Color = color
					wedge.Material = material
					wedge.Parent = parent
					table.insert(parts, wedge)
				else
					local disc = slab(
						Vector3.new(thickness, radius * 2, radius * 2),
						corner * CFrame.new(0, -0.015, 0) * CFrame.Angles(0, 0, math.pi / 2),
						color,
						material,
						parent
					)
					disc.Shape = Enum.PartType.Cylinder
					table.insert(parts, disc)
				end
			end
		end
	end
	if collide then
		for _, part in parts do
			part.CanCollide = true
		end
	end
end

local function streetFrame(street: WorldPlan.StreetPlan): (CFrame, number)
	-- X points right and -Z points forward; the origin is the clear road's middle.
	local along = street.to - street.from
	local unit = along.Unit
	local start = street.from + unit * street.fromInset
	local finish = street.to - unit * street.toInset
	return CFrame.lookAt((start + finish) / 2, finish), (finish - start).Magnitude
end
RoadKit.StreetFrame = streetFrame

local function buildVerge(frame: CFrame, x: number, length: number, color: Color3, parent: Instance)
	sheet(frame, x, 0, VERGE_WIDTH, length, FAR_PAVEMENT_TOP, 1.6, color, Material.Pavement, parent)
end

local function buildStreetBase(street: WorldPlan.StreetPlan, style: string, parent: Instance)
	local frame, length = streetFrame(street)
	sheet(
		frame,
		0,
		0,
		street.halfWidth * 2,
		length,
		ROAD_TOP,
		1.4,
		if street.avenue then ASPHALT else ASPHALT_SMALL,
		Material.Asphalt,
		parent
	)
	if street.avenue then
		for _, x in { -0.9, 0.9 } do
			paint(frame, x, 0, 0.8, length - 4, YELLOW, parent)
		end
	end
	local color = PAVEMENT_BY_STYLE[style] or KERB
	if street.leftOpen then
		buildVerge(frame, -street.halfWidth - VERGE_WIDTH / 2, length, color, parent)
	end
	if street.rightOpen then
		buildVerge(frame, street.halfWidth + VERGE_WIDTH / 2, length, color, parent)
	end
end

local function buildJunction(junction: WorldPlan.JunctionPlan, style: string, parent: Instance)
	local frame = junction.frame
	sheet(
		frame,
		0,
		0,
		junction.halfX * 2,
		junction.halfZ * 2,
		ROAD_TOP,
		1.4,
		ASPHALT,
		Material.Asphalt,
		parent
	)
	-- Close the pavement round the sides no road leaves by.
	local color = PAVEMENT_BY_STYLE[style] or KERB
	local function edge(x: number, z: number, width: number, depth: number)
		sheet(frame, x, z, width, depth, FAR_PAVEMENT_TOP, 1.6, color, Material.Pavement, parent)
	end
	local before = if junction.north then 0 else VERGE_WIDTH
	local after = if junction.south then 0 else VERGE_WIDTH
	for _, side in { { junction.east, 1 }, { junction.west, -1 } } :: { { any } } do
		if not side[1] then
			edge(
				side[2] * (junction.halfX + VERGE_WIDTH / 2),
				(after - before) / 2,
				VERGE_WIDTH,
				junction.halfZ * 2 + before + after
			)
		end
	end
	for _, side in { { junction.south, 1 }, { junction.north, -1 } } :: { { any } } do
		if not side[1] then
			edge(0, side[2] * (junction.halfZ + VERGE_WIDTH / 2), junction.halfX * 2, VERGE_WIDTH)
		end
	end
end

type Stretch = { from: Vector3, to: Vector3 }

-- Highway surface as short slabs; bridges and town main streets draw their own.
function RoadKit.HighwayStretches(highway: WorldPlan.HighwayPlan): { Stretch }
	local stretches = {} :: { Stretch }
	local points = highway.points
	local index = 1
	while index < #points do
		local a = points[index]
		-- Two samples per slab where the road runs nearly straight.
		local nextIndex = index + 1
		local b = points[nextIndex]
		local c = points[index + 2]
		if
			c
			and not (a.street or b.street or c.street or a.bridge or b.bridge or c.bridge)
			and (b.position - a.position).Unit:Dot((c.position - b.position).Unit) > 0.9994
		then
			nextIndex = index + 2
			b = c
		end
		if not (a.street and b.street) and not (a.bridge and b.bridge) then
			table.insert(stretches, { from = a.position, to = b.position })
		end
		index = nextIndex
	end
	return stretches
end

local function buildHighwayBase(
	highway: WorldPlan.HighwayPlan,
	stretches: { Stretch },
	parent: Instance,
	breathe: () -> ()
)
	for index, stretch in stretches do
		local frame = CFrame.lookAt((stretch.from + stretch.to) / 2, stretch.to)
		local length = (stretch.to - stretch.from).Magnitude + 1.2
		-- Neighbouring slabs overlap on bends; a hair of height keeps them steady.
		local lift = if index % 2 == 0 then 0.012 else 0
		sheet(
			frame,
			0,
			0,
			highway.halfWidth * 2,
			length,
			ROAD_TOP - 0.02 + lift,
			2.4,
			ASPHALT,
			Material.Asphalt,
			parent
		)
		for _, x in { -0.9, 0.9 } do
			paint(frame, x, 0, 0.8, length - 1, YELLOW, parent)
		end
		breathe()
	end
end

-- Outposts have no air for a lawn. Nor has the moon, but one city there grows its own.
local BARE =
	{ Outpost = true, MoonPort = true, MoonMine = true, MoonStation = true, MoonCamp = true }
local function isGreen(block: WorldPlan.BlockPlan): boolean
	return (block.kind == "Park" or block.kind == "Suburb") and not BARE[block.style]
end

-- Everything on one map that must be visible from any distance.
function RoadKit.BuildBase(
	plan: WorldPlan.Plan,
	region: WorldPlan.Region,
	parent: Instance,
	breathe: () -> ()
)
	local styles = {} :: { [string]: string }
	for _, group in { plan.cities, plan.towns } do
		for _, city in group do
			styles[city.cityId] = city.style
		end
	end
	for _, street in plan.streets do
		if WorldPlan.RegionAt(street.from.X) ~= region then
			continue
		end
		buildStreetBase(street, styles[street.cityId], parent)
		breathe()
	end
	for _, junction in plan.junctions do
		if WorldPlan.RegionAt(junction.frame.X) ~= region then
			continue
		end
		buildJunction(junction, styles[junction.cityId], parent)
		breathe()
	end
	for _, block in plan.blocks do
		if WorldPlan.RegionAt(block.center.X) ~= region then
			continue
		end
		local green = isGreen(block)
		sheet(
			block.frame,
			0,
			0,
			block.size.X - FAR_INSET * 2,
			block.size.Y - FAR_INSET * 2,
			FAR_PAVEMENT_TOP,
			1.6,
			if green then rgb(104, 134, 74) else PAVEMENT_BY_STYLE[block.style],
			if green then Material.Grass else Material.Pavement,
			parent
		)
		breathe()
	end
	for _, highway in plan.highways do
		if WorldPlan.RegionAt(highway.points[1].position.X) == region then
			buildHighwayBase(highway, RoadKit.HighwayStretches(highway), parent, breathe)
		end
	end
end

function RoadKit.BuildHighwayDetail(
	highway: WorldPlan.HighwayPlan,
	stretches: { Stretch },
	first: number,
	last: number,
	parent: Instance
)
	local edge = highway.halfWidth
	for index = first, last do
		local stretch = stretches[index]
		local frame = CFrame.lookAt((stretch.from + stretch.to) / 2, stretch.to)
		local length = (stretch.to - stretch.from).Magnitude + 0.6
		for _, side in { -1, 1 } do
			paint(frame, side * (edge - 2.4), 0, 0.6, length, WHITE, parent)
			if index % 2 == 0 or length > 18 then
				paint(frame, side * 9, 0, 0.6, 9, WHITE, parent)
			end
		end
	end
end

-- Markings that only matter up close.
function RoadKit.BuildStreetDetail(street: WorldPlan.StreetPlan, parent: Instance)
	local frame, length = streetFrame(street)
	local half = street.halfWidth
	-- `forward` is the end at `to`; its approach lane is on the right.
	local function finishEnd(forward: number, crossing: boolean): number
		if not crossing or length < 50 then
			return 3
		end
		local direction = -forward
		local middle = length / 2 - CROSSING_GAP - CROSSING_DEPTH / 2
		local bars = math.floor((half * 2 - 3) / 4.6)
		for bar = 1, bars do
			paint(
				frame,
				(bar - (bars + 1) / 2) * 4.6,
				direction * middle,
				2.4,
				CROSSING_DEPTH,
				WHITE,
				parent
			)
		end
		local stop = middle - CROSSING_DEPTH / 2 - STOP_GAP
		paint(frame, forward * half / 2, direction * stop, half - 2.6, STOP_DEPTH, WHITE, parent)
		return CROSSING_GAP + CROSSING_DEPTH + STOP_GAP + STOP_DEPTH
	end
	local atTo = finishEnd(1, street.toCrossing)
	local atFrom = finishEnd(-1, street.fromCrossing)
	local clear = length - atTo - atFrom
	local shift = (atTo - atFrom) / 2
	if clear < 16 then
		return
	end
	local function dashes(x: number, spacing: number, dash: number)
		local count = math.floor(clear / spacing)
		for index = 1, count do
			paint(
				frame,
				x,
				shift - clear / 2 + (index - 0.5) * clear / count,
				0.6,
				dash,
				WHITE,
				parent
			)
		end
	end
	if street.avenue then
		local lane = RoadKit.LaneWidth(half, true)
		dashes(-lane - 0.9, 19, 8)
		dashes(lane + 0.9, 19, 8)
		if half > 20 then
			for _, side in { -1, 1 } do
				paint(
					frame,
					side * (half - RoadKit.ParkingLane),
					shift,
					0.4,
					clear - 6,
					WHITE,
					parent
				)
			end
		end
	else
		dashes(0, 15, 7)
	end
end

-- Kerb, pavement and whatever fills the middle of a block.
function RoadKit.BuildPavement(block: WorldPlan.BlockPlan, parent: Instance)
	local frame, size, radius, cut = block.frame, block.size, block.cornerRadius, block.cutCorners
	RoadKit.Plate(frame, size, radius, cut, KERB_TOP, 1.8, KERB, Material.Concrete, parent, true)
	local inner = size - Vector2.one * KERB_WIDTH * 2
	local color = PAVEMENT_BY_STYLE[block.style] or KERB
	local material = Material.Pavement
	if block.kind == "Core" then
		color, material = rgb(206, 200, 188), Material.Marble
	elseif block.kind == "Yard" or block.kind == "Power" then
		color, material = rgb(122, 126, 128), Material.Concrete
	end
	RoadKit.Plate(
		frame,
		inner,
		radius - KERB_WIDTH * 0.5,
		cut,
		PAVEMENT_TOP,
		1.8,
		color,
		material,
		parent
	)
	if isGreen(block) then
		RoadKit.Plate(
			frame,
			size - Vector2.one * 16,
			radius * 0.7,
			cut,
			PAVEMENT_TOP + 0.1,
			1.8,
			if block.style == "Harbour" then rgb(122, 152, 82) else rgb(104, 134, 74),
			Material.Grass,
			parent
		)
	elseif block.kind == "Core" then
		RoadKit.Plate(
			frame,
			size - Vector2.one * 20,
			radius * 0.7,
			cut,
			PAVEMENT_TOP + 0.08,
			1.8,
			rgb(150, 152, 156),
			Material.CeramicTiles,
			parent
		)
	end
end

return table.freeze(RoadKit)
