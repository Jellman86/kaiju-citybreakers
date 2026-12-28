--!strict

-- What there is to look at once a round is over: who won, the title this player earned,
-- their best numbers one after another, and who was the best of each side, or how two of
-- them stand against each other. At the bottom is the run, with what the next round is, and
-- the ways on. It is made of
-- whatever their side is made of: torn ink for the kaiju, painted steel for a commander,
-- and the winner's for somebody who only watched. By now everybody is back in the lobby
-- and has no side any more, so nothing here can ask Look which one it is.
--
-- The numbers come from the server (TallyService). When the card is up is for whoever owns
-- it to say (HudController).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ActionPad = require(script.Parent.ActionPad)
local FinishRules = require(ReplicatedStorage.Shared.FinishRules)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local HudScale = require(script.Parent.HudScale)
local InputKind = require(script.Parent.InputKind)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LocaleFit = require(script.Parent.LocaleFit)
local Look = require(script.Parent.Look)
local NextRound = require(script.Parent.NextRound)
local ResultsLayout = require(script.Parent.ResultsLayout)
local RoundTally = require(ReplicatedStorage.Shared.RoundTally)
local RunPips = require(script.Parent.RunPips)
local RunRules = require(ReplicatedStorage.Shared.RunRules)
local Sfx = require(script.Parent.Effects.Sfx)
local Types = require(ReplicatedStorage.Shared.Types)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer
local C, Face = Look.Color, Look.Face

local WIDTH = ResultsLayout.Width
local MIDDLE = WIDTH / 2
local GAP = 10
local TILE = Vector2.new(150, 118)
local STAR = Vector2.new(312, 38)
-- Two players: the score in the middle, and each of them with a picture for every win.
local DUEL = Vector2.new(700, 50)
local SCORE_WIDTH, WIN_SIZE, MOST_WINS = 112, 21, 5
-- More of them: a small one for each.
local WINS = Vector2.new(700, 26)
local MOST_PLAYERS = 5
local RUN = Vector2.new(704, 40)
-- The clock is all there is above it (RoundHud), and it grows on a television.
local CLOCK_TOP, CLOCK_HEIGHT, CLOCK_FLOOR = 6, 42, 0.64
-- Between two looks at what the next round will be, as others come and go.
local NEXT_SECONDS = 0.5
local NEXT_ICON = 26
local D_PAD = table.freeze({
	Enum.KeyCode.DPadUp,
	Enum.KeyCode.DPadDown,
	Enum.KeyCode.DPadLeft,
	Enum.KeyCode.DPadRight,
})

-- One after another, and no longer than somebody will sit through.
local FIRST_SECONDS = 0.35
local STAMP_SECONDS = 0.45
local COUNT_STEPS = 9
local STEP_SECONDS = 0.05
local BETWEEN_SECONDS = 0.16

type Tile = {
	frame: Frame,
	skin: ImageLabel,
	icon: ImageLabel,
	number: TextLabel,
	label: TextLabel,
	best: Frame,
	bestSkin: ImageLabel,
	bestText: TextLabel,
}
type Style = {
	board: string,
	tile: string,
	tileColor: Color3,
	-- The tile of a record.
	bestTileColor: Color3,
	stamp: string,
	best: string,
	bestColor: Color3,
	button: string,
	loud: Font,
	words: Color3,
	quiet: Color3,
}
type Star =
	{ frame: Frame, icon: ImageLabel, caption: TextLabel, name: TextLabel, title: TextLabel }
type Fighter = { name: TextLabel, title: TextLabel, wins: { ImageLabel } }
type Win = { frame: Frame, name: TextLabel, count: TextLabel, icon: ImageLabel }
export type ResultsCard = {
	frame: Frame,
	-- Draws the round that has just ended. Asked again about the same one it does nothing.
	Fill: (snapshot: Types.RoundSnapshot) -> (),
	SetShown: (shown: boolean) -> (),
}

-- What the card is made of on each side.
local STYLE: { [RoundTally.Side]: Style } = table.freeze({
	Kaiju = {
		board = "Torn",
		tile = "TornPaint",
		tileColor = C.Soot,
		bestTileColor = C.Soot,
		stamp = "TornPaint",
		best = "BarFill",
		bestColor = C.Yellow,
		button = "Paint",
		loud = Face.Shout,
		words = C.Bone,
		quiet = C.Ash,
	},
	Commander = {
		board = "PlateScrews",
		tile = "Plate",
		tileColor = C.White,
		bestTileColor = C.Yellow,
		stamp = "Plate",
		best = "PlateFlat",
		bestColor = C.Red,
		button = "Plate",
		loud = Face.Plate,
		words = C.Ink,
		quiet = C.Slate,
	},
}) :: any

local function box(parent: Instance, name: string, size: Vector2): Frame
	local frame = Instance.new("Frame")
	frame.Name = name
	-- By its middle, so that it lands on the spot and does not grow out of a corner.
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Size = UDim2.fromOffset(size.X, size.Y)
	frame.BackgroundTransparency = 1
	frame.Parent = parent
	return frame
end

local function write(
	parent: Instance,
	name: string,
	face: Font,
	size: number,
	at: UDim2,
	room: UDim2
): TextLabel
	local label = UiKit.Label(parent, at, room, size, C.Bone, face)
	label.Name = name
	label.TextWrapped = false
	label.ZIndex = 3
	return label
end

local function createTile(parent: Instance, index: number): Tile
	local frame = box(parent, `Number{index}`, TILE)
	frame.ZIndex = 3
	local skin = Look.Shape(frame, "Plate")
	local icon = Look.Icon(frame, "City", 32)
	icon.AnchorPoint = Vector2.new(0.5, 0)
	icon.Position = UDim2.new(0.5, 0, 0, 9)
	icon.ZIndex = 2
	local number =
		write(frame, "Value", Face.Shout, 44, UDim2.fromOffset(6, 33), UDim2.new(1, -12, 0, 50))
	number.AutoLocalize = false
	local label =
		write(frame, "Label", Face.Strong, 14, UDim2.fromOffset(17, 75), UDim2.new(1, -34, 0, 36))
	label.TextWrapped = true
	label.LineHeight = 0.95
	local best = box(frame, "NewBest", Vector2.new(88, 24))
	best.Position = UDim2.new(1, -30, 0, 6)
	best.Rotation = 7
	best.ZIndex = 4
	local bestSkin = Look.Shape(best, "BarFill")
	local bestText =
		write(best, "Words", Face.Strong, 16, UDim2.fromOffset(5, 0), UDim2.new(1, -10, 1, 0))
	bestText.Text = "NEW BEST"
	return {
		frame = frame,
		skin = skin,
		icon = icon,
		number = number,
		label = label,
		best = best,
		bestSkin = bestSkin,
		bestText = bestText,
	}
end

local function createStar(parent: Instance, name: string, icon: string, caption: string): Star
	local frame = box(parent, name, STAR)
	frame.ZIndex = 2
	local picture = Look.Icon(frame, icon, 34)
	picture.Position = UDim2.fromOffset(0, 2)
	local above =
		write(frame, "Caption", Face.Strong, 13, UDim2.fromOffset(42, 0), UDim2.new(1, -42, 0, 15))
	above.Text = caption
	above.TextXAlignment = Enum.TextXAlignment.Left
	local who =
		write(frame, "Who", Face.Strong, 18, UDim2.fromOffset(42, 14), UDim2.fromOffset(130, 24))
	-- It is somebody's name, whatever it may mean.
	who.AutoLocalize = false
	who.TextTruncate = Enum.TextTruncate.AtEnd
	who.TextXAlignment = Enum.TextXAlignment.Left
	local title =
		write(frame, "Title", Face.Strong, 15, UDim2.fromOffset(178, 14), UDim2.new(1, -178, 0, 24))
	title.TextXAlignment = Enum.TextXAlignment.Left
	return { frame = frame, icon = picture, caption = above, name = who, title = title }
end

-- One of the two of a duel, whose words all start or end at the score.
local function createFighter(parent: Instance, isLeft: boolean): Fighter
	local side = if isLeft then -1 else 1
	local reach = (DUEL.X - SCORE_WIDTH) / 2 - MOST_WINS * WIN_SIZE - 8
	local anchor = if isLeft then 0 else 1
	local align = if isLeft then Enum.TextXAlignment.Left else Enum.TextXAlignment.Right
	local name = write(
		parent,
		"Fighter",
		Face.Strong,
		21,
		UDim2.fromScale(anchor, 0),
		UDim2.fromOffset(reach, 28)
	)
	name.AnchorPoint = Vector2.new(anchor, 0)
	-- All of it, as small as that has to be.
	name.AutoLocalize = false
	UiKit.Fit(name, 23, 8)
	name.TextXAlignment = align
	local title = write(
		parent,
		"FighterTitle",
		Face.Strong,
		14,
		UDim2.new(anchor, 0, 0, 28),
		UDim2.fromOffset(reach, 20)
	)
	title.AnchorPoint = Vector2.new(anchor, 0)
	title.TextXAlignment = align
	local wins = {} :: { ImageLabel }
	for index = 1, MOST_WINS do
		local icon = Look.Icon(parent, "Person", WIN_SIZE - 2)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position =
			UDim2.new(0.5, side * (SCORE_WIDTH / 2 + (index - 0.5) * WIN_SIZE), 0, DUEL.Y / 2)
		icon.ZIndex = 3
		wins[index] = icon
	end
	return { name = name, title = title, wins = wins }
end

local function createWin(parent: Instance, index: number): Win
	local frame = box(parent, `Wins{index}`, WINS)
	frame.ZIndex = 2
	local name = write(frame, "Who", Face.Strong, 16, UDim2.new(), UDim2.new(1, -44, 1, 0))
	name.AutoLocalize = false
	UiKit.Fit(name, 17, 6)
	name.TextXAlignment = Enum.TextXAlignment.Right
	local icon = Look.Icon(frame, "Star", 17)
	icon.AnchorPoint = Vector2.new(0, 0.5)
	icon.Position = UDim2.new(1, -40, 0.5, 0)
	icon.ZIndex = 3
	local count =
		write(frame, "Count", Face.Strong, 17, UDim2.new(1, -21, 0, 0), UDim2.new(0, 21, 1, 0))
	count.AutoLocalize = false
	count.TextXAlignment = Enum.TextXAlignment.Left
	return { frame = frame, name = name, count = count, icon = icon }
end

local function headline(snapshot: Types.RoundSnapshot): (string, boolean)
	local winner = snapshot.winnerTeam or "None"
	if winner == "None" then
		return "ROUND OVER", true
	end
	local card = snapshot.card
	if card and (card.side == "Kaiju") == (winner == "Kaiju") then
		return "YOU WON!", true
	end
	-- Whoever only watched has not lost anything. With nobody in command there are no
	-- commanders to have won it.
	local isManned = next(snapshot.assignedCities or {}) ~= nil
	return if winner == "Kaiju"
		then "THE KAIJU WON"
		elseif isManned then "THE COMMANDERS WON"
		else "THE CITIES HELD!",
		card == nil
end

-- For whoever reads it: a commander who has won is told about their own city, and a kaiju
-- that has won about itself.
local function howClose(snapshot: Types.RoundSnapshot): string
	local cores = {} :: { number }
	local own: number? = nil
	for _, core in snapshot.coreSnapshots or {} do
		local left = if core.state == "Destroyed"
			then 0
			else core.health / math.max(1, core.maxHealth)
		table.insert(cores, left)
		if core.ownerUserId == player.UserId then
			own = left
		end
	end
	local health, most = snapshot.kaijuHealth, snapshot.kaijuMaxHealth
	local near = RoundTally.Close(
		snapshot.winnerTeam,
		cores,
		if health and most and most > 0 then health / most else nil,
		if snapshot.card then snapshot.card.side else nil,
		own,
		snapshot.isTimeUp
	)
	local isRuin = GameMode.IsRuin()
	if not near then
		return ""
	elseif near.kind == "Kaiju" then
		return if near.isYou
			then `You had {near.left}% of your health left.`
			else `The kaiju had {near.left}% of its health left.`
	elseif near.kind == "Time" then
		-- Both of them, in one line: either could have done it.
		if near.reader == "Own" then
			return if isRuin
				then `Your city had {near.city}% left. The kaiju had {near.kaiju}%.`
				else `Your core had {near.city}% left. The kaiju had {near.kaiju}%.`
		elseif near.reader == "Other" then
			return `The weakest city had {near.city}% left. The kaiju had {near.kaiju}%.`
		elseif near.isLast then
			return `One city to go, and it had {near.city}% left! You had {near.kaiju}%.`
		end
		return `The weakest city had {near.city}% left. You had {near.kaiju}%.`
	elseif near.kind == "Yours" then
		if near.left >= 100 then
			return if isRuin then "Nothing touched your city!" else "Nothing touched your core!"
		end
		return if isRuin
			then `Your city had {near.left}% left.`
			else `Your core had {near.left}% left.`
	elseif near.kind == "Lost" then
		return `Your city fell. Still standing: {near.standing} of {near.of}.`
	elseif near.beaten == 0 then
		return `The weakest city was down to {near.weakest}%.`
	elseif near.weakest < 100 then
		return `Cities beaten: {near.beaten} of {near.of}. The weakest one left was down to {near.weakest}%.`
	end
	return `Cities beaten: {near.beaten} of {near.of}.`
end

-- Who won the run, if players met each other in it.
local function championWords(champion: RunRules.Champion): string
	if not champion.name then
		return "IT'S A DRAW!"
	end
	local name = string.upper(champion.name)
	return if champion.own and champion.theirs
		then `CHAMPION: {name}, {champion.own}-{champion.theirs}`
		else `CHAMPION: {name}!`
end

-- How the run goes for this player, what comes after this round, and a picture of that.
local function runWords(run: RunRules.View): (string, string, string?)
	local won, played = RunRules.Tally(run.marks)
	-- One win of one says nothing yet.
	local soFar = if run.champion
		then championWords(run.champion)
		elseif played < 2 then ""
		elseif run.isDone then `RUN DONE: {won} OF {played} WON`
		elseif won == 1 then `1 WIN OF {played}`
		else `{won} WINS OF {played}`
	if run.isDone then
		return soFar, "NEXT: A NEW RUN", nil
	end
	local name, _, icon = NextRound.Look()
	return soFar, `NEXT: {name}`, icon
end

local ResultsCard = {}

-- Any of them puts the card away: straight into another game on the side they had, if they
-- had one, the same on the other side
-- (`swap`, with the side it is and whether another player is asked to change with them), off
-- to pick another map, or back to walking about in the lobby.
export type Ways = {
	again: (side: RoundTally.Side?) -> (),
	swap: (side: RoundTally.Side, isDuel: boolean) -> (),
	change: () -> (),
	lobby: () -> (),
}

function ResultsCard.New(parent: ScreenGui, ways: Ways): ResultsCard
	local frame = Instance.new("Frame")
	frame.Name = "ResultsCard"
	-- High up, so the pads and whoever is walking to them stay in view.
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Size = UDim2.fromOffset(WIDTH, 400)
	frame.BackgroundTransparency = 1
	frame.Visible = false
	frame.Parent = parent
	local scale = Instance.new("UIScale")
	scale.Parent = frame
	-- The world goes dark behind it, though not at the bottom, where whoever is walking to
	-- the pads has to see where to go. A screen of its own, to reach every edge.
	local shade = Instance.new("ScreenGui")
	shade.Name = "ResultsShade"
	shade.ResetOnSpawn = false
	shade.IgnoreGuiInset = true
	shade.ScreenInsets = Enum.ScreenInsets.None
	shade.DisplayOrder = parent.DisplayOrder - 1
	shade.Enabled = false
	local dark = Instance.new("Frame")
	dark.Name = "Dark"
	dark.Size = UDim2.fromScale(1, 1)
	dark.BackgroundColor3 = C.Ink
	dark.BorderSizePixel = 0
	dark.Parent = shade
	local fade = Instance.new("UIGradient")
	fade.Rotation = 90
	fade.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.6, 0.42),
		NumberSequenceKeypoint.new(1, 1),
	})
	fade.Parent = dark
	shade.Parent = parent.Parent
	local board = Look.Shape(frame, "Torn")
	board.Name = "Board"
	board.ZIndex = -5

	-- Behind the result: paint and a hazard strip on a commander's, and across either of
	-- them the claws of a kaiju that has won.
	local band = Look.Shape(frame, "PlateFlat")
	band.Name = "Band"
	band.Position = UDim2.fromOffset(26, 13)
	band.Size = UDim2.new(1, -52, 0, 50)
	local hazard = Instance.new("Frame")
	hazard.Name = "Hazard"
	hazard.BackgroundTransparency = 1
	hazard.Position = UDim2.fromOffset(34, 63)
	hazard.Size = UDim2.new(1, -68, 0, 9)
	hazard.Parent = frame
	for part = 0, 2 do
		local stripes = Look.Shape(hazard, "Stripes", C.Yellow)
		stripes.Position = UDim2.fromScale(part / 3, 0)
		stripes.Size = UDim2.fromScale(1 / 3, 1)
		-- Half as high as it is drawn, or the stripes would lie flat.
		stripes.ImageRectSize = Vector2.new(440, 20)
	end
	local scratches = Look.Shape(frame, "Scratches", C.Yellow)
	scratches.AnchorPoint = Vector2.new(0.5, 0.5)
	-- Inside the card, as the clock is just above it.
	scratches.Position = UDim2.new(0.5, 0, 0, 38)
	scratches.ZIndex = 2
	local title =
		write(frame, "Title", Face.Shout, 62, UDim2.fromOffset(34, -2), UDim2.new(1, -68, 0, 74))
	local outline = Look.Outline(title, 6)

	local reason = write(
		frame,
		"Reason",
		Face.Body,
		17,
		UDim2.fromOffset(28, 76),
		UDim2.fromOffset(WIDTH - 56, 24)
	)
	-- One line, as large as that can be: there may be somebody's whole name in it.
	UiKit.Fit(reason, 17, 8)
	-- How near it was, which is what somebody who has just lost goes round again for.
	local close = write(
		frame,
		"Close",
		Face.Strong,
		19,
		UDim2.fromOffset(28, 100),
		UDim2.fromOffset(WIDTH - 56, 26)
	)

	local stamp = box(frame, "Stamp", Vector2.new(384, 56))
	stamp.Rotation = -2.5
	stamp.ZIndex = 2
	local stampSkin = Look.Shape(stamp, "TornPaint")
	local stampText =
		write(stamp, "Words", Face.Shout, 44, UDim2.fromOffset(18, 0), UDim2.new(1, -36, 1, -4))

	local tiles = {} :: { Tile }
	for index = 1, RoundTally.MostTiles do
		tiles[index] = createTile(frame, index)
	end
	-- The kaiju's first.
	local stars = {
		createStar(frame, "BestKaiju", "Kaiju", "BEST KAIJU"),
		createStar(frame, "BestCommander", "Person", "BEST COMMANDER"),
	}

	local duel = box(frame, "Duel", DUEL)
	duel.ZIndex = 2
	local score = write(
		duel,
		"Score",
		Face.Shout,
		44,
		UDim2.new(0.5, -SCORE_WIDTH / 2, 0, 0),
		UDim2.new(0, SCORE_WIDTH, 1, 0)
	)
	score.AutoLocalize = false
	local fighters = { createFighter(duel, true), createFighter(duel, false) }
	local winRow = box(frame, "Wins", WINS)
	winRow.ZIndex = 2
	local winners = {} :: { Win }
	for index = 1, MOST_PLAYERS do
		winners[index] = createWin(winRow, index)
	end

	-- What has been won of the run on the left, and what is next on the right.
	local runRow = box(frame, "RunRow", RUN)
	runRow.ZIndex = 2
	local pips = RunPips.New(runRow)
	pips.frame.AnchorPoint = Vector2.new(0.5, 0.5)
	pips.frame.Position = UDim2.fromScale(0.5, 0.5)
	local beside = (RUN.X - RunPips.Size.X) / 2 - 14
	local soFar = write(runRow, "SoFar", Face.Strong, 19, UDim2.new(), UDim2.new(0, beside, 1, 0))
	soFar.TextXAlignment = Enum.TextXAlignment.Right
	-- There may be somebody's whole name in it, which takes two lines.
	soFar.TextWrapped = true
	UiKit.Fit(soFar, 19, 8)
	local upNext = write(
		runRow,
		"Next",
		Face.Strong,
		19,
		UDim2.new(1, -beside, 0, 0),
		UDim2.new(0, beside, 1, 0)
	)
	upNext.TextXAlignment = Enum.TextXAlignment.Left
	local nextIcon = Look.Icon(runRow, "Eye", NEXT_ICON)
	nextIcon.AnchorPoint = Vector2.new(0, 0.5)
	nextIcon.Position = UDim2.new(1, -beside, 0.5, 0)
	nextIcon.ZIndex = 3
	local function sayNext(words: string, icon: string?)
		if upNext.Text == words and nextIcon.Visible == (icon ~= nil) then
			return
		end
		upNext.Text = words
		nextIcon.Visible = icon ~= nil
		if icon then
			Look.SetIcon(nextIcon, icon)
		end
		local shift = if icon then NEXT_ICON + 6 else 0
		upNext.Position = UDim2.new(1, shift - beside, 0, 0)
		upNext.Size = UDim2.new(0, beside - shift, 1, 0)
	end

	local buttons = {} :: { [string]: UiKit.KeyButton }
	-- Those of this round, from the left.
	local shownButtons = {} :: { UiKit.KeyButton }
	local function button(
		id: string,
		words: string,
		key: Enum.KeyCode,
		pad: Enum.KeyCode,
		run: () -> ()
	)
		local made = UiKit.KeyButton(frame, id, words, key, pad, C.Yellow, run)
		made.button.AnchorPoint = Vector2.new(0.5, 0.5)
		made.button.ZIndex = 3
		buttons[id] = made
	end
	-- The same keys as on the card in the lobby (QueueController).
	local ownSide: RoundTally.Side? = nil
	button("PlayAgain", "PLAY AGAIN", Enum.KeyCode.Return, Enum.KeyCode.ButtonY, function()
		ways.again(ownSide)
	end)
	-- One of its own, and not the one children go on pressing to jump.
	local otherSide: RoundTally.Side = "Kaiju"
	local isDuel = false
	button("SwapSides", "SWAP SIDES", Enum.KeyCode.V, Enum.KeyCode.ButtonR1, function()
		ways.swap(otherSide, isDuel)
	end)
	button("ChangeMap", "CHANGE MAP", Enum.KeyCode.C, Enum.KeyCode.ButtonX, ways.change)
	button("ToLobby", "LOBBY", Enum.KeyCode.X, Enum.KeyCode.ButtonB, ways.lobby)

	-- The first of them is what most will want, and there are never more than four.
	local function chooseButtons(ids: { string })
		table.clear(shownButtons)
		for _, id in ids do
			table.insert(shownButtons, buttons[id])
		end
	end

	-- How high everything over the buttons is.
	local content = 0
	-- It has to end above the bottom of a phone, whatever there is to say.
	local function fit()
		local top = CLOCK_TOP + CLOCK_HEIGHT * HudScale.Get(CLOCK_FLOOR) + GAP
		local layout = ResultsLayout.Fit({
			across = parent.AbsoluteSize.X - 16,
			down = parent.AbsoluteSize.Y - top - 6,
			scale = HudScale.Get(0.7),
			content = content,
			count = math.max(2, #shownButtons),
			hasKeys = not HudScale.IsTouch(),
		})
		scale.Scale = layout.scale
		frame.Position = UDim2.new(0.5, 0, 0, top)
		frame.Size = UDim2.fromOffset(layout.width, layout.height)
		local neighbours = ResultsLayout.Ways(layout.buttons)
		for index, made in shownButtons do
			local spot = layout.buttons[index]
			made.button.Position = UDim2.fromOffset(spot.x, spot.y)
			made.button.Size = UDim2.fromOffset(spot.width, spot.height)
			made.button.TextSize = layout.textSize
			local function at(other: number?): GuiObject
				-- Itself where there is nothing, or Roblox looks for something further off.
				return if other then shownButtons[other].button else made.button
			end
			local way = neighbours[index]
			made.button.NextSelectionLeft = at(way.left)
			made.button.NextSelectionRight = at(way.right)
			made.button.NextSelectionUp = at(way.up)
			made.button.NextSelectionDown = at(way.down)
		end
	end
	HudScale.Bind(frame, fit)
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	-- On a controller the D-pad walks from one button to the next. Nothing is chosen until it
	-- is pressed: whoever is still jumping when the card comes up would press that.
	local walker: ActionPad.Pad? = nil
	local function isChosen(): boolean
		local chosen = GuiService.SelectedObject
		return chosen ~= nil and chosen:IsDescendantOf(frame)
	end
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		if walker then
			walker:SetEnabled("walk", not isChosen())
		end
	end)
	local function walk(shown: boolean)
		if walker then
			walker:Close()
			walker = nil
		end
		if shown then
			walker = ActionPad.Open("ResultsWalk", ActionPad.Priority.Menu, {
				{
					id = "walk",
					label = "Choose a button",
					pad = D_PAD,
					quiet = true,
					pressed = function()
						local first = shownButtons[1]
						if first and InputKind.Get() == Enum.PreferredInput.Gamepad then
							GuiService.SelectedObject = first.button
						end
					end,
				},
			})
		elseif isChosen() then
			GuiService.SelectedObject = nil
		end
	end

	local shownTiles = {} :: { RoundTally.Tile }
	local shownRun = nil :: RunRules.View?
	local nextLookAt = 0
	local hasStamp = false
	local filled: number? = nil
	-- Whether this round's has been counted up already.
	local hasPlayed = false
	local playing: thread? = nil
	-- Whether this round was one of the run and they were in it, for its disc to jump.
	local hasRun = false

	local function setNumber(tile: Tile, own: RoundTally.Tile, value: number)
		local stat = RoundTally.Get(own.stat)
		tile.number.Text = if stat and stat.inMetres then `{value}m` else tostring(value)
	end

	-- Everything there is, as it is once the counting is over.
	local function settle()
		stamp.Visible = hasStamp
		for index, tile in tiles do
			local own = shownTiles[index]
			tile.frame.Visible = own ~= nil
			if own then
				setNumber(tile, own, own.value)
				tile.best.Visible = own.isBest
			end
		end
	end

	local function stop()
		if playing then
			task.cancel(playing)
			playing = nil
		end
	end

	local function play()
		stamp.Visible = false
		for _, tile in tiles do
			tile.frame.Visible = false
		end
		task.wait(FIRST_SECONDS)
		if hasStamp then
			stamp.Visible = true
			Look.Pop(stamp, 1.9, 0.3)
			Sfx.Play("BodyThump")
			task.wait(STAMP_SECONDS)
		end
		for index, own in shownTiles do
			local tile = tiles[index]
			setNumber(tile, own, 0)
			tile.best.Visible = false
			tile.frame.Visible = true
			Look.Pop(tile.frame, 0.7, 0.2)
			local last = 0
			for step = 1, COUNT_STEPS do
				task.wait(STEP_SECONDS)
				local value = math.round(own.value * step / COUNT_STEPS)
				if value ~= last then
					last = value
					setNumber(tile, own, value)
					Sfx.Play("Click")
				end
			end
			if own.isBest then
				tile.best.Visible = true
				Look.Pop(tile.best, 2.2, 0.3)
				Sfx.Play("Capture", nil, 0.6)
			end
			task.wait(BETWEEN_SECONDS)
		end
		if hasRun then
			pips.Pop()
			Sfx.Play("Capture", nil, 0.6)
		end
		playing = nil
	end

	local function dress(side: RoundTally.Side, accent: Color3, won: boolean, kaijuWon: boolean)
		local style = STYLE[side]
		local isKaiju = side == "Kaiju"
		Look.SetShape(board, style.board)

		band.Visible = not isKaiju
		band.ImageColor3 = if won then C.Yellow else C.Soot
		hazard.Visible = not isKaiju and won
		scratches.Visible = isKaiju or kaijuWon
		scratches.ImageColor3 = if won and isKaiju then C.Yellow else C.Red
		scratches.Size = if isKaiju then UDim2.new(1, -24, 0, 86) else UDim2.new(1, -72, 0, 52)
		title.FontFace = style.loud
		title.TextColor3 = if isKaiju or not won then C.Bone else C.Ink
		title.Rotation = if isKaiju then -2 else 0
		title.Position = UDim2.fromOffset(34, if isKaiju then -4 else 0)
		LocaleFit.SetTextSize(title, if isKaiju then 62 else 46)
		outline.Enabled = isKaiju or not won
		reason.TextColor3 = style.words
		close.TextColor3 = if isKaiju then accent else style.words
		soFar.TextColor3 = if shownRun and shownRun.champion then style.words else style.quiet
		upNext.TextColor3 = if isKaiju then accent else style.words
		nextIcon.ImageColor3 = upNext.TextColor3

		Look.SetShape(stampSkin, style.stamp)
		-- A commander's is a name plate, dark so that it stands out from the rest of it.
		stampSkin.ImageColor3 = if isKaiju then accent else C.Soot
		stampText.FontFace = style.loud
		stampText.TextColor3 = if isKaiju then C.Ink else C.Yellow
		LocaleFit.SetTextSize(stampText, if isKaiju then 44 else 38)

		for index, tile in tiles do
			local own = shownTiles[index]
			Look.SetShape(tile.skin, style.tile)
			tile.skin.ImageColor3 = if own and own.isBest
				then style.bestTileColor
				else style.tileColor
			tile.icon.ImageColor3 = if isKaiju then accent else C.Ink
			tile.number.FontFace = style.loud
			tile.number.TextColor3 = style.words
			tile.label.TextColor3 = style.words
			Look.SetShape(tile.bestSkin, style.best)
			tile.bestSkin.ImageColor3 = style.bestColor
			tile.bestText.TextColor3 = Look.On(style.bestColor)
		end
		for _, star in stars do
			star.icon.ImageColor3 = if isKaiju then accent else C.Ink
			star.caption.TextColor3 = style.quiet
			star.name.TextColor3 = style.words
			star.title.TextColor3 = if isKaiju then accent else C.Slate
		end
		score.FontFace = style.loud
		score.TextColor3 = style.words
		for _, fighter in fighters do
			fighter.name.TextColor3 = style.words
			fighter.title.TextColor3 = style.quiet
			for _, icon in fighter.wins do
				icon.ImageColor3 = if isKaiju then accent else C.Ink
			end
		end
		for _, own in winners do
			own.name.TextColor3 = style.words
			own.count.TextColor3 = style.words
			own.icon.ImageColor3 = if isKaiju then C.Yellow else C.Slate
		end
		for id, made in buttons do
			-- The way out is the quieter one.
			made.skin.Set(style.button, if id == "ToLobby" then C.Bone else C.Yellow)
		end
	end

	-- How the two of them stand. Whoever reads it is on the left.
	local function setDuel(run: RunRules.View?, best: RoundTally.Stars, side: RoundTally.Side)
		local both = if run then run.duel else nil
		duel.Visible = both ~= nil
		if not both then
			return
		end
		local order: { RoundTally.Side } = if side == "Kaiju"
			then { "Kaiju", "Commander" }
			else { "Commander", "Kaiju" }
		local counts = {} :: { number }
		for index, own in order do
			local record = if own == "Kaiju" then both.kaiju else both.commander
			local star = if own == "Kaiju" then best.kaiju else best.commander
			local fighter = fighters[index]
			fighter.name.Text = RunRules.Starred(record.name, record.isChampion)
			fighter.title.Text = if star then star.title else ""
			for place, icon in fighter.wins do
				-- The oldest at the far end, so the last one is always next to the score.
				local on = record.on[#record.on - place + 1]
				icon.Visible = on ~= nil
				if on then
					Look.SetIcon(icon, if on == "Kaiju" then "Kaiju" else "Person")
				end
			end
			counts[index] = record.wins
		end
		score.Text = `{counts[1]} : {counts[2]}`
	end

	local function setWins(run: RunRules.View?)
		local list = if run then run.wins else nil
		winRow.Visible = list ~= nil
		if not list then
			return
		end
		local count = math.min(#list, MOST_PLAYERS)
		local wide = WINS.X / math.max(1, count)
		for index, own in winners do
			local entry = if index <= count then list[index] else nil
			own.frame.Visible = entry ~= nil
			if entry then
				own.frame.Position = UDim2.new(0, (index - 0.5) * wide, 0.5, 0)
				own.frame.Size = UDim2.new(0, math.min(wide - 6, 190), 1, 0)
				own.name.Text = RunRules.Starred(entry.name, entry.isChampion)
				own.count.Text = tostring(entry.wins)
			end
		end
	end

	-- Everything under everything else, as there is more after some rounds than others.
	-- Says how high it all came to.
	local function place(best: RoundTally.Stars): number
		local y = if close.Visible then 128 else 104
		if hasStamp then
			stamp.Position = UDim2.fromOffset(MIDDLE, y + 32)
			y += 74
		end
		local count = #shownTiles
		if count > 0 then
			local left = MIDDLE - (count - 1) * (TILE.X + GAP) / 2
			for index = 1, count do
				tiles[index].frame.Position =
					UDim2.fromOffset(left + (index - 1) * (TILE.X + GAP), y + TILE.Y / 2)
			end
			y += TILE.Y + GAP
		end
		local shownStars = {} :: { Star }
		for index, star in stars do
			local own = if index == 1 then best.kaiju else best.commander
			-- A duel has both of them in it already.
			star.frame.Visible = own ~= nil and not duel.Visible
			if own and star.frame.Visible then
				star.name.Text = own.name
				star.title.Text = own.title
				table.insert(shownStars, star)
			end
		end
		for index, star in shownStars do
			local shift = (index - (#shownStars + 1) / 2) * (STAR.X + GAP)
			star.frame.Position = UDim2.fromOffset(MIDDLE + shift, y + STAR.Y / 2)
		end
		if #shownStars > 0 then
			y += STAR.Y + GAP
		end
		if duel.Visible then
			duel.Position = UDim2.fromOffset(MIDDLE, y + DUEL.Y / 2)
			y += DUEL.Y + GAP
		end
		if winRow.Visible then
			winRow.Position = UDim2.fromOffset(MIDDLE, y + WINS.Y / 2)
			y += WINS.Y + GAP
		end
		if runRow.Visible then
			runRow.Position = UDim2.fromOffset(MIDDLE, y + RUN.Y / 2)
			y += RUN.Y + GAP
		end
		return y
	end

	local function fill(snapshot: Types.RoundSnapshot)
		if filled == snapshot.roundNumber and filled ~= nil then
			return
		end
		filled = snapshot.roundNumber
		stop()
		hasPlayed = false
		local card = snapshot.card
		shownTiles = if card then card.tiles else {}
		hasStamp = card ~= nil
		local kaijuWon = snapshot.winnerTeam == "Kaiju"
		local side: RoundTally.Side = if card
			then card.side
			elseif kaijuWon then "Kaiju"
			else "Commander"
		local run = snapshot.run
		shownRun = run
		setDuel(run, snapshot.stars or {}, side)
		setWins(run)
		runRow.Visible = run ~= nil
		hasRun = card ~= nil and run ~= nil and run.isCounted
		if run then
			pips.Set(run.marks, if side == "Kaiju" then "Ink" else "Plate")
			local won, words, icon = runWords(run)
			soFar.Text = won
			sayNext(words, icon)
		end
		-- Somebody who only watched has no side to change.
		ownSide = if card then side else nil
		otherSide = if side == "Kaiju" then "Commander" else "Kaiju"
		isDuel = duel.Visible
		if card and duel.Visible then
			buttons.SwapSides.SetText("SWAP SIDES")
			chooseButtons({ "SwapSides", "PlayAgain", "ChangeMap", "ToLobby" })
		elseif card and not winRow.Visible then
			buttons.SwapSides.SetText(
				if otherSide == "Kaiju" then "BE THE KAIJU" else "BE A COMMANDER"
			)
			chooseButtons({ "PlayAgain", "SwapSides", "ChangeMap", "ToLobby" })
		else
			chooseButtons({ "PlayAgain", "ChangeMap", "ToLobby" })
		end
		local words, won = headline(snapshot)
		title.Text = words
		-- Each sentence is translated by itself, and they share a line.
		local finish = FinishRules.Words(
			snapshot.finish,
			player.UserId,
			card ~= nil and card.side == "Commander"
		)
		local said = { LocaleFit.Say(finish or snapshot.winReason or "") }
		if snapshot.notice then
			table.insert(said, LocaleFit.Say(snapshot.notice))
		end
		reason.Text = table.concat(said, " ")
		close.Text = howClose(snapshot)
		close.Visible = close.Text ~= ""
		stampText.Text = if card then card.title else ""
		for index, own in shownTiles do
			local stat = RoundTally.Get(own.stat)
			if stat then
				Look.SetIcon(tiles[index].icon, stat.icon)
			end
			tiles[index].label.Text = RoundTally.Label(own.stat, own.value)
		end
		dress(side, KaijuRoster.Get(snapshot.kaijuKind).accent, won, kaijuWon)
		content = place(snapshot.stars or {})
		fit()
		settle()
	end

	return {
		frame = frame,
		Fill = fill,
		SetShown = function(shown: boolean)
			if shown and shownRun and os.clock() >= nextLookAt then
				nextLookAt = os.clock() + NEXT_SECONDS
				local _, words, icon = runWords(shownRun)
				sayNext(words, icon)
			end
			if frame.Visible == shown then
				return
			end
			frame.Visible = shown
			shade.Enabled = shown
			for _, made in buttons do
				-- They would go on listening for their keys.
				made.SetShown(shown and table.find(shownButtons, made) ~= nil)
			end
			walk(shown)
			if not shown then
				stop()
				settle()
			elseif not hasPlayed then
				-- Once for each round, and not again after a look at something else.
				hasPlayed = true
				if player:GetAttribute("ReducedEffects") ~= true then
					playing = task.spawn(play)
				end
			end
		end,
	}
end

return table.freeze(ResultsCard)
