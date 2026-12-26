--!strict

-- An animation says how far the hips rise and fall in studs of an ordinary character.
-- On one that has been scaled up Roblox makes that bigger twice over, once for how high
-- its hips are and once for its scale: on a kaiju ten times the size, standing still put
-- it up to its shins in the ground and walking threw it up and down by its own height
-- in people. This takes the second one away again. It has to run wherever the body is
-- moved: here for how it looks, and on the server for where its weak spots are.
local RunService = game:GetService("RunService")

local KaijuLocator = require(script.Parent.KaijuLocator)

local HipSway = {}

-- Nothing Roblox plays moves the hips of an ordinary character this far, so more than
-- that was made bigger twice. If Roblox ever puts it right, nothing here happens.
local FARTHEST = 0.5

function HipSway.Start(): RBXScriptConnection
	local body: Model? = nil
	local hips: AnimationConstraint? = nil
	local isTwice = false
	local put = CFrame.identity
	-- After the animations of this frame, and before anything is moved by them.
	return RunService.PreSimulation:Connect(function()
		local character = KaijuLocator.Character()
		if character ~= body then
			body, hips, isTwice = character, nil, false
		end
		if not character then
			return
		end
		local joint = hips
		if not joint or not joint.Parent then
			local pelvis = character:FindFirstChild("LowerTorso")
			local found = pelvis and pelvis:FindFirstChild("Root")
			if not found or not found:IsA("AnimationConstraint") then
				return
			end
			joint = found
			hips = found
		end
		local scale = character:GetScale()
		if scale <= 1 then
			return
		end
		local current = (joint :: AnimationConstraint).Transform
		-- Far away it is not animated every frame, and then this is still in place.
		if current == put then
			return
		end
		isTwice = isTwice or current.Position.Magnitude > FARTHEST * scale
		if isTwice then
			put = current.Rotation + current.Position / scale;
			(joint :: AnimationConstraint).Transform = put
		end
	end)
end

return table.freeze(HipSway)
