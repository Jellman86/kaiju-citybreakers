--!strict

-- The pack on a commander's back. Clients light it (JetpackController).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JetpackRules = require(ReplicatedStorage.Shared.JetpackRules)

local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)

local JetpackModel = {}

local GLOW = Color3.fromRGB(62, 214, 200)
-- Where the two nozzles end, out from the middle of the back.
local NOZZLE = Vector3.new(0.62, -1.12, 0.42)

function JetpackModel.Wear(character: Model)
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if
		not torso
		or not torso:IsA("BasePart")
		or character:FindFirstChild(JetpackRules.PackName)
	then
		return
	end
	local pack = Instance.new("Model")
	pack.Name = JetpackRules.PackName
	local back = torso.CFrame * CFrame.new(0, 0, torso.Size.Z / 2)
	local body, lights = PropPieces.PlaceLit("Jetpack", back, pack, GLOW)
	for _, part in { body, lights } do
		part.Anchored = false
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = torso
		weld.Part1 = part
		weld.Parent = part
	end
	for _, side in { -1, 1 } do
		local flame = Instance.new("Attachment")
		flame.Name = JetpackRules.NozzleName
		flame.Parent = body
		-- Its up axis is the way the flame goes. A world position needs a parent.
		flame.WorldCFrame = back
			* CFrame.new(side * NOZZLE.X, NOZZLE.Y, NOZZLE.Z)
			* CFrame.Angles(math.pi, 0, 0)
	end
	pack.Parent = character
end

return table.freeze(JetpackModel)
