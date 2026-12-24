--!strict

local CollectionService = game:GetService("CollectionService")

local BroodContract = require(script.Parent.BroodContract)

local EnemyContract = {}

EnemyContract.Tag = "EnemyKaiju"
EnemyContract.SpawnTag = "EnemySpawn"
EnemyContract.RogueTeam = "Rogue"
EnemyContract.TemplateFolderName = "EnemyTemplates"
EnemyContract.RuntimeFolderName = "RuntimeEnemies"

EnemyContract.Attribute = table.freeze({
	Id = "EnemyId",
	Team = "CombatTeam",
	State = "EnemyState",
	Health = "EnemyHealth",
	MaxHealth = "EnemyMaxHealth",
	TargetUserId = "EnemyTargetUserId",
	TargetPosition = "EnemyTargetPosition",
	AttackKind = "EnemyAttackKind",
	AttackSequence = "EnemyAttackSequence",
	Enraged = "EnemyEnraged",
})

EnemyContract.State = table.freeze({
	Idle = "Idle",
	Patrolling = "Patrolling",
	Investigating = "Investigating",
	Chasing = "Chasing",
	Telegraphing = "Telegraphing",
	Recovering = "Recovering",
	Staggered = "Staggered",
	Defeated = "Defeated",
})

EnemyContract.Attack = table.freeze({
	None = "None",
	Swipe = "Swipe",
	Lunge = "Lunge",
})

-- The living enemy a part belongs to, if any. Hatchlings are a commander's enemies
-- but not the kaiju's, so they only count when asked for.
function EnemyContract.IdFromPart(part: BasePart, hatchlingsToo: boolean?): string?
	local candidate: Instance? = part
	while candidate and candidate ~= workspace do
		if
			candidate:IsA("Model")
			and (
				CollectionService:HasTag(candidate, EnemyContract.Tag)
				or (hatchlingsToo and CollectionService:HasTag(candidate, BroodContract.Tag))
			)
		then
			local id = candidate:GetAttribute(EnemyContract.Attribute.Id)
			return if type(id) == "string" and id ~= "" then id else nil
		end
		candidate = candidate.Parent
	end
	return nil
end

return table.freeze(EnemyContract)
