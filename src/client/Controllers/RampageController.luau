--!strict

-- What the player of a kaiju sees of the chain, of the goals and of a commander it has
-- beaten (RampageService): a count that gets louder on the right, one line under the guide,
-- and a shout across the top, which is also for the other things it does to hit back. They
-- only draw what the server has written on the player. Everybody sees the steam; that is
-- RageAura.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ActionLook = require(script.Parent.Parent.ActionLook)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Bar = require(script.Parent.Parent.Bar)
local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local CityState = require(ReplicatedStorage.Shared.World.CityState)
local Config = require(ReplicatedStorage.Shared.Config)
local HudPlaces = require(script.Parent.Parent.HudPlaces)
local HudScale = require(script.Parent.Parent.HudScale)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local Look = require(script.Parent.Parent.Look)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local Rumble = require(script.Parent.Parent.Effects.Rumble)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local TimberRules = require(ReplicatedStorage.Shared.TimberRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)
local UiKit = require(script.Parent.Parent.UiKit)

local player = Players.LocalPlayer
local C, Face = Look.Color, Look.Face
local CHAIN, CHALLENGE = RampageRules.Attribute, ChallengeRules.Attribute
local TROPHY = RampageRules.Trophy
local TIMBER = TimberRules.Attribute
local CALM: RampageRules.Tuning = Config.Rampage
local TEMPERED = RampageRules.Tempered(CALM, Config.Rampage.Temper)

-- One thing is not a chain yet.
local SHOWN_FROM = 2
local BURST = Vector2.new(170, 132)
-- Off the sights in the middle of the screen, and off the buttons.
local GAP = 14
local LAYOUT_SECONDS = 0.25
-- Bars that take seconds to empty are gone over twenty times in each.
local DRAW_SECONDS = 0.05

local CARD = Vector2.new(356, 80)
-- Only the title stays once there has been time to read the rest: a kaiju has a goal card
-- of its own right above it.
local SLIM, READ_SECONDS = 44, 8
local RESULT_SECONDS = 2.8
local HURRY_SECONDS = 10

local SHOUT = Vector2.new(560, 150)
local SHOUT_SECONDS = 3.2
-- How much of that the widest line in it takes up.
local TROPHY_WIDTH = 470

-- What is shouted, by what it has done.
local FEATS = Config.Rampage.Feats
local BEATEN = "COMMANDER DOWN!"
local SHOUTS: { [string]: string } = table.freeze({
	Batted = "KNOCKED BACK!",
	Sunk = "SUBMARINE SUNK!",
	Shaken = "SHOOK THEM OFF!",
	Cracked = "CRACKED IT!",
})
local CRUSHED = Vector2.new(330, 50)
local CRUSHED_SECONDS = 2
-- Near enough to a tall building to be told what it can do with it.
local TIP_REACH, TIP_SECONDS = 70, 0.5

local RampageController = {}

local function numberOn(name: string): number
	local value = player:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function wordOn(name: string): string
	local value = player:GetAttribute(name)
	return if type(value) == "string" then value else ""
end

local function write(
	parent: Instance,
	name: string,
	face: Font,
	size: number,
	color: Color3,
	outline: number
): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.FontFace = face
	label.TextSize = size
	label.TextColor3 = color
	label.Text = ""
	label.ZIndex = 3
	label.Parent = parent
	if outline > 0 then
		Look.Outline(label, outline)
	end
	return label
end

local function isShown(): boolean
	return PlayerRole.IsKaiju(player)
		and player:GetAttribute("RoundActive") == true
		and not PanelState.IsOpen()
		and player:GetAttribute(PanelState.CardsUp) ~= true
		and player:GetAttribute(PanelState.Scene) ~= true
end

-- The chain ------------------------------------------------------------------------

type Drawn = { frame: Frame, Place: () -> (), Draw: (now: number, accent: Color3) -> () }

local function buildChain(gui: ScreenGui): Drawn
	local frame = Instance.new("Frame")
	frame.Name = "Chain"
	frame.AnchorPoint = Vector2.new(1, 0)
	frame.Size = UDim2.fromOffset(BURST.X, BURST.Y)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = gui
	MarkerLayer.KeepClear(frame)
	local scale = Instance.new("UIScale")
	scale.Parent = frame

	-- What jumps at a new step. The frame round it has a scale of its own already.
	local art = Instance.new("Frame")
	art.Name = "Art"
	art.AnchorPoint = Vector2.new(0.5, 0.5)
	art.Position = UDim2.fromScale(0.5, 0.5)
	art.Size = UDim2.fromScale(1, 1)
	art.BackgroundTransparency = 1
	art.Parent = frame
	local burst = Look.Shape(art, "Burst")
	burst.AnchorPoint = Vector2.new(0.5, 0.5)
	burst.Position = UDim2.fromScale(0.5, 0.5)
	burst.ZIndex = 1
	local count = write(art, "Count", Face.Shout, 66, C.Bone, 6)
	count.AnchorPoint = Vector2.new(0.5, 0.5)
	count.Position = UDim2.fromScale(0.5, 0.38)
	count.Size = UDim2.new(1, 0, 0, 66)
	count.Rotation = -5
	local word = write(art, "Word", Face.Shout, 34, C.Yellow, 5)
	word.AnchorPoint = Vector2.new(0.5, 0.5)
	word.Position = UDim2.fromScale(0.5, 0.74)
	word.Size = UDim2.new(1, 0, 0, 36)
	word.Rotation = -5
	local paid = write(art, "Paid", Face.Shout, 28, C.Green, 4)
	paid.AnchorPoint = Vector2.new(0.5, 0.5)
	paid.Position = UDim2.fromScale(0.1, 0.12)
	paid.Size = UDim2.fromOffset(60, 30)
	paid.Rotation = 8
	-- And what it heals, on the other side of the count.
	local healed = write(art, "Healed", Face.Shout, 28, C.Red, 4)
	healed.AnchorPoint = Vector2.new(0.5, 0.5)
	healed.Position = UDim2.fromScale(0.9, 0.12)
	healed.Size = UDim2.fromOffset(60, 30)
	healed.Rotation = 8
	-- How long there is to break something else.
	local time = Bar.New(frame, UDim2.new(0.5, -50, 1, -8), UDim2.fromOffset(100, 6))

	local function place()
		local screen = gui.AbsoluteSize
		-- Below the minimap, which hangs from the same edge.
		local top = math.round(math.max(screen.Y * 0.36, 60 + 148 * HudScale.Get(0.6) + GAP))
		local size = HudScale.Get(0.74)
		local edge = screen.X - 24
		local origin = gui.AbsolutePosition
		local button = ActionPad.LeftEdge(origin.Y + top, origin.Y + top + BURST.Y * size)
		if button then
			edge = math.min(edge, button - origin.X - GAP)
		end
		local room = edge - screen.X / 2 - GAP
		scale.Scale = math.clamp(room / BURST.X, 0.5, size)
		frame.Position = UDim2.fromOffset(edge, top)
	end

	local shown, step = 0, 0
	local paidUntil, healedUntil = 0, 0
	return {
		frame = frame,
		Place = place,
		Draw = function(now, accent)
			local hits, reached = numberOn(CHAIN.Count), numberOn(CHAIN.Step)
			local tuning = if KaijuGrowth.Has(player.Character, KaijuGrowth.Temper)
				then TEMPERED
				else CALM
			local rages = if player.Character
				then player.Character:GetAttribute(RampageRules.RageAttribute)
				else nil
			local ragesUntil = if type(rages) == "number" then rages else 0
			local isRaging = now < ragesUntil
			local left = if isRaging
				then (ragesUntil - now) / tuning.Seconds
				else (numberOn(CHAIN.Until) - now) / tuning.ChainSeconds
			-- A full ring is a rampage without a chain: the word alone, in the middle.
			local isCounting = hits >= SHOWN_FROM
			-- The word that it is over is still on its way.
			local isOn = (isCounting or isRaging) and left > 0
			frame.Visible = isOn
			if not isOn then
				shown, step = 0, 0
				return
			end
			local calm = player:GetAttribute("ReducedEffects") == true
			burst.ImageColor3 = accent
			-- It swells with the count, and throbs on a rampage.
			local swell = if isRaging
				then 1
				else 0.86 + 0.14 * math.min(1, hits / tuning.Steps[#tuning.Steps])
			if isRaging and not calm then
				swell += 0.07 * math.abs(math.sin(now * 9))
			end
			burst.Size = UDim2.fromScale(swell, swell)
			burst.Rotation = if isRaging and not calm then 5 * math.sin(now * 13) else -4
			time.Set(left, if isRaging then C.Red else accent, true)
			count.Visible = isCounting
			word.Position = UDim2.fromScale(0.5, if isCounting then 0.74 else 0.5)
			if hits ~= shown then
				count.Text = `x{hits}`
				if hits > shown then
					Look.Pop(count, if calm then 1.1 else 1.4, 0.2)
				end
				shown = hits
			end
			if reached ~= step then
				word.Text = RampageRules.Words[reached] or ""
				if reached > step then
					Look.Pop(art, if calm then 1.1 else 1.2 + 0.2 * reached, 0.35)
					Look.Pop(word, 1.6, 0.3)
					-- The top one has the roar of the kaiju itself (RageAura).
					if reached < #tuning.Steps then
						Sfx.Play("Upgrade")
					end
					local pay = numberOn(CHAIN.Paid)
					if pay > 0 then
						paid.Text = `+{pay}`
						paidUntil = now + 1.6
						Look.Pop(paid, 2, 0.4)
					end
					local heals = math.round((tuning.StepHeal[reached] or 0) * 100)
					if heals > 0 then
						healed.Text = `+{heals}%`
						healedUntil = now + 1.6
						Look.Pop(healed, 2, 0.4)
					end
				end
				step = reached
			end
			paid.Visible = now < paidUntil
			healed.Visible = now < healedUntil
		end,
	}
end

-- The goal -------------------------------------------------------------------------

local function buildChallenge(gui: ScreenGui): Drawn
	local card = Instance.new("Frame")
	card.Name = "Challenge"
	card.Size = UDim2.fromOffset(CARD.X, CARD.Y)
	card.Visible = false
	card.Parent = gui
	Look.Dress(card, "Ink")
	HudScale.Attach(card, 0.74)
	MarkerLayer.KeepClear(card)
	-- Flies out from behind it when it is done.
	local burst = Look.Shape(card, "Burst")
	burst.AnchorPoint = Vector2.new(0.5, 0.5)
	burst.Position = UDim2.new(0, 38, 0.5, 0)
	burst.ZIndex = -6
	burst.Visible = false
	local icon = Look.Icon(card, "Star", 40)
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.new(0, 38, 0.5, -2)
	local title = write(card, "Title", Face.Shout, 24, C.Yellow, 0)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Position = UDim2.fromOffset(68, 8)
	title.Size = UDim2.new(1, -146, 0, 26)
	-- A long one is written smaller, so that it never runs into the count.
	UiKit.Fit(title, 24, 13)
	local detail = write(card, "Detail", Face.Body, 14, C.Bone, 0)
	detail.TextXAlignment = Enum.TextXAlignment.Left
	detail.TextYAlignment = Enum.TextYAlignment.Top
	detail.TextWrapped = true
	detail.LineHeight = 0.95
	detail.Position = UDim2.fromOffset(68, 33)
	detail.Size = UDim2.new(1, -86, 0, 28)
	local count = write(card, "Count", Face.Shout, 26, C.Bone, 0)
	count.TextXAlignment = Enum.TextXAlignment.Right
	count.Position = UDim2.new(1, -78, 0, 7)
	count.Size = UDim2.fromOffset(60, 28)
	local time = Bar.New(card, UDim2.new(0, 70, 1, -12), UDim2.new(1, -90, 0, 5))

	local function place()
		-- Right under the goal line, wherever that is (GuideController).
		local size = HudScale.Get(0.74)
		card.Position = UDim2.fromOffset(12, HudPlaces.ChallengeTop(size, HudScale.IsCompact()))
	end

	local goal, progress = "", -1
	local readUntil, resultUntil = 0, 0
	-- What has been said already; nil until it has been looked at for the first time.
	local ended: number? = nil

	local function begin(now: number)
		local name = wordOn(CHALLENGE.Goal)
		local words, more = ChallengeRules.Say(
			name,
			numberOn(CHALLENGE.Target),
			wordOn(CHALLENGE.Place),
			MapRoster.InPlay().id,
			KaijuRoster.Of(player.Character).power
		)
		title.Text, detail.Text = words, more
		Look.SetIcon(icon, ChallengeRules.Icon[name] or "Star")
		progress = -1
		readUntil, resultUntil = now + READ_SECONDS, 0
		Look.Pop(icon, 2, 0.4)
		Sfx.Play("Pulse")
	end

	local function finish(now: number, accent: Color3)
		local result = wordOn(CHALLENGE.Result)
		if result == "" then
			resultUntil = 0
			return
		end
		resultUntil = now + RESULT_SECONDS
		count.Text = ""
		time.Set(0, accent, true)
		if result == "Missed" then
			title.Text = "TOO SLOW!"
			detail.Text = "Never mind. Another one is on its way."
			Sfx.Play("Click")
			return
		end
		local kind = KaijuRoster.Of(player.Character)
		local special, power = string.upper(kind.specialLabel), string.upper(kind.powerLabel)
		title.Text = "NICE ONE!"
		detail.Text = if result == "Energy"
			then `+{numberOn(CHALLENGE.Paid)} energy! {special} and {power} are ready!`
			else `That healed you! {special} and {power} are ready!`
		Look.SetIcon(icon, "Trophy")
		Look.Pop(icon, 2.6, 0.5)
		Sfx.Play("Reward")
		Rumble.Play("Good")
		if player:GetAttribute("ReducedEffects") == true then
			return
		end
		burst.Visible = true
		burst.ImageColor3 = accent
		burst.ImageTransparency = 0
		burst.Size = UDim2.fromOffset(60, 48)
		burst.Rotation = -20
		local out = TweenService:Create(
			burst,
			TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Size = UDim2.fromOffset(330, 258), Rotation = 12, ImageTransparency = 1 }
		)
		out.Completed:Once(function()
			burst.Visible = false
		end)
		out:Play()
	end

	return {
		frame = card,
		Place = place,
		Draw = function(now, accent)
			local latest = numberOn(CHALLENGE.Ended)
			if ended ~= latest then
				-- Back to nothing is a new round, and no news.
				if ended and latest > ended then
					finish(now, accent)
				end
				ended = latest
			end
			local wanted = wordOn(CHALLENGE.Goal)
			if wanted ~= goal then
				goal = wanted
				if goal ~= "" then
					begin(now)
				end
			end
			local isResult = now < resultUntil
			card.Visible = goal ~= "" or isResult
			if not card.Visible then
				return
			end
			-- As green as the marker it sends you to.
			icon.ImageColor3 = if goal == "Wild" and not isResult then C.Wild else accent
			-- On a phone the button for roaring begins right below one line.
			local isSlim = not isResult and (now > readUntil or HudScale.IsCompact())
			detail.Visible = not isSlim
			card.Size = UDim2.fromOffset(CARD.X, if isSlim then SLIM else CARD.Y)
			if goal == "" then
				return
			end
			local left = math.max(0, numberOn(CHALLENGE.Until) - now)
			local color = if left < HURRY_SECONDS then C.Red else accent
			time.Set(left / math.max(1, numberOn(CHALLENGE.Seconds)), color, true)
			local done, target = numberOn(CHALLENGE.Count), numberOn(CHALLENGE.Target)
			-- One of one says nothing, so then it is the seconds.
			count.Text = if target > 1 then `{done}/{target}` else `{math.ceil(left)}`
			count.TextColor3 = if left < HURRY_SECONDS then C.Red else C.Bone
			if done ~= progress then
				if progress >= 0 and done > progress then
					Look.Pop(count, 1.8, 0.3)
				end
				progress = done
			end
		end,
	}
end

-- A commander beaten ---------------------------------------------------------------

local function buildTrophy(gui: ScreenGui): Drawn
	local frame = Instance.new("Frame")
	frame.Name = "Trophy"
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Size = UDim2.fromOffset(SHOUT.X, SHOUT.Y)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = gui
	MarkerLayer.KeepClear(frame)
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	local burst = Look.Shape(frame, "Burst")
	burst.AnchorPoint = Vector2.new(0.5, 0.5)
	burst.Position = UDim2.new(0.5, 0, 0, 58)
	burst.ZIndex = 1
	local name = write(frame, "Who", Face.Shout, 26, C.Bone, 4)
	-- It is somebody's own name.
	name.AutoLocalize = false
	name.Position = UDim2.fromOffset(0, 4)
	name.Size = UDim2.new(1, 0, 0, 28)
	local title = write(frame, "Title", Face.Shout, 58, C.Yellow, 7)
	title.AnchorPoint = Vector2.new(0.5, 0.5)
	title.Position = UDim2.new(0.5, 0, 0, 62)
	title.Size = UDim2.new(1, 0, 0, 60)
	title.Rotation = -3
	title.Text = BEATEN

	local row = Instance.new("Frame")
	row.Name = "Spoils"
	row.BackgroundTransparency = 1
	row.Position = UDim2.fromOffset(0, 102)
	row.Size = UDim2.new(1, 0, 0, 40)
	row.ZIndex = 3
	row.Parent = frame
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.VerticalAlignment = Enum.VerticalAlignment.Center
	list.Padding = UDim.new(0, 8)
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = row
	local function spoil(order: number, picture: string): (Frame, ImageLabel, TextLabel)
		local chip = Instance.new("Frame")
		chip.Name = picture
		chip.LayoutOrder = order
		chip.AutomaticSize = Enum.AutomaticSize.X
		chip.Size = UDim2.fromOffset(0, 38)
		chip.Parent = row
		local inside = Instance.new("UIPadding")
		inside.PaddingLeft, inside.PaddingRight = UDim.new(0, 12), UDim.new(0, 16)
		inside.Parent = chip
		Look.Dress(chip, "Info")
		local icon = Look.Icon(chip, picture, 26)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.fromScale(0, 0.5)
		local label = write(chip, "Words", Face.Shout, 20, C.Bone, 0)
		label.AutomaticSize = Enum.AutomaticSize.X
		label.Position = UDim2.fromOffset(32, 0)
		label.Size = UDim2.fromScale(0, 1)
		label.TextXAlignment = Enum.TextXAlignment.Left
		return chip, icon, label
	end
	local health, healthIcon, healthWords = spoil(1, "Feast")
	local ready, readyIcon, readyWords = spoil(2, "Beam")
	local food, foodIcon, foodWords = spoil(3, "Evolve")
	local none, noneIcon, noneWords = spoil(4, "Clock")
	readyWords.Text = "ATTACKS READY"
	noneWords.Text = "THEY ONLY JUST CAME BACK. NOTHING THIS TIME"

	local seen: number? = nil
	local shownUntil = 0
	local function begin(now: number, accent: Color3)
		local paid = numberOn(TROPHY.Paid)
		local isPaid = paid ~= RampageRules.TooSoon
		shownUntil = now + SHOUT_SECONDS
		local feat = wordOn(TROPHY.Feat)
		local worth = FEATS[feat]
		local heals = if worth then worth.HealShare else Config.Rampage.Trophy.HealShare
		title.Text = SHOUTS[feat] or BEATEN
		name.Text = string.upper(wordOn(TROPHY.Name))
		healthWords.Text = `+{math.round(heals * 100)}% HEALTH`
		food.Visible = paid > 0
		health.Visible = isPaid and heals > 0
		ready.Visible = isPaid and (worth == nil or worth.Readies)
		none.Visible = not isPaid
		foodWords.Text = `+{paid} ENERGY`
		local special = ActionLook.Get("special", KaijuRoster.Of(player.Character))
		if special then
			Look.SetIcon(readyIcon, special.icon)
		end
		for _, icon in { healthIcon, readyIcon, foodIcon, noneIcon } do
			icon.ImageColor3 = accent
		end
		burst.ImageColor3 = accent
		burst.Visible = isPaid
		local calm = player:GetAttribute("ReducedEffects") == true
		Look.Pop(title, if calm then 1.1 else 2.2, 0.35)
		if not isPaid then
			Sfx.Play("Click")
			return
		end
		Sfx.Play("Reward")
		Rumble.Play("Good")
		local root = player.Character and player.Character.PrimaryPart
		if root then
			Sfx.Roar(KaijuRoster.Of(player.Character).id, root.Position)
		end
		for index, chip in { health, ready, food } do
			Look.Pop(chip, if calm then 1.05 else 1.3 + 0.25 * index, 0.3 + 0.1 * index)
		end
		burst.Rotation = -10
		burst.Size = if calm then UDim2.fromOffset(430, 150) else UDim2.fromOffset(120, 50)
		if not calm then
			TweenService:Create(
				burst,
				TweenInfo.new(0.45, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Size = UDim2.fromOffset(480, 190), Rotation = -4 }
			):Play()
		end
	end

	return {
		frame = frame,
		Place = function()
			-- Clear of the clock and of the line under it, above the sights, and between the
			-- goals and the map.
			local screen = gui.AbsoluteSize
			local left, right = HudScale.KaijuGap(screen.X)
			local size = math.clamp((right - left) / TROPHY_WIDTH, 0.55, HudScale.Get(0.7))
			local half = TROPHY_WIDTH * size / 2
			local middle = math.min(math.max(screen.X / 2, left + half), right - half)
			scale.Scale = size
			frame.Position = UDim2.fromOffset(
				math.round(middle),
				math.round(math.max(screen.Y * 0.17, 100 * size))
			)
		end,
		Draw = function(now, accent)
			local latest = numberOn(TROPHY.Count)
			if seen ~= latest then
				-- Back to nothing is a new round, and no news.
				if seen and latest > seen then
					begin(now, accent)
				end
				seen = latest
			end
			local isUp = now < shownUntil
			if isUp then
				player:SetAttribute(PanelState.Shout, "Trophy")
			elseif player:GetAttribute(PanelState.Shout) == "Trophy" then
				player:SetAttribute(PanelState.Shout, nil)
			end
			-- The news that is still up cannot wait, so this does.
			local waits = isUp and player:GetAttribute(PanelState.Notice) == true
			if waits then
				shownUntil += DRAW_SECONDS
			end
			frame.Visible = isUp and not waits
		end,
	}
end

-- What lay under the building that has just come down (TimberService) -----------------

local function buildCrushed(gui: ScreenGui, trophy: Drawn): Drawn
	local card = Instance.new("Frame")
	card.Name = "Crushed"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Size = UDim2.fromOffset(CRUSHED.X, CRUSHED.Y)
	card.Rotation = -2
	card.Visible = false
	card.Parent = gui
	Look.Dress(card, "Ink")
	local scale = Instance.new("UIScale")
	scale.Parent = card
	MarkerLayer.KeepClear(card)
	local words = write(card, "Words", Face.Shout, 28, C.Bone, 0)
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Position = UDim2.fromScale(0.5, 0.5)
	words.Size = UDim2.new(1, -36, 0, 30)
	-- Some languages need more letters.
	UiKit.Fit(words, 28, 12)

	local seen: number? = nil
	local shownUntil = 0
	return {
		frame = card,
		Place = function()
			local size = HudScale.Get(0.7)
			scale.Scale = size
			card.Position = trophy.frame.Position
		end,
		Draw = function(now, accent)
			local latest = numberOn(TIMBER.Count)
			if seen ~= latest then
				if seen and latest > seen then
					shownUntil = now + CRUSHED_SECONDS
					words.Text = TimberRules.Say(wordOn(TIMBER.What), numberOn(TIMBER.Number))
					words.TextColor3 = accent:Lerp(C.Bone, 0.35)
					local calm = player:GetAttribute("ReducedEffects") == true
					Look.Pop(words, if calm then 1.1 else 1.7, 0.3)
					Sfx.Play("Upgrade")
				end
				seen = latest
			end
			-- A commander beaten is the bigger news, and says it in the same place.
			local isTrophyUp = player:GetAttribute(PanelState.Shout) == "Trophy"
			card.Visible = now < shownUntil and not isTrophyUp
			if not isTrophyUp then
				player:SetAttribute(PanelState.Shout, if card.Visible then "Crushed" else nil)
			end
		end,
	}
end

-- One that it could bring down now, and close by.
local function isBesideTall(tall: { WorldPlan.BuildingPlan }, character: Model): boolean
	local at = character:GetPivot().Position
	local isYoung = KaijuForm.Level(character) < 1
	local ruins = CityState.GetFolder()
	for _, plan in tall do
		local away = (plan.cframe.Position - at) * Vector3.new(1, 0, 1)
		if
			away.Magnitude < TIP_REACH + math.max(plan.size.X, plan.size.Z) / 2
			and not ruins:GetAttribute(plan.id)
			-- The cities are too strong for a young one.
			and not (isYoung and CityCoreContract.GetDefinition(plan.cityId))
		then
			return true
		end
	end
	return false
end

-- Nobody would think of it by themselves, so they are told the first time that they could.
local function watchForTall(intel: any)
	local tall = {} :: { WorldPlan.BuildingPlan }
	for _, plan in WorldPlan.Get().buildings do
		if TimberRules.IsTall(plan.size) and RampageRules.GivesWay(plan.id) then
			table.insert(tall, plan)
		end
	end
	local hasTold = false
	while not hasTold do
		task.wait(TIP_SECONDS)
		local character = player.Character
		hasTold = character ~= nil
			and isShown()
			and isBesideTall(tall, character)
			and intel:TimberTip()
	end
end

-- A commander near a kaiju that has just lost its temper hears of it, once each time.
local function watchForRampage(intel: any)
	local warned = 0
	while true do
		task.wait(0.3)
		local kaiju = KaijuLocator.Character()
		local ends = kaiju and kaiju:GetAttribute(RampageRules.RageAttribute)
		local character = player.Character
		if
			not kaiju
			or not character
			or type(ends) ~= "number"
			or ends <= warned
			or ends <= workspace:GetServerTimeNow()
		then
			continue
		end
		warned = ends
		if
			PlayerRole.IsHuman(player)
			and (kaiju:GetPivot().Position - character:GetPivot().Position).Magnitude
				< Config.Rampage.WarnRange
		then
			intel:Rampage()
		end
	end
end

function RampageController.Start(intel: any)
	task.spawn(watchForRampage, intel)
	task.spawn(watchForTall, intel)
	local gui = Instance.new("ScreenGui")
	gui.Name = "RampageHud"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 7
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	local trophy = buildTrophy(gui)
	local parts = { buildChain(gui), buildChallenge(gui), trophy, buildCrushed(gui, trophy) }

	local clock, drawClock = LAYOUT_SECONDS, DRAW_SECONDS
	RunService.RenderStepped:Connect(function(dt)
		local shown = isShown()
		gui.Enabled = shown
		if not shown then
			if player:GetAttribute(PanelState.Shout) ~= nil then
				player:SetAttribute(PanelState.Shout, nil)
			end
			return
		end
		clock += dt
		drawClock += dt
		if drawClock < DRAW_SECONDS then
			return
		end
		drawClock = 0
		local isPlacing = clock >= LAYOUT_SECONDS
		if isPlacing then
			clock = 0
		end
		local now = workspace:GetServerTimeNow()
		local accent = KaijuForm.Of(player.Character).accent
		for _, part in parts do
			if isPlacing then
				part.Place()
			end
			part.Draw(now, accent)
		end
	end)
end

return table.freeze(RampageController)
