--!strict

-- One place for every control in the game. A controller opens a pad (a named set
-- of actions) while its controls apply and closes it when they do not. The pad
-- binds keyboard, mouse and gamepad through Roblox's Input Action System, draws
-- thumb-sized buttons on a touch screen, and tells the on-screen hints what each
-- button does right now, so the hints can never disagree with the controls.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local ActionLook = require(script.Parent.ActionLook)
local HudPlaces = require(script.Parent.HudPlaces)
local InputKind = require(script.Parent.InputKind)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LocaleFit = require(script.Parent.LocaleFit)
local Look = require(script.Parent.Look)
local MarkerLayer = require(script.Parent.MarkerLayer)
local PanelState = require(script.Parent.PanelState)

local player = Players.LocalPlayer

export type Kind = "Press" | "Axis" | "Stick"
export type Action = {
	id: string,
	label: string,
	-- Press: the first is the one the hints show. Axis and Stick leave this empty.
	keys: { Enum.KeyCode }?,
	pad: { Enum.KeyCode }?,
	kind: Kind?,
	-- A touch button is only made for an action with a colour. The first in a pad
	-- is the biggest and the easiest to reach.
	color: Color3?,
	-- Small, and on the other side of the screen from the thumb that fights: for what is
	-- done for show.
	aside: boolean?,
	-- Left out of the hints when something else on screen already explains it.
	quiet: boolean?,
	-- Still works while a panel is open: what opens and closes the panels.
	always: boolean?,
	-- Roblox does what it always does with the button as well: jump.
	share: boolean?,
	pressed: (() -> ())?,
	released: (() -> ())?,
}
type Drawn = {
	button: TextButton,
	icon: ImageLabel?,
	count: TextLabel,
	level: Look.Level,
	color: Color3,
	-- Its colour where it has not filled up yet, and the count it shows.
	dim: Color3,
	wait: string,
}
type Entry = {
	action: Action,
	label: string,
	input: InputAction,
	button: TextButton?,
	drawn: Drawn?,
	-- The longest it has had to wait since it was last ready.
	longest: number,
	held: boolean,
	hidden: boolean,
	enabled: boolean,
	-- The picture on the button, once it has been given another than its own.
	icon: string?,
	-- Where a stick is, when it is one Roblox would otherwise keep to itself.
	stick: Vector2?,
}
export type Hint = { id: string, label: string, key: Enum.KeyCode, pad: string }

-- Roblox's own controls take these before any InputContext is asked, whatever its
-- priority: its camera has the arrow keys, and walking with a controller has the left
-- stick and the button that jumps, even in a seat. So a pad that wants one has to take
-- it the same way.
local ROBLOX_KEYS = table.freeze({
	Enum.KeyCode.Left,
	Enum.KeyCode.Right,
	Enum.KeyCode.ButtonA,
	Enum.KeyCode.Thumbstick1,
})

-- Of a capital in the buttons' font, as a share of its height.
local LETTER_WIDTH = 0.62
local ONE_LINE_SIZE = 12
-- Japanese and Korean letters fill a whole square.
local WIDE_FROM = 0x1100

local MARGIN = 18
local GAP = 12

local ActionPad = {}
ActionPad.__index = ActionPad

-- Higher wins a button that two open pads both want.
ActionPad.Priority =
	table.freeze({ OnFoot = 1200, Menu = 1300, Seat = 1500, Placing = 1600, Held = 1700 })
ActionPad.Color = table.freeze({
	Fire = Color3.fromRGB(230, 105, 59),
	Move = Color3.fromRGB(52, 145, 230),
	Power = Color3.fromRGB(150, 88, 226),
	Help = Color3.fromRGB(35, 170, 158),
	Exit = Color3.fromRGB(70, 86, 105),
})

-- Where a button that is out of the way goes, and how big it is, as shares of the screen.
local ASIDE_SIZE, ASIDE_IN = 0.12, 14
local LAYOUT_SECONDS = 0.2
local DEFAULT_JUMP = Vector2.new(104, 104)

local open = {} :: { any }
local canvas: Frame? = nil
local listeners = {} :: { () -> () }
local layoutKey = ""
local clock = 0
local panelsTake, menuTakes = false, false

local function announce()
	layoutKey = ""
	for _, listener in listeners do
		listener()
	end
end

local function blocked(always: boolean?): boolean
	return (not always and PanelState.TakesInput())
		or GuiService.MenuIsOpen
		or UserInputService:GetFocusedTextBox() ~= nil
end

local function release(entry: Entry)
	if entry.held then
		entry.held = false
		if entry.action.released then
			entry.action.released()
		end
	end
end

-- A button that cannot be used now is let go of altogether, so a panel, or anything
-- lower down, is never left waiting for a press this pad takes and then ignores.
local function syncInput(entry: Entry)
	local enabled = entry.enabled
		and not menuTakes
		and (entry.action.always == true or not panelsTake)
	if entry.input.Enabled ~= enabled then
		entry.input.Enabled = enabled
	end
	if not enabled then
		release(entry)
	end
end

local function syncInputs()
	local panels, menu = PanelState.TakesInput(), blocked(true)
	if panels == panelsTake and menu == menuTakes then
		return
	end
	panelsTake, menuTakes = panels, menu
	-- Letting go of a button can close a pad, so this goes over a copy.
	for _, pad in table.clone(open) do
		for _, entry in pad._entries do
			syncInput(entry)
		end
	end
end

local function ensureCanvas(): Frame
	if canvas and canvas.Parent then
		return canvas
	end
	local created = Instance.new("ScreenGui")
	created.Name = "ActionPadHud"
	created.ResetOnSpawn = false
	created.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	created.DisplayOrder = 13
	created.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	created:SetAttribute(LocaleFit.OwnFitAttribute, true)
	local frame = Instance.new("Frame")
	frame.Name = "Canvas"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromScale(1, 1)
	frame.Parent = created
	created.Parent = player:WaitForChild("PlayerGui")
	canvas = frame
	return frame
end

local function widthOf(line: string): number
	local width = 0
	for _, letter in utf8.codes(line) do
		width += if letter > WIDE_FROM then 1 / LETTER_WIDTH else 1
	end
	return width
end

-- As large as the longest line allows. Roblox's own scaling would sooner break a
-- word in two. A name of several words goes over several lines, if on one it would
-- be small. Under a picture it may be a little wider than the button is.
local function fit(button: TextButton)
	local pictured = button:FindFirstChild("Icon") ~= nil
	local extent = button.Size.X.Offset
	local room = if pictured then extent + GAP - 2 else extent * 0.84
	local words = LocaleFit.Say(button.Text)
	local lines = string.split(words, "\n")
	local function largest(): number
		local longest = 1
		for _, line in lines do
			longest = math.max(longest, widthOf(line))
		end
		return math.min(room / (longest * LETTER_WIDTH), room / #lines)
	end
	local size = largest()
	local wraps = #lines == 1 and size < ONE_LINE_SIZE
	if wraps then
		lines = string.split(words, " ")
		size = largest()
	end
	local text = math.clamp(math.floor(size), 9, if pictured then 16 else 20)
	button.TextWrapped = wraps
	button.TextSize = text
	local shown = button:FindFirstChild("Words")
	if pictured and shown and shown:IsA("TextLabel") then
		local height = text * (if wraps then math.min(#lines, 2) else #lines)
		shown.AnchorPoint = Vector2.new(0.5, 1)
		shown.Position = UDim2.new(0.5, 0, 1, 5)
		shown.Size = UDim2.fromOffset(room, height + 2)
		-- Two lines of words push the picture up and make it smaller.
		local picture = button:FindFirstChild("Icon") :: ImageLabel
		local isTall = height > text * 1.5
		picture.Position = UDim2.fromScale(0.5, if isTall then 0.36 else 0.43)
		picture.Size = if isTall then UDim2.fromScale(0.46, 0.46) else UDim2.fromScale(0.58, 0.58)
	end
end

local function write(button: TextButton, words: string)
	if button.Text ~= words then
		button.Text = words
	end
end

local WAITING = 0.42

-- The same picture and paint as on the kaiju's own row of attacks.
local function createButton(action: Action): Drawn
	local style =
		ActionLook.Get(action.id, KaijuRoster.Get(player:GetAttribute(KaijuRoster.ActiveAttribute)))
	local color = if style then style.color else action.color :: Color3
	local button = Instance.new("TextButton")
	button.Name = action.id
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.FontFace = Look.Face.Plate
	button.TextColor3 = Look.Color.White
	local icon: ImageLabel? = nil
	if style then
		local made = Look.Icon(button, style.icon, 40, Look.Color.White)
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(0.5, 0.44)
		made.Size = UDim2.fromScale(0.6, 0.6)
		made.Rotation = style.turn or 0
		icon = made
	end
	local skin = Look.Dress(button, "Disc", Look.Color.White)
	local level = Look.Level(skin.image, true)
	level.Set(1, color, color)
	local words = skin.words :: TextLabel
	words.ZIndex = 3
	Look.Outline(words, 2.5)
	local count = Instance.new("TextLabel")
	count.Name = "Wait"
	count.BackgroundTransparency = 1
	count.Size = UDim2.fromScale(1, 0.9)
	count.FontFace = Look.Face.Plate
	count.TextSize = 26
	count.TextColor3 = Look.Color.White
	count.Visible = false
	count.ZIndex = 4
	Look.Outline(count, 3)
	count.Parent = button
	button:GetPropertyChangedSignal("Text"):Connect(function()
		fit(button)
	end)
	write(button, action.label)
	button.Visible = false
	button.Parent = ensureCanvas()
	if action.aside then
		-- The others are in a corner that markers keep out of anyway.
		MarkerLayer.KeepClear(button)
	end
	return {
		button = button,
		icon = icon,
		count = count,
		level = level,
		color = color,
		dim = color:Lerp(Look.Color.Ink, WAITING),
		wait = "",
	}
end

local INPUT_TYPES = {
	Press = Enum.InputActionType.Bool,
	Axis = Enum.InputActionType.Direction1D,
	Stick = Enum.InputActionType.Direction2D,
}

local function stickNow(key: Enum.KeyCode): Vector2
	for _, gamepad in UserInputService:GetConnectedGamepads() do
		for _, input in UserInputService:GetGamepadState(gamepad) do
			if input.KeyCode == key then
				return Vector2.new(input.Position.X, input.Position.Y)
			end
		end
	end
	return Vector2.zero
end

function ActionPad.Open(name: string, priority: number, actions: { Action })
	local context = Instance.new("InputContext")
	context.Name = name
	context.Priority = priority
	-- Only the buttons this pad binds; the rest carry on to whatever is below.
	context.Sink = true
	local self = setmetatable({
		name = name,
		priority = priority,
		_context = context,
		_entries = {} :: { Entry },
		_byId = {} :: { [string]: Entry },
		_connections = {} :: { RBXScriptConnection },
		_bound = {} :: { string },
		_closed = false,
	}, ActionPad)
	for _, action in actions do
		local input = Instance.new("InputAction")
		input.Name = action.id
		input.Type = INPUT_TYPES[action.kind or "Press"]
		local entry: Entry = {
			action = action,
			label = action.label,
			input = input,
			button = nil,
			drawn = nil,
			longest = 0,
			held = false,
			hidden = false,
			enabled = true,
			icon = nil,
			stick = nil,
		}
		local function bind(key: Enum.KeyCode)
			local binding = Instance.new("InputBinding")
			binding.Name = key.Name
			binding.KeyCode = key
			binding.Parent = input
		end
		for _, key in action.keys or {} do
			bind(key)
		end
		for _, key in action.pad or {} do
			bind(key)
		end
		if action.color then
			local drawn = createButton(action)
			local button = drawn.button
			entry.button, entry.drawn = button, drawn
			local binding = Instance.new("InputBinding")
			binding.Name = "Touch"
			binding.UIButton = button
			binding.Parent = input
		end
		-- `use` is told of every change to a key that Roblox would otherwise keep.
		local function take(use: (state: Enum.UserInputState, input: InputObject) -> ())
			for _, key in ROBLOX_KEYS do
				if table.find(action.keys or {}, key) or table.find(action.pad or {}, key) then
					local bound = `{name}{action.id}{key.Name}`
					table.insert(self._bound, bound)
					ContextActionService:BindActionAtPriority(
						bound,
						function(_: string, state: Enum.UserInputState, object: InputObject)
							use(state, object)
							return if input.Enabled and not action.share
								then Enum.ContextActionResult.Sink
								else Enum.ContextActionResult.Pass
						end,
						false,
						Enum.ContextActionPriority.High.Value + priority,
						key
					)
				end
			end
		end
		if action.kind == "Stick" then
			take(function(state, object)
				entry.stick = if state == Enum.UserInputState.Cancel
						or state == Enum.UserInputState.End
					then Vector2.zero
					else Vector2.new(object.Position.X, object.Position.Y)
			end)
			if table.find(action.pad or {}, Enum.KeyCode.Thumbstick1) then
				-- It may be pushed already, and a stick held still says nothing new.
				entry.stick = stickNow(Enum.KeyCode.Thumbstick1)
			end
		elseif (action.kind or "Press") == "Press" then
			local function down()
				if entry.held or not entry.enabled or blocked(action.always) then
					return
				end
				entry.held = true
				if action.pressed then
					action.pressed()
				end
			end
			table.insert(self._connections, input.Pressed:Connect(down))
			take(function(state)
				if state == Enum.UserInputState.Begin then
					if input.Enabled then
						down()
					end
				elseif state ~= Enum.UserInputState.Change then
					release(entry)
				end
			end)
			table.insert(
				self._connections,
				input.Released:Connect(function()
					release(entry)
				end)
			)
		end
		syncInput(entry)
		input.Parent = context
		table.insert(self._entries, entry)
		self._byId[action.id] = entry
	end
	context.Parent = player
	table.insert(open, self)
	table.sort(open, function(a, b)
		return a.priority > b.priority
	end)
	announce()
	return self
end

export type Pad = typeof(ActionPad.Open("", 0, {} :: { Action }))

function ActionPad.Close(self: Pad)
	if self._closed then
		return
	end
	self._closed = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	for _, bound in self._bound do
		ContextActionService:UnbindAction(bound)
	end
	for _, entry in self._entries do
		release(entry)
		if entry.button then
			entry.button:Destroy()
		end
	end
	self._context:Destroy()
	local index = table.find(open, self)
	if index then
		table.remove(open, index)
	end
	announce()
end

function ActionPad.IsDown(self: Pad, id: string): boolean
	local entry = self._byId[id]
	return entry ~= nil and entry.held and not blocked()
end

-- How far a stick or trigger is pushed.
function ActionPad.Value(self: Pad, id: string): any
	local entry = self._byId[id]
	if not entry or self._closed then
		return nil
	end
	local stick = entry.action.kind == "Stick"
	if blocked() then
		return if stick then Vector2.zero else 0
	end
	return entry.stick or entry.input:GetState() or (if stick then Vector2.zero else 0)
end

function ActionPad.SetLabel(self: Pad, id: string, label: string)
	local entry = self._byId[id]
	if entry and entry.label ~= label then
		entry.label = label
		if entry.button then
			write(entry.button, label)
		end
		announce()
	end
end

-- For a button that does the same to different things.
function ActionPad.SetIcon(self: Pad, id: string, icon: string)
	local entry = self._byId[id]
	if entry and entry.icon ~= icon then
		entry.icon = icon
		if entry.drawn and entry.drawn.icon then
			Look.SetIcon(entry.drawn.icon, icon)
		end
	end
end

-- Makes the picture on a touch button jump, for a chance that will not last.
function ActionPad.Nudge(self: Pad, id: string)
	local entry = self._byId[id]
	local icon = entry and entry.drawn and entry.drawn.icon
	if icon then
		Look.Pop(icon, 1.45, 0.45)
	end
end

-- Counts down on the touch button. Zero means ready.
function ActionPad.SetWait(self: Pad, id: string, seconds: number)
	local entry = self._byId[id]
	local drawn = entry and entry.drawn
	if not entry or not drawn then
		return
	end
	local waiting = seconds > 0.04
	entry.longest = if waiting then math.max(entry.longest, seconds) else 0
	local words = if not waiting
		then ""
		elseif seconds >= 3 then `{math.ceil(seconds)}`
		else string.format("%.1f", seconds)
	if drawn.wait ~= words then
		drawn.wait = words
		drawn.count.Visible = waiting
		drawn.count.Text = words
		if drawn.icon then
			drawn.icon.ImageTransparency = if waiting then 0.7 else 0
		end
	end
	drawn.level.Set(if waiting then 1 - seconds / entry.longest else 1, drawn.color, drawn.dim)
end

-- How full the touch button is, for something that runs out instead of making you wait.
function ActionPad.SetLevel(self: Pad, id: string, share: number)
	local entry = self._byId[id]
	local drawn = entry and entry.drawn
	if drawn then
		drawn.level.Set(share, drawn.color, drawn.dim)
	end
end

-- A hidden action still belongs to the pad but cannot be used and is not shown.
function ActionPad.SetEnabled(self: Pad, id: string, enabled: boolean)
	local entry = self._byId[id]
	if entry and entry.enabled ~= enabled then
		entry.enabled = enabled
		syncInput(entry)
		announce()
	end
end

-- Every control that works right now, most important pad first.
function ActionPad.Hints(gamepad: boolean): { Hint }
	local taken = {} :: { [Enum.KeyCode]: boolean }
	local hints = {} :: { Hint }
	for _, pad in open do
		for _, entry in pad._entries do
			local action = entry.action
			local keys = (if gamepad then action.pad else action.keys) or {}
			local first: Enum.KeyCode? = nil
			for _, key in keys do
				if entry.enabled and not taken[key] then
					first = first or key
					taken[key] = true
				end
			end
			if first and not action.quiet then
				table.insert(
					hints,
					{ id = action.id, label = entry.label, key = first, pad = pad.name }
				)
			end
		end
	end
	return hints
end

-- What every button on this device does right now, by button.
function ActionPad.Labels(gamepad: boolean): { [Enum.KeyCode]: string }
	local labels = {} :: { [Enum.KeyCode]: string }
	for _, pad in open do
		for _, entry in pad._entries do
			local keys = if gamepad then entry.action.pad else entry.action.keys
			for _, key in keys or {} do
				if entry.enabled and not labels[key] then
					labels[key] = entry.label
				end
			end
		end
	end
	return labels
end

-- The key to show for one action, or nil if nothing offers it now.
function ActionPad.KeyFor(id: string, gamepad: boolean): Enum.KeyCode?
	for _, pad in open do
		local entry = pad._byId[id]
		if entry then
			local keys = if gamepad then entry.action.pad else entry.action.keys
			return if keys then keys[1] else nil
		end
	end
	return nil
end

function ActionPad.OnChanged(listener: () -> ())
	table.insert(listeners, listener)
	listener()
end

local function findJump(): GuiObject?
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local touch = playerGui and playerGui:FindFirstChild("TouchGui")
	local jump = touch and touch:FindFirstChild("JumpButton", true)
	return if jump and jump:IsA("GuiObject") and jump.Visible then jump else nil
end

-- What the buttons stay off, as the minimap is above them on a phone.
local kept: GuiObject? = nil
function ActionPad.KeepClear(panel: GuiObject)
	kept = panel
end

-- How far to the left the touch buttons come between two heights on the screen, or nil where
-- there are none.
function ActionPad.LeftEdge(top: number, bottom: number): number?
	local edge: number? = nil
	local function count(button: GuiObject)
		local at, size = button.AbsolutePosition, button.AbsoluteSize
		if at.Y < bottom and at.Y + size.Y > top then
			edge = math.min(edge or at.X, at.X)
		end
	end
	for _, pad in open do
		for _, entry in pad._entries do
			if entry.button and entry.button.Visible and not entry.action.aside then
				count(entry.button)
			end
		end
	end
	local jump = findJump()
	if jump then
		count(jump)
	end
	return edge
end

local function covers(at: Vector2, extent: number): boolean
	local panel = kept
	if not panel or not panel.Visible then
		return false
	end
	-- The buttons are round, so it is the nearest point of the panel that counts.
	local nearest = at:Max(panel.AbsolutePosition):Min(panel.AbsolutePosition + panel.AbsoluteSize)
	return (nearest - at).Magnitude < extent / 2
end

-- Buttons fan out around Roblox's jump button, or around the main action when
-- there is no jumping to be done, so a thumb reaches all of them from one spot.
local function layout()
	local frame = ensureCanvas()
	local touch = InputKind.Get() == Enum.PreferredInput.Touch
	local shown = {} :: { TextButton }
	for _, pad in open do
		for _, entry in pad._entries do
			local button = entry.button
			if button then
				local visible = touch and entry.enabled and not PanelState.TakesInput()
				button.Visible = visible
				if visible and entry.action.aside then
					-- Between what is told at the top and the stick at the bottom.
					local extent = math.clamp(math.round(frame.AbsoluteSize.Y * ASIDE_SIZE), 46, 64)
					button.Size = UDim2.fromOffset(extent, extent)
					button.Position = UDim2.fromOffset(
						MARGIN + extent / 2 + ASIDE_IN,
						HudPlaces.AsideMiddle(frame.AbsoluteSize.Y, extent)
					)
					fit(button)
				elseif visible then
					table.insert(shown, button)
				end
			end
		end
	end
	if #shown == 0 then
		return
	end
	local area = frame.AbsoluteSize
	local size = math.clamp(math.round(area.Y * 0.145), 56, 84)
	local main = math.round(size * 1.18)
	local jump = findJump()
	local centre: Vector2
	local inner: number
	local first = 1
	if jump then
		centre = jump.AbsolutePosition + jump.AbsoluteSize / 2 - frame.AbsolutePosition
		inner = jump.AbsoluteSize.X / 2
	else
		centre = area
			- Vector2.new(
				math.min(DEFAULT_JUMP.X, area.X * 0.13),
				math.min(DEFAULT_JUMP.Y, area.Y * 0.15)
			)
		inner = main / 2
		shown[1].Size = UDim2.fromOffset(main, main)
		shown[1].Position = UDim2.fromOffset(centre.X, centre.Y)
		fit(shown[1])
		first = 2
	end
	local radius = inner + GAP + (if first == 1 then main else size) / 2
	local function start(distance: number, extent: number): number
		local below = (area.Y - MARGIN - extent / 2 - centre.Y) / distance
		return -math.asin(math.clamp(below, -1, 0.9))
	end
	local function finish(distance: number): number
		local beside = (area.X - MARGIN - size / 2 - centre.X) / distance
		return math.acos(math.clamp(-beside, -1, 1))
	end
	local angle = start(radius, main)
	for index = first, #shown do
		local extent = if index == 1 then main else size
		if angle > finish(radius) then
			radius += size + GAP
			angle = start(radius, size)
		end
		local function spot(): Vector2
			return centre - Vector2.new(math.cos(angle), math.sin(angle)) * radius
		end
		if covers(spot() + frame.AbsolutePosition, extent) then
			radius += size + GAP
			angle = start(radius, size)
		end
		local button, at = shown[index], spot()
		button.Size = UDim2.fromOffset(extent, extent)
		button.Position = UDim2.fromOffset(math.round(at.X), math.round(at.Y))
		fit(button)
		local following = if index == 1 then (main + size) / 2 else size
		angle += 2 * math.asin(math.clamp((following + GAP) / 2 / radius, 0, 1))
	end
end

function ActionPad.Start()
	-- The touchpad opens the settings. Left alone, Roblox also uses it to highlight
	-- any button it can find, and the two fight over what is chosen.
	GuiService.AutoSelectGuiEnabled = false
	RunService.Heartbeat:Connect(function(dt)
		syncInputs()
		clock += dt
		if clock < LAYOUT_SECONDS and layoutKey ~= "" then
			return
		end
		clock = 0
		local frame = ensureCanvas()
		local jump = findJump()
		local key = `{frame.AbsoluteSize}{InputKind.Get()}{PanelState.TakesInput()}{if jump
			then `{jump.AbsolutePosition}{jump.AbsoluteSize}`
			else "-"}`
		if key ~= layoutKey then
			layoutKey = key
			layout()
		end
	end)
	InputKind.Changed:Connect(announce)
end

return ActionPad
