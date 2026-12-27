--!strict

-- What stands in the wild places (WildLayout), drawn when somebody comes near. Its
-- lit halves are dim while a place sleeps and shine while it is awake.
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
type Lit = { part: BasePart, distance: number }

local WildScene = {}

local rgb = Color3.fromRGB
local RANGE = 1100
-- How fast the light spreads out from the middle when a place wakes.
local SPREAD_SPEED = 65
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

function WildScene.Tone(id: string): Color3
	return TONES[id] or TONES.WhisperingWood
end

local function shine(part: BasePart, tone: Color3, isAwake: boolean)
	part.Material = if isAwake then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Color = if isAwake then tone else tone:Lerp(Color3.new(0.42, 0.46, 0.46), 0.6)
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
		tools.addChunk(place.center, place.flat, RANGE, function(_chunk, model)
			local parts = {} :: { Lit }
			local tone = WildScene.Tone(place.id)
			for _, piece in WildLayout.Pieces(place) do
				if piece.lit then
					local _, glow =
						PropPieces.PlaceLit(piece.prop, piece.frame, model, tone, piece.scale)
					shine(glow, tone, awake == place.id)
					local offset = piece.frame.Position - place.center
					table.insert(parts, { part = glow, distance = offset.Magnitude })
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

-- Lights one place up from the middle outwards, and lets the last one go dim.
function WildScene.SetAwake(id: string?)
	local before = awake
	awake = id
	for _, changed in { before, id } :: { string? } do
		if not changed or before == id then
			continue
		end
		local isAwake = changed == id
		for _, light in lit[changed] or {} do
			task.delay(light.distance / SPREAD_SPEED, function()
				if light.part.Parent and (awake == changed) == isAwake then
					shine(light.part, WildScene.Tone(changed), isAwake)
				end
			end)
		end
	end
end

return table.freeze(WildScene)
