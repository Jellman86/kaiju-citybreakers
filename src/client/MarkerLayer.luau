--!strict

-- Every label that points at something in the world goes through here: the kaiju,
-- your next job, your core, guns to take and supplies. They share one look, and
-- once a frame they are laid out together, so that none covers another.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local HudScale = require(script.Parent.HudScale)
local PanelState = require(script.Parent.PanelState)
local Realm = require(script.Parent.World.Realm)
local ScreenMarker = require(script.Parent.ScreenMarker)

local MarkerLayer = {}

local rgb = Color3.fromRGB
local INK = rgb(13, 18, 28)
local TEXT = rgb(241, 245, 249)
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
	-- Filled with its colour, for the few that matter most.
	solid: boolean?,
	distance: number?,
}
type Label = {
	request: Request?,
	frame: Frame,
	scale: UIScale,
	stroke: UIStroke,
	arrow: TextLabel,
	text: TextLabel,
	range: TextLabel,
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

local function word(parent: Instance, name: string, order: number, size: number): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.LayoutOrder = order
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromScale(0, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextSize = size
	label.Text = ""
	label.Parent = parent
	return label
end

local function create(id: string, parent: Instance): Label
	local frame = Instance.new("Frame")
	frame.Name = id
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.AutomaticSize = Enum.AutomaticSize.X
	frame.Size = UDim2.fromOffset(0, 28)
	frame.BorderSizePixel = 0
	frame.Visible = false
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 1.5
	stroke.Parent = frame
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = frame
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 7)
	list.Parent = frame
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local label: Label = {
		request = nil,
		frame = frame,
		scale = scale,
		stroke = stroke,
		arrow = word(frame, "Arrow", 1, 16),
		text = word(frame, "Text", 2, 12),
		range = word(frame, "Range", 3, 12),
		shift = 0,
		shown = false,
	}
	label.range.Font = Enum.Font.GothamBold
	frame.Parent = parent
	return label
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

local function write(label: TextLabel, words: string, color: Color3, transparency: number)
	if label.Text ~= words then
		label.Text = words
	end
	label.TextColor3 = color
	label.TextTransparency = transparency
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
	local open = not PanelState.IsOpen() and player:GetAttribute("NeedsEvacuation") ~= true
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
	else
		-- The list of controls, bottom left.
		local card = Vector2.new(280, 250) * size
		table.insert(rects, { x = card.X / 2, y = view.Y - card.Y / 2, w = card.X, h = card.Y })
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
		local width = math.max(60, label.frame.AbsoluteSize.X)
		local height = 28 * size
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
		label.scale.Scale = size
		label.frame.Position = UDim2.fromOffset(math.round(x), math.round(y + label.shift))

		local off = Vector2.new(x, room) - aim
		local near = math.max(math.abs(off.X) / sights.X, math.abs(off.Y) / sights.Y)
		local fade = if near < 1 then 0.55 else 0
		local solid = request.solid == true
		local bright = request.color.R * 0.3 + request.color.G * 0.59 + request.color.B * 0.11 > 0.5
		local ink = if solid and bright then INK else TEXT
		label.frame.BackgroundColor3 = if solid then request.color else INK
		label.frame.BackgroundTransparency = math.max(fade, if solid then 0.05 else 0.2)
		label.stroke.Color = request.color
		label.stroke.Transparency = math.max(fade, 0.25)
		-- Up is for straight ahead but above the view, as a kaiju close by is.
		write(
			label.arrow,
			if placement.inside
				then "▼"
				elseif placement.direction.Y < -math.abs(placement.direction.X) then "▲"
				elseif placement.direction.X < 0 then "◀"
				else "▶",
			if solid then ink else request.color,
			fade
		)
		write(label.text, request.text, ink, fade)
		local distance = request.distance
		write(
			label.range,
			if distance then `{math.round(distance)}m` else "",
			ink,
			math.max(fade, 0.2)
		)
		label.range.Visible = distance ~= nil
		label.frame.Visible = true
	end
end

-- `aimPoint` says where the sights are in the viewport.
function MarkerLayer.Start(aimPoint: () -> Vector2)
	sightsAt = aimPoint
	local layer = Instance.new("ScreenGui")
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
