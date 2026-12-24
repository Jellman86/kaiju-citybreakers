--!strict

-- The one bar the game uses for health, captures, fuel and charge, so that a bar
-- always looks and moves the same. When it drops, a pale strip stays behind for a
-- moment and shows how much was lost.
local TweenService = game:GetService("TweenService")

local Bar = {}

local rgb = Color3.fromRGB
local TRACK = rgb(36, 44, 58)
local LOST = rgb(255, 236, 214)
local MOVE = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local CATCH_UP = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, 0.3)
-- Less than this is not worth moving for.
local SMALLEST = 0.002

Bar.Color = table.freeze({
	Good = rgb(94, 226, 138),
	Worn = rgb(255, 186, 62),
	Bad = rgb(239, 82, 72),
	Work = rgb(65, 177, 255),
})

-- Health is green, then amber, then red, wherever it is shown.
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

local function round(parent: Instance)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = parent
end

function Bar.New(parent: Instance, position: UDim2, size: UDim2): Bar
	local frame = Instance.new("Frame")
	frame.Name = "Bar"
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = TRACK
	frame.BackgroundTransparency = 0.1
	frame.BorderSizePixel = 0
	round(frame)
	local function strip(name: string, order: number, color: Color3): Frame
		local made = Instance.new("Frame")
		made.Name = name
		made.Size = UDim2.fromScale(0, 1)
		made.BackgroundColor3 = color
		made.BorderSizePixel = 0
		made.ZIndex = order
		round(made)
		made.Parent = frame
		return made
	end
	local lost = strip("Lost", 1, LOST)
	local fill = strip("Fill", 2, Bar.Color.Good)
	frame.Parent = parent

	local shown = 0
	local catching: Tween? = nil
	return {
		frame = frame,
		Set = function(share: number, color: Color3?, now: boolean?)
			local wanted = if share == share then math.clamp(share, 0, 1) else 0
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

return table.freeze(Bar)
