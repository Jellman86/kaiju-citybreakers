--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local KitPieces = require(ReplicatedStorage.Shared.World.KitPieces)
local ModularDestructibleContract = require(ReplicatedStorage.Shared.ModularDestructibleContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type ChunkRecord = {
	part: BasePart,
	index: number,
	tier: number,
	isBase: boolean,
	originalColor: Color3,
	originalTransparency: number,
}

type TowerRecord = {
	id: string,
	model: Model,
	chunks: { [number]: ChunkRecord },
	baseIndices: { number },
	tierIndices: { [number]: { number } },
	destroyedMask: number,
	collapsed: boolean,
	-- Coming down with the rest of its city.
	isToppling: boolean,
	collapsedRewardPaid: boolean,
	roofCollapsedNotified: boolean,
	cascadingTiers: { [number]: boolean },
	threshold: number,
}

local ModularDestructionService = {}
ModularDestructionService.__index = ModularDestructionService

function ModularDestructionService.new(
	modularEventRemote: RemoteEvent,
	onTowerCollapsed: ((towerId: string, killerPlayer: Player?) -> ())?,
	onChunkDestroyed: ((towerId: string, killerPlayer: Player?) -> ())?,
	onRoofCollapsed: ((towerId: string) -> ())?
)
	local self = setmetatable({}, ModularDestructionService)
	self._eventRemote = modularEventRemote
	self._onTowerCollapsed = onTowerCollapsed
	self._onChunkDestroyed = onChunkDestroyed
	self._onRoofCollapsed = onRoofCollapsed
	-- Whether nothing in a city can be hurt just now (CityCoreService).
	self._isClosed = function(): boolean
		return false
	end
	self._towers = {} :: { [string]: TowerRecord }
	self._prototypeFolder = nil :: Folder?
	self._resetGeneration = 0
	return self
end

local FRAME_COLOR = Color3.fromRGB(226, 224, 214)
-- Trim is parented to its chunk, so it disappears when the chunk breaks off.
local function addTrim(
	chunk: BasePart,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
)
	local part = Instance.new("Part")
	part.Name = "Trim"
	part.Size = size
	part.CFrame = chunk.CFrame * offset
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Parent = chunk
end

-- Kit panels have windows set back into the wall, so they hang clear of the chunk.
local CLADDING_GAP = 1.4

local function addKitPiece(
	chunk: BasePart,
	mesh: string,
	sheet: string?,
	offset: CFrame,
	scale: Vector3
)
	local part = KitPieces.Place(mesh, sheet, chunk.CFrame * offset, scale, FRAME_COLOR)
	part.Name = "Trim"
	part.Parent = chunk
end

-- Faces are given as outward normals. `hasLobby` puts a street floor at the foot.
local function addCladding(chunk: BasePart, faces: { Vector3 }, hasLobby: boolean)
	for _, normal in faces do
		local alongX = math.abs(normal.Z) > 0.5
		local along = if alongX then Vector3.xAxis else Vector3.zAxis
		local width = if alongX then chunk.Size.X else chunk.Size.Z
		local reach = (if alongX then chunk.Size.Z else chunk.Size.X) / 2 + CLADDING_GAP
		-- Stretch past the chunk wherever a neighbouring face turns the corner.
		local low = if table.find(faces, -along) then CLADDING_GAP else 0
		local high = if table.find(faces, along) then CLADDING_GAP else 0
		local span = width + low + high
		local foot = CFrame.new(normal * reach + along * (high - low) / 2)
			* CFrame.new(0, -chunk.Size.Y / 2, 0)
			* CFrame.Angles(0, math.atan2(normal.X, normal.Z), 0)
		local split, count = KitPieces.SplitBays(span)
		local stretch = span / (count * KitPieces.BayWidth)
		local lobby = if hasLobby then KitPieces.StreetHeight else 0
		local floors = math.max(1, math.round((chunk.Size.Y - lobby) / KitPieces.FloorHeight))
		local rise = (chunk.Size.Y - lobby) / (floors * KitPieces.FloorHeight)
		local at = -span / 2
		for _, bays in split do
			local middle = at + bays * KitPieces.BayWidth * stretch / 2
			if hasLobby then
				addKitPiece(
					chunk,
					`Street1_{bays}`,
					"Street",
					foot * CFrame.new(middle, 0, 0),
					Vector3.new(stretch, 1, 1)
				)
			end
			local level = lobby
			for _, stack in KitPieces.SplitFloors(floors, 4) do
				addKitPiece(
					chunk,
					`Glass_{bays}x{stack}`,
					"Glass",
					foot * CFrame.new(middle, level, 0),
					Vector3.new(stretch, rise, 1)
				)
				level += stack * KitPieces.FloorHeight * rise
			end
			at += bays * KitPieces.BayWidth * stretch
		end
	end
end

local function setTrimVisible(chunk: BasePart, visible: boolean)
	for _, child in chunk:GetChildren() do
		if child:IsA("BasePart") then
			child.Transparency = if visible then 0 else 1
		end
	end
end

function ModularDestructionService:_buildPrototypeSkyscraper(): Model
	local existing = workspace:FindFirstChild("ModularPrototypeTowers")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "ModularPrototypeTowers"
	folder.Parent = workspace
	self._prototypeFolder = folder

	local tower = Instance.new("Model")
	tower.Name = "ModularHeroTower_Alpha"
	tower:SetAttribute(ModularDestructibleContract.Attribute.Id, "modular_hero_tower_alpha")
	tower:SetAttribute(
		ModularDestructibleContract.Attribute.CollapseThreshold,
		ModularDestructibleContract.DefaultCollapseBaseFraction
	)
	tower:SetAttribute(ModularDestructibleContract.Attribute.DestroyedMask, 0)
	tower:SetAttribute(ModularDestructibleContract.Attribute.IsCollapsed, false)
	tower.Parent = folder
	CollectionService:AddTag(tower, ModularDestructibleContract.Tag)

	-- The island reserves a downtown block; the feel lab uses an open plot.
	local origin = if Config.World.LivingIsland
		then WorldPlan.Get().heroTower.Position
		else Vector3.new(-215, 0, -210)
	local idx = 0

	local function addChunk(
		name: string,
		size: Vector3,
		offset: Vector3,
		color: Color3,
		material: Enum.Material,
		tier: number
	): BasePart
		idx += 1
		local chunk = Instance.new("Part")
		chunk.Name = name
		chunk.Size = size
		chunk.CFrame = CFrame.new(origin + offset)
		chunk.Color = color
		chunk.Material = material
		chunk.Anchored = true
		chunk.CanCollide = true
		chunk.CanTouch = false
		chunk.CanQuery = true
		chunk.CollisionGroup = "ModularChunk"
		chunk:SetAttribute(ModularDestructibleContract.Attribute.Id, "modular_hero_tower_alpha")
		chunk:SetAttribute(ModularDestructibleContract.Attribute.ChunkIndex, idx)
		chunk:SetAttribute(ModularDestructibleContract.Attribute.IsBaseChunk, tier == 1)
		chunk:SetAttribute("StructuralTier", tier)
		chunk:SetAttribute(DestructibleContract.Attribute.StructureId, "modular_hero_tower_alpha")
		chunk.Parent = tower
		CollectionService:AddTag(chunk, ModularDestructibleContract.ChunkTag)
		return chunk
	end

	-- Tier 1: 4 load-bearing ground-floor pillars/bays (indices 1..4).
	local baseColor = Color3.fromRGB(46, 60, 82)
	addChunk(
		"Base_NW",
		Vector3.new(20, 26, 20),
		Vector3.new(-11, 13, -11),
		baseColor,
		Enum.Material.Concrete,
		1
	)
	addChunk(
		"Base_NE",
		Vector3.new(20, 26, 20),
		Vector3.new(11, 13, -11),
		baseColor,
		Enum.Material.Concrete,
		1
	)
	addChunk(
		"Base_SW",
		Vector3.new(20, 26, 20),
		Vector3.new(-11, 13, 11),
		baseColor,
		Enum.Material.Concrete,
		1
	)
	addChunk(
		"Base_SE",
		Vector3.new(20, 26, 20),
		Vector3.new(11, 13, 11),
		baseColor,
		Enum.Material.Concrete,
		1
	)

	-- Tier 2: 4 mid-floor facade bays (indices 5..8).
	local midColor = FRAME_COLOR
	addChunk(
		"Mid_NW",
		Vector3.new(20, 28, 20),
		Vector3.new(-11, 40, -11),
		midColor,
		Enum.Material.Concrete,
		2
	)
	addChunk(
		"Mid_NE",
		Vector3.new(20, 28, 20),
		Vector3.new(11, 40, -11),
		midColor,
		Enum.Material.Concrete,
		2
	)
	addChunk(
		"Mid_SW",
		Vector3.new(20, 28, 20),
		Vector3.new(-11, 40, 11),
		midColor,
		Enum.Material.Concrete,
		2
	)
	addChunk(
		"Mid_SE",
		Vector3.new(20, 28, 20),
		Vector3.new(11, 40, 11),
		midColor,
		Enum.Material.Concrete,
		2
	)

	-- Tier 3: 2 upper-floor structural wings (indices 9..10).
	local topColor = FRAME_COLOR
	addChunk(
		"Upper_W",
		Vector3.new(20, 28, 42),
		Vector3.new(-11, 68, 0),
		topColor,
		Enum.Material.Concrete,
		3
	)
	addChunk(
		"Upper_E",
		Vector3.new(20, 28, 42),
		Vector3.new(11, 68, 0),
		topColor,
		Enum.Material.Concrete,
		3
	)

	-- Tier 4 & 5: Crown core and reinforced rooftop slab (indices 11..12).
	addChunk(
		"CrownCore",
		Vector3.new(28, 20, 28),
		Vector3.new(0, 92, 0),
		FRAME_COLOR,
		Enum.Material.Metal,
		4
	)
	addChunk(
		"RoofSlab",
		Vector3.new(34, 5, 34),
		Vector3.new(0, 104.5, 0),
		Color3.fromRGB(48, 60, 74),
		Enum.Material.Concrete,
		5
	)

	for _, chunk in tower:GetChildren() do
		if not chunk:IsA("BasePart") then
			continue
		end
		local offset = chunk.Position - origin
		local tier = chunk:GetAttribute("StructuralTier")
		local faces = {} :: { Vector3 }
		-- Only outward faces are ever seen until a neighbour is gone.
		if math.abs(offset.X) > 1 then
			table.insert(faces, Vector3.new(math.sign(offset.X), 0, 0))
		end
		if math.abs(offset.Z) > 1 then
			table.insert(faces, Vector3.new(0, 0, math.sign(offset.Z)))
		end
		if tier == 3 then
			table.insert(faces, Vector3.zAxis)
			table.insert(faces, -Vector3.zAxis)
		elseif tier == 4 then
			faces = { Vector3.xAxis, -Vector3.xAxis, Vector3.zAxis, -Vector3.zAxis }
		end
		if tier ~= 5 then
			addCladding(chunk, faces, tier == 1)
			-- A belt course hides the joint between one tier and the next.
			addTrim(
				chunk,
				Vector3.new(chunk.Size.X + 4, 1.6, chunk.Size.Z + 4),
				CFrame.new(0, chunk.Size.Y / 2 - 0.4, 0),
				if tier == 1 then Color3.fromRGB(46, 60, 82) else FRAME_COLOR,
				Enum.Material.Concrete
			)
		else
			local top = CFrame.new(0, chunk.Size.Y / 2, 0)
			local across = Vector3.new(chunk.Size.X / 40, 1, chunk.Size.Z / 40)
			addKitPiece(chunk, "RingFin", "Trim", top, across)
			addKitPiece(chunk, "Deck", "Roof", top * CFrame.new(0, 0.5, 0), across)
			addKitPiece(chunk, "StairHead", nil, top * CFrame.new(-6, 0.5, 6), Vector3.one)
			addKitPiece(chunk, "Mast", nil, top * CFrame.new(9, 0.5, -7), Vector3.one)
		end
	end

	tower:SetAttribute(ModularDestructibleContract.Attribute.ChunkCount, idx)
	return tower
end

function ModularDestructionService:_registerTower(model: Model)
	local id = model:GetAttribute(ModularDestructibleContract.Attribute.Id)
	if type(id) ~= "string" or id == "" or self._towers[id] then
		return
	end
	local threshold = model:GetAttribute(ModularDestructibleContract.Attribute.CollapseThreshold)
	local record: TowerRecord = {
		id = id,
		model = model,
		chunks = {},
		baseIndices = {},
		tierIndices = {},
		destroyedMask = 0,
		collapsed = false,
		isToppling = false,
		collapsedRewardPaid = false,
		roofCollapsedNotified = false,
		cascadingTiers = {},
		threshold = if type(threshold) == "number"
			then threshold
			else ModularDestructibleContract.DefaultCollapseBaseFraction,
	}
	for _, descendant in model:GetDescendants() do
		if
			descendant:IsA("BasePart")
			and CollectionService:HasTag(descendant, ModularDestructibleContract.ChunkTag)
		then
			local index = descendant:GetAttribute(ModularDestructibleContract.Attribute.ChunkIndex)
			if
				type(index) == "number"
				and index >= 1
				and index <= ModularDestructibleContract.MaxChunks
			then
				local isBase = descendant:GetAttribute(
					ModularDestructibleContract.Attribute.IsBaseChunk
				) == true
				local tierAttr = descendant:GetAttribute("StructuralTier")
				local tier = if type(tierAttr) == "number" then tierAttr elseif isBase then 1 else 2
				record.chunks[index] = {
					part = descendant,
					index = index,
					tier = tier,
					isBase = isBase,
					originalColor = descendant.Color,
					originalTransparency = descendant.Transparency,
				}
				if not record.tierIndices[tier] then
					record.tierIndices[tier] = {}
				end
				table.insert(record.tierIndices[tier], index)
				if isBase then
					table.insert(record.baseIndices, index)
				end
			end
		end
	end
	self._towers[id] = record
end

function ModularDestructionService:_destroyChunkInternal(
	record: TowerRecord,
	chunk: ChunkRecord,
	impulseDir: Vector3,
	killerPlayer: Player?,
	isCascade: boolean
)
	if ModularDestructibleContract.IsChunkDestroyed(record.destroyedMask, chunk.index) then
		return
	end
	record.destroyedMask =
		ModularDestructibleContract.SetChunkDestroyed(record.destroyedMask, chunk.index)
	chunk.part.Transparency = 1
	setTrimVisible(chunk.part, false)
	chunk.part.CanCollide = false
	chunk.part.CanQuery = false
	record.model:SetAttribute(
		ModularDestructibleContract.Attribute.DestroyedMask,
		record.destroyedMask
	)
	self._eventRemote:FireAllClients({
		towerId = record.id,
		chunkIndex = chunk.index,
		position = chunk.part.Position,
		size = chunk.part.Size,
		color = chunk.originalColor,
		material = chunk.part.Material.Name,
		impulse = impulseDir,
	})
	-- Only pay chunk Bio-Energy for direct Kaiju strikes, never cascaded
	-- slabs, so one tower cannot farm 165+ Bio-Energy.
	if not isCascade and self._onChunkDestroyed then
		self._onChunkDestroyed(record.id, killerPlayer)
	end
end

function ModularDestructionService:SetClosedProvider(isClosed: () -> boolean)
	self._isClosed = isClosed
end

function ModularDestructionService:DamageChunk(
	chunkPart: BasePart,
	impulseDir: Vector3,
	killerPlayer: Player?
): boolean
	local id = chunkPart:GetAttribute(ModularDestructibleContract.Attribute.Id)
	local index = chunkPart:GetAttribute(ModularDestructibleContract.Attribute.ChunkIndex)
	if type(id) ~= "string" or type(index) ~= "number" then
		return false
	end
	local record = self._towers[id]
	local chunk = record and record.chunks[index]
	if not record or not chunk or record.collapsed then
		return false
	end
	if ModularDestructibleContract.IsChunkDestroyed(record.destroyedMask, index) then
		return false
	elseif self._isClosed() then
		-- It stands in a city, and the kaiju is too weak for one yet.
		return false
	end
	self:_destroyChunkInternal(record, chunk, impulseDir, killerPlayer, false)

	-- Collapse unsupported tiers above any tier losing more than 50% of its
	-- chunks so upper floors or rooftop slabs never float in mid-air.
	local tierIndices = record.tierIndices[chunk.tier]
	local collapseFromTier: number? = nil
	if
		ModularDestructibleContract.ShouldCollapse(
			record.destroyedMask,
			record.baseIndices,
			record.threshold
		)
	then
		collapseFromTier = 1
	elseif
		tierIndices
		and #tierIndices > 0
		and ModularDestructibleContract.ShouldCollapse(
			record.destroyedMask,
			tierIndices,
			record.threshold
		)
	then
		collapseFromTier = chunk.tier
	end

	if collapseFromTier ~= nil then
		if collapseFromTier == 1 and not record.collapsed then
			record.collapsed = true
			record.model:SetAttribute(ModularDestructibleContract.Attribute.IsCollapsed, true)
			if not record.collapsedRewardPaid then
				record.collapsedRewardPaid = true
				if self._onTowerCollapsed then
					self._onTowerCollapsed(record.id, killerPlayer)
				end
			end
		end
		if not record.roofCollapsedNotified then
			record.roofCollapsedNotified = true
			if self._onRoofCollapsed then
				self._onRoofCollapsed(record.id)
			end
		end
		if record.cascadingTiers[collapseFromTier] then
			return true
		end
		record.cascadingTiers[collapseFromTier] = true
		local gen = self._resetGeneration
		local remaining = {} :: { ChunkRecord }
		for _, c in record.chunks do
			if
				c.tier >= collapseFromTier
				and not ModularDestructibleContract.IsChunkDestroyed(record.destroyedMask, c.index)
			then
				table.insert(remaining, c)
			end
		end
		table.sort(remaining, function(a, b)
			return a.part.Position.Y < b.part.Position.Y
		end)
		task.spawn(function()
			for _, c in remaining do
				if self._resetGeneration ~= gen or not c.part.Parent then
					return
				end
				self:_destroyChunkInternal(
					record,
					c,
					impulseDir * 0.4 + Vector3.new(0, -1, 0),
					killerPlayer,
					true
				)
				task.wait(0.08)
			end
		end)
	end
	return true
end

-- Brings down every tower standing here, and nobody's doing.
function ModularDestructionService:ToppleNear(center: Vector3, radius: number)
	for _, record in self._towers do
		local offset = (record.model:GetPivot().Position - center) * Vector3.new(1, 0, 1)
		if offset.Magnitude < radius then
			for _, index in record.baseIndices do
				local chunk = record.chunks[index]
				if chunk and not record.collapsed then
					record.isToppling = true
					self:DamageChunk(chunk.part, Vector3.yAxis, nil)
				end
			end
		end
	end
end

function ModularDestructionService:PlaceOf(towerId: string): Vector3?
	local record = self._towers[towerId]
	return if record then record.model:GetPivot().Position else nil
end

-- Whether this tower came down with its city, and so feeds nobody.
function ModularDestructionService:IsToppling(towerId: string): boolean
	for _, record in self._towers do
		if record.id == towerId then
			return record.isToppling
		end
	end
	return false
end

function ModularDestructionService:ResetAll()
	self._resetGeneration += 1
	for _, record in self._towers do
		record.destroyedMask = 0
		record.collapsed = false
		record.isToppling = false
		record.collapsedRewardPaid = false
		record.roofCollapsedNotified = false
		table.clear(record.cascadingTiers)
		record.model:SetAttribute(ModularDestructibleContract.Attribute.DestroyedMask, 0)
		record.model:SetAttribute(ModularDestructibleContract.Attribute.IsCollapsed, false)
		for _, chunk in record.chunks do
			if chunk.part.Parent then
				chunk.part.Transparency = chunk.originalTransparency
				setTrimVisible(chunk.part, true)
				chunk.part.CanCollide = true
				chunk.part.CanQuery = true
			end
		end
	end
end

function ModularDestructionService:Start()
	local prototype = self:_buildPrototypeSkyscraper()
	self:_registerTower(prototype)
	for _, tagged in CollectionService:GetTagged(ModularDestructibleContract.Tag) do
		if tagged:IsA("Model") then
			self:_registerTower(tagged)
		end
	end
end

function ModularDestructionService:Stop()
	table.clear(self._towers)
	if self._prototypeFolder then
		self._prototypeFolder:Destroy()
		self._prototypeFolder = nil
	end
end

return ModularDestructionService
