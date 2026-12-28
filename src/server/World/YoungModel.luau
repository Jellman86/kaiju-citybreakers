--!strict

-- The plain part the server moves about for one of the kaiju's young. Bullets meet it, and
-- clients draw the creature over it (HatchlingController).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)

local YoungModel = {}

export type Young = {
	id: string,
	mob: BroodContract.Mob,
	-- The kaiju it takes after, and how often that one had evolved.
	kindId: string,
	growth: number,
	health: number,
	-- Where its feet are.
	at: CFrame,
	parent: Instance,
	attributes: { [string]: any }?,
}

function YoungModel.New(young: Young): (Model, Part)
	local mob = young.mob
	local size = mob.size * BroodContract.SizeAt(mob, young.growth)
	local model = Instance.new("Model")
	model.Name = mob.name
	local root = Instance.new("Part")
	root.Name = "Body"
	root.Size = size
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CastShadow = false
	root.CollisionGroup = DestructibleContract.DamageHitboxCollisionGroup
	root.CFrame = young.at + Vector3.new(0, size.Y / 2, 0)
	root.Parent = model
	model.PrimaryPart = root
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute(EnemyContract.Attribute.Id, young.id)
	model:SetAttribute(EnemyContract.Attribute.Health, young.health)
	model:SetAttribute(EnemyContract.Attribute.MaxHealth, young.health)
	model:SetAttribute(BroodContract.MobAttribute, mob.id)
	model:SetAttribute(KaijuRoster.CharacterAttribute, young.kindId)
	model:SetAttribute(BroodContract.BiteAttribute, 0)
	model:SetAttribute(BroodContract.GrowthAttribute, young.growth)
	if young.attributes then
		for name, value in young.attributes do
			model:SetAttribute(name, value)
		end
	end
	CollectionService:AddTag(model, BroodContract.Tag)
	model.Parent = young.parent
	return model, root
end

-- It is gone, and clients see why for a moment.
function YoungModel.Remove(model: Model, how: "Defeated" | "Burst" | "Gone")
	CollectionService:RemoveTag(model, BroodContract.Tag)
	model:SetAttribute(BroodContract.StateAttribute, how)
	if model.PrimaryPart then
		model.PrimaryPart.CanQuery = false
	end
	task.delay(1, model.Destroy, model)
end

return table.freeze(YoungModel)
