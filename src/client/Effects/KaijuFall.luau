--!strict

-- A kaiju going down because somebody broke its weak spot: it cries out, hits the
-- street with everything it weighs, and sits there shaking its head.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CameraShake = require(script.Parent.CameraShake)
local CombatVisuals = require(script.Parent.CombatVisuals)
local KaijuPoser = require(script.Parent.KaijuPoser)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local Sfx = require(script.Parent.Sfx)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)

local FELT_STUDS = 420

local KaijuFall = {}

function KaijuFall.Play(poser: any, character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local root = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		return
	end
	local backwards = character:GetAttribute(WeakSpotContract.FellBackAttribute) == true
	local clip: KaijuPoser.ClipName = if backwards then "FallBack" else "FallForward"
	Sfx.Roar(KaijuRoster.Of(character).id, root.Position)
	poser:Play(character, clip, function()
		local ground = root.Position - Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight, 0)
		CombatVisuals.Land(ground, humanoid.FloorMaterial == Enum.Material.Water)
		Sfx.Play("Slam", ground)
		CameraShake.AddAt(ground, 0.9, FELT_STUDS, "Floored")
	end)
end

return table.freeze(KaijuFall)
