--!strict

-- Everything between the buildings: pavements, road markings, lamps, trees,
-- parked cars, live traffic, forests and harbour shipping. All of it is local
-- and cosmetic, and all of it reacts when a kaiju walks through.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local BlowRules = require(ReplicatedStorage.Shared.BlowRules)
local Config = require(ReplicatedStorage.Shared.Config)
local CoverContract = require(ReplicatedStorage.Shared.CoverContract)
local CrumpleVisual = require(script.Parent.Parent.Effects.CrumpleVisual)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local InView = require(script.Parent.Parent.InView)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuSprint = require(ReplicatedStorage.Shared.KaijuSprint)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LeapRules = require(ReplicatedStorage.Shared.LeapRules)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local RoarVisual = require(script.Parent.Parent.Effects.RoarVisual)
local ShoveRules = require(ReplicatedStorage.Shared.ShoveRules)
local LiftField = require(script.Parent.Parent.Effects.LiftField)
local LooseCars = require(script.Parent.Parent.Effects.LooseCars)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local MoonGroundsScene = require(script.Parent.Parent.World.MoonGroundsScene)
local OutpostScene = require(script.Parent.Parent.World.OutpostScene)
local PropKit = require(ReplicatedStorage.Shared.World.PropKit)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local AirfieldScene = require(script.Parent.Parent.World.AirfieldScene)
local HarbourScene = require(script.Parent.Parent.World.HarbourScene)
local DeepScene = require(script.Parent.Parent.World.DeepScene)
local DeepWater = require(script.Parent.Parent.World.DeepWater)
local KelpSway = require(script.Parent.Parent.World.KelpSway)
local QualityRules = require(ReplicatedStorage.Shared.QualityRules)
local Realm = require(script.Parent.Parent.World.Realm)
local RoadKit = require(script.Parent.Parent.World.RoadKit)
local WildScene = require(script.Parent.Parent.World.WildScene)
local Woodland = require(script.Parent.Parent.World.Woodland)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type Prop = {
	parts: { BasePart },
	position: Vector3,
	kind: string,
	crushed: boolean,
	-- How near a kaiju's foot has to come, where that is not the usual distance.
	reach: number?,
	shovedAt: number?,
	-- Carried off by the sea, and so not where it was built.
	washed: boolean?,
	-- What the server calls it, if it is the server that says when it falls (CoverContract).
	cover: string?,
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
	-- Dropped while it waited to be built.
	discarded: boolean?,
	-- What of its cars and trees had a shadow before they were too far off for one.
	shadeless: { BasePart }?,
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
	length: number,
	-- How fast it is really going, which depends on what is in front of it.
	pace: number,
	crossing: Crossing?,
	-- Time gone by since it last moved, and whose turn it is among the ones far away.
	wait: number,
	turn: number,
	-- Down the street, or out of the picture.
	isFar: boolean,
	-- Too far off for a shadow of its own.
	isShadeless: boolean,
	-- Where it was at the last look, and the lane it is in: made up again when it takes
	-- another.
	at: Vector3,
	key: string,
	keyStreet: WorldPlan.StreetPlan,
	keyForward: boolean,
	keyLane: number,
}

-- Driving through a junction, from one street's lane to the next one's.
type Crossing = {
	from: Vector3,
	bend: Vector3,
	to: Vector3,
	length: number,
	junction: string,
	-- From 0 to 1.
	done: number,
}

-- `fall` is the fastest it has come down since it was last on the ground.
type Track = { position: Vector3, travelled: number, fall: number }

local CityDecorController = {}
CityDecorController.__index = CityDecorController

local STREET_RANGE = 460
local PAVEMENT_RANGE = 760
local MARKING_RANGE = 900
local HIGHWAY_CHUNK = 14
local FOREST_RANGE = 640
-- Trees come as big as they are in a forest (PropKit). Those of a street are clipped.
local STREET_TREE = 0.56
local FOREST_CELL = 104
local BUILD_BUDGET = 0.0018
-- Seconds a frame for what is taken away, and how many things between two looks at the clock.
local CLEAR_BUDGET, CLEARED_AT_ONCE = 0.001, 8
-- Cars and trees do without a shadow of their own when far off, and this much sooner than
-- they get it back.
local SHADOW_MARGIN = 30
local SHADED = { Tree = true, Car = true, Reef = true }
local MAXIMUM_CARS = 26
-- Looking for room for another car: how often, how many places at a time, and how long to
-- leave it when there is no street to drive in.
local CAR_LOOK_SECONDS, CAR_TRIES, NO_STREET_SECONDS = 0.1, 6, 0.4
-- For a kaiju of the size that Config measures by.
local CRUSH_RADIUS = CoverContract.Tread
-- How fast a kaiju's body moves up or down when it is over the street, not on it.
local OVERHEAD_SPEED = 20
local PANIC_RADIUS = 170
-- Cars further off than this take turns to move.
local FAR_CAR = 260
local FAR_CAR_TURNS = 3
-- Nearer than this the shadow of a car behind the camera may still be in the picture.
local UNSEEN_CAR = 60
-- Further than this from it, a vehicle never touches a car.
local CAR_REACH = 40
-- No tree is so wide that it hides anything this far to the side of it.
local WIDEST_TREE = 90
local PANIC_SPEED = 2.1
-- Studs a second at which a vehicle sends a car flying instead of pushing it aside.
local RAM_SPEED = 30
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

local CONTAINER_COLOURS = {
	rgb(196, 92, 62),
	rgb(66, 124, 148),
	rgb(222, 168, 66),
	rgb(98, 132, 92),
	rgb(214, 210, 200),
}

-- Containers one on another, each set down a little crooked.
-- The hub of a city, if that is what this yard is.
local function hubAt(center: Vector3): CFrame?
	for _, city in WorldPlan.Get().cities do
		if ((city.hub.Position - center) * Vector3.new(1, 0, 1)).Magnitude < 4 then
			return city.hub
		end
	end
	return nil
end

-- A painted bay under each of the two that do not stand on the landing pad (WorldPlan.Row).
local function paintBays(hub: CFrame, height: number, parent: Instance)
	local bay = WorldPlan.Row.Bay
	for _, place in { WorldPlan.Row.Buggy, WorldPlan.Row.Tank } do
		local at = hub * place
		local frame = at.Rotation + Vector3.new(at.X, height, at.Z)
		makePart(
			Vector3.new(bay.X, 0.24, bay.Y),
			frame * CFrame.new(0, -0.1, 0),
			rgb(64, 70, 78),
			Material.Asphalt,
			parent
		)
		for side = -1, 1, 2 do
			makePart(
				Vector3.new(1, 0.3, bay.Y),
				frame * CFrame.new(side * bay.X / 2, 0, 0),
				rgb(246, 214, 84),
				Material.SmoothPlastic,
				parent
			)
		end
		makePart(
			Vector3.new(bay.X + 1, 0.3, 1),
			frame * CFrame.new(0, 0, -bay.Y / 2),
			rgb(246, 214, 84),
			Material.SmoothPlastic,
			parent
		)
	end
end

local function stackContainers(base: CFrame, levels: number, random: Random, parent: Instance)
	local kinds = PropKit.CargoOn(WorldPlan.RegionAt(base.X).id)
	for level = 0, levels - 1 do
		local frame = base
			* CFrame.new(random:NextNumber(-0.3, 0.3), level * 8.06, random:NextNumber(-0.5, 0.5))
			* CFrame.Angles(
				0,
				random:NextNumber(-0.03, 0.03) + random:NextInteger(0, 1) * math.pi,
				0
			)
		local colour = CONTAINER_COLOURS[random:NextInteger(1, #CONTAINER_COLOURS)]
		local container =
			PropKit.Clone(if #kinds == 1 then kinds[1] else kinds[random:NextInteger(1, #kinds)])
		if container then
			container.CFrame = frame * CFrame.new(0, container.Size.Y / 2, 0)
			container.Color = colour
			container.Material = Material.SmoothPlastic
			container.CastShadow = level < 2
			container.Parent = parent
		else
			makePart(
				Vector3.new(8, 8, 20),
				frame * CFrame.new(0, 4, 0),
				colour,
				Material.Metal,
				parent
			)
		end
	end
end

function CityDecorController.new(cityVisualController: any)
	local self = setmetatable({}, CityDecorController)
	self._visuals = cityVisualController
	self._folder = nil :: Folder?
	self._roads = nil :: Folder?
	-- The chunks of the map the camera is over, and of every map by its id.
	self._chunks = {} :: { Chunk }
	self._chunksOf = {} :: { [string]: { Chunk } }
	self._paving = nil :: thread?
	self._hasMoonGrounds = false
	self._active = {} :: { [Chunk]: boolean }
	self._queue = {} :: { Chunk }
	self._scanIndex = 1
	self._forest = {} :: { [string]: Chunk }
	self._retired = {} :: { Model }
	self._farWoods = (nil :: any) :: typeof(Woodland.NewFar(Instance.new("Folder")))
	self._cars = {} :: { Car }
	self._nextCarAt = 0
	self._trafficTurn = 0
	self._streetLinks = {} :: { [string]: { WorldPlan.StreetPlan } }
	self._gunJunctions = {} :: { [string]: boolean }
	-- Whoever is in the middle of each junction; the rest wait their turn.
	self._junctionHolders = {} :: { [string]: Car }
	self._connections = {} :: { RBXScriptConnection }
	-- Whether what this map is drawn with has been fetched.
	self._stocked = false
	self._forestClock = 0
	self._crushClock = 0
	self._vehicleClock = 0
	self._faded = {} :: { [BasePart]: boolean }
	self._fadeClock = 0
	self._vehicleStepAt = 0
	self._vehiclePositions = {} :: { [Model]: Vector3 }
	self._footsteps = {} :: { [Model]: Track }
	return self
end

local function addProp(chunk: Chunk, kind: string, position: Vector3, parts: { BasePart })
	table.insert(chunk.props, { parts = parts, position = position, kind = kind, crushed = false })
end

local function shade(chunk: Chunk, distance: number, reach: number)
	local shadeless = chunk.shadeless
	if shadeless then
		if distance < reach - SHADOW_MARGIN then
			chunk.shadeless = nil
			for _, part in shadeless do
				part.CastShadow = true
			end
		end
	elseif distance > reach then
		local without = {}
		for _, prop in chunk.props do
			if SHADED[prop.kind] then
				for _, part in prop.parts do
					if part.CastShadow then
						part.CastShadow = false
						table.insert(without, part)
					end
				end
			end
		end
		chunk.shadeless = without
	end
end

-- The same, for something wide enough to be trodden on from further away.
local function addPropWithin(
	chunk: Chunk,
	kind: string,
	position: Vector3,
	parts: { BasePart },
	reach: number?
)
	addProp(chunk, kind, position, parts)
	chunk.props[#chunk.props].reach = reach
end

local TREE_BY_STYLE: { [string]: string } = {
	Downtown = "Broadleaf",
	Harbour = "Palm",
	Industrial = "Broadleaf",
	Fortress = "Pine",
	Town = "Broadleaf",
	Reef = "Palm",
	Foundry = "Broadleaf",
	-- Outposts stand on the open sea floor.
	Outpost = "KelpShort",
	-- The gardeners grow oranges. Elsewhere on the moon nothing grows at all.
	MoonGarden = "Broadleaf",
	MoonPort = "",
	MoonMine = "",
	MoonStation = "",
	MoonCamp = "",
}

local function plantTree(
	chunk: Chunk,
	model: Model,
	species: string,
	position: Vector3,
	random: Random,
	scale: number
)
	if species == "" then
		return
	end
	local size = scale * random:NextNumber(0.8, 1.2)
	if species == "KelpShort" then
		local frame = CFrame.new(position) * CFrame.Angles(0, random:NextNumber(0, 6.28), 0)
		addProp(chunk, "Reef", position, { PropPieces.Place(species, frame, model, size) })
		return
	end
	local tree = PropKit.Clone(species, size)
	if not tree then
		return
	end
	tree.CFrame = CFrame.new(position + Vector3.new(0, tree.Size.Y / 2 - 0.4, 0))
		* CFrame.Angles(0, random:NextNumber(0, 6.28), 0)
	tree.Parent = model
	addProp(chunk, "Tree", position, { tree })
end

-- A town on the sea floor with no dome over it. Nobody drives there.
local function isOutpost(street: WorldPlan.StreetPlan): boolean
	return string.sub(street.cityId, 1, 5) == "TownD"
end

-- Two lanes and two rows of parked cars have to fit side by side.
-- Streets narrower than this belong to towns. They have a few parked cars and no
-- traffic, and nothing on them is wide enough to pass a parked car.
local TOWN_HALF_WIDTH = 16
local HIGHWAY_HALF_WIDTH = 20
local TOWN_PARKING = 0.16
local BUMPER_GAP = 5
local CAR_BRAKING = 46
local CAR_PULLING_AWAY = 16
local JUNCTION_SPEED = 17
-- The commoner ones are listed more than once.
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

local BUSES = { "Bus" }

local MOON_PARKED, MOON_BUSES = {} :: { string }, {} :: { string }
for _, kind in CarryRules.CarsOn("moon") do
	table.insert(if CarryRules.IsBus(kind) then MOON_BUSES else MOON_PARKED, kind)
end

local function pickParked(position: Vector3, random: Random): string
	local kinds = if WorldPlan.IsMoon(position.X) then MOON_PARKED else PARKED
	return kinds[random:NextInteger(1, #kinds)]
end

local function pickBus(position: Vector3, random: Random): string
	local kinds = if WorldPlan.IsMoon(position.X) then MOON_BUSES else BUSES
	return kinds[random:NextInteger(1, #kinds)]
end

-- Nobody parks across a factory's door: what it builds drives out there.
local FACTORY_DOOR, DOOR_CLEARANCE = Vector3.new(0, 0, -34), 26
local doors = {} :: { Vector3 }
for _, region in WorldPlan.Regions do
	for _, city in WorldPlan.CitiesOf(region.id) do
		table.insert(doors, city.factory * FACTORY_DOOR)
	end
end

local function isInDoorway(position: Vector3): boolean
	for _, door in doors do
		if (door - position).Magnitude < DOOR_CLEARANCE then
			return true
		end
	end
	return false
end

local function parkCar(chunk: Chunk, model: Model, frame: CFrame, random: Random)
	if isInDoorway(frame.Position) then
		return
	end
	local car = PropKit.Clone(pickParked(frame.Position, random), CarryRules.CarScale)
	if not car then
		return
	end
	car.CFrame = frame * CFrame.new(0, car.Size.Y / 2, 0)
	car.Parent = model
	addProp(chunk, "Car", frame.Position, { car })
end

local MOON_LAMP_GLOW = rgb(170, 244, 236)

local function lamp(chunk: Chunk, model: Model, frame: CFrame)
	if WorldPlan.IsMoon(frame.X) then
		local pole, lit = PropPieces.PlaceLit("MoonLamp", frame, model, MOON_LAMP_GLOW)
		pole.CastShadow = false
		addProp(chunk, "Lamp", frame.Position, { pole, lit })
		return
	end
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
	-- Rounded kerbs stream separately from what stands on them.
	local reach = block.size.Magnitude / 2
	self:_addChunk(block.center, reach, PAVEMENT_RANGE, function(_chunk, model)
		RoadKit.BuildPavement(block, model)
	end)

	self:_addChunk(block.center, reach, STREET_RANGE, function(chunk, model)
		local random = Random.new(block.seed)
		local species = TREE_BY_STYLE[block.style] or "Broadleaf"
		local y = block.center.Y + RoadKit.PavementTop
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
					if species == "KelpShort"
							or species == ""
							or random:NextNumber() < 0.7
						then species
						else "Maple",
					top:Lerp(bottom, v) + Vector3.new(0, 0.6, 0),
					random,
					1.2 * STREET_TREE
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
					if species == "" then rgb(150, 152, 162) else rgb(204, 186, 150),
					if species == "" then Material.Concrete else Material.Sand,
					model
				)
			end
			if species == "" then
				-- Nothing grows and no water runs: they are proud of the ship they came in.
				local turn = CFrame.Angles(0, random:NextNumber(0, 6.28), 0)
				PropPieces.PlaceLit(
					"OldLander",
					CFrame.new(block.center + Vector3.new(0, 0.6, 0)) * turn,
					model,
					rgb(255, 190, 90),
					1.15
				)
				return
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
			for index = 1, 4 do
				local corner = block.corners[index]:Lerp(block.center, 0.24)
				local toward = block.corners[index % 4 + 1]
				local frame = CFrame.lookAt(corner, Vector3.new(toward.X, corner.Y, toward.Z))
				stackContainers(
					frame * CFrame.new(0, 0.6, -8),
					random:NextInteger(1, 2),
					random,
					model
				)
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
			local hub = hubAt(block.center)
			if hub then
				paintBays(hub, block.center.Y + 0.78, model)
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
						STREET_TREE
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
						STREET_TREE * (if block.kind == "Suburb" then 1 else 0.8)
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
				plantTree(
					chunk,
					model,
					species,
					Vector3.new(position.X, y, position.Z),
					random,
					STREET_TREE
				)
			end
		end
	end)
end

function CityDecorController:_streetChunk(street: WorldPlan.StreetPlan)
	local frame, length = RoadKit.StreetFrame(street)
	local center = frame.Position
	self:_addChunk(center, length / 2, MARKING_RANGE, function(_chunk, model)
		RoadKit.BuildStreetDetail(street, model)
	end)
	local chunk = self:_addChunk(center, length / 2, STREET_RANGE, function(streetChunk, model)
		local random = Random.new(math.floor(math.abs(center.X * 13 + center.Z * 7)) + 1)
		local kerb = street.halfWidth
		local lamps = math.max(1, math.floor(length / 52))
		for step = 1, lamps do
			local z = -length / 2 + (step - 0.5) * length / lamps
			local side = if step % 2 == 0 then 1 else -1
			lamp(
				streetChunk,
				model,
				frame
					* CFrame.new(side * (kerb + 1.8), 0.5, z)
					* CFrame.Angles(0, side * math.pi / 2, 0)
			)
		end
		-- Parked cars keep clear of the crossings at either end.
		local clear = length - 46
		-- The narrower avenues need their whole width for the lanes.
		local parking = 0.34
		if isOutpost(street) then
			parking = 0
		elseif kerb < TOWN_HALF_WIDTH then
			parking = TOWN_PARKING
		elseif street.avenue then
			parking = if kerb <= HIGHWAY_HALF_WIDTH then 0 else 0.45
		end
		for _, side in { -1, 1 } do
			for step = 1, math.floor(clear / 17) do
				if random:NextNumber() < parking then
					local z = -clear / 2 + (step - 0.5) * 17
					parkCar(
						streetChunk,
						model,
						frame
							* CFrame.new(side * (kerb - 3.4), 0.26, z)
							* CFrame.Angles(0, if side > 0 then 0 else math.pi, 0),
						random
					)
				end
			end
		end
	end)
	chunk.street = street
end

function CityDecorController:_highway(
	highway: WorldPlan.HighwayPlan,
	stretches: { { from: Vector3, to: Vector3 } }
)
	for first = 1, #stretches, HIGHWAY_CHUNK do
		local last = math.min(first + HIGHWAY_CHUNK - 1, #stretches)
		local from, to = stretches[first].from, stretches[last].to
		self:_addChunk(
			(from + to) / 2,
			(to - from).Magnitude / 2,
			MARKING_RANGE,
			function(_chunk, model)
				RoadKit.BuildHighwayDetail(highway, stretches, first, last, model)
			end
		)
	end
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
	table.insert(self._chunksOf[WorldPlan.RegionAt(center.X).id], chunk)
	return chunk
end

function CityDecorController:_harbour()
	HarbourScene.Build({
		addChunk = function(center, reach, range, build)
			self:_addChunk(center, reach, range, build)
		end,
		addProp = addPropWithin,
		stack = stackContainers,
	})
end

local QUARRY = WorldPlan.Lairs.Quarry
local MOON_GROUND: { [Enum.Material]: boolean } = {
	[Enum.Material.Salt] = true,
	[Enum.Material.Concrete] = true,
	[Enum.Material.Rock] = true,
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
			if Realm.IsDeep() then
				self:_plantDeep(forest, model, cx, cz)
				return
			elseif Realm.IsMoon() then
				self:_strewMoon(forest, model, cx, cz)
				return
			end
			local random = Random.new((cx + 200) * 977 + (cz + 200) * 131)
			local corner = Vector2.new(cx, cz) * FOREST_CELL
			local trees = Woodland.Trees(corner, FOREST_CELL, random)
			for _, tree in trees or {} do
				plantTree(forest, model, tree.species, tree.position, random, tree.scale)
			end
			-- Terrain may still be streaming in; try again shortly.
			if not trees then
				forest.model = nil
				model:Destroy()
			end
		end,
	}
	return chunk
end

local deepTools = {
	addChunk = function() end,
	addProp = addPropWithin,
}

-- Palms on the sand under the glass, and the sea bed everywhere else.
function CityDecorController:_plantDeep(chunk: Chunk, model: Model, cx: number, cz: number)
	local corner = Vector2.new(cx, cz) * FOREST_CELL
	local city = WorldPlan.CityAt(chunk.center)
	if not DeepScene.PlantSeaBed(deepTools, chunk, model, corner, FOREST_CELL) then
		-- Terrain may still be streaming in; try again shortly.
		chunk.model = nil
		model:Destroy()
		return
	end
	if not city then
		return
	end
	local random = Random.new(math.floor(math.abs(corner.X + corner.Y * 13)) + 3)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	for _ = 1, 5 do
		local x = corner.X + random:NextNumber(0, FOREST_CELL)
		local z = corner.Y + random:NextNumber(0, FOREST_CELL)
		local out = (Vector3.new(x, city.center.Y, z) - city.center).Magnitude
		if out < WorldPlan.DomeRadius - 30 then
			local hit = workspace:Raycast(
				Vector3.new(x, city.center.Y + 60, z),
				Vector3.new(0, -120, 0),
				params
			)
			if hit and hit.Material == Material.Sand then
				plantTree(chunk, model, "Palm", hit.Position, random, 1.1 * STREET_TREE)
			end
		end
	end
end

-- Stones thrown out of the craters. Nothing has ever moved them. They lie the way they do
-- in the photographs: a big one broken into a crowd of small ones, and then bare dust.
local MOON_STONE = Color3.fromRGB(122, 119, 114)
local MOON_THINGS = { "MoonBoulder", "MoonSlab" }
local function moonStone(
	frame: CFrame,
	size: number,
	random: Random,
	parent: Instance
): { BasePart }
	local name = MOON_THINGS[random:NextInteger(1, #MOON_THINGS)]
	local stone = PropPieces.Place(name, frame, parent, size)
	stone.TextureID = ""
	stone.Material = Material.Salt
	stone.MaterialVariant = "StoneMoon"
	stone.Color = MOON_STONE
	stone.CastShadow = size > 0.3
	return { stone }
end

function CityDecorController:_strewMoon(chunk: Chunk, model: Model, cx: number, cz: number)
	local random = Random.new(math.floor(math.abs(cx * 911 + cz * 131)) + 9)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local missing = 0
	local isCrowd = random:NextNumber() < 0.24 + math.noise(cx * 0.31, cz * 0.31, 71.3) * 0.7
	local heartX, heartZ = random:NextNumber(0.3, 0.7), random:NextNumber(0.3, 0.7)
	local many = if isCrowd then random:NextInteger(9, 13) else 2
	for index = 1, many do
		local x, z = random:NextNumber(), random:NextNumber()
		-- None is so big that it looks odd to drive through.
		local size = 0.1 + 0.18 * random:NextNumber() ^ 2
		if isCrowd then
			local angle, out = random:NextNumber(0, 6.28), 0.42 * random:NextNumber() ^ 1.4
			if index == 1 then
				out, size = 0, random:NextNumber(0.6, 0.9)
			elseif index < 4 then
				size = random:NextNumber(0.28, 0.45)
			end
			x, z = heartX + math.cos(angle) * out, heartZ + math.sin(angle) * out
		end
		x, z = (cx + x) * FOREST_CELL, (cz + z) * FOREST_CELL
		local hit = workspace:Raycast(Vector3.new(x, 620, z), Vector3.new(0, -800, 0), params)
		if not hit then
			missing += 1
		elseif
			MOON_GROUND[hit.Material]
			and hit.Normal.Y > 0.75
			and WorldPlan.IsOpenCountry(hit.Position, 30)
			and not WorldPlan.WildAt(x, z, 0)
			and not WorldPlan.NestAt(x, z, 0)
			and not WorldPlan.AirbaseAt(x, z, 0)
			and not WorldPlan.OutpostAt(x, z, 10)
			and not MoonRules.DomeAt(hit.Position)
		then
			local frame = CFrame.new(hit.Position)
				* CFrame.Angles(
					random:NextNumber(-0.3, 0.3),
					random:NextNumber(0, 6.28),
					random:NextNumber(-0.3, 0.3)
				)
			addProp(chunk, "Reef", hit.Position, moonStone(frame, size, random, model))
		end
	end
	if missing == many then
		-- Terrain may still be streaming in; try again shortly.
		chunk.model = nil
		model:Destroy()
	end
end

-- What the workers left in the old quarry, by its own square axes. They stand
-- between the ways out, and a kaiju flattens the machines like it does cars.
local QUARRY_SITES: { { name: string, a: number, b: number, turn: number, scale: number } } = {
	{ name = "RockCrusher", a = -128, b = -96, turn = 20, scale = 1.5 },
	{ name = "RockPile", a = -92, b = -138, turn = 60, scale = 1.5 },
	{ name = "HaulTruck", a = -76, b = -112, turn = 205, scale = 1.25 },
	{ name = "Excavator", a = 126, b = -112, turn = 130, scale = 1.35 },
	{ name = "RockPile", a = 142, b = -78, turn = 10, scale = 1.7 },
	{ name = "HaulTruck", a = 72, b = -136, turn = 80, scale = 1.25 },
	{ name = "CutStone", a = 132, b = 122, turn = 40, scale = 1.3 },
	{ name = "CutStone", a = 104, b = 142, turn = 95, scale = 1.3 },
	{ name = "Excavator", a = 88, b = 112, turn = 300, scale = 1.35 },
	{ name = "RockPile", a = 146, b = 86, turn = 200, scale = 1.4 },
	{ name = "HaulTruck", a = -118, b = 122, turn = 320, scale = 1.25 },
	{ name = "CutStone", a = -144, b = 88, turn = 100, scale = 1.3 },
	{ name = "RockPile", a = -92, b = 142, turn = 30, scale = 1.6 },
	{ name = "CutStone", a = -232, b = -150, turn = 85, scale = 1.2 },
	{ name = "RockPile", a = 170, b = -226, turn = 0, scale = 1.4 },
}
local MACHINES = { HaulTruck = true, Excavator = true, RockCrusher = true }
local LAMP_GLOW = rgb(255, 214, 130)

function CityDecorController:_quarryChunk()
	self:_addChunk(QUARRY.center, QUARRY.rimRadius, 900, function(chunk, model)
		for _, site in QUARRY_SITES do
			local offset = WorldPlan.QuarryPoint(site.a, site.b)
			local x, z = offset.X, offset.Z
			local position = Vector3.new(x, WorldPlan.BaseHeight(x, z), z)
			local frame = CFrame.new(position) * CFrame.Angles(0, math.rad(site.turn), 0)
			if MACHINES[site.name] then
				local body, lit =
					PropPieces.PlaceLit(site.name, frame, model, LAMP_GLOW, site.scale)
				addProp(chunk, "Machine", position, { body, lit })
				chunk.props[#chunk.props].reach = 30
			else
				PropPieces.Place(site.name, frame, model, site.scale)
			end
		end
	end)
end

-- Nothing grows out at sea, and with no ground to find there a chunk would be
-- built and thrown away again for as long as the player stood on the beach.
local function isOpenSea(center: Vector3): boolean
	return WorldPlan.CoastDistance(center.X, center.Z) < -FOREST_CELL
end

function CityDecorController:_updateForest(cameraPosition: Vector3)
	local region = Realm.Get()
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
				if
					math.abs(center.X - region.originX) < region.halfExtent
					and math.abs(center.Z) < region.halfExtent
					and not isOpenSea(center)
				then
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
	local shadowReach = QualityRules.PropShadowReach(self._visuals:GetQuality())
	for key, chunk in self._forest do
		local distance = ((chunk.center - cameraPosition) * Vector3.new(1, 0, 1)).Magnitude
		if distance > range + 170 then
			if chunk.model then
				self:_retire(chunk.model)
				chunk.model = nil
			end
			table.clear(chunk.props)
			self._active[chunk] = nil
			self._forest[key] = nil
			-- It may still be waiting in the queue, where nobody would find it again.
			chunk.discarded = true
		elseif chunk.model then
			shade(chunk, distance - FOREST_CELL * 0.7, shadowReach)
		end
	end
end

function CityDecorController:_scan(cameraPosition: Vector3)
	local quality = self._visuals:GetQuality()
	local shadowReach = QualityRules.PropShadowReach(quality)
	local total = #self._chunks
	self._scanIndex = math.min(self._scanIndex, math.max(total, 1))
	-- With nothing left to build it can take its time to find the next thing.
	for _ = 1, math.min(if #self._queue > 0 then 130 else 65, total) do
		local chunk = self._chunks[self._scanIndex]
		self._scanIndex = self._scanIndex % total + 1
		local distance = math.max(0, (chunk.center - cameraPosition).Magnitude - chunk.reach)
		chunk.distance = distance
		local range = chunk.range * quality
		if not chunk.model and not chunk.queued and distance < range then
			chunk.queued = true
			table.insert(self._queue, chunk)
		elseif chunk.model and distance > range + 90 then
			self:_retire(chunk.model)
			chunk.model = nil
			table.clear(chunk.props)
			self._active[chunk] = nil
			chunk.shadeless = nil
		elseif chunk.model then
			shade(chunk, distance, shadowReach)
		end
		if self._scanIndex == 1 then
			table.sort(self._queue, function(a, b)
				return a.distance > b.distance
			end)
		end
	end
end

-- Out of reach, and taken away a little at a time. A wood that went in one go held the
-- picture up for two frames.
function CityDecorController:_retire(model: Model)
	table.insert(self._retired, model)
end

function CityDecorController:_clearAway()
	local startedAt = os.clock()
	local retired = self._retired
	while #retired > 0 and os.clock() - startedAt < CLEAR_BUDGET do
		local model = retired[#retired]
		local left = model:GetChildren()
		if #left <= CLEARED_AT_ONCE then
			table.remove(retired)
			model:Destroy()
		else
			for index = #left, #left - CLEARED_AT_ONCE + 1, -1 do
				left[index]:Destroy()
			end
		end
	end
end

function CityDecorController:_drain()
	self:_clearAway()
	local startedAt = os.clock()
	local shadowReach = QualityRules.PropShadowReach(self._visuals:GetQuality())
	local budget = if #self._queue > 80 then 0.005 else BUILD_BUDGET
	while #self._queue > 0 and os.clock() - startedAt < budget do
		local chunk = table.remove(self._queue) :: Chunk
		chunk.queued = false
		if chunk.model or chunk.discarded then
			continue
		end
		local model = Instance.new("Model")
		model.Name = "Decor"
		chunk.model = model
		chunk.build(chunk, model)
		if chunk.model then
			chunk.shadeless = nil
			shade(chunk, chunk.distance, shadowReach)
			model.Parent = self._folder
			self._active[chunk] = true
		end
	end
end

-- The camera is never further from what it follows than this, even behind a kaiju that is
-- fully grown and looked at from as far away as the wheel goes.
local LONGEST_VIEW = 390
-- A tree this near the camera hides things a long way to either side.
local IN_FACE = 45

-- A tree standing between the camera and what it is following turns to glass.
function CityDecorController:_fadeStep(camera: Camera)
	local eye, focus = camera.CFrame.Position, camera.Focus.Position
	local toFocus = focus - eye
	local length = toFocus.Magnitude
	local blocking = {} :: { [BasePart]: boolean }
	if length > 4 and length < LONGEST_VIEW then
		local along = toFocus / length
		-- The same line seen from above.
		local onGround = toFocus * Vector3.new(1, 0, 1)
		local flatLength = onGround.Magnitude
		local flat = if flatLength > 0.01 then onGround / flatLength else Vector3.zero
		for chunk in self._active do
			if
				#chunk.props == 0
				or ((chunk.center - eye) * Vector3.new(1, 0, 1)).Magnitude
					> chunk.reach + length
			then
				continue
			end
			for _, prop in chunk.props do
				if (prop.kind ~= "Tree" and prop.kind ~= "Reef") or prop.crushed then
					continue
				end
				-- Most of them are nowhere near, and need not be asked how big they are.
				local aside = (prop.position - eye) * Vector3.new(1, 0, 1)
				local beside = math.clamp(aside:Dot(flat), 0, flatLength)
				if (aside - flat * beside).Magnitude > WIDEST_TREE then
					continue
				end
				local tree = prop.parts[1]
				if tree.Size.Y < 14 then
					continue
				end
				local canopy = tree.Position + Vector3.new(0, tree.Size.Y * 0.14, 0)
				local reach = math.clamp((canopy - eye):Dot(along), 0, length)
				local gap = (canopy - (eye + along * reach)).Magnitude
				local width = math.max(tree.Size.X, tree.Size.Z)
				if gap < width * (if reach < IN_FACE then 0.95 else 0.62) then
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
		if not self._faded[tree] then
			tree.LocalTransparencyModifier = 0.82
		end
	end
	self._faded = blocking
end

-- Things on their way down, gathering speed as they go.
type Fall = { parts: { BasePart }, from: { CFrame }, pivot: CFrame, seconds: number, at: number }
local falls = {} :: { Fall }
local FALLEN = math.rad(-84)

function CityDecorController:_fallStep(dt: number)
	for index = #falls, 1, -1 do
		local fall = falls[index]
		fall.at = math.min(fall.at + dt / fall.seconds, 1)
		local turn = fall.pivot * CFrame.Angles(FALLEN * fall.at ^ 2.4, 0, 0) * fall.pivot:Inverse()
		for slot, part in fall.parts do
			part.CFrame = turn * fall.from[slot]
		end
		if fall.at >= 1 then
			table.remove(falls, index)
			if fall.seconds > 1 then
				local middle = fall.parts[1].Position
				CameraShake.AddAt(middle, 0.5, 500)
				DustPool.Burst(CFrame.new(middle), {
					count = 16,
					size = 18,
					speed = 26,
					lifetime = 2.2,
					color = Color3.fromRGB(150, 146, 138),
					area = Vector3.new(40, 2, 40),
				})
			end
		end
	end
end

-- Cars the sea has picked up. The rush throws each one up and away, turning over and
-- over, and then it sinks through the water to wherever it comes to rest.
type Wash = {
	part: MeshPart,
	from: CFrame,
	push: Vector3,
	distance: number,
	lift: number,
	spin: number,
	roll: number,
	-- How high its middle is above the road when it has settled.
	rest: number,
	seconds: number,
	at: number,
	hits: boolean,
	settle: (part: MeshPart, place: Vector3) -> (),
}
local washes = {} :: { Wash }
local crushProp: (prop: Prop, giant: Vector3) -> ()
-- An iPad can move this many at once without noticing.
local MOST_WASHED = 70
local washRandom = Random.new()
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true
-- Trees and lamps stand unless the water is at least this strong, and then not every
-- one of them goes.
local TOPPLES_AT = 0.5
local TOPPLE_SHARE = 0.6
-- The same for a kaiju's wave of air, and how much weaker than the sea that is on a car.
local SHOVE_TOPPLES_AT = 0.72
local SHOVED_CAR = 0.62
-- The highest point of a throw comes early: up in a rush, down at leisure.
local PEAK = 0.3

local function washCar(
	part: MeshPart,
	ground: number,
	push: Vector3,
	strength: number,
	settle: (part: MeshPart, place: Vector3) -> ()
)
	local way = CFrame.Angles(0, washRandom:NextNumber(-0.35, 0.35), 0):VectorToWorldSpace(push)
	local wanted = (12 + 190 * strength ^ 1.3) * washRandom:NextNumber(0.6, 1.2)
	local start = part.Position + Vector3.new(0, 3, 0)
	local kaiju = KaijuLocator.Character()
	wallParams.FilterDescendantsInstances = if kaiju then { kaiju } else {}
	local wall = workspace:Raycast(start, way * (wanted + part.Size.Z / 2), wallParams)
	local distance = if wall then math.max(0, wall.Distance - part.Size.Z / 2) else wanted
	-- They roll about their own length, over the way the water is going. Most end up on
	-- their wheels or their roof, some on a side.
	local side = if way:Dot(part.CFrame.RightVector) >= 0 then 1 else -1
	local draw = washRandom:NextNumber()
	local quarters = if draw < 0.4 then 0 elseif draw < 0.75 then 2 else 1
	local turns = math.floor(strength * 3.4 + washRandom:NextNumber(0, 0.8))
	table.insert(washes, {
		part = part,
		from = part.CFrame,
		push = way,
		distance = distance,
		lift = (4 + 70 * strength ^ 1.5) * washRandom:NextNumber(0.6, 1.25),
		spin = washRandom:NextNumber(0.3, 1.2 + 4 * strength) * side,
		roll = (turns * 4 + quarters) * math.pi / 2 * side,
		rest = ground + (if quarters == 1 then part.Size.X else part.Size.Y) / 2,
		seconds = 1.4 + 2.6 * strength,
		at = 0,
		hits = wall ~= nil and distance < wanted - 10,
		settle = settle,
	})
end

function CityDecorController:_washStep(dt: number)
	if #washes == 0 then
		return
	end
	local parts, frames = {}, {}
	local settled = {} :: { Wash }
	for index = #washes, 1, -1 do
		local wash = washes[index]
		if not wash.part.Parent then
			table.remove(washes, index)
			continue
		end
		wash.at = math.min(wash.at + dt / wash.seconds, 1)
		local done = 1 - (1 - wash.at) ^ 2.6
		local along = wash.from.Position + wash.push * wash.distance * done
		local rise = if wash.at < PEAK
			then 1 - (1 - wash.at / PEAK) ^ 2
			else 0.5 + 0.5 * math.cos(math.pi * (wash.at - PEAK) / (1 - PEAK))
		local y = wash.from.Y + (wash.rest - wash.from.Y) * done + rise * wash.lift
		table.insert(parts, wash.part)
		table.insert(
			frames,
			CFrame.new(along.X, y, along.Z)
				* CFrame.Angles(0, wash.spin * done, 0)
				* CFrame.fromAxisAngle(wash.from.LookVector, wash.roll * done)
				* wash.from.Rotation
		)
		if wash.at >= 1 then
			table.remove(washes, index)
			table.insert(settled, wash)
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	for _, wash in settled do
		local bent = if wash.hits then CrumpleVisual.Hit(wash.part, wash.push, 0.8) else nil
		if wash.hits then
			Sfx.Play("Crunch", wash.part.Position, 0.7)
		end
		wash.settle(bent or wash.part, wash.part.Position)
	end
end

-- The rush has got this far from the hole, and whatever it has reached goes with it. The
-- sea throws the cars about and then lifts them off the street; the air that leaves a dome
-- on the moon takes every one of them along. `startedAt` is by the server's clock.
function CityDecorController:Wash(
	dome: FloodRules.Dome,
	breach: Vector3,
	rush: number,
	startedAt: number
)
	local function hit(position: Vector3): number?
		local distance = (position - breach).Magnitude
		if distance > rush or not FloodRules.IsInside(dome, position) then
			return nil
		end
		return FloodRules.Strength(dome, distance)
	end
	for chunk in self._active do
		if
			#chunk.props == 0
			or ((chunk.center - dome.center) * Vector3.new(1, 0, 1)).Magnitude
				> dome.radius + chunk.reach
		then
			continue
		end
		for _, prop in chunk.props do
			local strength = if prop.crushed or prop.washed then nil else hit(prop.position)
			if not strength then
				continue
			end
			local push = FloodRules.Push(dome, breach, prop.position)
			local part = prop.parts[1]
			if prop.kind == "Car" then
				if not part:IsA("MeshPart") then
					continue
				elseif dome.airless then
					local isGone = LooseCars.Throw(part, dome, breach, function(place)
						if place then
							prop.position = place
							prop.crushed = false
						else
							part:Destroy()
						end
					end)
					if isGone then
						prop.washed = true
						prop.crushed = true
					end
					continue
				elseif #washes >= MOST_WASHED then
					continue
				end
				prop.washed = true
				-- Out of a kaiju's reach, and up against the glass before long.
				prop.crushed = true
				washCar(part, prop.position.Y, push, strength, function(landed)
					prop.parts[1] = landed
					LooseCars.Float(landed, dome, startedAt)
				end)
			elseif prop.kind == "Tree" or prop.kind == "Lamp" then
				prop.washed = true
				if strength > TOPPLES_AT and washRandom:NextNumber() < TOPPLE_SHARE then
					crushProp(prop, prop.position - push * 10)
				end
			end
		end
	end
	for _, car in self._cars do
		local position = car.part.Position
		local strength = if car.wrecked or #washes >= MOST_WASHED then nil else hit(position)
		if not strength then
			continue
		elseif dome.airless then
			local part = car.part
			car.wrecked = LooseCars.Throw(part, dome, breach, function(place)
				if not place then
					part:Destroy()
				end
			end)
		else
			car.wrecked = true
			washCar(
				car.part,
				position.Y - car.part.Size.Y / 2,
				FloodRules.Push(dome, breach, position),
				strength,
				function(landed)
					car.part = landed
					LooseCars.Float(landed, dome, startedAt)
				end
			)
		end
	end
end

-- Streets that are only now being drawn, in a city whose dome went some time ago, and the
-- odd car the rush missed: there is nothing left standing on the road there.
function CityDecorController:_domeStep()
	local region = Realm.Get()
	if not WorldPlan.HasDomes(region) then
		return
	end
	for _, city in WorldPlan.CitiesOf(region.id) do
		local since = DeepWater.FloodedFor(city.cityId)
		if not since or since < FloodRules.LeavingSeconds then
			continue
		end
		local dome = WorldPlan.DomeOf(city)
		for chunk in self._active do
			if
				((chunk.center - dome.center) * Vector3.new(1, 0, 1)).Magnitude
				> dome.radius + chunk.reach
			then
				continue
			end
			for _, prop in chunk.props do
				local part = prop.parts[1]
				if
					prop.kind ~= "Car"
					or prop.crushed
					or prop.washed
					or not FloodRules.IsInside(dome, prop.position)
				then
					continue
				end
				prop.washed = true
				prop.crushed = true
				if dome.airless or not part:IsA("MeshPart") then
					part:Destroy()
				else
					LooseCars.Float(part, dome, workspace:GetServerTimeNow() - since)
				end
			end
		end
	end
end

-- A kaiju's wave of air has just gone through here: every car in its way goes with it, and the
-- trees and lamps nearest to it go over.
function CityDecorController:Shove(center: Vector3, power: string)
	local radius = ShoveRules.Radius(power)
	for chunk in self._active do
		if
			#chunk.props == 0
			or ((chunk.center - center) * Vector3.new(1, 0, 1)).Magnitude > radius + chunk.reach
		then
			continue
		end
		for _, prop in chunk.props do
			local strength = if prop.crushed
				then nil
				else ShoveRules.Strength(power, center, prop.position)
			if not strength then
				continue
			end
			local part = prop.parts[1]
			if prop.kind == "Car" then
				if #washes >= MOST_WASHED or not part:IsA("MeshPart") then
					continue
				end
				prop.crushed = true
				washCar(
					part,
					prop.position.Y,
					ShoveRules.Way(center, prop.position),
					strength * SHOVED_CAR,
					function(landed, place)
						prop.parts[1] = landed
						prop.position = Vector3.new(place.X, prop.position.Y, place.Z)
						prop.crushed = false
					end
				)
			elseif
				(prop.kind == "Tree" or prop.kind == "Lamp")
				and strength > SHOVE_TOPPLES_AT
				and washRandom:NextNumber() < TOPPLE_SHARE
			then
				crushProp(prop, center)
			end
		end
	end
	for _, car in self._cars do
		local position = car.part.Position
		local strength = if car.wrecked or #washes >= MOST_WASHED
			then nil
			else ShoveRules.Strength(power, center, position)
		if strength then
			car.wrecked = true
			washCar(
				car.part,
				position.Y - car.part.Size.Y / 2,
				ShoveRules.Way(center, position),
				strength * SHOVED_CAR,
				function(landed)
					car.part = landed
				end
			)
		end
	end
end

-- Cars and loose stones inside a Lift. LiftField says how high each one hangs; when it
-- lets go, the cars are scrap and the stones lie where they fell.
type Afloat = {
	part: BasePart,
	from: CFrame,
	seed: number,
	spin: Vector3,
	land: (() -> ())?,
}
local afloat = {} :: { Afloat }
local MOST_AFLOAT = 60
-- Anything bigger is part of the ground.
local LARGEST_AFLOAT = 26

function CityDecorController:Levitate(center: Vector3)
	local reach = Config.Combat.LiftRadius
	local random = washRandom
	local function add(part: BasePart, land: (() -> ())?)
		table.insert(afloat, {
			part = part,
			from = part.CFrame,
			seed = random:NextNumber(0, 40),
			spin = random:NextUnitVector() * random:NextNumber(0.3, 1.1),
			land = land,
		})
	end
	local function isIn(position: Vector3): boolean
		return #afloat < MOST_AFLOAT
			and ((position - center) * Vector3.new(1, 0, 1)).Magnitude < reach * 0.96
	end
	for chunk in self._active do
		if ((chunk.center - center) * Vector3.new(1, 0, 1)).Magnitude > reach + chunk.reach then
			continue
		end
		for _, prop in chunk.props do
			local part = prop.parts[1]
			if prop.crushed or prop.washed or not isIn(prop.position) then
				continue
			elseif prop.kind == "Car" then
				prop.crushed = true
				add(part, function()
					prop.crushed = false
					crushProp(prop, center)
				end)
			elseif
				prop.kind == "Reef"
				and #prop.parts == 1
				and math.max(part.Size.X, part.Size.Y, part.Size.Z) < LARGEST_AFLOAT
			then
				prop.crushed = true
				add(part, function()
					prop.crushed = false
				end)
			end
		end
	end
	for _, car in self._cars do
		if not car.wrecked and isIn(car.part.Position) then
			car.wrecked = true
			add(car.part, function()
				local bent = CrumpleVisual.Tread(car.part)
				if bent then
					car.part = bent
				end
			end)
		end
	end
end

function CityDecorController:_floatStep()
	if #afloat == 0 then
		return
	end
	local parts, frames = {}, {}
	local landed = {} :: { Afloat }
	for index = #afloat, 1, -1 do
		local thing = afloat[index]
		if not thing.part.Parent then
			table.remove(afloat, index)
			continue
		end
		local height, elapsed = LiftField.HeightAt(thing.from.Position, thing.seed)
		table.insert(parts, thing.part)
		if not elapsed then
			table.insert(frames, thing.from)
			table.insert(landed, thing)
			table.remove(afloat, index)
			continue
		end
		local turn = thing.spin * math.min(1, height / 6) * elapsed
		table.insert(
			frames,
			(thing.from + Vector3.new(0, height, 0)) * CFrame.Angles(turn.X, turn.Y, turn.Z)
		)
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	for _, thing in landed do
		if thing.land then
			thing.land()
		end
	end
end

-- Cars that a roar has made jump. Each comes down exactly where it stood, and nothing else
-- may move it meanwhile.
type Hop = { part: BasePart, from: CFrame, at: number, strength: number, land: () -> () }
local hops = {} :: { Hop }
-- Studs a second at which a roar runs down the street.
local ROAR_SPEED = 420

function CityDecorController:Hop(center: Vector3)
	local function add(part: BasePart, land: () -> ()): boolean
		local away = ((part.Position - center) * Vector3.new(1, 0, 1)).Magnitude
		if away > RoarRules.Reach or #hops >= RoarRules.MostHops then
			return false
		end
		table.insert(hops, {
			part = part,
			from = part.CFrame,
			at = -away / ROAR_SPEED,
			strength = (1 - 0.65 * away / RoarRules.Reach) * washRandom:NextNumber(0.7, 1.1),
			land = land,
		})
		return true
	end
	for chunk in self._active do
		if
			#chunk.props == 0
			or not RoarRules.IsInReach(center, chunk.center, RoarRules.Reach + chunk.reach)
		then
			continue
		end
		for _, prop in chunk.props do
			if
				prop.kind == "Car"
				and not prop.crushed
				and add(prop.parts[1], function()
					prop.crushed = false
				end)
			then
				prop.crushed = true
			end
		end
	end
	for _, car in self._cars do
		if
			not car.wrecked
			and not car.crossing
			and add(car.part, function()
				car.wrecked = false
			end)
		then
			car.wrecked = true
		end
	end
end

function CityDecorController:_hopStep(dt: number)
	if #hops == 0 then
		return
	end
	local parts, frames = {} :: { BasePart }, {} :: { CFrame }
	for index = #hops, 1, -1 do
		local hop = hops[index]
		hop.at += dt
		local height = RoarRules.HopAt(hop.at, hop.strength)
		if hop.part.Parent then
			table.insert(parts, hop.part)
			table.insert(
				frames,
				if height
					then (hop.from + Vector3.new(0, height, 0)) * CFrame.Angles(
						math.rad(height * 2.5),
						0,
						math.rad(height * 1.5)
					)
					else hop.from
			)
		end
		if not height or not hop.part.Parent then
			table.remove(hops, index)
			hop.land()
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Trodden into the ground: every part of it is pressed flat, whichever way round it was made.
local PRESSED = 0.3
local function pressFlat(prop: Prop)
	for _, part in prop.parts do
		local frame, size = part.CFrame, part.Size
		local x, y, z =
			math.abs(frame.XVector.Y), math.abs(frame.YVector.Y), math.abs(frame.ZVector.Y)
		if y >= x and y >= z then
			size *= Vector3.new(1.04, PRESSED, 1.04)
		elseif x >= z then
			size *= Vector3.new(PRESSED, 1.04, 1.04)
		else
			size *= Vector3.new(1.04, 1.04, PRESSED)
		end
		part.Size = size
		part.CFrame = frame - Vector3.new(0, (frame.Y - prop.position.Y) * (1 - PRESSED), 0)
	end
end

function crushProp(prop: Prop, giant: Vector3)
	prop.crushed = true
	for _, part in prop.parts do
		-- Nobody walks into what has come down, and no lamp shines from the ground.
		part.CanCollide = false
		local light = part:FindFirstChildWhichIsA("Light")
		if light then
			light:Destroy()
		end
	end
	if prop.kind == "Bed" then
		pressFlat(prop)
		Sfx.Play("Crunch", prop.position, 0.6)
		DustPool.Burst(CFrame.new(prop.position + Vector3.new(0, 2, 0)), {
			count = 6,
			size = 10,
			speed = 14,
			lifetime = 1.8,
			color = Color3.fromRGB(150, 140, 126),
			opacity = 0.6,
		})
		return
	end
	if prop.kind == "Machine" then
		local body, lit = prop.parts[1], prop.parts[2]
		lit.Transparency = 1
		body.Size *= Vector3.new(1.1, 0.42, 1.06)
		body.CFrame = CFrame.new(prop.position + Vector3.new(0, body.Size.Y / 2 - 0.5, 0))
			* body.CFrame.Rotation
			* CFrame.Angles(0.06, 0.25, -0.09)
		CombatVisuals.Explosion(prop.position + Vector3.new(0, 6, 0), 16)
		return
	end
	local away = (prop.position - giant) * Vector3.new(1, 0, 1)
	local direction = if away.Magnitude > 0.5 then away.Unit else Vector3.xAxis
	if prop.kind == "Car" then
		local car = prop.parts[1]
		Sfx.Play("Crunch", prop.position)
		local bent = if car:IsA("MeshPart") then CrumpleVisual.Tread(car) else nil
		if bent then
			prop.parts[1] = bent
			bent.CFrame *= CFrame.Angles(0, 0.4, 0)
		else
			car.Size *= Vector3.new(1.12, 0.26, 1.08)
			car.CFrame = CFrame.new(prop.position + Vector3.new(0, car.Size.Y / 2 + 0.2, 0))
				* car.CFrame.Rotation
				* CFrame.Angles(0, 0.4, 0.05)
		end
		DustPool.Burst(CFrame.new(prop.position + Vector3.new(0, 2, 0)), {
			count = 5,
			size = 6,
			speed = 10,
			lifetime = 1.6,
			color = Color3.fromRGB(70, 66, 66),
		})
	elseif prop.kind == "Reef" and prop.parts[1].Size.Y < 34 then
		-- Coral and rock are trodden into the sand.
		for _, part in prop.parts do
			KelpSway.Still(part)
			local above = part.Position.Y - prop.position.Y
			part.Size *= Vector3.new(1.12, 0.38, 1.12)
			part.CFrame += Vector3.new(0, -above * 0.62, 0)
		end
		DustPool.Burst(CFrame.new(prop.position + Vector3.new(0, 2, 0)), {
			count = 5,
			size = 9,
			speed = 12,
			lifetime = 2.4,
			color = Color3.fromRGB(196, 184, 156),
			opacity = 0.5,
		})
	else
		-- Trees, lamps and cranes topple away from the foot that caught them.
		local from = {} :: { CFrame }
		for _, part in prop.parts do
			KelpSway.Still(part)
			table.insert(from, part.CFrame)
		end
		local tall = prop.kind == "Tower"
		if tall then
			Sfx.Play("Crunch", prop.position)
			CombatVisuals.Explosion(prop.position + Vector3.new(0, 14, 0), 20)
		end
		table.insert(falls, {
			parts = prop.parts,
			from = from,
			pivot = CFrame.lookAt(prop.position, prop.position + direction),
			seconds = if tall then 2.4 else 0.65,
			at = 0,
		})
	end
end

-- On ahead of a running kaiju and off to whichever side it is already on.
local function onAndAside(offset: Vector3, way: Vector3): Vector3
	local flat = offset * Vector3.new(1, 0, 1)
	local side = flat - way * flat:Dot(way)
	return (way + (if side.Magnitude > 0.5 then side.Unit else Vector3.zero) * 0.9).Unit
end

local function kickProp(prop: Prop, giant: Vector3, way: Vector3)
	local part = prop.parts[1]
	if not part:IsA("MeshPart") then
		crushProp(prop, giant)
		return
	end
	prop.crushed = true
	Sfx.Play("Crunch", prop.position)
	washCar(
		part,
		prop.position.Y,
		onAndAside(prop.position - giant, way),
		BlowRules.Ram.Car,
		function(landed, place)
			prop.parts[1] = landed
			prop.position = Vector3.new(place.X, prop.position.Y, place.Z)
			prop.crushed = false
		end
	)
end

function CityDecorController:_crushStep()
	local character = KaijuLocator.Character()
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if character and root and root:IsA("BasePart") and humanoid then
		local position = root.Position
		local grounded = humanoid.FloorMaterial ~= Enum.Material.Air
		local rising = root.AssemblyLinearVelocity.Y
		local overhead = not grounded and math.abs(rising) > OVERHEAD_SPEED
		local scale = KaijuForm.Of(character).scale
		local crush = CRUSH_RADIUS * scale
		-- Running, it does not tread on cars: it sends them flying.
		local pace = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
		local runs = character:GetAttribute(KaijuSprint.Attribute) == true
			and pace.Magnitude > KaijuSprint.Moving
		local way = if runs then pace.Unit else nil
		if WorldPlan.HasDomes(Realm.Get()) then
			DeepScene.Trample(position)
		end
		for chunk in self._active do
			if
				#chunk.props > 0
				and not overhead
				and ((chunk.center - position) * Vector3.new(1, 0, 1)).Magnitude
					< chunk.reach + 60
			then
				for _, prop in chunk.props do
					if not prop.crushed and not prop.cover then
						local offset = (prop.position - position) * Vector3.new(1, 0, 1)
						if offset.Magnitude >= (prop.reach or crush) then
							continue
						elseif way and prop.kind == "Car" and #washes < MOST_WASHED then
							kickProp(prop, position, way)
						else
							crushProp(prop, position)
						end
					end
				end
			end
		end
		for _, car in self._cars do
			if
				not car.wrecked
				and not overhead
				and ((car.part.Position - position) * Vector3.new(1, 0, 1)).Magnitude < crush
			then
				car.wrecked = true
				Sfx.Play("Crunch", car.part.Position)
				if way and #washes < MOST_WASHED then
					local at = car.part.Position
					washCar(
						car.part,
						at.Y - car.part.Size.Y / 2,
						onAndAside(at - position, way),
						BlowRules.Ram.Car,
						function(landed)
							car.part = landed
						end
					)
					continue
				end
				local bent = CrumpleVisual.Tread(car.part)
				if bent then
					car.part = bent
					bent.CFrame *= CFrame.Angles(0, 0.7, 0)
				else
					car.part.Size *= Vector3.new(1.12, 0.26, 1.08)
					car.part.CFrame *= CFrame.new(0, -car.height * 0.35, 0) * CFrame.Angles(
						0,
						0.7,
						0
					)
				end
			end
		end

		-- Footfalls: one heavy beat per stride.
		local track = self._footsteps[character]
		if not track then
			track = { position = position, travelled = 0, fall = 0 }
			self._footsteps[character] = track
		end
		local ground = position - Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight, 0)
		if LeapRules.IsLanding(track.fall, grounded) then
			track.travelled = 0
			CombatVisuals.Land(ground, humanoid.FloorMaterial == Enum.Material.Water)
		end
		track.fall = if grounded then 0 else math.max(track.fall, -rising)
		track.travelled += ((position - track.position) * Vector3.new(1, 0, 1)).Magnitude
		track.position = position
		if grounded and track.travelled > 27 * scale then
			track.travelled = 0
			-- Its own feet are felt at every step, anybody else's only from close by.
			local isOwn = character == Players.LocalPlayer.Character
			CameraShake.AddAt(ground, 0.24, 420, if isOwn then "Step" else nil)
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

-- Avenues have two lanes each way; every other street has one.
local function laneFor(street: WorldPlan.StreetPlan, outer: boolean): number
	local lane = RoadKit.LaneWidth(street.halfWidth, street.avenue)
	if not street.avenue then
		return lane * 0.52
	end
	return lane * (if outer then 1.5 else 0.54)
end

-- Everyone driving the same way in the same lane, for keeping their distance.
local function laneKey(street: WorldPlan.StreetPlan, forward: boolean, lane: number): string
	return `{street.cityId}:{street.fromKey}:{street.toKey}:{forward}:{lane > 8}`
end

local function keyOf(car: Car): string
	if car.keyStreet ~= car.street or car.keyForward ~= car.forward or car.keyLane ~= car.lane then
		car.keyStreet, car.keyForward, car.keyLane = car.street, car.forward, car.lane
		car.key = laneKey(car.street, car.forward, car.lane)
	end
	return car.key
end

-- A street stays where it is, and every car on it asks in every frame.
type Line = { there: CFrame, back: CFrame, length: number }
local lines = setmetatable({}, { __mode = "k" }) :: { [WorldPlan.StreetPlan]: Line }
local function lineOf(street: WorldPlan.StreetPlan): Line
	local line = lines[street]
	if not line then
		local middle, length = RoadKit.StreetFrame(street)
		line = { there = middle, back = middle * CFrame.Angles(0, math.pi, 0), length = length }
		lines[street] = line
	end
	return line
end

local function lanePoint(
	street: WorldPlan.StreetPlan,
	forward: boolean,
	lane: number,
	travelled: number
): (Vector3, Vector3)
	local line = lineOf(street)
	local frame = (if forward then line.there else line.back)
		* CFrame.new(lane, 0.26, line.length / 2 - travelled)
	return frame.Position, frame.LookVector
end

-- Whether a stretch of a lane is free for a car of this length.
function CityDecorController:_isLaneFree(key: string, at: number, length: number): boolean
	for _, car in self._cars do
		if
			not car.wrecked
			and keyOf(car) == key
			and math.abs(car.travelled - at) < (car.length + length) / 2 + BUMPER_GAP
		then
			return false
		end
	end
	return true
end

local trafficRandom = Random.new()

-- Puts one more car in the streets, if there is room for it. The room is looked for before
-- there is a car: most places are taken once the streets are nearly full.
function CityDecorController:_spawnCar(now: number)
	local options = {} :: { WorldPlan.StreetPlan }
	for chunk in self._active do
		local street = chunk.street
		if
			street
			and not isOutpost(street)
			and street.halfWidth >= TOWN_HALF_WIDTH
			and chunk.distance > 70
			and chunk.distance < 380
			-- Nobody drives about under water.
			and DeepWater.FloodedFor(street.cityId) == nil
		then
			table.insert(options, street)
		end
	end
	if #options == 0 then
		self._nextCarAt = now + NO_STREET_SECONDS
		return
	end
	for _ = 1, CAR_TRIES do
		if self:_tryCar(options) then
			return
		end
	end
	self._nextCarAt = now + CAR_LOOK_SECONDS
end

function CityDecorController:_tryCar(options: { WorldPlan.StreetPlan }): boolean
	local street = options[trafficRandom:NextInteger(1, #options)]
	local kind = if street.avenue and trafficRandom:NextNumber() < 0.16
		then pickBus(street.from, trafficRandom)
		else pickParked(street.from, trafficRandom)
	local forward = trafficRandom:NextNumber() < 0.5
	local lane = laneFor(street, trafficRandom:NextNumber() < 0.5)
	local travelled = trafficRandom:NextNumber(0, math.max(0, lineOf(street).length - 20))
	local scale = CarryRules.ScaleOf(kind)
	local size = PropKit.SizeOf(kind, scale)
	if not size or not self:_isLaneFree(laneKey(street, forward, lane), travelled, size.Z + 14) then
		return false
	end
	local part = PropKit.Clone(kind, scale)
	if not part then
		return false
	end
	local position, look = lanePoint(street, forward, lane, travelled)
	position += Vector3.new(0, part.Size.Y / 2, 0)
	part.CFrame = CFrame.lookAt(position, position + look)
	part.Parent = self._folder
	table.insert(self._cars, {
		part = part,
		street = street,
		forward = forward,
		travelled = travelled,
		speed = trafficRandom:NextNumber(20, 32),
		lane = lane,
		height = part.Size.Y,
		wrecked = false,
		haltedUntil = 0,
		turnedAt = 0,
		length = part.Size.Z,
		pace = 0,
		crossing = nil,
		wait = 0,
		turn = math.random(0, FAR_CAR_TURNS - 1),
		isFar = false,
		isShadeless = false,
		at = position,
		key = laneKey(street, forward, lane),
		keyStreet = street,
		keyForward = forward,
		keyLane = lane,
	})
	return true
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

-- Rammed at speed, a car goes flying: which way, and how hard on the flood's scale.
local function getRam(car: BasePart, vehicle: Vector3, velocity: Vector3): (Vector3?, number)
	local speed = velocity.Magnitude
	if speed < RAM_SPEED or #washes >= MOST_WASHED then
		return nil, 0
	end
	local offset = (car.Position - vehicle) * Vector3.new(1, 0, 1)
	local way = velocity.Unit
	if offset.Magnitude > 0.1 and offset:Dot(way) < 0 then
		-- It is behind already.
		return nil, 0
	end
	local aside = if offset.Magnitude > 0.1 then offset.Unit else way
	return (way + aside * 0.7).Unit, math.clamp(speed / 78, 0.4, 1.2) * 0.26
end

-- Commander vehicles are heavy: cars are nudged aside, or sent flying by one at full
-- tilt, and street trees go over.
function CityDecorController:_vehicleStep(cameraPosition: Vector3)
	local now = os.clock()
	local since = math.max(now - self._vehicleStepAt, 1 / 240)
	self._vehicleStepAt = now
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
		local velocity = (position - previous) / since * Vector3.new(1, 0, 1)
		for _, car in self._cars do
			local isNear = not car.wrecked and (car.at - position).Magnitude < CAR_REACH
			local shove = if isNear then getShove(car.part, position) else nil
			local way, force = nil, 0
			if shove then
				way, force = getRam(car.part, position, velocity)
			end
			if way then
				car.wrecked = true
				Sfx.Play("Crunch", car.part.Position, 0.8)
				washCar(
					car.part,
					car.part.Position.Y - car.part.Size.Y / 2,
					way,
					force,
					function(landed)
						car.part = landed
					end
				)
			elseif shove then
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
					if (prop.position - position).Magnitude > CAR_REACH then
						continue
					end
					local part = prop.parts[1]
					local shove = getShove(part, position)
					local way, force = nil, 0
					if shove then
						way, force = getRam(part, position, velocity)
					end
					if way and part:IsA("MeshPart") then
						prop.crushed = true
						Sfx.Play("Crunch", prop.position, 0.8)
						washCar(part, prop.position.Y, way, force, function(landed, place)
							prop.parts[1] = landed
							prop.position = Vector3.new(place.X, prop.position.Y, place.Z)
							prop.crushed = false
						end)
					elseif shove then
						if not prop.shovedAt or now - prop.shovedAt > 1 then
							Sfx.Play("Bump", prop.position)
						end
						prop.shovedAt = now
						prop.position += shove
						part.CFrame += shove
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

-- Picks a way out of the junction ahead, if there is room to come out of it.
function CityDecorController:_enterJunction(car: Car, now: number): boolean
	local street = car.street
	local vertex = if car.forward then street.toKey else street.fromKey
	local junction = streetKey(street.cityId, vertex)
	local held = self._junctionHolders[junction]
	if held and held ~= car and held.crossing and not held.wrecked and held.haltedUntil < now then
		return false
	end
	local heading = (street.to - street.from).Unit * (if car.forward then 1 else -1)
	local choices = {} :: { WorldPlan.StreetPlan }
	for _, link in self._streetLinks[junction] or {} do
		if link == street then
			continue
		end
		-- With a gun standing in the middle there is only room to turn right.
		local exit = (link.to - link.from) * (if link.fromKey == vertex then 1 else -1)
		if not self._gunJunctions[junction] or heading:Cross(exit).Y < -1 then
			table.insert(choices, link)
		end
	end
	local nextStreet = if #choices > 0 then choices[math.random(1, #choices)] else street
	local forward = if #choices > 0 then nextStreet.fromKey == vertex else not car.forward
	-- A bus keeps to the avenues.
	if car.length > 20 and not nextStreet.avenue then
		nextStreet, forward = street, not car.forward
	end
	local lane = laneFor(nextStreet, math.random() < 0.6)
	local start = car.length / 2
	if not self:_isLaneFree(laneKey(nextStreet, forward, lane), start, car.length) then
		return false
	end
	local from, out = lanePoint(street, car.forward, car.lane, car.travelled)
	local to = lanePoint(nextStreet, forward, lane, start)
	local bend = from + out * math.max(12, (to - from):Dot(out) * 0.8)
	car.crossing = {
		from = from,
		bend = bend,
		to = to,
		length = math.max(6, ((bend - from).Magnitude + (to - bend).Magnitude) * 0.9),
		junction = junction,
		done = 0,
	}
	self._junctionHolders[junction] = car
	car.street, car.forward, car.lane, car.travelled = nextStreet, forward, lane, start
	return true
end

function CityDecorController:_trafficStep(dt: number, view: InView.View)
	local now = os.clock()
	if
		now >= self._nextCarAt
		and #self._cars < math.floor(MAXIMUM_CARS * self._visuals:GetQuality())
	then
		self:_spawnCar(now)
	end
	self._trafficTurn = (self._trafficTurn + 1) % FAR_CAR_TURNS
	local kaiju = KaijuLocator.Character()
	local root = if kaiju then kaiju:FindFirstChild("HumanoidRootPart") else nil
	local threat = if root and root:IsA("BasePart") then root.Position else nil
	local parts = {} :: { BasePart }
	local frames = {} :: { CFrame }
	local lanes = {} :: { [string]: { Car } }
	local shadowReach = QualityRules.PropShadowReach(self._visuals:GetQuality())
	for index = #self._cars, 1, -1 do
		local car = self._cars[index]
		car.at = car.part.Position
		local offset = car.at - view.eye
		local distance = offset.Magnitude
		car.isFar = distance > FAR_CAR
			or (distance > UNSEEN_CAR and not InView.Sees(view, offset, car.length))
		local isShadeless = distance
			> (if car.isShadeless then shadowReach - SHADOW_MARGIN else shadowReach)
		if isShadeless ~= car.isShadeless then
			car.isShadeless = isShadeless
			car.part.CastShadow = not isShadeless
		end
		if distance > 620 and car.travelled > 5 then
			car.part:Destroy()
			table.remove(self._cars, index)
			continue
		end
		if not car.wrecked then
			local key = keyOf(car)
			local lane = lanes[key]
			if lane then
				table.insert(lane, car)
			else
				lanes[key] = { car }
			end
		end
	end
	for key, lane in lanes do
		-- Whoever is furthest along goes first; everyone else minds the one ahead.
		table.sort(lane, function(a, b)
			return a.travelled > b.travelled
		end)
		local ahead: Car? = nil
		for _, car in lane do
			local leader = ahead
			ahead = car
			if car.haltedUntil > now then
				car.pace = 0
				car.wait = 0
				continue
			end
			-- Far down the street nobody can tell that a car moves on every third frame.
			car.wait += dt
			if car.isFar and car.turn ~= self._trafficTurn then
				continue
			end
			local elapsed = car.wait
			car.wait = 0
			local street = car.street
			local speed = car.speed
			local length = lineOf(street).length
			if threat then
				-- Nobody drives calmly past a kaiju: turn round, then put a foot down.
				local offset = (car.at - threat) * Vector3.new(1, 0, 1)
				if offset.Magnitude < PANIC_RADIUS then
					speed *= PANIC_SPEED
					local heading = (street.to - street.from) * (if car.forward then 1 else -1)
					local across = math.max(0, length - car.travelled)
					if
						not car.crossing
						and heading:Dot(offset) < 0
						and now - car.turnedAt > 2.5
						and self:_isLaneFree(
							laneKey(street, not car.forward, car.lane),
							across,
							car.length
						)
					then
						car.turnedAt = now
						car.forward = not car.forward
						car.travelled = across
						ahead = leader
						leader = nil
					end
				end
			end
			local limit = speed
			if car.crossing then
				limit = math.min(limit, JUNCTION_SPEED * (speed / car.speed))
			elseif leader then
				local gap = leader.travelled
					- car.travelled
					- (leader.length + car.length) / 2
					- BUMPER_GAP
				limit = math.min(limit, leader.pace + math.max(-leader.pace, gap * 1.4))
			end
			local stopLine = length - car.length / 2
			if not car.crossing and car.travelled < stopLine then
				-- Slows for the junction, then drives into it if it is clear.
				limit = math.min(limit, JUNCTION_SPEED + (stopLine - car.travelled) * 0.6)
			end
			limit = math.max(0, limit)
			car.pace = if limit < car.pace
				then math.max(limit, car.pace - CAR_BRAKING * elapsed)
				else math.min(limit, car.pace + CAR_PULLING_AWAY * elapsed)

			local position: Vector3
			local look: Vector3
			local crossing = car.crossing
			if crossing then
				-- `travelled` stays at the start of the new street until it is there.
				local t = math.min(1, crossing.done + car.pace * elapsed / crossing.length)
				crossing.done = t
				position =
					crossing.from:Lerp(crossing.bend, t):Lerp(crossing.bend:Lerp(crossing.to, t), t)
				look = (crossing.bend - crossing.from):Lerp(crossing.to - crossing.bend, t)
				if t >= 1 then
					car.crossing = nil
					if self._junctionHolders[crossing.junction] == car then
						self._junctionHolders[crossing.junction] = nil
					end
				end
			else
				car.travelled += car.pace * elapsed
				if car.travelled >= stopLine then
					car.travelled = stopLine
					if not self:_enterJunction(car, now) then
						car.pace = 0
					end
				end
				if car.crossing then
					continue
				end
				position, look = lanePoint(street, car.forward, car.lane, car.travelled)
			end
			position += Vector3.new(0, car.height / 2, 0)
			local frame = if look.Magnitude > 0.05
				then CFrame.lookAt(position, position + look)
				else CFrame.new(position)
			-- Eases back into its lane after being shoved out of it.
			local current = car.part.CFrame
			local blend = if (current.Position - position).Magnitude > 60
				then 1
				else math.min(1, elapsed * 9)
			table.insert(parts, car.part)
			table.insert(frames, current:Lerp(frame, blend))
		end
		lanes[key] = nil
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- The best car within a kaiju's reach, parked or driving: where it is, what it is, and
-- the part it is drawn with. Nil when there is none.
function CityDecorController:FindCar(feet: Vector3, look: Vector3): BasePart?
	local best: BasePart?, bestScore = nil, math.huge
	local function consider(part: BasePart)
		local score = CarryRules.Score(feet, look, part.Position)
		if score and score < bestScore then
			best, bestScore = part, score
		end
	end
	for _, car in self._cars do
		if not car.wrecked then
			consider(car.part)
		end
	end
	for chunk in self._active do
		if
			#chunk.props > 0
			and ((chunk.center - feet) * Vector3.new(1, 0, 1)).Magnitude
				< chunk.reach + CarryRules.Reach
		then
			for _, prop in chunk.props do
				if prop.kind == "Car" and not prop.crushed then
					consider(prop.parts[1])
				end
			end
		end
	end
	return best
end

-- Takes the car nearest to a place off the street, and says how it was standing.
-- Traffic is not the same on every device, so there may be none.
function CityDecorController:TakeCar(position: Vector3, reach: number): CFrame?
	local found: CFrame? = nil
	local nearest = reach
	local take: (() -> ())? = nil
	for index, car in self._cars do
		local distance = (car.part.Position - position).Magnitude
		if not car.wrecked and distance < nearest then
			nearest, found = distance, car.part.CFrame
			take = function()
				-- Whoever is waiting behind it at a junction goes by this.
				car.wrecked = true
				car.part:Destroy()
				table.remove(self._cars, index)
			end
		end
	end
	for chunk in self._active do
		if ((chunk.center - position) * Vector3.new(1, 0, 1)).Magnitude > chunk.reach + reach then
			continue
		end
		for _, prop in chunk.props do
			if prop.kind == "Car" and not prop.crushed then
				local distance = (prop.parts[1].Position - position).Magnitude
				if distance < nearest then
					nearest, found = distance, prop.parts[1].CFrame
					take = function()
						prop.crushed = true
						prop.parts[1]:Destroy()
					end
				end
			end
		end
	end
	if take then
		take()
	end
	return found
end

-- Every standing tree within `reach` of a place.
function CityDecorController:VisitTrees(
	position: Vector3,
	reach: number,
	visit: (tree: BasePart) -> ()
)
	local flat = Vector3.new(1, 0, 1)
	for chunk in self._active do
		if ((chunk.center - position) * flat).Magnitude > chunk.reach + reach then
			continue
		end
		for _, prop in chunk.props do
			if
				prop.kind == "Tree"
				and not prop.crushed
				and ((prop.position - position) * flat).Magnitude < reach
			then
				visit(prop.parts[1])
			end
		end
	end
end

-- Put away, to be built again as good as new.
function CityDecorController:_rebuild(chunk: Chunk)
	if chunk.model then
		chunk.model:Destroy()
		chunk.model = nil
		table.clear(chunk.props)
		self._active[chunk] = nil
	end
end

-- The server has taken something solid away, or put it back.
function CityDecorController:_coverChanged(id: string, isDown: boolean)
	for chunk in self._active do
		for _, prop in chunk.props do
			if prop.cover ~= id then
				continue
			elseif isDown and not prop.crushed then
				local kaiju = KaijuLocator.Character()
				crushProp(prop, if kaiju then kaiju:GetPivot().Position else prop.position)
			elseif prop.crushed and not isDown then
				self:_rebuild(chunk)
			end
			return
		end
	end
end

function CityDecorController:ResetProps()
	DeepScene.Reset()
	table.clear(washes)
	table.clear(hops)
	LooseCars.Clear()
	-- Rebuild anything that was flattened last round.
	for chunk in self._active do
		local damaged = false
		for _, prop in chunk.props do
			if prop.crushed or prop.washed then
				damaged = true
				break
			end
		end
		if damaged then
			self:_rebuild(chunk)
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

-- Fetches what the streets of this map are drawn with. Nothing is built before it has
-- come, or the first streets would stay empty.
function CityDecorController:_stock(region: WorldPlan.Region)
	self._stocked = false
	task.spawn(function()
		PropKit.LoadEach(PropKit.NamesOn(region.id))
		if Realm.Get() ~= region then
			return
		end
		self._stocked = true
		-- Last, since nothing can be wrecked before it has been drawn.
		for _, kind in CarryRules.CarsOn(region.id) do
			PropKit.LoadBent(kind)
		end
	end)
end

-- Puts one map's scenery away and starts on the other's.
function CityDecorController:_enter(region: WorldPlan.Region)
	for _, chunk in self._queue do
		chunk.queued = false
	end
	table.clear(self._queue)
	table.clear(falls)
	table.clear(washes)
	table.clear(hops)
	LooseCars.Clear()
	for chunk in self._active do
		if chunk.model then
			chunk.model:Destroy()
			chunk.model = nil
		end
		table.clear(chunk.props)
	end
	for _, model in self._retired do
		model:Destroy()
	end
	table.clear(self._retired)
	table.clear(self._active)
	table.clear(self._forest)
	self._farWoods:Clear()
	table.clear(self._faded)
	for _, car in self._cars do
		car.part:Destroy()
	end
	table.clear(self._cars)
	table.clear(self._junctionHolders)
	self._chunks = self._chunksOf[region.id]
	self._scanIndex = 1
	self:_stock(region)
	if WorldPlan.HasDomes(region) then
		DeepScene.Show(region)
	else
		DeepScene.Hide()
	end

	if self._paving then
		task.cancel(self._paving)
	end
	if self._roads then
		self._roads:Destroy()
	end
	local roads = Instance.new("Folder")
	roads.Name = "LocalRoads"
	roads.Parent = workspace
	self._roads = roads
	self._paving = task.spawn(function()
		local sliceStartedAt = os.clock()
		local function breathe()
			if os.clock() - sliceStartedAt > 0.004 then
				task.wait()
				sliceStartedAt = os.clock()
			end
		end
		RoadKit.BuildBase(WorldPlan.Get(), region, roads, breathe)
		self._paving = nil
	end)
	if region == WorldPlan.Moon and not self._hasMoonGrounds then
		self._hasMoonGrounds = true
		task.spawn(function()
			self:_moonGrounds()
		end)
	end
end

-- Worked out when somebody first comes to the moon, a little in every frame. The chunks are
-- the moon's, so they wait there for the next round.
function CityDecorController:_moonGrounds()
	local covers = workspace:WaitForChild(CoverContract.Folder, 20)
	if covers then
		table.insert(
			self._connections,
			covers.AttributeChanged:Connect(function(id)
				self:_coverChanged(id, covers:GetAttribute(id) == true)
			end)
		)
	end
	local startedAt = os.clock()
	MoonGroundsScene.Plan({
		addChunk = function(center, reach, range, build)
			self:_addChunk(center, reach, range, build)
		end,
		addProp = addPropWithin,
		addCover = function(chunk, kind, position, parts, id)
			addProp(chunk, kind, position, parts)
			local prop = chunk.props[#chunk.props]
			prop.cover = id
			prop.crushed = #parts == 0
		end,
		isDown = function(id)
			return covers ~= nil and covers:GetAttribute(id) == true
		end,
	}, function()
		if os.clock() - startedAt > 0.003 then
			task.wait()
			startedAt = os.clock()
		end
	end)
end

function CityDecorController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "LocalCityDecor"
	folder.Parent = workspace
	self._folder = folder
	self._farWoods = Woodland.NewFar(folder)

	for _, region in WorldPlan.Regions do
		self._chunksOf[region.id] = {}
	end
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
	for _, junction in plan.junctions do
		if junction.gun then
			self._gunJunctions[streetKey(junction.cityId, junction.key)] = true
		end
	end
	for _, highway in plan.highways do
		self:_highway(highway, RoadKit.HighwayStretches(highway))
	end
	DeepScene.Plan({
		addChunk = function(center, reach, range, build)
			self:_addChunk(center, reach, range, build)
		end,
		addProp = addPropWithin,
	})
	WildScene.Plan({
		addChunk = function(center, reach, range, build)
			self:_addChunk(center, reach, range, build)
		end,
		plantTree = plantTree,
	})
	AirfieldScene.Plan({
		addChunk = function(center, reach, range, build)
			self:_addChunk(center, reach, range, build)
		end,
	})
	OutpostScene.Plan({
		addChunk = function(center, reach, range, build)
			self:_addChunk(center, reach, range, build)
		end,
		addProp = addPropWithin,
	})
	self:_harbour()
	self:_quarryChunk()
	table.insert(
		self._connections,
		Realm.Observe(function(region)
			self:_enter(region)
		end)
	)
	RoarVisual.OnRoar(function(origin)
		if self._folder then
			self:Hop(origin)
		end
	end)

	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			local camera = workspace.CurrentCamera
			if camera and self._stocked then
				self:_step(dt, camera)
			end
		end)
	)
end

function CityDecorController:_step(dt: number, camera: Camera)
	local position = camera.CFrame.Position
	self:_scan(position)
	self:_drain()
	self:_trafficStep(dt, InView.Of(camera))
	self:_fallStep(dt)
	self:_washStep(dt)
	LooseCars.Step(dt)
	self:_floatStep()
	self:_hopStep(dt)
	HarbourScene.Step(position)
	AirfieldScene.Step(position)
	KelpSway.Step(dt, position)
	self._vehicleClock += dt
	if self._vehicleClock > 0.06 then
		self._vehicleClock = 0
		self:_vehicleStep(position)
	end
	self._fadeClock += dt
	if self._fadeClock > 0.1 then
		self._fadeClock = 0
		self:_fadeStep(camera)
	end
	self._crushClock += dt
	if self._crushClock > 0.08 then
		self._crushClock = 0
		self._vehicleClock = 0
		self:_crushStep()
	end
	if self._stocked and Realm.Get() == WorldPlan.Island then
		local quality = self._visuals:GetQuality()
		self._farWoods:Step(position, FOREST_RANGE * quality, quality)
	end
	self._forestClock += dt
	if self._forestClock > 0.6 then
		self._forestClock = 0
		self:_updateForest(position)
		self:_domeStep()
	end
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
	if self._roads then
		self._roads:Destroy()
		self._roads = nil
	end
	table.clear(self._chunks)
	table.clear(self._active)
	table.clear(self._cars)
end

return CityDecorController
