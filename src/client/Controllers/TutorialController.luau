--!strict

-- How to play, in pictures: a few pages for each side, with the buttons of whatever
-- the player is holding. Opened from the big button on the command deck or from
-- the settings. A game about to begin waits a while for whoever is reading.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local Look = require(script.Parent.Parent.Look)
local GuideRules = require(ReplicatedStorage.Shared.GuideRules)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local HudScale = require(script.Parent.Parent.HudScale)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)

local player = Players.LocalPlayer

local C, Face = Look.Color, Look.Face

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

local function label(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	face: Font,
	textSize: number,
	color: Color3
): TextLabel
	local made = Instance.new("TextLabel")
	made.BackgroundTransparency = 1
	made.Position = position
	made.Size = size
	made.FontFace = face
	made.TextSize = textSize
	made.TextColor3 = color
	made.TextWrapped = true
	made.TextXAlignment = Enum.TextXAlignment.Left
	made.TextYAlignment = Enum.TextYAlignment.Top
	made.Parent = parent
	return made
end

local function button(
	parent: Instance,
	name: string,
	position: UDim2,
	size: UDim2
): (TextButton, Look.Skin)
	local made = Instance.new("TextButton")
	made.Name = name
	made.Position = position
	made.Size = size
	made.FontFace = Face.Shout
	made.TextSize = 28
	made.TextColor3 = C.Ink
	made.Parent = parent
	return made, Look.Dress(made, "Paint", C.Bone)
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
	card.Parent = gui
	Look.Dress(card, "Ink")
	local scale = Instance.new("UIScale")
	scale.Parent = card
	HudScale.Bind(card, function()
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		scale.Scale = math.min(1.25, view.X * 0.94 / 960, view.Y * 0.92 / 540)
	end)

	local tabs = {} :: { [TutorialRules.Side]: Look.Skin }
	for place, name in TutorialRules.Sides do
		local tab, skin = button(
			card,
			`{name}Tab`,
			UDim2.fromOffset(26 + (place - 1) * 286, 20),
			UDim2.fromOffset(274, 52)
		)
		tab.Text = TutorialRules.Title[name]
		tab.Activated:Connect(function()
			pick(name)
		end)
		tabs[name] = skin
	end
	local close = button(card, "Close", UDim2.new(1, -78, 0, 20), UDim2.fromOffset(52, 52))
	Buttons.DressClose(close)
	close.Activated:Connect(function()
		TutorialController.Close()
	end)

	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.Position = UDim2.fromOffset(32, 92)
	picture.Size = UDim2.fromOffset(550, 412)
	picture.BorderSizePixel = 0
	picture.ScaleType = Enum.ScaleType.Crop
	picture.Parent = card
	local mount = Instance.new("UIStroke")
	mount.Color = C.Bone
	mount.Thickness = 5
	mount.LineJoinMode = Enum.LineJoinMode.Miter
	mount.Parent = picture

	local step =
		label(card, UDim2.fromOffset(612, 92), UDim2.fromOffset(328, 24), Face.Strong, 18, C.Ash)
	local title =
		label(card, UDim2.fromOffset(612, 120), UDim2.fromOffset(328, 76), Face.Shout, 44, C.Yellow)
	title.TextYAlignment = Enum.TextYAlignment.Center
	local words =
		label(card, UDim2.fromOffset(612, 210), UDim2.fromOffset(316, 200), Face.Body, 24, C.Bone)
	words.LineHeight = 1.1

	local previous = button(card, "Back", UDim2.fromOffset(612, 446), UDim2.fromOffset(120, 64))
	previous.Text = "BACK"
	previous.Activated:Connect(back)
	local onward, onwardSkin =
		button(card, "Next", UDim2.fromOffset(740, 446), UDim2.fromOffset(190, 64))
	onward.Activated:Connect(forward)
	-- Which button does it, for those without a pointer.
	local hint =
		label(card, UDim2.fromOffset(612, 418), UDim2.fromOffset(328, 20), Face.Body, 16, C.Ash)

	render = function()
		local list = pages()
		local page = list[index]
		local accent = TutorialRules.Accent[side]
		for name, tab in tabs do
			tab.Tint(if name == side then TutorialRules.Accent[name] else C.Ash)
		end
		step.Text = `{index} OF {#list}`
		title.Text = page.title
		words.Text = page.text
		picture.Image = page.image
		picture.BackgroundColor3 = accent:Lerp(C.Ink, 0.6)
		previous.Visible = index > 1
		onwardSkin.Tint(C.Yellow)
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
