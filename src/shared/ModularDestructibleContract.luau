--!strict

-- Pure bitmask contract for hybrid modular structural-chunk destruction on
-- hero skyscrapers (6-16 anchored chunks per tower, zero idle physics cost).
local ModularDestructibleContract = {}

ModularDestructibleContract.Tag = "ModularDestructible"
ModularDestructibleContract.ChunkTag = "ModularChunk"

ModularDestructibleContract.Attribute = table.freeze({
	Id = "ModularId",
	ChunkCount = "ChunkCount",
	ChunkIndex = "ChunkIndex",
	IsBaseChunk = "IsBaseChunk",
	DestroyedMask = "DestroyedChunkMask",
	IsCollapsed = "IsCollapsed",
	CollapseThreshold = "CollapseThreshold",
})

ModularDestructibleContract.MinChunks = 6
ModularDestructibleContract.MaxChunks = 16
ModularDestructibleContract.DefaultCollapseBaseFraction = 0.5
ModularDestructibleContract.MaxClientFallingSlabs = 32

function ModularDestructibleContract.IsChunkDestroyed(mask: number, index: number): boolean
	if index < 1 or index > 30 then
		return false
	end
	return bit32.btest(mask, bit32.lshift(1, index - 1))
end

function ModularDestructibleContract.SetChunkDestroyed(mask: number, index: number): number
	if index < 1 or index > 30 then
		return mask
	end
	return bit32.bor(mask, bit32.lshift(1, index - 1))
end

function ModularDestructibleContract.CountAliveBase(mask: number, baseIndices: { number }): number
	local alive = 0
	for _, index in baseIndices do
		if not ModularDestructibleContract.IsChunkDestroyed(mask, index) then
			alive += 1
		end
	end
	return alive
end

function ModularDestructibleContract.ShouldCollapse(
	mask: number,
	baseIndices: { number },
	thresholdFraction: number
): boolean
	if #baseIndices == 0 then
		return false
	end
	local alive = ModularDestructibleContract.CountAliveBase(mask, baseIndices)
	return (alive / #baseIndices) < thresholdFraction
end

return table.freeze(ModularDestructibleContract)
