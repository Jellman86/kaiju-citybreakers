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
local Config = require(ReplicatedStorage.Shared.Config)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LocaleFit = require(script.Parent.Parent.LocaleFit)
local Look = require(script.Parent.Parent.Look)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local QueueController = require(script.Parent.QueueController)
local RoundHud = require(script.Parent.Parent.RoundHud)
local SpectateController = require(script.Parent.SpectateController)
local TutorialController = require(script.Parent.TutorialController)
local UiKit = require(script.Parent.Parent.UiKit)
local Realm = require(script.Parent.Parent.World.Realm)
local RoundLength = require(ReplicatedStorage.Shared.RoundLength)
local Types = require(ReplicatedStorage.Shared.Types)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type RoundSnapshot = Types.RoundSnapshot

local player = Players.LocalPlayer

local C, Face = Look.Color, Look.Face
local LEAVE_ASK_SECONDS = 4
-- How far from it the camera circles whatever decided the round.
local FINALE_REACH = 170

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

function HudController:_buildSettings(parent: ScreenGui)
	local gear = Instance.new("TextButton")
	gear.Name = "SettingsButton"
	gear.AnchorPoint = Vector2.new(1, 0)
	gear.Position = UDim2.new(1, -10, 0, 8)
	gear.Size = UDim2.fromOffset(46, 46)
	gear.Text = ""
	gear.Parent = parent
	Look.Dress(gear, "Info")
	local cog = Look.Icon(gear, "Cog", 28)
	cog.AnchorPoint = Vector2.new(0.5, 0.5)
	cog.Position = UDim2.fromScale(0.5, 0.46)
	Look.OnSide(cog, function()
		cog.ImageColor3 = Look.WordColor("Body")
	end)

	local drawer = Instance.new("Frame")
	drawer.Name = "SettingsDrawer"
	drawer.AnchorPoint = Vector2.new(1, 0)
	drawer.Position = UDim2.new(1, -10, 0, 58)
	HudScale.Attach(drawer, 0.82)
	drawer.Visible = false
	drawer.Active = true
	-- Above the minimap, which is in the same corner.
	local over = Instance.new("ScreenGui")
	over.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	over.Name = "SettingsHud"
	over.ResetOnSpawn = false
	over.DisplayOrder = 12
	over.ScreenInsets = parent.ScreenInsets
	over.Parent = parent.Parent
	self._settingsGui = over
	drawer.Parent = over
	Look.Dress(drawer, "Info")

	local header = Instance.new("TextLabel")
	header.Position = UDim2.fromOffset(24, 14)
	header.Size = UDim2.new(1, -48, 0, 28)
	header.BackgroundTransparency = 1
	header.TextXAlignment = Enum.TextXAlignment.Left
	header.TextSize = 24
	Look.Write(header, "Title")
	header.Text = "SETTINGS"
	header.Parent = drawer

	-- Yellow is on, grey is off, and red wants a second press.
	local function makeToggle(
		row: number,
		icon: string,
		labelText: string
	): (TextButton, (color: Color3) -> ())
		local btn = Instance.new("TextButton")
		btn.Position = UDim2.fromOffset(20, 50 + (row - 1) * 48)
		btn.Size = UDim2.new(1, -40, 0, 44)
		btn.FontFace = Face.Strong
		btn.TextSize = 17
		btn.TextXAlignment = Enum.TextXAlignment.Left
		btn.Text = labelText
		btn.Parent = drawer
		local skin = Look.Dress(btn, "Button", C.Yellow)
		local words = skin.words :: TextLabel
		words.Position = UDim2.fromOffset(52, 0)
		words.Size = UDim2.new(1, -60, 1, -3)
		local picture = Look.Icon(btn, icon, 26, C.Ink)
		picture.Position = UDim2.new(0, 15, 0.5, -15)
		local function tint(color: Color3)
			skin.Tint(color)
			btn.TextColor3 = Look.On(color)
			picture.ImageColor3 = Look.On(color)
		end
		tint(C.Yellow)
		return btn, tint
	end

	local reducedBtn, tintReduced = makeToggle(1, "Boom", "Fewer flashes: OFF")
	reducedBtn.Activated:Connect(function()
		self._reducedEffects = not self._reducedEffects
		player:SetAttribute("ReducedEffects", self._reducedEffects)
		reducedBtn.Text = `Fewer flashes: {if self._reducedEffects then "ON" else "OFF"}`
		tintReduced(if self._reducedEffects then C.Yellow else C.Steel)
	end)
	tintReduced(C.Steel)

	local volBtn, tintVolume = makeToggle(2, "Sound", "Sound: 100%")
	volBtn.Activated:Connect(function()
		self._sfxVolume = if self._sfxVolume == 1
			then 0.5
			elseif self._sfxVolume == 0.5 then 0
			else 1
		player:SetAttribute("SfxVolume", self._sfxVolume)
		volBtn.Text = if self._sfxVolume == 0
			then "Sound: OFF"
			else `Sound: {math.round(self._sfxVolume * 100)}%`
		tintVolume(if self._sfxVolume == 0 then C.Steel else C.Yellow)
	end)

	local guideBtn, tintGuide = makeToggle(3, "Look", "Show me what to do: ON")
	guideBtn.Activated:Connect(function()
		local off = player:GetAttribute("GuideOff") ~= true
		player:SetAttribute("GuideOff", off)
		guideBtn.Text = `Show me what to do: {if off then "OFF" else "ON"}`
		tintGuide(if off then C.Steel else C.Yellow)
	end)

	local controlsLabel = Instance.new("TextLabel")
	controlsLabel.Name = "ControlsSummary"
	controlsLabel.Position = UDim2.fromOffset(24, 298)
	controlsLabel.Size = UDim2.new(1, -48, 0, 66)
	controlsLabel.BackgroundTransparency = 1
	controlsLabel.TextWrapped = true
	controlsLabel.TextXAlignment = Enum.TextXAlignment.Left
	controlsLabel.TextYAlignment = Enum.TextYAlignment.Top
	controlsLabel.TextSize = 13
	Look.Write(controlsLabel, "Quiet")
	controlsLabel.Text = getControlsSummary()
	controlsLabel.Parent = drawer
	-- Their licence (CC BY 3.0) asks for this where the icons are used.
	local credit = Instance.new("TextLabel")
	credit.Name = "Credit"
	credit.AnchorPoint = Vector2.new(0, 1)
	credit.Position = UDim2.new(0, 24, 1, -12)
	credit.Size = UDim2.new(1, -48, 0, 28)
	credit.BackgroundTransparency = 1
	credit.TextWrapped = true
	credit.TextXAlignment = Enum.TextXAlignment.Left
	credit.TextSize = 11
	Look.Write(credit, "Quiet")
	credit.Text = "Icons: game-icons.net, CC BY 3.0. Lorc, Delapouite, Sbed, Skoll, Quoting."
	credit.Parent = drawer
	-- A phone has no room for the controls, and its buttons say what they do.
	HudScale.Bind(drawer, function()
		controlsLabel.Visible = not HudScale.IsCompact()
		drawer.Size = UDim2.fromOffset(340, if controlsLabel.Visible then 412 else 336)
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
	local tutorialBtn = makeToggle(4, "Person", "How to play")
	tutorialBtn.Activated:Connect(function()
		setSettingsOpen(false)
		TutorialController.Open()
	end)

	-- A way out that does not mean leaving the game. Asked twice, as it cannot be undone.
	local leaveBtn, tintLeave = makeToggle(5, "Exit", "Leave the battle")
	local leaveAskedAt = -math.huge
	local function describeLeave()
		local canLeave = player:GetAttribute("RoundActive") == true
			and not PlayerRole.IsSpectator(player)
		local asked = os.clock() - leaveAskedAt < LEAVE_ASK_SECONDS
		leaveBtn.Active = canLeave
		leaveBtn.Selectable = canLeave
		tintLeave(if not canLeave then C.Steel elseif asked then C.Red else C.Yellow)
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
	card.Size = UDim2.fromOffset(560, 330)
	card.Visible = false
	card.Parent = parent
	Look.Dress(card, "Ink")
	HudScale.Attach(card, 0.68)
	HudScale.Bind(card, function()
		-- Just under the top bar, which grows on a television.
		card.Position = UDim2.new(0.5, 0, 0, 152 * HudScale.Get(0.68))
	end)
	-- Whoever won it leaves their mark across the top.
	local scratches = Look.Shape(card, "Scratches", accent)
	scratches.AnchorPoint = Vector2.new(0.5, 0.5)
	scratches.Position = UDim2.fromOffset(280, 34)
	scratches.Size = UDim2.fromOffset(600, 116)
	scratches.ZIndex = 1

	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Position = UDim2.fromOffset(18, -4)
	title.Size = UDim2.new(1, -36, 0, 74)
	title.BackgroundTransparency = 1
	title.FontFace = Face.Shout
	title.TextSize = 62
	title.TextColor3 = C.Bone
	title.Rotation = -2
	title.ZIndex = 2
	title.Parent = card
	Look.Outline(title, 6)

	local body = Instance.new("TextLabel")
	body.Name = "Body"
	body.Position = UDim2.fromOffset(36, 88)
	body.Size = UDim2.new(1, -72, 0, 126)
	body.BackgroundTransparency = 1
	body.FontFace = Face.Body
	body.TextSize = 22
	body.TextWrapped = true
	body.TextColor3 = C.Bone
	body.Parent = card

	local footer = Instance.new("TextLabel")
	footer.Name = "Footer"
	footer.Position = UDim2.new(0, 30, 1, -46)
	footer.Size = UDim2.new(1, -60, 0, 24)
	footer.BackgroundTransparency = 1
	footer.FontFace = Face.Body
	footer.TextSize = 16
	footer.TextColor3 = C.Ash
	footer.Parent = card

	return {
		frame = card,
		title = title,
		scratches = scratches,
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
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.Name = "CitybreakersHud"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = false
	screenGui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	screenGui.ClipToDeviceSafeArea = true
	screenGui.Parent = player:WaitForChild("PlayerGui")
	self._screenGui = screenGui

	local topBar = RoundHud.New(screenGui)
	local controlsLabel = self:_buildSettings(screenGui)
	local resultsCard = self:_buildOverlayCard(screenGui, "ResultsCard", C.Yellow)

	local again = UiKit.KeyButton(
		resultsCard.frame,
		"PlayAgain",
		"PLAY AGAIN",
		Enum.KeyCode.Return,
		Enum.KeyCode.ButtonY,
		C.Yellow,
		QueueController.PlayAgain
	)
	again.button.AnchorPoint = Vector2.new(0.5, 1)
	again.button.Position = UDim2.new(0.5, 0, 1, -52)
	again.button.Size = UDim2.fromOffset(260, 58)
	again.button.TextSize = 26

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
		if snapshot.phase == "Results" then
			resultsCard.frame.Visible = true
			local winner = snapshot.winnerTeam or "None"
			local wasKaiju = snapshot.kaijuUserId == player.UserId
			local side = if winner == "Kaiju" then "THE KAIJU" else "THE COMMANDERS"
			if winner == "None" then
				resultsCard.title.Text = "ROUND OVER"
			elseif tookPart(snapshot) then
				local won = (winner == "Kaiju") == wasKaiju
				resultsCard.title.Text = if won then "YOU WON!" else `{side} WON`
				resultsCard.scratches.ImageColor3 = if won then C.Yellow else C.Red
			else
				resultsCard.title.Text = `{side} WON`
				resultsCard.scratches.ImageColor3 = if winner == "Kaiju" then C.Red else C.Yellow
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
			LocaleFit.SetTextSize(resultsCard.body, if #lines > 3 then 18 else 22)
			for index, line in lines do
				lines[index] = Say(line)
			end
			resultsCard.body.Text = table.concat(lines, "\n")
		else
			resultsCard.frame.Visible = false
		end
		topBar.Update(snapshot)
	end

	self._unsubscribeRound = self._roundController:OnChanged(applySnapshot)

	self._renderConnection = RunService.RenderStepped:Connect(function(dt)
		local snapshot = self._roundController:GetSnapshot() :: RoundSnapshot?
		if not snapshot then
			return
		end
		local remaining = self._roundController:GetRemainingSeconds()
		topBar.SetClock(
			if snapshot.endsAt then formatClock(remaining) else "--:--",
			snapshot.phase == "Active" and remaining <= 60
		)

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
