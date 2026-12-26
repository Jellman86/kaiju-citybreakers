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
local Bar = require(script.Parent.Parent.Bar)
local HudScale = require(script.Parent.Parent.HudScale)
local Config = require(ReplicatedStorage.Shared.Config)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local LocaleFit = require(script.Parent.Parent.LocaleFit)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local QueueController = require(script.Parent.QueueController)
local SpectateController = require(script.Parent.SpectateController)
local TutorialController = require(script.Parent.TutorialController)
local UiKit = require(script.Parent.Parent.UiKit)
local Realm = require(script.Parent.Parent.World.Realm)
local RoundLength = require(ReplicatedStorage.Shared.RoundLength)
local Types = require(ReplicatedStorage.Shared.Types)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type RoundSnapshot = Types.RoundSnapshot

local player = Players.LocalPlayer

local COLOR_BG = Color3.fromRGB(13, 18, 28)
local COLOR_PANEL = Color3.fromRGB(20, 28, 42)
local COLOR_TEXT = Color3.fromRGB(241, 245, 249)
local COLOR_MUTED = Color3.fromRGB(162, 180, 200)
local COLOR_CYAN = Color3.fromRGB(53, 225, 211)
local COLOR_AMBER = Color3.fromRGB(255, 186, 62)
local COLOR_RED = Color3.fromRGB(239, 82, 72)
-- How long the top bar stays on a core after the last blow to it.
local CORE_HIT_SECONDS = 5
local LEAVE_ASK_SECONDS = 4
-- How far from it the camera circles whatever decided the round.
local FINALE_REACH = 170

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

-- A label made of several sentences has to have each of them translated on its own.
local Say = LocaleFit.Say

-- What works right now, on whatever the player is holding.
local function getControlsSummary(): string
	local device = Buttons.Device()
	if device == "Touch" then
		return "Left thumb: move. Right thumb: look around.\nThe round buttons do everything else."
	end
	local parts = { Say(if device == "Gamepad" then "Sticks: move and look" else "WASD: move") }
	for _, hint in ActionPad.Hints(device == "Gamepad") do
		local said = Say(hint.label)
		table.insert(
			parts,
			`{Buttons.Name(hint.key)}: {if said == hint.label then string.lower(said) else said}`
		)
	end
	return table.concat(parts, ".  ")
end

local HudController = {}
HudController.__index = HudController

function HudController.new(roundController: any)
	local self = setmetatable({}, HudController)
	self._roundController = roundController
	self._screenGui = nil :: ScreenGui?
	self._settingsGui = nil :: ScreenGui?
	self._unsubscribeRound = nil :: (() -> ())?
	self._renderConnection = nil :: RBXScriptConnection?
	self._preferredInputConnection = nil :: RBXScriptConnection?
	self._settingsPad = nil :: any
	self._settingsConnections = {} :: { RBXScriptConnection }
	self._reducedEffects = false
	self._sfxVolume = 1
	self._sawActive = false
	self._coreHealth = {} :: { [string]: number }
	self._coreHitAt = {} :: { [string]: number }
	self._coreAbout = ""
	self._finaleAngle = 0
	self._finaleStartedAt = nil :: number?
	self._finaleFocus = nil :: Vector3?
	self._finaleReach = FINALE_REACH
	self._finaleSeconds = Config.Round.FinaleSeconds
	self._settingsOpen = false
	return self
end

-- Gives the camera back to the player's own body.
local function releaseCamera()
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

-- Where the round was decided: over the fallen kaiju, or over the lost core.
local function findFinaleFocus(snapshot: RoundSnapshot): (Vector3?, number)
	if snapshot.winnerTeam == "Defenders" then
		local kaiju = KaijuLocator.Character()
		local root = kaiju and kaiju:FindFirstChild("HumanoidRootPart")
		return (if root and root:IsA("BasePart") then root.Position else nil), FINALE_REACH
	end
	-- The one that was lost last.
	local latest, focus = -math.huge, nil :: Vector3?
	local reach = FINALE_REACH
	for _, core in snapshot.coreSnapshots or {} do
		local fellAt = core.fellAt or 0
		if core.state == "Destroyed" and core.position and fellAt > latest then
			local city = if GameMode.IsRuin() then WorldPlan.CityById(core.cityId) else nil
			latest, focus = fellAt, if city then city.center else core.position
			-- All of it has to be in the picture.
			reach = if city then city.radius * 1.05 else FINALE_REACH
		end
	end
	return focus, reach
end

local function tookPart(snapshot: RoundSnapshot): boolean
	local assigned = snapshot.assignedCities
	return snapshot.kaijuUserId == player.UserId
		or (assigned ~= nil and assigned[tostring(player.UserId)] ~= nil)
end

-- Circles the deciding moment for a few seconds before the results card.
function HudController:_updateFinale(dt: number): boolean
	local startedAt, focus = self._finaleStartedAt, self._finaleFocus
	local camera = Workspace.CurrentCamera
	if not startedAt or not focus or not camera then
		return false
	end
	if os.clock() - startedAt > self._finaleSeconds - 0.2 then
		self._finaleStartedAt = nil
		releaseCamera()
		return false
	end
	self._finaleAngle += dt * 0.16
	camera.CameraType = Enum.CameraType.Scriptable
	local eye = focus
		+ Vector3.new(math.cos(self._finaleAngle), 0.54, math.sin(self._finaleAngle))
			* self._finaleReach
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
	MarkerLayer.KeepClear(bar)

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
	local function gauge(name: string, position: UDim2, color: Color3): (TextLabel, Bar.Bar, Frame)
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

		local strip = Bar.New(holder, UDim2.fromOffset(0, 27), UDim2.new(1, 0, 0, 10))
		strip.Set(1, color, true)
		return label, strip, holder
	end
	local coreLabel, coreBar, coreGauge = gauge("CoreGauge", UDim2.fromOffset(196, 0), COLOR_CYAN)
	local hpText, hpBar, hpGauge = gauge("KaijuGauge", UDim2.new(0.5, 96, 0, 0), COLOR_RED)

	return {
		frame = bar,
		stageLabel = stageLabel,
		timerLabel = timerLabel,
		coreLabel = coreLabel,
		coreBar = coreBar,
		coreGauge = coreGauge,
		hpBar = hpBar,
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

	local reducedBtn = makeToggle(40, "Fewer flashes: OFF")
	reducedBtn.Activated:Connect(function()
		self._reducedEffects = not self._reducedEffects
		player:SetAttribute("ReducedEffects", self._reducedEffects)
		reducedBtn.Text = `Fewer flashes: {if self._reducedEffects then "ON" else "OFF"}`
		reducedBtn.TextColor3 = if self._reducedEffects then COLOR_CYAN else COLOR_TEXT
	end)

	local volBtn = makeToggle(84, "Sound: 100%")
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

	local guideBtn = makeToggle(128, "Show me what to do: ON")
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
	-- A phone has no room for it, and its buttons say what they do.
	HudScale.Bind(drawer, function()
		controlsLabel.Visible = not HudScale.IsCompact()
		drawer.Size = UDim2.fromOffset(310, if controlsLabel.Visible then 330 else 262)
	end)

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
	local tutorialBtn = makeToggle(172, "How to play")
	tutorialBtn.Activated:Connect(function()
		setSettingsOpen(false)
		TutorialController.Open()
	end)

	-- A way out that does not mean leaving the game. Asked twice, as it cannot be undone.
	local leaveBtn = makeToggle(216, "Leave the battle")
	local leaveAskedAt = -math.huge
	local function describeLeave()
		local canLeave = player:GetAttribute("RoundActive") == true
			and not PlayerRole.IsSpectator(player)
		local asked = os.clock() - leaveAskedAt < LEAVE_ASK_SECONDS
		leaveBtn.Active = canLeave
		leaveBtn.AutoButtonColor = canLeave
		leaveBtn.Selectable = canLeave
		leaveBtn.TextColor3 = if not canLeave
			then COLOR_MUTED
			elseif asked then COLOR_RED
			else COLOR_TEXT
		leaveBtn.Text = if not canLeave
			then "You are in the lobby"
			elseif asked then "Sure? Press again to leave"
			else "Leave the battle"
	end
	leaveBtn.Activated:Connect(function()
		if not leaveBtn.Active then
			return
		elseif os.clock() - leaveAskedAt < LEAVE_ASK_SECONDS then
			leaveAskedAt = -math.huge
			setSettingsOpen(false)
			QueueController.LeaveBattle()
			return
		end
		leaveAskedAt = os.clock()
		describeLeave()
		task.delay(LEAVE_ASK_SECONDS + 0.05, describeLeave)
	end)
	drawer:GetPropertyChangedSignal("Visible"):Connect(function()
		leaveAskedAt = -math.huge
		describeLeave()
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
	card.Size = UDim2.new(0.8, 0, 0, 250)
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
	constraint.MaxSize = Vector2.new(480, 250)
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
	body.Size = UDim2.new(1, -40, 0, 100)
	body.BackgroundTransparency = 1
	body.Font = Enum.Font.GothamBold
	body.TextSize = 18
	body.TextWrapped = true
	body.TextColor3 = COLOR_TEXT
	body.Parent = card

	local footer = Instance.new("TextLabel")
	footer.Name = "Footer"
	footer.Position = UDim2.new(0, 20, 1, -32)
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

function HudController:Start()
	player:SetAttribute("ReducedEffects", false)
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
	local resultsCard = self:_buildOverlayCard(screenGui, "ResultsCard", COLOR_AMBER)

	local again = UiKit.KeyButton(
		resultsCard.frame,
		"PlayAgain",
		"PLAY AGAIN",
		Enum.KeyCode.Return,
		Enum.KeyCode.ButtonY,
		COLOR_CYAN,
		QueueController.PlayAgain
	)
	again.button.AnchorPoint = Vector2.new(0.5, 1)
	again.button.Position = UDim2.new(0.5, 0, 1, -40)
	again.button.Size = UDim2.fromOffset(220, 46)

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
			-- For whoever fought in it or was watching. Anybody else stays in the lobby.
			local focus: Vector3? = nil
			if tookPart(snapshot) or SpectateController.IsWatching() then
				focus, self._finaleReach = findFinaleFocus(snapshot)
			end
			self._finaleSeconds = RoundLength.Finale(snapshot.winnerTeam)
			self._finaleFocus = if focus and Realm.Has(focus) then focus else nil
			self._finaleStartedAt = os.clock()
		end
		if snapshot.phase == "Active" then
			resultsCard.frame.Visible = false
			-- The kaiju has nothing to wait for.
			local isFight = snapshot.stage == "Siege" or PlayerRole.IsKaiju(player)
			topBar.stageLabel.Text = if isFight then "FIGHT" else "PREPARE"
			topBar.stageLabel.TextColor3 = if isFight then COLOR_RED else COLOR_AMBER
		elseif snapshot.phase == "Results" then
			resultsCard.frame.Visible = true
			topBar.stageLabel.Text = "RESULTS"
			topBar.stageLabel.TextColor3 = COLOR_AMBER
			local winner = snapshot.winnerTeam or "None"
			local wasKaiju = snapshot.kaijuUserId == player.UserId
			local side = if winner == "Kaiju" then "THE KAIJU" else "THE COMMANDERS"
			if winner == "None" then
				resultsCard.title.Text = "ROUND OVER"
			elseif tookPart(snapshot) then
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
					table.insert(
						lines,
						if GameMode.IsRuin()
							then `City Breaker: {snapshot.mvpCallouts.CoreBreaker}`
							else `Core Breaker: {snapshot.mvpCallouts.CoreBreaker}`
					)
				end
			end
			if snapshot.notice then
				table.insert(lines, snapshot.notice)
			end
			LocaleFit.SetTextSize(resultsCard.body, if #lines > 3 then 15 else 17)
			for index, line in lines do
				lines[index] = Say(line)
			end
			resultsCard.body.Text = table.concat(lines, "\n")
		else
			resultsCard.frame.Visible = false
		end
		-- In the lobby there is nothing to time and nobody to keep an eye on.
		local playing = snapshot.phase == "Active" or snapshot.phase == "Results"
		topBar.frame.Visible = playing

		local cores = snapshot.coreSnapshots or {}
		local isRuin = GameMode.IsRuin()
		topBar.coreGauge.Visible = snapshot.phase == "Active" and #cores > 0
		if topBar.coreGauge.Visible then
			local coreShare = 0
			local coreColor = COLOR_CYAN
			if PlayerRole.IsKaiju(player) or PlayerRole.IsSpectator(player) then
				local broken = 0
				local hit = nil
				local now = os.clock()
				for _, core in cores do
					broken += if core.state == "Destroyed" then 1 else 0
					local before = self._coreHealth[core.cityId]
					-- Of both, so that a station that falls counts as a blow as well.
					local health = core.health + (if core.power then core.power.health else 0)
					if before and health < before - 0.01 then
						self._coreHitAt[core.cityId] = now
					end
					self._coreHealth[core.cityId] = health
					local hitAt = self._coreHitAt[core.cityId]
					if hitAt and now - hitAt < CORE_HIT_SECONDS and core.state ~= "Destroyed" then
						hit = core
					end
				end
				if hit then
					-- The one being broken right now, so every blow is seen to count.
					local target = hit.power or hit
					coreShare = math.clamp(target.health / math.max(1, target.maxHealth), 0, 1)
					topBar.coreLabel.Text = `{if hit.power
						then "POWER STATION"
						else string.upper(hit.displayName)}: {math.ceil(coreShare * 100)}%`
					coreColor = COLOR_AMBER
				else
					topBar.coreLabel.Text = if isRuin
						then `CITIES FLATTENED: {broken}/{#cores}`
						else `CORES BROKEN: {broken}/{#cores}`
					coreShare = broken / #cores
					coreColor = if broken > 0 then COLOR_AMBER else COLOR_CYAN
				end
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
					topBar.coreLabel.Text = if isRuin then "YOUR CITY: LOST" else "YOUR CORE: LOST"
					coreColor = COLOR_RED
				else
					-- A city that has to come down whole has a power station like any other.
					local target = if core.power and not isRuin then core.power else core
					coreShare = math.clamp(target.health / math.max(1, target.maxHealth), 0, 1)
					topBar.coreLabel.Text = `{if isRuin
						then "YOUR CITY"
						elseif core.power then "POWER STATION"
						else "YOUR CORE"}: {math.ceil(coreShare * 100)}%`
					coreColor = if coreShare < 0.35
						then COLOR_RED
						elseif coreShare < 0.999 then COLOR_AMBER
						else COLOR_CYAN
				end
			end
			topBar.coreLabel.TextColor3 = coreColor
			local about = string.match(topBar.coreLabel.Text, "^[^:]*") or ""
			topBar.coreBar.Set(coreShare, coreColor, about ~= self._coreAbout)
			self._coreAbout = about
		end

		local maximum = snapshot.kaijuMaxHealth or 0
		topBar.hpGauge.Visible = snapshot.phase == "Active" and maximum > 0
		if topBar.hpGauge.Visible then
			local frac = math.clamp((snapshot.kaijuHealth or 0) / maximum, 0, 1)
			topBar.hpBar.Set(frac, COLOR_RED)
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
		topBar.timerLabel.TextColor3 = if snapshot.phase == "Active" and remaining <= 60
			then COLOR_RED
			else COLOR_TEXT

		if snapshot.phase ~= "Results" then
			again.SetShown(false)
		else
			local showing = self:_updateFinale(dt)
			resultsCard.frame.Visible = not showing and not PanelState.IsOpen()
			local isIn = LobbyContract.IsQueued(player)
			again.SetShown(resultsCard.frame.Visible and not isIn)
			resultsCard.footer.Text = if isIn
				then "You're in the next round!"
				else "Or step on the glowing pad to change your pick."
		end
	end)
end

function HudController:Destroy()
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
