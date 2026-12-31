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
local ChooserController = require(script.Parent.ChooserController)
local Config = require(ReplicatedStorage.Shared.Config)
local JetContract = require(ReplicatedStorage.Shared.JetContract)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LocaleFit = require(script.Parent.Parent.LocaleFit)
local Look = require(script.Parent.Parent.Look)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local QueueController = require(script.Parent.QueueController)
local ResultsCard = require(script.Parent.Parent.ResultsCard)
local RoundHud = require(script.Parent.Parent.RoundHud)
local SpectateController = require(script.Parent.SpectateController)
local TutorialController = require(script.Parent.TutorialController)
local Realm = require(script.Parent.Parent.World.Realm)
local RoundLength = require(ReplicatedStorage.Shared.RoundLength)
local Types = require(ReplicatedStorage.Shared.Types)
local WalkControls = require(script.Parent.Parent.WalkControls)
local WinnerScene = require(script.Parent.Parent.Effects.WinnerScene)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type RoundSnapshot = Types.RoundSnapshot

local player = Players.LocalPlayer

local C, Face = Look.Color, Look.Face
local LEAVE_ASK_SECONDS = 4
local CLOCK_SECONDS = 0.1
-- How far from it the camera circles whatever decided the round.
local FINALE_REACH = 170
-- The winner is copied this long before the round is cleared away, and takes over as soon as the
-- kaiju itself has gone, or this long after that at the latest.
local WINNER_BEFORE, WINNER_AFTER = 0.8, 1
-- Somebody holding the stick over for this long wants the lobby.
local WALK_SECONDS = 0.3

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
	-- Whoever won, behind the results. Nil until it has been tried in this round.
	self._takeCar = nil :: ((at: Vector3, reach: number) -> boolean)?
	self._winner = WinnerScene.new(function(at, reach)
		local take = self._takeCar
		return take ~= nil and take(at, reach)
	end)
	self._giveBack = function() end
	self._hasWinner = nil :: boolean?
	self._walkedFor = 0
	self._settingsOpen = false
	return self
end

-- What takes a car out of the picture of whoever won. Whoever draws the streets knows them.
function HudController:SetTakeCar(take: (at: Vector3, reach: number) -> boolean)
	self._takeCar = take
end

-- What puts the camera back behind the player's own body (CameraController:TakeBack).
function HudController:SetCameraBack(giveBack: () -> ())
	self._giveBack = giveBack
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
			local city = WorldPlan.CityById(core.cityId)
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

function HudController:_endWinner()
	local wasOn = self._winner:IsOn()
	self._winner:End()
	if wasOn then
		self._giveBack()
	end
end

-- Circles the deciding moment for a few seconds before the results card, and then hands over to
-- whoever won. True as long as there is no room for the card.
function HudController:_updateFinale(dt: number, snapshot: RoundSnapshot): boolean
	local startedAt, focus = self._finaleStartedAt, self._finaleFocus
	local camera = Workspace.CurrentCamera
	if not startedAt or not focus or not camera then
		return false
	end
	local left = self._finaleSeconds - (os.clock() - startedAt)
	if left < WINNER_BEFORE and self._hasWinner == nil then
		-- A body that cannot be copied is no reason to keep anybody from the results.
		local isFine, isReady = pcall(self._winner.Prepare, self._winner, snapshot, focus)
		self._hasWinner = isFine and isReady
	end
	if self._hasWinner and left < 0 and (self._winner:IsClear() or left < -WINNER_AFTER) then
		self._finaleStartedAt = nil
		-- A stick that is still held from the fight is not somebody walking off.
		self._walkedFor = -math.huge
		self._winner:Start()
		return true
	elseif not self._hasWinner and left < 0.2 then
		self._finaleStartedAt = nil
		self._giveBack()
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

-- Until they shut the results or walk off. True while the winner has the screen alone.
function HudController:_updateWinner(dt: number, card: GuiObject): boolean
	if not self._winner:IsOn() then
		return false
	end
	local stick = WalkControls.Stick()
	self._walkedFor = if stick and stick.Magnitude > 0.5 then self._walkedFor + dt else 0
	if self._walkedFor > WALK_SECONDS then
		self:_endWinner()
		return false
	end
	local camera = Workspace.CurrentCamera
	local screen = if camera then camera.ViewportSize.Y else 0
	local below = screen
		- GuiService:GetGuiInset().Y
		- card.AbsolutePosition.Y
		- card.AbsoluteSize.Y
	self._winner:Step(if screen > 0 then below / screen else 1)
	return self._winner:Elapsed() < WinnerScene.Beat
		and player:GetAttribute("ReducedEffects") ~= true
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
	-- Which button opens it. A finger only has to tap it.
	local key = Instance.new("TextLabel")
	key.Name = "SettingsKey"
	key.AnchorPoint = Vector2.new(1, 0.5)
	key.Position = UDim2.new(1, -64, 0, 31)
	key.Size = UDim2.fromOffset(110, 18)
	key.BackgroundTransparency = 1
	key.FontFace = Look.Face.Strong
	key.TextSize = 14
	key.TextColor3 = C.White
	key.TextXAlignment = Enum.TextXAlignment.Right
	key.Parent = parent
	Look.Outline(key, 2)
	local function nameKey()
		local device = Buttons.Device()
		key.Visible = device ~= "Touch"
		key.Text =
			Buttons.Name(if device == "Gamepad" then Enum.KeyCode.ButtonSelect else Enum.KeyCode.M)
	end
	nameKey()
	InputKind.Changed:Connect(nameKey)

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

	-- Pulling back is up in a jet. Half of those who play want it the other way round.
	local flipBtn, tintFlip = makeToggle(4, "Strike", "Flip up and down in planes: OFF")
	flipBtn.Activated:Connect(function()
		local flips = player:GetAttribute(JetContract.FlipAttribute) ~= true
		player:SetAttribute(JetContract.FlipAttribute, flips)
		flipBtn.Text = `Flip up and down in planes: {if flips then "ON" else "OFF"}`
		tintFlip(if flips then C.Yellow else C.Steel)
	end)
	tintFlip(C.Steel)

	local controlsLabel = Instance.new("TextLabel")
	controlsLabel.Name = "ControlsSummary"
	controlsLabel.Position = UDim2.fromOffset(24, 346)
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
		drawer.Size = UDim2.fromOffset(340, if controlsLabel.Visible then 460 else 384)
		-- Beside the cog there, as under it the last line would be off the screen.
		drawer.Position = if HudScale.IsCompact()
			then UDim2.new(1, -62, 0, 6)
			else UDim2.new(1, -10, 0, 58)
	end)

	local function setSettingsOpen(open: boolean)
		-- One panel at a time, or a controller loses its place in the first.
		if
			open == self._settingsOpen
			or (open and (PanelState.IsOpen() or PanelState.JustClosed()))
		then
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
		-- So does getting out of the kaiju's fist, which takes the same buttons.
		player:GetAttributeChangedSignal(PanelState.Held):Connect(function()
			if player:GetAttribute(PanelState.Held) == true then
				setSettingsOpen(false)
				TutorialController.Close()
			end
		end),
	}
	local tutorialBtn = makeToggle(5, "Person", "How to play")
	tutorialBtn.Activated:Connect(function()
		setSettingsOpen(false)
		TutorialController.Open()
	end)

	-- A way out that does not mean leaving the game. Asked twice, as it cannot be undone.
	local leaveBtn, tintLeave = makeToggle(6, "Exit", "Leave the battle")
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
	local results = ResultsCard.New(screenGui, {
		again = function(side)
			QueueController.PlayAgain(side)
			QueueController.CloseResults()
		end,
		swap = function(side, isDuel)
			QueueController.SwapSides(side, isDuel)
			QueueController.CloseResults()
		end,
		change = function()
			QueueController.CloseResults()
			ChooserController.Open()
		end,
		lobby = QueueController.BackOut,
	})

	self._preferredInputConnection = InputKind.Changed:Connect(function()
		controlsLabel.Text = getControlsSummary()
	end)

	local function applySnapshot(snapshot: RoundSnapshot)
		player:SetAttribute("RoundActive", snapshot.phase == "Active")
		if snapshot.phase ~= "Results" then
			self._finaleStartedAt = nil
			self:_endWinner()
			self._sawActive = snapshot.phase == "Active"
		elseif self._sawActive then
			self._sawActive = false
			-- For whoever fought in it or was watching. Anybody else stays in the lobby.
			local focus: Vector3? = nil
			if (tookPart(snapshot) and not snapshot.hasQuit) or SpectateController.IsWatching() then
				focus, self._finaleReach = findFinaleFocus(snapshot)
			end
			self._finaleSeconds = RoundLength.Finale(snapshot.winnerTeam)
			self._finaleFocus = if focus and Realm.Has(focus) then focus else nil
			self._finaleStartedAt = os.clock()
			self._hasWinner = nil
		end
		if snapshot.phase == "Results" then
			results.Fill(snapshot)
			if snapshot.hasQuit then
				QueueController.CloseResults()
			elseif snapshot.card then
				QueueController.SetPlayed(snapshot.card.side)
			end
		else
			results.SetShown(false)
			player:SetAttribute(PanelState.Results, false)
			QueueController.OpenResults()
		end
		topBar.Update(snapshot)
	end

	self._unsubscribeRound = self._roundController:OnChanged(applySnapshot)

	local clock = CLOCK_SECONDS
	self._renderConnection = RunService.RenderStepped:Connect(function(dt)
		local snapshot = self._roundController:GetSnapshot() :: RoundSnapshot?
		if not snapshot then
			return
		end
		clock += dt
		-- The clock shows whole seconds. Only the finale moves.
		if clock < CLOCK_SECONDS and snapshot.phase ~= "Results" then
			return
		end
		clock = 0
		local remaining = self._roundController:GetRemainingSeconds()
		topBar.SetClock(
			if snapshot.endsAt then formatClock(remaining) else "--:--",
			snapshot.phase == "Active" and remaining <= 60
		)

		if snapshot.phase ~= "Results" then
			topBar.SetDone(false)
		else
			local showing = self:_updateFinale(dt, snapshot)
				or self:_updateWinner(dt, results.frame)
			-- The card takes the place of the kaiju's health, as it is in the lobby that it
			-- is read.
			topBar.SetDone(not showing or self._winner:IsOn())
			local isUp = not showing
				and not PanelState.IsOpen()
				and not QueueController.HasClosedResults()
				-- Already in line, from before this one ended.
				and not LobbyContract.IsQueued(player)
			if not showing and not isUp then
				self:_endWinner()
			end
			results.SetShown(isUp)
			-- Nor is there anything to press while the end of it plays.
			player:SetAttribute(PanelState.Results, isUp or showing)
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
	self:_endWinner()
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
