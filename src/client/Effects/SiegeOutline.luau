--!strict

-- The power station or the core that the player's kaiju is breaking, drawn through its own body,
-- which is wide enough to hide all of it. Every blow that gets through lights it up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local Look = require(script.Parent.Parent.Look)

local FADE = TweenInfo.new(0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local CLEAR, LIT = 0.7, 0.2
-- What it looks like whole, half broken and nearly down.
local WHOLE, WORN, LAST = Look.Color.Bone, Color3.fromRGB(255, 150, 60), Color3.fromRGB(255, 62, 44)

local SiegeOutline = {}

local outline: Highlight? = nil
local fading: Tween? = nil

-- Of two outlines on the same spot of the screen Roblox draws the nearer one only, so the
-- kaiju goes without its own for as long. On this device alone.
local function wearsItsOwn(character: Model?, wears: boolean)
	local shell = if character then character:FindFirstChild(KaijuRoster.ShellName) else nil
	local own = if shell then shell:FindFirstChildOfClass("Highlight") else nil
	if own and own.Enabled ~= wears then
		own.Enabled = wears
	end
end

local function colorAt(left: number): Color3
	return if left > 0.5
		then WORN:Lerp(WHOLE, (left - 0.5) * 2)
		else LAST:Lerp(WORN, math.max(0, left) * 2)
end

-- `model` is nil for nothing. `left` is the share of it that still stands.
function SiegeOutline.Show(model: Model?, character: Model?, parent: Instance, left: number)
	wearsItsOwn(character, model == nil)
	local shown = outline
	if not model then
		if shown then
			shown.Enabled = false
			shown.Adornee = nil
		end
		return
	end
	if not shown then
		shown = Instance.new("Highlight")
		shown.Name = "UnderSiege"
		shown.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		shown.FillColor = Look.Color.Bone
		shown.FillTransparency = CLEAR
		shown.OutlineColor = Look.Color.Bone
		shown.OutlineTransparency = 0
		shown.Parent = parent
		outline = shown
	end
	if shown.Adornee ~= model then
		shown.Adornee = model
	end
	local color = colorAt(left)
	shown.FillColor, shown.OutlineColor = color, color
	shown.Enabled = true
end

function SiegeOutline.Hit()
	local shown = outline
	if not shown or not shown.Enabled then
		return
	end
	if fading then
		fading:Cancel()
	end
	shown.FillTransparency = LIT
	fading = TweenService:Create(shown, FADE, { FillTransparency = CLEAR })
	fading:Play()
end

return table.freeze(SiegeOutline)
