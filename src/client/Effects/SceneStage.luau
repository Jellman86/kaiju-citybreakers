--!strict

-- The screen for a short scene: two black bars close in, and nothing else of the game's
-- is on it until the scene is over. A kaiju's evolution (EvolveScene) and the start of a
-- commander's round (OpeningShotController) are both played on it.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Look = require(script.Parent.Parent.Look)

-- How much of the screen each bar takes.
local BAR = 0.12

export type Stage = {
	gui: ScreenGui,
	bars: { Frame }, -- top, then bottom
	-- Every frame, after whatever else shows things. Something can come on half way
	-- through, and that has to wait as well.
	Hold: () -> (),
	-- 1 is all the way in, 0 is off the screen.
	SetBars: (share: number) -> (),
	Close: () -> (),
}

local SceneStage = {}

-- How far up from the bottom the words of a scene stand.
SceneStage.Foot = 1 - BAR

local function bar(parent: Instance, top: boolean): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = Look.Color.Ink
	frame.BorderSizePixel = 0
	frame.AnchorPoint = Vector2.new(0, if top then 0 else 1)
	frame.Position = UDim2.fromScale(0, if top then 0 else 1)
	frame.Size = UDim2.fromScale(1, 0)
	frame.Parent = parent
	return frame
end

function SceneStage.Open(name: string): Stage
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 40
	gui.Parent = playerGui
	local bars = { bar(gui, true), bar(gui, false) }
	local quick = TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	for _, frame in bars do
		TweenService:Create(frame, quick, { Size = UDim2.fromScale(1, BAR) }):Play()
	end
	-- Whatever was on comes back after it.
	local hidden = {} :: { [ScreenGui]: boolean }

	return {
		gui = gui,
		bars = bars,
		Hold = function()
			for _, other in playerGui:GetChildren() do
				if other:IsA("ScreenGui") and other ~= gui and other.Enabled then
					hidden[other] = true
					other.Enabled = false
				end
			end
		end,
		SetBars = function(share: number)
			for _, frame in bars do
				frame.Size = UDim2.fromScale(1, BAR * math.clamp(share, 0, 1))
			end
		end,
		Close = function()
			gui:Destroy()
			for other in hidden do
				other.Enabled = true
			end
			table.clear(hidden)
		end,
	}
end

return table.freeze(SceneStage)
