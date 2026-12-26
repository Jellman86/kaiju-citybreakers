--!strict

-- The one bar the game uses for health, captures, fuel and charge, so that a bar
-- always looks and moves the same: ink with paint in it. When it drops, a pale strip
-- stays behind for a moment and shows how much was lost.
local TweenService = game:GetService("TweenService")

local Look = require(script.Parent.Look)

local Bar = {}

local C = Look.Color
local MOVE = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local CATCH_UP = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.3)
-- Less than this is not worth moving for.
local SMALLEST = 0.002

Bar.Color = table.freeze({ Good = C.Green, Worn = C.Yellow, Bad = C.Red, Work = C.Blue })

-- Health is green, then yellow, then red, wherever it is shown.
function Bar.HealthColor(share: number): Color3
	return if share > 0.6
		then Bar.Color.Good
		elseif share > 0.3 then Bar.Color.Worn
		else Bar.Color.Bad
end

export type Bar = {
	frame: Frame,
	-- `now` skips the movement, for when the bar starts to show something else.
	Set: (share: number, color: Color3?, now: boolean?) -> (),
}

local function clean(share: number): number
	return if share == share then math.clamp(share, 0, 1) else 0
end

function Bar.New(parent: Instance, position: UDim2, size: UDim2): Bar
	local frame = Instance.new("Frame")
	frame.Name = "Bar"
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = C.Ink
	frame.BorderSizePixel = 0
	local edge = Instance.new("UIStroke")
	edge.Color = C.Ink
	edge.Thickness = 2
	edge.LineJoinMode = Enum.LineJoinMode.Miter
	edge.Parent = frame
	local function strip(name: string, order: number, color: Color3): Frame
		local made = Instance.new("Frame")
		made.Name = name
		made.Size = UDim2.fromScale(0, 1)
		made.BackgroundColor3 = color
		made.BorderSizePixel = 0
		made.ZIndex = order
		made.Parent = frame
		return made
	end
	local lost = strip("Lost", 1, C.White)
	local fill = strip("Fill", 2, Bar.Color.Good)
	frame.Parent = parent

	local shown = 0
	local catching: Tween? = nil
	return {
		frame = frame,
		Set = function(share: number, color: Color3?, now: boolean?)
			local wanted = clean(share)
			if color and fill.BackgroundColor3 ~= color then
				fill.BackgroundColor3 = color
			end
			if not now and wanted ~= 0 and math.abs(wanted - shown) < SMALLEST then
				return
			end
			local dropped = wanted < shown
			if wanted == shown and not now then
				return
			end
			shown = wanted
			local goal = { Size = UDim2.fromScale(wanted, 1) }
			if now or not dropped then
				if catching then
					catching:Cancel()
					catching = nil
				end
				lost.Size = UDim2.fromScale(0, 1)
			end
			if now or not frame:IsDescendantOf(game) then
				fill.Size = goal.Size
				return
			end
			if dropped then
				if lost.Size.X.Scale < fill.Size.X.Scale then
					lost.Size = fill.Size
				end
				catching = TweenService:Create(lost, CATCH_UP, goal);
				(catching :: Tween):Play()
			end
			TweenService:Create(fill, MOVE, goal):Play()
		end,
	}
end

-- A kaiju's own: a torn strip with paint across it.
function Bar.Torn(parent: Instance, position: UDim2, size: UDim2): Bar
	local frame = Instance.new("Frame")
	frame.Name = "Bar"
	frame.Position = position
	frame.Size = size
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	Look.Shape(frame, "BarTorn")
	local fill = Look.Shape(frame, "BarFill")
	fill.Position = UDim2.new(0, 3, 0.16, 0)
	fill.Size = UDim2.new(1, -8, 0.68, 0)
	fill.ZIndex = 2
	local level = Look.Level(fill, false)
	local paint = C.Red
	local value = Instance.new("NumberValue")
	value.Parent = frame
	local function draw()
		level.Set(value.Value, paint, C.Soot)
	end
	value.Changed:Connect(draw)
	return {
		frame = frame,
		Set = function(share: number, color: Color3?, now: boolean?)
			local wanted = clean(share)
			paint = color or paint
			if now or not frame:IsDescendantOf(game) then
				value.Value = wanted
			elseif math.abs(wanted - value.Value) >= SMALLEST then
				TweenService:Create(value, MOVE, { Value = wanted }):Play()
			end
			draw()
		end,
	}
end

return table.freeze(Bar)
