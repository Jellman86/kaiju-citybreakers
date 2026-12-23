--!strict

-- Everything between the buildings: pavements, road markings, lamps, trees,
-- parked cars, live traffic, forests and harbour shipping. All of it is local
-- and cosmetic, and all of it reacts when a kaiju walks through.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PropKit = require(ReplicatedStorage.Shared.World.PropKit)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type Prop = {
	parts: { BasePart },
	position: Vector3,
	kind: string,
	crushed: boolean,
	shovedAt: number?,
}

type Chunk = {
	center: Vector3,
	reach: number,
	range: number,
	build: (chunk: Chunk, model: Model) -> (),
	model: Model?,
	props: { Prop },
	queued: boolean,
	distance: number,
	street: WorldPlan.StreetPlan?,
}

type Car = {
	part: MeshPart,
	street: WorldPlan.StreetPlan,
	forward: boolean,
	travelled: number,
	speed: number,
	lane: number,
	height: number,
	wrecked: boolean,
	-- Shoved out of its lane; it waits until this time before driving back.
	haltedUntil: number,
	-- Fleeing the kaiju; it may not turn round again before this time.
	turnedAt: number,
}

local CityDecorController = {}
CityDecorController.__index = CityDecorController

local STREET_RANGE = 460
local PAVEMENT_RANGE = 1500
local FOREST_RANGE = 640
local FOREST_CELL = 104
local BUILD_BUDGET = 0.0018
local MAXIMUM_CARS = 26
local CRUSH_RADIUS = 19
local PANIC_RADIUS = 170
local PANIC_SPEED = 2.1
local VEHICLE_RADIUS = 6.5
-- A helicopter passing overhead leaves the street alone.
local VEHICLE_REACH_UP = 11
local rgb = Color3.fromRGB
local Material = Enum.Material

local function makePart(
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

-- Fills any flat triangle with two wedges.
local function triangle(
	a: Vector3,
	b: Vector3,
	c: Vector3,
	thickness: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance
)
	local ab, ac, bc = b - a, c - a, c - b
	local abd, acd, bcd = ab:Dot(ab), ac:Dot(ac), bc:Dot(bc)
	if abd > acd and abd > bcd then
		c, a = a, c
	elseif acd > bcd and acd > abd then
		a, b = b, a
	end
	ab, ac, bc = b - a, c - a, c - b
	local right = ac:Cross(ab).Unit
	local up = bc:Cross(right).Unit
	local back = bc.Unit
	local height = math.abs(ab:Dot(up))
	local function side(size: Vector3, frame: CFrame)
		local part = Instance.new("WedgePart")
		part.Anchored = true
		part.CanCollide = true
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Size = size
		part.CFrame = frame
		part.Color = color
		part.Material = material
		part.Parent = parent
	end
	local first = math.abs(ab:Dot(back))
	local second = math.abs(ac:Dot(back))
	if height < 0.05 then
		return
	end
	if first > 0.05 then
		side(Vector3.new(thickness, height, first), CFrame.fromMatrix((a + b) / 2, right, up, back))
	end
	if second > 0.05 then
		side(
			Vector3.new(thickness, height, second),
			CFrame.fromMatrix((a + c) / 2, -right, up, -back)
		)
	end
end

local function plate(
	corners: { Vector3 },
	top: number,
	thickness: number,
	color: Color3,
	material: Enum.Material,
	parent: Instance
)
	local lift = Vector3.new(0, top - thickness / 2, 0)
	triangle(
		corners[1] + lift,
		corners[2] + lift,
		corners[3] + lift,
		thickness,
		color,
		material,
		parent
	)
	triangle(
		corners[1] + lift,
		corners[3] + lift,
		corners[4] + lift,
		thickness,
		color,
		material,
		parent
	)
end

local function shrink(corners: { Vector3 }, center: Vector3, amount: number): { Vector3 }
	local result = {} :: { Vector3 }
	for index, corner in corners do
		local inward = center - corner
		result[index] = corner + inward.Unit * amount * 1.35
	end
	return result
end

function CityDecorController.new(cityVisualController: any)
	local self = setmetatable({}, CityDecorController)
	self._visuals = cityVisualController
	self._folder = nil :: Folder?
	self._chunks = {} :: { Chunk }
	self._active = {} :: { [Chunk]: boolean }
	self._queue = {} :: { Chunk }
	self._scanIndex = 1
	self._forest = {} :: { [string]: Chunk }
	self._cars = {} :: { Car }
	self._streetLinks = {} :: { [string]: { WorldPlan.StreetPlan } }
	self._connections = {} :: { RBXScriptConnection }
	self._crushClock = 0
	self._faded = {} :: { [BasePart]: boolean }
	self._fadeClock = 0
	self._vehiclePositions = {} :: { [Model]: Vector3 }
	self._footsteps = {} :: { [Model]: { position: Vector3, travelled: number } }
	return self
end

local function addProp(chunk: Chunk, kind: string, position: Vector3, parts: { BasePart })
	table.insert(chunk.props, { parts = parts, position = position, kind = kind, crushed = false })
end

local TREE_BY_STYLE: { [string]: string } = {
	Downtown = "Broadleaf",
	Harbour = "Palm",
	Industrial = "Broadleaf",
	Fortress = "Pine",
	Town = "Broadleaf",
}

local function plantTree(
	chunk: Chunk,
	model: Model,
	species: string,
	position: Vector3,
	random: Random,
	scale: number
)
	local size = scale * random:NextNumber(0.8, 1.2)
	local tree = PropKit.Clone(species, size)
	if not tree then
		return
	end
	tree.CFrame = CFrame.new(position + Vector3.new(0, tree.Size.Y / 2 - 0.4, 0))
		* CFrame.Angles(0, random:NextNumber(0, 6.28), 0)
	tree.Parent = model
	addProp(chunk, "Tree", position, { tree })
end

local PARKED = {
	"Hatchback",
	"RedCar",
	"Taxi",
	"TealSedan",
	"Pickup",
	"CreamCar",
	"Sedan",
	"OrangeVan",
	"TealSedan",
	"RedCar",
	"Van",
	"RedTruck",
	"Hatchback",
	"CreamCar",
}

local function parkCar(chunk: Chunk, model: Model, frame: CFrame, random: Random)
	local car = PropKit.Clone(PARKED[random:NextInteger(1, #PARKED)], 1.12)
	if not car then
		return
	end
	car.CFrame = frame * CFrame.new(0, car.Size.Y / 2, 0)
	car.Parent = model
	addProp(chunk, "Car", frame.Position, { car })
end

local function lamp(chunk: Chunk, model: Model, frame: CFrame)
	local pole = makePart(
		Vector3.new(0.7, 17, 0.7),
		frame * CFrame.new(0, 8.5, 0),
		rgb(58, 64, 72),
		Material.Metal,
		model
	)
	local arm = makePart(
		Vector3.new(0.5, 0.5, 7),
		frame * CFrame.new(0, 16.8, -3),
		rgb(58, 64, 72),
		Material.Metal,
		model
	)
	local head = makePart(
		Vector3.new(1.3, 0.5, 2.6),
		frame * CFrame.new(0, 16.5, -6),
		rgb(255, 226, 170),
		Material.Neon,
		model
	)
	addProp(chunk, "Lamp", frame.Position, { pole, arm, head })
end

function CityDecorController:_blockChunk(block: WorldPlan.BlockPlan)
	-- Pavement is cheap and visible from far away, so it streams separately.
	local reach = (block.corners[1] - block.corners[3]).Magnitude / 2
	local function pavement(_chunk: Chunk, model: Model)
		local kind = block.kind
		if kind == "Suburb" or kind == "Park" then
			plate(block.corners, 0.55, 1.6, rgb(170, 168, 160), Material.Pavement, model)
			plate(
				shrink(block.corners, block.center, 8),
				0.75,
				1.2,
				if block.style == "Harbour" then rgb(122, 152, 82) else rgb(104, 134, 74),
				Material.Grass,
				model
			)
		elseif kind == "Core" then
			plate(block.corners, 0.6, 1.6, rgb(206, 200, 188), Material.Marble, model)
			plate(
				shrink(block.corners, block.center, 9),
				0.75,
				1.2,
				rgb(150, 152, 156),
				Material.CeramicTiles,
				model
			)
		elseif kind == "Yard" then
			plate(block.corners, 0.6, 1.6, rgb(122, 126, 128), Material.Concrete, model)
		else
			plate(
				block.corners,
				0.6,
				1.6,
				if block.style == "Fortress" then rgb(142, 144, 140) else rgb(176, 173, 165),
				Material.Pavement,
				model
			)
		end
	end
	self:_addChunk(block.center, reach, PAVEMENT_RANGE, pavement)

	self:_addChunk(block.center, reach, STREET_RANGE, function(chunk, model)
		local random = Random.new(block.seed)
		local species = TREE_BY_STYLE[block.style] or "Broadleaf"
		local y = block.center.Y + 0.6
		if block.kind == "Park" then
			for _ = 1, 15 do
				local u, v = random:NextNumber(0.12, 0.88), random:NextNumber(0.12, 0.88)
				if math.abs(u - 0.5) < 0.12 or math.abs(v - 0.5) < 0.1 then
					continue
				end
				local top = block.corners[1]:Lerp(block.corners[2], u)
				local bottom = block.corners[4]:Lerp(block.corners[3], u)
				plantTree(
					chunk,
					model,
					if random:NextNumber() < 0.7 then species else "Maple",
					top:Lerp(bottom, v) + Vector3.new(0, 0.6, 0),
					random,
					1.15
				)
			end
			local north = (block.corners[1] + block.corners[2]) / 2
			local south = (block.corners[3] + block.corners[4]) / 2
			local east = (block.corners[2] + block.corners[3]) / 2
			local west = (block.corners[4] + block.corners[1]) / 2
			for _, path in { { north, south }, { west, east } } do
				local middle = (path[1] + path[2]) / 2 + Vector3.new(0, 0.62, 0)
				makePart(
					Vector3.new(8, 0.5, (path[2] - path[1]).Magnitude),
					CFrame.lookAt(middle, path[2] + Vector3.new(0, 0.62, 0)),
					rgb(204, 186, 150),
					Material.Sand,
					model
				)
			end
			-- Fountain.
			local base = CFrame.new(block.center + Vector3.new(0, 1.5, 0))
				* CFrame.Angles(0, 0, math.pi / 2)
			local rim =
				makePart(Vector3.new(2.4, 26, 26), base, rgb(208, 204, 194), Material.Marble, model)
			rim.Shape = Enum.PartType.Cylinder
			local water =
				makePart(Vector3.new(2.5, 23, 23), base, rgb(76, 170, 190), Material.Glass, model)
			water.Shape = Enum.PartType.Cylinder
			local spire = makePart(
				Vector3.new(11, 3, 3),
				base * CFrame.new(5, 0, 0),
				rgb(208, 204, 194),
				Material.Marble,
				model
			)
			spire.Shape = Enum.PartType.Cylinder
			local spray = Instance.new("ParticleEmitter")
			spray.Texture = "rbxasset://textures/particles/sparkles_main.dds"
			spray.Color = ColorSequence.new(rgb(210, 240, 255))
			spray.Rate = 26
			spray.Lifetime = NumberRange.new(1, 1.4)
			spray.Speed = NumberRange.new(16, 20)
			spray.Acceleration = Vector3.new(0, -32, 0)
			spray.SpreadAngle = Vector2.new(16, 16)
			spray.Size = NumberSequence.new(1.6, 0.4)
			spray.EmissionDirection = Enum.NormalId.Right
			spray.Parent = spire
			return
		end
		if block.kind == "Yard" then
			-- Container stacks around the edge, painted landing pad in the middle.
			local colours =
				{ rgb(196, 92, 62), rgb(66, 124, 148), rgb(222, 168, 66), rgb(98, 132, 92) }
			for index = 1, 4 do
				local corner = block.corners[index]:Lerp(block.center, 0.24)
				local toward = block.corners[index % 4 + 1]
				local frame = CFrame.lookAt(corner, Vector3.new(toward.X, corner.Y, toward.Z))
				for level = 0, random:NextInteger(0, 1) do
					makePart(
						Vector3.new(8, 8, 20),
						frame * CFrame.new(0, 4.6 + level * 8, -8),
						colours[random:NextInteger(1, 4)],
						Material.CorrodedMetal,
						model
					).CastShadow =
						true
				end
			end
			local pad = makePart(
				Vector3.new(0.4, 38, 38),
				CFrame.new(block.center + Vector3.new(0, 0.62, 0))
					* CFrame.Angles(0, 0, math.pi / 2),
				rgb(64, 70, 78),
				Material.Asphalt,
				model
			)
			pad.Shape = Enum.PartType.Cylinder
			for _, bar in { { -6, 0, 2, 18 }, { 6, 0, 2, 18 }, { 0, 0, 12, 2 } } do
				makePart(
					Vector3.new(bar[3], 0.3, bar[4]),
					CFrame.new(block.center + Vector3.new(bar[1], 0.78, bar[2])),
					rgb(246, 214, 84),
					Material.SmoothPlastic,
					model
				)
			end
			return
		end
		if block.kind == "Core" then
			for index = 1, 4 do
				local a, b = block.corners[index], block.corners[index % 4 + 1]
				for step = 1, 3 do
					local position = a:Lerp(b, step / 4):Lerp(block.center, 0.1)
					plantTree(
						chunk,
						model,
						species,
						position + Vector3.new(0, 0.6, 0),
						random,
						0.95
					)
				end
			end
			return
		end
		-- Street trees line the kerb.
		local spacing = if block.kind == "Suburb" then 30 else 38
		for index = 1, 4 do
			local a, b = block.corners[index], block.corners[index % 4 + 1]
			local length = (b - a).Magnitude
			local inward = (block.center - (a + b) / 2).Unit * 4
			for step = 1, math.floor((length - 16) / spacing) do
				if random:NextNumber() < 0.72 then
					local position = a:Lerp(b, (step * spacing) / length) + inward
					plantTree(
						chunk,
						model,
						species,
						Vector3.new(position.X, y, position.Z),
						random,
						if block.kind == "Suburb" then 0.95 else 0.72
					)
				end
			end
		end
		if block.kind == "Suburb" then
			for _ = 1, 5 do
				local u, v = random:NextNumber(0.2, 0.8), random:NextNumber(0.42, 0.58)
				local position = block.corners[1]
					:Lerp(block.corners[2], u)
					:Lerp(block.corners[4]:Lerp(block.corners[3], u), v)
				plantTree(chunk, model, species, Vector3.new(position.X, y, position.Z), random, 1)
			end
		end
	end)
end

function CityDecorController:_streetChunk(street: WorldPlan.StreetPlan)
	local along = street.to - street.from
	local length = along.Magnitude
	local center = (street.from + street.to) / 2
	local chunk = self:_addChunk(center, length / 2, STREET_RANGE, function(streetChunk, model)
		local random = Random.new(math.floor(math.abs(center.X * 13 + center.Z * 7)) + 1)
		local frame = CFrame.lookAt(center, street.to)
		local clear = length - 62
		if clear < 20 then
			return
		end
		local lift = 0.32
		if street.avenue then
			for _, x in { -0.8, 0.8 } do
				makePart(
					Vector3.new(0.6, 0.3, clear),
					frame * CFrame.new(x, lift, 0),
					rgb(236, 186, 70),
					Material.SmoothPlastic,
					model
				)
			end
			for _, x in { -11, 11 } do
				local dashes = math.floor(clear / 18)
				for index = 1, dashes do
					makePart(
						Vector3.new(0.6, 0.3, 8),
						frame * CFrame.new(x, lift, -clear / 2 + (index - 0.5) * clear / dashes),
						rgb(226, 226, 220),
						Material.SmoothPlastic,
						model
					)
				end
			end
		else
			local dashes = math.floor(clear / 16)
			for index = 1, dashes do
				makePart(
					Vector3.new(0.6, 0.3, 7),
					frame * CFrame.new(0, lift, -clear / 2 + (index - 0.5) * clear / dashes),
					rgb(226, 226, 220),
					Material.SmoothPlastic,
					model
				)
			end
		end
		-- Zebra crossings at both ends.
		local bars = math.floor(street.halfWidth * 2 / 5) - 1
		for _, zEnd in { -1, 1 } do
			for index = 1, bars do
				makePart(
					Vector3.new(2.3, 0.3, 8),
					frame * CFrame.new((index - (bars + 1) / 2) * 5, lift, zEnd * (clear / 2 + 7)),
					rgb(228, 228, 222),
					Material.SmoothPlastic,
					model
				)
			end
		end
		local kerb = street.halfWidth
		for step = 0, math.floor(clear / 50) do
			local z = -clear / 2 + 8 + step * 50
			local sideSign = if step % 2 == 0 then 1 else -1
			lamp(
				streetChunk,
				model,
				frame
					* CFrame.new(sideSign * (kerb + 1.6), 0.4, z)
					* CFrame.Angles(0, sideSign * math.pi / 2, 0)
			)
		end
		for _, sideSign in { -1, 1 } do
			for step = 1, math.floor(clear / 17) do
				if random:NextNumber() < 0.4 then
					local z = -clear / 2 + step * 17 - 6
					parkCar(
						streetChunk,
						model,
						frame
							* CFrame.new(sideSign * (kerb - 5), 0.1, z)
							* CFrame.Angles(0, if sideSign > 0 then 0 else math.pi, 0),
						random
					)
				end
			end
		end
	end)
	chunk.street = street
end

function CityDecorController:_addChunk(
	center: Vector3,
	reach: number,
	range: number,
	build: (chunk: Chunk, model: Model) -> ()
): Chunk
	local chunk: Chunk = {
		center = center,
		reach = reach,
		range = range,
		build = build,
		model = nil,
		props = {},
		queued = false,
		distance = math.huge,
		street = nil,
	}
	table.insert(self._chunks, chunk)
	return chunk
end

function CityDecorController:_harbour()
	local city = WorldPlan.CityById("AzureHarbour")
	if not city then
		return
	end
	local seaward = Vector3.new(0.974, 0, -0.22).Unit
	local across = Vector3.new(-seaward.Z, 0, seaward.X)
	local function shoreline(offset: number): Vector3?
		local start = city.center + across * offset
		for step = 0, 160 do
			local point = start + seaward * step * 8
			if WorldPlan.CoastDistance(point.X, point.Z) < 12 then
				return point
			end
		end
		return nil
	end
	for index, offset in { -330, -190, 200, 340 } do
		local shore = shoreline(offset)
		if shore then
			self:_addChunk(shore, 160, 1500, function(_chunk, model)
				local quay = CFrame.lookAt(
					Vector3.new(shore.X, 0, shore.Z),
					Vector3.new(shore.X, 0, shore.Z) + across
				)
				makePart(
					Vector3.new(74, 15, 128),
					quay * CFrame.new(16, 0.4, 0),
					rgb(150, 148, 142),
					Material.Concrete,
					model
				)
				local crane = PropKit.Clone("HarbourCrane", 1.1)
				if crane then
					crane.CFrame = quay
						* CFrame.new(20, 7.9 + crane.Size.Y / 2, 0)
						* CFrame.Angles(0, -math.pi / 2, 0)
					crane.Parent = model
				end
				local ship = PropKit.Clone("CargoShip", 1.9)
				if ship and index % 2 == 0 then
					ship.CFrame = quay * CFrame.new(108, ship.Size.Y / 2 - 16, 0)
					ship.Parent = model
				end
				local random = Random.new(index * 71)
				local colours = {
					rgb(196, 92, 62),
					rgb(66, 124, 148),
					rgb(222, 168, 66),
					rgb(98, 132, 92),
					rgb(214, 210, 200),
				}
				for _ = 1, 9 do
					local level = random:NextInteger(0, 2)
					makePart(
						Vector3.new(8, 8, 20),
						quay
							* CFrame.new(
								random:NextNumber(-14, 8),
								12 + level * 8,
								random:NextInteger(-2, 2) * 22
							),
						colours[random:NextInteger(1, #colours)],
						Material.CorrodedMetal,
						model
					)
				end
			end)
		end
	end

	-- Sailing boats moored across the bay between the working quays.
	local moorings = Random.new(4417)
	for index = 1, 14 do
		local shore = shoreline(moorings:NextNumber(-420, 420))
		if shore then
			local out = seaward * moorings:NextNumber(150, 420)
			local spot = Vector3.new(shore.X, 0, shore.Z) + out
			local heading = moorings:NextNumber(0, 6.28)
			self:_addChunk(spot, 20, 1300, function(_chunk, model)
				local boat = PropKit.Clone("Sailboat", 1.3 + (index % 3) * 0.2)
				if boat then
					boat.CFrame = CFrame.new(spot + Vector3.new(0, boat.Size.Y / 2 - 1.6, 0))
						* CFrame.Angles(0, heading, 0)
					boat.Parent = model
				end
			end)
		end
	end
end

local COUNTRY_MATERIALS: { [Enum.Material]: boolean } = {
	[Enum.Material.Grass] = true,
	[Enum.Material.LeafyGrass] = true,
	[Enum.Material.Ground] = true,
	[Enum.Material.Snow] = true,
}

function CityDecorController:_forestChunk(cx: number, cz: number): Chunk
	local center = Vector3.new((cx + 0.5) * FOREST_CELL, 40, (cz + 0.5) * FOREST_CELL)
	local chunk: Chunk = {
		center = center,
		reach = FOREST_CELL * 0.7,
		range = FOREST_RANGE,
		model = nil,
		props = {},
		queued = false,
		distance = math.huge,
		street = nil,
		build = function(forest, model)
			local random = Random.new((cx + 200) * 977 + (cz + 200) * 131)
			local density = math.noise(center.X * 0.0026, center.Z * 0.0026, 77.3) + 0.35
			local count = math.clamp(math.floor(density * 22), 1, 14)
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Include
			params.FilterDescendantsInstances = { workspace.Terrain }
			local missing = 0
			for _ = 1, count do
				local x = cx * FOREST_CELL + random:NextNumber(0, FOREST_CELL)
				local z = cz * FOREST_CELL + random:NextNumber(0, FOREST_CELL)
				local scale = random:NextNumber(0.9, 1.7)
				local hit =
					workspace:Raycast(Vector3.new(x, 420, z), Vector3.new(0, -520, 0), params)
				if not hit then
					missing += 1
					continue
				end
				if
					COUNTRY_MATERIALS[hit.Material]
					and hit.Position.Y > 4
					and hit.Normal.Y > 0.72
				then
					local high = hit.Position.Y > 52 or z > 700
					local species = if hit.Position.Y < 10
						then "Palm"
						elseif high or math.noise(x * 0.004, z * 0.004, 31) > 0.05 then "Pine"
						elseif math.noise(x * 0.006, z * 0.006, 53) > 0.24 then "Maple"
						else "Broadleaf"
					plantTree(
						forest,
						model,
						species,
						hit.Position,
						random,
						scale * (if species == "Pine" then 1.35 else 1)
					)
				end
			end
			-- Terrain may still be streaming in; try again shortly.
			if missing == count then
				forest.model = nil
				model:Destroy()
			end
		end,
	}
	return chunk
end

function CityDecorController:_updateForest(cameraPosition: Vector3)
	local range = FOREST_RANGE * self._visuals:GetQuality()
	local span = math.ceil(range / FOREST_CELL)
	local cx, cz =
		math.floor(cameraPosition.X / FOREST_CELL), math.floor(cameraPosition.Z / FOREST_CELL)
	for dx = -span, span do
		for dz = -span, span do
			local x, z = cx + dx, cz + dz
			local key = `{x},{z}`
			local chunk = self._forest[key]
			local center = Vector3.new((x + 0.5) * FOREST_CELL, 0, (z + 0.5) * FOREST_CELL)
			local distance = ((center - cameraPosition) * Vector3.new(1, 0, 1)).Magnitude
			if distance < range and (not chunk or (not chunk.model and not chunk.queued)) then
				if math.abs(center.X) < 2200 and math.abs(center.Z) < 2200 then
					if not chunk then
						chunk = self:_forestChunk(x, z)
						self._forest[key] = chunk
					end
					chunk.distance = distance
					chunk.queued = true
					table.insert(self._queue, chunk)
				end
			end
		end
	end
	for key, chunk in self._forest do
		local distance = ((chunk.center - cameraPosition) * Vector3.new(1, 0, 1)).Magnitude
		if distance > range + 170 then
			if chunk.model then
				chunk.model:Destroy()
				chunk.model = nil
			end
			table.clear(chunk.props)
			self._active[chunk] = nil
			self._forest[key] = nil
		end
	end
end

function CityDecorController:_scan(cameraPosition: Vector3)
	local quality = self._visuals:GetQuality()
	local total = #self._chunks
	for _ = 1, math.min(130, total) do
		local chunk = self._chunks[self._scanIndex]
		self._scanIndex = self._scanIndex % total + 1
		local distance = math.max(0, (chunk.center - cameraPosition).Magnitude - chunk.reach)
		chunk.distance = distance
		local range = chunk.range * quality
		if not chunk.model and not chunk.queued and distance < range then
			chunk.queued = true
			table.insert(self._queue, chunk)
		elseif chunk.model and distance > range + 90 then
			chunk.model:Destroy()
			chunk.model = nil
			table.clear(chunk.props)
			self._active[chunk] = nil
		end
		if self._scanIndex == 1 then
			table.sort(self._queue, function(a, b)
				return a.distance > b.distance
			end)
		end
	end
end

function CityDecorController:_drain()
	local startedAt = os.clock()
	local budget = if #self._queue > 80 then 0.005 else BUILD_BUDGET
	while #self._queue > 0 and os.clock() - startedAt < budget do
		local chunk = table.remove(self._queue) :: Chunk
		chunk.queued = false
		if chunk.model then
			continue
		end
		local model = Instance.new("Model")
		model.Name = "Decor"
		chunk.model = model
		chunk.build(chunk, model)
		if chunk.model then
			model.Parent = self._folder
			self._active[chunk] = true
		end
	end
end

-- A tree standing between the camera and what it is following turns to glass.
function CityDecorController:_fadeStep(camera: Camera)
	local eye, focus = camera.CFrame.Position, camera.Focus.Position
	local toFocus = focus - eye
	local length = toFocus.Magnitude
	local blocking = {} :: { [BasePart]: boolean }
	if length > 4 and length < 140 then
		local along = toFocus / length
		for chunk in self._active do
			if
				#chunk.props == 0
				or ((chunk.center - eye) * Vector3.new(1, 0, 1)).Magnitude
					> chunk.reach + length
			then
				continue
			end
			for _, prop in chunk.props do
				if prop.kind ~= "Tree" or prop.crushed then
					continue
				end
				local tree = prop.parts[1]
				local canopy = tree.Position + Vector3.new(0, tree.Size.Y * 0.14, 0)
				local reach = math.clamp((canopy - eye):Dot(along), 0, length)
				local gap = (canopy - (eye + along * reach)).Magnitude
				if gap < math.max(tree.Size.X, tree.Size.Z) * 0.62 then
					blocking[tree] = true
				end
			end
		end
	end
	for tree in self._faded do
		if not blocking[tree] then
			tree.LocalTransparencyModifier = 0
		end
	end
	for tree in blocking do
		tree.LocalTransparencyModifier = 0.82
	end
	self._faded = blocking
end

local function crushProp(prop: Prop, giant: Vector3)
	prop.crushed = true
	local away = (prop.position - giant) * Vector3.new(1, 0, 1)
	local direction = if away.Magnitude > 0.5 then away.Unit else Vector3.xAxis
	if prop.kind == "Car" then
		local car = prop.parts[1]
		Sfx.Play("Crunch", prop.position)
		car.Size *= Vector3.new(1.12, 0.26, 1.08)
		car.CFrame = CFrame.new(prop.position + Vector3.new(0, car.Size.Y / 2 + 0.2, 0))
			* car.CFrame.Rotation
			* CFrame.Angles(0, 0.4, 0.05)
		DustPool.Burst(CFrame.new(prop.position + Vector3.new(0, 2, 0)), {
			count = 5,
			size = 6,
			speed = 10,
			lifetime = 1.6,
			color = Color3.fromRGB(70, 66, 66),
		})
	else
		-- Trees and lamps topple away from the foot that caught them.
		local pivot = CFrame.lookAt(prop.position, prop.position + direction)
		local fall = pivot * CFrame.Angles(math.rad(-84), 0, 0) * pivot:Inverse()
		for _, part in prop.parts do
			part.CFrame = fall * part.CFrame
		end
	end
end

function CityDecorController:_crushStep()
	local character = KaijuLocator.Character()
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character and root and root:IsA("BasePart") and humanoid then
		local position = root.Position
		for chunk in self._active do
			if
				#chunk.props > 0
				and ((chunk.center - position) * Vector3.new(1, 0, 1)).Magnitude
					< chunk.reach + 60
			then
				for _, prop in chunk.props do
					if not prop.crushed then
						local offset = (prop.position - position) * Vector3.new(1, 0, 1)
						if offset.Magnitude < CRUSH_RADIUS then
							crushProp(prop, position)
						end
					end
				end
			end
		end
		for _, car in self._cars do
			if
				not car.wrecked
				and ((car.part.Position - position) * Vector3.new(1, 0, 1)).Magnitude
					< CRUSH_RADIUS
			then
				car.wrecked = true
				Sfx.Play("Crunch", car.part.Position)
				car.part.Size *= Vector3.new(1.12, 0.26, 1.08)
				car.part.CFrame *= CFrame.new(0, -car.height * 0.35, 0) * CFrame.Angles(0, 0.7, 0)
			end
		end

		-- Footfalls: one heavy beat per stride.
		local track = self._footsteps[character]
		if not track then
			track = { position = position, travelled = 0 }
			self._footsteps[character] = track
		end
		local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
		track.travelled += ((position - track.position) * Vector3.new(1, 0, 1)).Magnitude
		track.position = position
		if grounded and track.travelled > 27 then
			track.travelled = 0
			local ground = position - Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight, 0)
			CameraShake.AddAt(ground, 0.24, 420)
			Sfx.Play(
				if humanoid.FloorMaterial == Enum.Material.Water or ground.Y < -3
					then "Splash"
					else "Footstep",
				ground
			)
			DustPool.Burst(CFrame.new(ground + Vector3.new(0, 1, 0)), {
				count = 7,
				size = 11,
				speed = 17,
				lifetime = 1.5,
				color = Color3.fromRGB(168, 158, 142),
				area = Vector3.new(12, 1, 12),
				opacity = 0.5,
			})
		end
	end
	for tracked in self._footsteps do
		if not tracked.Parent then
			self._footsteps[tracked] = nil
		end
	end
end

local function streetKey(cityId: string, vertex: number): string
	return `{cityId}:{vertex}`
end

function CityDecorController:_spawnCar()
	local options = {} :: { WorldPlan.StreetPlan }
	for chunk in self._active do
		local street = chunk.street
		if street and chunk.distance > 70 and chunk.distance < 380 then
			table.insert(options, street)
		end
	end
	if #options == 0 then
		return
	end
	local random = Random.new()
	local street = options[random:NextInteger(1, #options)]
	local kind = if random:NextNumber() < 0.14
		then "Bus"
		else PARKED[random:NextInteger(1, #PARKED)]
	local part = PropKit.Clone(kind, 1.12)
	if not part then
		return
	end
	part.Parent = self._folder
	table.insert(self._cars, {
		part = part,
		street = street,
		forward = random:NextNumber() < 0.5,
		travelled = random:NextNumber(0, 60),
		speed = random:NextNumber(20, 32),
		lane = 5.5,
		height = part.Size.Y,
		wrecked = false,
		haltedUntil = 0,
		turnedAt = 0,
	})
end

-- How far a parked or moving car must slide to get out of a vehicle's way.
local function getShove(car: BasePart, vehicle: Vector3): Vector3?
	local offset = car.Position - vehicle
	if math.abs(offset.Y) > VEHICLE_REACH_UP then
		return nil
	end
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local gap = VEHICLE_RADIUS + math.min(car.Size.Z, 14) * 0.36
	if flat.Magnitude >= gap then
		return nil
	end
	local direction = if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis
	return direction * (gap - flat.Magnitude)
end

-- Commander vehicles are heavy: cars are nudged aside and street trees go over.
function CityDecorController:_vehicleStep(cameraPosition: Vector3)
	local now = os.clock()
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if not vehicle:IsA("Model") then
			continue
		end
		local position = vehicle:GetPivot().Position
		local previous = self._vehiclePositions[vehicle]
		self._vehiclePositions[vehicle] = position
		if
			not previous
			or (position - previous).Magnitude < 0.02
			or (position - cameraPosition).Magnitude > 420
		then
			continue
		end
		for _, car in self._cars do
			local shove = if car.wrecked then nil else getShove(car.part, position)
			if shove then
				if car.haltedUntil < now then
					Sfx.Play("Bump", car.part.Position)
				end
				car.part.CFrame += shove
				car.haltedUntil = now + 1.6
			end
		end
		for chunk in self._active do
			if
				#chunk.props == 0
				or ((chunk.center - position) * Vector3.new(1, 0, 1)).Magnitude
					> chunk.reach + 20
			then
				continue
			end
			for _, prop in chunk.props do
				if prop.crushed then
					continue
				end
				if prop.kind == "Car" then
					local shove = getShove(prop.parts[1], position)
					if shove then
						if not prop.shovedAt or now - prop.shovedAt > 1 then
							Sfx.Play("Bump", prop.position)
						end
						prop.shovedAt = now
						prop.position += shove
						prop.parts[1].CFrame += shove
					end
				elseif math.abs(prop.position.Y - position.Y) < VEHICLE_REACH_UP then
					local offset = (prop.position - position) * Vector3.new(1, 0, 1)
					if offset.Magnitude < VEHICLE_RADIUS then
						Sfx.Play("Bump", prop.position)
						crushProp(prop, position)
					end
				end
			end
		end
	end
	for vehicle in self._vehiclePositions do
		if not vehicle.Parent then
			self._vehiclePositions[vehicle] = nil
		end
	end
end

function CityDecorController:_trafficStep(dt: number, cameraPosition: Vector3)
	if #self._cars < math.floor(MAXIMUM_CARS * self._visuals:GetQuality()) then
		self:_spawnCar()
	end
	local now = os.clock()
	local kaiju = KaijuLocator.Character()
	local threat = if kaiju then kaiju:FindFirstChild("HumanoidRootPart") else nil
	local parts = {} :: { BasePart }
	local frames = {} :: { CFrame }
	for index = #self._cars, 1, -1 do
		local car = self._cars[index]
		if (car.part.Position - cameraPosition).Magnitude > 620 and car.travelled > 5 then
			car.part:Destroy()
			table.remove(self._cars, index)
			continue
		end
		if car.wrecked or car.haltedUntil > now then
			continue
		end
		local street = car.street
		local speed = car.speed
		if threat and threat:IsA("BasePart") then
			-- Nobody drives calmly past a kaiju: turn round, then put a foot down.
			local offset = (car.part.Position - threat.Position) * Vector3.new(1, 0, 1)
			if offset.Magnitude < PANIC_RADIUS then
				speed *= PANIC_SPEED
				local heading = (street.to - street.from) * (if car.forward then 1 else -1)
				if heading:Dot(offset) < 0 and now - car.turnedAt > 2.5 then
					car.turnedAt = now
					car.forward = not car.forward
					car.travelled = math.max(0, (street.to - street.from).Magnitude - car.travelled)
				end
			end
		end
		local from = if car.forward then street.from else street.to
		local to = if car.forward then street.to else street.from
		local along = to - from
		local length = along.Magnitude
		car.travelled += speed * dt
		if car.travelled >= length - 14 then
			local vertex = if car.forward then street.toKey else street.fromKey
			local links = self._streetLinks[streetKey(street.cityId, vertex)]
			local choices = {} :: { WorldPlan.StreetPlan }
			for _, link in links or {} do
				if link ~= street then
					table.insert(choices, link)
				end
			end
			if #choices == 0 then
				car.forward = not car.forward
				car.travelled = 14
			else
				local nextStreet = choices[math.random(1, #choices)]
				car.street = nextStreet
				car.forward = nextStreet.fromKey == vertex
				car.travelled = 14
			end
			continue
		end
		local lane = CFrame.lookAt(from, to)
			* CFrame.new(car.lane, 0.3 + car.height / 2, -car.travelled)
		-- Ease between streets rather than snapping round corners.
		local current = car.part.CFrame
		local blend = if (current.Position - lane.Position).Magnitude > 60
			then 1
			else math.min(1, dt * 5)
		table.insert(parts, car.part)
		table.insert(frames, current:Lerp(lane, blend))
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function CityDecorController:ResetProps()
	-- Rebuild anything that was flattened last round.
	for chunk in self._active do
		local damaged = false
		for _, prop in chunk.props do
			if prop.crushed then
				damaged = true
				break
			end
		end
		if damaged and chunk.model then
			chunk.model:Destroy()
			chunk.model = nil
			table.clear(chunk.props)
			self._active[chunk] = nil
		end
	end
	for _, car in self._cars do
		if car.wrecked then
			car.part:Destroy()
		end
	end
	for index = #self._cars, 1, -1 do
		if self._cars[index].wrecked then
			table.remove(self._cars, index)
		end
	end
end

function CityDecorController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "LocalCityDecor"
	folder.Parent = workspace
	self._folder = folder

	local plan = WorldPlan.Get()
	for _, block in plan.blocks do
		self:_blockChunk(block)
	end
	for _, street in plan.streets do
		self:_streetChunk(street)
		for _, vertex in { street.fromKey, street.toKey } do
			local key = streetKey(street.cityId, vertex)
			self._streetLinks[key] = self._streetLinks[key] or {}
			table.insert(self._streetLinks[key], street)
		end
	end
	self:_harbour()

	task.spawn(function()
		for _, name in
			{
				"Broadleaf",
				"Maple",
				"Sailboat",
				"Pine",
				"Palm",
				"Hatchback",
				"Taxi",
				"Pickup",
				"Sedan",
				"RedCar",
				"TealSedan",
				"CreamCar",
				"OrangeVan",
				"Van",
				"RedTruck",
				"Bus",
				"HarbourCrane",
				"CargoShip",
			}
		do
			PropKit.Load(name)
		end
		local forestClock = 0
		table.insert(
			self._connections,
			RunService.Heartbeat:Connect(function(dt)
				local camera = workspace.CurrentCamera
				if not camera then
					return
				end
				local position = camera.CFrame.Position
				self:_scan(position)
				self:_drain()
				self:_trafficStep(dt, position)
				self:_vehicleStep(position)
				self._fadeClock += dt
				if self._fadeClock > 0.1 then
					self._fadeClock = 0
					self:_fadeStep(camera)
				end
				self._crushClock += dt
				if self._crushClock > 0.08 then
					self._crushClock = 0
					self:_crushStep()
				end
				forestClock += dt
				if forestClock > 0.6 then
					forestClock = 0
					self:_updateForest(position)
				end
			end)
		)
	end)
end

function CityDecorController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
	table.clear(self._chunks)
	table.clear(self._active)
	table.clear(self._cars)
end

return CityDecorController
