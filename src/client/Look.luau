--!strict

-- What the interface is made of. Each side has its own: a kaiju's is black ink with
-- torn edges, a commander's is painted metal with its corners cut off. Whatever both
-- sides see (the guide, the clock, the settings) is dressed for whoever is looking.
--
-- Every shape and picture is on one of two sheets, drawn by assets/ui/build_ui.py.
-- They are white, and tinted here; the ink in them stays black.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local LookSheet = require(script.Parent.LookSheet)
local Faces = require(ReplicatedStorage.Shared.Faces)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

local player = Players.LocalPlayer
local rgb = Color3.fromRGB

local SHAPES = "rbxassetid://81319064250296"
local ICONS = "rbxassetid://75496095668838"
-- The shapes are drawn at twice their size.
local SHEET_SCALE = 0.5

local Look = {}

Look.Color = table.freeze({
	Ink = rgb(21, 16, 14),
	-- A shade off the ink, for a box inside a box.
	Soot = rgb(52, 43, 39),
	Ash = rgb(176, 163, 150),
	Bone = rgb(255, 241, 214),
	White = rgb(255, 255, 255),
	Steel = rgb(190, 196, 202),
	Slate = rgb(92, 98, 106),
	Yellow = rgb(255, 200, 10),
	Orange = rgb(255, 132, 24),
	Red = rgb(244, 58, 44),
	Green = rgb(46, 196, 92),
	Blue = rgb(40, 150, 255),
	Purple = rgb(164, 91, 255),
	-- Marks a wild place, and whatever sends anybody to one.
	Wild = rgb(112, 236, 140),
	-- And one where something waits for whoever is first.
	Treasure = rgb(255, 184, 44),
})
local C = Look.Color

Look.Face = Faces

export type Side = "Kaiju" | "Commander"

function Look.Side(): Side
	return if PlayerRole.IsKaiju(player) then "Kaiju" else "Commander"
end

local watchers = {} :: { [Instance]: () -> () }

-- Runs now, and again whenever the player changes sides, for as long as `owner` lives.
function Look.OnSide(owner: Instance, run: () -> ())
	watchers[owner] = run
	owner.Destroying:Once(function()
		watchers[owner] = nil
	end)
	run()
end

player:GetAttributeChangedSignal(PlayerRole.Attribute):Connect(function()
	for _, run in table.clone(watchers) do
		run()
	end
end)

-- Shapes ----------------------------------------------------------------------------

local function cut(image: any, shape: string)
	local spot = LookSheet.Shapes[shape]
	image.Image = SHAPES
	image.ImageRectOffset = spot.at
	image.ImageRectSize = spot.size
	if spot.slice then
		image.ScaleType = Enum.ScaleType.Slice
		image.SliceCenter = spot.slice
		image.SliceScale = SHEET_SCALE
	else
		image.ScaleType = Enum.ScaleType.Stretch
	end
end

function Look.Shape(parent: Instance?, shape: string, color: Color3?): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = shape
	image.BackgroundTransparency = 1
	image.ImageColor3 = color or C.White
	image.Size = UDim2.fromScale(1, 1)
	cut(image, shape)
	image.Parent = parent
	return image
end

function Look.SetShape(image: any, shape: string)
	cut(image, shape)
end

function Look.SetIcon(image: any, icon: string)
	local index = LookSheet.Icons[icon] or 0
	local cell = LookSheet.IconCell
	image.Image = ICONS
	image.ImageRectSize = Vector2.new(cell, cell)
	image.ImageRectOffset = Vector2.new(index % 8 * cell, index // 8 * cell)
end

function Look.Icon(parent: Instance?, icon: string, extent: number, color: Color3?): ImageLabel
	local image = Instance.new("ImageLabel")
	image.Name = "Icon"
	image.BackgroundTransparency = 1
	image.ScaleType = Enum.ScaleType.Fit
	image.Size = UDim2.fromOffset(extent, extent)
	image.ImageColor3 = color or C.White
	Look.SetIcon(image, icon)
	image.Parent = parent
	return image
end

-- Words -----------------------------------------------------------------------------

-- Ink round the letters, so that they can be read over anything.
function Look.Outline(label: Instance, thickness: number, color: Color3?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Name = "Outline"
	stroke.Color = color or C.Ink
	stroke.Thickness = thickness
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	stroke.Parent = label
	return stroke
end

-- For what both sides read: a heading, the words under it, and what matters less.
export type Words = "Title" | "Body" | "Quiet"
local WORDS = table.freeze({
	Kaiju = table.freeze({
		Title = { face = Look.Face.Shout, color = C.Yellow },
		Body = { face = Look.Face.Body, color = C.Bone },
		Quiet = { face = Look.Face.Body, color = C.Ash },
	}),
	Commander = table.freeze({
		Title = { face = Look.Face.Plate, color = C.Ink },
		Body = { face = Look.Face.Body, color = C.Ink },
		Quiet = { face = Look.Face.Body, color = C.Slate },
	}),
}) :: any

function Look.WordColor(words: Words): Color3
	return WORDS[Look.Side()][words].color
end

function Look.Write(label: any, words: Words)
	Look.OnSide(label, function()
		local own = WORDS[Look.Side()][words]
		label.FontFace = own.face
		label.TextColor3 = own.color
	end)
end

-- Panels and buttons ----------------------------------------------------------------

-- What a kind of box looks like on each side. A box with no colour of its own takes the
-- one it is given.
type Kind = { shape: string, color: Color3? }
local KINDS: { [string]: { Kaiju: Kind, Commander: Kind } } = table.freeze({
	-- The one thing to look at.
	Main = {
		Kaiju = { shape = "Torn", color = C.White },
		Commander = { shape = "PlateScrews", color = C.Yellow },
	},
	-- Everything else that is read and not pressed.
	Info = {
		Kaiju = { shape = "Torn", color = C.White },
		Commander = { shape = "PlateScrews", color = C.White },
	},
	-- Small, and behind bars and pale words.
	Dark = {
		Kaiju = { shape = "Torn", color = C.White },
		Commander = { shape = "Plate", color = C.Soot },
	},
	Button = {
		Kaiju = { shape = "TornPaint" },
		Commander = { shape = "Plate" },
	},
	Poster = { Kaiju = { shape = "Poster" }, Commander = { shape = "Poster" } },
	Ink = {
		Kaiju = { shape = "Torn", color = C.White },
		Commander = { shape = "Torn", color = C.White },
	},
	Plate = { Kaiju = { shape = "Plate" }, Commander = { shape = "Plate" } },
	Flat = { Kaiju = { shape = "PlateFlat" }, Commander = { shape = "PlateFlat" } },
	Paint = { Kaiju = { shape = "TornPaint" }, Commander = { shape = "TornPaint" } },
	Disc = { Kaiju = { shape = "Disc" }, Commander = { shape = "Bolt" } },
}) :: any

export type Skin = {
	image: ImageLabel,
	-- The words of a button or a label, which its picture would otherwise cover.
	words: TextLabel?,
	Set: (kind: string, color: Color3?) -> (),
	Tint: (color: Color3) -> (),
}

local COPIED = table.freeze({
	"Text",
	"FontFace",
	"TextSize",
	"TextColor3",
	"TextWrapped",
	"TextXAlignment",
	"TextYAlignment",
	"TextTruncate",
	"TextScaled",
	"RichText",
	"LineHeight",
})

-- A child is always drawn over the words of its parent, so they move to one as well. The
-- button keeps its own, unseen: whoever wrote them can go on writing them there.
local function lift(target: any): TextLabel
	local words = Instance.new("TextLabel")
	words.Name = "Words"
	words.BackgroundTransparency = 1
	words.Size = UDim2.fromScale(1, 1)
	words.ZIndex = 1
	for _, property in COPIED do
		(words :: any)[property] = target[property]
		target:GetPropertyChangedSignal(property):Connect(function()
			(words :: any)[property] = target[property]
		end)
	end
	target.TextTransparency = 1
	-- LocaleFit leaves it alone, and fits the words that can be seen.
	target:SetAttribute("WordsMoved", true)
	for _, child in target:GetChildren() do
		if child:IsA("UITextSizeConstraint") then
			child:Clone().Parent = words
		end
	end
	words.Parent = target
	return words
end

-- It goes down when it is pressed, and up a little when it is pointed at.
local PRESS = TweenInfo.new(0.06, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local function feel(button: GuiButton, movers: { GuiObject })
	-- Where they rest is only known once somebody has laid the button out, so it is looked
	-- up when a press begins, and not again until they have settled.
	local homes = {} :: { [GuiObject]: UDim2 }
	local isAway = false
	local function sink(by: number)
		if by ~= 0 and not isAway then
			isAway = true
			for _, mover in movers do
				homes[mover] = mover.Position
			end
		elseif not isAway then
			return
		end
		for index, mover in movers do
			local tween = TweenService:Create(
				mover,
				PRESS,
				{ Position = homes[mover] + UDim2.fromOffset(0, by) }
			)
			if by == 0 and index == 1 then
				tween.Completed:Once(function(state)
					if state == Enum.PlaybackState.Completed then
						isAway = false
					end
				end)
			end
			tween:Play()
		end
	end
	button.MouseButton1Down:Connect(function()
		sink(4)
	end)
	button.MouseButton1Up:Connect(function()
		sink(0)
	end)
	button.MouseLeave:Connect(function()
		sink(0)
	end)
	button.MouseEnter:Connect(function()
		sink(-2)
	end)
end

-- What shows where a controller is.
local function selection(): Frame
	local frame = Instance.new("Frame")
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromOffset(-3, -3)
	frame.Size = UDim2.new(1, 6, 1, 6)
	local stroke = Instance.new("UIStroke")
	stroke.Color = C.White
	stroke.Thickness = 5
	stroke.LineJoinMode = Enum.LineJoinMode.Miter
	stroke.Parent = frame
	return frame
end

-- Puts a picture behind a frame, a label or a button in place of its flat colour. Its
-- screen has to draw by sibling, or the picture lands on top of what is in it.
function Look.Dress(target: GuiObject, kind: string, color: Color3?): Skin
	target.BackgroundTransparency = 1
	target.BorderSizePixel = 0
	local image = Instance.new("ImageLabel")
	image.Name = "Skin"
	image.BackgroundTransparency = 1
	image.Size = UDim2.fromScale(1, 1)
	image.ZIndex = -5
	image.Parent = target
	local pad = target:FindFirstChildOfClass("UIPadding")
	if pad then
		local padding = pad
		local function fit()
			image.Position =
				UDim2.fromOffset(-padding.PaddingLeft.Offset, -padding.PaddingTop.Offset)
			image.Size = UDim2.new(
				1,
				padding.PaddingLeft.Offset + padding.PaddingRight.Offset,
				1,
				padding.PaddingTop.Offset + padding.PaddingBottom.Offset
			)
		end
		padding.Changed:Connect(fit)
		fit()
	end
	local words: TextLabel? = nil
	if target:IsA("TextButton") or target:IsA("TextLabel") then
		words = lift(target)
	end
	if target:IsA("GuiButton") then
		target.AutoButtonColor = false
		target.SelectionImageObject = selection()
		if not pad then
			feel(target, if words then { image :: GuiObject, words } else { image })
		end
	end
	local shown, tint = kind, color
	local function draw()
		local look = KINDS[shown][Look.Side()]
		cut(image, look.shape)
		image.ImageColor3 = look.color or tint or C.White
	end
	Look.OnSide(image, draw)
	return {
		image = image,
		words = words,
		Set = function(newKind: string, newColor: Color3?)
			if newKind ~= shown or newColor ~= tint then
				shown, tint = newKind, newColor
				draw()
			end
		end,
		Tint = function(newColor: Color3)
			if tint ~= newColor then
				tint = newColor
				draw()
			end
		end,
	}
end

-- Ink on what is bright and bone on what is not.
function Look.On(color: Color3): Color3
	return if color.R * 0.3 + color.G * 0.59 + color.B * 0.11 > 0.5 then C.Ink else C.Bone
end

-- A bang: something arrives bigger than it is and settles.
function Look.Pop(target: GuiObject, from: number, seconds: number?)
	local scale = target:FindFirstChild("PopScale") :: UIScale?
	if not scale then
		local made = Instance.new("UIScale")
		made.Name = "PopScale"
		made.Parent = target
		scale = made
	end
	local own = scale :: UIScale
	own.Scale = from
	TweenService:Create(
		own,
		TweenInfo.new(seconds or 0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Scale = 1 }
	):Play()
end

-- A level that rises or falls: everything past `share` is dimmed. The picture has to be
-- all one colour, as a gradient is what does it.
export type Level = { Set: (share: number, full: Color3, empty: Color3) -> () }
function Look.Level(image: GuiObject, upright: boolean): Level
	local gradient = Instance.new("UIGradient")
	-- It turns with its picture, and a level is level however that hangs.
	gradient.Rotation = if upright then -90 - image.Rotation else 0
	gradient.Parent = image
	local lastAt, lastFull, lastEmpty = -1, C.White, C.White
	return {
		Set = function(share: number, full: Color3, empty: Color3)
			local at = math.clamp(math.round(share * 200) / 200, 0.002, 0.996)
			if at == lastAt and full == lastFull and empty == lastEmpty then
				return
			end
			lastAt, lastFull, lastEmpty = at, full, empty
			gradient.Color = if share >= 0.998
				then ColorSequence.new(full)
				elseif share <= 0.002 then ColorSequence.new(empty)
				else ColorSequence.new({
					ColorSequenceKeypoint.new(0, full),
					ColorSequenceKeypoint.new(at, full),
					ColorSequenceKeypoint.new(at + 0.003, empty),
					ColorSequenceKeypoint.new(1, empty),
				})
		end,
	}
end

return table.freeze(Look)
