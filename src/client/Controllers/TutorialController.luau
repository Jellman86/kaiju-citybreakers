--!strict

-- How to play, in pictures: a few pages for each side, with the buttons of whatever
-- the player is holding. Opened from the big button on the command deck or from
-- the settings. A game about to begin waits a while for whoever is reading.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local GuideRules = require(ReplicatedStorage.Shared.GuideRules)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local HudScale = require(script.Parent.Parent.HudScale)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)

local player = Players.LocalPlayer

local INK = Color3.fromRGB(12, 18, 30)
local PANEL = Color3.fromRGB(28, 37, 54)
local TEXT = Color3.fromRGB(240, 246, 255)
local MUTED = Color3.fromRGB(164, 180, 202)

local TutorialController = {}

local side: TutorialRules.Side = "Kaiju"
local index = 1
local pad: ActionPad.Pad? = nil
local screen: ScreenGui? = nil
local render: () -> () = function() end
local settingsRemote: RemoteEvent? = nil

local function input(): GuideRules.Input
	local device = Buttons.Device()
	if device == "Gamepad" and Buttons.IsPlayStation() then
		return "PlayStation"
	end
	return device
end

local function pages(): { TutorialRules.Page }
	return TutorialRules.Pages(side, input())
end

local function corner(parent: Instance, radius: number)
	local made = Instance.new("UICorner")
	made.CornerRadius = UDim.new(0, radius)
	made.Parent = parent
end

local function label(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	font: Enum.Font,
	textSize: number,
	color: Color3
): TextLabel
	local made = Instance.new("TextLabel")
	made.BackgroundTransparency = 1
	made.Position = position
	made.Size = size
	made.Font = font
	made.TextSize = textSize
	made.TextColor3 = color
	made.TextWrapped = true
	made.TextXAlignment = Enum.TextXAlignment.Left
	made.TextYAlignment = Enum.TextYAlignment.Top
	made.Parent = parent
	return made
end

local function button(parent: Instance, name: string, position: UDim2, size: UDim2): TextButton
	local made = Instance.new("TextButton")
	made.Name = name
	made.Position = position
	made.Size = size
	made.BackgroundColor3 = PANEL
	made.BorderSizePixel = 0
	made.Font = Enum.Font.GothamBlack
	made.TextSize = 20
	made.TextColor3 = TEXT
	made.AutoButtonColor = true
	corner(made, 12)
	made.Parent = parent
	return made
end

local function pick(chosen: TutorialRules.Side)
	side, index = chosen, 1
	render()
end

local function other(): TutorialRules.Side
	return if side == "Kaiju" then "Commander" else "Kaiju"
end

local function forward()
	if index < #pages() then
		index += 1
		render()
	else
		TutorialController.Close()
	end
end

local function back()
	index = math.max(1, index - 1)
	render()
end

local function build(): ScreenGui
	local gui = Instance.new("ScreenGui")
	gui.Name = "TutorialHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	-- Keeps a stray tap from reaching the game behind.
	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Selectable = false
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = Color3.new()
	shade.BackgroundTransparency = 0.35
	shade.Parent = gui

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromOffset(960, 540)
	card.BackgroundColor3 = INK
	card.BorderSizePixel = 0
	card.Parent = gui
	corner(card, 20)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Parent = card
	local scale = Instance.new("UIScale")
	scale.Parent = card
	HudScale.Bind(card, function()
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		scale.Scale = math.min(1.25, view.X * 0.94 / 960, view.Y * 0.92 / 540)
	end)

	local tabs = {} :: { [TutorialRules.Side]: TextButton }
	for place, name in TutorialRules.Sides do
		local tab = button(
			card,
			`{name}Tab`,
			UDim2.fromOffset(20 + (place - 1) * 286, 18),
			UDim2.fromOffset(274, 52)
		)
		tab.Text = TutorialRules.Title[name]
		tab.Activated:Connect(function()
			pick(name)
		end)
		tabs[name] = tab
	end
	local close = button(card, "Close", UDim2.new(1, -72, 0, 18), UDim2.fromOffset(52, 52))
	close.Text = "X"
	close.Activated:Connect(function()
		TutorialController.Close()
	end)

	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.Position = UDim2.fromOffset(20, 86)
	picture.Size = UDim2.fromOffset(568, 426)
	picture.BorderSizePixel = 0
	picture.ScaleType = Enum.ScaleType.Crop
	picture.Parent = card
	corner(picture, 16)

	local step = label(
		card,
		UDim2.fromOffset(612, 92),
		UDim2.fromOffset(328, 24),
		Enum.Font.GothamBlack,
		16,
		MUTED
	)
	local title = label(
		card,
		UDim2.fromOffset(612, 120),
		UDim2.fromOffset(328, 76),
		Enum.Font.GothamBlack,
		32,
		TEXT
	)
	title.TextYAlignment = Enum.TextYAlignment.Center
	local words = label(
		card,
		UDim2.fromOffset(612, 210),
		UDim2.fromOffset(328, 200),
		Enum.Font.GothamBold,
		22,
		TEXT
	)
	words.LineHeight = 1.1

	local previous = button(card, "Back", UDim2.fromOffset(612, 452), UDim2.fromOffset(120, 60))
	previous.Text = "BACK"
	previous.Activated:Connect(back)
	local onward = button(card, "Next", UDim2.fromOffset(744, 452), UDim2.fromOffset(196, 60))
	onward.TextColor3 = INK
	onward.Activated:Connect(forward)
	-- Which button does it, for those without a pointer.
	local hint = label(
		card,
		UDim2.fromOffset(612, 424),
		UDim2.fromOffset(328, 20),
		Enum.Font.GothamBold,
		14,
		MUTED
	)

	render = function()
		local list = pages()
		local page = list[index]
		local accent = TutorialRules.Accent[side]
		stroke.Color = accent
		for name, tab in tabs do
			local on = name == side
			tab.BackgroundColor3 = if on then TutorialRules.Accent[name] else PANEL
			tab.TextColor3 = if on then INK else TEXT
		end
		step.Text = `{index} OF {#list}`
		title.Text = page.title
		title.TextColor3 = accent
		words.Text = page.text
		picture.Image = page.image
		picture.BackgroundColor3 = accent:Lerp(INK, 0.6)
		previous.Visible = index > 1
		onward.BackgroundColor3 = accent
		onward.Text = if index < #list then "NEXT" else "LET'S PLAY"
		local gamepad = Buttons.Device() == "Gamepad"
		hint.Visible = gamepad
		if gamepad then
			local name = Buttons.Name
			hint.Text =
				`{name(Enum.KeyCode.ButtonA)}: next   {name(Enum.KeyCode.ButtonB)}: close   {name(
					Enum.KeyCode.ButtonR1
				)}: switch side`
		end
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui
end

function TutorialController.Open()
	if PanelState.IsOpen() then
		return
	end
	local gui = screen or build()
	screen = gui
	-- The side they have picked is the one they are about to need.
	side = if LobbyContract.SideOf(player) == "Commander" then "Commander" else "Kaiju"
	index = 1
	render()
	gui.Enabled = true
	PanelState.Set(PanelState.Attribute.Tutorial, true)
	if settingsRemote then
		settingsRemote:FireServer({ reading = true })
	end
	local function press(
		id: string,
		keys: { Enum.KeyCode },
		buttons: { Enum.KeyCode },
		run: () -> ()
	): ActionPad.Action
		return {
			id = id,
			label = id,
			keys = keys,
			pad = buttons,
			quiet = true,
			always = true,
			pressed = run,
		}
	end
	local function swap()
		pick(other())
	end
	pad = ActionPad.Open("Tutorial", ActionPad.Priority.Placing, {
		press(
			"next",
			{ Enum.KeyCode.Right, Enum.KeyCode.Return },
			{ Enum.KeyCode.ButtonA, Enum.KeyCode.DPadRight },
			forward
		),
		press("back", { Enum.KeyCode.Left }, { Enum.KeyCode.DPadLeft }, back),
		press("swap", { Enum.KeyCode.Tab }, { Enum.KeyCode.ButtonR1, Enum.KeyCode.ButtonL1 }, swap),
		press("close", { Enum.KeyCode.X }, { Enum.KeyCode.ButtonB }, function()
			TutorialController.Close()
		end),
	})
end

function TutorialController.Close()
	local gui = screen
	if not gui or not gui.Enabled then
		return
	end
	gui.Enabled = false
	PanelState.Set(PanelState.Attribute.Tutorial, false)
	if settingsRemote then
		settingsRemote:FireServer({ reading = false })
	end
	if pad then
		pad:Close()
		pad = nil
	end
end

function TutorialController.Start(remote: RemoteEvent)
	settingsRemote = remote
	player:SetAttribute(PanelState.Attribute.Tutorial, false)
	-- With others about, the round goes ahead and takes the screen back.
	player:GetAttributeChangedSignal("RoundActive"):Connect(function()
		if player:GetAttribute("RoundActive") == true and not PlayerRole.IsSpectator(player) then
			TutorialController.Close()
		end
	end)
	InputKind.Changed:Connect(function()
		if screen and screen.Enabled then
			render()
		end
	end)
end

return TutorialController
