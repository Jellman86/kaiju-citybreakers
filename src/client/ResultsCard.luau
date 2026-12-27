--!strict

-- What there is to look at once a round is over: who won, the title this player earned,
-- their best numbers one after another, and who was the best of each side. It is made of
-- whatever their side is made of: torn ink for the kaiju, painted steel for a commander,
-- and the winner's for somebody who only watched. By now everybody is back in the lobby
-- and has no side any more, so nothing here can ask Look which one it is.
--
-- The numbers come from the server (TallyService). When the card is up is for whoever owns
-- it to say (HudController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HudScale = require(script.Parent.HudScale)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LocaleFit = require(script.Parent.LocaleFit)
local Look = require(script.Parent.Look)
local RoundTally = require(ReplicatedStorage.Shared.RoundTally)
local Sfx = require(script.Parent.Effects.Sfx)
local Types = require(ReplicatedStorage.Shared.Types)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer
local C, Face = Look.Color, Look.Face

local WIDTH = 680
local MIDDLE = WIDTH / 2
local GAP = 10
local TILE = Vector2.new(150, 118)
local STAR = Vector2.new(312, 38)
-- The clock is all there is above it (RoundHud), and it grows on a television.
local CLOCK_TOP, CLOCK_HEIGHT, CLOCK_FLOOR = 6, 42, 0.64
-- Smaller than this and nobody could read it. Provisional.
local SMALLEST = 0.5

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

local function headline(snapshot: Types.RoundSnapshot): (string, boolean)
	local winner = snapshot.winnerTeam or "None"
	if winner == "None" then
		return "ROUND OVER", true
	end
	local card = snapshot.card
	if card and (card.side == "Kaiju") == (winner == "Kaiju") then
		return "YOU WON!", true
	end
	-- Whoever only watched has not lost anything.
	return if winner == "Kaiju" then "THE KAIJU WON" else "THE COMMANDERS WON", card == nil
end

local function howClose(snapshot: Types.RoundSnapshot): string
	local cores = {} :: { number }
	for _, core in snapshot.coreSnapshots or {} do
		table.insert(
			cores,
			if core.state == "Destroyed" then 0 else core.health / math.max(1, core.maxHealth)
		)
	end
	local health, most = snapshot.kaijuHealth, snapshot.kaijuMaxHealth
	local near = RoundTally.Close(
		snapshot.winnerTeam,
		cores,
		if health and most and most > 0 then health / most else nil
	)
	if not near then
		return ""
	elseif near.kind == "Kaiju" then
		return `The kaiju had {near.left}% of its health left.`
	elseif near.weakest < 100 then
		return `Cities beaten: {near.beaten} of {near.of}. The weakest one left was down to {near.weakest}%.`
	end
	return `Cities beaten: {near.beaten} of {near.of}.`
end

local ResultsCard = {}

-- Any of the three puts the card away: straight into another game, off to pick another map, or
-- back to walking about in the lobby.
export type Ways = { again: () -> (), change: () -> (), lobby: () -> () }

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
	scratches.Position = UDim2.fromOffset(MIDDLE, 38)
	scratches.ZIndex = 2
	local title =
		write(frame, "Title", Face.Shout, 62, UDim2.fromOffset(34, -2), UDim2.new(1, -68, 0, 74))
	local outline = Look.Outline(title, 6)

	local reason =
		write(frame, "Reason", Face.Body, 17, UDim2.fromOffset(28, 76), UDim2.new(1, -56, 0, 24))
	reason.TextWrapped = true
	-- How near it was, which is what somebody who has just lost goes round again for.
	local close =
		write(frame, "Close", Face.Strong, 19, UDim2.fromOffset(28, 100), UDim2.new(1, -56, 0, 26))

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

	local buttons = {} :: { UiKit.KeyButton }
	local function button(
		id: string,
		words: string,
		key: Enum.KeyCode,
		pad: Enum.KeyCode,
		wide: number,
		at: number,
		run: () -> ()
	)
		local made = UiKit.KeyButton(frame, id, words, key, pad, C.Yellow, run)
		made.button.AnchorPoint = Vector2.new(0.5, 1)
		made.button.Position = UDim2.new(0, at, 1, -40)
		made.button.Size = UDim2.fromOffset(wide, 56)
		made.button.TextSize = 24
		made.button.ZIndex = 3
		table.insert(buttons, made)
	end
	-- The same keys as on the card in the lobby (QueueController).
	button(
		"PlayAgain",
		"PLAY AGAIN",
		Enum.KeyCode.Return,
		Enum.KeyCode.ButtonY,
		214,
		135,
		ways.again
	)
	button("ChangeMap", "CHANGE MAP", Enum.KeyCode.C, Enum.KeyCode.ButtonX, 214, 357, ways.change)
	button("ToLobby", "LOBBY", Enum.KeyCode.X, Enum.KeyCode.ButtonB, 170, 557, ways.lobby)
	local footer =
		write(frame, "Footer", Face.Body, 16, UDim2.new(0, 30, 1, -36), UDim2.new(1, -60, 0, 22))
	footer.Text = "Every new round has a surprise."

	-- It has to end above the bottom of a phone, whatever there is to say.
	local function fit()
		local top = CLOCK_TOP + CLOCK_HEIGHT * HudScale.Get(CLOCK_FLOOR) + GAP
		local room = parent.AbsoluteSize - Vector2.new(16, top + 6)
		local size = frame.Size
		scale.Scale = math.max(
			SMALLEST,
			math.min(HudScale.Get(0.7), room.X / size.X.Offset, room.Y / size.Y.Offset)
		)
		frame.Position = UDim2.new(0.5, 0, 0, top)
	end
	HudScale.Bind(frame, fit)
	parent:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)

	local shownTiles = {} :: { RoundTally.Tile }
	local hasStamp = false
	local filled: number? = nil
	-- Whether this round's has been counted up already.
	local hasPlayed = false
	local playing: thread? = nil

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
		scratches.Size = if isKaiju
			then UDim2.fromOffset(WIDTH - 24, 86)
			else UDim2.fromOffset(WIDTH - 72, 52)
		title.FontFace = style.loud
		title.TextColor3 = if isKaiju or not won then C.Bone else C.Ink
		title.Rotation = if isKaiju then -2 else 0
		title.Position = UDim2.fromOffset(34, if isKaiju then -4 else 0)
		LocaleFit.SetTextSize(title, if isKaiju then 62 else 46)
		outline.Enabled = isKaiju or not won
		reason.TextColor3 = style.words
		close.TextColor3 = if isKaiju then accent else style.words
		footer.TextColor3 = style.quiet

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
		for index, made in buttons do
			-- The way out is the quieter one.
			local color = if index == #buttons then C.Bone else C.Yellow
			made.skin.Set(style.button, color)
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
			star.frame.Visible = own ~= nil
			if own then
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
		-- The buttons and the footer.
		return y + 56 + 40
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
		local words, won = headline(snapshot)
		title.Text = words
		-- Each sentence is translated by itself, and they share a line.
		local said = { LocaleFit.Say(snapshot.winReason or "") }
		if snapshot.notice then
			table.insert(said, LocaleFit.Say(snapshot.notice))
		end
		reason.Text = table.concat(said, "  ")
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
		frame.Size = UDim2.fromOffset(WIDTH, place(snapshot.stars or {}))
		fit()
		settle()
	end

	return {
		frame = frame,
		Fill = fill,
		SetShown = function(shown: boolean)
			if frame.Visible == shown then
				return
			end
			frame.Visible = shown
			shade.Enabled = shown
			for _, made in buttons do
				-- They would go on listening for their keys.
				made.SetShown(shown)
			end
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
