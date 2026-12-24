--!strict

-- The title card. It covers the first seconds while the island streams in and
-- the models download, so nobody's first sight of the game is white trees.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local PropKit = require(ReplicatedStorage.Shared.World.PropKit)

local player = Players.LocalPlayer

local MINIMUM_SECONDS = 2
local MAXIMUM_SECONDS = 10
local INK = Color3.fromRGB(8, 14, 24)
local CYAN = Color3.fromRGB(53, 225, 211)
local HINTS = {
	"Commanders: stand in a gun's ring to capture it. It then shoots by itself.",
	"Kaiju: break a town on the way for energy, and evolve before you reach a city.",
	"Commanders: a buggy and a helicopter wait where you start.",
	"Kaiju: you can walk through low buildings. Tall ones have to be smashed.",
	"The kaiju's glowing spots take far more damage. Aim for them.",
}

local TitleController = {}

local function label(
	parent: Instance,
	text: string,
	size: number,
	color: Color3,
	y: UDim
): TextLabel
	local created = Instance.new("TextLabel")
	created.BackgroundTransparency = 1
	created.AnchorPoint = Vector2.new(0.5, 0.5)
	created.Position = UDim2.new(UDim.new(0.5, 0), y)
	created.Size = UDim2.new(0.9, 0, 0, size + 10)
	created.Font = Enum.Font.GothamBlack
	created.Text = text
	created.TextColor3 = color
	created.TextScaled = true
	created.Parent = parent
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = size
	limit.Parent = created
	return created
end

function TitleController.Start(onSettled: () -> ())
	local gui = Instance.new("ScreenGui")
	gui.Name = "TitleCard"
	gui.DisplayOrder = 100
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	local canvas = Instance.new("CanvasGroup")
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.BackgroundColor3 = INK
	canvas.BorderSizePixel = 0
	canvas.Active = true
	canvas.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 190, 230)),
	})
	gradient.Parent = canvas

	label(canvas, "KAIJU", 92, Color3.fromRGB(241, 245, 249), UDim.new(0.36, 0))
	label(canvas, "CITYBREAKERS", 58, CYAN, UDim.new(0.36, 78))
	local hint = label(
		canvas,
		HINTS[math.random(1, #HINTS)],
		18,
		Color3.fromRGB(176, 194, 214),
		UDim.new(0.8, 0)
	)
	hint.Font = Enum.Font.GothamMedium

	local track = Instance.new("Frame")
	track.AnchorPoint = Vector2.new(0.5, 0.5)
	track.Position = UDim2.fromScale(0.5, 0.7)
	track.Size = UDim2.new(0.34, 0, 0, 6)
	track.BackgroundColor3 = Color3.fromRGB(38, 52, 72)
	track.BorderSizePixel = 0
	track.Parent = canvas
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = CYAN
	fill.BorderSizePixel = 0
	fill.Parent = track
	for _, bar in { track, fill } do
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = bar
	end

	task.spawn(function()
		local startedAt = os.clock()
		local textures = PropKit.TextureIds()
		local loaded = 0
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(textures, function()
					loaded += 1
				end)
			end)
			loaded = #textures
		end)
		while true do
			local elapsed = os.clock() - startedAt
			local ready = loaded / math.max(1, #textures)
			fill.Size = UDim2.fromScale(
				math.clamp(math.max(ready * 0.9, elapsed / MAXIMUM_SECONDS), 0, 1),
				1
			)
			local character = player.Character
			local arrived = character ~= nil and character:FindFirstChild("HumanoidRootPart") ~= nil
			if
				elapsed > MAXIMUM_SECONDS
				or (elapsed > MINIMUM_SECONDS and ready >= 1 and arrived)
			then
				break
			end
			task.wait(0.05)
		end
		fill.Size = UDim2.fromScale(1, 1)
		-- One more beat for the character to be placed on the command deck.
		task.wait(0.6)
		canvas.Active = false
		onSettled()
		local fade = TweenService:Create(canvas, TweenInfo.new(0.6), { GroupTransparency = 1 })
		fade:Play()
		fade.Completed:Wait()
		gui:Destroy()
	end)
end

return TitleController
