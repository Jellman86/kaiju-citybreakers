--!strict

-- What stands in the wild places (WildLayout), drawn when somebody comes near. Its
-- lit halves only glow while a place sleeps and shine while it is awake.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local WildLayout = require(ReplicatedStorage.Shared.World.WildLayout)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

export type Tools = {
	addChunk: (
		center: Vector3,
		reach: number,
		range: number,
		build: (chunk: any, model: Model) -> ()
	) -> (),
	plantTree: (
		chunk: any,
		model: Model,
		species: string,
		position: Vector3,
		random: Random,
		scale: number
	) -> (),
}
type Trees = { count: number, near: number, far: number, species: { string }, scale: number }
type Lit = {
	part: BasePart,
	distance: number,
	-- How far out it stands, and how far round, each from 0 to 1.
	out: number,
	round: number,
	on: boolean,
	tone: Color3,
}

local WildScene = {}

local rgb = Color3.fromRGB
local RANGE = 1100
-- How fast the light spreads out from the middle when a place wakes.
local SPREAD_SPEED = 65
-- How much of its light a place keeps while nothing is going on there.
local ASLEEP = 0.6
-- What a light goes down to. Only darker, violet would turn blue and yellow green.
local DULL, DULLEST = rgb(58, 56, 62), 0.62
local TONES: { [string]: Color3 } = table.freeze({
	-- Deeper than they look: Neon washes a pale colour out to white.
	WhisperingWood = rgb(46, 206, 70),
	MirrorLake = rgb(20, 150, 222),
	OldStones = rgb(126, 66, 246),
	CoralGardens = rgb(240, 52, 128),
	SunkenFleet = rgb(16, 190, 150),
	JellyGarden = rgb(196, 48, 236),
	CrystalGarden = rgb(32, 196, 236),
	FallenStar = rgb(120, 255, 60),
	LostLanders = rgb(255, 150, 20),
	CrashedPlane = rgb(255, 150, 24),
	-- One old lamp that has nearly gone out.
	OldGuardian = rgb(236, 138, 26),
	SunkenTemple = rgb(20, 214, 158),
	GiantBones = rgb(28, 170, 214),
	AlienWreck = rgb(142, 46, 246),
	AlienNest = rgb(96, 236, 44),
})
-- Things that keep their own colour wherever they stand.
local OWN_TONES: { [string]: Color3 } = table.freeze({
	SleeperPod = rgb(168, 66, 250),
	SleeperPodOpen = rgb(168, 66, 250),
	AlienConsole = rgb(26, 176, 250),
	AlienLamp = rgb(240, 56, 200),
	AlienEggs = rgb(255, 118, 24),
	CampFire = rgb(255, 116, 20),
	CampLantern = rgb(255, 172, 44),
	GuardianHeart = rgb(255, 146, 24),
	GlowShrooms = rgb(24, 220, 170),
	OldDiver = rgb(255, 176, 24),
})
-- Where one colour is not enough: round the middle, from the landmark clockwise.
local PRISMS: { [string]: { Color3 } } = table.freeze({
	CrystalGarden = {
		rgb(32, 196, 236),
		rgb(240, 44, 140),
		rgb(255, 140, 20),
		rgb(70, 110, 250),
		rgb(24, 226, 130),
		rgb(150, 54, 246),
	},
	JellyGarden = {
		rgb(196, 48, 236),
		rgb(244, 50, 130),
		rgb(255, 120, 60),
		rgb(60, 110, 250),
		rgb(20, 206, 226),
		rgb(130, 60, 250),
	},
})
-- What can be stood in, or needs to be seen in the dark: a light in the middle of it.
local LAMPS: { [string]: { at: Vector3, range: number, brightness: number } } = table.freeze({
	WreckHeart = { at = Vector3.new(0, 24, 0), range = 52, brightness = 2.2 },
	OldGuardian = { at = Vector3.new(0, 92, -40), range = 40, brightness = 1 },
	ColossusHead = { at = Vector3.new(0, 34, -44), range = 36, brightness = 1.2 },
	WreckPod = { at = Vector3.new(0, 6, 0), range = 14, brightness = 1.2 },
	-- In front of the sleeper, so there is a face to find.
	SleeperPod = { at = Vector3.new(0, 9, -3), range = 16, brightness = 1.8 },
	SleeperPodOpen = { at = Vector3.new(0, 8.8, 0), range = 16, brightness = 1.6 },
	AlienConsole = { at = Vector3.new(0, 10, -1), range = 20, brightness = 2 },
	AlienLamp = { at = Vector3.new(0, 9.4, -4.4), range = 18, brightness = 1.8 },
	AlienEggs = { at = Vector3.new(0, 3.5, -4), range = 13, brightness = 1.6 },
	CampFire = { at = Vector3.new(0, 4, 0), range = 30, brightness = 2.4 },
	CampLantern = { at = Vector3.new(0.1, 7, -1.75), range = 20, brightness = 1.6 },
	GuardianHeart = { at = Vector3.new(0.2, 3, -4), range = 24, brightness = 2 },
	TempleFire = { at = Vector3.new(0, 11, 0), range = 26, brightness = 1.6 },
	TempleStatue = { at = Vector3.new(0.9, 11, -4), range = 24, brightness = 1.8 },
	GlowShrooms = { at = Vector3.new(0.5, 5, 0.3), range = 12, brightness = 1.4 },
	OldDiver = { at = Vector3.new(0, 4, -4), range = 14, brightness = 1.6 },
})
-- A kaiju flattens these like any others; they are only the edge of the place.
local TREES: { [string]: Trees } = {
	WhisperingWood = {
		count = 96,
		near = 122,
		far = 262,
		species = { "Broadleaf", "Pine", "BroadleafWide", "PineTall", "Maple" },
		scale = 1,
	},
	-- It took the tops off a good many on its way down.
	CrashedPlane = {
		count = 74,
		near = 150,
		far = 290,
		species = { "Pine", "PineTall", "Broadleaf", "Pine", "BroadleafWide" },
		scale = 1,
	},
	OldGuardian = {
		count = 60,
		near = 176,
		far = 300,
		species = { "Broadleaf", "BroadleafWide", "Maple", "Pine" },
		scale = 0.95,
	},
	MirrorLake = {
		count = 26,
		near = 76,
		far = 150,
		species = { "BroadleafWide", "Pine", "Broadleaf" },
		scale = 0.8,
	},
}

local lit = {} :: { [string]: { Lit } }
local awake = nil :: string?
-- Where a treasure still waits: these are lit for as long as it does.
local shining = {} :: { [string]: boolean }

local function isLit(id: string): boolean
	return awake == id or shining[id] == true
end

function WildScene.Tone(id: string): Color3
	return TONES[id] or TONES.WhisperingWood
end

-- The colour of whatever stands this far round (0 to 1) in a place.
local function toneAt(id: string, round: number): Color3
	local prism = PRISMS[id]
	return if prism
		then prism[math.floor(round * #prism + 0.5) % #prism + 1]
		else WildScene.Tone(id)
end

local function shine(light: Lit, level: number)
	local tone = light.tone
	light.part.Color = tone:Lerp(DULL, DULLEST):Lerp(tone, level * (if light.on then 1 else ASLEEP))
end

local function plantTrees(tools: Tools, place: WorldPlan.WildPlace, trees: Trees)
	tools.addChunk(place.center, trees.far, RANGE - 200, function(chunk, model)
		local random = Random.new(17)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { workspace.Terrain }
		local found = false
		for index = 1, trees.count do
			local angle = random:NextNumber(0, math.pi * 2)
			local away = math.sqrt(random:NextNumber(trees.near ^ 2, trees.far ^ 2))
			local at = place.center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * away
			local hit =
				workspace:Raycast(Vector3.new(at.X, 660, at.Z), Vector3.new(0, -760, 0), params)
			if not hit then
				continue
			end
			found = true
			if hit.Position.Y > 3 and hit.Normal.Y > 0.72 then
				tools.plantTree(
					chunk,
					model,
					trees.species[index % #trees.species + 1],
					hit.Position,
					random,
					trees.scale
				)
			end
		end
		-- Terrain may still be streaming in; try again shortly.
		if not found then
			chunk.model = nil
			model:Destroy()
		end
	end)
end

function WildScene.Plan(tools: Tools)
	for _, place in WorldPlan.WildPlaces do
		-- Some of the finds stand as tall as a tower.
		local range = if place.prize then RANGE * 1.5 else RANGE
		tools.addChunk(place.center, place.flat, range, function(_chunk, model)
			local parts = {} :: { Lit }
			local placeTone = WildScene.Tone(place.id)
			for _, piece in WildLayout.Pieces(place) do
				if piece.lit then
					local own = OWN_TONES[piece.prop]
					local tone = own or placeTone
					local _, glow =
						PropPieces.PlaceLit(piece.prop, piece.frame, model, tone, piece.scale)
					glow.Material = Enum.Material.Neon
					local lamp = LAMPS[piece.prop]
					if lamp then
						local socket = Instance.new("Attachment")
						local light = Instance.new("PointLight")
						light.Color = tone
						light.Range = math.min(60, lamp.range * piece.scale)
						light.Brightness = lamp.brightness
						light.Parent = socket
						socket.Parent = glow
						socket.WorldPosition = piece.frame:PointToWorldSpace(lamp.at * piece.scale)
					end
					local offset = WildLayout.Frame(place):PointToObjectSpace(piece.frame.Position)
					local light: Lit = {
						part = glow,
						distance = offset.Magnitude,
						out = math.clamp(offset.Magnitude / place.flat, 0, 1),
						round = math.atan2(offset.X, -offset.Z) / math.pi / 2 % 1,
						on = isLit(place.id),
						tone = tone,
					}
					light.tone = own or toneAt(place.id, light.round)
					shine(light, 1)
					table.insert(parts, light)
				else
					PropPieces.Place(piece.prop, piece.frame, model, piece.scale)
				end
			end
			lit[place.id] = parts
			model.Destroying:Once(function()
				if lit[place.id] == parts then
					lit[place.id] = nil
				end
			end)
		end)
		local trees = TREES[place.id]
		if trees then
			plantTrees(tools, place, trees)
		end
	end
end

local function spread(id: string)
	local on = isLit(id)
	for _, light in lit[id] or {} do
		task.delay(light.distance / SPREAD_SPEED, function()
			if light.part.Parent and isLit(id) == on then
				light.on = on
				shine(light, 1)
			end
		end)
	end
end

-- How bright each lit thing in a place is just now, from 0 to 1, by where it stands.
function WildScene.Shimmer(id: string, levelAt: (out: number, round: number) -> number)
	for _, light in lit[id] or {} do
		shine(light, levelAt(light.out, light.round))
	end
end

-- Lights one place up from the middle outwards, and lets the last one go dim.
function WildScene.SetAwake(id: string?)
	local before = awake
	if before == id then
		return
	end
	awake = id
	for _, changed in { before, id } :: { string? } do
		if changed then
			spread(changed)
		end
	end
end

-- The same for a place where a treasure waits, for as long as it is there.
function WildScene.SetShining(id: string, on: boolean)
	if (shining[id] == true) ~= on then
		shining[id] = on
		spread(id)
	end
end

return table.freeze(WildScene)
