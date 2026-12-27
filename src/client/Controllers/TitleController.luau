--!strict

-- The title card. It covers the first seconds while the island streams in and
-- the models download, so nobody's first sight of the game is white trees.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Bar = require(script.Parent.Parent.Bar)
local Look = require(script.Parent.Parent.Look)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local PropKit = require(ReplicatedStorage.Shared.World.PropKit)

local player = Players.LocalPlayer

local MINIMUM_SECONDS = 2
local MAXIMUM_SECONDS = 10
local HINTS = {
	"Commanders: stand in a gun's ring to capture it. It fires on its own.",
	"Kaiju: smash a town first. You must evolve before you can take on a city.",
	"Commanders: a fast ride is waiting where you start.",
	"Kaiju: stomp right through low buildings. Smash the tall ones.",
	"Aim for the kaiju's yellow spots for far more damage.",
}

local TitleController = {}

-- It is there for as long as nothing behind it can be seen.
TitleController.GuiName = "TitleCard"

local function label(
	parent: Instance,
	text: string,
	size: number,
	color: Color3,
	position: UDim2,
	extent: UDim2
): TextLabel
	local created = Instance.new("TextLabel")
	created.BackgroundTransparency = 1
	created.AnchorPoint = Vector2.new(0.5, 0.5)
	created.Position = position
	created.Size = extent
	created.FontFace = Look.Face.Shout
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
	local C = Look.Color
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = TitleController.GuiName
	gui.DisplayOrder = 100
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")

	-- A film poster: a burning sky, the city in ink along the bottom, and what is
	-- coming for it.
	local canvas = Instance.new("CanvasGroup")
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.BackgroundColor3 = C.White
	canvas.BorderSizePixel = 0
	canvas.Active = true
	canvas.Parent = gui
	local heaven = Instance.new("Frame")
	heaven.Size = UDim2.fromScale(1, 1)
	heaven.BackgroundColor3 = C.White
	heaven.BorderSizePixel = 0
	heaven.ZIndex = 0
	heaven.Parent = canvas
	local sky = Instance.new("UIGradient")
	sky.Rotation = 90
	sky.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, C.Red:Lerp(C.Ink, 0.25)),
		ColorSequenceKeypoint.new(0.55, C.Red),
		ColorSequenceKeypoint.new(1, C.Orange),
	})
	sky.Parent = heaven
	local rays = Look.Shape(canvas, "Rays", C.Yellow)
	rays.AnchorPoint = Vector2.new(0.5, 0.5)
	rays.Position = UDim2.fromScale(0.5, 0.33)
	rays.Size = UDim2.fromScale(1.5, 1.5)
	rays.SizeConstraint = Enum.SizeConstraint.RelativeXX
	rays.ImageTransparency = 0.35
	local beast = Look.Icon(canvas, "Kaiju", 10, C.Ink)
	beast.AnchorPoint = Vector2.new(0.5, 0.5)
	beast.Position = UDim2.fromScale(0.5, 0.33)
	beast.Size = UDim2.fromScale(0.62, 0.62)
	beast.SizeConstraint = Enum.SizeConstraint.RelativeYY
	-- Every city has the same skyline here, as wide as the screen needs.
	for index = 0, 5 do
		local city = Look.Icon(canvas, "City", 10, C.Ink)
		city.AnchorPoint = Vector2.new(0.5, 1)
		city.SizeConstraint = Enum.SizeConstraint.RelativeYY
		city.Position = UDim2.fromScale(index / 5, 0.86 + (index % 2) * 0.03)
		city.Size = UDim2.fromScale(0.34, 0.34)
		city.ZIndex = 2
	end
	local ground = Instance.new("Frame")
	ground.AnchorPoint = Vector2.new(0, 1)
	ground.Position = UDim2.fromScale(0, 1)
	ground.Size = UDim2.fromScale(1, 0.18)
	ground.BackgroundColor3 = C.Ink
	ground.BorderSizePixel = 0
	ground.ZIndex = 2
	ground.Parent = canvas

	-- Letters stop growing at a hundred pixels, so the name grows by its scale.
	local name = Instance.new("Frame")
	name.AnchorPoint = Vector2.new(0.5, 0.5)
	name.Position = UDim2.fromScale(0.5, 0.63)
	name.Size = UDim2.fromOffset(520, 160)
	name.BackgroundTransparency = 1
	name.Rotation = -4
	name.ZIndex = 4
	name.Parent = canvas
	local grow = Instance.new("UIScale")
	grow.Parent = name
	local function fit()
		grow.Scale = math.min(canvas.AbsoluteSize.X * 0.86 / 520, canvas.AbsoluteSize.Y * 0.4 / 160)
	end
	canvas:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	fit()
	local first =
		label(name, "KAIJU", 100, C.Yellow, UDim2.new(0.5, 0, 0, 46), UDim2.fromOffset(520, 104))
	Look.Outline(first, 7)
	local second = label(
		name,
		"CITYBREAKERS",
		66,
		C.White,
		UDim2.new(0.5, 0, 0, 122),
		UDim2.fromOffset(520, 70)
	)
	second.ZIndex = 2
	Look.Outline(second, 6)
	local hint = label(
		canvas,
		HINTS[math.random(1, #HINTS)],
		24,
		C.Bone,
		UDim2.fromScale(0.5, 0.955),
		UDim2.new(0.9, 0, 0, 30)
	)
	hint.FontFace = Look.Face.Body
	hint.ZIndex = 4
	local bar = Bar.Torn(canvas, UDim2.new(0.5, -190, 0.88, -22), UDim2.fromOffset(380, 34))
	bar.frame.ZIndex = 4
	Look.Pop(first, 1.5, 0.5)

	task.spawn(function()
		local startedAt = os.clock()
		local textures = PropKit.TextureIds(PropKit.NamesOn(MapRoster.InPlay().id))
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
			bar.Set(math.max(ready * 0.9, elapsed / MAXIMUM_SECONDS), C.Yellow)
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
		bar.Set(1, C.Yellow)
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
