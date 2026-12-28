--!strict

-- Builds the playable island from WorldPlan. Only gameplay objects are created
-- here: terrain, collision, health and markers. Clients draw the buildings.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityState = require(ReplicatedStorage.Shared.World.CityState)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local FactoryContract = require(ReplicatedStorage.Shared.FactoryContract)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TerrainSculptor = require(script.Parent.Parent.World.TerrainSculptor)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local GunBody = require(script.Parent.Parent.World.GunBody)
local GunShape = require(ReplicatedStorage.Shared.World.GunShape)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type BuildingPlan = WorldPlan.BuildingPlan
type CityPlan = WorldPlan.CityPlan

local LivingWorldService = {}
LivingWorldService.__index = LivingWorldService

local BOUNDARY_SEGMENTS = 120
local BOUNDARY_THICKNESS = 40
local BOUNDARY_HEIGHT = 1600
-- How long at a time building the land may hold up everything else the server does.
-- Less while a round is being played on a map that is already finished.
local SLICE_SECONDS = 0.05
local BATTLE_SLICE_SECONDS = 0.006

local function makePart(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Anchored = true
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function makeProxy(
	name: string,
	size: Vector3,
	cframe: CFrame,
	parent: Instance,
	collide: boolean
): Part
	local part = makePart(name, size, cframe, parent)
	part.Transparency = 1
	part.CanCollide = collide
	part.CanQuery = false
	part.CastShadow = false
	return part
end

-- The land the plan asks for stands in for land that has not been built yet. The two
-- are never as much as half a stud apart.
local function groundAt(position: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	params.IgnoreWater = true
	local hit = workspace:Raycast(
		Vector3.new(position.X, position.Y + 200, position.Z),
		Vector3.new(0, -500, 0),
		params
	)
	return if hit then hit.Position.Y else WorldPlan.BaseHeight(position.X, position.Z)
end

-- A factory is open at the front, and anybody can walk in and watch. So are the sheds at an
-- airbase. What the building is held up by becomes its back wall, and these stand and fall
-- with that. Each has a mouth: how much of the front it takes up, and how high it is.
local MOUTHS: { [string]: Vector2 } = {
	Works = Vector2.new(54 / 74, 25),
	MoonWorks = Vector2.new(54 / 74, 25),
	AirHangar = Vector2.new(74 / 96, 27),
	SubPen = Vector2.new(78 / 100, 24),
	LaunchBay = Vector2.new(82 / 100, 27),
}
local function hollow(plan: BuildingPlan, back: Part, parent: Instance)
	local size = plan.size
	local mouth = MOUTHS[plan.kind]
	local isWorks = plan.kind == "Works" or plan.kind == "MoonWorks"
	local wide = size.X / 74
	back.Size = Vector3.new(size.X, size.Y, 2)
	back.CFrame = plan.cframe * CFrame.new(0, size.Y / 2, size.Z / 2 - 1)
	local jamb = size.X * (1 - mouth.X) / 2
	local walls = {
		{ Vector3.new(size.X, 2, size.Z), Vector3.new(0, size.Y - 1, 0) },
		{
			Vector3.new(size.X, size.Y - mouth.Y, 2),
			Vector3.new(0, (size.Y + mouth.Y) / 2, 1 - size.Z / 2),
		},
	}
	if isWorks then
		-- The belt, and what stands beside it (WorksScene).
		table.insert(walls, { Vector3.new(20, 2.6, 46), Vector3.new(0, 1.6, -6) })
	elseif plan.kind ~= "AirHangar" then
		-- Between the two docks.
		table.insert(walls, { Vector3.new(6, size.Y, size.Z), Vector3.new(0, size.Y / 2, 0) })
	end
	for side = -1, 1, 2 do
		local wall = side * (size.X / 2 - 1)
		table.insert(walls, { Vector3.new(2, size.Y, size.Z), Vector3.new(wall, size.Y / 2, 0) })
		table.insert(walls, {
			Vector3.new(jamb, size.Y, 2),
			Vector3.new(side * (size.X - jamb) / 2, size.Y / 2, 1 - size.Z / 2),
		})
		if not isWorks then
			continue
		end
		table.insert(walls, { Vector3.new(4, 25, 8), Vector3.new(side * 14, 12.5, 9) })
		for _, z in { 0, -11.5 } do
			table.insert(walls, { Vector3.new(6, 7, 6), Vector3.new(side * 17 * wide, 3.5, z) })
		end
	end
	local parts = {} :: { Part }
	for _, wall in walls do
		local part = makeProxy("Wall", wall[1], plan.cframe * CFrame.new(wall[2]), parent, true)
		if plan.crushable then
			CollectionService:AddTag(part, PlayerRole.HumanScaleGeometryTag)
		end
		table.insert(parts, part)
	end
	back:GetPropertyChangedSignal("CanCollide"):Connect(function()
		for _, part in parts do
			part.CanCollide = back.CanCollide
		end
	end)
end

local function buildStructure(plan: BuildingPlan): Model
	local size = plan.size
	local structure = Instance.new("Model")
	structure.Name = plan.id
	structure.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	structure:SetAttribute(DestructibleContract.Attribute.StructureId, plan.id)
	structure:SetAttribute(DestructibleContract.Attribute.MaxHealth, plan.health)
	structure:SetAttribute(DestructibleContract.Attribute.EnergyValue, plan.energy)
	structure:SetAttribute(DestructibleContract.Attribute.MaterialProfile, plan.material)
	structure:SetAttribute(DestructibleContract.Attribute.DamageSurfaceProfile, plan.surface)
	structure:SetAttribute(CityState.BlueprintAttribute, plan.id)
	structure:SetAttribute("HomeCityId", plan.cityId)
	if plan.crushable then
		structure:SetAttribute(CityState.CrushableAttribute, true)
	end

	local visuals = Instance.new("Model")
	visuals.Name = "Visuals"
	for _, name in { "Intact", "Damaged", "Collapsed" } do
		local variant = Instance.new("Model")
		variant.Name = name
		variant.Parent = visuals
	end
	visuals.Parent = structure

	local collision = Instance.new("Model")
	collision.Name = "Collision"
	local center = plan.cframe * CFrame.new(0, size.Y / 2, 0)
	local intact = makeProxy("IntactProxy", size, center, collision, true)
	if plan.crushable then
		CollectionService:AddTag(intact, PlayerRole.HumanScaleGeometryTag)
	end
	makeProxy(
		"CollapsedProxy",
		Vector3.new(size.X * 0.8, 2, size.Z * 0.8),
		plan.cframe * CFrame.new(0, 1, 0),
		collision,
		false
	)
	if MOUTHS[plan.kind] then
		hollow(plan, intact, collision)
	end
	collision.Parent = structure

	local hitboxSize = size + Vector3.new(2, 1, 2)
	local hitbox = makeProxy("DamageHitbox", hitboxSize, center, structure, false)
	hitbox.CanQuery = true
	local origin = Instance.new("Attachment")
	origin.Name = "FxOrigin"
	origin.Parent = hitbox
	structure.PrimaryPart = hitbox
	return structure
end

-- Beside each power station: one that can answer a kaiju throwing rocks from down the
-- street, and one for when it is close.
local GUARDS = table.freeze({ "Rocket", "MachineGun" })
-- And beside each airbase, for the same two reasons.
local BASE_GUNS = table.freeze({ "Rocket", "MachineGun" })

function LivingWorldService.new(isRoundActive: () -> boolean)
	local self = setmetatable({}, LivingWorldService)
	self._isRoundActive = isRoundActive
	self._world = nil :: Instance?
	return self
end

-- One map after another, in the background: it takes longer than everything else a
-- server does to start, and nobody should wait for it in front of an empty sky. The one
-- people are waiting to play goes ahead of the others.
function LivingWorldService:_buildLand(plan: WorldPlan.Plan)
	local waiting = {} :: { string }
	local regions = {} :: { [string]: WorldPlan.Region }
	for _, region in WorldPlan.Regions do
		table.insert(waiting, region.id)
		regions[region.id] = region
	end
	while #waiting > 0 do
		local votes = {}
		for _, player in Players:GetPlayers() do
			table.insert(votes, player:GetAttribute(MapRoster.VoteAttribute))
		end
		local id = table.remove(waiting, MapRoster.BuildNext(waiting, votes)) :: string
		local region = regions[id]
		local seconds = TerrainSculptor.Build(workspace.Terrain, plan, region, function()
			return if self._isRoundActive() then BATTLE_SLICE_SECONDS else SLICE_SECONDS
		end)
		MapRoster.SetReady(region.id)
		print(string.format("[LivingWorldService] %s built in %.1fs", region.id, seconds))
	end
end

function LivingWorldService:_buildCities(world: Instance, plan: WorldPlan.Plan)
	local folder = Instance.new("Folder")
	folder.Name = "Cities"
	folder.Parent = world
	local startedAt = os.clock()
	for _, building in plan.buildings do
		local structure = buildStructure(building)
		structure.Parent = folder
		CollectionService:AddTag(structure, DestructibleContract.Tag)
		if os.clock() - startedAt > 0.03 then
			task.wait()
			startedAt = os.clock()
		end
	end
end

function LivingWorldService:_placeTurrets(world: Instance, plan: WorldPlan.Plan)
	local folder = Instance.new("Folder")
	folder.Name = "Turrets"
	folder.Parent = world
	local function place(city: CityPlan, archetype: string, id: string, site: CFrame, lift: number)
		local turret = GunBody.New(archetype)
		turret.Name = `{city.cityId}_{archetype}_{id}`
		turret:SetAttribute(TurretContract.Attribute.Id, `{string.lower(city.cityId)}_{id}`)
		turret:SetAttribute("HomeCityId", city.cityId)
		turret:PivotTo(site * CFrame.new(0, lift + GunShape.PivotHeight, 0))
		return turret
	end
	local function show(turret: Model)
		turret.Parent = folder
		CollectionService:AddTag(turret, TurretContract.Tag)
	end
	local function concrete(size: Vector3, frame: CFrame): Part
		local base = makePart("TurretBastion", size, frame, folder)
		base.Color = Color3.fromRGB(96, 101, 108)
		base.Material = Enum.Material.Concrete
		return base
	end
	for cityIndex, city in plan.cities do
		-- Each kind stands somewhere, because the ones players build are copied from it.
		local rotation =
			{ "Cannon", if cityIndex % 2 == 0 then "Minigun" else "MachineGun", "Rocket" }
		for index, site in city.turretSites do
			local turret =
				place(city, rotation[(index - 1) % #rotation + 1], `turret_{index}`, site, 3)
			show(turret)
			-- A raised hexagonal bastion lifts the gun clear of street clutter.
			for step = 0, 2 do
				concrete(
					Vector3.new(27, 3, 15.6),
					CFrame.new(site.Position + Vector3.new(0, 1.5, 0))
						* CFrame.Angles(0, step * math.pi / 3, 0)
				)
			end
		end
		for index, site in city.powerGuns do
			local turret = place(city, GUARDS[index], `guard_{index}`, site, 2)
			turret:SetAttribute(TurretContract.Attribute.GuardsStation, true)
			show(turret)
			concrete(Vector3.new(24, 2, 24), site * CFrame.new(0, 1, 0))
		end
		local base = WorldPlan.AirbaseOf(city.cityId)
		for index, site in if base then base.guns else {} do
			local turret = place(city, BASE_GUNS[index], `airbase_{index}`, site, 2)
			turret:SetAttribute(TurretContract.Attribute.GuardsAirbase, true)
			show(turret)
			concrete(Vector3.new(24, 2, 24), site * CFrame.new(0, 1, 0))
		end
	end
end

local function streetRoute(
	plan: WorldPlan.Plan,
	city: CityPlan,
	from: Vector3,
	towards: Vector3
): { Vector3 }
	-- Tanks go round a crossing that has a gun in the middle of it.
	local blocked = {} :: { [number]: boolean }
	for _, junction in plan.junctions do
		if junction.cityId == city.cityId and junction.gun then
			blocked[junction.key] = true
		end
	end
	local positions = {} :: { [number]: Vector3 }
	local links = {} :: { [number]: { number } }
	for _, street in plan.streets do
		if street.cityId == city.cityId then
			positions[street.fromKey] = street.from
			positions[street.toKey] = street.to
			links[street.fromKey] = links[street.fromKey] or {}
			links[street.toKey] = links[street.toKey] or {}
			table.insert(links[street.fromKey], street.toKey)
			table.insert(links[street.toKey], street.fromKey)
		end
	end
	local function nearest(target: Vector3): number
		local best, bestDistance = 0, math.huge
		for key, position in positions do
			local distance = (position - target).Magnitude
			if distance < bestDistance and not blocked[key] then
				best, bestDistance = key, distance
			end
		end
		return best
	end
	local start, goal = nearest(from), nearest(towards)
	local previous = { [start] = start }
	local queue, head = { start }, 1
	while head <= #queue and not previous[goal] do
		local current = queue[head]
		head += 1
		for _, neighbour in links[current] do
			if not previous[neighbour] and not blocked[neighbour] then
				previous[neighbour] = current
				table.insert(queue, neighbour)
			end
		end
	end
	local route = {} :: { Vector3 }
	local cursor = if previous[goal] then goal else start
	while cursor ~= start do
		table.insert(route, 1, positions[cursor])
		cursor = previous[cursor]
	end
	table.insert(route, 1, positions[start])
	return route
end

function LivingWorldService:_placeFactories(world: Instance, plan: WorldPlan.Plan, template: Model?)
	if not template then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "FactoryObjectives"
	folder.Parent = world
	for index, city in plan.cities do
		local factory = template:Clone()
		factory.Name = `{city.cityId}Factory`
		factory:SetAttribute(FactoryContract.Attribute.Id, `factory_{string.lower(city.cityId)}`)
		factory:SetAttribute(
			FactoryContract.Attribute.ObjectiveId,
			`capture_{string.lower(city.cityId)}`
		)
		factory:SetAttribute(FactoryContract.Attribute.LaneId, city.cityId)
		factory:SetAttribute(FactoryContract.Attribute.LinkedStructureId, `factory_{city.cityId}`)
		factory:SetAttribute("HomeCityId", city.cityId)
		local yard = city.factory
		local function move(name: string, offset: CFrame)
			local part = factory:FindFirstChild(name)
			if part and part:IsA("BasePart") then
				part.CFrame = yard * offset
			end
		end
		move(FactoryContract.Authoring.CaptureZoneName, CFrame.new(0, 0.6, -16))
		local zone = factory:FindFirstChild(FactoryContract.Authoring.CaptureZoneName)
		if zone and zone:IsA("BasePart") then
			zone.Transparency = 1
		end
		move(FactoryContract.Authoring.TankSpawnName, CFrame.new(0, 2, -30))
		move(FactoryContract.Authoring.HelicopterSpawnName, CFrame.new(30, 70, -10))

		local middle = Vector3.new(WorldPlan.RegionAt(city.center.X).originX, city.center.Y, 0)
		local inward = city.center:Lerp(middle, city.radius / (city.center - middle).Magnitude)
		local route = streetRoute(plan, city, yard.Position, inward)
		local routeFolder = factory:FindFirstChild(FactoryContract.Authoring.GroundRouteName)
		local node = if routeFolder then routeFolder:FindFirstChildWhichIsA("BasePart") else nil
		if routeFolder and node then
			local source = node:Clone()
			routeFolder:ClearAllChildren()
			for number, position in route do
				local marker = source:Clone()
				marker.Name = string.format("%s%02d", FactoryContract.Authoring.NodePrefix, number)
				marker.CFrame = CFrame.new(position + Vector3.new(0, 1, 0))
				marker.Parent = routeFolder
			end
			source:Destroy()
		end
		-- Aircraft circle the city; the authored air route is from an older map.
		local airRoute = factory:FindFirstChild("AirRoute")
		if airRoute then
			airRoute:Destroy()
		end
		factory.Parent = folder
		CollectionService:AddTag(factory, FactoryContract.Tag)
		if index >= Config.Factories.MaximumActiveFactories then
			break
		end
	end
end

function LivingWorldService:_placeSpawns(world: Instance, plan: WorldPlan.Plan)
	local function spawnAt(name: string, frame: CFrame, size: Vector3)
		local existing = world:FindFirstChild(name)
		if existing then
			existing:Destroy()
		end
		local location = Instance.new("SpawnLocation")
		location.Name = name
		location.Enabled = false
		location.Anchored = true
		location.Size = size
		location.Transparency = 1
		location.CanCollide = false
		location.CanQuery = false
		location.CanTouch = false
		location.CFrame = CFrame.new(
			frame.Position.X,
			groundAt(frame.Position) + size.Y / 2,
			frame.Position.Z
		) * frame.Rotation
		for _, child in location:GetChildren() do
			child:Destroy()
		end
		location.Parent = world
	end
	spawnAt("KaijuSpawn", WorldPlan.KaijuSpawn("StormPeak"), Vector3.new(30, 1, 30))
	for _, city in plan.cities do
		spawnAt(`HumanSpawn_{city.cityId}`, city.spawn, Vector3.new(12, 1, 12))
	end
	spawnAt("HumanSpawn", plan.cities[1].spawn, Vector3.new(12, 1, 12))
end

-- Puts the kaiju's starting point in its own lair. A player's starts near the way out with
-- the outpost and a town behind it, as those are all it can do anything to before it evolves.
-- The computer's is turned towards a city that is in the round. Returns the place.
function LivingWorldService:PlaceKaijuSpawn(
	lairId: string,
	cityIds: { string },
	isPlayers: boolean
): Vector3?
	local world = workspace:FindFirstChild(Config.Prototype.WorldName)
	local spawn = world and world:FindFirstChild("KaijuSpawn")
	if not spawn or not spawn:IsA("BasePart") then
		return nil
	end
	if isPlayers then
		local at, ahead = WorldPlan.PlayerKaijuSpawn(lairId)
		at = Vector3.new(at.X, groundAt(at) + spawn.Size.Y / 2, at.Z)
		spawn.CFrame = CFrame.lookAt(at, at + ahead)
		return at
	end
	local from = WorldPlan.KaijuSpawn(lairId).Position
	from = Vector3.new(from.X, groundAt(from) + spawn.Size.Y / 2, from.Z)
	local ahead = Vector3.zAxis
	local cityId = if #cityIds > 0 then cityIds[math.random(#cityIds)] else nil
	for _, city in WorldPlan.Get().cities do
		if city.cityId == cityId then
			ahead = (city.center - from) * Vector3.new(1, 0, 1)
		end
	end
	spawn.CFrame = CFrame.lookAt(from, from + ahead)
	return from
end

function LivingWorldService:_buildBridges(world: Instance, plan: WorldPlan.Plan)
	local folder = Instance.new("Folder")
	folder.Name = "Bridges"
	folder.Parent = world
	local steel = Color3.fromRGB(186, 82, 58)
	for _, highway in plan.highways do
		local run = {} :: { Vector3 }
		local function finish()
			if #run >= 3 then
				self:_buildBridge(folder, run, highway.halfWidth, steel)
			end
			table.clear(run)
		end
		for index, point in highway.points do
			local previous = highway.points[index - 1]
			local following = highway.points[index + 1]
			if
				point.bridge
				or (previous and previous.bridge)
				or (following and following.bridge)
			then
				table.insert(run, point.position)
			else
				finish()
			end
		end
		finish()
	end
end

-- A kaiju is wider than the road between the towers of a bridge. They stopped it there for
-- good, so only what is the size of a person runs into them.
local function letThrough(part: BasePart)
	CollectionService:AddTag(part, PlayerRole.HumanScaleGeometryTag)
end

function LivingWorldService:_buildBridge(
	parent: Instance,
	points: { Vector3 },
	halfWidth: number,
	steel: Color3
)
	local model = Instance.new("Model")
	model.Name = "SuspensionBridge"
	local function beam(
		name: string,
		a: Vector3,
		b: Vector3,
		thickness: Vector2,
		color: Color3,
		material: Enum.Material,
		collide: boolean
	)
		local part = makePart(
			name,
			Vector3.new(thickness.X, thickness.Y, (b - a).Magnitude + 0.6),
			CFrame.lookAt((a + b) / 2, b),
			model
		)
		part.Color = color
		part.Material = material
		part.CanCollide = collide
		part.CanQuery = collide
		return part
	end
	for index = 1, #points - 1 do
		local a, b = points[index], points[index + 1]
		local drop = Vector3.new(0, -0.9, 0)
		beam(
			"Deck",
			a + drop,
			b + drop,
			Vector2.new(halfWidth * 2, 2),
			Color3.fromRGB(66, 69, 75),
			Enum.Material.Asphalt,
			true
		)
		local paintLift = Vector3.new(0, 0.12, 0)
		beam(
			"CentreLine",
			a + paintLift,
			b + paintLift,
			Vector2.new(1.6, 0.1),
			Color3.fromRGB(240, 186, 62),
			Enum.Material.SmoothPlastic,
			false
		)
		local side = (b - a).Unit:Cross(Vector3.yAxis) * (halfWidth - 1)
		for _, direction in { -1, 1 } do
			local offset = side * direction + Vector3.new(0, 1.6, 0)
			letThrough(
				beam(
					"Rail",
					a + offset,
					b + offset,
					Vector2.new(0.8, 2.4),
					steel,
					Enum.Material.Metal,
					true
				)
			)
		end
	end
	local first, last =
		math.max(2, math.floor(#points * 0.22)), math.min(#points - 1, math.ceil(#points * 0.8))
	local crest = 78
	local function sideAt(index: number): Vector3
		return (points[math.min(index + 1, #points)] - points[index]).Unit:Cross(Vector3.yAxis)
			* (halfWidth + 2)
	end
	for _, index in { first, last } do
		local side = sideAt(index)
		for _, direction in { -1, 1 } do
			local foot = points[index] + side * direction
			local leg = makePart(
				"Tower",
				Vector3.new(6, crest + 40, 7),
				CFrame.new(foot + Vector3.new(0, crest / 2 - 20, 0)),
				model
			)
			leg.Color = steel
			leg.Material = Enum.Material.Metal
			letThrough(leg)
		end
		for _, height in { 34, crest - 6 } do
			beam(
				"Crossbeam",
				points[index] + side + Vector3.new(0, height, 0),
				points[index] - side + Vector3.new(0, height, 0),
				Vector2.new(5, 5),
				steel,
				Enum.Material.Metal,
				false
			)
		end
	end
	for _, direction in { -1, 1 } do
		local previous: Vector3? = nil
		for index = 1, #points do
			local height
			if index <= first then
				height = 3 + (crest - 3) * (index - 1) / math.max(1, first - 1)
			elseif index >= last then
				height = 3 + (crest - 3) * (#points - index) / math.max(1, #points - last)
			else
				local t = (index - first) / math.max(1, last - first) * 2 - 1
				height = 12 + (crest - 12) * t * t
			end
			local side = sideAt(math.min(index, #points - 1)) * direction
			local cable = points[index] + side + Vector3.new(0, height, 0)
			if previous then
				beam(
					"Cable",
					previous,
					cable,
					Vector2.new(1.3, 1.3),
					steel,
					Enum.Material.Metal,
					false
				)
			end
			if height > 8 then
				beam(
					"Hanger",
					points[index] + side,
					cable,
					Vector2.new(0.5, 0.5),
					Color3.fromRGB(190, 190, 186),
					Enum.Material.Metal,
					false
				)
			end
			previous = cable
		end
	end
	model.Parent = parent
end

-- An unseen wall that keeps to the shape of the coast. It has to stand where there
-- is still sea bed under it, or whoever reaches it falls out of the world.
function LivingWorldService:_buildBoundary(world: Instance, region: WorldPlan.Region)
	local folder = Instance.new("Model")
	folder.Name = `Boundary_{region.id}`
	-- Never streamed: it matters most to a player whose surroundings are late.
	folder.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local previous = WorldPlan.CoastPoint(0, WorldPlan.SeaEdge, region)
	for index = 1, BOUNDARY_SEGMENTS do
		local following =
			WorldPlan.CoastPoint(index / BOUNDARY_SEGMENTS * math.pi * 2, WorldPlan.SeaEdge, region)
		local along = following - previous
		local out = Vector3.new(along.Z, 0, -along.X).Unit
		local middle = (previous + following) / 2
			+ out * BOUNDARY_THICKNESS / 2
			+ Vector3.new(0, BOUNDARY_HEIGHT / 2 - 200, 0)
		makeProxy(
			"Edge",
			Vector3.new(BOUNDARY_THICKNESS, BOUNDARY_HEIGHT, along.Magnitude + BOUNDARY_THICKNESS),
			CFrame.lookAt(middle, middle + along),
			folder,
			true
		)
		previous = following
	end
	folder.Parent = world
end

function LivingWorldService:Start()
	local startedAt = os.clock()
	local worldName = Config.Prototype.WorldName
	local authored = workspace:FindFirstChild(worldName)

	-- The feel-lab map still supplies the factory and enemy
	-- templates. Everything else it contains is replaced by the island.
	local factoryTemplate: Model? = nil
	local kept = {} :: { Instance }
	if authored then
		-- Signs that helped whoever laid the map out. They show through walls, so
		-- players saw "TEMP FACTORY CAPTURE" across the whole island.
		for _, descendant in authored:GetDescendants() do
			if descendant:IsA("BillboardGui") then
				descendant:Destroy()
			end
		end
		for _, tagged in CollectionService:GetTagged(FactoryContract.Tag) do
			if tagged:IsA("Model") and not factoryTemplate then
				local clone = tagged:Clone()
				CollectionService:RemoveTag(clone, FactoryContract.Tag)
				factoryTemplate = clone
			end
		end
		for _, name in { "EnemyTemplates", "GameplayMarkers" } do
			local folder = authored:FindFirstChild(name)
			if folder then
				folder.Parent = nil
				table.insert(kept, folder)
			end
		end
		authored:Destroy()
	end

	local world = Instance.new("Folder")
	world.Name = worldName
	world.Parent = workspace
	self._world = world

	local folder = CityState.GetFolder()
	for name in folder:GetAttributes() do
		folder:SetAttribute(name, nil)
	end

	local plan = WorldPlan.Get()
	TerrainSculptor.Prepare(workspace.Terrain)
	self:_buildCities(world, plan)
	self:_placeTurrets(world, plan)
	self:_placeFactories(world, plan, factoryTemplate)
	self:_placeSpawns(world, plan)
	self:_buildBridges(world, plan)
	for _, region in WorldPlan.Regions do
		self:_buildBoundary(world, region)
	end

	for _, instance in kept do
		instance.Parent = world
		if instance.Name == "GameplayMarkers" then
			for _, marker in instance:GetDescendants() do
				if marker:IsA("BasePart") and CollectionService:HasTag(marker, "EnemySpawn") then
					-- The rogue prowls the open country between the two lairs, and in
					-- The Deep somewhere between the rift and the outposts.
					local function stand(at: BasePart, site: Vector3)
						at.CFrame = CFrame.new(site.X, groundAt(site) + 2, site.Z)
					end
					stand(marker, Vector3.new(-160, 30, -1040))
					local other = marker:Clone()
					stand(other, Vector3.new(WorldPlan.Deep.originX - 760, 30, 260))
					other.Parent = marker.Parent
				end
			end
		end
	end
	print(
		string.format(
			"[LivingWorldService] %d buildings, %d streets in %.1fs",
			#plan.buildings,
			#plan.streets,
			os.clock() - startedAt
		)
	)
	task.spawn(function()
		self:_buildLand(plan)
	end)
end

return LivingWorldService
