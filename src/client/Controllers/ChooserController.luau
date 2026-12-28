--!strict

-- What comes up on the pad that starts a game: vote for a map and a mode, pick a side, and then
-- which kaiju to be or which city to command. One question at a time, one press each. A vote counts
-- from the moment it is pressed. When the round is about to start without them, whoever has answered
-- something goes in with what is marked (ChooserRules).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local ChooserRules = require(ReplicatedStorage.Shared.ChooserRules)
local CityCards = require(script.Parent.Parent.CityCards)
local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local FillRules = require(ReplicatedStorage.Shared.FillRules)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local HudScale = require(script.Parent.Parent.HudScale)
local InputKind = require(script.Parent.Parent.InputKind)
local LocaleFit = require(script.Parent.Parent.LocaleFit)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local Look = require(script.Parent.Parent.Look)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local UiKit = require(script.Parent.Parent.UiKit)

local player = Players.LocalPlayer
local C, Face = Look.Color, Look.Face

type Step = ChooserRules.Step
type Option = {
	id: string,
	name: string,
	detail: string,
	image: string,
	accent: Color3,
	-- Said in the corner of the picture: who else picked it, or why nobody can.
	badge: string?,
	open: boolean,
}
type Card = {
	frame: TextButton,
	skin: Look.Skin,
	picture: ImageLabel,
	name: TextLabel,
	detail: TextLabel,
	badge: TextLabel,
}

-- There are never more questions than this.
local MOST_STEPS = 4
local TITLE = table.freeze({
	Map = "WHERE SHALL WE PLAY?",
	Mode = "HOW SHALL WE PLAY?",
	Side = "WHICH SIDE ARE YOU ON?",
	Kaiju = "PICK YOUR KAIJU",
	City = "WHICH CITY WILL YOU DEFEND?",
}) :: { [Step]: string }
local HINT = table.freeze({
	Map = "The most votes win. A draw goes to whoever missed out last time.",
	Mode = "The most votes win. A draw goes to whoever missed out last time.",
	Side = "One kaiju against all the commanders.",
	Kaiju = "If more than one player wants to be the kaiju, one of them is picked at random.",
	City = "While a city stands, it helps the whole team.",
}) :: { [Step]: string }

local WIDTH, HEIGHT = 960, 540
local MOST_CARDS = 4
-- A press that was meant for something else, like the jump onto the pad, answers nothing, and
-- neither does the second tap of a double one.
local OPEN_GUARD_SECONDS, STEP_GUARD_SECONDS = 0.6, 0.3
-- When to start counting down, and when to go in with whatever is marked. In seconds.
local HURRY_SECONDS, LAST_SECONDS = 7, 1.2

local ChooserController = {}

local remote: RemoteEvent? = nil
local gui: ScreenGui? = nil
local pad: any = nil
local step: Step = "Map"
local marked = 1
local listensAt = 0
-- Whether they have answered anything since it came up.
local hasAnswered = false
-- Whether this player has been in a round on this visit. Until then nobody asks how to play,
-- which says nothing to somebody new.
local hasPlayed = false
-- What they have pressed themselves for the coming round. The rest is only a suggestion, and
-- is not sent as a vote.
local voted = { map = false, mode = false, fill = false }
local choice = {
	map = MapRoster.Default.id,
	mode = GameMode.Default.id,
	fill = FillRules.Default.id,
	side = "Kaiju",
	kaiju = "",
	city = "",
}
-- What each mode looks like on its card.
local MODE_IMAGE = table.freeze({
	cores = TutorialRules.Images.core,
	ruin = TutorialRules.Images.smash,
}) :: { [string]: string }
local rounds: any = nil
local render: () -> () = function() end

local function votesFor(attribute: string, id: string): number
	local votes = 0
	for _, other in Players:GetPlayers() do
		if other ~= player and other:GetAttribute(attribute) == id then
			votes += 1
		end
	end
	return votes
end

local function voteWords(votes: number): string?
	return if votes > 0 then `{votes} {if votes == 1 then "VOTE" else "VOTES"}` else nil
end

-- Who else has asked for this, as it reads on the card.
local function askedFor(matches: (Player) -> boolean): string?
	local names = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and LobbyContract.IsQueued(other) and matches(other) then
			table.insert(names, other.DisplayName)
		end
	end
	if #names == 0 then
		return nil
	end
	return if #names > 2 then `{#names} PLAYERS` else string.upper(table.concat(names, " + "))
end

-- The battle this player could drop into right now, if there is one.
local function joinable(): any
	local snapshot = if rounds then rounds:GetSnapshot() else nil
	return if snapshot
			and snapshot.phase == "Active"
			and LobbyContract.CanJoinNow(player, rounds:GetRemainingSeconds())
		then snapshot
		else nil
end

local function cityOptions(): { Option }
	local list = {} :: { Option }
	local battle = joinable()
	local map = if battle then MapRoster.InPlay() else MapRoster.Get(choice.map)
	for _, city in CityCoreContract.CitiesOf(map.id) do
		local badge = askedFor(function(other)
			return LobbyContract.SideOf(other) == "Commander"
				and other:GetAttribute(LobbyContract.Attribute.City) == city.cityId
		end)
		local open = true
		if battle then
			local core: any = nil
			for _, candidate in battle.coreSnapshots or {} do
				if candidate.cityId == city.cityId then
					core = candidate
				end
			end
			open = core ~= nil and core.state ~= "Destroyed"
			local commander: string? = nil
			for _, other in Players:GetPlayers() do
				if
					PlayerRole.IsHuman(other)
					and other:GetAttribute("AssignedCityId") == city.cityId
				then
					commander = string.upper(other.DisplayName)
				end
			end
			badge = if not core
				then "NOT IN THIS BATTLE"
				elseif not open then "FALLEN"
				else commander or "NEEDS A COMMANDER"
		end
		local card = CityCards.Get(city.cityId)
		table.insert(list, {
			id = city.cityId,
			name = string.upper(city.displayName),
			detail = CityCoreContract.PerkShort[city.perk] or "",
			image = card.image,
			accent = card.accent,
			badge = badge,
			open = open,
		})
	end
	return list
end

local function options(): { Option }
	local list = {} :: { Option }
	if step == "Map" then
		for _, map in MapRoster.Order do
			local votes = votesFor(MapRoster.VoteAttribute, map.id)
			table.insert(list, {
				id = map.id,
				name = string.upper(map.name),
				detail = map.detail,
				image = map.image,
				accent = map.accent,
				badge = if map.open then voteWords(votes) else "COMING SOON",
				open = map.open,
			})
		end
	elseif step == "Mode" then
		for _, mode in GameMode.Order do
			table.insert(list, {
				id = mode.id,
				name = string.upper(mode.name),
				detail = mode.detail,
				image = MODE_IMAGE[mode.id],
				accent = mode.accent,
				badge = voteWords(votesFor(GameMode.VoteAttribute, mode.id)),
				open = true,
			})
		end
	elseif step == "Side" then
		table.insert(list, {
			id = "Kaiju",
			name = "BE THE KAIJU",
			detail = "You are huge. Grow in the towns, then smash the cities.",
			image = TutorialRules.Images.smash,
			accent = TutorialRules.Accent.Kaiju,
			badge = askedFor(function(other)
				return LobbyContract.SideOf(other) == "Kaiju"
			end),
			open = true,
		})
		table.insert(list, {
			id = "Commander",
			name = "BE A COMMANDER",
			detail = if joinable()
				then `Jump into the battle on {MapRoster.InPlay().name} right now!`
				else "Hold a city with guns, tanks and a jetpack.",
			image = TutorialRules.Images.jet,
			accent = TutorialRules.Accent.Commander,
			badge = askedFor(function(other)
				return LobbyContract.SideOf(other) == "Commander"
			end),
			open = true,
		})
	elseif step == "City" then
		return cityOptions()
	else
		for _, kind in MapRoster.KaijuOf(MapRoster.Get(choice.map)) do
			table.insert(list, {
				id = kind.id,
				name = string.upper(kind.name),
				detail = kind.summary,
				image = kind.portrait,
				accent = kind.accent,
				open = true,
			})
		end
	end
	return list
end

-- Every question for the side and the map picked so far.
local function questions(): { Step }
	local map = MapRoster.Get(choice.map)
	return ChooserRules.Steps(
		choice.side,
		#map.kaiju,
		#CityCoreContract.CitiesOf(map.id),
		not hasPlayed
	)
end

-- What is marked for somebody who has not picked anything on this visit: where it looks as if
-- the round will be.
local function suggest()
	if joinable() then
		choice.map, choice.mode = MapRoster.InPlay().id, GameMode.InPlay().id
		return
	end
	local mapVotes, modeVotes = {}, {}
	for _, other in Players:GetPlayers() do
		if other ~= player then
			table.insert(mapVotes, other:GetAttribute(MapRoster.VoteAttribute))
			table.insert(modeVotes, other:GetAttribute(GameMode.VoteAttribute))
		end
	end
	local maps, modes = {}, {}
	for _, map in MapRoster.Order do
		if map.open then
			table.insert(maps, map.id)
		end
	end
	for _, mode in GameMode.Order do
		table.insert(modes, mode.id)
	end
	if not voted.map then
		local usual = MapRoster.Usual().id
		choice.map = ChooserRules.Suggest(maps, mapVotes, function(id)
			return id == usual
		end, usual)
	end
	if not voted.mode then
		local usual = GameMode.InPlay().id
		choice.mode = ChooserRules.Suggest(modes, modeVotes, function(id)
			return id == usual
		end, usual)
	end
end

-- Starts on what this player picked last time.
local function markRemembered()
	local wanted = if step == "Map"
		then choice.map
		elseif step == "Mode" then choice.mode
		elseif step == "Side" then choice.side
		elseif step == "City" then choice.city
		else choice.kaiju
	local list = options()
	local open = {} :: { number }
	for index, option in list do
		if option.open then
			table.insert(open, index)
		end
	end
	-- Somebody who has never picked a city starts on any of them, so that pressing
	-- straight through does not always give the same one.
	marked = if step == "City" and #open > 0 then open[math.random(#open)] else open[1] or 1
	for index, option in list do
		if option.id == wanted and option.open then
			marked = index
		end
	end
end

local function go(to: Step)
	step = to
	listensAt = math.max(listensAt, os.clock() + STEP_GUARD_SECONDS)
	markRemembered()
	render()
end

local function vote(on: { map: string?, mode: string?, fill: string? })
	if remote then
		remote:FireServer({ vote = on })
	end
end

local function finish()
	Sfx.Play("Click")
	if remote then
		local isKaiju = choice.side == "Kaiju"
		-- Whoever was not asked gets the map's own kaiju, or a city that nobody has.
		local kaiju = MapRoster.KaijuOn(MapRoster.Get(choice.map), choice.kaiju)
		remote:FireServer({
			play = {
				map = if voted.map then choice.map else nil,
				mode = if voted.mode then choice.mode else nil,
				fill = if voted.fill then choice.fill else nil,
				side = choice.side,
				kaiju = if isKaiju then kaiju.id else nil,
				city = if not isKaiju and choice.city ~= "" then choice.city else nil,
			},
		})
	end
	ChooserController.Close()
end

local function pick(index: number)
	local option = options()[index]
	if not option then
		return
	end
	if os.clock() < listensAt then
		return
	end
	marked = index
	if not option.open then
		render()
		return
	end
	hasAnswered = true
	if step == "Map" then
		choice.map, voted.map = option.id, true
		vote({ map = option.id })
	elseif step == "Mode" then
		choice.mode, voted.mode = option.id, true
		vote({ mode = option.id })
	elseif step == "Side" then
		choice.side = option.id
	elseif step == "City" then
		choice.city = option.id
	else
		choice.kaiju = option.id
	end
	local after = ChooserRules.After(questions(), step)
	if after then
		Sfx.Play("Click")
		go(after)
	else
		finish()
	end
end

-- Whether to ask about the computer's city here: with the last question, and only where there
-- can be a commander whose city it would stand beside.
local function asksToFill(): boolean
	return not joinable() and (step == "City" or (step == "Kaiju" and #Players:GetPlayers() > 1))
end

local function switchFill()
	if not asksToFill() or os.clock() < listensAt then
		return
	end
	choice.fill, voted.fill = FillRules.Other(choice.fill).id, true
	Sfx.Play("Click")
	vote({ fill = choice.fill })
	render()
end

local function move(by: number)
	local count = #options()
	marked = (marked - 1 + by) % count + 1
	render()
end

local function before(): Step?
	return ChooserRules.Before(questions(), step)
end

local function back()
	local previous = before()
	if previous then
		Sfx.Play("Click")
		go(previous)
	else
		ChooserController.Close()
	end
end

-- How long there is left to choose, once that is nearly over. Up to then the server adds to it
-- for whoever is still at it (RoundService).
local function hurrySeconds(): number?
	local snapshot = if rounds then rounds:GetSnapshot() else nil
	if not snapshot or snapshot.phase ~= "Countdown" or snapshot.drawn then
		return nil
	end
	local left = rounds:GetRemainingSeconds()
	return if left <= HURRY_SECONDS then left else nil
end

local function makeCard(parent: Instance, index: number): Card
	local frame = Instance.new("TextButton")
	frame.Name = `Card{index}`
	frame.Text = ""
	frame.LayoutOrder = index
	frame.Rotation = if index % 2 == 0 then 0.8 else -0.8
	-- The pad moves the mark itself, so Roblox's own selection stays out of it.
	frame.Selectable = false
	local skin = Look.Dress(frame, "Ink")
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.Position = UDim2.fromOffset(18, 18)
	picture.Size = UDim2.new(1, -36, 1, -148)
	picture.BorderSizePixel = 0
	picture.ScaleType = Enum.ScaleType.Crop
	picture.Parent = frame
	-- Stuck on across the corner.
	local badge =
		UiKit.Label(picture, UDim2.new(1, 8, 0, -6), UDim2.fromOffset(0, 28), 17, C.Ink, Face.Plate)
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.Rotation = 3
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.TextWrapped = false
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = C.Yellow
	badge.BorderSizePixel = 0
	local edge = Instance.new("UIStroke")
	edge.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	edge.LineJoinMode = Enum.LineJoinMode.Miter
	edge.Color = C.Ink
	edge.Thickness = 3
	edge.Parent = badge
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = badge
	local name = UiKit.Label(
		frame,
		UDim2.new(0, 18, 1, -126),
		UDim2.new(1, -36, 0, 40),
		36,
		C.Bone,
		Face.Shout
	)
	name.TextWrapped = false
	local detail =
		UiKit.Label(frame, UDim2.new(0, 24, 1, -84), UDim2.new(1, -48, 0, 66), 19, C.Bone)
	detail.TextYAlignment = Enum.TextYAlignment.Top
	frame.Activated:Connect(function()
		pick(index)
	end)
	frame.MouseEnter:Connect(function()
		if Buttons.Device() == "Keyboard" then
			marked = index
			render()
		end
	end)
	frame.Parent = parent
	return {
		frame = frame,
		skin = skin,
		picture = picture,
		name = name,
		detail = detail,
		badge = badge,
	}
end

local function build(): ScreenGui
	local made = Instance.new("ScreenGui")
	made.Name = "ChooserHud"
	made.ResetOnSpawn = false
	made.DisplayOrder = 38
	made.IgnoreGuiInset = true
	made.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	made.Enabled = false
	-- Keeps a stray tap from reaching the game behind.
	local shade = Instance.new("TextButton")
	shade.Name = "Shade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.Selectable = false
	shade.Size = UDim2.fromScale(1, 1)
	shade.BackgroundColor3 = C.Ink
	shade.BackgroundTransparency = 0.16
	shade.Parent = made

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	panel.BackgroundTransparency = 1
	panel.Parent = made
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	HudScale.Bind(panel, function()
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		scale.Scale = math.min(1.3, view.X * 0.94 / WIDTH, view.Y * 0.92 / HEIGHT)
	end)

	local scratches = Look.Shape(panel, "Scratches", C.Red)
	scratches.Position = UDim2.fromOffset(-30, -14)
	scratches.Size = UDim2.fromOffset(620, 116)
	local title = UiKit.Label(
		panel,
		UDim2.fromOffset(20, 4),
		UDim2.new(1, -110, 0, 74),
		60,
		C.Bone,
		Face.Shout
	)
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.TextWrapped = false
	title.Rotation = -1
	title.ZIndex = 2
	Look.Outline(title, 6)

	-- Where you are: a claw mark for each question.
	local marks = {} :: { ImageLabel }
	for index = 1, MOST_STEPS do
		local mark = Look.Icon(panel, "Claw", 30, C.Bone)
		mark.Position = UDim2.fromOffset(24 + (index - 1) * 36, 80)
		marks[index] = mark
	end
	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.Position = UDim2.new(1, -76, 0, 8)
	close.Size = UDim2.fromOffset(56, 56)
	close.FontFace = Face.Shout
	close.TextSize = 34
	close.TextColor3 = C.Bone
	close.Text = "X"
	close.Selectable = false
	close.Parent = panel
	Look.Dress(close, "Paint", C.Red)
	close.Activated:Connect(function()
		ChooserController.Close()
	end)

	local row = Instance.new("Frame")
	row.Name = "Cards"
	row.Position = UDim2.fromOffset(24, 114)
	row.Size = UDim2.new(1, -48, 0, 348)
	row.BackgroundTransparency = 1
	row.Parent = panel
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 20)
	list.Parent = row
	local cards = {} :: { Card }
	for index = 1, MOST_CARDS do
		cards[index] = makeCard(row, index)
	end

	local previous = Instance.new("TextButton")
	previous.Name = "Back"
	previous.Position = UDim2.new(0, 20, 1, -58)
	previous.Size = UDim2.fromOffset(170, 54)
	previous.FontFace = Face.Shout
	previous.TextSize = 27
	previous.TextColor3 = C.Ink
	previous.Selectable = false
	previous.Parent = panel
	Look.Dress(previous, "Paint", C.Bone)
	previous.Activated:Connect(back)
	-- A switch and not another question: most will leave it as it is.
	local switch = Instance.new("TextButton")
	switch.Name = "ComputerCity"
	switch.Position = UDim2.new(0, 210, 1, -58)
	switch.Size = UDim2.fromOffset(340, 54)
	switch.Text = ""
	switch.Selectable = false
	switch.Parent = panel
	Look.Dress(switch, "Ink")
	local asks = UiKit.Label(
		switch,
		UDim2.fromOffset(18, 0),
		UDim2.new(1, -96, 1, 0),
		24,
		C.Bone,
		Face.Shout
	)
	asks.TextXAlignment = Enum.TextXAlignment.Left
	asks.TextWrapped = false
	local says = UiKit.Label(
		switch,
		UDim2.new(1, -78, 0, 0),
		UDim2.new(0, 60, 1, 0),
		28,
		C.Yellow,
		Face.Shout
	)
	says.TextWrapped = false
	switch.Activated:Connect(switchFill)
	local hint =
		UiKit.Label(panel, UDim2.new(0, 210, 1, -58), UDim2.new(1, -234, 0, 54), 20, C.Bone)
	hint.TextXAlignment = Enum.TextXAlignment.Right
	render = function()
		local shown = options()
		title.Text = TITLE[step]
		local steps = questions()
		local reached = table.find(steps, step) or #steps
		for index, mark in marks do
			mark.Visible = index <= #steps
			mark.ImageColor3 = if index <= reached then C.Yellow else C.Slate
		end
		local touch = Buttons.Device() == "Touch"
		for index, card in cards do
			local option = shown[index]
			card.frame.Visible = option ~= nil
			if not option then
				continue
			end
			card.frame.Size =
				UDim2.new(0, if #shown > 3 then 210 elseif #shown > 2 then 288 else 420, 1, 0)
			card.picture.Image = option.image
			card.picture.BackgroundColor3 = option.accent:Lerp(C.Ink, 0.45)
			card.picture.ImageTransparency = if option.open then 0 else 0.5
			card.name.Text = option.name
			-- One size across the row, small enough for the longest city.
			LocaleFit.SetTextSize(card.name, if #shown > 3 then 26 else 36)
			card.detail.Text = option.detail
			card.badge.Visible = option.badge ~= nil
			card.badge.Text = option.badge or ""
			local on = index == marked and not touch
			-- The one you are on is painted in its own colour.
			card.skin.Set(if on then "Paint" else "Ink", if on then option.accent else nil)
			card.name.TextColor3 = if on then C.Ink elseif option.open then option.accent else C.Ash
			card.detail.TextColor3 = if on then C.Ink elseif option.open then C.Bone else C.Ash
		end
		previous.Text = if before() then "BACK" else "NOT NOW"
		-- A controller has a button for that.
		close.Visible = Buttons.Device() ~= "Gamepad"
		local fills = asksToFill()
		switch.Visible = fills
		local onGamepad = Buttons.Device() == "Gamepad"
		asks.Text = if onGamepad
			then `{Buttons.Name(Enum.KeyCode.ButtonY)}: COMPUTER CITY`
			else "COMPUTER CITY"
		local fill = FillRules.Find(choice.fill) or FillRules.Default
		says.Text = fill.name
		says.TextColor3 = if fill == FillRules.Default then C.Yellow else C.Ash
		hint.Position = UDim2.new(0, if fills then 562 else 210, 1, -58)
		hint.Size = UDim2.new(1, if fills then -586 else -234, 0, 54)
		LocaleFit.SetTextSize(hint, if fills then 17 else 20)
		local words = if fills and voted.fill then fill.detail else HINT[step]
		if onGamepad then
			local name = Buttons.Name
			local how = `LEFT STICK: move   {name(Enum.KeyCode.ButtonA)}: choose   {name(
				Enum.KeyCode.ButtonB
			)}: back`
			-- Two sentences in one label, so each has to be translated on its own.
			words = `{LocaleFit.Say(words)}\n{LocaleFit.Say(how)}`
		end
		local hurry = hurrySeconds()
		if hurry then
			local left = `Starts in {math.ceil(hurry)}s`
			words = if Buttons.Device() == "Gamepad"
				then `{LocaleFit.Say(left)}\n{words}`
				else `{LocaleFit.Say(left)} {LocaleFit.Say(words)}`
		end
		hint.TextColor3 = if hurry then C.Yellow else C.Bone
		hint.Text = words
	end
	made.Parent = player:WaitForChild("PlayerGui")
	return made
end

function ChooserController.IsOpen(): boolean
	return player:GetAttribute(PanelState.Attribute.Play) == true
end

function ChooserController.CanOpen(): boolean
	return PlayerRole.IsSpectator(player)
		and player:GetAttribute(LobbyContract.Attribute.Watching) == nil
		and not PanelState.IsOpen()
end

function ChooserController.Open()
	if not ChooserController.CanOpen() then
		return
	end
	local made = gui or build()
	gui = made
	local kind = KaijuRoster.Get(player:GetAttribute(KaijuRoster.ChoiceAttribute))
	-- What they voted for already, or picked last time.
	local mapVote = player:GetAttribute(MapRoster.VoteAttribute)
	local modeVote = player:GetAttribute(GameMode.VoteAttribute)
	local fillVote = player:GetAttribute(FillRules.VoteAttribute)
	voted.map, voted.mode, voted.fill = mapVote ~= nil, modeVote ~= nil, fillVote ~= nil
	choice.fill = (FillRules.Find(fillVote) or FillRules.Find(
		ReplicatedStorage:GetAttribute(FillRules.UsualAttribute)
	) or FillRules.Default).id
	choice.map = MapRoster.Get(mapVote or choice.map).id
	choice.mode = GameMode.Get(modeVote or choice.mode).id
	hasAnswered = false
	listensAt = os.clock() + OPEN_GUARD_SECONDS
	choice.side = LobbyContract.SideOf(player)
	choice.kaiju = kind.id
	choice.city = tostring(player:GetAttribute(LobbyContract.Attribute.City) or "")
	if not hasPlayed then
		suggest()
	end
	go("Map")
	made.Enabled = true
	PanelState.Set(PanelState.Attribute.Play, true)
	if remote then
		remote:FireServer({ choosing = true })
	end
	local function press(
		id: string,
		keys: { Enum.KeyCode },
		buttons: { Enum.KeyCode },
		run: () -> ()
	): any
		return {
			id = id,
			label = id,
			keys = keys,
			pad = buttons,
			quiet = true,
			always = true,
			pressed = run,
		}
	end
	pad = ActionPad.Open("Chooser", ActionPad.Priority.Placing, {
		press(
			"left",
			{ Enum.KeyCode.Left, Enum.KeyCode.A },
			{ Enum.KeyCode.DPadLeft, Enum.KeyCode.ButtonL1, Enum.KeyCode.Thumbstick1Left },
			function()
				move(-1)
			end
		),
		press(
			"right",
			{ Enum.KeyCode.Right, Enum.KeyCode.D },
			{ Enum.KeyCode.DPadRight, Enum.KeyCode.ButtonR1, Enum.KeyCode.Thumbstick1Right },
			function()
				move(1)
			end
		),
		press(
			"choose",
			{ Enum.KeyCode.Return, Enum.KeyCode.Space, Enum.KeyCode.E },
			{ Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonX },
			function()
				pick(marked)
			end
		),
		press("back", { Enum.KeyCode.Backspace, Enum.KeyCode.Q }, { Enum.KeyCode.ButtonB }, back),
		press("fill", { Enum.KeyCode.F }, { Enum.KeyCode.ButtonY }, switchFill),
	})
end

function ChooserController.Close()
	local made = gui
	if not made or not made.Enabled then
		return
	end
	made.Enabled = false
	PanelState.Set(PanelState.Attribute.Play, false)
	if remote then
		remote:FireServer({ choosing = false })
	end
	if pad then
		pad:Close()
		pad = nil
	end
end

function ChooserController.Start(settingsRemote: RemoteEvent, roundController: any)
	remote = settingsRemote
	rounds = roundController
	player:SetAttribute(PanelState.Attribute.Play, false)
	local function notePlaying()
		if player:GetAttribute("RoundActive") == true and not PlayerRole.IsSpectator(player) then
			hasPlayed = hasPlayed or PlayerRole.Get(player) ~= nil
		end
	end
	player:GetAttributeChangedSignal("RoundActive"):Connect(notePlaying)
	player:GetAttributeChangedSignal(PlayerRole.Attribute):Connect(notePlaying)
	notePlaying()
	InputKind.Changed:Connect(function()
		if ChooserController.IsOpen() then
			render()
		end
	end)
	-- The numbers on the cards follow what the others are choosing.
	task.spawn(function()
		while true do
			task.wait(0.5)
			if ChooserController.IsOpen() then
				local hurry = hurrySeconds()
				if not PlayerRole.IsSpectator(player) then
					ChooserController.Close()
				elseif hurry and hurry <= LAST_SECONDS and hasAnswered then
					finish()
				else
					render()
				end
			end
		end
	end)
end

return ChooserController
