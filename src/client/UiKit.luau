--!strict

-- What the panels are put together from: labels, and a button that shows the key or the
-- controller symbol that also presses it. How things look is up to Look.
local ActionPad = require(script.Parent.ActionPad)
local Buttons = require(script.Parent.Buttons)
local InputKind = require(script.Parent.InputKind)
local Look = require(script.Parent.Look)

local UiKit = {}

function UiKit.Label(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	textSize: number,
	color: Color3,
	face: Font?
): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = size
	label.FontFace = face or Look.Face.Body
	label.TextSize = textSize
	label.TextColor3 = color
	label.TextWrapped = true
	label.Text = ""
	label.Parent = parent
	return label
end

-- Writes words as large as their room allows, up to `most`. Roblox counts a size constraint in
-- points of the screen, whatever the UIScale above it says, so on a television what should be
-- a large line would come out small: the limit grows along with the scale.
function UiKit.Fit(label: TextLabel, most: number, least: number)
	local limit = Instance.new("UITextSizeConstraint")
	limit.MinTextSize = least
	limit.Parent = label
	label.TextScaled = true
	local function work()
		local scale = 1
		local above = label.Parent
		while above and above:IsA("GuiObject") do
			local own = above:FindFirstChildOfClass("UIScale")
			scale *= if own then own.Scale else 1
			above = above.Parent
		end
		limit.MaxTextSize = math.round(most * math.max(1, scale))
	end
	label:GetPropertyChangedSignal("AbsoluteSize"):Connect(work)
	work()
end

export type KeyButton = {
	button: TextButton,
	skin: Look.Skin,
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
	button.Size = UDim2.fromOffset(180, 50)
	button.FontFace = Look.Face.Plate
	button.TextSize = 20
	button.TextWrapped = true
	button.TextColor3 = Look.On(color)
	button.Text = words
	button.Visible = false
	local skin = Look.Dress(button, "Button", color)
	local shown = skin.words :: TextLabel
	local cap = Buttons.CreateCap(button, 26, pad)
	cap.frame.AnchorPoint = Vector2.new(0, 0.5)
	cap.frame.Position = UDim2.new(0, 14, 0.5, -1)
	cap.frame.ZIndex = 2
	local function mark()
		local device = Buttons.Device()
		cap.frame.Visible = device ~= "Touch"
		cap.Set(if device == "Gamepad" then pad else key)
		local room = if cap.frame.Visible then cap.frame.Size.X.Offset + 20 else 10
		shown.Position = UDim2.fromOffset(room, 0)
		shown.Size = UDim2.new(1, -room - 10, 1, -3)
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
		skin = skin,
		SetText = function(new: string)
			if button.Text ~= new then
				button.Text = new
			end
		end,
		SetShown = function(show: boolean)
			if button.Visible ~= show then
				button.Visible = show
			end
		end,
	}
end

return table.freeze(UiKit)
