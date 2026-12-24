--!strict

-- What to call a button on whatever the player is holding, and how to draw it.
-- A PlayStation player should never be told to press "RT", and a player on a
-- tablet should never be shown a gamepad at all.
local UserInputService = game:GetService("UserInputService")

local InputKind = require(script.Parent.InputKind)

export type Device = "Touch" | "Gamepad" | "Keyboard"

local Buttons = {}

local CAP = Color3.fromRGB(62, 214, 200)
local INK = Color3.fromRGB(14, 20, 32)

local KEYBOARD = {
	[Enum.KeyCode.MouseLeftButton] = "CLICK",
	[Enum.KeyCode.MouseRightButton] = "RIGHT CLICK",
	[Enum.KeyCode.LeftControl] = "CTRL",
	[Enum.KeyCode.LeftShift] = "SHIFT",
	[Enum.KeyCode.Return] = "ENTER",
	[Enum.KeyCode.Space] = "SPACE",
	[Enum.KeyCode.One] = "1",
	[Enum.KeyCode.Two] = "2",
	[Enum.KeyCode.Three] = "3",
	[Enum.KeyCode.Four] = "4",
	[Enum.KeyCode.Five] = "5",
}
local XBOX = {
	[Enum.KeyCode.ButtonA] = "A",
	[Enum.KeyCode.ButtonB] = "B",
	[Enum.KeyCode.ButtonX] = "X",
	[Enum.KeyCode.ButtonY] = "Y",
	[Enum.KeyCode.ButtonL1] = "LB",
	[Enum.KeyCode.ButtonR1] = "RB",
	[Enum.KeyCode.ButtonL2] = "LT",
	[Enum.KeyCode.ButtonR2] = "RT",
	[Enum.KeyCode.ButtonL3] = "LS",
	[Enum.KeyCode.ButtonR3] = "RS",
}
local PLAYSTATION = {
	[Enum.KeyCode.ButtonA] = "CROSS",
	[Enum.KeyCode.ButtonB] = "CIRCLE",
	[Enum.KeyCode.ButtonX] = "SQUARE",
	[Enum.KeyCode.ButtonY] = "TRIANGLE",
	[Enum.KeyCode.ButtonL1] = "L1",
	[Enum.KeyCode.ButtonR1] = "R1",
	[Enum.KeyCode.ButtonL2] = "L2",
	[Enum.KeyCode.ButtonR2] = "R2",
	[Enum.KeyCode.ButtonL3] = "L3",
	[Enum.KeyCode.ButtonR3] = "R3",
}
local EITHER = {
	[Enum.KeyCode.DPadUp] = "D-PAD UP",
	[Enum.KeyCode.DPadDown] = "D-PAD DOWN",
	[Enum.KeyCode.DPadLeft] = "D-PAD LEFT",
	[Enum.KeyCode.DPadRight] = "D-PAD RIGHT",
	[Enum.KeyCode.Thumbstick1] = "LEFT STICK",
	[Enum.KeyCode.Thumbstick2] = "RIGHT STICK",
	[Enum.KeyCode.ButtonStart] = "START",
	[Enum.KeyCode.ButtonSelect] = "SELECT",
}

function Buttons.Device(): Device
	local preferred = InputKind.Get()
	return if preferred == Enum.PreferredInput.Touch
		then "Touch"
		elseif preferred == Enum.PreferredInput.Gamepad then "Gamepad"
		else "Keyboard"
end

function Buttons.IsPlayStation(): boolean
	-- Roblox names the bottom face button after whichever controller is connected.
	return UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA) == "ButtonCross"
end

function Buttons.Name(key: Enum.KeyCode): string
	local gamepad = if Buttons.IsPlayStation() then PLAYSTATION else XBOX
	return KEYBOARD[key] or gamepad[key] or EITHER[key] or string.upper(key.Name)
end

function Buttons.Image(key: Enum.KeyCode): string?
	if not (XBOX[key] or EITHER[key]) then
		return nil
	end
	local image = UserInputService:GetImageForKeyCode(key)
	return if image ~= "" then image else nil
end

export type Cap = { frame: Frame, Set: (key: Enum.KeyCode?) -> () }

-- A small key: the controller's own symbol when Roblox has one, or its name.
function Buttons.CreateCap(parent: Instance, height: number, shown: Enum.KeyCode?): Cap
	local frame = Instance.new("Frame")
	frame.Name = "Key"
	frame.Size = UDim2.fromOffset(height, height)
	frame.BackgroundColor3 = CAP
	frame.BorderSizePixel = 0
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, math.max(4, height // 5))
	corner.Parent = frame
	local image = Instance.new("ImageLabel")
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.ScaleType = Enum.ScaleType.Fit
	image.Parent = frame
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(1, 1)
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = INK
	label.Parent = frame
	frame.Parent = parent
	local current: Enum.KeyCode? = nil
	local drawnFor = ""
	local function set(key: Enum.KeyCode?)
		local name = if key then Buttons.Name(key) else "TAP"
		if key == current and name == drawnFor then
			return
		end
		current, drawnFor = key, name
		local picture = if key then Buttons.Image(key) else nil
		image.Visible = picture ~= nil
		image.Image = picture or ""
		label.Visible = picture == nil
		label.Text = name
		label.TextSize = math.floor(height * (if #name > 2 then 0.36 else 0.5))
		frame.BackgroundTransparency = if picture then 1 else 0
		local width = if picture or #name <= 2
			then height
			else math.max(height, #name * height * 0.24 + height * 0.4)
		frame.Size = UDim2.fromOffset(width, height)
	end
	set(shown)
	return { frame = frame, Set = set }
end

return table.freeze(Buttons)
