--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Bar = require(script.Parent.Parent.Bar)
local HudScale = require(script.Parent.Parent.HudScale)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)

local player = Players.LocalPlayer

local COLOR_BG = Color3.fromRGB(13, 18, 28)
local COLOR_PANEL = Color3.fromRGB(22, 32, 48)
local COLOR_CYAN = Color3.fromRGB(53, 225, 211)
local COLOR_AMBER = Color3.fromRGB(255, 188, 62)
local COLOR_TEXT = Color3.fromRGB(241, 245, 249)
local COLOR_MUTED = Color3.fromRGB(165, 182, 204)

local BRANCH_COLORS = {
	Siege = Color3.fromRGB(255, 128, 64),
	Juggernaut = Color3.fromRGB(72, 214, 138),
	Mobility = Color3.fromRGB(53, 225, 211),
}

-- Long enough to finish a fight first.
local AUTO_PICK_SECONDS = 25
-- How long the cards stay up when somebody only wants to see what is coming.
local PEEK_SECONDS = 12
-- How far the attack buttons come in from the right edge of a phone.
local COMPACT_BUTTONS = 210
local PICK_KEYS: { [Enum.KeyCode]: number } = {
	[Enum.KeyCode.One] = 1,
	[Enum.KeyCode.Two] = 2,
	[Enum.KeyCode.Three] = 3,
}
local PAD_KEYS = { Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadDown, Enum.KeyCode.DPadRight }
local PAD_MARKS = table.freeze({ "◀", "▼", "▶" })

local function onGamepad(): boolean
	return InputKind.Get() == Enum.PreferredInput.Gamepad
end

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function parseIds(raw: any): { string }
	local out = {} :: { string }
	if type(raw) ~= "string" or raw == "" then
		return out
	end
	for part in string.gmatch(raw, "[^,]+") do
		table.insert(out, part)
	end
	return out
end

local METER_WIDTH, METER_MINIMUM = 268, 180
-- Of the round's bar in the middle of the top edge.
local TOP_BAR_WIDTH = 580

local EvolutionController = {}
EvolutionController.__index = EvolutionController

function EvolutionController.new(evolutionSelectRemote: RemoteEvent, roundController: any)
	local self = setmetatable({}, EvolutionController)
	self._remote = evolutionSelectRemote
	self._roundController = roundController
	self._screenGui = nil :: ScreenGui?
	self._pendingIds = {} :: { string }
	self._autoPickDeadline = 0
	self._pad = nil :: any
	self._standingPad = nil :: any
	self._peekUntil = 0
	self._connections = {} :: { RBXScriptConnection }
	return self
end

function EvolutionController:_choose(evolutionId: string)
	if #self._pendingIds == 0 then
		return
	end
	self._remote:FireServer({ evolutionId = evolutionId })
	table.clear(self._pendingIds)
	self._autoPickDeadline = 0
end

function EvolutionController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "KaijuEvolutionHud"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ClipToDeviceSafeArea = true
	gui.DisplayOrder = 10
	gui.Parent = player:WaitForChild("PlayerGui")
	self._screenGui = gui

	-- Always there, and pressing it shows what comes next: nobody can want an
	-- evolution they have never been shown.
	local meter = Instance.new("TextButton")
	meter.Name = "BioEnergyBar"
	meter.Text = ""
	meter.AutoButtonColor = false
	meter.AnchorPoint = Vector2.new(0, 1)
	meter.Position = UDim2.new(0, 12, 1, -16)
	meter.Size = UDim2.fromOffset(METER_WIDTH, 44)
	meter.BackgroundColor3 = COLOR_BG
	meter.BackgroundTransparency = 0.16
	meter.BorderSizePixel = 0
	meter.Visible = false
	meter.Parent = gui
	MarkerLayer.KeepClear(meter)
	addCorner(meter, 10)

	local meterLabel = Instance.new("TextLabel")
	meterLabel.Position = UDim2.fromOffset(10, 4)
	meterLabel.Size = UDim2.new(1, -84, 0, 18)
	meterLabel.BackgroundTransparency = 1
	meterLabel.Font = Enum.Font.GothamBlack
	meterLabel.TextXAlignment = Enum.TextXAlignment.Left
	meterLabel.TextSize = 13
	meterLabel.TextTruncate = Enum.TextTruncate.AtEnd
	meterLabel.TextColor3 = COLOR_CYAN
	meterLabel.Text = "EVOLVE 0/140"
	meterLabel.Parent = meter

	-- One for every evolution there is to win, lit once it is won.
	local pips = {} :: { Frame }
	for index = 1, #EconomyContract.EvolutionThresholds do
		local pip = Instance.new("Frame")
		pip.Name = `Pip{index}`
		pip.AnchorPoint = Vector2.new(1, 0.5)
		pip.Position =
			UDim2.new(1, -12 - (#EconomyContract.EvolutionThresholds - index) * 19, 0, 14)
		pip.Size = UDim2.fromOffset(12, 12)
		pip.Rotation = 45
		pip.BorderSizePixel = 0
		pip.Parent = meter
		addCorner(pip, 3)
		pips[index] = pip
	end

	local meterStroke = Instance.new("UIStroke")
	meterStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	meterStroke.Color = COLOR_AMBER
	meterStroke.Thickness = 2
	meterStroke.Transparency = 1
	meterStroke.Parent = meter

	local bar = Bar.New(meter, UDim2.fromOffset(10, 27), UDim2.new(1, -20, 0, 9))

	local picker = Instance.new("Frame")
	picker.Name = "EvolutionPicker"
	picker.AnchorPoint = Vector2.new(0.5, 1)
	picker.Position = UDim2.new(0.5, 0, 1, -78)
	picker.Size = UDim2.fromOffset(636, 150)
	picker.BackgroundColor3 = COLOR_BG
	picker.BackgroundTransparency = 0.08
	picker.BorderSizePixel = 0
	picker.Visible = false
	picker.Parent = gui
	MarkerLayer.KeepClear(picker)
	addCorner(picker, 14)

	local pStroke = Instance.new("UIStroke")
	pStroke.Color = COLOR_AMBER
	pStroke.Thickness = 2
	pStroke.Parent = picker

	local header = Instance.new("TextLabel")
	header.Position = UDim2.fromOffset(14, 6)
	header.Size = UDim2.new(1, -28, 0, 26)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBlack
	header.TextSize = 16
	header.TextColor3 = COLOR_AMBER
	header.Text = "EVOLUTION READY"
	header.Parent = picker

	-- Thumbs own the bottom corners on a touch screen, so everything moves up.
	HudScale.Attach(meter, 0.72)
	local pickerScale = Instance.new("UIScale")
	pickerScale.Parent = picker
	local function place()
		local touch = HudScale.IsTouch()
		-- A phone has no room beside the round bar, so the meter goes below it.
		local top = if HudScale.IsCompact() then 50 else 6
		meter.AnchorPoint = Vector2.new(0, if touch then 0 else 1)
		meter.Position = if touch then UDim2.fromOffset(12, top) else UDim2.new(0, 12, 1, -16)
		-- An iPad leaves it less room beside that bar than a phone or a monitor does.
		local beside = (gui.AbsoluteSize.X - TOP_BAR_WIDTH) / 2 - 12 - 8
		meter.Size = UDim2.fromOffset(
			if touch and not HudScale.IsCompact()
				then math.clamp(beside, METER_MINIMUM, METER_WIDTH)
				else METER_WIDTH,
			44
		)
		pickerScale.Scale = HudScale.Get(0.72)
		if touch and HudScale.IsCompact() then
			-- Left of the attack buttons, which reach this high on a phone.
			picker.AnchorPoint = Vector2.new(1, 0)
			picker.Position = UDim2.new(1, -COMPACT_BUTTONS, 0, 50)
			-- And no wider than what is left of the narrowest screens.
			local room = gui.AbsoluteSize.X - COMPACT_BUTTONS - 12
			pickerScale.Scale = math.clamp(room / picker.Size.X.Offset, 0.4, HudScale.Get(0.72))
		else
			picker.AnchorPoint = Vector2.new(0.5, if touch then 0 else 1)
			picker.Position = if touch
				then UDim2.new(0.5, 0, 0, 64)
				else UDim2.new(0.5, 0, 1, -78 * HudScale.Get(0.72))
		end
	end
	HudScale.Bind(meter, place)
	table.insert(self._connections, gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place))

	local function showPicker(shown: boolean)
		if picker.Visible ~= shown then
			picker.Visible = shown
			player:SetAttribute(PanelState.CardsUp, shown)
		end
	end

	local cards = {} :: { TextButton }
	for i = 1, 3 do
		local btn = Instance.new("TextButton")
		btn.Position = UDim2.fromOffset(12 + (i - 1) * 206, 38)
		btn.Size = UDim2.fromOffset(200, 100)
		btn.BackgroundColor3 = COLOR_PANEL
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = true
		btn.Parent = picker
		addCorner(btn, 10)

		local bTitle = Instance.new("TextLabel")
		bTitle.Name = "CardTitle"
		bTitle.Position = UDim2.fromOffset(8, 8)
		bTitle.Size = UDim2.new(1, -16, 0, 22)
		bTitle.BackgroundTransparency = 1
		bTitle.Font = Enum.Font.GothamBlack
		bTitle.TextScaled = true
		local titleSize = Instance.new("UITextSizeConstraint")
		titleSize.MaxTextSize = 16
		titleSize.Parent = bTitle
		bTitle.TextColor3 = COLOR_TEXT
		bTitle.Parent = btn

		local bDesc = Instance.new("TextLabel")
		bDesc.Name = "CardDesc"
		bDesc.Position = UDim2.fromOffset(8, 34)
		bDesc.Size = UDim2.new(1, -16, 0, 60)
		bDesc.BackgroundTransparency = 1
		bDesc.Font = Enum.Font.GothamMedium
		bDesc.TextWrapped = true
		bDesc.TextSize = 14
		bDesc.TextColor3 = COLOR_MUTED
		bDesc.Parent = btn

		btn.Activated:Connect(function()
			local id = self._pendingIds[i]
			if id then
				self:_choose(id)
			end
		end)
		table.insert(cards, btn)
	end

	local function syncPad(ids: { string })
		if self._pad then
			self._pad:Close()
			self._pad = nil
		end
		if #ids == 0 then
			return
		end
		local actions = {} :: { ActionPad.Action }
		for index, id in ids do
			local definition = EconomyContract.GetEvolutionDef(id)
			if definition and PAD_KEYS[index] then
				table.insert(actions, {
					id = `evolve{index}`,
					label = string.upper(definition.title),
					pad = { PAD_KEYS[index] },
					quiet = true,
					pressed = function()
						self:_choose(id)
					end,
				})
			end
		end
		self._pad = ActionPad.Open("Evolution", ActionPad.Priority.Menu, actions)
	end

	local function drawCards(ids: { string }, ready: boolean)
		for i, card in cards do
			local id = ids[i]
			local def = if id then EconomyContract.GetEvolutionDef(id) else nil
			card.Visible = def ~= nil
			card.AutoButtonColor = ready
			card.BackgroundTransparency = if ready then 0 else 0.45
			if def then
				local title = card:FindFirstChild("CardTitle") :: TextLabel
				local desc = card:FindFirstChild("CardDesc") :: TextLabel
				title.Text = if HudScale.IsTouch() or not ready
					then def.title
					elseif onGamepad() then `{PAD_MARKS[i]} {def.title}`
					else `[{i}] {def.title}`
				title.TextColor3 = BRANCH_COLORS[def.branch] or COLOR_CYAN
				desc.Text = def.description
			end
		end
	end

	local function refreshPending()
		local raw = player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionChoicesPending)
		local ids = parseIds(raw)
		self._pendingIds = ids
		self._peekUntil = 0
		syncPad(ids)
		if #ids > 0 then
			self._autoPickDeadline = os.clock() + AUTO_PICK_SECONDS
			drawCards(ids, true)
			Sfx.Play("Upgrade")
		else
			self._autoPickDeadline = 0
		end
	end

	local function peek()
		if #self._pendingIds > 0 then
			return
		elseif os.clock() < self._peekUntil then
			self._peekUntil = 0
			return
		end
		local owned =
			parseIds(player:GetAttribute(EconomyContract.PlayerAttribute.UnlockedEvolutions))
		drawCards(
			EconomyContract.NextEvolutions(function(id)
				return table.find(owned, id) ~= nil
			end),
			false
		)
		self._peekUntil = os.clock() + PEEK_SECONDS
	end
	meter.Activated:Connect(peek)

	local function syncStandingPad(wanted: boolean)
		if wanted and not self._standingPad then
			self._standingPad = ActionPad.Open("Evolve", ActionPad.Priority.OnFoot, {
				{
					id = "evolve",
					label = "EVOLVE",
					keys = { Enum.KeyCode.V },
					pad = { Enum.KeyCode.DPadDown },
					pressed = peek,
				},
			})
		elseif not wanted and self._standingPad then
			self._standingPad:Close()
			self._standingPad = nil
		end
	end

	table.insert(
		self._connections,
		player
			:GetAttributeChangedSignal(EconomyContract.PlayerAttribute.EvolutionChoicesPending)
			:Connect(refreshPending)
	)
	table.insert(
		self._connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed or #self._pendingIds == 0 or PanelState.IsOpen() then
				return
			end
			local slot = PICK_KEYS[input.KeyCode]
			if slot and self._pendingIds[slot] then
				self:_choose(self._pendingIds[slot])
			end
		end)
	)
	table.insert(
		self._connections,
		RunService.RenderStepped:Connect(function()
			local snapshot = self._roundController:GetSnapshot()
			local show = snapshot ~= nil
				and snapshot.phase == "Active"
				and PlayerRole.IsKaiju(player)
			meter.Visible = show
			if not show then
				showPicker(false)
				self._peekUntil = 0
				syncStandingPad(false)
				return
			end
			local energy = player:GetAttribute(EconomyContract.PlayerAttribute.BioEnergy)
			local level = player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionLevel)
			local eVal = if type(energy) == "number" then energy else 0
			local lVal = if type(level) == "number" then level else 0
			local nextThresh = EconomyContract.EvolutionThresholds[lVal + 1]
			local ready = #self._pendingIds > 0
			local restUntil =
				player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionRestUntil)
			local resting = math.ceil(
				(if type(restUntil) == "number" then restUntil else 0)
					- workspace:GetServerTimeNow()
			)
			if ready then
				meterLabel.Text = "EVOLVE NOW"
				bar.Set(1, COLOR_AMBER)
			elseif nextThresh and resting > 0 then
				meterLabel.Text = `RESTING {resting}`
				bar.Set(1 - resting / EconomyContract.EvolutionRestSeconds, COLOR_MUTED)
			elseif nextThresh then
				meterLabel.Text = `EVOLVE {eVal}/{nextThresh}`
				bar.Set(eVal / nextThresh, COLOR_CYAN)
			else
				meterLabel.Text = "FULLY EVOLVED"
				bar.Set(1, COLOR_CYAN)
			end
			meterLabel.TextColor3 = if ready then COLOR_AMBER else COLOR_CYAN
			meterStroke.Transparency = if ready then 0.5 + 0.5 * math.sin(os.clock() * 6) else 1
			for index, pip in pips do
				pip.BackgroundColor3 = if index <= lVal then COLOR_AMBER else COLOR_MUTED
				pip.BackgroundTransparency = if index <= lVal then 0 else 0.65
			end
			syncStandingPad(nextThresh ~= nil)

			local peeking = not ready
				and nextThresh ~= nil
				and os.clock() < self._peekUntil
				and not PanelState.IsOpen()
			showPicker(ready or peeking)
			pStroke.Color = if ready then COLOR_AMBER else COLOR_MUTED
			header.TextColor3 = if ready then COLOR_AMBER else COLOR_TEXT
			if peeking and nextThresh then
				header.Text = if resting > 0
					then "NEXT EVOLUTION • Rest first. Then smash buildings for energy"
					else `NEXT EVOLUTION • Smash buildings for {math.max(
						0,
						nextThresh - eVal
					)} more energy`
			end
			-- They share a corner on a phone.
			meter.Visible = not (picker.Visible and HudScale.IsCompact())
			if #self._pendingIds > 0 and self._autoPickDeadline > 0 then
				local rem = math.max(0, math.ceil(self._autoPickDeadline - os.clock()))
				local how = if HudScale.IsTouch()
					then "Tap a card"
					elseif onGamepad() then "D-pad left, down or right"
					else "Press 1, 2 or 3"
				header.Text = `EVOLUTION READY • {how} ({rem}s)`
				if rem <= 0 then
					self:_choose(self._pendingIds[1])
				end
			end
		end)
	)
	refreshPending()
end

function EvolutionController:Destroy()
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
	for _, name in { "_pad", "_standingPad" } do
		if self[name] then
			self[name]:Close()
			self[name] = nil
		end
	end
	if self._screenGui then
		self._screenGui:Destroy()
		self._screenGui = nil
	end
end

return EvolutionController
