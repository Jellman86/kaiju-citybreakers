--!strict

-- What comes up on the pad that starts a game: vote for a map and a mode, pick a side, and then
-- which kaiju to be or which city to command. One question at a time, one press each, and nothing is
-- sent until the last of them is answered.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local CityCards = require(script.Parent.Parent.CityCards)
local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local HudScale = require(script.Parent.Parent.HudScale)
local InputKind = require(script.Parent.Parent.InputKind)
local LocaleFit = require(script.Parent.Parent.LocaleFit)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local TutorialRules = require(ReplicatedStorage.Shared.TutorialRules)
local UiKit = require(script.Parent.Parent.UiKit)

local player = Players.LocalPlayer
local COLOR = UiKit.Color

type Step = "Map" | "Mode" | "Side" | "Kaiju" | "City"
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
	picture: ImageLabel,
	name: TextLabel,
	detail: TextLabel,
	badge: TextLabel,
	stroke: UIStroke,
}

-- The last question depends on the side.
local STEPS = table.freeze({ "Map", "Mode", "Side", "Kaiju" }) :: { Step }
local COMMANDER_STEPS = table.freeze({ "Map", "Mode", "Side", "City" }) :: { Step }
local TITLE = table.freeze({
	Map = "WHERE SHALL WE PLAY?",
	Mode = "HOW SHALL WE PLAY?",
	Side = "WHICH SIDE ARE YOU ON?",
	Kaiju = "PICK YOUR KAIJU",
	City = "WHICH CITY WILL YOU DEFEND?",
}) :: { [Step]: string }
local HINT = table.freeze({
	Map = "The map with the most votes wins.",
	Mode = "The mode with the most votes wins.",
	Side = "One kaiju against all the commanders.",
	Kaiju = "If more than one player wants to be the kaiju, one of them is picked at random.",
	City = "While a city stands, it helps the whole team.",
}) :: { [Step]: string }

local WIDTH, HEIGHT = 960, 540
local MOST_CARDS = 4

local ChooserController = {}

local remote: RemoteEvent? = nil
local gui: ScreenGui? = nil
local pad: any = nil
local step: Step = "Map"
local marked = 1
local choice = {
	map = MapRoster.Default.id,
	mode = GameMode.Default.id,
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
		if
			LobbyContract.IsQueued(other)
			and other ~= player
			and other:GetAttribute(attribute) == id
		then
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
	markRemembered()
	render()
end

local function finish()
	Sfx.Play("Click")
	if remote then
		remote:FireServer({
			play = {
				map = choice.map,
				mode = choice.mode,
				side = choice.side,
				kaiju = if choice.side == "Kaiju" then choice.kaiju else nil,
				city = if choice.side == "Commander" then choice.city else nil,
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
	marked = index
	if not option.open then
		render()
		return
	end
	if step == "Map" then
		choice.map = option.id
		Sfx.Play("Click")
		go("Mode")
	elseif step == "Mode" then
		choice.mode = option.id
		Sfx.Play("Click")
		go("Side")
	elseif step == "Side" then
		choice.side = option.id
		Sfx.Play("Click")
		go(if option.id == "Kaiju" then "Kaiju" else "City")
	elseif step == "City" then
		choice.city = option.id
		finish()
	else
		choice.kaiju = option.id
		finish()
	end
end

local function move(by: number)
	local count = #options()
	marked = (marked - 1 + by) % count + 1
	render()
end

local function back()
	if step == "Map" then
		ChooserController.Close()
	else
		Sfx.Play("Click")
		go(if step == "Mode" then "Map" elseif step == "Side" then "Mode" else "Side")
	end
end

local function makeCard(parent: Instance, index: number): Card
	local frame = Instance.new("TextButton")
	frame.Name = `Card{index}`
	frame.Text = ""
	frame.AutoButtonColor = true
	frame.BackgroundColor3 = COLOR.Panel
	frame.BorderSizePixel = 0
	frame.LayoutOrder = index
	-- The pad moves the mark itself, so Roblox's own selection stays out of it.
	frame.Selectable = false
	UiKit.Corner(frame, 18)
	local stroke = UiKit.Stroke(frame, COLOR.Muted, 2)
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.Position = UDim2.fromOffset(10, 10)
	picture.Size = UDim2.new(1, -20, 1, -126)
	picture.BorderSizePixel = 0
	picture.ScaleType = Enum.ScaleType.Crop
	picture.Parent = frame
	UiKit.Corner(picture, 12)
	local badge =
		UiKit.Label(picture, UDim2.new(1, -8, 0, 8), UDim2.fromOffset(0, 28), 14, COLOR.Ink, true)
	badge.AnchorPoint = Vector2.new(1, 0)
	badge.AutomaticSize = Enum.AutomaticSize.X
	badge.TextWrapped = false
	badge.BackgroundTransparency = 0
	badge.BackgroundColor3 = COLOR.Amber
	UiKit.Corner(badge, 14)
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = badge
	local name = UiKit.Label(
		frame,
		UDim2.new(0, 14, 1, -110),
		UDim2.new(1, -28, 0, 34),
		24,
		COLOR.Text,
		true
	)
	name.TextWrapped = false
	local detail =
		UiKit.Label(frame, UDim2.new(0, 14, 1, -74), UDim2.new(1, -28, 0, 62), 17, COLOR.Muted)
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
		picture = picture,
		name = name,
		detail = detail,
		badge = badge,
		stroke = stroke,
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
	shade.BackgroundColor3 = Color3.new()
	shade.BackgroundTransparency = 0.45
	shade.Parent = made

	local panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(WIDTH, HEIGHT)
	panel.BackgroundColor3 = COLOR.Ink
	panel.BorderSizePixel = 0
	panel.Parent = made
	UiKit.Corner(panel, 22)
	UiKit.Stroke(panel, COLOR.Cyan, 2.5, 0.1)
	local scale = Instance.new("UIScale")
	scale.Parent = panel
	HudScale.Bind(panel, function()
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		scale.Scale = math.min(1.3, view.X * 0.94 / WIDTH, view.Y * 0.92 / HEIGHT)
	end)

	-- Where you are: one pill for each question.
	local pills = {} :: { TextLabel }
	for index, id in STEPS do
		local pill = UiKit.Label(
			panel,
			UDim2.fromOffset(24 + (index - 1) * 132, 20),
			UDim2.fromOffset(122, 32),
			15,
			COLOR.Ink,
			true
		)
		pill.BackgroundTransparency = 0
		pill.Text = `{index}  {string.upper(id)}`
		UiKit.Corner(pill, 16)
		pills[index] = pill
	end
	local close = Instance.new("TextButton")
	close.Name = "Close"
	close.Position = UDim2.new(1, -68, 0, 16)
	close.Size = UDim2.fromOffset(48, 48)
	close.BackgroundColor3 = COLOR.Panel
	close.BorderSizePixel = 0
	close.Font = Enum.Font.GothamBlack
	close.TextSize = 20
	close.TextColor3 = COLOR.Text
	close.Text = "X"
	close.Selectable = false
	close.Parent = panel
	UiKit.Corner(close, 12)
	close.Activated:Connect(function()
		ChooserController.Close()
	end)

	local title =
		UiKit.Label(panel, UDim2.fromOffset(24, 64), UDim2.new(1, -48, 0, 40), 32, COLOR.Text, true)
	title.TextXAlignment = Enum.TextXAlignment.Left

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
	previous.Position = UDim2.new(0, 24, 1, -62)
	previous.Size = UDim2.fromOffset(150, 46)
	previous.BackgroundColor3 = COLOR.Panel
	previous.BorderSizePixel = 0
	previous.Font = Enum.Font.GothamBlack
	previous.TextSize = 18
	previous.TextColor3 = COLOR.Text
	previous.Selectable = false
	previous.Parent = panel
	UiKit.Corner(previous, 12)
	previous.Activated:Connect(back)
	local hint =
		UiKit.Label(panel, UDim2.new(0, 190, 1, -62), UDim2.new(1, -214, 0, 46), 16, COLOR.Muted)
	hint.TextXAlignment = Enum.TextXAlignment.Right

	render = function()
		local shown = options()
		title.Text = TITLE[step]
		local steps = if step == "City" or (step ~= "Kaiju" and choice.side == "Commander")
			then COMMANDER_STEPS
			else STEPS
		local reached = table.find(steps, step) or 1
		for index, id in steps do
			local pill = pills[index]
			pill.Text = `{index}  {string.upper(id)}`
			pill.BackgroundColor3 = if index == reached
				then COLOR.Cyan
				elseif index < reached then COLOR.Cyan:Lerp(COLOR.Ink, 0.55)
				else COLOR.Panel
			pill.TextColor3 = if index <= reached then COLOR.Ink else COLOR.Muted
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
			card.picture.BackgroundColor3 = option.accent:Lerp(COLOR.Ink, 0.45)
			card.picture.ImageTransparency = if option.open then 0 else 0.5
			card.name.Text = option.name
			-- One size across the row, small enough for the longest city.
			LocaleFit.SetTextSize(card.name, if #shown > 3 then 17 else 24)
			card.name.TextColor3 = if option.open then option.accent else COLOR.Muted
			card.detail.Text = option.detail
			card.badge.Visible = option.badge ~= nil
			card.badge.Text = option.badge or ""
			local on = index == marked and not touch
			card.frame.BackgroundColor3 = if on
				then option.accent:Lerp(COLOR.Ink, 0.72)
				else COLOR.Panel
			card.stroke.Color = if on then option.accent else COLOR.Muted
			card.stroke.Thickness = if on then 5 else 2
			card.stroke.Transparency = if on then 0 else 0.6
		end
		previous.Text = if step == "Map" then "NOT NOW" else "BACK"
		local words = HINT[step]
		if Buttons.Device() == "Gamepad" then
			local name = Buttons.Name
			local how = `LEFT STICK: move   {name(Enum.KeyCode.ButtonA)}: choose   {name(
				Enum.KeyCode.ButtonB
			)}: back`
			-- Two sentences in one label, so each has to be translated on its own.
			words = `{LocaleFit.Say(words)}\n{LocaleFit.Say(how)}`
		end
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
	choice.map = MapRoster.Get(player:GetAttribute(MapRoster.VoteAttribute)).id
	choice.mode = GameMode.Get(player:GetAttribute(GameMode.VoteAttribute)).id
	choice.side = LobbyContract.SideOf(player)
	choice.kaiju = kind.id
	choice.city = tostring(player:GetAttribute(LobbyContract.Attribute.City) or "")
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
				if PlayerRole.IsSpectator(player) then
					render()
				else
					ChooserController.Close()
				end
			end
		end
	end)
end

return ChooserController
