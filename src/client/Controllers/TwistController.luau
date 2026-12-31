--!strict

-- Says what is different about this round (RoundTwist), large and once, as soon as the
-- player can see the battle. In the lobby the card by the pad has said it already
-- (QueueController). With more than one, they come one after another. Whoever joins in the
-- middle is told as they come in. When it is over it says the same way who finished it, and
-- with what (FinishRules), while everybody looks at what is left.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local ComebackRules = require(ReplicatedStorage.Shared.ComebackRules)
local FinishRules = require(ReplicatedStorage.Shared.FinishRules)
local HudScale = require(script.Parent.Parent.HudScale)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local LastMinute = require(ReplicatedStorage.Shared.LastMinute)
local LocaleFit = require(script.Parent.Parent.LocaleFit)
local Look = require(script.Parent.Parent.Look)
local MeteorStreaks = require(script.Parent.Parent.Effects.MeteorStreaks)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local RunRules = require(ReplicatedStorage.Shared.RunRules)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local SpectateController = require(script.Parent.SpectateController)
local UiKit = require(script.Parent.Parent.UiKit)

local player = Players.LocalPlayer
local C, Face = Look.Color, Look.Face

local WIDTH = 760
-- After the view has settled on the player.
local AFTER_SECONDS = 0.5
local SHOWN_SECONDS = 4.5
-- The name of the round first, and then two with a sentence each, or all of them in a row
-- like drumbeats: nobody reads nine sentences while a kaiju is waking.
local NAME_SECONDS, PAIR_SECONDS, BEAT_SECONDS, LAST_SECONDS = 1.6, 3, 0.55, 1.4
local LEAVE_SECONDS = 0.3
-- Who finished it: shorter than the shortest look at how it ended (RoundLength.Finale).
local FINISH_SECONDS = 3.6
-- A scene is over by then, or something has gone wrong with it.
local PATIENCE_SECONDS = 12

local TwistController = {}

type Stamp = { title: string, line: string?, icon: string, accent: Color3, seconds: number }
type Card = { gui: ScreenGui, holder: Frame, words: TextLabel }

local function build(stamp: Stamp): Card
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

	local scratches = Look.Shape(holder, "Scratches", stamp.accent)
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
	local icon = Look.Icon(badge, stamp.icon, 60, stamp.accent)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.fromScale(0.5, 0.5)
	local words =
		UiKit.Label(heading, UDim2.new(), UDim2.fromOffset(0, 100), 76, C.Bone, Face.Shout)
	words.AutomaticSize = Enum.AutomaticSize.X
	words.LayoutOrder = 2
	words.TextWrapped = false
	words.Text = stamp.title
	Look.Outline(words, 6)

	local line = stamp.line
	if line then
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
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, holder = holder, words = words }
end

-- Everything to be said about this round, in order.
local function stampsOf(twists: { RoundTwist.Twist }): { Stamp }
	local kind = RoundTwist.Kind()
	local isKaiju = PlayerRole.IsKaiju(player)
	local stamps = {} :: { Stamp }
	if #twists > 1 then
		local look = RunRules.Kinds[kind]
		table.insert(stamps, {
			title = look.title,
			line = look.say,
			icon = if kind == "Big" then "Boom" else "Star",
			accent = C.Yellow,
			seconds = NAME_SECONDS,
		})
	end
	local isBig = kind == "Big"
	for index, twist in twists do
		table.insert(stamps, {
			title = twist.title,
			line = if isBig then nil elseif isKaiju then twist.kaiju else twist.commander,
			icon = twist.icon,
			accent = twist.accent,
			seconds = if #twists == 1
				then SHOWN_SECONDS
				elseif not isBig then PAIR_SECONDS
				elseif index == #twists then LAST_SECONDS
				else BEAT_SECONDS,
		})
	end
	return stamps
end

-- Who starts stronger this time, and by how much. Everybody hears of it: your own, if you are
-- one of them, or else theirs.
local function comebackStamps(): { Stamp }
	local own: number? = player:GetAttribute(ComebackRules.Attribute) :: any
	local kaiju, commanders, team = nil :: Player?, {} :: { Player }, 0
	for _, who in Players:GetPlayers() do
		local isCommander = PlayerRole.IsHuman(who)
		team += if isCommander then 1 else 0
		if who:GetAttribute(ComebackRules.Attribute) == nil then
			continue
		elseif isCommander then
			table.insert(commanders, who)
		else
			kaiju = who
		end
	end
	local function levelOf(who: Player): number
		return tonumber(who:GetAttribute(ComebackRules.Attribute)) or 0
	end
	local function healthOf(who: Player): number
		return math.round((ComebackRules.KaijuHealth(levelOf(who)) - 1) * 100)
	end
	local line: string?
	if own and PlayerRole.IsKaiju(player) then
		line = `You have {healthOf(player)}% more health this time!`
	elseif own then
		line = `You start with {ComebackRules.Points(own, team)} more points this time!`
	elseif kaiju then
		line = `{kaiju.DisplayName} has {healthOf(kaiju)}% more health this time!`
	elseif #commanders == 1 then
		local points = ComebackRules.Points(levelOf(commanders[1]), team)
		line = `{commanders[1].DisplayName} starts with {points} more points this time!`
	elseif #commanders > 1 then
		line = "The commanders start with more points this time!"
	else
		return {}
	end
	return {
		{
			title = "COMEBACK!",
			line = line,
			icon = "Star",
			accent = C.Yellow,
			seconds = PAIR_SECONDS,
		},
	}
end

function TwistController.Start(roundController: any)
	local shown = nil :: Card?
	local run = 0
	local function clear()
		run += 1
		if shown then
			shown.gui:Destroy()
			shown = nil
			-- Only its own: LAST STAND! may be up (LastStandController).
			player:SetAttribute(PanelState.Stamp, nil)
		end
	end
	-- Until nothing else is in the same place. False if there is something newer to say by then.
	-- Another stamp always goes by itself, and is waited for however long the rest took.
	local function waitForStage(mine: number): boolean
		local since = os.clock()
		while
			mine == run
			and PanelState.IsStageTaken()
			and (
				player:GetAttribute(PanelState.Stamp) == true
				or os.clock() - since < PATIENCE_SECONDS
			)
		do
			task.wait(0.1)
		end
		return mine == run
	end
	-- One after another, and then up and away.
	local function stampAll(mine: number, stamps: { Stamp })
		player:SetAttribute(PanelState.Stamp, true)
		local card: Card? = nil
		for _, stamp in stamps do
			if card then
				card.gui:Destroy()
			end
			card = build(stamp)
			shown = card
			Look.Pop(card.words, 1.9, math.min(0.3, stamp.seconds * 0.5))
			Sfx.Play("Capture", nil, 0.7)
			task.wait(stamp.seconds)
			if mine ~= run then
				return
			end
		end
		if not card then
			return
		end
		-- To where the clock is.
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
	local function announce()
		clear()
		local mine = run
		local twists = RoundTwist.InPlay()
		task.wait(AFTER_SECONDS)
		if not waitForStage(mine) or PlayerRole.IsSpectator(player) then
			return
		end
		local stamps = if #twists > 0 then stampsOf(twists) else {}
		for _, stamp in comebackStamps() do
			table.insert(stamps, stamp)
		end
		if #stamps > 0 then
			stampAll(mine, stamps)
		end
	end
	-- For everybody who is in it, or is watching.
	local function sayLastMinute()
		if
			not LastMinute.IsOn()
			or (PlayerRole.IsSpectator(player) and not SpectateController.IsWatching())
		then
			return
		end
		clear()
		local mine = run
		if not waitForStage(mine) or not LastMinute.IsOn() then
			return
		end
		local own = LastMinute.Stamp
		stampAll(mine, {
			{
				title = own.title,
				line = own.line,
				icon = own.icon,
				accent = C.Red,
				seconds = own.seconds,
			},
		})
	end
	local function sayFinish(finish: FinishRules.Finish)
		clear()
		local words = FinishRules.Words(finish, player.UserId, PlayerRole.IsHuman(player))
		if not words then
			return
		end
		local mine = run
		if not waitForStage(mine) then
			return
		end
		local isKaiju = finish.side == "Kaiju"
		stampAll(mine, {
			{
				title = if isKaiju then "KAIJU DEFEATED!" else "LAST CITY DOWN!",
				line = LocaleFit.Say(words),
				icon = if isKaiju then "Kaiju" else "City",
				accent = C.Red,
				seconds = FINISH_SECONDS,
			},
		})
	end

	local phase, round = "", nil :: number?
	-- The round they have been told about. Somebody who joins in the middle is told then.
	local told: number? = nil
	local function look()
		local isActive = phase == "Active"
		local isOut = PlayerRole.IsSpectator(player)
		-- Not over the lobby, for whoever is only waiting there.
		local sees = not isOut or SpectateController.IsWatching()
		MeteorStreaks.Show(isActive and sees and RoundTwist.Is(RoundTwist.Meteors))
		if not isActive or isOut then
			clear()
		elseif told ~= round then
			told = round
			task.spawn(announce)
		end
	end
	roundController:OnChanged(function(snapshot: any)
		if snapshot.phase ~= phase then
			local wasActive = phase == "Active"
			phase, round = snapshot.phase, snapshot.roundNumber
			look()
			-- Not to whoever comes in later, nor in the lobby.
			if
				wasActive
				and phase == "Results"
				and snapshot.finish
				and (not PlayerRole.IsSpectator(player) or SpectateController.IsWatching())
			then
				task.spawn(sayFinish, snapshot.finish)
			end
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal(LastMinute.Attribute):Connect(sayLastMinute)
	player:GetAttributeChangedSignal(PlayerRole.Attribute):Connect(look)
	player:GetAttributeChangedSignal(LobbyContract.Attribute.Watching):Connect(look)
end

return TwistController
