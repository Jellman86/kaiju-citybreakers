--!strict

-- The look shared by the lobby's panels: colours, rounded corners, labels, and a
-- button that shows the key or the controller symbol that also presses it.
local ActionPad = require(script.Parent.ActionPad)
local Buttons = require(script.Parent.Buttons)
local InputKind = require(script.Parent.InputKind)

local UiKit = {}

local rgb = Color3.fromRGB
UiKit.Color = table.freeze({
	Ink = rgb(13, 18, 28),
	Panel = rgb(26, 35, 52),
	Text = rgb(241, 245, 249),
	Muted = rgb(162, 180, 200),
	Cyan = rgb(53, 225, 211),
	Amber = rgb(255, 186, 62),
	Red = rgb(239, 82, 72),
	Blue = rgb(82, 160, 255),
	Purple = rgb(196, 124, 255),
})

function UiKit.Corner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

function UiKit.Stroke(
	parent: Instance,
	color: Color3,
	thickness: number,
	transparency: number?
): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency or 0
	-- Buttons are text objects, and would otherwise have their letters outlined.
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

function UiKit.Label(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	textSize: number,
	color: Color3,
	heavy: boolean?
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.Font = if heavy then Enum.Font.GothamBlack else Enum.Font.GothamBold
	label.TextSize = textSize
	label.TextColor3 = color
	label.TextWrapped = true
	label.Text = ""
	label.Parent = parent
	return label
end

export type KeyButton = {
	button: TextButton,
	SetText: (words: string) -> (),
	SetShown: (shown: boolean) -> (),
}

-- `id` names its action, which only exists while the button is on screen.
function UiKit.KeyButton(
	parent: Instance,
	id: string,
	words: string,
	key: Enum.KeyCode,
	pad: Enum.KeyCode,
	color: Color3,
	run: () -> (),
	-- Also while a panel is open or the player is out of the fight.
	always: boolean?
): KeyButton
	local button = Instance.new("TextButton")
	button.Name = id
	button.Size = UDim2.fromOffset(180, 46)
	button.BackgroundColor3 = color
	button.BorderSizePixel = 0
	button.Font = Enum.Font.GothamBlack
	button.TextSize = 15
	local bright = color.R * 0.3 + color.G * 0.59 + color.B * 0.11 > 0.45
	button.TextColor3 = if bright then UiKit.Color.Ink else UiKit.Color.Text
	button.Text = words
	button.Visible = false
	UiKit.Corner(button, 10)
	local padding = Instance.new("UIPadding")
	padding.Parent = button
	local cap = Buttons.CreateCap(button, 26, pad)
	cap.frame.AnchorPoint = Vector2.new(0, 0.5)
	local function mark()
		local device = Buttons.Device()
		cap.frame.Visible = device ~= "Touch"
		cap.Set(if device == "Gamepad" then pad else key)
		local room = if cap.frame.Visible then cap.frame.Size.X.Offset + 10 else 0
		padding.PaddingLeft = UDim.new(0, room)
		cap.frame.Position = UDim2.new(0, 10 - room, 0.5, 0)
	end
	local deviceConnection = InputKind.Changed:Connect(mark)
	mark()
	button.Activated:Connect(run)
	local actions: any = nil
	button.Destroying:Once(function()
		deviceConnection:Disconnect()
		if actions then
			actions:Close()
			actions = nil
		end
	end)
	button:GetPropertyChangedSignal("Visible"):Connect(function()
		if actions then
			actions:Close()
			actions = nil
		end
		if button.Visible then
			actions = ActionPad.Open(id, ActionPad.Priority.Menu, {
				{
					id = string.lower(id),
					label = words,
					keys = { key },
					pad = { pad },
					quiet = true,
					always = always,
					pressed = run,
				},
			})
		end
	end)
	button.Parent = parent
	return {
		button = button,
		SetText = function(new: string)
			if button.Text ~= new then
				button.Text = new
			end
		end,
		SetShown = function(shown: boolean)
			if button.Visible ~= shown then
				button.Visible = shown
			end
		end,
	}
end

return table.freeze(UiKit)
