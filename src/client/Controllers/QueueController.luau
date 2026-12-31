--!strict

-- The card in the lobby. It says what is going on for somebody who is only looking
-- around, that you are in and what you asked for once you are, and then who drew the
-- kaiju and what your side has to do. Only that last one is large and at the top: the
-- others lie at the bottom, where they hide neither the gate nor the statues.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local ChooserController = require(script.Parent.ChooserController)
local FillRules = require(ReplicatedStorage.Shared.FillRules)
local GuideRules = require(ReplicatedStorage.Shared.GuideRules)
local HudScale = require(script.Parent.Parent.HudScale)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LocaleFit = require(script.Parent.Parent.LocaleFit)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local Look = require(script.Parent.Parent.Look)
local NextRound = require(script.Parent.Parent.NextRound)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local RunPips = require(script.Parent.Parent.RunPips)
local RunRules = require(ReplicatedStorage.Shared.RunRules)
local SpectateController = require(script.Parent.SpectateController)
local TitleController = require(script.Parent.TitleController)
local Types = require(ReplicatedStorage.Shared.Types)
local UiKit = require(script.Parent.Parent.UiKit)
local VoteRules = require(ReplicatedStorage.Shared.VoteRules)

type RoundSnapshot = Types.RoundSnapshot
type View = {
	title: string,
	accent: Color3,
	body: string,
	foot: string,
	lines: { string }?,
	change: boolean?,
	leave: boolean?,
	watch: boolean?,
	again: boolean?,
	-- What your side has to do: at the top, and as large as it was.
	briefing: boolean?,
	-- Only for somebody who has not taken a step yet.
	welcome: boolean?,
	-- How far the run is, and what comes next.
	run: boolean?,
	-- A way past the lessons, for somebody the game does not know.
	knows: boolean?,
}

local player = Players.LocalPlayer
local C, Face = Look.Color, Look.Face

local REFRESH_SECONDS = 0.1
-- How long the names spin before the draw is shown.
local ROLL_SECONDS = 2.4
-- How large each of the two is, and how far from the edge of the screen.
local BRIEFING =
	table.freeze({ width = 580, title = 42, body = 21, foot = 17, top = 18, bottom = 22 })
local LOW = table.freeze({ width = 516, title = 30, body = 18, foot = 15, top = 12, bottom = 16 })
local WIDE = 640
local MARGIN = 10
-- A few steps: on the way to somewhere, and no longer in need of a welcome. In studs. In
-- one look nobody walks further than a step; further is the server putting them somewhere.
local FEW_STEPS, ONE_STEP = 18, 4
local LEAVE_SECONDS = 0.3

local QueueController = {}

-- A label made of several sentences has to have each of them translated on its own.
local Say = LocaleFit.Say

local remote: RemoteEvent? = nil
local drawnAt = 0
local wasDrawn = false
-- Since this player joined. The card at the end of a round has PLAY AGAIN on it, but only
-- for some seconds; after that it is here.
local hasPlayed = false
-- Whether they have put the card of the last round away. It lies over the middle of the
-- screen, so this one only comes up once that has gone.
local hasClosedResults = false
local playedSide: LobbyContract.Side? = nil
-- Whether they said they have had enough for now: LOBBY after a round, or NOT NOW here. The
-- card then stays away until they play again, or somebody else asks for a round who was not
-- asking already.
local hasBackedOut = false
local turnedDown = {} :: { [Player]: boolean }

-- With a star for whoever won the last run.
local function nameOf(other: Player): string
	return RunRules.Starred(other.DisplayName, other:GetAttribute(RunRules.ChampionAttribute))
end

local function others(matches: (Player) -> boolean): { string }
	local names = {}
	for _, other in Players:GetPlayers() do
		if other ~= player and LobbyContract.IsQueued(other) and matches(other) then
			table.insert(names, nameOf(other))
		end
	end
	return names
end

local function listOf(names: { string }): string
	-- No "and" or "more", which would need translating in the middle of a sentence.
	if #names > 3 then
		return `{names[1]}, {names[2]} +{#names - 2}`
	end
	return table.concat(names, ", ")
end

local function wishWords(): string
	if LobbyContract.SideOf(player) == "Commander" then
		local wish = player:GetAttribute(LobbyContract.Attribute.City)
		local city = if type(wish) == "string" then CityCoreContract.GetDefinition(wish) else nil
		return if city
			then Say(`You want to defend {city.displayName}.`)
			else Say("You want to be a commander.")
	end
	local kind = KaijuRoster.Get(player:GetAttribute(KaijuRoster.ChoiceAttribute))
	local rivals = others(function(other)
		return LobbyContract.SideOf(other) == "Kaiju"
	end)
	local wish = Say(`You want to be {kind.name}.`)
	return if #rivals == 0
		then wish
		else `{wish} {Say(
			`{listOf(rivals)} {if #rivals == 1 then "wants" else "want"} to be the kaiju too, so one of you is picked at random.`
		)}`
end

local function hasVotes(attribute: string): boolean
	for _, other in Players:GetPlayers() do
		if other:GetAttribute(attribute) ~= nil then
			return true
		end
	end
	return false
end

-- What they asked for, or where it is off to if they did not ask for anything.
local function voteWords(map: any, mode: any): string
	if map and mode then
		return `Your vote: {MapRoster.Get(map).name}, {GameMode.Get(mode).name}.`
	elseif map or mode then
		return `Your vote: {if map then MapRoster.Get(map).name else GameMode.Get(mode).name}.`
	elseif hasVotes(MapRoster.VoteAttribute) then
		return "The others are picking the map. CHANGE to vote too."
	end
	return `Next map: {MapRoster.Usual().name}. CHANGE to vote for another.`
end

-- And whether the computer will hold a city beside theirs, as it stands now: nobody has to ask
-- themselves where that is decided.
local function fillWords(): string
	if not FillRules.Matters(LobbyContract.SideOf(player), #Players:GetPlayers()) then
		return ""
	end
	local id = player:GetAttribute(FillRules.VoteAttribute)
		or ReplicatedStorage:GetAttribute(FillRules.UsualAttribute)
	local fill = FillRules.Find(id) or FillRules.Default
	return `\n{Say(
		if fill == FillRules.Default
			then "The computer holds one more city. CHANGE to vote."
			else "Only players hold cities. CHANGE to vote."
	)}`
end

-- How the map was chosen, for whoever wonders why it is not theirs.
local function howChosen(snapshot: RoundSnapshot): string
	local vote = snapshot.vote
	if not vote or #Players:GetPlayers() < 2 then
		return ""
	end
	local lines = {} :: { string }
	local function say(result: VoteRules.Result, name: string)
		if result.how == "Most" then
			table.insert(lines, Say(`{name} won the vote, {result.votes} to {result.against}.`))
		elseif result.how == "Turn" and result.turnOf then
			table.insert(lines, Say(`The vote was a draw. {result.turnOf} gets {name} this time.`))
		elseif result.how ~= "Same" then
			table.insert(lines, Say(`The vote was a draw. {name} was picked at random.`))
		end
	end
	say(vote.map, MapRoster.Get(vote.map.id).name)
	if vote.mode.against > 0 then
		say(vote.mode, GameMode.Get(vote.mode.id).name)
	end
	return table.concat(lines, "\n")
end

-- Which city the computer holds beside those of the commanders (FillRules).
local function computersWords(snapshot: RoundSnapshot): string
	for _, core in snapshot.coreSnapshots or {} do
		if core.ownerUserId == 0 then
			return `{Say(`The computer commands {core.displayName}.`)} `
		end
	end
	return ""
end

-- How it stands between this player and the one they last played alone against.
local function rivalWords(): string
	local id = player:GetAttribute(RunRules.RivalAttribute)
	local wins = player:GetAttribute(RunRules.RivalWinsAttribute)
	local rival = if type(id) == "number" then Players:GetPlayerByUserId(id) else nil
	local own, theirs = string.match(if type(wins) == "string" then wins else "", "^(%d+):(%d+)$")
	if not rival or not own then
		return ""
	end
	local isChampion = player:GetAttribute(RunRules.ChampionAttribute) == true
	return `\n{Say(
		if isChampion
			then `Wins: ★ you {own}, {nameOf(rival)} {theirs}.`
			else `Wins: you {own}, {nameOf(rival)} {theirs}.`
	)}`
end

-- Before the draw: who is in, and how long there is left to join them.
local function gathering(snapshot: RoundSnapshot, seconds: number): View
	local names = others(function()
		return true
	end)
	local vote = player:GetAttribute(MapRoster.VoteAttribute)
	local modeVote = player:GetAttribute(GameMode.VoteAttribute)
	local isKnown = player:GetAttribute(RunRules.VeteranAttribute) == true
	local map = if vote then MapRoster.Get(vote) else MapRoster.Usual()
	if LobbyContract.IsQueued(player) then
		local waitingFor = {}
		for _, other in Players:GetPlayers() do
			if other ~= player and other:GetAttribute(LobbyContract.Attribute.Choosing) == true then
				table.insert(waitingFor, nameOf(other))
			end
		end
		return {
			title = "YOU'RE IN!",
			accent = C.Yellow,
			body = `{wishWords()}\n{Say(voteWords(vote, modeVote))}{fillWords()}{rivalWords()}`,
			run = true,
			foot = if snapshot.phase ~= "Countdown"
				then "Getting ready..."
				elseif #waitingFor > 0 then `{listOf(waitingFor)} still choosing. {seconds}s`
				elseif not MapRoster.IsReady(map) then `Building {map.name}...`
				else `Starts in {seconds}s`,
			change = true,
			leave = true,
			knows = not isKnown,
		}
	end
	return {
		title = if #names > 0
			then string.upper(`{listOf(names)} {if #names == 1 then "wants" else "want"} to play!`)
			elseif hasPlayed then "ONE MORE ROUND?"
			elseif isKnown then "WELCOME BACK"
			else "WELCOME ABOARD",
		accent = C.Yellow,
		body = if hasPlayed
			then ""
			elseif #names > 0 then "Step on the glowing pad to join in, or stay here and watch."
			else "Step on the glowing pad to play. Or take a look around first.",
		welcome = #names == 0 and not hasPlayed,
		knows = not hasPlayed and not isKnown,
		run = hasPlayed,
		again = hasPlayed,
		change = hasPlayed,
		leave = hasPlayed,
		foot = if #names > 0 and snapshot.phase == "Countdown"
			then `Starts in {seconds}s`
			elseif hasPlayed then "The glowing pad changes your pick."
			else "",
	}
end

-- Why somebody has another city than the one they asked for, if they have.
local function missedWish(snapshot: RoundSnapshot, cityId: any): string
	local wish = player:GetAttribute(LobbyContract.Attribute.City)
	local wanted = if type(wish) == "string" then CityCoreContract.GetDefinition(wish) else nil
	if not wanted or wanted.cityId == cityId or wanted.map ~= snapshot.mapId then
		return ""
	end
	for _, other in Players:GetPlayers() do
		if other:GetAttribute("AssignedCityId") == wanted.cityId then
			return `{Say(`{other.DisplayName} drew {wanted.displayName}.`)} `
		end
	end
	return ""
end

-- Two of them asked for the same side, and only one could have what they asked for.
local function drawWords(snapshot: RoundSnapshot): string
	local first, second = nil :: Player?, nil :: Player?
	local count = 0
	for _, other in Players:GetPlayers() do
		if LobbyContract.IsQueued(other) then
			count += 1
			first, second = other, first
		end
	end
	local name = snapshot.kaijuName
	if count ~= 2 or not first or not second or not name then
		return ""
	end
	local side = LobbyContract.SideOf(first)
	if side ~= LobbyContract.SideOf(second) then
		return ""
	end
	return Say(
		if side == "Kaiju"
			then `You both asked for the kaiju. The draw picked {name}!`
			else `You both asked to defend. The draw made {name} the kaiju!`
	)
end

-- What is different about this round, for the side of whoever reads it.
local function twistWords(): (string, string, Color3?)
	local twists = RoundTwist.InPlay()
	local first = twists[1]
	local isHuman = PlayerRole.IsHuman(player)
	if not first then
		return "", "", nil
	elseif RoundTwist.Kind() == "Big" then
		return "THE BIG ONE!",
			if isHuman
				then `Every surprise at once! You start with {RoundTwist.ExtraPoints()} extra points.`
				else "Every surprise at once! Smash it all before they stop you.",
			C.Yellow
	end
	local said = {} :: { string }
	for _, twist in twists do
		table.insert(said, Say(if isHuman then twist.commander else twist.kaiju))
	end
	local second = twists[2]
	return if second
		then `DOUBLE TWIST: {first.title} + {second.title}`
		else `THIS ROUND: {first.title}!`,
		table.concat(said, "\n"),
		if second then C.Yellow else first.accent
end

local function drawn(snapshot: RoundSnapshot, seconds: number): View
	local kind = KaijuRoster.Get(snapshot.kaijuKind)
	local foot = `Starts in {seconds}s`
	local candidates = snapshot.diceCandidates or {}
	local since = os.clock() - drawnAt
	if #candidates > 1 and since < ROLL_SECONDS then
		return {
			title = "WHO WILL BE THE KAIJU?",
			accent = C.Purple,
			body = string.upper(candidates[math.floor(since / 0.12) % #candidates + 1]),
			foot = foot,
			briefing = true,
		}
	end
	local cities = #(snapshot.coreSnapshots or {})
	local chosen = {} :: { string }
	for _, words in { drawWords(snapshot), howChosen(snapshot) } do
		if words ~= "" then
			table.insert(chosen, words)
		end
	end
	local how = table.concat(chosen, "\n")
	if snapshot.kaijuUserId == player.UserId then
		return {
			title = `YOU ARE {string.upper(kind.name)}!`,
			accent = kind.accent,
			body = how,
			lines = GuideRules.Briefing(true, cities, "", GameMode.IsRuin()),
			foot = foot,
			briefing = true,
		}
	elseif PlayerRole.IsHuman(player) then
		local cityId = player:GetAttribute("AssignedCityId")
		local city = if type(cityId) == "string"
			then CityCoreContract.GetDefinition(cityId)
			else nil
		local place = if city then city.displayName else "your city"
		local lines = GuideRules.Briefing(false, cities, place, GameMode.IsRuin())
		return {
			title = `YOU DEFEND {string.upper(place)}`,
			accent = C.Blue,
			body = how,
			lines = lines,
			foot = `{missedWish(snapshot, cityId)}{computersWords(snapshot)}{Say(
				if snapshot.kaijuName
					then `{snapshot.kaijuName} is {kind.name}.`
					else `The computer plays {kind.name}.`
			)} {Say(foot)}`,
			briefing = true,
		}
	end
	return {
		title = `{string.upper(kind.name)} IS ON THE WAY`,
		accent = kind.accent,
		body = if LobbyContract.IsQueued(player)
			then "This round is full. You are first in line for the next one."
			else "Look through a scope on the glass deck to watch.",
		foot = foot,
	}
end

local function running(remaining: number): View
	local joinable = LobbyContract.CanJoinNow(player, remaining)
	local queued = LobbyContract.IsQueued(player)
	return {
		title = if queued then "YOU'RE NEXT!" else "A BATTLE IS ON",
		accent = if queued then C.Yellow else C.Yellow,
		body = if queued
			then wishWords()
			elseif joinable then "Step on the glowing pad and pick BE A COMMANDER to jump in now!"
			else "Step on the glowing pad to be in the next one.",
		foot = `Ends in {math.floor(remaining / 60)}:{string.format("%02d", remaining % 60)}`,
		change = queued,
		watch = true,
	}
end

local function viewOf(snapshot: RoundSnapshot, remaining: number): View?
	if PanelState.IsOpen() or SpectateController.IsWatching() then
		return nil
	end
	local seconds = math.ceil(remaining)
	if snapshot.phase == "Countdown" and snapshot.drawn then
		return drawn(snapshot, seconds)
	elseif
		not PlayerRole.IsSpectator(player)
		or (
			snapshot.phase == "Results"
			and not hasClosedResults
			and not LobbyContract.IsQueued(player)
		)
	then
		return nil
	elseif snapshot.phase == "Active" then
		return running(seconds)
	end
	if hasBackedOut and not LobbyContract.IsQueued(player) then
		-- Somebody who stops asking and starts again is asking something new.
		for other in turnedDown do
			if other.Parent ~= Players or not LobbyContract.IsQueued(other) then
				turnedDown[other] = nil
			end
		end
		local asking = others(function(other)
			return not turnedDown[other]
		end)
		if #asking == 0 then
			return nil
		end
	end
	return gathering(snapshot, seconds)
end

-- How far this player has walked since the last look.
local walkedFrom: Vector3? = nil
local function stepsTaken(): number
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if not root or not root:IsA("BasePart") or not humanoid then
		walkedFrom = nil
		return 0
	end
	local from = walkedFrom or root.Position
	walkedFrom = root.Position
	local step = ((root.Position - from) * Vector3.new(1, 0, 1)).Magnitude
	return if step < ONE_STEP and humanoid.MoveDirection.Magnitude > 0.1 then step else 0
end

-- Out of the battle and back to the lobby.
function QueueController.LeaveBattle()
	if remote and not PlayerRole.IsSpectator(player) then
		remote:FireServer({ leave = true })
	end
end

-- Which side they had in the round that has just ended, which the draw may have made another
-- than the one they asked for.
function QueueController.SetPlayed(side: LobbyContract.Side)
	playedSide = side
end

-- The same side again, for somebody who has just finished a game. It is not a vote: with nobody
-- asking for anything it is the same map as well, and otherwise the others decide.
function QueueController.PlayAgain(own: LobbyContract.Side?)
	if remote and not LobbyContract.IsQueued(player) then
		local side = own or playedSide or LobbyContract.SideOf(player)
		remote:FireServer({
			play = {
				side = side,
				city = if side == "Commander"
					then player:GetAttribute(LobbyContract.Attribute.City)
					else nil,
			},
		})
	end
end

-- The same map on the other side. With one other player it is a change of places: should they
-- both want the same side after that, the server draws, and the card says who got what.
function QueueController.SwapSides(side: LobbyContract.Side, isDuel: boolean)
	if remote and not LobbyContract.IsQueued(player) then
		remote:FireServer({ play = { side = side, swap = isDuel } })
	end
end

-- The card of the round that has just ended is up again for the next one.
function QueueController.OpenResults()
	hasClosedResults = false
end

function QueueController.HasClosedResults(): boolean
	return hasClosedResults
end

function QueueController.CloseResults()
	if not hasClosedResults then
		hasClosedResults = true
		if remote then
			remote:FireServer({ done = true })
		end
	end
end

-- LOBBY: no card, no question. The glowing pad is how to get into the next one.
function QueueController.BackOut()
	hasBackedOut = true
	table.clear(turnedDown)
	for _, other in Players:GetPlayers() do
		if other ~= player and LobbyContract.IsQueued(other) then
			turnedDown[other] = true
		end
	end
	QueueController.CloseResults()
end

function QueueController.Start(roundController: any, settingsRemote: RemoteEvent)
	remote = settingsRemote
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "QueueHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 10
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local playerGui = player:WaitForChild("PlayerGui")
	gui.Parent = playerGui

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.Visible = false
	card.Parent = gui
	Look.Dress(card, "Ink")
	HudScale.Attach(card, 0.72)
	-- Of its own, as the list would take the picture behind it for one of its rows.
	local inside = Instance.new("Frame")
	inside.Name = "Inside"
	inside.Size = UDim2.fromScale(1, 0)
	inside.AutomaticSize = Enum.AutomaticSize.Y
	inside.BackgroundTransparency = 1
	inside.Parent = card
	local stack = Instance.new("UIListLayout")
	stack.HorizontalAlignment = Enum.HorizontalAlignment.Center
	stack.SortOrder = Enum.SortOrder.LayoutOrder
	stack.Padding = UDim.new(0, 6)
	stack.Parent = inside
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 28)
	padding.PaddingRight = UDim.new(0, 28)
	padding.Parent = inside

	local function row(order: number, textSize: number, color: Color3, face: Font?): TextLabel
		local label = UiKit.Label(inside, UDim2.new(), UDim2.fromScale(1, 0), textSize, color, face)
		label.AutomaticSize = Enum.AutomaticSize.Y
		label.LayoutOrder = order
		return label
	end
	local title = row(1, BRIEFING.title, C.Yellow, Face.Shout)
	local body = row(2, BRIEFING.body, C.Bone)
	local twistTitle = row(4, 26, C.Yellow, Face.Shout)
	local twistLine = row(5, 19, C.Bone)
	local lines = {} :: { TextLabel }
	for index = 1, 3 do
		local line = row(5 + index, 19, C.Bone)
		line.TextXAlignment = Enum.TextXAlignment.Left
		lines[index] = line
	end
	local foot = row(9, BRIEFING.foot, C.Ash)
	local runHolder = Instance.new("Frame")
	runHolder.Name = "RunRow"
	runHolder.LayoutOrder = 3
	runHolder.Size = UDim2.new(1, 0, 0, RunPips.Size.Y + 4)
	runHolder.BackgroundTransparency = 1
	runHolder.Visible = false
	runHolder.Parent = inside
	local pips = RunPips.New(runHolder)
	pips.frame.AnchorPoint = Vector2.new(0.5, 0.5)
	pips.frame.Position = UDim2.fromScale(0.5, 0.5)
	local shownMarks: string? = nil
	local isLow: boolean? = nil
	local isWide = false
	local function place(low: boolean)
		if low == isLow then
			return
		end
		isLow = low
		local look = if low then LOW else BRIEFING
		card.AnchorPoint = Vector2.new(0.5, if low then 1 else 0)
		card.Position = if low then UDim2.new(0.5, 0, 1, -MARGIN) else UDim2.new(0.5, 0, 0, MARGIN)
		card.Size = UDim2.fromOffset(if isWide then WIDE else look.width, 0)
		padding.PaddingTop = UDim.new(0, look.top)
		padding.PaddingBottom = UDim.new(0, look.bottom)
		title.TextSize, body.TextSize, foot.TextSize = look.title, look.body, look.foot
	end
	place(true)
	local buttons = Instance.new("Frame")
	buttons.Name = "Buttons"
	buttons.LayoutOrder = 10
	buttons.Size = UDim2.new(1, 0, 0, 52)
	buttons.BackgroundTransparency = 1
	buttons.Parent = inside
	local across = Instance.new("UIListLayout")
	across.FillDirection = Enum.FillDirection.Horizontal
	across.HorizontalAlignment = Enum.HorizontalAlignment.Center
	across.SortOrder = Enum.SortOrder.LayoutOrder
	across.Padding = UDim.new(0, 12)
	across.Parent = buttons
	local watch = UiKit.KeyButton(
		buttons,
		"Watch",
		"WATCH THE BATTLE",
		Enum.KeyCode.Return,
		Enum.KeyCode.ButtonY,
		C.Yellow,
		function()
			SpectateController.Begin()
		end
	)
	watch.button.Size = UDim2.fromOffset(260, 50)
	-- The same keys as on the card at the end of a round, and never next to WATCH.
	local again = UiKit.KeyButton(
		buttons,
		"Again",
		"PLAY AGAIN",
		Enum.KeyCode.Return,
		Enum.KeyCode.ButtonY,
		C.Yellow,
		function()
			QueueController.PlayAgain()
		end
	)
	again.button.Size = UDim2.fromOffset(260, 50)
	-- Nor next to PLAY AGAIN, which is for those it does know.
	local knows = UiKit.KeyButton(
		buttons,
		"Knows",
		"I'VE PLAYED BEFORE",
		Enum.KeyCode.Return,
		Enum.KeyCode.ButtonY,
		C.Yellow,
		function()
			settingsRemote:FireServer({ knowsGame = true })
		end
	)
	knows.button.Size = UDim2.fromOffset(272, 50)
	local change = UiKit.KeyButton(
		buttons,
		"Change",
		"CHANGE",
		Enum.KeyCode.C,
		Enum.KeyCode.ButtonX,
		C.Yellow,
		function()
			ChooserController.Open()
		end
	)
	local leave = UiKit.KeyButton(
		buttons,
		"Leave",
		"NOT NOW",
		Enum.KeyCode.X,
		Enum.KeyCode.ButtonB,
		C.Steel,
		function()
			if LobbyContract.IsQueued(player) then
				settingsRemote:FireServer({ sitOut = true })
			end
			QueueController.BackOut()
		end
	)
	-- Torn paint, like the card they are on.
	for _, made in { watch, again, knows, change, leave } do
		made.skin.Set("Paint", if made == leave then C.Bone else C.Yellow)
		made.button.FontFace = Face.Shout
		made.button.TextSize = 25
	end

	local function show(label: TextLabel, words: string, color: Color3?)
		if label.Text ~= words then
			label.Text = words
		end
		label.Visible = words ~= ""
		if color then
			label.TextColor3 = color
		end
	end
	local walked, hasLeft = 0, false
	-- Out over the bottom edge, unless something else is to be said in the meantime.
	local function leaveScreen()
		hasLeft = true
		if player:GetAttribute("ReducedEffects") ~= true then
			TweenService:Create(
				card,
				TweenInfo.new(LEAVE_SECONDS, Enum.EasingStyle.Back, Enum.EasingDirection.In),
				{ Position = UDim2.new(0.5, 0, 1, card.AbsoluteSize.Y + MARGIN) }
			):Play()
			task.wait(LEAVE_SECONDS)
		end
		card.Visible = false
		-- Back to where it lies for whatever it says next.
		isLow = nil
	end
	local function paint()
		local snapshot = roundController:GetSnapshot() :: RoundSnapshot?
		local isDrawn = snapshot ~= nil and snapshot.phase == "Countdown" and snapshot.drawn == true
		if isDrawn and not wasDrawn then
			drawnAt = os.clock()
			ChooserController.Close()
		end
		wasDrawn = isDrawn
		if snapshot and snapshot.phase == "Active" and not PlayerRole.IsSpectator(player) then
			hasPlayed = true
			hasBackedOut = false
		end
		if LobbyContract.IsQueued(player) then
			-- They have asked for something since.
			playedSide = nil
		end
		local view = if snapshot
			then viewOf(snapshot, roundController:GetRemainingSeconds())
			else nil
		if view and view.welcome then
			-- Nobody can see it yet while the game is still loading in front of it.
			if card.Visible and not playerGui:FindFirstChild(TitleController.GuiName) then
				walked += stepsTaken()
			end
			if not hasLeft and walked > FEW_STEPS then
				leaveScreen()
			end
			if hasLeft then
				view = nil
			end
		end
		card.Visible = view ~= nil
		watch.SetShown(view ~= nil and view.watch == true)
		again.SetShown(view ~= nil and view.again == true)
		knows.SetShown(view ~= nil and view.knows == true)
		change.SetShown(view ~= nil and view.change == true)
		leave.SetShown(view ~= nil and view.leave == true)
		-- Three of them side by side want a wider card.
		local three = (again.button.Visible or knows.button.Visible) and leave.button.Visible
		if three ~= isWide then
			isWide = three
			again.button.Size = UDim2.fromOffset(if three then 196 else 260, 50)
			change.button.Size = UDim2.fromOffset(if three then 144 else 180, 50)
			leave.button.Size = change.button.Size
			isLow = nil
		end
		buttons.Visible = watch.button.Visible
			or again.button.Visible
			or knows.button.Visible
			or change.button.Visible
			or leave.button.Visible
		if not view then
			return
		end
		place(not view.briefing)
		show(title, view.title, view.accent)
		show(body, view.body)
		for index, line in lines do
			local words = if view.lines then view.lines[index] else nil
			show(line, if words then `{index}.  {Say(words)}` else "")
		end
		-- What is different about this one, once everybody knows what they are. Until then,
		-- how far the run is and what the next one will be.
		runHolder.Visible = view.run == true
		if view.run then
			local marks = player:GetAttribute(RunRules.MarksAttribute)
			local now = if type(marks) == "string" then marks else ""
			if now ~= shownMarks then
				shownMarks = now
				pips.Set(now, "Ink")
			end
			local name, say = NextRound.Look()
			show(twistTitle, `NEXT: {name}`, C.Yellow)
			show(twistLine, say)
		else
			local heading, words, color = "", "", nil :: Color3?
			if view.lines then
				heading, words, color = twistWords()
			end
			show(twistTitle, heading, color)
			show(twistLine, words)
		end
		show(foot, view.foot)
	end
	task.spawn(function()
		while true do
			paint()
			task.wait(REFRESH_SECONDS)
		end
	end)
end

return QueueController
