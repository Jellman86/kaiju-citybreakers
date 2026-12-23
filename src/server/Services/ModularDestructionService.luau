--!strict

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local ModularDestructibleContract = require(ReplicatedStorage.Shared.ModularDestructibleContract)

type ChunkRecord = {
	part: BasePart,
	index: number,
	isBase: boolean,
	originalColor: Color3,
	originalTransparency: number,
}

type TowerRecord = {
	id: string,
	model: Model,
	chunks: { [number]: ChunkRecord },
	baseIndices: { number },
	destroyedMask: number,
	collapsed: boolean,
	threshold: number,
}

local ModularDestructionService = {}
ModularDestructionService.__index = ModularDestructionService

function ModularDestructionService.new(
	modularEventRemote: RemoteEvent,
	onTowerCollapsed: ((towerId: string, killerPlayer: Player?) -> ())?,
	onChunkDestroyed: ((towerId: string, killerPlayer: Player?) -> ())?
)
	local self = setmetatable({}, ModularDestructionService)
	self._eventRemote = modularEventRemote
	self._onTowerCollapsed = onTowerCollapsed
	self._onChunkDestroyed = onChunkDestroyed
	self._towers = {} :: { [string]: TowerRecord }
	self._prototypeFolder = nil :: Folder?
	return self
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

	-- Positioned in an open test plot clear of existing authored blocks.
	local origin = Vector3.new(-215, 0, -210)
	local idx = 0

	local function addChunk(
		name: string,
		size: Vector3,
		offset: Vector3,
		color: Color3,
		material: Enum.Material,
		isBase: boolean
	)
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
		chunk.CollisionGroup = DestructibleContract.DamageHitboxCollisionGroup
		chunk:SetAttribute(ModularDestructibleContract.Attribute.Id, "modular_hero_tower_alpha")
		chunk:SetAttribute(ModularDestructibleContract.Attribute.ChunkIndex, idx)
		chunk:SetAttribute(ModularDestructibleContract.Attribute.IsBaseChunk, isBase)
		chunk:SetAttribute(DestructibleContract.Attribute.StructureId, "modular_hero_tower_alpha")
		chunk.Parent = tower
		CollectionService:AddTag(chunk, ModularDestructibleContract.ChunkTag)
	end

	-- 4 load-bearing ground-floor pillars/bays (indices 1..4).
	local baseColor = Color3.fromRGB(82, 96, 114)
	addChunk(
		"Base_NW",
		Vector3.new(20, 26, 20),
		Vector3.new(-11, 13, -11),
		baseColor,
		Enum.Material.Concrete,
		true
	)
	addChunk(
		"Base_NE",
		Vector3.new(20, 26, 20),
		Vector3.new(11, 13, -11),
		baseColor,
		Enum.Material.Concrete,
		true
	)
	addChunk(
		"Base_SW",
		Vector3.new(20, 26, 20),
		Vector3.new(-11, 13, 11),
		baseColor,
		Enum.Material.Concrete,
		true
	)
	addChunk(
		"Base_SE",
		Vector3.new(20, 26, 20),
		Vector3.new(11, 13, 11),
		baseColor,
		Enum.Material.Concrete,
		true
	)

	-- 4 mid-floor facade bays (indices 5..8).
	local midColor = Color3.fromRGB(108, 128, 152)
	addChunk(
		"Mid_NW",
		Vector3.new(20, 28, 20),
		Vector3.new(-11, 40, -11),
		midColor,
		Enum.Material.Glass,
		false
	)
	addChunk(
		"Mid_NE",
		Vector3.new(20, 28, 20),
		Vector3.new(11, 40, -11),
		midColor,
		Enum.Material.Glass,
		false
	)
	addChunk(
		"Mid_SW",
		Vector3.new(20, 28, 20),
		Vector3.new(-11, 40, 11),
		midColor,
		Enum.Material.Glass,
		false
	)
	addChunk(
		"Mid_SE",
		Vector3.new(20, 28, 20),
		Vector3.new(11, 40, 11),
		midColor,
		Enum.Material.Glass,
		false
	)

	-- 3 upper-floor blocks (indices 9..11).
	local topColor = Color3.fromRGB(64, 82, 102)
	addChunk(
		"Upper_W",
		Vector3.new(20, 28, 42),
		Vector3.new(-11, 68, 0),
		topColor,
		Enum.Material.SmoothPlastic,
		false
	)
	addChunk(
		"Upper_E",
		Vector3.new(20, 28, 42),
		Vector3.new(11, 68, 0),
		topColor,
		Enum.Material.SmoothPlastic,
		false
	)
	addChunk(
		"CrownCore",
		Vector3.new(28, 20, 28),
		Vector3.new(0, 92, 0),
		Color3.fromRGB(52, 70, 90),
		Enum.Material.Metal,
		false
	)

	-- 1 reinforced rooftop slab suitable for rooftop turrets (index 12).
	addChunk(
		"RoofSlab",
		Vector3.new(46, 5, 46),
		Vector3.new(0, 104.5, 0),
		Color3.fromRGB(48, 60, 74),
		Enum.Material.Concrete,
		false
	)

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
		destroyedMask = 0,
		collapsed = false,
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
				record.chunks[index] = {
					part = descendant,
					index = index,
					isBase = isBase,
					originalColor = descendant.Color,
					originalTransparency = descendant.Transparency,
				}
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
	killerPlayer: Player?
)
	if ModularDestructibleContract.IsChunkDestroyed(record.destroyedMask, chunk.index) then
		return
	end
	record.destroyedMask =
		ModularDestructibleContract.SetChunkDestroyed(record.destroyedMask, chunk.index)
	chunk.part.Transparency = 1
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
	if self._onChunkDestroyed then
		self._onChunkDestroyed(record.id, killerPlayer)
	end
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
	end
	self:_destroyChunkInternal(record, chunk, impulseDir, killerPlayer)

	if
		not record.collapsed
		and ModularDestructibleContract.ShouldCollapse(
			record.destroyedMask,
			record.baseIndices,
			record.threshold
		)
	then
		record.collapsed = true
		record.model:SetAttribute(ModularDestructibleContract.Attribute.IsCollapsed, true)
		if self._onTowerCollapsed then
			self._onTowerCollapsed(record.id, killerPlayer)
		end
		-- Staggered progressive collapse of all remaining upper chunks.
		local remaining = {} :: { ChunkRecord }
		for _, c in record.chunks do
			if not ModularDestructibleContract.IsChunkDestroyed(record.destroyedMask, c.index) then
				table.insert(remaining, c)
			end
		end
		table.sort(remaining, function(a, b)
			return a.part.Position.Y < b.part.Position.Y
		end)
		task.spawn(function()
			for _, c in remaining do
				if record.collapsed and c.part.Parent then
					self:_destroyChunkInternal(
						record,
						c,
						impulseDir * 0.4 + Vector3.new(0, -1, 0),
						killerPlayer
					)
					task.wait(0.08)
				end
			end
		end)
	end
	return true
end

function ModularDestructionService:ResetAll()
	for _, record in self._towers do
		record.destroyedMask = 0
		record.collapsed = false
		record.model:SetAttribute(ModularDestructibleContract.Attribute.DestroyedMask, 0)
		record.model:SetAttribute(ModularDestructibleContract.Attribute.IsCollapsed, false)
		for _, chunk in record.chunks do
			if chunk.part.Parent then
				chunk.part.Transparency = chunk.originalTransparency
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
