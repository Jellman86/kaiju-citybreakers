--!strict

-- Rules that apply whenever the player is operating something: no jumping out
-- of the seat by accident, no walking away from a gun, and no world prompts
-- firing from the same key that leaves the seat.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local ControlMode = require(script.Parent.Parent.ControlMode)

local player = Players.LocalPlayer

local SeatController = {}

local controls: any = nil

local function getControls(): any
	if controls then
		return controls
	end
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(function()
			return (require :: any)(module):GetControls()
		end)
		if ok then
			controls = result
		end
	end
	return controls
end

local walkingDisabled = false

local function sync()
	local mode = ControlMode.Get()
	ProximityPromptService.Enabled = mode == "OnFoot"

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Space is "climb" in a helicopter. Left enabled, Roblox would also
		-- treat it as "jump out of the seat".
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, mode == "OnFoot")
		if mode ~= "OnFoot" then
			humanoid.Jump = false
		end
	end

	local holdStill = mode == "Turret"
	if holdStill ~= walkingDisabled then
		local current = getControls()
		if current then
			walkingDisabled = holdStill
			if holdStill then
				current:Disable()
			else
				current:Enable()
			end
		end
	end
end

function SeatController.Start()
	ControlMode.OnChanged(sync)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Humanoid", 10)
		sync()
	end)
	sync()
end

return SeatController
