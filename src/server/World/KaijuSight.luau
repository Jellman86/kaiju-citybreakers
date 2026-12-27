--!strict

-- Whether a kaiju could see somebody from up there. Which way it looks makes no difference:
-- it can turn its head.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BeamAim = require(ReplicatedStorage.Shared.BeamAim)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)

local KaijuSight = {}

function KaijuSight.Sees(kaiju: Model, root: BasePart, character: Model, position: Vector3): boolean
	local from = BeamAim.Throat(kaiju, root)
	local params = RaycastParams.new()
	params.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { kaiju, character }
	params.IgnoreWater = true
	if workspace:Raycast(from, position - from, params) then
		return false
	end
	-- That group passes through the ground, so hills need a look of their own.
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	ground.FilterDescendantsInstances = { workspace.Terrain }
	ground.IgnoreWater = true
	return workspace:Raycast(from, position - from, ground) == nil
end

return table.freeze(KaijuSight)
