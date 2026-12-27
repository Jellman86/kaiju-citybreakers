--!strict

-- A player looks at their kaiju from behind, straight through everything that has grown
-- on its back. On their screen alone those pieces turn to coloured glass while they are
-- in the way; everybody else, and the player from any other side, sees them whole.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)

-- What GrowthRig names everything it adds.
local GROWN = "Growth_"
local CLEAR = 0.62
-- Light shows through far more than rock does, so it has to go further.
local CLEAR_LIGHT = 0.86
local SECONDS = 0.18
-- How squarely the view has to be along the way it faces.
local BEHIND = 0.15

local OwnBack = {}

function OwnBack.Start()
	local shown = 0
	RunService:BindToRenderStep("OwnBack", Enum.RenderPriority.Last.Value, function(dt)
		local character = Players.LocalPlayer.Character
		local shell = if character then character:FindFirstChild(KaijuRoster.ShellName) else nil
		local root = if character then character.PrimaryPart else nil
		local camera = workspace.CurrentCamera
		if not shell or not root or not camera then
			shown = 0
			return
		end
		local isBehind = camera.CFrame.LookVector:Dot(root.CFrame.LookVector) > BEHIND
		shown += ((if isBehind then 1 else 0) - shown) * math.min(1, dt / SECONDS)
		for _, part in shell:GetChildren() do
			if part:IsA("BasePart") and string.sub(part.Name, 1, #GROWN) == GROWN then
				part.LocalTransparencyModifier = shown
					* (if part.Material == Enum.Material.Neon then CLEAR_LIGHT else CLEAR)
			end
		end
	end)
end

return table.freeze(OwnBack)
