--!strict

-- The forests of the island. What grows where is worked out the same way for the trees
-- round the camera and for the woods on the hills behind them, so that one turns into the
-- other as somebody walks. The forest floor is painted by TerrainSculptor from the same map.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PropKit = require(ReplicatedStorage.Shared.World.PropKit)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local Woodland = {}

local Material = Enum.Material
local SOIL: { [Enum.Material]: boolean } = {
	[Material.Grass] = true,
	[Material.LeafyGrass] = true,
	[Material.Ground] = true,
	[Material.Snow] = true,
}
-- Firs find a hold between rocks where nothing else does.
local FIR_HOLD = 0.6
local TREE_HOLD = 0.72
local SHORE = 4
-- Nothing taller than heather grows above the treeline, and it is thin just below it.
local TREELINE, THINNING = 330, 110
-- Above every peak, and down to below every beach.
local ABOVE, DOWN = 660, Vector3.new(0, -760, 0)
local STORM_PEAK, QUARRY = WorldPlan.Lairs.StormPeak, WorldPlan.Lairs.Quarry

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }

-- Nil where the ground has not streamed in yet.
function Woodland.Ground(x: number, z: number): RaycastResult?
	return workspace:Raycast(Vector3.new(x, ABOVE, z), DOWN, params)
end

-- Above nought inside a wood, and more the deeper in.
local function depth(x: number, z: number): number
	return WorldPlan.Woods(x, z) + math.noise(x * 0.03, z * 0.03, 5.1) * 0.2
end

local function isWild(position: Vector3, margin: number): boolean
	local x, z = position.X, position.Z
	return WorldPlan.LairReach(STORM_PEAK, x, z) > STORM_PEAK.outerRadius - 40
		and WorldPlan.LairReach(QUARRY, x, z) > QUARRY.rimRadius + 36
		and not WorldPlan.WildAt(x, z, 0)
		and not WorldPlan.NestAt(x, z, 0)
		and not WorldPlan.AirbaseAt(x, z, 0)
		and not WorldPlan.OutpostAt(x, z, 14)
		and WorldPlan.IsOpenCountry(position, margin)
end

-- Nought to one: how many of the trees that could stand here do.
local function chance(hit: RaycastResult, margin: number): number
	local at = hit.Position
	local isRock = hit.Material == Material.Slate
	if
		at.Y < SHORE
		or not (SOIL[hit.Material] or isRock)
		or hit.Normal.Y < (if isRock then FIR_HOLD else TREE_HOLD)
		or not isWild(at, margin)
	then
		return 0
	end
	local line = math.clamp((TREELINE - at.Y) / THINNING, 0, 1)
	return if isRock then line * 0.45 else line
end

-- Firs high up and in some of the valleys, and broad leaves in the rest.
local function isFirs(x: number, y: number, z: number): boolean
	return y > 88 + math.noise(x * 0.01, z * 0.01, 14.4) * 40
		or math.noise(x * 0.0032, z * 0.0032, 31) > 0.08
end

export type Tree = { species: string, position: Vector3, scale: number }

-- What grows on one square of the map. Nil when none of its ground is here yet.
local ROWS = 4
function Woodland.Trees(corner: Vector2, cell: number, random: Random): { Tree }?
	local found = {} :: { Tree }
	local isHere = false
	local step = cell / ROWS
	for row = 0, ROWS - 1 do
		for column = 0, ROWS - 1 do
			local x = corner.X + (row + random:NextNumber(0.08, 0.92)) * step
			local z = corner.Y + (column + random:NextNumber(0.08, 0.92)) * step
			local roll, size, pick = random:NextNumber(), random:NextNumber(), random:NextNumber()
			local inside = depth(x, z)
			-- A few stand alone in the fields.
			local isAlone = inside < 0
			if isAlone and roll > 0.05 and roll < 0.86 and isHere then
				continue
			end
			local hit = Woodland.Ground(x, z)
			if not hit then
				continue
			end
			isHere = true
			local odds = chance(hit, 14)
			if odds == 0 then
				continue
			end
			local at = hit.Position
			if isAlone then
				if roll > 0.86 then
					table.insert(
						found,
						{ species = "Bush", position = at, scale = 0.5 + size * 0.6 }
					)
				elseif roll < 0.05 * odds then
					local species = if at.Y < 13
						then "Palm"
						elseif isFirs(x, at.Y, z) then "Pine"
						else "BroadleafWide"
					table.insert(
						found,
						{ species = species, position = at, scale = 0.7 + size * 0.4 }
					)
				end
				continue
			elseif roll > odds * (0.62 + inside * 1.4) then
				continue
			end
			local species
			if hit.Material == Material.Slate or isFirs(x, at.Y, z) then
				species = if pick < 0.4 then "PineTall" else "Pine"
			elseif math.noise(x * 0.006, z * 0.006, 53) > 0.3 and pick < 0.16 then
				species = "Maple"
			else
				species = if pick < 0.45 then "BroadleafWide" else "Broadleaf"
			end
			-- Smaller out at the edge, and near the treeline.
			local height = 0.62 + size * 0.5 + math.min(inside, 0.4) * 0.35
			table.insert(found, {
				species = species,
				position = at,
				scale = height * (0.6 + 0.4 * odds),
			})
		end
	end
	return if isHere then found else nil
end

-- The woods too far off to be trees: seven or so of them to a mesh.
local CELL = 74
local FAR_RANGE = 2300
local CHECKS = 70
local BUILDS = 6
-- How long to leave squares whose ground had not streamed in.
local UNSTREAMED_SECONDS = 0.5
local FarWoods = {}
FarWoods.__index = FarWoods

type Offset = { x: number, z: number, away: number }

function Woodland.NewFar(folder: Instance)
	local offsets = {} :: { Offset }
	local span = math.ceil(FAR_RANGE / CELL)
	for x = -span, span do
		for z = -span, span do
			local away = math.sqrt(x * x + z * z) * CELL
			if away < FAR_RANGE then
				table.insert(offsets, { x = x, z = z, away = away })
			end
		end
	end
	table.sort(offsets, function(a, b)
		return a.away < b.away
	end)
	return setmetatable({
		_folder = folder,
		_offsets = offsets,
		_index = 1,
		-- False where nothing grows.
		_cells = {} :: { [number]: MeshPart | false },
		_places = {} :: { [number]: Vector3 },
		-- What the squares are being gone through for, and how many had no ground.
		_goal = { x = 0, z = 0, near = -1, range = -1 },
		_missing = 0,
		-- Whether it changed part of the way through.
		_isMixed = false,
		-- Nothing is left to do before this, as long as the goal stays the same.
		_restsUntil = 0,
	}, FarWoods)
end

local function keyOf(x: number, z: number): number
	return (x + 4096) * 8192 + z + 4096
end

local function growWood(x: number, z: number): (MeshPart | false)?
	local random = Random.new((x + 300) * 7919 + (z + 300) * 31)
	local at = Vector2.new(x + random:NextNumber(0.3, 0.7), z + random:NextNumber(0.3, 0.7)) * CELL
	if depth(at.X, at.Y) < 0.04 then
		return false
	end
	local hit = Woodland.Ground(at.X, at.Y)
	if not hit then
		return nil
	end
	local odds = chance(hit, 44)
	if random:NextNumber() > odds then
		return false
	end
	local position = hit.Position
	local kind = if isFirs(at.X, position.Y, at.Y)
		then "WoodPine"
		elseif random:NextNumber() < 0.35 then "WoodMixed"
		else "WoodLeaf"
	local wood = PropKit.Clone(kind, random:NextNumber(0.85, 1.1) * (0.7 + 0.3 * odds))
	if not wood then
		return nil
	end
	-- Trees stand up straight however steep the hill, so those on the high side of a mesh
	-- go into it and the rest are sunk until none of them hangs in the air.
	local up = hit.Normal:Lerp(Vector3.yAxis, 0.78).Unit
	local sink = (1 - hit.Normal.Y) * 26
	local spin = random:NextNumber(0, math.pi * 2)
	local ahead = up:Cross(Vector3.new(math.cos(spin), 0, math.sin(spin))).Unit
	wood.CFrame = CFrame.lookAlong(position, ahead, up)
		* CFrame.new(0, wood.Size.Y / 2 - 1.5 - sink, 0)
	wood.CastShadow = false
	return wood
end

-- A few squares each frame, the nearest first. `near` is where real trees take over.
function FarWoods:Step(camera: Vector3, near: number, quality: number)
	local offsets = self._offsets
	local cx, cz = math.floor(camera.X / CELL), math.floor(camera.Z / CELL)
	local range = FAR_RANGE * quality
	local goal = self._goal
	if goal.x ~= cx or goal.z ~= cz or goal.near ~= near or goal.range ~= range then
		-- What has been gone through already was gone through for somewhere else, so one
		-- whole round has to follow this one.
		goal.x, goal.z, goal.near, goal.range = cx, cz, near, range
		self._restsUntil = 0
		self._isMixed = self._index > 1
	elseif os.clock() < self._restsUntil then
		return
	end
	if self._index == 1 then
		self._missing = 0
	end
	local builds = 0
	for _ = 1, CHECKS do
		local offset = offsets[self._index]
		if not offset or offset.away > range then
			self._index = 1
			self:_forget(camera, range + CELL * 3)
			if self._isMixed then
				self._isMixed = false
			else
				self._restsUntil = if self._missing > 0
					then os.clock() + UNSTREAMED_SECONDS
					else math.huge
			end
			return
		end
		self._index += 1
		local x, z = cx + offset.x, cz + offset.z
		local key = keyOf(x, z)
		local wood = self._cells[key]
		if wood == nil then
			wood = growWood(x, z)
			if wood ~= nil then
				self._cells[key] = wood
				self._places[key] = Vector3.new((x + 0.5) * CELL, 0, (z + 0.5) * CELL)
				builds += 1
			else
				self._missing += 1
			end
		end
		if wood then
			local parent = if offset.away > near then self._folder else nil
			if wood.Parent ~= parent then
				wood.Parent = parent
			end
		end
		if builds >= BUILDS then
			return
		end
	end
end

function FarWoods:_forget(camera: Vector3, range: number)
	local flat = Vector3.new(camera.X, 0, camera.Z)
	for key, place in self._places do
		if (place - flat).Magnitude > range then
			local wood = self._cells[key]
			if wood then
				wood:Destroy()
			end
			self._cells[key] = nil
			self._places[key] = nil
		end
	end
end

function FarWoods:Clear()
	for _, wood in self._cells do
		if wood then
			wood:Destroy()
		end
	end
	table.clear(self._cells)
	table.clear(self._places)
	self._index = 1
	self._isMixed = false
	self._restsUntil = 0
end

return table.freeze(Woodland)
