--!strict

-- What is drawn over a pilot's view (JetController): where the nose points and where to shoot
-- to hit something that moves, a box that closes on what the missiles are taking hold of, how
-- fast it goes and what is left of the boost, and one warning at a time.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudScale = require(script.Parent.HudScale)
local JetFlight = require(ReplicatedStorage.Shared.JetFlight)
local Look = require(script.Parent.Look)

local JetHud = {}

local C = Look.Color
local INK = 2
-- A gauge: how wide and how high, and how far it is from the middle of the screen.
local GAUGE = Vector2.new(16, 150)
local GAUGE_OUT, GAUGE_SHARE = 236, 0.27
-- Between these it turns at its best (JetFlight.PullAt).
local BEST_FROM, BEST_TO = 104, 150
local SLOWEST, FASTEST = 46, JetFlight.Top
-- How far the dot of the mouse goes from the nose, at the most.
local STICK_REACH = 74
local SMALLEST, LARGEST = 26, 96

export type View = {
	isShown: boolean,
	-- In points of the camera's view, and nil while it is out of it.
	nose: Vector2?,
	lead: Vector2?,
	-- Where the mouse has pushed the stick to, for whoever flies with one.
	stick: Vector2?,
	lock: { at: Vector2, extent: number, share: number, isReady: boolean }?,
	-- Seconds until there are missiles again.
	wait: number,
	speed: number,
	boost: number,
	isDry: boolean,
	warning: string?,
	-- News rather than danger.
	isCalm: boolean,
}
export type Hud = {
	Draw: (view: View) -> (),
	Destroy: () -> (),
}

local function bar(parent: Instance, size: UDim2, position: UDim2, color: Color3): Frame
	local made = Instance.new("Frame")
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Size = size
	made.Position = position
	made.BackgroundColor3 = color
	made.BorderSizePixel = 0
	local ink = Instance.new("UIStroke")
	ink.Color = C.Ink
	ink.Thickness = INK
	ink.LineJoinMode = Enum.LineJoinMode.Miter
	ink.Parent = made
	made.Parent = parent
	return made
end

local function holder(parent: Instance, name: string, size: UDim2): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Size = size
	frame.Parent = parent
	return frame
end

local function words(parent: Instance, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = Look.Face.Plate
	label.TextSize = size
	label.TextColor3 = color
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Size = UDim2.fromOffset(220, size + 6)
	Look.Outline(label, 2.5)
	label.Parent = parent
	return label
end

-- A ring with a wing on either side of it.
local function buildNose(parent: Instance): (Frame, Frame)
	local nose = holder(parent, "Nose", UDim2.fromOffset(60, 60))
	local ring = holder(nose, "Ring", UDim2.fromOffset(20, 20))
	ring.Position = UDim2.fromScale(0.5, 0.5)
	-- Ink first, and bone over it.
	for index, color in { C.Ink, C.Bone } do
		local copy = holder(ring, "Line", UDim2.fromScale(1, 1))
		copy.Position = UDim2.fromScale(0.5, 0.5)
		copy.ZIndex = index
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = copy
		local stroke = Instance.new("UIStroke")
		stroke.Color = color
		stroke.Thickness = if index == 1 then 5.5 else 2.5
		stroke.Parent = copy
	end
	for _, side in { -1, 1 } do
		bar(nose, UDim2.fromOffset(14, 3), UDim2.new(0.5, side * 24, 0.5, 0), C.Bone)
	end
	bar(nose, UDim2.fromOffset(3, 3), UDim2.fromScale(0.5, 0.5), C.Bone)
	local dot = bar(parent, UDim2.fromOffset(9, 9), UDim2.new(), C.Yellow)
	dot.Name = "Stick"
	dot.Visible = false
	return nose, dot
end

-- Four corners.
local function buildBox(parent: Instance): (Frame, { Frame }, TextLabel)
	local box = holder(parent, "Lock", UDim2.fromOffset(40, 40))
	local bars = {} :: { Frame }
	for _, corner in { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1) } do
		for _, isUpright in { false, true } do
			local side = bar(
				box,
				if isUpright then UDim2.new(0, 4, 0.3, 0) else UDim2.new(0.3, 0, 0, 4),
				UDim2.fromScale(corner.X, corner.Y),
				C.Bone
			)
			side.AnchorPoint = corner
			table.insert(bars, side)
		end
	end
	local label = words(box, 17, C.White)
	label.Position = UDim2.new(0.5, 0, 0, -14)
	box.Visible = false
	return box, bars, label
end

type Gauge = { Set: (share: number, color: Color3) -> (), frame: Frame }

-- Upright, with what it is about under it.
local function buildGauge(parent: Instance, name: string, side: number, text: string): Gauge
	local frame = holder(parent, name, UDim2.fromOffset(GAUGE.X, GAUGE.Y))
	frame.BackgroundTransparency = 0
	frame.BackgroundColor3 = C.Ink
	frame.BorderSizePixel = 0
	local edge = Instance.new("UIStroke")
	edge.Color = C.Ink
	edge.Thickness = 3
	edge.LineJoinMode = Enum.LineJoinMode.Miter
	edge.Parent = frame
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	fill.Parent = frame
	local label = words(frame, 15, C.White)
	label.Position = UDim2.new(0.5, 0, 1, 16)
	label.Text = text
	HudScale.Attach(frame, 0.62)
	HudScale.Bind(frame, function()
		local camera = workspace.CurrentCamera
		local across = if camera then camera.ViewportSize.X else 1280
		local out = math.min(GAUGE_OUT * HudScale.Get(0.62), across * GAUGE_SHARE)
		frame.Position = UDim2.new(0.5, side * out, 0.5, 6)
	end)
	local last, lastColor = -1, C.Ink
	return {
		frame = frame,
		Set = function(share: number, color: Color3)
			local at = math.round(math.clamp(share, 0, 1) * 200) / 200
			if at ~= last then
				last = at
				fill.Size = UDim2.fromScale(1, at)
			end
			if color ~= lastColor then
				lastColor = color
				fill.BackgroundColor3 = color
			end
		end,
	}
end

local function shareOf(speed: number): number
	return (speed - SLOWEST) / (FASTEST - SLOWEST)
end

function JetHud.New(): Hud
	local gui = Instance.new("ScreenGui")
	gui.Name = "JetHud"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	-- As the camera counts, so a place in its view needs no conversion (LockController).
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ResetOnSpawn = false
	gui.DisplayOrder = -1
	gui.Enabled = false

	local nose, dot = buildNose(gui)
	local lead = bar(gui, UDim2.fromOffset(12, 12), UDim2.new(), C.Yellow)
	lead.Name = "Lead"
	lead.Rotation = 45
	lead.Visible = false
	local box, bars, boxWords = buildBox(gui)

	local speed = buildGauge(gui, "Speed", -1, "SPEED")
	-- Where it turns best, for whoever wants to know why a hard turn went so wide.
	local best = Instance.new("Frame")
	best.Name = "Best"
	best.AnchorPoint = Vector2.new(1, 1)
	best.Position = UDim2.new(0, -6, 1 - shareOf(BEST_FROM), 0)
	best.Size = UDim2.new(0, 5, shareOf(BEST_TO) - shareOf(BEST_FROM), 0)
	best.BackgroundColor3 = C.Green
	best.BorderSizePixel = 0
	best.Parent = speed.frame
	local bestEdge = Instance.new("UIStroke")
	bestEdge.Color = C.Ink
	bestEdge.Thickness = INK
	bestEdge.LineJoinMode = Enum.LineJoinMode.Miter
	bestEdge.Parent = best
	local boost = buildGauge(gui, "Boost", 1, "BOOST")

	local warning = Instance.new("Frame")
	warning.Name = "Warning"
	warning.AnchorPoint = Vector2.new(0.5, 0.5)
	warning.Position = UDim2.fromScale(0.5, 0.31)
	warning.Size = UDim2.fromOffset(330, 50)
	warning.Visible = false
	warning.Parent = gui
	local skin = Look.Dress(warning, "Plate", C.Red)
	local warningWords = Instance.new("TextLabel")
	warningWords.BackgroundTransparency = 1
	warningWords.Position = UDim2.fromOffset(16, 0)
	warningWords.Size = UDim2.new(1, -32, 1, -3)
	warningWords.FontFace = Look.Face.Plate
	warningWords.TextScaled = true
	warningWords.TextColor3 = C.White
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 26
	limit.Parent = warningWords
	warningWords.Parent = warning
	HudScale.Attach(warning, 0.66)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local warned = ""
	local boxColor = C.Bone
	local function drawLock(view: View)
		local lock = view.lock
		box.Visible = lock ~= nil
		if not lock then
			return
		end
		-- It closes in as it takes hold.
		local extent = math.clamp(lock.extent, SMALLEST * HudScale.Get(0.8), LARGEST)
			* (2 + (1 - lock.share) * 1.6)
		box.Position = UDim2.fromOffset(lock.at.X, lock.at.Y)
		box.Size = UDim2.fromOffset(extent, extent)
		local color = if lock.isReady then C.Red elseif lock.share > 0 then C.Yellow else C.Bone
		if color ~= boxColor then
			boxColor = color
			for _, side in bars do
				side.BackgroundColor3 = color
			end
			if lock.isReady then
				Look.Pop(box, 1.5, 0.2)
			end
		end
		local text = if not lock.isReady
			then ""
			elseif view.wait > 0.05 then "RELOADING"
			else "LOCKED"
		if boxWords.Text ~= text then
			boxWords.Text = text
		end
	end

	return {
		Draw = function(view: View)
			if gui.Enabled ~= view.isShown then
				gui.Enabled = view.isShown
			end
			if not view.isShown then
				return
			end
			local at = view.nose
			nose.Visible = at ~= nil
			if at then
				nose.Position = UDim2.fromOffset(at.X, at.Y)
			end
			local stick = view.stick
			dot.Visible = at ~= nil and stick ~= nil and stick.Magnitude > 0.06
			if at and stick and dot.Visible then
				local reach = STICK_REACH * HudScale.Get(0.7)
				dot.Position = UDim2.fromOffset(at.X + stick.X * reach, at.Y + stick.Y * reach)
			end
			lead.Visible = view.lead ~= nil
			if view.lead then
				lead.Position = UDim2.fromOffset(view.lead.X, view.lead.Y)
			end
			drawLock(view)
			speed.Set(
				shareOf(view.speed),
				if view.speed < JetFlight.StallOver
					then C.Red
					elseif view.speed >= BEST_FROM and view.speed <= BEST_TO then C.Green
					else C.Bone
			)
			boost.Set(view.boost, if view.isDry then C.Red else C.Orange)
			local text = view.warning or ""
			if text ~= warned then
				warned = text
				warning.Visible = text ~= ""
				if text ~= "" then
					warningWords.Text = text
					skin.Tint(if view.isCalm then C.Yellow else C.Red)
					warningWords.TextColor3 = if view.isCalm then C.Ink else C.White
					Look.Pop(warning, 1.3, 0.2)
				end
			end
		end,
		Destroy = function()
			gui:Destroy()
		end,
	}
end

return table.freeze(JetHud)
