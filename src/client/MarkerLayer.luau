--!strict

-- Every label that points at something in the world goes through here: the kaiju,
-- your next job, your core, guns to take and supplies. They share one look, and
-- once a frame they are laid out together. MarkerRules says which of them say what they
-- are, which are only a picture, and where each goes; this measures and draws them.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GuideRules = require(ReplicatedStorage.Shared.GuideRules)
local FirstRoundStage = require(script.Parent.FirstRoundStage)
local HudScale = require(script.Parent.HudScale)
local Look = require(script.Parent.Look)
local MarkerRules = require(ReplicatedStorage.Shared.MarkerRules)
local PanelState = require(script.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Realm = require(script.Parent.World.Realm)
local ScreenMarker = require(script.Parent.ScreenMarker)

local MarkerLayer = {}

-- A pin with a picture of what it stands for, and its name and distance under it.
local PIN = Vector2.new(42, 51)
local HEIGHT = 70
local LINE = 18
-- The pin of one that is not what the goal card is about, next to one that is.
local QUIET_PIN = 0.78
-- And that one itself is drawn a little larger, as is a kaiju that somebody can see.
local LOUD = 1.15
-- The arrow beside the pin of something out of view: how far from its edge, and how far
-- it reaches either way when it is turned.
local ARROW, ARROW_OUT, ARROW_HALF = 24, 15, 14
local MOST = 6
local TREASURE = "Treasure"
-- Labels fade when they come near the sights, where they would hide the target.
local SIGHTS = Vector2.new(150, 70)
local FADED, FADED_WORDS = 0.55, 0.2
-- How fast one comes and goes, and how fast its words come up. They go at once, because
-- something else wants the place.
local FADE_SPEED, WORDS_SPEED = 14, 9
-- Two fades nobody can tell apart.
local SAME_FADE = 0.004

MarkerLayer.Priority = table.freeze({ Kaiju = 5, Goal = 4, Core = 3, Supplies = 2, Site = 1 })

export type Request = {
	world: Vector3,
	text: string,
	color: Color3,
	priority: number,
	icon: string,
	-- Drawn larger, if it says what it is at all.
	big: boolean?,
	distance: number?,
}
type Label = {
	request: Request?,
	frame: Frame,
	scale: UIScale,
	pin: ImageLabel,
	pinScale: UIScale,
	icon: ImageLabel,
	-- Which shape and picture it has now.
	drawn: string,
	arrow: ImageLabel,
	line: Frame,
	text: TextLabel,
	range: TextLabel,
	outlines: { UIStroke },
	-- How far it has been moved out of another's way, and whether it has its words.
	shift: Vector2?,
	words: boolean,
	-- 0 to 1: how much of it can be seen, and of its words.
	seen: number,
	heard: number,
	-- What it is drawn with now. Writing to the screen is most of what this costs, and
	-- from one frame to the next a label only moves.
	now: {
		at: Vector2,
		scale: number,
		pinScale: number,
		color: Color3?,
		inside: boolean?,
		way: Vector2,
		pinFade: number,
		wordsFade: number,
		metres: number?,
	},
}
-- What is worked out about a label each frame before it is known where it goes.
type Measured = {
	label: Label,
	request: Request,
	placement: ScreenMarker.Placement,
	scale: number,
	pinScale: number,
	asks: boolean,
}

local player = Players.LocalPlayer
local labels = {} :: { [string]: Label }
local gui: ScreenGui? = nil
-- Cards and buttons that no label may slide under.
local fixed = {} :: { GuiObject }
local sightsAt: (() -> Vector2)? = nil
-- Working out who has to make way for whom is most of what this costs, and it hardly
-- changes from one frame to the next. Where each of them points is worked out every frame.
local ARRANGE_EVERY = 2
local arranged = {} :: { [string]: MarkerRules.Place }
local framesSince, secondsSince = 0, 0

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
	-- It shrinks towards its point, which stays where it is.
	pin.AnchorPoint = Vector2.new(0.5, 1)
	pin.Position = UDim2.new(0.5, 0, 0, PIN.Y)
	pin.Size = UDim2.fromOffset(PIN.X, PIN.Y)
	local pinScale = Instance.new("UIScale")
	pinScale.Parent = pin
	local icon = Look.Icon(pin, "Flag", 26)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromOffset(PIN.X / 2, PIN.X / 2 - 1)
	local arrow = Look.Shape(frame, "Chevron")
	arrow.Name = "Arrow"
	arrow.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Size = UDim2.fromOffset(ARROW, ARROW)
	local line = Instance.new("Frame")
	line.Name = "Line"
	line.AnchorPoint = Vector2.new(0.5, 1)
	line.Position = UDim2.fromScale(0.5, 1)
	line.AutomaticSize = Enum.AutomaticSize.X
	line.Size = UDim2.fromOffset(0, LINE)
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
		pinScale = pinScale,
		icon = icon,
		drawn = "",
		arrow = arrow,
		line = line,
		text = text,
		range = range,
		outlines = { Look.Outline(text, 2.5), Look.Outline(range, 2.5) },
		shift = nil,
		words = false,
		seen = 0,
		heard = 0,
		now = {
			at = Vector2.new(math.huge, 0),
			scale = -1,
			pinScale = -1,
			color = nil,
			inside = nil,
			way = Vector2.zero,
			pinFade = -1,
			wordsFade = -1,
			metres = -1,
		},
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

local function hide(label: Label)
	label.shift = nil
	label.words = false
	label.seen, label.heard = 0, 0
	label.frame.Visible = false
end

local function boxAt(x: number, y: number, width: number, height: number): MarkerRules.Box
	return { left = x, top = y, right = x + width, bottom = y + height }
end

-- What no label may slide under.
local function takenBoxes(layer: ScreenGui, view: Vector2, compact: boolean): { MarkerRules.Box }
	-- Your health, what you can build and what you are standing by all sit in the
	-- middle at the bottom, so that is taken before anything else is placed.
	local dock = if compact then Vector2.new(300, 155) else Vector2.new(440, 200)
	local boxes = { boxAt(view.X / 2 - dock.X / 2, view.Y - dock.Y, dock.X, dock.Y) }
	if HudScale.IsTouch() then
		-- The buttons under the right thumb.
		local thumb = if compact then Vector2.new(250, 185) else Vector2.new(330, 330)
		table.insert(boxes, boxAt(view.X - thumb.X, view.Y - thumb.Y, thumb.X, thumb.Y))
		-- And the stick under the left.
		local stick = if compact then Vector2.new(250, 122) else Vector2.new(300, 230)
		table.insert(boxes, boxAt(0, view.Y - stick.Y, stick.X, stick.Y))
	end
	for _, panel in fixed do
		local holder = panel:FindFirstAncestorWhichIsA("LayerCollector")
		if panel.Visible and holder and holder.Enabled then
			local extent = panel.AbsoluteSize
			local corner = panel.AbsolutePosition - layer.AbsolutePosition
			table.insert(boxes, boxAt(corner.X, corner.Y, extent.X, extent.Y))
		end
	end
	return boxes
end

-- How far a label reaches from the point it stands on: its pin, and its words under it.
local function reachOf(one: Measured): (MarkerRules.Box, MarkerRules.Box)
	local scale, pinScale, placement = one.scale, one.pinScale, one.placement
	local half = PIN.X / 2 * pinScale * scale
	local foot = (PIN.Y - HEIGHT / 2) * scale
	local arrow = if placement.inside then 0 else (ARROW_OUT + ARROW_HALF) * scale
	local icon = {
		left = -half - (if placement.direction.X < 0 then arrow else 0),
		right = half + (if placement.direction.X < 0 then 0 else arrow),
		top = foot - PIN.Y * pinScale * scale,
		bottom = foot,
	}
	local width = one.label.line.AbsoluteSize.X
	if width < 1 then
		-- It has not been laid out yet.
		width = #one.request.text * 9 * scale
	end
	return icon,
		{
			left = -width / 2,
			right = width / 2,
			top = (HEIGHT / 2 - LINE) * scale,
			bottom = HEIGHT / 2 * scale,
		}
end

local function draw(
	one: Measured,
	place: MarkerRules.Place,
	aim: Vector2,
	sights: Vector2,
	dt: number
)
	local label, request, placement = one.label, one.request, one.placement
	if place.shown then
		label.shift = Vector2.new(place.shiftX, place.shiftY)
	end
	label.words = place.words
	label.seen += ((if place.shown then 1 else 0) - label.seen) * math.min(1, dt * FADE_SPEED)
	label.heard = if place.words
		then label.heard + (1 - label.heard) * math.min(1, dt * WORDS_SPEED)
		else 0
	if not place.shown and label.seen < 0.05 then
		hide(label)
		return
	end
	-- One that is on its way out stays where it was.
	local shift = label.shift or Vector2.zero
	local at = placement.position + shift
	local now = label.now
	if now.scale ~= one.scale then
		now.scale = one.scale
		label.scale.Scale = one.scale
	end
	local isResized = now.pinScale ~= one.pinScale
	if isResized then
		now.pinScale = one.pinScale
		label.pinScale.Scale = one.pinScale
	end
	local spot = Vector2.new(math.round(at.X), math.round(at.Y))
	if now.at ~= spot then
		now.at = spot
		label.frame.Position = UDim2.fromOffset(spot.X, spot.Y)
	end

	local off = at - aim
	local isInSights = math.abs(off.X) < sights.X and math.abs(off.Y) < sights.Y
	local shape = if Look.Side() == "Kaiju" then "PinRound" else "PinSquare"
	local drawn = shape .. request.icon
	if label.drawn ~= drawn then
		label.drawn = drawn
		Look.SetShape(label.pin, shape)
		Look.SetIcon(label.icon, request.icon)
	end
	if now.color ~= request.color then
		now.color = request.color
		label.pin.ImageColor3 = request.color
		label.icon.ImageColor3 = Look.On(request.color)
		label.arrow.ImageColor3 = request.color
	end
	local inside, way = placement.inside, placement.direction
	if now.inside ~= inside then
		now.inside = inside
		label.arrow.Visible = not inside
		now.way = Vector2.zero
	end
	if not inside and (isResized or (way - now.way).Magnitude > 0.004) then
		now.way = way
		-- Beside the pin, clear of its name, and turned to what it stands for.
		local out = PIN.X / 2 * one.pinScale + ARROW_OUT
		label.arrow.Position = UDim2.new(
			0.5,
			if way.X < 0 then -out else out,
			0,
			PIN.Y - (PIN.Y - PIN.X / 2 - way.Y * 8) * one.pinScale
		)
		label.arrow.Rotation = math.deg(math.atan2(way.X, -way.Y))
	end
	local pinFade = 1 - (if isInSights then 1 - FADED else 1) * label.seen
	if math.abs(now.pinFade - pinFade) > SAME_FADE then
		now.pinFade = pinFade
		label.pin.ImageTransparency = pinFade
		label.icon.ImageTransparency = pinFade
		label.arrow.ImageTransparency = pinFade
	end
	-- Somebody who looks straight at a quiet one wants to read it.
	local wordsSeen = if not isInSights then 1 elseif one.asks then 1 - FADED_WORDS else 1 - FADED
	local wordsFade = 1 - wordsSeen * label.seen * label.heard
	if math.abs(now.wordsFade - wordsFade) > SAME_FADE then
		now.wordsFade = wordsFade
		label.text.TextTransparency, label.range.TextTransparency = wordsFade, wordsFade
		for _, outline in label.outlines do
			outline.Transparency = wordsFade
		end
	end
	if not label.frame.Visible then
		label.frame.Visible = true
	end
end

local function arrange(
	measured: { [string]: Measured },
	goal: string?,
	isKaiju: boolean,
	isQuiet: boolean,
	taken: { MarkerRules.Box },
	view: Vector2,
	compact: boolean
): { [string]: MarkerRules.Place }
	local wanted = {} :: { MarkerRules.Marker }
	for id, one in measured do
		local request, at, shift = one.request, one.placement.position, one.label.shift
		local icon, words = reachOf(one)
		table.insert(wanted, {
			id = id,
			x = at.X,
			y = at.Y,
			worldX = request.world.X,
			worldZ = request.world.Z,
			rank = if id == goal then MarkerRules.GoalRank else request.priority,
			distance = request.distance or 0,
			full = MarkerRules.IsFull(id, goal, isKaiju, isQuiet),
			asks = one.asks,
			icon = icon,
			words = words,
			shiftX = if shift then shift.X else nil,
			shiftY = if shift then shift.Y else nil,
			hadWords = one.label.words,
		})
	end
	return MarkerRules.Arrange(
		wanted,
		taken,
		{ width = view.X, height = view.Y },
		if compact then MOST - 2 else MOST,
		secondsSince
	)
end

-- The card about a treasure goes with the nearest of their markers.
local function nearestTreasure(): string?
	local nearest: string?, shortest = nil, math.huge
	for id, label in labels do
		local request = label.request
		if request and string.sub(id, 1, #TREASURE) == TREASURE then
			local distance = request.distance or 0
			if distance < shortest then
				nearest, shortest = id, distance
			end
		end
	end
	return nearest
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
	local view = layer.AbsoluteSize
	local size = HudScale.Get(0.78)
	local compact = HudScale.IsCompact()
	local aim = if sightsAt
		then sightsAt() - GuiService:GetGuiInset() - layer.AbsolutePosition
		else view / 2
	local isKaiju = PlayerRole.IsKaiju(player)
	local step = player:GetAttribute(GuideRules.StepAttribute)
	-- With the kaiju at the door its name matters, however new they are.
	local isQuiet = FirstRoundStage.IsQuiet()
		and not GuideRules.IsAlarm(if type(step) == "string" then step else nil)
	local goal = MarkerRules.GoalMarker(if type(step) == "string" then step else nil, isKaiju)
	if goal == TREASURE then
		goal = nearestTreasure()
	end

	local space = ScreenMarker.Space(layer)
	local measured = {} :: { [string]: Measured }
	-- Of those that are only a picture, the one nearest to the sights.
	local lookedAt: string?, nearest = nil :: string?, math.huge
	for id, label in labels do
		local request = label.request
		if not request or not Realm.Has(request.world) then
			if label.frame.Visible then
				hide(label)
			end
			continue
		end
		local placement = ScreenMarker.Place(space, camera, request.world)
		local full = MarkerRules.IsFull(id, goal, isKaiju, isQuiet)
		measured[id] = {
			label = label,
			request = request,
			placement = placement,
			scale = size * (if id == goal or (full and request.big) then LOUD else 1),
			pinScale = if full then 1 else QUIET_PIN,
			asks = not full
				and not isQuiet
				and MarkerRules.IsNear(request.distance, isKaiju, label.words),
		}
		write(label.text, request.text)
		local distance = request.distance
		local metres = if distance then math.round(distance) else nil
		if label.now.metres ~= metres then
			label.now.metres = metres
			label.range.Text = if metres then `{metres}m` else ""
			label.range.Visible = metres ~= nil
		end
		local off = (placement.position - aim).Magnitude
		if
			not full
			and placement.inside
			and off < nearest
			and MarkerRules.IsLookedAt(off, view.Y, label.words)
		then
			lookedAt, nearest = id, off
		end
	end
	if not next(measured) then
		return
	end
	if lookedAt then
		measured[lookedAt].asks = true
	end

	local isKnown = true
	for id in measured do
		if not arranged[id] then
			isKnown = false
			break
		end
	end
	framesSince += 1
	secondsSince += dt
	if not isKnown or framesSince >= ARRANGE_EVERY then
		local taken = takenBoxes(layer, view, compact)
		arranged = arrange(measured, goal, isKaiju, isQuiet, taken, view, compact)
		framesSince, secondsSince = 0, 0
	end
	local sights = if compact then SIGHTS * 0.6 else SIGHTS
	for id, one in measured do
		draw(one, arranged[id], aim, sights, dt)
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
