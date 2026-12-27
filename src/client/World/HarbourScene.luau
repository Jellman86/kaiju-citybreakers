--!strict

-- The working harbour of Azure Harbour: quays with cranes and ships, boats at anchor
-- that ride the swell, and a lighthouse whose lamp goes round. Cosmetic and local.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

-- Asks for something to be built while a player is within `range` of it.
export type AddChunk = (
	center: Vector3,
	reach: number,
	range: number,
	build: (chunk: any, model: Model) -> ()
) -> ()
export type Tools = {
	addChunk: AddChunk,
	addProp: (
		chunk: any,
		kind: string,
		position: Vector3,
		parts: { BasePart },
		reach: number
	) -> (),
	stack: (base: CFrame, levels: number, random: Random, parent: Instance) -> (),
}

type Boat = {
	parts: { BasePart },
	-- Copies share an origin, so each keeps its own offset from it.
	offsets: { CFrame },
	home: CFrame,
	-- Small boats roll more and faster than big ones.
	roll: number,
	pace: number,
	offset: number,
}

local HarbourScene = {}

local rgb = Color3.fromRGB
local SHIP_LIGHT = rgb(255, 226, 160)
local LAMP = rgb(255, 238, 190)
local SEAWARD = Vector3.new(0.974, 0, -0.22).Unit
local ALONG = Vector3.new(-SEAWARD.Z, 0, SEAWARD.X)
local QUAY_TOP = 7.9
local QUAYS = { -330, -190, 200, 340 }
local MOORINGS = 14
local LIGHTHOUSE_AT = -520
local FLOAT_RANGE, CLOSE_RANGE = 900, 250
local TURN_SECONDS = 9

local boats = {} :: { Boat }
local lamps = {} :: { BasePart }
local swell = 0

local function shoreline(offset: number, coast: number): Vector3?
	local city = WorldPlan.CityById("AzureHarbour")
	if not city then
		return nil
	end
	local start = city.center + ALONG * offset
	for step = 0, 160 do
		local point = start + SEAWARD * step * 8
		if WorldPlan.CoastDistance(point.X, point.Z) < coast then
			return Vector3.new(point.X, 0, point.Z)
		end
	end
	return nil
end

local function launch(
	name: string,
	home: CFrame,
	model: Model,
	roll: number,
	pace: number,
	lit: boolean
)
	local parts = {} :: { BasePart }
	if lit then
		local body, glow = PropPieces.PlaceLit(name, home, model, SHIP_LIGHT)
		parts = { body, glow }
	else
		parts = { PropPieces.Place(name, home, model) }
	end
	local offsets = {} :: { CFrame }
	for index, part in parts do
		offsets[index] = part.PivotOffset:Inverse()
	end
	table.insert(boats, {
		parts = parts,
		offsets = offsets,
		home = home,
		roll = roll,
		pace = pace,
		offset = home.X * 0.37 + home.Z * 0.21,
	})
end

local function slab(
	size: Vector3,
	frame: CFrame,
	color: Color3,
	material: Enum.Material,
	parent: Model
)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = material
	part.Parent = parent
end

local function buildQuay(tools: Tools, shore: Vector3, index: number)
	tools.addChunk(shore, 190, 1700, function(chunk, model)
		-- Facing along the shore so that +X is out to sea.
		local quay = CFrame.lookAt(shore, shore - ALONG)
		slab(
			Vector3.new(74, 15, 128),
			quay * CFrame.new(16, 0.4, 0),
			rgb(150, 148, 142),
			Enum.Material.Concrete,
			model
		)
		-- A dark edge with rubbing strips, and the rails the crane runs on.
		slab(
			Vector3.new(1.6, 2.4, 128),
			quay * CFrame.new(53.2, 6.8, 0),
			rgb(62, 64, 70),
			Enum.Material.Metal,
			model
		)
		for _, x in { 21, 47 } do
			slab(
				Vector3.new(1.2, 0.3, 124),
				quay * CFrame.new(x, QUAY_TOP + 0.1, 0),
				rgb(92, 90, 92),
				Enum.Material.Metal,
				model
			)
		end
		for step = -3, 3 do
			slab(
				Vector3.new(1.4, 7, 3.4),
				quay * CFrame.new(54, 3.4, step * 18),
				rgb(34, 35, 40),
				Enum.Material.SmoothPlastic,
				model
			)
		end
		local foot = quay * CFrame.new(34, QUAY_TOP, 0)
		local crane, craneLamps = PropPieces.PlaceLit(
			"DockCrane",
			foot * CFrame.Angles(0, -math.pi / 2, 0),
			model,
			rgb(255, 90, 70)
		)
		tools.addProp(chunk, "Tower", foot.Position, { crane, craneLamps }, 34)
		if index % 2 == 0 then
			launch("ContainerShip", quay * CFrame.new(76, 0, 59), model, 0.006, 0.34, true)
		else
			launch("Tug", quay * CFrame.new(66, 0, -26), model, 0.025, 0.9, true)
		end
		local random = Random.new(index * 71)
		for row = -2, 2 do
			for column = 0, 2 do
				if random:NextNumber() < 0.6 then
					tools.stack(
						quay * CFrame.new(-15 + column * 9.5, QUAY_TOP, row * 22),
						random:NextInteger(1, 3),
						random,
						model
					)
				end
			end
		end
	end)
end

local function buildLighthouse(tools: Tools)
	local shore = shoreline(LIGHTHOUSE_AT, 10)
	if not shore then
		return
	end
	local ground = math.max(WorldPlan.BaseHeight(shore.X, shore.Z), 1)
	local frame = CFrame.lookAt(shore, shore - SEAWARD) + Vector3.new(0, ground, 0)
	tools.addChunk(shore, 30, 2400, function(_chunk, model)
		local _, lens = PropPieces.PlaceLit("Lighthouse", frame, model, LAMP)
		lens.CanCollide = false
		-- Two shafts of light that turn with the lamp.
		local lamp = Instance.new("Part")
		lamp.Name = "Lamp"
		lamp.Transparency = 1
		lamp.Size = Vector3.one
		lamp.Anchored = true
		lamp.CanCollide = false
		lamp.CanQuery = false
		lamp.CanTouch = false
		lamp.CFrame = frame + Vector3.new(0, 66.9, 0)
		lamp.Parent = model
		for _, side in { -1, 1 } do
			local near = Instance.new("Attachment")
			near.Position = Vector3.new(side * 3, 0, 0)
			near.Parent = lamp
			local far = Instance.new("Attachment")
			far.Position = Vector3.new(side * 260, -14, 0)
			far.Parent = lamp
			local shaft = Instance.new("Beam")
			shaft.Attachment0 = near
			shaft.Attachment1 = far
			shaft.FaceCamera = true
			shaft.Width0 = 4
			shaft.Width1 = 44
			shaft.LightEmission = 0.7
			shaft.LightInfluence = 0
			shaft.Color = ColorSequence.new(LAMP)
			shaft.Transparency = NumberSequence.new(0.86, 1)
			shaft.Segments = 1
			shaft.Parent = lamp
		end
		table.insert(lamps, lamp)
	end)
end

function HarbourScene.Build(tools: Tools)
	for index, offset in QUAYS do
		local shore = shoreline(offset, 12)
		if shore then
			buildQuay(tools, shore, index)
		end
	end
	buildLighthouse(tools)

	-- Yachts at anchor in the bay between the quays, and buoys that mark the way in.
	local random = Random.new(4417)
	for _ = 1, MOORINGS do
		local shore = shoreline(random:NextNumber(-130, 150), 12)
		if shore then
			local spot = shore + SEAWARD * random:NextNumber(150, 460)
			local home = CFrame.new(spot) * CFrame.Angles(0, random:NextNumber(0, 6.28), 0)
			tools.addChunk(spot, 20, 1400, function(_chunk, model)
				launch("Yacht", home, model, 0.055, 1.1, false)
			end)
		end
	end
	for index = 0, 5 do
		local shore = shoreline(if index % 2 == 0 then -60 else 80, 12)
		if shore then
			local spot = shore + SEAWARD * (180 + (index // 2) * 130)
			tools.addChunk(spot, 10, 900, function(_chunk, model)
				launch("Buoy", CFrame.new(spot), model, 0.12, 1.6, true)
			end)
		end
	end
end

-- Moves whatever floats near the camera, and turns the lighthouse lamp.
function HarbourScene.Step(cameraPosition: Vector3)
	local now = workspace:GetServerTimeNow() % 3600
	local parts, frames = {} :: { BasePart }, {} :: { CFrame }
	swell += 1
	for index = #boats, 1, -1 do
		local boat = boats[index]
		if not boat.parts[1].Parent then
			boats[index] = boats[#boats]
			table.remove(boats)
			continue
		end
		local distance = (boat.home.Position - cameraPosition).Magnitude
		-- They rise and fall over seconds: further out every third frame is as good.
		if distance < CLOSE_RANGE or (distance < FLOAT_RANGE and (swell + index) % 3 == 0) then
			local at = now * boat.pace + boat.offset
			local moved = boat.home
				* CFrame.new(0, math.sin(at) * boat.roll * 9, 0)
				* CFrame.Angles(
					math.sin(at * 0.83 + 1) * boat.roll * 0.6,
					0,
					math.sin(at * 1.13) * boat.roll
				)
			for slot, part in boat.parts do
				table.insert(parts, part)
				table.insert(frames, moved * boat.offsets[slot])
			end
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	for index = #lamps, 1, -1 do
		local lamp = lamps[index]
		if lamp.Parent then
			lamp.CFrame = CFrame.new(lamp.Position)
				* CFrame.Angles(0, now / TURN_SECONDS * math.pi * 2, 0)
		else
			table.remove(lamps, index)
		end
	end
end

return table.freeze(HarbourScene)
