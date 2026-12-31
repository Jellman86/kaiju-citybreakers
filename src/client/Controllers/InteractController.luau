--!strict

-- Draws the game's own interaction prompts: a stack of large, tappable buttons
-- above the build tray instead of small bubbles floating in the world.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InputKind = require(script.Parent.Parent.InputKind)
local Buttons = require(script.Parent.Parent.Buttons)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local HudScale = require(script.Parent.Parent.HudScale)
local Look = require(script.Parent.Parent.Look)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

local player = Players.LocalPlayer
local POINTS = EconomyContract.PlayerAttribute.DefenderPoints

local InteractController = {}

local shown = 0

-- Whether there is something to press for right now.
function InteractController.IsPrompting(): boolean
	return shown > 0
end

-- Nil on a touch screen, where the button itself is what to press.
local function keyFor(prompt: ProximityPrompt): Enum.KeyCode?
	local device = Buttons.Device()
	return if device == "Touch"
		then nil
		elseif device == "Gamepad" then prompt.GamepadKeyCode
		else prompt.KeyboardKeyCode
end

-- How many points a commander still needs for what the prompt sells: its price stands in
-- brackets after what it does.
local function shortBy(prompt: ProximityPrompt): number
	local price = tonumber(string.match(prompt.ActionText, "%((%d+)%)$"))
	if not price or not PlayerRole.IsHuman(player) then
		return 0
	end
	return math.max(0, price - (tonumber(player:GetAttribute(POINTS)) or 0))
end

local function text(parent: Instance, size: number, color: Color3, face: Font): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = face
	label.TextSize = size
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.ZIndex = 2
	label.Parent = parent
	return label
end

local function createButton(prompt: ProximityPrompt, parent: Instance): (TextButton, () -> ())
	local button = Instance.new("TextButton")
	button.Name = "Interact"
	button.Text = ""
	-- Side by side on a phone, between the thumbs, with no room for a "TAP".
	local small = HudScale.IsCompact()
	button.Size = if small then UDim2.fromOffset(196, 54) else UDim2.fromOffset(300, 64)
	button.LayoutOrder = if prompt.KeyboardKeyCode == Enum.KeyCode.E then 2 else 1
	local skin = Look.Dress(button, "Button", Look.Color.Yellow)

	local key = Buttons.CreateCap(button, 36, keyFor(prompt))
	key.frame.Position = UDim2.fromOffset(14, if small then 7 else 12)
	local top = if small then 6 else 10

	local action = text(button, 20, Look.Color.Ink, Look.Face.Plate)
	action.TextTruncate = Enum.TextTruncate.AtEnd
	local object = text(button, 14, Look.Color.Soot, Look.Face.Body)
	object.TextTruncate = Enum.TextTruncate.AtEnd

	local function refresh()
		key.Set(keyFor(prompt))
		key.frame.Visible = not small or not HudScale.IsTouch()
		local left = if key.frame.Visible then 64 else 18
		action.Size = UDim2.new(1, -left - 8, 0, 20)
		object.Position = UDim2.fromOffset(left, top + 20)
		object.Size = UDim2.new(1, -left - 8, 0, 16)
		local does, what = prompt.ActionText, prompt.ObjectText
		if small then
			-- "Upgrade: Twin guns (60)" is too long for one line of a small plate.
			local verb, name, cost = string.match(does, "^(%a+): (.+) %((%d+)%)$")
			if verb and name and cost then
				does, what = `{verb} ({cost})`, name
			end
		end
		action.Text = does
		-- "Drive buggy" has no need of "BUGGY" under it.
		local said = string.find(string.lower(does), string.lower(what), 1, true)
		local words = if said then "" else string.upper(what)
		if small and HudScale.IsTouch() then
			words = if words == "" then "TAP HERE" else `TAP HERE: {words}`
		end
		local short = shortBy(prompt)
		if short > 0 then
			words = `NEED {short} MORE POINTS`
		end
		skin.Tint(if short > 0 then Look.Color.Steel else Look.Color.Yellow)
		object.Text = words
		action.Position = UDim2.fromOffset(left, if words == "" then top + 9 else top)
	end
	refresh()
	button.Parent = parent
	return button, refresh
end

function InteractController.Start()
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "InteractHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 14
	local stack = Instance.new("Frame")
	stack.Name = "Stack"
	stack.AnchorPoint = Vector2.new(0.5, 1)
	stack.Size = UDim2.fromOffset(280, 0)
	stack.AutomaticSize = Enum.AutomaticSize.Y
	stack.BackgroundTransparency = 1
	stack.Parent = gui
	HudScale.Attach(stack, 0.85)
	HudScale.Bind(stack, function()
		stack.Position = if HudScale.IsCompact()
			then UDim2.new(0.5, -35, 1, -126)
			else UDim2.new(0.5, 0, 1, -202)
	end)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.Parent = stack
	HudScale.Bind(list, function()
		list.FillDirection = if HudScale.IsCompact()
			then Enum.FillDirection.Horizontal
			else Enum.FillDirection.Vertical
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	local function syncVisible()
		-- With a new gun in hand it is about where that goes, not what the last one can do.
		gui.Enabled = not PanelState.IsOpen()
			and player:GetAttribute("NeedsEvacuation") ~= true
			and player:GetAttribute("PlacingGun") ~= true
	end
	player:GetAttributeChangedSignal("NeedsEvacuation"):Connect(syncVisible)
	player:GetAttributeChangedSignal("PlacingGun"):Connect(syncVisible)
	PanelState.OnChanged(syncVisible)
	syncVisible()

	ProximityPromptService.PromptShown:Connect(function(prompt)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom then
			return
		end
		local button, refresh = createButton(prompt, stack)
		shown += 1
		local connections = {
			prompt:GetPropertyChangedSignal("ActionText"):Connect(refresh),
			prompt:GetPropertyChangedSignal("ObjectText"):Connect(refresh),
			InputKind.Changed:Connect(refresh),
			player:GetAttributeChangedSignal(POINTS):Connect(refresh),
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
			shown -= 1
			for _, connection in connections do
				connection:Disconnect()
			end
			button:Destroy()
		end)
	end)
end

return InteractController
