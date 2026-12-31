--!strict

-- The glass domes over the cities of The Deep and of the moon, the gates where the roads
-- go through them, and everything that grows on the sea floor. Cosmetic and local. A kaiju that walks into
-- a dome brings that part of the glass down, on every player's own device.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local DeepWater = require(script.Parent.DeepWater)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local KelpSway = require(script.Parent.KelpSway)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

export type Tools = {
	addChunk: (
		center: Vector3,
		reach: number,
		range: number,
		build: (chunk: any, model: Model) -> ()
	) -> (),
	addProp: (
		chunk: any,
		kind: string,
		position: Vector3,
		parts: { BasePart },
		reach: number?
	) -> (),
}

type Sector = {
	parts: { BasePart },
	frame: CFrame,
	-- Pointing out from the middle of the dome.
	out: Vector3,
	broken: boolean,
}
type Dome = { cityId: string, center: Vector3, sectors: { Sector } }
type Gate = { position: Vector3, along: Vector3 }

local DeepScene = {}

local rgb = Color3.fromRGB
local SECTORS = FloodRules.Sectors
local SECTOR_ANGLE = math.pi * 2 / SECTORS
local SILLS = 72
local GLASS = rgb(150, 226, 232)
local GATE_HALF_WIDTH = 40
local LAMP_SPACING = 170
local BUBBLES = rgb(214, 244, 250)
local MOON_DUST = rgb(206, 208, 218)
local LIGHT_BY_STYLE: { [string]: Color3 } = {
	Reef = rgb(128, 240, 232),
	Foundry = rgb(255, 190, 96),
	MoonGarden = rgb(255, 140, 214),
	MoonPort = rgb(255, 196, 96),
	MoonMine = rgb(255, 116, 58),
	MoonStation = rgb(120, 206, 255),
}
-- What each map builds its domes out of. On the moon the glass is gold, as in a helmet.
type Works = {
	frame: string,
	crown: string,
	sill: string,
	gate: string,
	lamp: string,
	glass: Color3,
	clear: number,
	shine: number,
}
local SEA_WORKS: Works = {
	frame = "DomeFrame",
	crown = "DomeCrown",
	sill = "DomeSill",
	gate = "SeaGate",
	lamp = "SeaLamp",
	glass = GLASS,
	clear = 0.88,
	shine = 0.12,
}
local MOON_WORKS: Works = {
	frame = "MoonDomeFrame",
	crown = "MoonDomeCrown",
	sill = "MoonDomeSill",
	gate = "MoonGate",
	lamp = "MoonLamp",
	glass = rgb(255, 214, 140),
	clear = 0.9,
	shine = 0.16,
}
local function worksAt(x: number): Works
	return if WorldPlan.IsMoon(x) then MOON_WORKS else SEA_WORKS
end
local LAMP_GLOW = rgb(170, 244, 236)
local VENT_GLOW = rgb(255, 128, 54)

-- One wreck each, off the roads: where it lies, and how it turned as it sank.
local WRECKS = {
	{ -1700, 1420, 40 },
	{ 1180, -640, 115 },
	{ 230, 1330, 300 },
	{ 1880, -1500, 75 },
	{ -1240, -860, 250 },
}
local WRECK_SCALE = 1.7
-- Bare sand round each, so they can be made out.
local WRECK_CLEARING = 78
-- The commoner ones are listed more than once.
local CORALS = {
	"CoralBranch",
	"CoralBranch",
	"CoralFan",
	"CoralFan",
	"CoralBrain",
	"CoralBrain",
	"CoralTube",
	"CoralTable",
	"KelpShort",
}
local CROWNS = { "CoralBranch", "CoralFan", "CoralTable", "CoralTube", "CoralBranch" }
local SEA_BED: { [Enum.Material]: boolean } = {
	[Enum.Material.Sand] = true,
	[Enum.Material.Limestone] = true,
	[Enum.Material.Mud] = true,
	[Enum.Material.Slate] = true,
	[Enum.Material.Basalt] = true,
}

local folder = nil :: Folder?
local domes = {} :: { Dome }

local function flat(position: Vector3): Vector3
	return position * Vector3.new(1, 0, 1)
end

-- Every place a highway goes through the glass of this city.
local function gatesOf(city: WorldPlan.CityPlan): { Gate }
	local gates = {} :: { Gate }
	for _, highway in WorldPlan.Get().highways do
		for index = 2, #highway.points do
			local a, b = highway.points[index - 1].position, highway.points[index].position
			local near = flat(a - city.center).Magnitude - WorldPlan.DomeRadius
			local far = flat(b - city.center).Magnitude - WorldPlan.DomeRadius
			if (near < 0) ~= (far < 0) then
				table.insert(gates, {
					position = a:Lerp(b, near / (near - far)),
					along = flat(b - a).Unit,
				})
			end
		end
	end
	return gates
end

local function pane(name: string, frame: CFrame, parent: Instance, works: Works): MeshPart
	local glass = PropPieces.Place(name, frame, parent, WorldPlan.DomeScale)
	glass.Material = Enum.Material.SmoothPlastic
	glass.Color = works.glass
	glass.Transparency = works.clear
	glass.Reflectance = works.shine
	glass.CastShadow = false
	return glass
end

local function buildDome(city: WorldPlan.CityPlan, parent: Instance): Dome
	local center = CFrame.new(city.center)
	local works = worksAt(city.center.X)
	local dome: Dome = { cityId = city.cityId, center = city.center, sectors = {} }
	for index = 0, SECTORS - 1 do
		local frame = center * CFrame.Angles(0, index * SECTOR_ANGLE, 0)
		local steel = PropPieces.Place(works.frame, frame, parent, WorldPlan.DomeScale)
		steel.CastShadow = false
		dome.sectors[index + 1] = {
			parts = {
				steel,
				pane("DomePane_A", frame, parent, works),
				pane("DomePane_B", frame, parent, works),
				pane("DomePane_C", frame, parent, works),
			},
			frame = frame,
			out = frame.LookVector,
			broken = false,
		}
	end
	local crown = PropPieces.PlaceLit(
		works.crown,
		center * CFrame.new(0, WorldPlan.DomeHeight, 0),
		parent,
		LIGHT_BY_STYLE[city.style],
		WorldPlan.DomeScale
	)
	crown.CastShadow = false
	return dome
end

local function planDomeFoot(tools: Tools, city: WorldPlan.CityPlan)
	local gates = gatesOf(city)
	local glow = LIGHT_BY_STYLE[city.style]
	local works = worksAt(city.center.X)
	for part = 0, SECTORS - 1 do
		local middle = city.center
			+ CFrame.Angles(0, (part + 0.5) * SECTOR_ANGLE, 0).LookVector * WorldPlan.DomeRadius
		tools.addChunk(middle, 110, 1100, function(_chunk, model)
			for step = 0, SILLS / SECTORS - 1 do
				local angle = (part + (step + 0.5) * SECTORS / SILLS) * SECTOR_ANGLE
				local frame = CFrame.new(city.center)
					* CFrame.Angles(0, angle, 0)
					* CFrame.new(0, 0, -WorldPlan.DomeRadius)
				local clear = true
				for _, gate in gates do
					if flat(gate.position - frame.Position).Magnitude < GATE_HALF_WIDTH then
						clear = false
					end
				end
				if clear then
					PropPieces.PlaceLit(works.sill, frame, model, glow, WorldPlan.DomeScale)
				end
			end
		end)
	end
	for _, gate in gates do
		tools.addChunk(gate.position, 40, 1500, function(_chunk, model)
			local frame = CFrame.lookAt(gate.position, gate.position + gate.along)
			PropPieces.PlaceLit(works.gate, frame, model, glow)
			local curtain = PropPieces.Place(`{works.gate}_Curtain`, frame, model)
			curtain.Material = Enum.Material.Neon
			curtain.Color = glow
			curtain.Transparency = 0.82
			curtain.CastShadow = false
		end)
	end
end

-- assets/sky/sea_sky.py
local BUBBLE = "rbxassetid://97802141678799"

local function bubbles(parent: BasePart, rate: number, size: number, height: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = BUBBLE
	emitter.Color = ColorSequence.new(BUBBLES)
	emitter.LightInfluence = 0.3
	emitter.Rate = rate
	emitter.Lifetime = NumberRange.new(height / 22, height / 15)
	emitter.Speed = NumberRange.new(14, 22)
	emitter.SpreadAngle = Vector2.new(9, 9)
	emitter.Size = NumberSequence.new(size * 0.5, size)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.1, 0.35),
		NumberSequenceKeypoint.new(0.8, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = parent
end

local function plantLamps(tools: Tools)
	for _, highway in WorldPlan.Get().highways do
		if not WorldPlan.HasDomes(WorldPlan.RegionAt(highway.points[1].position.X)) then
			continue
		end
		local since, side = 0, 1
		for index = 2, #highway.points do
			local point = highway.points[index]
			local before = highway.points[index - 1].position
			since += (point.position - before).Magnitude
			-- The settlements light their own streets.
			if
				since < LAMP_SPACING
				or point.street
				or not WorldPlan.IsOpenCountry(point.position, 120)
			then
				continue
			end
			since = 0
			side = -side
			local frame = CFrame.lookAt(point.position, point.position * 2 - before)
				* CFrame.new(side * (highway.halfWidth + 5), 0, 0)
				* CFrame.Angles(0, side * math.pi / 2, 0)
			tools.addChunk(frame.Position, 10, 900, function(chunk, model)
				local pole, lit =
					PropPieces.PlaceLit(worksAt(frame.X).lamp, frame, model, LAMP_GLOW)
				tools.addProp(chunk, "Lamp", frame.Position, { pole, lit })
			end)
		end
	end
end

local function layWrecks(tools: Tools)
	for index, wreck in WRECKS do
		local x, z = WorldPlan.Deep.originX + wreck[1], wreck[2]
		local position = Vector3.new(x, WorldPlan.BaseHeight(x, z) - 3, z)
		tools.addChunk(position, 60, 1000, function(_chunk, model)
			PropPieces.Place(
				"Shipwreck",
				CFrame.new(position)
					* CFrame.Angles(0, math.rad(wreck[3]), 0)
					* CFrame.Angles(0, 0, if index % 2 == 0 then 0.1 else -0.08),
				model,
				WRECK_SCALE
			)
		end)
	end
end

-- Everything that is built when somebody comes near it.
function DeepScene.Plan(tools: Tools)
	for _, region in WorldPlan.Regions do
		if WorldPlan.HasDomes(region) then
			for _, city in WorldPlan.CitiesOf(region.id) do
				planDomeFoot(tools, city)
			end
		end
	end
	plantLamps(tools)
	layWrecks(tools)
end

local function isClear(x: number, z: number): boolean
	for _, city in WorldPlan.CitiesOf(WorldPlan.Deep.id) do
		if
			(Vector2.new(x, z) - Vector2.new(city.center.X, city.center.Z)).Magnitude
			< WorldPlan.DomeRadius + 22
		then
			return false
		end
	end
	-- The wild places have a garden of their own (WildScene).
	if
		WorldPlan.WildAt(x, z, 0)
		or WorldPlan.AirbaseAt(x, z, 0)
		or WorldPlan.NestAt(x, z, 0)
		or WorldPlan.OutpostAt(x, z, 12)
	then
		return false
	end
	for _, wreck in WRECKS do
		local offset = Vector2.new(x - WorldPlan.Deep.originX - wreck[1], z - wreck[2])
		if offset.Magnitude < WRECK_CLEARING then
			return false
		end
	end
	return true
end

-- One square of sea floor. Kelp stands in forests, coral lies in gardens, and rocks
-- fill what is left. Returns false if there is no ground to build on yet.
function DeepScene.PlantSeaBed(
	tools: Tools,
	chunk: any,
	model: Model,
	corner: Vector2,
	cell: number
): boolean
	local random = Random.new(math.floor(math.abs(corner.X * 7 + corner.Y * 131)) + 5)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	local rift = WorldPlan.Lairs.Rift
	local found = false
	local vents = 0

	local function ground(x: number, z: number): RaycastResult?
		local hit = workspace:Raycast(Vector3.new(x, 620, z), Vector3.new(0, -700, 0), params)
		if hit then
			found = true
			if SEA_BED[hit.Material] and isClear(x, z) then
				return hit
			end
		end
		return nil
	end
	-- `crown` grows on top of it, and is trodden down with it.
	local function plant(
		name: string,
		hit: RaycastResult,
		scale: number,
		upright: boolean,
		crown: { name: string, up: number, scale: number }?
	)
		-- The current sweeps all the weed one way, which is also where the light is.
		local spin = if upright then random:NextNumber(2, 3.2) else random:NextNumber(0, 6.28)
		local turn = CFrame.Angles(0, spin, 0)
		local up = if upright then Vector3.yAxis else (Vector3.yAxis * 0.3 + hit.Normal * 0.7).Unit
		local side = up:Cross(Vector3.zAxis).Unit
		local frame = CFrame.fromMatrix(hit.Position, side, up) * turn
		local part = PropPieces.Place(name, frame, model, scale)
		part.CastShadow = scale > 1.2
		if upright then
			KelpSway.Add(part, frame)
		end
		local parts = { part :: BasePart }
		if crown then
			local top = frame * CFrame.new(0, crown.up * scale, 0)
			table.insert(parts, PropPieces.Place(crown.name, top, model, crown.scale))
		end
		tools.addProp(chunk, "Reef", hit.Position, parts)
	end
	-- Coral grows the way it does on a real reef: crowded over and round a head of rock,
	-- the big ones close in and the small ones out on the sand, with bare sand between
	-- one head and the next.
	local function garden(hit: RaycastResult, size: number)
		plant("ReefRock", hit, size * 1.35, false, {
			name = CROWNS[random:NextInteger(1, #CROWNS)],
			up = 9.6,
			scale = size * random:NextNumber(0.6, 0.85),
		})
		local many = random:NextInteger(6, 10)
		for index = 1, many do
			local angle = index * 2.4 + random:NextNumber(-0.35, 0.35)
			local out = size * (9 + 19 * math.sqrt(index / many))
			local at = hit.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * out
			local beside = ground(at.X, at.Z)
			if beside and beside.Normal.Y > 0.66 then
				local small = size * (1.3 - 0.75 * index / many) * random:NextNumber(0.8, 1.15)
				local kind = CORALS[random:NextInteger(1, #CORALS)]
				plant(kind, beside, small, false)
			end
		end
	end

	local gardens = 0
	for _ = 1, 15 do
		local x = corner.X + random:NextNumber(0, cell)
		local z = corner.Y + random:NextNumber(0, cell)
		local size = random:NextNumber(0.8, 1.5)
		local roll = random:NextNumber()
		local hit = ground(x, z)
		if not hit then
			continue
		end
		local reach = WorldPlan.LairReach(rift, x, z)
		if reach < rift.rimRadius + 60 then
			-- Nothing grows in the rift, but hot water comes up all over it.
			if reach > 120 and vents < 1 and roll < 0.4 and hit.Normal.Y > 0.8 then
				vents += 1
				local frame = CFrame.new(hit.Position - Vector3.new(0, 1, 0))
					* CFrame.Angles(0, random:NextNumber(0, 6.28), 0)
				local body, lit = PropPieces.PlaceLit("Vent", frame, model, VENT_GLOW, size * 1.2)
				local smoke = Instance.new("ParticleEmitter")
				smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
				smoke.Color = ColorSequence.new(rgb(70, 74, 82))
				smoke.Rate = 4
				smoke.Lifetime = NumberRange.new(4, 6)
				smoke.Speed = NumberRange.new(12, 18)
				smoke.EmissionDirection = Enum.NormalId.Top
				smoke.Size = NumberSequence.new(5, 20)
				smoke.Transparency = NumberSequence.new(0.45, 1)
				smoke.Parent = body
				tools.addProp(chunk, "Reef", hit.Position, { body, lit }, 24)
			elseif roll > 0.74 then
				plant("RiftRock", hit, size * 1.5, false)
			end
			continue
		end
		if hit.Normal.Y < 0.7 then
			if roll < 0.4 then
				plant("RiftRock", hit, size * 1.3, false)
			end
			continue
		end
		local kelp = math.noise(x * 0.0042, z * 0.0042, 12.6)
		local coral = math.noise(x * 0.005, z * 0.005, 84.1)
		if kelp > 0.12 then
			-- Taller the deeper in, with weed on the floor under it.
			if roll < 0.62 then
				plant("KelpTall", hit, size * math.min(0.5 + (kelp - 0.12) * 3, 1), true)
			elseif roll < 0.9 then
				plant("KelpShort", hit, size, true)
			end
		elseif coral > -0.05 then
			if gardens < 3 and roll < 0.5 then
				gardens += 1
				garden(hit, size * math.min(0.75 + (coral + 0.05) * 1.6, 1.25))
			end
		elseif roll < 0.18 then
			plant("ReefRock", hit, size, false)
		elseif roll < 0.42 then
			plant("KelpShort", hit, size * 0.8, true)
		end
	end
	-- A thread of bubbles here and there.
	if found and random:NextNumber() < 0.3 then
		local x = corner.X + random:NextNumber(0, cell)
		local z = corner.Y + random:NextNumber(0, cell)
		local hit = ground(x, z)
		if hit then
			local seep = Instance.new("Part")
			seep.Name = "Bubbles"
			seep.Anchored = true
			seep.CanCollide = false
			seep.CanQuery = false
			seep.CanTouch = false
			seep.Transparency = 1
			seep.Size = Vector3.new(4, 1, 4)
			seep.Position = hit.Position
			seep.Parent = model
			bubbles(seep, 5, 1.4, 90)
		end
	end
	return found
end

-- The domes can be seen from anywhere on their map, so they stand for as long as the
-- camera is over it.
function DeepScene.Show(region: WorldPlan.Region)
	DeepScene.Hide()
	local created = Instance.new("Folder")
	created.Name = "LocalDomes"
	folder = created
	for _, city in WorldPlan.CitiesOf(region.id) do
		local dome = buildDome(city, created)
		table.insert(domes, dome)
		-- Whatever came down while nobody here was looking.
		for _, index in DeepWater.BrokenGlass(city.cityId) do
			local sector = dome.sectors[index]
			if sector then
				sector.broken = true
				for _, part in sector.parts do
					part.Transparency = 1
				end
			end
		end
	end
	created.Parent = workspace
end

function DeepScene.Hide()
	table.clear(domes)
	if folder then
		folder:Destroy()
		folder = nil
	end
end

local function shatter(dome: Dome, sector: Sector, at: Vector3)
	sector.broken = true
	local isMoon = WorldPlan.IsMoon(dome.center.X)
	local frame = sector.frame
	Sfx.Play("DomeBreak", at)
	CameraShake.AddAt(at, 0.9, 900)
	for index = 2, #sector.parts do
		sector.parts[index].Transparency = 1
	end
	for band, spot in
		{
			Vector3.new(0, 60, -WorldPlan.DomeRadius + 12),
			Vector3.new(-60, 110, -WorldPlan.DomeRadius + 40),
			Vector3.new(60, 110, -WorldPlan.DomeRadius + 40),
			Vector3.new(0, 200, -WorldPlan.DomeRadius + 110),
		}
	do
		DustPool.Burst(frame * CFrame.new(spot), {
			count = if band == 1 then 26 else 16,
			size = 24,
			speed = 46,
			lifetime = 3.4,
			color = if isMoon then MOON_DUST else BUBBLES,
			area = Vector3.new(90, 60, 10),
			opacity = 0.6,
			-- Bubbles go up. Out in nothing, dust goes straight on until it falls.
			acceleration = Vector3.new(0, if isMoon then -9 else 14, 0),
		})
	end
	-- Big pieces of glass turn over as they come down.
	local random = Random.new()
	for _ = 1, 18 do
		local shard = Instance.new("WedgePart")
		shard.Anchored = true
		shard.CanCollide = false
		shard.CanQuery = false
		shard.CanTouch = false
		shard.CastShadow = false
		shard.Material = Enum.Material.SmoothPlastic
		shard.Color = worksAt(dome.center.X).glass
		shard.Transparency = 0.45
		shard.Reflectance = 0.2
		shard.Size = Vector3.new(0.8, random:NextNumber(10, 26), random:NextNumber(8, 20))
		local height = random:NextNumber(20, 180)
		local start = frame
			* CFrame.new(random:NextNumber(-95, 95), height, -WorldPlan.DomeRadius + height * 0.35)
			* CFrame.Angles(random:NextNumber(0, 6), random:NextNumber(0, 6), 0)
		shard.CFrame = start
		shard.Parent = folder
		-- Everything takes its time coming down on the moon.
		local seconds = (1 + height / 70) * (if isMoon then 1.7 else 1)
		local tween = TweenService:Create(
			shard,
			TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{
				CFrame = (start.Rotation * CFrame.Angles(random:NextNumber(-3, 3), 1, 2))
					+ start.Position
					+ sector.out * random:NextNumber(-50, 20)
					- Vector3.new(0, height, 0),
				Transparency = 0.7,
			}
		)
		tween.Completed:Once(function()
			shard:Destroy()
		end)
		tween:Play()
	end
	-- The steel leans in and comes down with it.
	local steel = sector.parts[1]
	local hinge = frame * CFrame.new(0, 0, -WorldPlan.DomeRadius)
	local offset = hinge:ToObjectSpace(steel.CFrame)
	local lean = Instance.new("NumberValue")
	lean.Changed:Connect(function(value: number)
		if sector.broken and steel.Parent then
			steel.CFrame = hinge
				* CFrame.Angles(-value, 0, 0)
				* CFrame.new(0, -value * 40, 0)
				* offset
			steel.Transparency = math.clamp(value * 1.4 - 0.4, 0, 1)
		end
	end)
	local fall = TweenService:Create(
		lean,
		TweenInfo.new(2.6, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Value = 1.05 }
	)
	fall.Completed:Once(function()
		lean:Destroy()
	end)
	fall:Play()
	CameraShake.AddAt(dome.center, 0.4, 700)
end

-- `giant` is wherever the kaiju stands.
function DeepScene.Trample(giant: Vector3)
	for _, dome in domes do
		for _, index in FloodRules.SectorsAt(dome.center, WorldPlan.DomeRadius, giant) do
			local sector = dome.sectors[index]
			if not sector.broken then
				shatter(dome, sector, giant)
			end
		end
	end
end

-- The same, on the server's word, for glass this device has not seen break.
function DeepScene.Break(cityId: string, sectors: { number }, giant: Vector3)
	for _, dome in domes do
		if dome.cityId ~= cityId then
			continue
		end
		for _, index in sectors do
			local sector = dome.sectors[index]
			if sector and not sector.broken then
				shatter(dome, sector, giant)
			end
		end
	end
end

-- New glass for a new round.
function DeepScene.Reset()
	for _, dome in domes do
		for _, sector in dome.sectors do
			if sector.broken then
				sector.broken = false
				local steel = sector.parts[1]
				steel.Transparency = 0
				steel:PivotTo(sector.frame)
				for index = 2, #sector.parts do
					sector.parts[index].Transparency = worksAt(dome.center.X).clear
				end
			end
		end
	end
end

return table.freeze(DeepScene)
