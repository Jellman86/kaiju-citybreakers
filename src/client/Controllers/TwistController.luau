--!strict

-- Says what is different about this round (RoundTwist), large and once, as soon as the
-- player can see the battle. In the lobby the card by the pad has said it already
-- (QueueController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local HudScale = require(script.Parent.Parent.HudScale)
local Look = require(script.Parent.Parent.Look)
local MeteorStreaks = require(script.Parent.Parent.Effects.MeteorStreaks)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)

local player = Players.LocalPlayer
local C, Face = Look.Color, Look.Face

local WIDTH = 760
-- After the view has settled on the player.
local AFTER_SECONDS = 0.5
local SHOWN_SECONDS = 4.5
local LEAVE_SECONDS = 0.3
-- A scene is over by then, or something has gone wrong with it.
local PATIENCE_SECONDS = 12

local TwistController = {}

type Card = { gui: ScreenGui, holder: Frame, words: TextLabel }

local function build(twist: RoundTwist.Twist, line: string): Card
	local gui = Instance.new("ScreenGui")
	gui.Name = "TwistHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.DisplayOrder = 6
	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.36)
	holder.Size = UDim2.fromOffset(WIDTH, 170)
	holder.BackgroundTransparency = 1
	holder.Parent = gui
	HudScale.Attach(holder, 0.6)

	local scratches = Look.Shape(holder, "Scratches", twist.accent)
	scratches.Size = UDim2.fromOffset(WIDTH, 122)
	-- As wide as the picture and the words are together, in any language.
	local heading = Instance.new("Frame")
	heading.AnchorPoint = Vector2.new(0.5, 0)
	heading.Position = UDim2.fromScale(0.5, 0)
	heading.Size = UDim2.fromOffset(0, 122)
	heading.AutomaticSize = Enum.AutomaticSize.X
	heading.BackgroundTransparency = 1
	heading.Rotation = -2
	heading.ZIndex = 2
	heading.Parent = holder
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, 14)
	row.Parent = heading
	local badge = Look.Shape(heading, "Disc", C.White)
	badge.Size = UDim2.fromOffset(92, 92)
	local icon = Look.Icon(badge, twist.icon, 60, twist.accent)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	local words =
		UiKit.Label(heading, UDim2.new(), UDim2.fromOffset(0, 100), 76, C.Bone, Face.Shout)
	words.AutomaticSize = Enum.AutomaticSize.X
	words.LayoutOrder = 2
	words.TextWrapped = false
	words.Text = twist.title
	Look.Outline(words, 6)

	local note = UiKit.Label(
		holder,
		UDim2.new(0.5, 0, 0, 122),
		UDim2.fromOffset(0, 40),
		22,
		C.Bone,
		Face.Body
	)
	note.AnchorPoint = Vector2.new(0.5, 0)
	note.AutomaticSize = Enum.AutomaticSize.X
	note.TextWrapped = false
	note.Text = line
	note.ZIndex = 2
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 26)
	padding.PaddingRight = UDim.new(0, 26)
	padding.Parent = note
	Look.Dress(note, "Ink")
	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, holder = holder, words = words }
end

function TwistController.Start(roundController: any)
	local shown = nil :: Card?
	local run = 0
	local function clear()
		run += 1
		if shown then
			shown.gui:Destroy()
			shown = nil
		end
		player:SetAttribute(PanelState.Stamp, nil)
	end
	local function announce()
		clear()
		local mine = run
		local twist = RoundTwist.InPlay()
		if not twist then
			return
		end
		task.wait(AFTER_SECONDS)
		local since = os.clock()
		while
			mine == run
			and player:GetAttribute(PanelState.Scene) == true
			and os.clock() - since < PATIENCE_SECONDS
		do
			task.wait(0.1)
		end
		if mine ~= run or PlayerRole.IsSpectator(player) then
			return
		end
		local card =
			build(twist, if PlayerRole.IsKaiju(player) then twist.kaiju else twist.commander)
		shown = card
		player:SetAttribute(PanelState.Stamp, true)
		Look.Pop(card.words, 1.9, 0.3)
		Sfx.Play("Capture", nil, 0.7)
		task.wait(SHOWN_SECONDS)
		if mine ~= run then
			return
		end
		-- Up and away, to where the clock is.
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

	local phase = ""
	roundController:OnChanged(function(snapshot: any)
		if snapshot.phase == phase then
			return
		end
		phase = snapshot.phase
		MeteorStreaks.Show(phase == "Active" and RoundTwist.Is(RoundTwist.Meteors))
		if phase == "Active" then
			task.spawn(announce)
		else
			clear()
		end
	end)
end

return TwistController
