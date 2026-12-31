--!strict

-- What a kaiju may become next, as three posters across the screen. The same three show
-- what is coming while it is still hungry, only then they are dim and cannot be chosen.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Buttons = require(script.Parent.Buttons)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local Look = require(script.Parent.Look)

local C, Face = Look.Color, Look.Face
local WIDTH, HEIGHT, GAP = 248, 344, 26
local STAGE = Vector2.new(WIDTH * 3 + GAP * 2 + 40, 520)

local ICONS: { [string]: string } = table.freeze({
	siege_shockwave = "Quake",
	siege_overbeam = "Core",
	siege_arm = "Throw",
	siege_chain = "Boom",
	siege_temper = "Volcano",
	jug_mineral_hide = "Hide",
	jug_core_feast = "Feast",
	jug_second_wind = "Star",
	jug_big_eater = "Shark",
	jug_pack = "Pack",
	mob_stride = "Stride",
	mob_aa_pulse = "Pulse",
	mob_meteor = "Meteor",
	mob_bulldozer = "Charge",
	mob_quiet = "Eye",
})
local BRANCH: { [string]: Color3 } = table.freeze({
	Siege = Color3.fromRGB(255, 92, 28),
	Juggernaut = Color3.fromRGB(58, 190, 74),
	Mobility = Color3.fromRGB(34, 170, 255),
})
local KEYS = { Enum.KeyCode.One, Enum.KeyCode.Two, Enum.KeyCode.Three }
local PADS = { Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadDown, Enum.KeyCode.DPadRight }
local TILT = { -3, 1.5, 3 }

type Poster = {
	button: TextButton,
	skin: Look.Skin,
	rays: ImageLabel,
	icon: ImageLabel,
	shade: ImageLabel,
	title: TextLabel,
	line: TextLabel,
	stat: TextLabel,
	cap: Buttons.Cap,
	home: UDim2,
}
export type EvolvePosters = {
	Open: (ids: { string }, ready: boolean, accent: Color3) -> (),
	Close: () -> (),
	IsOpen: () -> boolean,
	SetFooter: (words: string) -> (),
}

local EvolvePosters = {}

function EvolvePosters.Icon(id: string): string
	return ICONS[id] or "Evolve"
end

function EvolvePosters.Color(id: string): Color3
	local definition = EconomyContract.GetEvolutionDef(id)
	return if definition then BRANCH[definition.branch] else C.Purple
end

local function text(parent: Instance, face: Font, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = face
	label.TextSize = size
	label.TextColor3 = color
	label.TextWrapped = true
	label.Text = ""
	label.ZIndex = 4
	label.Parent = parent
	return label
end

local function createPoster(parent: Instance, index: number, chosen: () -> ()): Poster
	local button = Instance.new("TextButton")
	button.Name = `Evolution{index}`
	button.Text = ""
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	button.Rotation = TILT[index]
	button.Selectable = false
	button.Parent = parent
	local home =
		UDim2.new(0.5, (index - 2) * (WIDTH + GAP), 0, 296 + (if index == 2 then -8 else 6))
	button.Position = home
	local skin = Look.Dress(button, "Poster", C.Orange)
	local rays = Look.Shape(button, "Rays")
	rays.Position = UDim2.fromScale(0.09, 0.065)
	rays.Size = UDim2.fromScale(0.82, 0.53)
	rays.ZIndex = 1
	local function picture(color: Color3, shift: number, order: number): ImageLabel
		local icon = Look.Icon(button, "Evolve", 146, color)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.new(0.5, shift, 0.322, shift)
		icon.ZIndex = order
		return icon
	end
	local shade, icon = picture(C.Ink, 5, 2), picture(C.Bone, 0, 3)
	local title = text(button, Face.Shout, 33, C.White)
	title.Name = "CardTitle"
	title.Position = UDim2.new(0, 14, 0.55, 0)
	title.Size = UDim2.new(1, -28, 0, 40)
	Look.Outline(title, 5)
	local line = text(button, Face.Body, 17, C.Bone)
	line.Name = "CardDesc"
	line.Position = UDim2.new(0, 26, 0.65, 0)
	line.Size = UDim2.new(1, -52, 0, 42)
	local stat = text(button, Face.Shout, 28, C.Orange)
	stat.Name = "CardStat"
	stat.Position = UDim2.new(0, 14, 0.835, -4)
	stat.Size = UDim2.new(1, -28, 0, 34)
	local cap = Buttons.CreateCap(button, 36, nil)
	cap.frame.AnchorPoint = Vector2.new(0.5, 0.5)
	cap.frame.Position = UDim2.fromScale(0.5, 1)
	cap.frame.ZIndex = 5
	button.Activated:Connect(chosen)
	return {
		button = button,
		skin = skin,
		rays = rays,
		icon = icon,
		shade = shade,
		title = title,
		line = line,
		stat = stat,
		cap = cap,
		home = home,
	}
end

function EvolvePosters.New(choose: (index: number) -> (), away: () -> ()): EvolvePosters
	local gui = Instance.new("ScreenGui")
	gui.Name = "EvolvePosters"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	-- Over the attack buttons of a touch screen (ActionPad).
	gui.DisplayOrder = 30
	gui.Enabled = false
	-- Anywhere that is not a poster puts them away again.
	local back = Instance.new("TextButton")
	back.Name = "Back"
	back.Text = ""
	back.AutoButtonColor = false
	back.Selectable = false
	back.BackgroundColor3 = C.Ink
	back.BackgroundTransparency = 0.72
	back.BorderSizePixel = 0
	back.Position = UDim2.fromScale(-0.2, -0.2)
	back.Size = UDim2.fromScale(1.4, 1.4)
	back.ZIndex = 0
	back.Parent = gui
	back.Activated:Connect(away)
	local vignette = Look.Shape(gui, "Vignette", Color3.new())
	vignette.ZIndex = 1
	local stage = Instance.new("Frame")
	stage.Name = "Stage"
	stage.AnchorPoint = Vector2.new(0.5, 0.5)
	stage.Position = UDim2.fromScale(0.5, 0.5)
	stage.Size = UDim2.fromOffset(STAGE.X, STAGE.Y)
	stage.BackgroundTransparency = 1
	stage.ZIndex = 2
	stage.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Parent = stage
	local function fit()
		local room = gui.AbsoluteSize
		scale.Scale = math.clamp(
			math.min((room.X - 24) / STAGE.X, (room.Y - 12) / STAGE.Y),
			0.4,
			math.max(1, room.Y / 900)
		)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	fit()

	local scratches = Look.Shape(stage, "Scratches", C.Purple)
	scratches.AnchorPoint = Vector2.new(0.5, 0.5)
	scratches.Position = UDim2.new(0.5, 60, 0, 50)
	scratches.Size = UDim2.fromOffset(620, 118)
	scratches.ZIndex = 1
	local heading = text(stage, Face.Shout, 84, C.Bone)
	heading.Name = "Header"
	heading.TextWrapped = false
	heading.AnchorPoint = Vector2.new(0.5, 0)
	heading.Position = UDim2.fromScale(0.5, 0)
	heading.Size = UDim2.new(1, -40, 0, 96)
	heading.Rotation = -2
	heading.ZIndex = 2
	Look.Outline(heading, 7)
	local footer = text(stage, Face.Shout, 28, C.Yellow)
	footer.Name = "Footer"
	footer.AnchorPoint = Vector2.new(0.5, 1)
	footer.Position = UDim2.fromScale(0.5, 1)
	footer.Size = UDim2.new(1, -20, 0, 32)
	footer.ZIndex = 2
	Look.Outline(footer, 4)

	local posters = {} :: { Poster }
	for index = 1, 3 do
		posters[index] = createPoster(stage, index, function()
			choose(index)
		end)
	end

	return {
		Open = function(ids: { string }, ready: boolean, accent: Color3)
			heading.Text = if ready then "EVOLVE!" else "COMING NEXT"
			scratches.ImageColor3 = accent
			local device = Buttons.Device()
			for index, poster in posters do
				local id = ids[index]
				local definition = if id then EconomyContract.GetEvolutionDef(id) else nil
				poster.button.Visible = definition ~= nil
				if not definition then
					continue
				end
				local color = EvolvePosters.Color(id)
				local shown = if ready then color else color:Lerp(C.Ink, 0.45)
				poster.skin.Tint(shown)
				poster.rays.ImageTransparency = if ready then 0 else 0.6
				Look.SetIcon(poster.icon, EvolvePosters.Icon(id))
				Look.SetIcon(poster.shade, EvolvePosters.Icon(id))
				poster.icon.ImageColor3 = if ready then C.Bone else C.Ash
				poster.title.Text = string.upper(definition.title)
				poster.line.Text = definition.description
				poster.stat.Text = definition.stat
				poster.stat.TextColor3 = color:Lerp(C.White, 0.15)
				poster.cap.frame.Visible = ready and device ~= "Touch"
				poster.cap.Set(if device == "Gamepad" then PADS[index] else KEYS[index])
				-- Slapped up one after another.
				local button = poster.button
				button.Position = poster.home + UDim2.fromOffset(0, 420)
				TweenService:Create(
					button,
					TweenInfo.new(
						0.34,
						Enum.EasingStyle.Back,
						Enum.EasingDirection.Out,
						0,
						false,
						(index - 1) * 0.07
					),
					{ Position = poster.home }
				):Play()
			end
			gui.Enabled = true
			Look.Pop(heading, 1.8, 0.3)
		end,
		Close = function()
			gui.Enabled = false
		end,
		IsOpen = function()
			return gui.Enabled
		end,
		SetFooter = function(words: string)
			if footer.Text ~= words then
				footer.Text = words
			end
		end,
	}
end

return table.freeze(EvolvePosters)
