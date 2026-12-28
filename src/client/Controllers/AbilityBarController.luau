--!strict

-- The kaiju's six attacks, their buttons, and how long until each is ready: three on
-- either side of its evolution (EvolutionController), and one more on the left for a kaiju
-- that leaps. Touch screens already have this on
-- the round buttons, so this is for a keyboard or a gamepad, where nothing else says
-- which key does what.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionLook = require(script.Parent.Parent.ActionLook)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Bar = require(script.Parent.Parent.Bar)
local Buttons = require(script.Parent.Parent.Buttons)
local FirstRoundStage = require(script.Parent.Parent.FirstRoundStage)
local HudScale = require(script.Parent.Parent.HudScale)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LocaleFit = require(script.Parent.Parent.LocaleFit)
local Look = require(script.Parent.Parent.Look)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

local C = Look.Color
local REFRESH_SECONDS = 0.05
local SLOT_WIDTH, DISC = 92, 72
local SLOT_COUNT = 6
-- What the evolution takes up between the third and the fourth.
local MIDDLE = 168
local HEIGHT = 128
local NAME_SIZE = 22

local player = Players.LocalPlayer

type Slot = {
	box: Frame,
	disc: ImageLabel,
	level: Look.Level,
	icon: ImageLabel,
	name: TextLabel,
	key: Buttons.Cap,
	id: string,
	waited: boolean,
}

local AbilityBarController = {}
AbilityBarController.__index = AbilityBarController

function AbilityBarController.new(combatController: any)
	return setmetatable({
		_combatController = combatController,
		_gui = nil :: ScreenGui?,
		_slots = {} :: { Slot },
		_breath = nil :: Bar.Bar?,
		_connection = nil :: RBXScriptConnection?,
		_clock = 0,
	}, AbilityBarController)
end

local function buildSlot(parent: Frame, index: number): Slot
	local box = Instance.new("Frame")
	box.Name = `Attack{index}`
	local side = if index > SLOT_COUNT
		then -SLOT_WIDTH * (SLOT_COUNT + 1)
		elseif index > SLOT_COUNT / 2 then MIDDLE
		else 0
	box.Position = UDim2.fromOffset((index - 1) * SLOT_WIDTH + side, 0)
	box.Visible = index <= SLOT_COUNT
	box.Size = UDim2.new(0, SLOT_WIDTH, 1, 0)
	box.BackgroundTransparency = 1
	box.Parent = parent
	local disc = Look.Shape(box, "Disc")
	disc.AnchorPoint = Vector2.new(0.5, 0)
	disc.Position = UDim2.new(0.5, 0, 0, 24)
	disc.Size = UDim2.fromOffset(DISC, DISC)
	-- No two of them are torn the same way.
	disc.Rotation = index * 47
	local icon = Look.Icon(box, "Smash", 44, C.Bone)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.new(0.5, 0, 0, 24 + DISC / 2)
	icon.ZIndex = 2
	local key = Buttons.CreateCap(box, 26, nil)
	key.frame.AnchorPoint = Vector2.new(0.5, 0)
	key.frame.Position = UDim2.new(0.5, 0, 0, 8)
	key.frame.ZIndex = 4
	local name = Instance.new("TextLabel")
	name.Name = "Attack"
	name.BackgroundTransparency = 1
	name.AnchorPoint = Vector2.new(0.5, 1)
	name.Position = UDim2.fromScale(0.5, 1)
	name.Size = UDim2.new(1, -2, 0, 32)
	name.FontFace = Look.Face.Shout
	name.TextSize = NAME_SIZE
	name.TextColor3 = C.Bone
	name.ZIndex = 3
	name.Parent = box
	Look.Outline(name, 3.5)
	return {
		box = box,
		disc = disc,
		level = Look.Level(disc, true),
		icon = icon,
		name = name,
		key = key,
		id = "",
		waited = false,
	}
end

function AbilityBarController:_refresh()
	local gui = self._gui :: ScreenGui
	local preferred = InputKind.Get()
	gui.Enabled = PlayerRole.IsKaiju(player)
		and player:GetAttribute("RoundActive") == true
		and preferred ~= Enum.PreferredInput.Touch
		and player:GetAttribute(PanelState.Attribute.Map) ~= true
		and player:GetAttribute(PanelState.CardsUp) ~= true
	if not gui.Enabled then
		return
	end
	local breath = self._breath
	if breath then
		local left, runs = self._combatController:GetSprint()
		breath.frame.Visible = runs or left < 0.995
		breath.Set(left, if runs then C.Bone else C.Ash)
	end
	local gamepad = preferred == Enum.PreferredInput.Gamepad
	local kind = KaijuRoster.Get(player:GetAttribute(KaijuRoster.ActiveAttribute))
	local abilities = self._combatController:GetAbilities()
	self._slots[SLOT_COUNT + 1].box.Visible = #abilities > SLOT_COUNT
	for index, ability in abilities do
		local slot = self._slots[index]
		if not slot then
			continue
		end
		-- Its place stays empty, so that nothing moves when it comes.
		slot.box.Visible = FirstRoundStage.HasButton(ability.id)
		slot.key.Set(ActionPad.KeyFor(if ability.id == "leap" then "jump" else ability.id, gamepad))
		local style = ActionLook.Get(ability.id, kind)
		local icon = ability.icon or (if style then style.icon else nil)
		if icon and slot.id ~= icon then
			slot.id = icon
			Look.SetIcon(slot.icon, icon)
		end
		local waiting = ability.wait > 0
		local idle = waiting or ability.problem ~= nil
		-- With nothing to grab it is only grey. Its name says more than NONE NEAR would.
		slot.name.Text = if waiting
			then string.format("%.1f", ability.wait)
			elseif ability.problem and ability.id ~= "car" then ability.problem
			else string.upper(ability.label)
		if ability.icon then
			-- HELICOPTER is the longest of what a hand can take.
			LocaleFit.SetTextSize(slot.name, if #slot.name.Text > 9 then 19 else NAME_SIZE)
		end
		slot.name.TextColor3 = if idle then C.Ash else C.Bone
		slot.icon.ImageColor3 = if idle then C.Ash else C.Bone
		local color = if style then style.color else C.Orange
		-- It fills up again from below.
		local share = if ability.problem and not waiting
			then ability.share or 0
			else 1 - math.clamp(ability.wait / math.max(ability.length, 0.1), 0, 1)
		slot.level.Set(share, color, color:Lerp(C.Ink, 0.72))
		if slot.waited and not idle then
			Look.Pop(slot.box, 1.18)
		end
		slot.waited = waiting and ability.length > 2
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
	bar.Position = UDim2.new(0.5, 0, 1, -4)
	bar.Size = UDim2.fromOffset(SLOT_COUNT * SLOT_WIDTH + MIDDLE, HEIGHT)
	bar.BackgroundTransparency = 1
	bar.Parent = gui
	HudScale.Attach(bar, 0.8)
	for index = 1, SLOT_COUNT + 1 do
		self._slots[index] = buildSlot(bar, index)
	end
	-- Its breath: a thin line over the attacks, only there while some of it is spent.
	self._breath = Bar.New(bar, UDim2.new(0.5, -110, 0, -14), UDim2.fromOffset(220, 9))
	self._breath.frame.Visible = false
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
