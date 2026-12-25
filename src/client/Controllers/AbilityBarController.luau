--!strict

-- The kaiju's six attacks, their buttons, and how long until each is ready.
-- Touch screens already have this on the round buttons, so this is for a keyboard
-- or a gamepad, where nothing else says which key does what.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local HudScale = require(script.Parent.Parent.HudScale)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

local rgb = Color3.fromRGB
local INK = rgb(13, 18, 28)
local PANEL = rgb(22, 32, 48)
local TEXT = rgb(241, 245, 249)
local MUTED = rgb(150, 164, 184)
local CYAN = rgb(53, 225, 211)
local REFRESH_SECONDS = 0.08
-- Six of them fit beside the kaiju's energy on a screen 1280 wide.
local SLOT_WIDTH = 110
local SLOT_COUNT = 6

local player = Players.LocalPlayer

type Slot = { name: TextLabel, key: Buttons.Cap, cover: Frame, stroke: UIStroke }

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

	local key = Buttons.CreateCap(box, 28, nil)
	key.frame.AnchorPoint = Vector2.new(0, 0.5)
	key.frame.Position = UDim2.new(0, 6, 0.5, 0)
	key.frame.ZIndex = 3
	local name = Instance.new("TextLabel")
	name.Name = "Attack"
	name.BackgroundTransparency = 1
	name.AnchorPoint = Vector2.new(1, 0)
	name.Position = UDim2.new(1, -5, 0, 0)
	name.Size = UDim2.new(1, -58, 1, 0)
	name.Font = Enum.Font.GothamBlack
	name.TextScaled = true
	name.TextColor3 = TEXT
	name.ZIndex = 3
	name.Parent = box
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 13
	limit.Parent = name
	return { name = name, key = key, cover = cover, stroke = stroke }
end

function AbilityBarController:_refresh()
	local gui = self._gui :: ScreenGui
	local preferred = InputKind.Get()
	gui.Enabled = PlayerRole.IsKaiju(player)
		and player:GetAttribute("RoundActive") == true
		and preferred ~= Enum.PreferredInput.Touch
		and player:GetAttribute(PanelState.Attribute.Map) ~= true
	if not gui.Enabled then
		return
	end
	local gamepad = preferred == Enum.PreferredInput.Gamepad
	for index, ability in self._combatController:GetAbilities() do
		local slot = self._slots[index]
		if not slot then
			continue
		end
		slot.key.Set(ActionPad.KeyFor(ability.id, gamepad))
		slot.name.Size = UDim2.new(1, -(slot.key.frame.Size.X.Offset + 16), 1, 0)
		local idle = ability.wait > 0 or ability.problem ~= nil
		slot.name.Text = if ability.wait > 0
			then string.format("%.1f", ability.wait)
			elseif ability.problem then `{string.upper(ability.label)}\n{ability.problem}`
			else string.upper(ability.label)
		slot.name.TextColor3 = if idle then MUTED else TEXT
		slot.cover.Size =
			UDim2.fromScale(math.clamp(ability.wait / math.max(ability.length, 0.1), 0, 1), 1)
		slot.stroke.Transparency = if idle then 0.85 else 0.5
	end
end

function AbilityBarController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "AbilityBarHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	local bar = Instance.new("Frame")
	bar.Name = "AbilityBar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -12)
	bar.Size = UDim2.fromOffset(8 + SLOT_COUNT * (SLOT_WIDTH + 8), 56)
	bar.BackgroundColor3 = INK
	bar.BackgroundTransparency = 0.16
	bar.BorderSizePixel = 0
	bar.Parent = gui
	corner(bar, 12)
	HudScale.Attach(bar, 0.8)
	for index = 1, SLOT_COUNT do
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
