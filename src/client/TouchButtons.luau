--!strict

-- Lays ContextActionService's touch buttons out as thumb-sized circles in the
-- bottom-right corner. Used while seated, when Roblox's own jump button is off.
local ContextActionService = game:GetService("ContextActionService")

local MIN_SIZE = 72
local MAX_SIZE = 92
local HEIGHT_RATIO = 0.24

export type Button = { action: string, color: Color3 }

local TouchButtons = {}

TouchButtons.Color = table.freeze({
	Fire = Color3.fromRGB(230, 123, 45),
	Exit = Color3.fromRGB(70, 86, 105),
	Move = Color3.fromRGB(52, 145, 230),
})

local function style(button: ImageButton, color: Color3, size: number)
	button.AnchorPoint = Vector2.zero
	button.Size = UDim2.fromOffset(size, size)
	button.ImageColor3 = color
	if button:FindFirstChild("SeatButtonStroke") then
		return
	end
	local stroke = Instance.new("UIStroke")
	stroke.Name = "SeatButtonStroke"
	stroke.Color = Color3.fromRGB(240, 246, 255)
	stroke.Thickness = 3
	stroke.Transparency = 0.18
	stroke.Parent = button
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = button
end

local function layout(buttons: { Button })
	for index, entry in buttons do
		local button = ContextActionService:GetButton(entry.action)
		local frame = button and button.Parent
		if
			not button
			or not button:IsA("ImageButton")
			or not frame
			or not frame:IsA("GuiObject")
		then
			continue
		end
		local area = frame.AbsoluteSize
		local size = math.clamp(math.round(area.Y * HEIGHT_RATIO), MIN_SIZE, MAX_SIZE)
		local gap = math.max(14, math.round(size * 0.18))
		-- Two to a column, filling upwards and then towards the middle. A phone's
		-- button area is too short for that and gets a single row.
		local rows = if area.Y >= (size + gap) * 2 then 2 else 1
		local column = (index - 1) // rows
		local row = (index - 1) % rows
		ContextActionService:SetPosition(
			entry.action,
			UDim2.fromOffset(
				math.round(area.X - (gap + size) * (column + 1)),
				math.max(gap, math.round(area.Y - (gap + size) * (row + 1)))
			)
		)
		style(button, entry.color, size)
	end
end

-- Keeps the buttons in place until the returned function is called. The first
-- button is the easiest to reach.
function TouchButtons.Arrange(buttons: { Button }): () -> ()
	local connections = {} :: { RBXScriptConnection }
	local released = false
	-- The buttons do not exist until the frame after BindAction.
	task.defer(function()
		if released then
			return
		end
		layout(buttons)
		local first = ContextActionService:GetButton(buttons[1].action)
		local frame = first and first.Parent
		if frame and frame:IsA("GuiObject") then
			for _, property in { "AbsoluteSize", "AbsolutePosition" } do
				table.insert(
					connections,
					frame:GetPropertyChangedSignal(property):Connect(function()
						layout(buttons)
					end)
				)
			end
		end
	end)
	return function()
		released = true
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end
end

return table.freeze(TouchButtons)
