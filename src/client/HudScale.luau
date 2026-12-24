--!strict

-- The HUD is drawn for an iPad or a monitor. Short screens (phones held sideways)
-- shrink each panel by the same amount, down to a floor that keeps its text legible.
local Workspace = game:GetService("Workspace")

local InputKind = require(script.Parent.InputKind)

local HudScale = {}

-- Provisional: checked against the simulated phones and iPads, not on a device.
local FULL_SIZE_HEIGHT = 620
local COMPACT_HEIGHT = 500
-- A controller on a tall screen is a television seen from a sofa. Provisional.
local SOFA_HEIGHT = 1000
local SOFA_SCALE = 1.22

local function viewportHeight(): number
	local camera = Workspace.CurrentCamera
	return if camera then camera.ViewportSize.Y else FULL_SIZE_HEIGHT
end

function HudScale.Get(floor: number): number
	if InputKind.Get() == Enum.PreferredInput.Gamepad and viewportHeight() >= SOFA_HEIGHT then
		return SOFA_SCALE
	end
	return math.clamp(viewportHeight() / FULL_SIZE_HEIGHT, floor, 1)
end

function HudScale.IsCompact(): boolean
	return viewportHeight() < COMPACT_HEIGHT
end

function HudScale.IsTouch(): boolean
	return InputKind.Get() == Enum.PreferredInput.Touch
end

-- Runs the layout now and whenever the screen or the input device changes, until
-- the owner is destroyed.
function HudScale.Bind(owner: Instance, layout: () -> ())
	local sizeConnection: RBXScriptConnection? = nil
	local function watchCamera()
		if sizeConnection then
			sizeConnection:Disconnect()
			sizeConnection = nil
		end
		local camera = Workspace.CurrentCamera
		if camera then
			sizeConnection = camera:GetPropertyChangedSignal("ViewportSize"):Connect(layout)
		end
		layout()
	end
	local cameraConnection = Workspace:GetPropertyChangedSignal("CurrentCamera")
		:Connect(watchCamera)
	local inputConnection = InputKind.Changed:Connect(layout)
	watchCamera()
	owner.Destroying:Once(function()
		cameraConnection:Disconnect()
		inputConnection:Disconnect()
		if sizeConnection then
			sizeConnection:Disconnect()
		end
	end)
end

function HudScale.Attach(target: GuiObject, floor: number)
	local scale = Instance.new("UIScale")
	scale.Parent = target
	HudScale.Bind(target, function()
		scale.Scale = HudScale.Get(floor)
	end)
end

return table.freeze(HudScale)
