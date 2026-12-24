--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local HudScale = require(script.Parent.Parent.HudScale)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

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

local AUTO_PICK_SECONDS = 12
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

	local meter = Instance.new("Frame")
	meter.Name = "BioEnergyBar"
	meter.AnchorPoint = Vector2.new(0, 1)
	meter.Position = UDim2.new(0, 12, 1, -16)
	meter.Size = UDim2.fromOffset(220, 42)
	meter.BackgroundColor3 = COLOR_BG
	meter.BackgroundTransparency = 0.16
	meter.BorderSizePixel = 0
	meter.Visible = false
	meter.Parent = gui
	addCorner(meter, 10)

	local meterLabel = Instance.new("TextLabel")
	meterLabel.Position = UDim2.fromOffset(10, 4)
	meterLabel.Size = UDim2.new(1, -20, 0, 18)
	meterLabel.BackgroundTransparency = 1
	meterLabel.Font = Enum.Font.GothamBlack
	meterLabel.TextXAlignment = Enum.TextXAlignment.Left
	meterLabel.TextSize = 12
	meterLabel.TextColor3 = COLOR_CYAN
	meterLabel.Text = "ENERGY 0/140"
	meterLabel.Parent = meter

	local fillBack = Instance.new("Frame")
	fillBack.Position = UDim2.fromOffset(10, 26)
	fillBack.Size = UDim2.new(1, -20, 0, 9)
	fillBack.BackgroundColor3 = Color3.fromRGB(36, 44, 58)
	fillBack.BorderSizePixel = 0
	fillBack.Parent = meter
	addCorner(fillBack, 5)

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = COLOR_CYAN
	fill.BorderSizePixel = 0
	fill.Parent = fillBack
	addCorner(fill, 5)

	local picker = Instance.new("Frame")
	picker.Name = "EvolutionPicker"
	picker.AnchorPoint = Vector2.new(0.5, 1)
	picker.Position = UDim2.new(0.5, 0, 1, -78)
	picker.Size = UDim2.fromOffset(510, 126)
	picker.BackgroundColor3 = COLOR_BG
	picker.BackgroundTransparency = 0.08
	picker.BorderSizePixel = 0
	picker.Visible = false
	picker.Parent = gui
	addCorner(picker, 14)

	local pStroke = Instance.new("UIStroke")
	pStroke.Color = COLOR_AMBER
	pStroke.Thickness = 2
	pStroke.Parent = picker

	local header = Instance.new("TextLabel")
	header.Position = UDim2.fromOffset(14, 6)
	header.Size = UDim2.new(1, -28, 0, 22)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBlack
	header.TextSize = 13
	header.TextColor3 = COLOR_AMBER
	header.Text = "EVOLUTION READY"
	header.Parent = picker

	-- Thumbs own the bottom corners on a touch screen, so everything moves up.
	HudScale.Attach(meter, 0.72)
	HudScale.Attach(picker, 0.72)
	HudScale.Bind(meter, function()
		local touch = HudScale.IsTouch()
		-- A phone has no room beside the round bar, so the meter goes below it.
		local top = if HudScale.IsCompact() then 50 else 6
		meter.AnchorPoint = Vector2.new(0, if touch then 0 else 1)
		meter.Position = if touch then UDim2.fromOffset(12, top) else UDim2.new(0, 12, 1, -16)
		picker.AnchorPoint = Vector2.new(0.5, if touch then 0 else 1)
		picker.Position = if touch
			then UDim2.new(0.5, 0, 0, if HudScale.IsCompact() then 50 else 64)
			else UDim2.new(0.5, 0, 1, -78)
	end)

	local cards = {} :: { TextButton }
	for i = 1, 3 do
		local btn = Instance.new("TextButton")
		btn.Position = UDim2.fromOffset(12 + (i - 1) * 164, 34)
		btn.Size = UDim2.fromOffset(156, 80)
		btn.BackgroundColor3 = COLOR_PANEL
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.AutoButtonColor = true
		btn.Parent = picker
		addCorner(btn, 10)

		local bTitle = Instance.new("TextLabel")
		bTitle.Name = "CardTitle"
		bTitle.Position = UDim2.fromOffset(8, 8)
		bTitle.Size = UDim2.new(1, -16, 0, 20)
		bTitle.BackgroundTransparency = 1
		bTitle.Font = Enum.Font.GothamBlack
		bTitle.TextScaled = true
		local titleSize = Instance.new("UITextSizeConstraint")
		titleSize.MaxTextSize = 13
		titleSize.Parent = bTitle
		bTitle.TextColor3 = COLOR_TEXT
		bTitle.Parent = btn

		local bDesc = Instance.new("TextLabel")
		bDesc.Name = "CardDesc"
		bDesc.Position = UDim2.fromOffset(8, 30)
		bDesc.Size = UDim2.new(1, -16, 0, 44)
		bDesc.BackgroundTransparency = 1
		bDesc.Font = Enum.Font.GothamMedium
		bDesc.TextWrapped = true
		bDesc.TextSize = 11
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

	local function refreshPending()
		local raw = player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionChoicesPending)
		local ids = parseIds(raw)
		self._pendingIds = ids
		syncPad(ids)
		if #ids > 0 then
			self._autoPickDeadline = os.clock() + AUTO_PICK_SECONDS
			for i, card in cards do
				local id = ids[i]
				local def = if id then EconomyContract.GetEvolutionDef(id) else nil
				card.Visible = def ~= nil
				if def then
					local title = card:FindFirstChild("CardTitle") :: TextLabel
					local desc = card:FindFirstChild("CardDesc") :: TextLabel
					title.Text = if HudScale.IsTouch()
						then def.title
						elseif onGamepad() then `{PAD_MARKS[i]} {def.title}`
						else `[{i}] {def.title}`
					title.TextColor3 = BRANCH_COLORS[def.branch] or COLOR_CYAN
					desc.Text = def.description
				end
			end
		else
			self._autoPickDeadline = 0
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
				picker.Visible = false
				return
			end
			local energy = player:GetAttribute(EconomyContract.PlayerAttribute.BioEnergy)
			local level = player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionLevel)
			local eVal = if type(energy) == "number" then energy else 0
			local lVal = if type(level) == "number" then level else 0
			local nextThresh = EconomyContract.EvolutionThresholds[lVal + 1]
			if nextThresh then
				meterLabel.Text = `ENERGY {eVal}/{nextThresh}  (Lv {lVal})`
				fill.Size = UDim2.fromScale(math.clamp(eVal / nextThresh, 0, 1), 1)
			else
				meterLabel.Text = `ENERGY {eVal}  (MAX Lv {lVal})`
				fill.Size = UDim2.fromScale(1, 1)
			end

			picker.Visible = #self._pendingIds > 0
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
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
	if self._screenGui then
		self._screenGui:Destroy()
		self._screenGui = nil
	end
end

return EvolutionController
