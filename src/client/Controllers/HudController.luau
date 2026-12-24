--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local HudScale = require(script.Parent.Parent.HudScale)
local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local Config = require(ReplicatedStorage.Shared.Config)
local GuideRules = require(ReplicatedStorage.Shared.GuideRules)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RolePads = require(ReplicatedStorage.Shared.RolePads)
local TutorialController = require(script.Parent.TutorialController)
local Types = require(ReplicatedStorage.Shared.Types)

type RoundSnapshot = Types.RoundSnapshot

local player = Players.LocalPlayer

local START_KEYS = table.freeze({ Gamepad = Enum.KeyCode.ButtonY, Keyboard = Enum.KeyCode.Return })

local COLOR_BG = Color3.fromRGB(13, 18, 28)
local COLOR_PANEL = Color3.fromRGB(20, 28, 42)
local COLOR_TEXT = Color3.fromRGB(241, 245, 249)
local COLOR_MUTED = Color3.fromRGB(162, 180, 200)
local COLOR_CYAN = Color3.fromRGB(53, 225, 211)
local COLOR_AMBER = Color3.fromRGB(255, 186, 62)
local COLOR_RED = Color3.fromRGB(239, 82, 72)

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function addStroke(parent: Instance, color: Color3, thickness: number, transparency: number?)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.Transparency = transparency or 0.35
	-- Buttons are text objects, and would otherwise have their letters outlined.
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
end

local function formatClock(seconds: number): string
	local clamped = math.max(0, math.ceil(seconds))
	local minutes = math.floor(clamped / 60)
	local rem = clamped % 60
	return string.format("%d:%02d", minutes, rem)
end

-- What works right now, on whatever the player is holding.
local function getControlsSummary(): string
	local device = Buttons.Device()
	if device == "Touch" then
		return "Left thumb: move. Drag with the right: look.\nTap the round buttons to attack."
	end
	local parts = { if device == "Gamepad" then "Sticks: move and look" else "WASD: move" }
	for _, hint in ActionPad.Hints(device == "Gamepad") do
		table.insert(parts, `{Buttons.Name(hint.key)}: {string.lower(hint.label)}`)
	end
	return table.concat(parts, ".  ")
end

-- The side this player is about to take, and what it has to do to win.
local function briefing(snapshot: RoundSnapshot): (string, { string })
	local isKaiju = snapshot.kaijuUserId == player.UserId
	local cities = #(snapshot.coreSnapshots or {})
	if isKaiju then
		return `YOU ARE {string.upper(KaijuRoster.Get(snapshot.kaijuKind).name)}`,
			GuideRules.Briefing(true, cities, "")
	end
	local cityId = player:GetAttribute("AssignedCityId")
	local city = if type(cityId) == "string" then CityCoreContract.GetDefinition(cityId) else nil
	local place = if city then city.displayName else "your city"
	return `YOU DEFEND {string.upper(place)}`, GuideRules.Briefing(false, cities, place)
end

local HudController = {}
HudController.__index = HudController

function HudController.new(roundController: any, playerSettingsRemote: RemoteEvent)
	local self = setmetatable({}, HudController)
	self._roundController = roundController
	self._playerSettingsRemote = playerSettingsRemote
	self._screenGui = nil :: ScreenGui?
	self._settingsGui = nil :: ScreenGui?
	self._unsubscribeRound = nil :: (() -> ())?
	self._renderConnection = nil :: RBXScriptConnection?
	self._preferredInputConnection = nil :: RBXScriptConnection?
	self._settingsPad = nil :: any
	self._settingsConnections = {} :: { RBXScriptConnection }
	self._reducedEffects = false
	self._kaijuOptOut = false
	self._sfxVolume = 1
	self._spectating = false
	self._sawActive = false
	self._spectateAngle = 0
	self._finaleStartedAt = nil :: number?
	self._finaleFocus = nil :: Vector3?
	self._diceTickerAt = 0
	self._diceIndex = 1
	self._settingsOpen = false
	return self
end

function HudController:_setSpectating(enabled: boolean)
	if self._spectating == enabled then
		return
	end
	self._spectating = enabled
	local camera = Workspace.CurrentCamera
	if not enabled and camera then
		camera.CameraType = Enum.CameraType.Custom
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

-- Where the round was decided: over the fallen kaiju, or over the lost core.
local function findFinaleFocus(snapshot: RoundSnapshot): Vector3?
	if snapshot.winnerTeam == "Defenders" then
		local kaiju = KaijuLocator.Character()
		local root = kaiju and kaiju:FindFirstChild("HumanoidRootPart")
		return if root and root:IsA("BasePart") then root.Position else nil
	end
	for _, core in snapshot.coreSnapshots or {} do
		if core.state == "Destroyed" and core.position then
			return core.position
		end
	end
	return nil
end

-- Circles the deciding moment for a few seconds before the results card.
function HudController:_updateFinale(dt: number): boolean
	local startedAt, focus = self._finaleStartedAt, self._finaleFocus
	local camera = Workspace.CurrentCamera
	if not startedAt or not focus or not camera then
		return false
	end
	if os.clock() - startedAt > Config.Round.FinaleSeconds - 0.2 then
		self._finaleStartedAt = nil
		self._spectating = true
		self:_setSpectating(false)
		return false
	end
	self._spectateAngle += dt * 0.16
	camera.CameraType = Enum.CameraType.Scriptable
	local eye = focus
		+ Vector3.new(math.cos(self._spectateAngle) * 170, 92, math.sin(self._spectateAngle) * 170)
	camera.CFrame = CFrame.lookAt(eye, focus + Vector3.new(0, 14, 0))
	return true
end

function HudController:_buildTopBar(parent: ScreenGui)
	local bar = Instance.new("Frame")
	bar.Name = "TopBar"
	bar.AnchorPoint = Vector2.new(0.5, 0)
	bar.Position = UDim2.new(0.5, 0, 0, 6)
	bar.Size = UDim2.new(0.72, 0, 0, 48)
	bar.BackgroundColor3 = COLOR_BG
	bar.BackgroundTransparency = 0.2
	bar.BorderSizePixel = 0
	bar.Parent = parent
	addCorner(bar, 12)
	addStroke(bar, COLOR_CYAN, 1.5, 0.55)
	HudScale.Attach(bar, 0.82)

	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(580, 48)
	constraint.MinSize = Vector2.new(260, 44)
	constraint.Parent = bar

	local stageLabel = Instance.new("TextLabel")
	stageLabel.Name = "StagePill"
	stageLabel.Position = UDim2.fromOffset(10, 8)
	stageLabel.Size = UDim2.fromOffset(106, 32)
	stageLabel.BackgroundColor3 = COLOR_PANEL
	stageLabel.BorderSizePixel = 0
	stageLabel.Font = Enum.Font.GothamBlack
	stageLabel.TextSize = 12
	stageLabel.TextColor3 = COLOR_CYAN
	stageLabel.Text = "GET READY"
	stageLabel.Parent = bar
	addCorner(stageLabel, 8)

	local timerLabel = Instance.new("TextLabel")
	timerLabel.Name = "Timer"
	timerLabel.Position = UDim2.fromOffset(124, 6)
	timerLabel.Size = UDim2.fromOffset(66, 36)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Font = Enum.Font.GothamBlack
	timerLabel.TextSize = 18
	timerLabel.TextColor3 = COLOR_TEXT
	timerLabel.Text = "--:--"
	timerLabel.Parent = bar

	-- Two gauges side by side: what the city has left, and what the kaiju has left.
	local function gauge(name: string, position: UDim2, color: Color3): (TextLabel, Frame, Frame)
		local holder = Instance.new("Frame")
		holder.Name = name
		holder.Position = position
		holder.Size = UDim2.new(0.5, -110, 1, 0)
		holder.BackgroundTransparency = 1
		holder.Parent = bar

		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Position = UDim2.fromOffset(0, 6)
		label.Size = UDim2.new(1, 0, 0, 18)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextSize = 12
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.TextColor3 = color
		label.Text = ""
		label.Parent = holder

		local back = Instance.new("Frame")
		back.Name = "Track"
		back.Position = UDim2.fromOffset(0, 27)
		back.Size = UDim2.new(1, 0, 0, 10)
		back.BackgroundColor3 = Color3.fromRGB(36, 44, 58)
		back.BorderSizePixel = 0
		back.Parent = holder
		addCorner(back, 5)

		local fill = Instance.new("Frame")
		fill.Name = "Fill"
		fill.Size = UDim2.fromScale(1, 1)
		fill.BackgroundColor3 = color
		fill.BorderSizePixel = 0
		fill.Parent = back
		addCorner(fill, 5)
		return label, fill, holder
	end
	local coreLabel, coreFill, coreGauge = gauge("CoreGauge", UDim2.fromOffset(196, 0), COLOR_CYAN)
	local hpText, hpFill, hpGauge = gauge("KaijuGauge", UDim2.new(0.5, 96, 0, 0), COLOR_RED)

	return {
		stageLabel = stageLabel,
		timerLabel = timerLabel,
		coreLabel = coreLabel,
		coreFill = coreFill,
		coreGauge = coreGauge,
		hpFill = hpFill,
		hpText = hpText,
		hpGauge = hpGauge,
	}
end

function HudController:_buildSettings(parent: ScreenGui)
	local gear = Instance.new("TextButton")
	gear.Name = "SettingsButton"
	gear.AnchorPoint = Vector2.new(1, 0)
	gear.Position = UDim2.new(1, -10, 0, 8)
	gear.Size = UDim2.fromOffset(44, 44)
	gear.BackgroundColor3 = COLOR_BG
	gear.BackgroundTransparency = 0.2
	gear.BorderSizePixel = 0
	gear.Font = Enum.Font.GothamBlack
	gear.TextSize = 20
	gear.TextColor3 = COLOR_TEXT
	gear.Text = "⚙"
	gear.Parent = parent
	addCorner(gear, 10)
	addStroke(gear, COLOR_CYAN, 1.5, 0.5)

	local drawer = Instance.new("Frame")
	drawer.Name = "SettingsDrawer"
	drawer.AnchorPoint = Vector2.new(1, 0)
	drawer.Position = UDim2.new(1, -10, 0, 58)
	drawer.Size = UDim2.fromOffset(310, 330)
	HudScale.Attach(drawer, 0.82)
	drawer.BackgroundColor3 = COLOR_BG
	drawer.BackgroundTransparency = 0.08
	drawer.BorderSizePixel = 0
	drawer.Visible = false
	drawer.Active = true
	-- Above the minimap, which is in the same corner.
	local over = Instance.new("ScreenGui")
	over.Name = "SettingsHud"
	over.ResetOnSpawn = false
	over.DisplayOrder = 12
	over.ScreenInsets = parent.ScreenInsets
	over.Parent = parent.Parent
	self._settingsGui = over
	drawer.Parent = over
	addCorner(drawer, 12)
	addStroke(drawer, COLOR_CYAN, 1.5, 0.45)

	local header = Instance.new("TextLabel")
	header.Position = UDim2.fromOffset(14, 10)
	header.Size = UDim2.new(1, -28, 0, 24)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBlack
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextSize = 14
	header.TextColor3 = COLOR_CYAN
	header.Text = "SETTINGS"
	header.Parent = drawer

	local function makeToggle(y: number, labelText: string): TextButton
		local btn = Instance.new("TextButton")
		btn.Position = UDim2.fromOffset(14, y)
		btn.Size = UDim2.new(1, -28, 0, 36)
		btn.BackgroundColor3 = COLOR_PANEL
		btn.BorderSizePixel = 0
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 13
		btn.TextColor3 = COLOR_TEXT
		btn.Text = labelText
		btn.Parent = drawer
		addCorner(btn, 8)
		return btn
	end

	local reducedBtn = makeToggle(40, "Reduced Effects: OFF")
	reducedBtn.Activated:Connect(function()
		self._reducedEffects = not self._reducedEffects
		player:SetAttribute("ReducedEffects", self._reducedEffects)
		reducedBtn.Text = `Reduced Effects: {if self._reducedEffects then "ON" else "OFF"}`
		reducedBtn.TextColor3 = if self._reducedEffects then COLOR_CYAN else COLOR_TEXT
	end)

	local optOutBtn = makeToggle(84, "Play as kaiju: YES")
	optOutBtn.Activated:Connect(function()
		self:_setKaijuOptOut(not self._kaijuOptOut)
	end)
	player:GetAttributeChangedSignal("KaijuOptOut"):Connect(function()
		local defending = player:GetAttribute("KaijuOptOut") == true
		-- The pads on the command deck change it too.
		self._kaijuOptOut = defending
		optOutBtn.Text = `Play as kaiju: {if defending then "NO" else "YES"}`
		optOutBtn.TextColor3 = if defending then COLOR_CYAN else COLOR_TEXT
	end)

	local volBtn = makeToggle(128, "Sound: 100%")
	volBtn.Activated:Connect(function()
		self._sfxVolume = if self._sfxVolume == 1
			then 0.5
			elseif self._sfxVolume == 0.5 then 0
			else 1
		player:SetAttribute("SfxVolume", self._sfxVolume)
		volBtn.Text = if self._sfxVolume == 0
			then "Sound: OFF"
			else `Sound: {math.round(self._sfxVolume * 100)}%`
	end)

	local guideBtn = makeToggle(172, "Show me what to do: ON")
	guideBtn.Activated:Connect(function()
		local off = player:GetAttribute("GuideOff") ~= true
		player:SetAttribute("GuideOff", off)
		guideBtn.Text = `Show me what to do: {if off then "OFF" else "ON"}`
		guideBtn.TextColor3 = if off then COLOR_MUTED else COLOR_TEXT
	end)

	local controlsLabel = Instance.new("TextLabel")
	controlsLabel.Name = "ControlsSummary"
	controlsLabel.Position = UDim2.fromOffset(14, 262)
	controlsLabel.Size = UDim2.new(1, -28, 0, 60)
	controlsLabel.BackgroundTransparency = 1
	controlsLabel.Font = Enum.Font.GothamMedium
	controlsLabel.TextWrapped = true
	controlsLabel.TextXAlignment = Enum.TextXAlignment.Left
	controlsLabel.TextYAlignment = Enum.TextYAlignment.Top
	controlsLabel.TextSize = 11
	controlsLabel.TextColor3 = COLOR_MUTED
	controlsLabel.Text = getControlsSummary()
	controlsLabel.Parent = drawer

	local function setSettingsOpen(open: boolean)
		-- One panel at a time, or a controller loses its place in the first.
		if open == self._settingsOpen or (open and PanelState.IsOpen()) then
			return
		end
		self._settingsOpen = open
		controlsLabel.Text = getControlsSummary()
		drawer.Visible = open
		PanelState.Set(PanelState.Attribute.Menu, open)
		-- A controller has no pointer, so it starts on the first choice.
		local controller = Buttons.Device() == "Gamepad"
		header.Text = if controller
			then `SETTINGS   ({Buttons.Name(Enum.KeyCode.ButtonB)} TO CLOSE)`
			else "SETTINGS"
		if open and controller then
			GuiService.SelectedObject = reducedBtn
		elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(drawer) then
			GuiService.SelectedObject = nil
		end
	end
	self._settingsConnections = {
		UserInputService.InputBegan:Connect(function(input)
			if input.KeyCode == Enum.KeyCode.ButtonB then
				setSettingsOpen(false)
			end
		end),
		-- Choosing a new city comes before anything in here.
		player:GetAttributeChangedSignal("NeedsEvacuation"):Connect(function()
			if player:GetAttribute("NeedsEvacuation") == true then
				setSettingsOpen(false)
			end
		end),
	}
	local tutorialBtn = makeToggle(216, "HOW TO PLAY")
	tutorialBtn.Activated:Connect(function()
		setSettingsOpen(false)
		TutorialController.Open()
	end)

	gear.Activated:Connect(function()
		setSettingsOpen(not self._settingsOpen)
	end)

	self._settingsPad = ActionPad.Open("Settings", ActionPad.Priority.Menu, {
		{
			id = "settings",
			label = "SETTINGS",
			keys = { Enum.KeyCode.M },
			pad = { Enum.KeyCode.ButtonSelect },
			quiet = true,
			always = true,
			pressed = function()
				setSettingsOpen(
					not self._settingsOpen and player:GetAttribute("NeedsEvacuation") ~= true
				)
			end,
		},
	})

	return controlsLabel
end

function HudController:_buildOverlayCard(parent: ScreenGui, name: string, accent: Color3)
	local card = Instance.new("Frame")
	card.Name = name
	-- High up, so the pads and whoever is walking to them stay in view.
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 62)
	card.Size = UDim2.new(0.76, 0, 0, 176)
	card.BackgroundColor3 = COLOR_BG
	card.BackgroundTransparency = 0.08
	card.BorderSizePixel = 0
	card.Visible = false
	card.Parent = parent
	addCorner(card, 16)
	addStroke(card, accent, 2.5, 0.2)
	HudScale.Attach(card, 0.72)
	HudScale.Bind(card, function()
		-- Just under the top bar, which grows on a television.
		card.Position = UDim2.new(0.5, 0, 0, if HudScale.Get(1) > 1 then 76 else 62)
	end)

	local constraint = Instance.new("UISizeConstraint")
	constraint.MaxSize = Vector2.new(440, 196)
	constraint.Parent = card

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.fromOffset(18, 16)
	title.Size = UDim2.new(1, -36, 0, 34)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 24
	title.TextColor3 = accent
	title.Parent = card

	local body = Instance.new("TextLabel")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(20, 56)
	body.Size = UDim2.new(1, -40, 0, 80)
	body.BackgroundTransparency = 1
	body.Font = Enum.Font.GothamBold
	body.TextSize = 18
	body.TextWrapped = true
	body.TextColor3 = COLOR_TEXT
	body.Parent = card

	local footer = Instance.new("TextLabel")
	footer.Name = "Footer"
	footer.Position = UDim2.fromOffset(20, 140)
	footer.Size = UDim2.new(1, -40, 0, 24)
	footer.BackgroundTransparency = 1
	footer.Font = Enum.Font.GothamMedium
	footer.TextSize = 13
	footer.TextColor3 = COLOR_MUTED
	footer.Parent = card

	return {
		frame = card,
		title = title,
		body = body,
		footer = footer,
	}
end

function HudController:_setKaijuOptOut(optOut: boolean)
	self._kaijuOptOut = optOut
	player:SetAttribute("KaijuOptOut", optOut)
	self._playerSettingsRemote:FireServer({ kaijuOptOut = optOut })
end

-- A tap, or the same button on a controller or a keyboard with its symbol to say so.
-- It is only listened for while it is on screen.
local function bindButton(button: TextButton, id: string, label: string, run: () -> ())
	button.Activated:Connect(run)
	local padding = Instance.new("UIPadding")
	padding.Parent = button
	local cap = Buttons.CreateCap(button, 26, START_KEYS.Gamepad)
	cap.frame.AnchorPoint = Vector2.new(0, 0.5)
	local function mark()
		local device = Buttons.Device()
		cap.frame.Visible = device ~= "Touch"
		cap.Set(if device == "Gamepad" then START_KEYS.Gamepad else START_KEYS.Keyboard)
		local room = if cap.frame.Visible then cap.frame.Size.X.Offset + 10 else 0
		padding.PaddingLeft = UDim.new(0, room)
		cap.frame.Position = UDim2.new(0, 10 - room, 0.5, 0)
	end
	InputKind.Changed:Connect(mark)
	mark()
	local pad: ActionPad.Pad? = nil
	button:GetPropertyChangedSignal("Visible"):Connect(function()
		if pad then
			pad:Close()
			pad = nil
		end
		if button.Visible then
			pad = ActionPad.Open(id, ActionPad.Priority.Menu, {
				{
					id = string.lower(id),
					label = label,
					keys = { START_KEYS.Keyboard },
					pad = { START_KEYS.Gamepad },
					quiet = true,
					pressed = run,
				},
			})
		end
	end)
end

-- Three numbered lines and, for somebody on their own, a button to begin.
function HudController:_buildBriefing(card: Frame)
	local holder = Instance.new("Frame")
	holder.Name = "Briefing"
	holder.Position = UDim2.fromOffset(22, 54)
	holder.Size = UDim2.new(1, -44, 0, 84)
	holder.BackgroundTransparency = 1
	holder.Visible = false
	holder.Parent = card
	local lines = {} :: { TextLabel }
	for index = 1, 3 do
		local badge = Instance.new("TextLabel")
		badge.Position = UDim2.fromOffset(0, (index - 1) * 28 + 1)
		badge.Size = UDim2.fromOffset(22, 22)
		badge.BackgroundColor3 = COLOR_CYAN
		badge.BorderSizePixel = 0
		badge.Font = Enum.Font.GothamBlack
		badge.TextSize = 13
		badge.TextColor3 = COLOR_BG
		badge.Text = tostring(index)
		badge.Parent = holder
		addCorner(badge, 11)
		local line = Instance.new("TextLabel")
		line.Position = UDim2.fromOffset(32, (index - 1) * 28)
		line.Size = UDim2.new(1, -32, 0, 24)
		line.BackgroundTransparency = 1
		line.Font = Enum.Font.GothamBold
		line.TextScaled = true
		line.TextXAlignment = Enum.TextXAlignment.Left
		line.TextColor3 = COLOR_TEXT
		line.Parent = holder
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 14
		limit.Parent = line
		table.insert(lines, line)
	end

	local start = Instance.new("TextButton")
	start.Name = "StartButton"
	start.AnchorPoint = Vector2.new(1, 1)
	start.Position = UDim2.new(1, -18, 1, -12)
	start.Size = UDim2.fromOffset(190, 44)
	start.BackgroundColor3 = COLOR_CYAN
	start.BorderSizePixel = 0
	start.Font = Enum.Font.GothamBlack
	start.TextSize = 15
	start.TextColor3 = COLOR_BG
	start.Text = "START NOW"
	start.Visible = false
	start.Parent = card
	addCorner(start, 10)
	local function begin()
		self._playerSettingsRemote:FireServer({ startNow = true })
	end
	bindButton(start, "Start", "START NOW", begin)
	return holder, lines, start
end

function HudController:Start()
	player:SetAttribute("ReducedEffects", false)
	player:SetAttribute("KaijuOptOut", false)
	player:SetAttribute("SfxVolume", 1)
	player:SetAttribute("MenuOpen", false)
	player:SetAttribute("GuideOff", false)

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CitybreakersHud"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screenGui.ClipToDeviceSafeArea = true
	screenGui.Parent = player:WaitForChild("PlayerGui")
	self._screenGui = screenGui

	local topBar = self:_buildTopBar(screenGui)
	local controlsLabel = self:_buildSettings(screenGui)
	local diceCard = self:_buildOverlayCard(screenGui, "DiceRollCard", COLOR_CYAN)
	diceCard.frame.Size = UDim2.new(0.84, 0, 0, 204);
	(diceCard.frame:FindFirstChildOfClass("UISizeConstraint") :: UISizeConstraint).MaxSize =
		Vector2.new(560, 204)
	diceCard.footer.Position = UDim2.fromOffset(22, 148)
	diceCard.footer.Size = UDim2.new(1, -244, 0, 44)
	diceCard.footer.TextXAlignment = Enum.TextXAlignment.Left
	diceCard.footer.TextWrapped = true
	local brief, briefLines, startButton = self:_buildBriefing(diceCard.frame)
	-- On a phone the full card hides the pads it tells the player to walk to. There it
	-- is a bar with the side, the clock and the button; the boards hold the rest.
	local slimCard: boolean? = nil
	local function layoutDiceCard()
		local slim = HudScale.IsCompact() and brief.Visible
		if slim == slimCard then
			return
		end
		slimCard = slim
		diceCard.frame.Size = UDim2.new(0.84, 0, 0, if slim then 78 else 204)
		diceCard.title.Position = UDim2.fromOffset(if slim then 22 else 18, if slim then 12 else 16)
		diceCard.title.Size = UDim2.new(1, if slim then -244 else -36, 0, if slim then 28 else 34)
		diceCard.title.TextScaled = slim
		diceCard.title.TextXAlignment = if slim
			then Enum.TextXAlignment.Left
			else Enum.TextXAlignment.Center
		diceCard.footer.Position = UDim2.fromOffset(22, if slim then 40 else 148)
		diceCard.footer.Size = UDim2.new(1, -244, 0, if slim then 28 else 44)
		startButton.Position = UDim2.new(1, -18, 1, if slim then -17 else -12)
		brief.Size = UDim2.new(1, -44, 0, if slim then 0 else 84)
		for _, child in brief:GetChildren() do
			(child :: GuiObject).Visible = not slim
		end
	end
	local resultsCard = self:_buildOverlayCard(screenGui, "ResultsCard", COLOR_AMBER)

	local spectateBtn = Instance.new("TextButton")
	spectateBtn.Name = "SpectateButton"
	spectateBtn.AnchorPoint = Vector2.new(0.5, 1)
	spectateBtn.Position = UDim2.new(0.5, 0, 1, -18)
	spectateBtn.Size = UDim2.fromOffset(236, 46)
	spectateBtn.BackgroundColor3 = COLOR_PANEL
	spectateBtn.BackgroundTransparency = 0.12
	spectateBtn.BorderSizePixel = 0
	spectateBtn.Font = Enum.Font.GothamBlack
	spectateBtn.TextSize = 14
	spectateBtn.TextColor3 = COLOR_CYAN
	spectateBtn.Text = "WATCH THE BATTLE"
	spectateBtn.Visible = false
	spectateBtn.Parent = screenGui
	addCorner(spectateBtn, 10)
	addStroke(spectateBtn, COLOR_CYAN, 1.5, 0.35)
	-- Tells somebody who arrived late that they need not only watch.
	local joinHint = Instance.new("TextLabel")
	joinHint.Name = "JoinHint"
	joinHint.AnchorPoint = Vector2.new(0.5, 0)
	joinHint.Position = UDim2.new(0.5, 0, 0, 74)
	joinHint.Size = UDim2.new(0.84, 0, 0, 44)
	joinHint.BackgroundColor3 = COLOR_PANEL
	joinHint.BackgroundTransparency = 0.12
	joinHint.BorderSizePixel = 0
	joinHint.Font = Enum.Font.GothamBold
	joinHint.TextSize = 15
	joinHint.TextScaled = false
	joinHint.TextWrapped = true
	joinHint.TextColor3 = COLOR_TEXT
	joinHint.Visible = false
	joinHint.Parent = screenGui
	local joinLimit = Instance.new("UISizeConstraint")
	joinLimit.MaxSize = Vector2.new(470, 44)
	joinLimit.Parent = joinHint
	addCorner(joinHint, 10)
	addStroke(joinHint, COLOR_AMBER, 1.5, 0.35)
	bindButton(spectateBtn, "Watch", "WATCH", function()
		self:_setSpectating(not self._spectating)
	end)

	self._preferredInputConnection = InputKind.Changed:Connect(function()
		controlsLabel.Text = getControlsSummary()
	end)

	local function applySnapshot(snapshot: RoundSnapshot)
		player:SetAttribute("RoundActive", snapshot.phase == "Active")
		if snapshot.phase ~= "Results" then
			self._finaleStartedAt = nil
			self._sawActive = snapshot.phase == "Active"
		elseif self._sawActive then
			self._sawActive = false
			self._finaleFocus = findFinaleFocus(snapshot)
			self._finaleStartedAt = os.clock()
		end
		if snapshot.phase == "Active" then
			diceCard.frame.Visible = false
			resultsCard.frame.Visible = false
			local stageText = if snapshot.stage == "Siege" then "FIGHT" else "PREPARE"
			topBar.stageLabel.Text = stageText
			topBar.stageLabel.TextColor3 = if snapshot.stage == "Siege"
				then COLOR_RED
				else COLOR_AMBER
			if not PlayerRole.IsSpectator(player) then
				self:_setSpectating(false)
			end
		elseif snapshot.phase == "Countdown" then
			resultsCard.frame.Visible = false
			diceCard.frame.Visible = true
			topBar.stageLabel.Text = "GET READY"
			topBar.stageLabel.TextColor3 = COLOR_CYAN
			self:_setSpectating(false)
		elseif snapshot.phase == "Results" then
			diceCard.frame.Visible = false
			resultsCard.frame.Visible = true
			topBar.stageLabel.Text = "RESULTS"
			topBar.stageLabel.TextColor3 = COLOR_AMBER
			local winner = snapshot.winnerTeam or "None"
			local wasKaiju = snapshot.kaijuUserId == player.UserId
			local assigned = snapshot.assignedCities
			local wasCommander = assigned ~= nil and assigned[tostring(player.UserId)] ~= nil
			local side = if winner == "Kaiju" then "THE KAIJU" else "THE COMMANDERS"
			if winner == "None" then
				resultsCard.title.Text = "ROUND OVER"
			elseif wasKaiju or wasCommander then
				local won = (winner == "Kaiju") == wasKaiju
				resultsCard.title.Text = if won then "YOU WON!" else `{side} WON`
				resultsCard.title.TextColor3 = if won then COLOR_CYAN else COLOR_AMBER
			else
				resultsCard.title.Text = `{side} WON`
				resultsCard.title.TextColor3 = COLOR_AMBER
			end
			local lines = { snapshot.winReason or "" }
			if snapshot.mvpCallouts then
				if snapshot.mvpCallouts.TopWrecker then
					table.insert(lines, `Top Wrecker: {snapshot.mvpCallouts.TopWrecker}`)
				end
				if snapshot.mvpCallouts.TopDefender then
					table.insert(lines, `Top Commander: {snapshot.mvpCallouts.TopDefender}`)
				end
				if snapshot.mvpCallouts.CoreBreaker then
					table.insert(lines, `Core Breaker: {snapshot.mvpCallouts.CoreBreaker}`)
				end
			end
			if snapshot.notice then
				table.insert(lines, snapshot.notice)
			end
			resultsCard.body.TextSize = if #lines > 3 then 15 else 17
			resultsCard.body.Text = table.concat(lines, "\n")
			self:_setSpectating(false)
		else
			diceCard.frame.Visible = false
			resultsCard.frame.Visible = false
			topBar.stageLabel.Text = "GET READY"
			topBar.stageLabel.TextColor3 = COLOR_CYAN
		end

		local cores = snapshot.coreSnapshots or {}
		topBar.coreGauge.Visible = snapshot.phase == "Active" and #cores > 0
		if topBar.coreGauge.Visible then
			local coreShare = 0
			local coreColor = COLOR_CYAN
			if PlayerRole.IsKaiju(player) or PlayerRole.IsSpectator(player) then
				local broken = 0
				for _, core in cores do
					broken += if core.state == "Destroyed" then 1 else 0
				end
				topBar.coreLabel.Text = `CORES BROKEN: {broken}/{#cores}`
				coreShare = broken / #cores
				coreColor = if broken > 0 then COLOR_AMBER else COLOR_CYAN
			else
				local assignedId = player:GetAttribute("AssignedCityId")
				local core = cores[1]
				for _, candidate in cores do
					if candidate.cityId == assignedId then
						core = candidate
						break
					end
				end
				if core.state == "Destroyed" then
					topBar.coreLabel.Text = "YOUR CORE: DESTROYED"
					coreColor = COLOR_RED
				else
					coreShare = math.clamp(core.health / math.max(1, core.maxHealth), 0, 1)
					topBar.coreLabel.Text = `YOUR CORE: {math.ceil(coreShare * 100)}%`
					coreColor = if coreShare < 0.35
						then COLOR_RED
						elseif coreShare < 0.999 then COLOR_AMBER
						else COLOR_CYAN
				end
			end
			topBar.coreLabel.TextColor3 = coreColor
			topBar.coreFill.BackgroundColor3 = coreColor
			topBar.coreFill.Size = UDim2.fromScale(coreShare, 1)
		end

		local maximum = snapshot.kaijuMaxHealth or 0
		topBar.hpGauge.Visible = maximum > 0
			and (snapshot.phase == "Active" or snapshot.phase == "Results")
		if topBar.hpGauge.Visible then
			local frac = math.clamp((snapshot.kaijuHealth or 0) / maximum, 0, 1)
			topBar.hpFill.Size = UDim2.fromScale(frac, 1)
			topBar.hpText.Text = if PlayerRole.IsKaiju(player)
				then `YOUR HEALTH: {math.ceil(frac * 100)}%`
				else `{string.upper(KaijuRoster.Get(snapshot.kaijuKind).name)}: {math.ceil(
					frac * 100
				)}%`
		end
	end

	self._unsubscribeRound = self._roundController:OnChanged(applySnapshot)

	self._renderConnection = RunService.RenderStepped:Connect(function(dt)
		local snapshot = self._roundController:GetSnapshot() :: RoundSnapshot?
		if not snapshot then
			return
		end
		local remaining = self._roundController:GetRemainingSeconds()
		topBar.timerLabel.Text = if snapshot.endsAt then formatClock(remaining) else "--:--"

		spectateBtn.Visible = snapshot.phase == "Active" and PlayerRole.IsSpectator(player)
		spectateBtn.Text = if self._spectating then "BACK TO THE DECK" else "WATCH THE BATTLE"
		joinHint.Visible = spectateBtn.Visible and not self._spectating
		if joinHint.Visible then
			joinHint.Text = if RolePads.CanJoinNow(player, remaining)
				then "A round is on. Walk onto the blue COMMANDER pad to join it!"
				else "A round is on. You will be in the next one."
		end

		if snapshot.phase ~= "Countdown" then
			startButton.Visible = false
		end
		if snapshot.phase == "Countdown" then
			local candidates = snapshot.diceCandidates
			local alone = #Players:GetPlayers() == 1
			-- With one player there is nothing to draw, so they get their orders at once.
			local rolling = not alone and remaining > 4 and candidates and #candidates > 0
			brief.Visible = not rolling and not PlayerRole.IsSpectator(player)
			diceCard.body.Visible = not brief.Visible
			layoutDiceCard()
			startButton.Visible = alone and brief.Visible
			startButton.Text = if remaining > 1 then "START NOW" else "STARTING..."
			if rolling and candidates then
				self._diceTickerAt += dt
				if self._diceTickerAt >= 0.12 then
					self._diceTickerAt = 0
					self._diceIndex = (self._diceIndex % #candidates) + 1
				end
				diceCard.title.Text = "WHO WILL BE THE KAIJU?"
				diceCard.body.Text = candidates[self._diceIndex]
			elseif brief.Visible then
				local title, lines = briefing(snapshot)
				diceCard.title.Text = title
				for index, line in briefLines do
					line.Text = lines[index] or ""
				end
			else
				diceCard.title.Text = "WATCHING THIS ROUND"
				diceCard.body.Text = "You are in the draw for the next one."
			end
			diceCard.footer.Text = if alone
				then `Starts in {math.ceil(remaining)}s. Walk onto a pad to change sides.`
				elseif
					PlayerRole.IsHuman(player) and player:GetAttribute("KaijuOptOut") ~= true
				then `Starts in {math.ceil(remaining)}s. Everyone gets a turn as the kaiju.`
				else `Starts in {math.ceil(remaining)}s. Walk onto a pad to change sides.`
		elseif snapshot.phase == "Results" then
			local showing = self:_updateFinale(dt)
			resultsCard.frame.Visible = not showing
			resultsCard.footer.Text =
				`Next round in {math.ceil(remaining)}s. Walk onto a pad to pick a side.`
		end

		-- Spectate orbit camera over the live city core / kaiju.
		local camera = Workspace.CurrentCamera
		if self._spectating and snapshot.phase == "Active" and camera then
			self._spectateAngle += dt * 0.22
			local focus = Vector3.new(0, 35, -60)
			if
				snapshot.coreSnapshots
				and snapshot.coreSnapshots[1]
				and snapshot.coreSnapshots[1].position
			then
				focus = (snapshot.coreSnapshots[1].position :: Vector3) + Vector3.new(0, 30, 0)
			end
			camera.CameraType = Enum.CameraType.Scriptable
			local eye = focus
				+ Vector3.new(
					math.cos(self._spectateAngle) * 280,
					180,
					math.sin(self._spectateAngle) * 280
				)
			camera.CFrame = CFrame.lookAt(eye, focus)
		end
	end)
end

function HudController:Destroy()
	self:_setSpectating(false)
	if self._unsubscribeRound then
		self._unsubscribeRound()
		self._unsubscribeRound = nil
	end
	if self._renderConnection then
		self._renderConnection:Disconnect()
		self._renderConnection = nil
	end
	if self._preferredInputConnection then
		self._preferredInputConnection:Disconnect()
		self._preferredInputConnection = nil
	end
	for _, connection in self._settingsConnections do
		connection:Disconnect()
	end
	table.clear(self._settingsConnections)
	if self._settingsPad then
		self._settingsPad:Close()
		self._settingsPad = nil
	end
	player:SetAttribute("MenuOpen", false)
	if self._screenGui then
		self._screenGui:Destroy()
		if self._settingsGui then
			self._settingsGui:Destroy()
		end
		self._screenGui = nil
	end
end

return HudController
