--!strict

-- Every label that points at something in the world goes through here: the kaiju,
-- your next job, your core, guns to take and supplies. They share one look, and
-- once a frame they are laid out together, so that none covers another.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HudScale = require(script.Parent.HudScale)
local Look = require(script.Parent.Look)
local PanelState = require(script.Parent.PanelState)
local Realm = require(script.Parent.World.Realm)
local ScreenMarker = require(script.Parent.ScreenMarker)

local MarkerLayer = {}

-- A pin with a picture of what it stands for, and its name and distance under it.
local PIN = Vector2.new(42, 51)
local HEIGHT = 70
local GAP = 5
-- Two labels for things this close together are about the same thing.
local SAME_PLACE = 45
local MOST = 6
-- Labels fade when they come near the sights, where they would hide the target.
local SIGHTS = Vector2.new(150, 70)
local INWARD_TRIES = 8
local INWARD_STEP = 0.06

MarkerLayer.Priority = table.freeze({ Kaiju = 5, Goal = 4, Core = 3, Supplies = 2, Site = 1 })

export type Request = {
	world: Vector3,
	text: string,
	color: Color3,
	priority: number,
	icon: string,
	-- Drawn larger, for the few that matter most.
	big: boolean?,
	distance: number?,
}
type Label = {
	request: Request?,
	frame: Frame,
	scale: UIScale,
	pin: ImageLabel,
	icon: ImageLabel,
	-- Which shape and picture it has now.
	drawn: string,
	arrow: ImageLabel,
	line: Frame,
	text: TextLabel,
	range: TextLabel,
	outlines: { UIStroke },
	-- How far it has been moved out of another's way.
	shift: number,
	shown: boolean,
}

local player = Players.LocalPlayer
local labels = {} :: { [string]: Label }
local gui: ScreenGui? = nil
-- Cards and buttons that no label may slide under.
local fixed = {} :: { GuiObject }
local sightsAt: (() -> Vector2)? = nil

local function word(parent: Instance, name: string, order: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.LayoutOrder = order
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Look.Face.Plate
	label.TextSize = 16
	label.TextColor3 = Look.Color.White
	label.Text = ""
	label.Parent = parent
	return label
end

local function create(id: string, parent: Instance): Label
	local frame = Instance.new("Frame")
	frame.Name = id
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(PIN.X, HEIGHT)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local pin = Look.Shape(frame, "PinSquare")
	pin.Name = "Pin"
	pin.AnchorPoint = Vector2.new(0.5, 0)
	pin.Position = UDim2.fromScale(0.5, 0)
	pin.Size = UDim2.fromOffset(PIN.X, PIN.Y)
	local icon = Look.Icon(pin, "Flag", 26)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromOffset(PIN.X / 2, PIN.X / 2 - 1)
	local arrow = Look.Shape(frame, "Chevron")
	arrow.Name = "Arrow"
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(24, 24)
	local line = Instance.new("Frame")
	line.Name = "Line"
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.fromScale(0.5, 1)
	line.AutomaticSize = Enum.AutomaticSize.X
	line.Size = UDim2.fromOffset(0, 18)
	line.BackgroundTransparency = 1
	line.Parent = frame
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = line
	local text, range = word(line, "Text", 1), word(line, "Range", 2)
	frame.Parent = parent
	return {
		request = nil,
		frame = frame,
		scale = scale,
		pin = pin,
		icon = icon,
		drawn = "",
		arrow = arrow,
		line = line,
		text = text,
		range = range,
		outlines = { Look.Outline(text, 2.5), Look.Outline(range, 2.5) },
		shift = 0,
		shown = false,
	}
end

function MarkerLayer.Show(id: string, request: Request)
	local layer = gui
	if not layer then
		return
	end
	local label = labels[id]
	if not label then
		label = create(id, layer)
		labels[id] = label
	end
	label.request = request
end

-- Labels make way for this for as long as it is on the screen.
function MarkerLayer.KeepClear(panel: GuiObject)
	table.insert(fixed, panel)
	panel.Destroying:Once(function()
		local index = table.find(fixed, panel)
		if index then
			table.remove(fixed, index)
		end
	end)
end

function MarkerLayer.Hide(id: string)
	local label = labels[id]
	if label then
		label.request = nil
	end
end

local function write(label: TextLabel, words: string)
	if label.Text ~= words then
		label.Text = words
	end
end

type Rect = { x: number, y: number, w: number, h: number }

local function clashes(rects: { Rect }, x: number, y: number, w: number, h: number): Rect?
	for _, rect in rects do
		if
			math.abs(rect.x - x) < (rect.w + w) / 2 + GAP
			and math.abs(rect.y - y) < (rect.h + h) / 2 + GAP
		then
			return rect
		end
	end
	return nil
end

-- The nearest free height above or below where the label wants to be.
local function findRoom(
	rects: { Rect },
	x: number,
	y: number,
	w: number,
	h: number,
	low: number,
	high: number
): number?
	if not clashes(rects, x, y, w, h) then
		return y
	end
	local best: number? = nil
	for _, way in { -1, 1 } do
		local at = y
		for _ = 1, #rects + 1 do
			local other = clashes(rects, x, at, w, h)
			if not other then
				if at >= low and at <= high then
					if not best or math.abs(at - y) < math.abs(best - y) then
						best = at
					end
				end
				break
			end
			at = other.y + way * ((other.h + h) / 2 + GAP + 0.5)
		end
	end
	return best
end

local function layout(dt: number)
	local layer, camera = gui, Workspace.CurrentCamera
	if not layer or not camera then
		return
	end
	local open = not PanelState.IsOpen()
		and player:GetAttribute("NeedsEvacuation") ~= true
		and player:GetAttribute(PanelState.CardsUp) ~= true
		and player:GetAttribute(PanelState.Scene) ~= true
	if layer.Enabled ~= open then
		layer.Enabled = open
	end
	if not open then
		return
	end
	local queue = {} :: { Label }
	for _, label in labels do
		if label.request and Realm.Has(label.request.world) then
			table.insert(queue, label)
		elseif label.shown then
			label.shown = false
			label.frame.Visible = false
		end
	end
	table.sort(queue, function(a, b)
		local first, second = a.request :: Request, b.request :: Request
		if first.priority ~= second.priority then
			return first.priority > second.priority
		end
		return (first.distance or 0) < (second.distance or 0)
	end)
	local view = layer.AbsoluteSize
	local size = HudScale.Get(0.78)
	local compact = HudScale.IsCompact()
	local aim = if sightsAt
		then sightsAt() - GuiService:GetGuiInset() - layer.AbsolutePosition
		else view / 2
	local sights = if compact then SIGHTS * 0.6 else SIGHTS
	-- Your health, what you can build and what you are standing by all sit in the
	-- middle at the bottom, so that is taken before anything else is placed.
	local dock = if compact then Vector2.new(300, 155) else Vector2.new(440, 200)
	local rects: { Rect } = {
		{ x = view.X / 2, y = view.Y - dock.Y / 2, w = dock.X, h = dock.Y },
	}
	if HudScale.IsTouch() then
		-- The buttons under the right thumb.
		local thumb = if compact then Vector2.new(250, 185) else Vector2.new(330, 330)
		table.insert(
			rects,
			{ x = view.X - thumb.X / 2, y = view.Y - thumb.Y / 2, w = thumb.X, h = thumb.Y }
		)
		-- And the stick under the left.
		local stick = if compact then Vector2.new(250, 122) else Vector2.new(300, 230)
		table.insert(rects, { x = stick.X / 2, y = view.Y - stick.Y / 2, w = stick.X, h = stick.Y })
	end
	for _, panel in fixed do
		local holder = panel:FindFirstAncestorWhichIsA("LayerCollector")
		if panel.Visible and holder and holder.Enabled then
			local extent = panel.AbsoluteSize
			local middle = panel.AbsolutePosition - layer.AbsolutePosition + extent / 2
			table.insert(rects, { x = middle.X, y = middle.Y, w = extent.X, h = extent.Y })
		end
	end
	local places = {} :: { Vector3 }
	for index, label in queue do
		local request = label.request :: Request
		local repeated = false
		for _, place in places do
			if ((place - request.world) * Vector3.new(1, 0, 1)).Magnitude < SAME_PLACE then
				repeated = true
			end
		end
		local placement = ScreenMarker.Place(layer, camera, request.world)
		local scale = size * (if request.big then 1.15 else 1)
		local width = math.max(PIN.X * scale, label.line.AbsoluteSize.X)
		local height = HEIGHT * scale
		local x, y = placement.position.X, placement.position.Y
		local room = if repeated or index > (if compact then MOST - 2 else MOST)
			then nil
			else findRoom(rects, x, y, width, height, view.Y * 0.1, view.Y * 0.82)
		-- Your next job and the kaiju are never left out: they come in from the edge
		-- until there is somewhere for them.
		if not room and not repeated and request.priority >= MarkerLayer.Priority.Goal then
			local inwards = if x < view.X / 2 then 1 else -1
			for step = 1, INWARD_TRIES do
				local tried = x + inwards * step * view.X * INWARD_STEP
				room = findRoom(rects, tried, y, width, height, view.Y * 0.1, view.Y * 0.82)
				if room then
					x = tried
					break
				end
			end
		end
		if not room then
			label.shown = false
			label.frame.Visible = false
			continue
		end
		table.insert(places, request.world)
		table.insert(rects, { x = x, y = room, w = width, h = height })
		-- Slides out of the way rather than jumping, unless it has only just come up.
		local shift = room - y
		label.shift = if label.shown
			then label.shift + (shift - label.shift) * math.min(1, dt * 12)
			else shift
		label.shown = true
		label.scale.Scale = scale
		label.frame.Position = UDim2.fromOffset(math.round(x), math.round(y + label.shift))

		local off = Vector2.new(x, room) - aim
		local near = math.max(math.abs(off.X) / sights.X, math.abs(off.Y) / sights.Y)
		local fade = if near < 1 then 0.55 else 0
		local shape = if Look.Side() == "Kaiju" then "PinRound" else "PinSquare"
		local drawn = shape .. request.icon
		if label.drawn ~= drawn then
			label.drawn = drawn
			Look.SetShape(label.pin, shape)
			Look.SetIcon(label.icon, request.icon)
		end
		label.pin.ImageColor3 = request.color
		label.icon.ImageColor3 = Look.On(request.color)
		label.arrow.ImageColor3 = request.color
		label.arrow.Visible = not placement.inside
		if not placement.inside then
			-- Beside the pin, clear of its name, and turned to what it stands for.
			local way = placement.direction
			label.arrow.Position =
				UDim2.new(0.5, if way.X < 0 then -36 else 36, 0, PIN.X / 2 + way.Y * 8)
			label.arrow.Rotation = math.deg(math.atan2(way.X, -way.Y))
		end
		for _, image in { label.pin, label.icon, label.arrow } do
			image.ImageTransparency = fade
		end
		label.text.TextTransparency, label.range.TextTransparency = fade, fade
		for _, outline in label.outlines do
			outline.Transparency = fade
		end
		write(label.text, request.text)
		local distance = request.distance
		write(label.range, if distance then `{math.round(distance)}m` else "")
		label.range.Visible = distance ~= nil
		label.frame.Visible = true
	end
end

-- `aimPoint` says where the sights are in the viewport.
function MarkerLayer.Start(aimPoint: () -> Vector2)
	sightsAt = aimPoint
	local layer = Instance.new("ScreenGui")
	layer.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	layer.Name = "MarkerHud"
	layer.ResetOnSpawn = false
	-- Under everything else: a label is never worth more than a button or a bar.
	layer.DisplayOrder = -1
	layer.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	layer.Parent = player:WaitForChild("PlayerGui")
	gui = layer
	-- After everything that moves the camera or asks for a label.
	RunService:BindToRenderStep("MarkerLayer", Enum.RenderPriority.Last.Value, layout)
end

return table.freeze(MarkerLayer)
