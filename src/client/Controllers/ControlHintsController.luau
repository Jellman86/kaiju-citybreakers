--!strict

-- The controls that work right now, bottom left: a D-pad drawing and button
-- symbols for a gamepad, keys for a keyboard. Touch screens show nothing here,
-- because their buttons are already on the screen with their names on.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local HudScale = require(script.Parent.Parent.HudScale)
local Look = require(script.Parent.Parent.Look)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole =
	require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PlayerRole"))

local player = Players.LocalPlayer

local ROW = 27
local CAP = 22
local PAD_WIDTH = 262
local PAD_HEIGHT = 124

local KEY = Enum.KeyCode
type Arm = { key: Enum.KeyCode, box: Frame, label: TextLabel }

-- Always from the top in this order, whichever controller spoke up first. Whatever is not
-- here comes after them, as it is.
local ORDER: { [string]: number } = table.freeze({
	fire = 1,
	aim = 2,
	missile = 3,
	weapon = 4,
	jump = 5,
	jet = 6,
	sprint = 7,
})

-- The hints with a row of their own: all but what the drawing of the D-pad shows.
local function rowsOf(gamepad: boolean): { ActionPad.Hint }
	local found = {} :: { { hint: ActionPad.Hint, place: number } }
	for index, hint in ActionPad.Hints(gamepad) do
		if string.sub(hint.key.Name, 1, 4) ~= "DPad" then
			table.insert(found, { hint = hint, place = ORDER[hint.id] or 100 + index })
		end
	end
	table.sort(found, function(a, b)
		return a.place < b.place
	end)
	local hints = {} :: { ActionPad.Hint }
	for _, one in found do
		table.insert(hints, one.hint)
	end
	return hints
end

local ControlHintsController = {}

local function text(parent: Instance, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = Look.Face.Strong
	label.TextSize = size
	label.TextColor3 = Look.Color.White
	Look.Outline(label, 2)
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Parent = parent
	return label
end

-- A cross with the name of what each arm does beside it.
local function buildDpad(parent: Instance): (Frame, { Arm })
	local frame = Instance.new("Frame")
	frame.Name = "DPad"
	frame.Size = UDim2.fromOffset(PAD_WIDTH, PAD_HEIGHT)
	frame.BackgroundTransparency = 1
	frame.LayoutOrder = 1
	frame.Parent = parent
	local centre = Vector2.new(PAD_WIDTH / 2, PAD_HEIGHT / 2)
	local hub = Instance.new("Frame")
	hub.AnchorPoint = Vector2.new(0.5, 0.5)
	hub.Position = UDim2.fromOffset(centre.X, centre.Y)
	hub.Size = UDim2.fromOffset(26, 26)
	hub.BackgroundColor3 = Look.Color.Ink
	hub.BorderSizePixel = 0
	hub.Parent = frame
	local arms = {} :: { Arm }
	for _, entry in
		{
			{ key = KEY.DPadUp, way = Vector2.new(0, -1) },
			{ key = KEY.DPadDown, way = Vector2.new(0, 1) },
			{ key = KEY.DPadLeft, way = Vector2.new(-1, 0) },
			{ key = KEY.DPadRight, way = Vector2.new(1, 0) },
		}
	do
		local box = Instance.new("Frame")
		box.AnchorPoint = Vector2.new(0.5, 0.5)
		box.Position = UDim2.fromOffset(centre.X + entry.way.X * 25, centre.Y + entry.way.Y * 25)
		box.Size = UDim2.fromOffset(26, 26)
		box.BorderSizePixel = 0
		box.BackgroundColor3 = Look.Color.Yellow
		box.Parent = frame
		local edge = Instance.new("UIStroke")
		edge.Color = Look.Color.Ink
		edge.Thickness = 3
		edge.LineJoinMode = Enum.LineJoinMode.Miter
		edge.Parent = box
		local arrow = Look.Shape(box, "Chevron", Look.Color.Ink)
		arrow.Size = UDim2.fromOffset(18, 18)
		arrow.AnchorPoint = Vector2.new(0.5, 0.5)
		arrow.Position = UDim2.fromScale(0.5, 0.5)
		arrow.Rotation = math.deg(math.atan2(entry.way.X, -entry.way.Y))
		local label = text(frame, 14)
		if entry.way.X == 0 then
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromOffset(centre.X, centre.Y + entry.way.Y * 50)
			label.Size = UDim2.fromOffset(200, 16)
		else
			label.AnchorPoint = Vector2.new(if entry.way.X < 0 then 1 else 0, 0.5)
			label.Position = UDim2.fromOffset(centre.X + entry.way.X * 42, centre.Y)
			label.Size = UDim2.fromOffset(centre.X - 44, 30)
			label.TextWrapped = true
			label.TextXAlignment = if entry.way.X < 0
				then Enum.TextXAlignment.Right
				else Enum.TextXAlignment.Left
		end
		table.insert(arms, { key = entry.key, box = box, label = label })
	end
	return frame, arms
end

function ControlHintsController.Start()
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "ControlHintsHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local card = Instance.new("Frame")
	card.Name = "Controls"
	card.AnchorPoint = Vector2.new(0, 1)
	card.AutomaticSize = Enum.AutomaticSize.XY
	-- No box behind them: the words carry their own outline.
	card.BackgroundTransparency = 1
	card.Parent = gui
	local padding = Instance.new("UIPadding")
	for _, side in { "PaddingLeft", "PaddingRight", "PaddingTop", "PaddingBottom" } do
		(padding :: any)[side] = UDim.new(0, 8)
	end
	padding.Parent = card
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 2)
	list.Parent = card
	HudScale.Attach(card, 0.75)
	local dpad, arms = buildDpad(card)
	gui.Parent = player:WaitForChild("PlayerGui")
	-- It grows and shrinks with what you can do, so no marker may guess its size.
	MarkerLayer.KeepClear(card)

	local rows = {} :: { { frame: Frame, cap: Buttons.Cap, label: TextLabel } }
	local function rowAt(index: number)
		local existing = rows[index]
		if existing then
			return existing
		end
		local frame = Instance.new("Frame")
		frame.Name = `Row{index}`
		frame.LayoutOrder = 10 + index
		frame.BackgroundTransparency = 1
		frame.Size = UDim2.fromOffset(196, ROW)
		frame.Parent = card
		local cap = Buttons.CreateCap(frame, CAP, nil)
		cap.frame.AnchorPoint = Vector2.new(0, 0.5)
		cap.frame.Position = UDim2.fromScale(0, 0.5)
		local label = text(frame, 16)
		label.AnchorPoint = Vector2.new(0, 0.5)
		label.TextXAlignment = Enum.TextXAlignment.Left
		local row = { frame = frame, cap = cap, label = label }
		rows[index] = row
		return row
	end

	local function draw()
		local device = Buttons.Device()
		local active = player:GetAttribute("RoundActive") == true
			and device ~= "Touch"
			-- Not TakesInput: that stays true for a moment after a panel closes, and
			-- nothing would ask again when the moment has passed.
			and not PanelState.IsOpen()
			and not PanelState.IsDown()
			and player:GetAttribute("NeedsEvacuation") ~= true
			and (PlayerRole.IsHuman(player) or PlayerRole.IsKaiju(player))
		gui.Enabled = active
		if not active then
			return
		end
		-- A commander keeps their health in this corner.
		local up = if PlayerRole.IsKaiju(player)
			then 14
			else 24 + math.round(84 * HudScale.Get(0.75))
		card.Position = UDim2.new(0, 12, 1, -up)
		local gamepad = device == "Gamepad"
		dpad.Visible = gamepad
		local labels = ActionPad.Labels(gamepad)
		for _, arm in arms do
			local label = labels[arm.key]
			arm.label.Text = label or ""
			-- A direction that does nothing is not drawn.
			arm.box.Visible = label ~= nil
		end
		local count = 0
		for _, hint in rowsOf(gamepad) do
			if labels[hint.key] then
				count += 1
				local row = rowAt(count)
				row.cap.Set(hint.key)
				local width = row.cap.frame.Size.X.Offset + 8
				row.label.Position = UDim2.new(0, width, 0.5, 0)
				row.label.Size = UDim2.new(1, -width, 1, 0)
				row.label.Text = hint.label
				row.frame.Visible = true
			end
		end
		for index = count + 1, #rows do
			rows[index].frame.Visible = false
		end
		card.Visible = gamepad or count > 0
	end

	-- Several pads often change in the same moment, so draw once for all of them.
	local due = true
	local function ask()
		due = true
	end
	RunService.Heartbeat:Connect(function()
		if due then
			due = false
			draw()
		end
	end)
	ActionPad.OnChanged(ask)
	PanelState.OnChanged(ask)
	InputKind.Changed:Connect(ask)
	for _, attribute in { "RoundActive", "NeedsEvacuation", PlayerRole.Attribute, "RespawnAt" } do
		player:GetAttributeChangedSignal(attribute):Connect(ask)
	end
end

return ControlHintsController
