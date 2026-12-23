--!strict

-- Rules that apply whenever the player is operating something: no jumping out
-- of the seat by accident, no walking away from a gun, and no world prompts
-- firing from the same key that leaves the seat.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")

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

-- Touch players see labelled buttons instead.
local KEYBOARD_HINTS = {
	Tank = "WASD  drive     CLICK  fire     E  get out",
	Recon = "WASD  drive     E  get out",
	ArcadeHeli = "WASD  fly     SPACE  climb     C  descend     E  bail out",
	Turret = "MOUSE  aim     HOLD CLICK  fire     E  leave gun",
}
local GAMEPAD_HINTS = {
	Tank = "STICK  drive     R2  fire     B  get out",
	Recon = "STICK  drive     B  get out",
	ArcadeHeli = "STICK  fly     A  climb     L1  descend     B  bail out",
	Turret = "STICK  aim     HOLD R2  fire     B  leave gun",
}

local hint: TextLabel? = nil

local function createHint(): TextLabel
	local gui = Instance.new("ScreenGui")
	gui.Name = "SeatHintHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 12
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 1, -14)
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, 36)
	label.BackgroundColor3 = Color3.fromRGB(14, 20, 32)
	label.BackgroundTransparency = 0.2
	label.FontFace = Font.fromEnum(Enum.Font.GothamBold)
	label.TextColor3 = Color3.fromRGB(240, 246, 255)
	label.TextSize = 13
	label.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = label
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 18)
	padding.PaddingRight = UDim.new(0, 18)
	padding.Parent = label
	label.Parent = gui
	gui.Parent = player:WaitForChild("PlayerGui")
	return label
end

local function syncHint()
	local label = hint or createHint()
	hint = label
	local mode = ControlMode.Get()
	local kind = if mode == "Mobility" then player:GetAttribute("ActiveMobilityKind") else mode
	local preferred = UserInputService.PreferredInput
	local hints = if preferred == Enum.PreferredInput.KeyboardAndMouse
		then KEYBOARD_HINTS
		elseif preferred == Enum.PreferredInput.Gamepad then GAMEPAD_HINTS
		else {}
	local text = if type(kind) == "string" then (hints :: any)[kind] else nil
	label.Text = text or ""
	label.Visible = text ~= nil
end

local function sync()
	syncHint()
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
	player:GetAttributeChangedSignal("ActiveMobilityKind"):Connect(syncHint)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(syncHint)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Humanoid", 10)
		sync()
	end)
	sync()
end

return SeatController
