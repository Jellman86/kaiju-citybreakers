--!strict

-- The kaiju's three attacks, their buttons, and how long until each is ready.
-- Touch screens already have this on the round buttons, so this is for a keyboard
-- or a gamepad, where nothing else says which key does what.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage.Shared.Config)
local HudScale = require(script.Parent.Parent.HudScale)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

local rgb = Color3.fromRGB
local INK = rgb(13, 18, 28)
local PANEL = rgb(22, 32, 48)
local TEXT = rgb(241, 245, 249)
local MUTED = rgb(150, 164, 184)
local CYAN = rgb(53, 225, 211)
local REFRESH_SECONDS = 0.08
local SLOT_WIDTH = 124

local KEYS = table.freeze({
	Keyboard = table.freeze({ "CLICK", "Q", "R" }),
	Gamepad = table.freeze({ "RT", "LT", "X" }),
})

local player = Players.LocalPlayer

type Slot = { name: TextLabel, key: TextLabel, cover: Frame, stroke: UIStroke }

local AbilityBarController = {}
AbilityBarController.__index = AbilityBarController

function AbilityBarController.new(combatController: any)
	return setmetatable({
		_combatController = combatController,
		_gui = nil :: ScreenGui?,
		_slots = {} :: { Slot },
		_connection = nil :: RBXScriptConnection?,
		_clock = 0,
	}, AbilityBarController)
end

local function corner(parent: Instance, radius: number)
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0, radius)
	round.Parent = parent
end

local function buildSlot(parent: Frame, index: number): Slot
	local box = Instance.new("Frame")
	box.Name = `Attack{index}`
	box.Position = UDim2.fromOffset(8 + (index - 1) * (SLOT_WIDTH + 8), 8)
	box.Size = UDim2.fromOffset(SLOT_WIDTH, 40)
	box.BackgroundColor3 = PANEL
	box.BorderSizePixel = 0
	box.ClipsDescendants = true
	box.Parent = parent
	corner(box, 8)
	local stroke = Instance.new("UIStroke")
	stroke.Color = CYAN
	stroke.Thickness = 1.5
	stroke.Transparency = 0.5
	stroke.Parent = box

	-- Slides away to the right as the attack comes back.
	local cover = Instance.new("Frame")
	cover.Name = "Cooldown"
	cover.AnchorPoint = Vector2.new(1, 0)
	cover.Position = UDim2.fromScale(1, 0)
	cover.Size = UDim2.fromScale(0, 1)
	cover.BackgroundColor3 = INK
	cover.BackgroundTransparency = 0.25
	cover.BorderSizePixel = 0
	cover.ZIndex = 2
	cover.Parent = box

	local function text(x: number, width: number, size: number): TextLabel
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(x, 0)
		label.Size = UDim2.new(0, width, 1, 0)
		label.Font = Enum.Font.GothamBlack
		label.TextSize = size
		label.TextColor3 = TEXT
		label.ZIndex = 3
		label.Parent = box
		return label
	end
	local key = text(6, 42, 12)
	key.Name = "Key"
	key.TextColor3 = CYAN
	local name = text(48, SLOT_WIDTH - 52, 13)
	name.Name = "Attack"
	return { name = name, key = key, cover = cover, stroke = stroke }
end

function AbilityBarController:_refresh()
	local gui = self._gui :: ScreenGui
	local preferred = UserInputService.PreferredInput
	gui.Enabled = PlayerRole.IsKaiju(player)
		and player:GetAttribute("RoundActive") == true
		and preferred ~= Enum.PreferredInput.Touch
		and player:GetAttribute(PanelState.Attribute.Map) ~= true
	if not gui.Enabled then
		return
	end
	local kind = KaijuRoster.Get(player:GetAttribute(KaijuRoster.ActiveAttribute))
	local charge, special = self._combatController:GetCooldowns()
	local names = { "SMASH", "CHARGE", string.upper(kind.specialLabel) }
	local waits = { 0, charge, special }
	local lengths = {
		1,
		Config.Combat.ChargeCooldownSeconds,
		if kind.special == "Quake"
			then Config.Combat.QuakeCooldownSeconds
			else Config.Combat.BeamCooldownSeconds,
	}
	local keys = if preferred == Enum.PreferredInput.Gamepad then KEYS.Gamepad else KEYS.Keyboard
	for index, slot in self._slots do
		local wait = waits[index]
		slot.key.Text = keys[index]
		slot.name.Text = if wait > 0 then string.format("%.1f", wait) else names[index]
		slot.name.TextColor3 = if wait > 0 then MUTED else TEXT
		slot.cover.Size = UDim2.fromScale(math.clamp(wait / lengths[index], 0, 1), 1)
		slot.stroke.Transparency = if wait > 0 then 0.85 else 0.5
	end
end

function AbilityBarController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbilityBarHud"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	local bar = Instance.new("Frame")
	bar.Name = "AbilityBar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -12)
	bar.Size = UDim2.fromOffset(8 + 3 * (SLOT_WIDTH + 8), 56)
	bar.BackgroundColor3 = INK
	bar.BackgroundTransparency = 0.16
	bar.BorderSizePixel = 0
	bar.Parent = gui
	corner(bar, 12)
	HudScale.Attach(bar, 0.8)
	for index = 1, 3 do
		self._slots[index] = buildSlot(bar, index)
	end
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= REFRESH_SECONDS then
			self._clock = 0
			self:_refresh()
		end
	end)
end

function AbilityBarController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return AbilityBarController
