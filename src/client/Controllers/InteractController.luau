--!strict

-- Draws the game's own interaction prompts: a stack of large, tappable buttons
-- above the build tray instead of small bubbles floating in the world.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")

local InputKind = require(script.Parent.Parent.InputKind)
local Buttons = require(script.Parent.Parent.Buttons)
local HudScale = require(script.Parent.Parent.HudScale)
local PanelState = require(script.Parent.Parent.PanelState)

local player = Players.LocalPlayer

local COLOR_PANEL = Color3.fromRGB(14, 20, 32)
local COLOR_ACCENT = Color3.fromRGB(62, 214, 200)
local COLOR_TEXT = Color3.fromRGB(240, 246, 255)
local COLOR_MUTED = Color3.fromRGB(160, 174, 194)

local InteractController = {}

-- Nil on a touch screen, where the button itself is what to press.
local function keyFor(prompt: ProximityPrompt): Enum.KeyCode?
	local device = Buttons.Device()
	return if device == "Touch"
		then nil
		elseif device == "Gamepad" then prompt.GamepadKeyCode
		else prompt.KeyboardKeyCode
end

local function text(
	parent: Instance,
	size: number,
	color: Color3,
	weight: Enum.FontWeight
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace =
		Font.new("rbxasset://fonts/families/Montserrat.json", weight, Enum.FontStyle.Normal)
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Parent = parent
	return label
end

local function createButton(prompt: ProximityPrompt, parent: Instance): (TextButton, () -> ())
	local button = Instance.new("TextButton")
	button.Name = "Interact"
	button.AutoButtonColor = true
	button.Text = ""
	-- Beside the guide card on a phone, so there is less room.
	button.Size = UDim2.fromOffset(if HudScale.IsCompact() then 232 else 268, 56)
	button.BackgroundColor3 = COLOR_PANEL
	button.BackgroundTransparency = 0.12
	button.LayoutOrder = if prompt.KeyboardKeyCode == Enum.KeyCode.E then 2 else 1
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = button
	local stroke = Instance.new("UIStroke")
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Color = COLOR_ACCENT
	stroke.Thickness = 1.5
	stroke.Parent = button

	local key = Buttons.CreateCap(button, 36, keyFor(prompt))
	key.frame.Position = UDim2.fromOffset(10, 10)

	local action = text(button, 15, COLOR_TEXT, Enum.FontWeight.Bold)
	action.Position = UDim2.fromOffset(58, 9)
	action.Size = UDim2.new(1, -66, 0, 20)
	action.TextTruncate = Enum.TextTruncate.AtEnd
	local object = text(button, 11, COLOR_MUTED, Enum.FontWeight.Medium)
	object.Position = UDim2.fromOffset(58, 30)
	object.Size = UDim2.new(1, -66, 0, 16)

	local function refresh()
		key.Set(keyFor(prompt))
		action.Text = prompt.ActionText
		object.Text = string.upper(prompt.ObjectText)
	end
	refresh()
	button.Parent = parent
	return button, refresh
end

function InteractController.Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "InteractHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 14
	local stack = Instance.new("Frame")
	stack.Name = "Stack"
	stack.AnchorPoint = Vector2.new(0.5, 1)
	stack.Position = UDim2.new(0.5, 0, 1, -184)
	stack.Size = UDim2.fromOffset(280, 0)
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.BackgroundTransparency = 1
	stack.Parent = gui
	HudScale.Attach(stack, 0.85)
	HudScale.Bind(stack, function()
		stack.Position = if HudScale.IsCompact()
			then UDim2.new(0.5, 14, 1, -82)
			else UDim2.new(0.5, 0, 1, -184)
	end)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.Parent = stack
	gui.Parent = player:WaitForChild("PlayerGui")
	local function syncVisible()
		gui.Enabled = not PanelState.IsOpen() and player:GetAttribute("NeedsEvacuation") ~= true
	end
	player:GetAttributeChangedSignal("NeedsEvacuation"):Connect(syncVisible)
	PanelState.OnChanged(syncVisible)
	syncVisible()

	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end
		local button, refresh = createButton(prompt, stack)
		local connections = {
			prompt:GetPropertyChangedSignal("ActionText"):Connect(refresh),
			prompt:GetPropertyChangedSignal("ObjectText"):Connect(refresh),
			InputKind.Changed:Connect(refresh),
			button.InputBegan:Connect(function(input)
				if
					input.UserInputType == Enum.UserInputType.Touch
					or input.UserInputType == Enum.UserInputType.MouseButton1
				then
					prompt:InputHoldBegin()
				end
			end),
			button.InputEnded:Connect(function(input)
				if
					input.UserInputType == Enum.UserInputType.Touch
					or input.UserInputType == Enum.UserInputType.MouseButton1
				then
					prompt:InputHoldEnd()
				end
			end),
		}
		prompt.PromptHidden:Once(function()
			for _, connection in connections do
				connection:Disconnect()
			end
			button:Destroy()
		end)
	end)
end

return InteractController
