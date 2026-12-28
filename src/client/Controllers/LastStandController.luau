--!strict

-- LAST STAND! Says to both sides that one city is left and what that means for them, once,
-- large and with a siren (LastStandRules). The kaiju has a marker on the first of those who
-- are coming, until it can see them for itself. The server does everything else.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local HudScale = require(script.Parent.Parent.HudScale)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local Look = require(script.Parent.Parent.Look)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local MarkerRules = require(ReplicatedStorage.Shared.MarkerRules)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)

local player = Players.LocalPlayer
local ATTRIBUTE = LastStandRules.Attribute
local C, Face = Look.Color, Look.Face

local WIDTH, HEIGHT = 760, 170
local PHONE_WIDTH = 540
local SHOWN_SECONDS, LEAVE_SECONDS = 4.5, 0.3
-- Above the roofs, where the marker of a tank in a street can be seen.
local MARKER_LIFT = Vector3.new(0, 26, 0)

local LastStandController = {}

type Card = { gui: ScreenGui, holder: Frame, title: GuiObject }

local function build(isKaiju: boolean): Card
	local gui = Instance.new("ScreenGui")
	gui.Name = "LastStandHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 6
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.36)
	holder.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	HudScale.Attach(holder, 0.6)
	if isKaiju then
		local scratches = Look.Shape(holder, "Scratches", C.Red)
		scratches.Size = UDim2.fromOffset(WIDTH, 122)
	end

	-- Ink torn out by claws for the kaiju, and painted plates for the commanders.
	local function words(
		text: string,
		top: number,
		height: number,
		size: number,
		face: Font,
		skin: string?,
		paint: Color3?,
		phoneWidth: number?
	): TextLabel
		local label = UiKit.Label(
			holder,
			UDim2.new(0.5, 0, 0, top),
			UDim2.fromOffset(0, height),
			size,
			if isKaiju then C.Bone else C.Ink,
			face
		)
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Text = text
		if phoneWidth and HudScale.IsCompact() then
			-- Two short lines, clear of the buttons on the right.
			label.Size = UDim2.fromOffset(phoneWidth, height + 26)
			label.TextWrapped = true
		else
			label.AutomaticSize = Enum.AutomaticSize.X
			label.TextWrapped = false
		end
		label.ZIndex = 2
		if skin then
			local padding = Instance.new("UIPadding")
			padding.PaddingLeft = UDim.new(0, 26)
			padding.PaddingRight = UDim.new(0, 26)
			padding.Parent = label
			Look.Dress(label, skin, paint)
		end
		return label
	end
	local title: TextLabel
	if isKaiju then
		title = words(LastStandRules.Title, 8, 100, 84, Face.Shout)
		title.Rotation = -2
		Look.Outline(title, 6)
		words(LastStandRules.Say.Kaiju, 122, 40, 22, Face.Body, "Ink", nil, PHONE_WIDTH)
	else
		title = words(LastStandRules.Title, 18, 92, 64, Face.Plate, "Plate", C.Yellow)
		words(LastStandRules.Say.Commander, 118, 40, 22, Face.Body, "Plate", C.White, PHONE_WIDTH)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, holder = holder, title = title }
end

function LastStandController.Start()
	local shown = nil :: Card?
	local run = 0
	local function clear()
		run += 1
		if shown then
			shown.gui:Destroy()
			shown = nil
			player:SetAttribute(PanelState.Stamp, nil)
		end
	end

	-- How long ago it began, or nil if there is none.
	local function age(): number?
		local at = ReplicatedStorage:GetAttribute(ATTRIBUTE.At)
		return if type(at) == "number" then Workspace:GetServerTimeNow() - at else nil
	end

	-- An evolution, another stamp or the choice of a new city has the screen to itself.
	local function isBusy(): boolean
		return player:GetAttribute(PanelState.Scene) == true
			or player:GetAttribute(PanelState.Stamp) == true
			or player:GetAttribute("NeedsEvacuation") == true
	end

	local function announce()
		clear()
		local mine = run
		while true do
			local since = age()
			if not since or since > LastStandRules.NewsSeconds or mine ~= run then
				return
			elseif not isBusy() then
				break
			end
			task.wait(0.1)
		end
		local card = build(PlayerRole.IsKaiju(player))
		if mine ~= run then
			card.gui:Destroy()
			return
		end
		shown = card
		player:SetAttribute(PanelState.Stamp, true)
		Look.Pop(card.title, 1.9, 0.3)
		Sfx.Play("Alarm")
		task.wait(SHOWN_SECONDS)
		if mine ~= run then
			return
		end
		TweenService:Create(
			card.holder,
			TweenInfo.new(LEAVE_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.In),
			{ Position = UDim2.new(0.5, 0, 0, -120) }
		):Play()
		task.wait(LEAVE_SECONDS)
		if mine == run then
			clear()
		end
	end

	local function mark()
		local front = ReplicatedStorage:GetAttribute(ATTRIBUTE.Front)
		local character = player.Character
		if typeof(front) ~= "Vector3" or not PlayerRole.IsKaiju(player) or not character then
			MarkerLayer.Hide(MarkerRules.LastStand)
			return
		end
		MarkerLayer.Show(MarkerRules.LastStand, {
			world = front + MARKER_LIFT,
			text = LastStandRules.Coming,
			color = C.Red,
			icon = "Tank",
			big = true,
			priority = MarkerLayer.Priority.Kaiju,
			distance = (character:GetPivot().Position - front).Magnitude,
		})
	end

	local function look()
		mark()
		if age() and not PlayerRole.IsSpectator(player) then
			task.spawn(announce)
		else
			clear()
		end
	end
	ReplicatedStorage:GetAttributeChangedSignal(ATTRIBUTE.At):Connect(look)
	ReplicatedStorage:GetAttributeChangedSignal(ATTRIBUTE.Front):Connect(mark)
	player:GetAttributeChangedSignal(PlayerRole.Attribute):Connect(look)
	look()
end

return LastStandController
