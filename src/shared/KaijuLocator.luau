--!strict

-- Finds the kaiju without assuming a player is driving it. When every player
-- chooses to defend, the server runs Brontide as a tagged model instead.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local PlayerRole = require(script.Parent.PlayerRole)

local KaijuLocator = {}

KaijuLocator.Tag = "AiKaiju"
-- Roblox never issues user id 0, so effects can name the computer with it.
KaijuLocator.AiUserId = 0
-- On the computer kaiju's Humanoid: how much faster than a walk it is moving.
KaijuLocator.PaceAttribute = "HuntPace"
-- On a commander it has turned on from far away: the server time it will fire at
-- the place they were standing in.
KaijuLocator.CalledOutAttribute = "KaijuFiresAt"

-- The computer-run kaiju, if one is standing in the world.
function KaijuLocator.Ai(): (Model?, Humanoid?, BasePart?)
	for _, model in CollectionService:GetTagged(KaijuLocator.Tag) do
		if model:IsA("Model") and model:IsDescendantOf(workspace) then
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			local root = model:FindFirstChild("HumanoidRootPart")
			if humanoid and root and root:IsA("BasePart") then
				return model, humanoid, root
			end
		end
	end
	return nil, nil, nil
end

-- Resolves something that was hit to the living computer-run kaiju.
function KaijuLocator.AiFromPart(part: Instance): (Model?, Humanoid?)
	local model, humanoid = KaijuLocator.Ai()
	if model and humanoid and humanoid.Health > 0 and part:IsDescendantOf(model) then
		return model, humanoid
	end
	return nil, nil
end

-- The current kaiju's body, whoever drives it.
function KaijuLocator.Character(): Model?
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsKaiju(player) and player.Character then
			return player.Character
		end
	end
	return (KaijuLocator.Ai())
end

return table.freeze(KaijuLocator)
