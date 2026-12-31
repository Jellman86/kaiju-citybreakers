--!strict

-- How large the results card is and where its buttons go, on any screen. It is arithmetic
-- and nothing else, so that it can be tried without a screen (tests/lune/results_layout).
--
-- The buttons are in a row under everything else. Where that would leave them too low for a
-- thumb, on a phone, they stand next to it, two by two. Below it they would push the rest
-- together until nobody could read it. All of it is in the card's own units, before
-- `scale`; only the room and Touch are pixels of the screen.
local ResultsLayout = {}

-- Of everything but the buttons.
ResultsLayout.Width = 760
-- As high as a thumb needs, in pixels.
ResultsLayout.Touch = 44
-- Smaller than this and nobody could read it. Provisional.
ResultsLayout.SmallestScale = 0.5
-- Under the title and what is behind it.
ResultsLayout.Top = 84
ResultsLayout.Edge = 24

local WIDTH, TOUCH = ResultsLayout.Width, ResultsLayout.Touch
local GAP = 10
local ROW = table.freeze({ height = 56, room = 704, most = 4, text = 24, tight = 20 })
-- How long the last button, the one to the lobby, is next to the others.
local SHORT = 0.72
-- With a key on each button they need more room for the same words.
local SIDE = table.freeze({ least = 330, keyed = 430, most = 430, edge = 28, highest = 130 })
-- What a button has beside its words: UiKit.KeyButton, with one key and without.
local BESIDE_KEY, BESIDE = 56, 20
-- The longest English word on any of them is COMMANDER, and how long that is as so many
-- times the size of its letters (tests/lune/results_layout).
local LONGEST_WORD = 5.95
local LARGEST_TEXT = 26

export type Input = {
	-- Of the screen, in pixels.
	across: number,
	down: number,
	-- As large as it would like to be.
	scale: number,
	-- How high everything but the buttons is, down to where a row of them would begin.
	content: number,
	-- How many buttons, and whether each has a key on it.
	count: number,
	hasKeys: boolean,
}
-- By its middle.
export type Spot = { x: number, y: number, width: number, height: number }
export type Layout = {
	scale: number,
	width: number,
	height: number,
	isGrid: boolean,
	buttons: { Spot },
	textSize: number,
}

local function fitScale(input: Input, width: number, height: number): number
	return math.max(
		ResultsLayout.SmallestScale,
		math.min(input.scale, input.across / width, input.down / height)
	)
end

local function row(input: Input, scale: number, tall: number): Layout
	local spots = {} :: { Spot }
	local share = (ROW.room - (input.count - 1) * GAP) / (input.count - 1 + SHORT)
	local at = (WIDTH - ROW.room) / 2
	for index = 1, input.count do
		local wide = math.floor(if index == input.count then share * SHORT else share)
		spots[index] =
			{ x = at + wide / 2, y = input.content + tall / 2, width = wide, height = tall }
		at += wide + GAP
	end
	return {
		scale = scale,
		width = WIDTH,
		height = input.content + tall + ResultsLayout.Edge,
		isGrid = false,
		buttons = spots,
		textSize = if input.count >= ROW.most then ROW.tight else ROW.text,
	}
end

function ResultsLayout.Fit(input: Input): Layout
	local rowScale = fitScale(input, WIDTH, input.content + ROW.height + ResultsLayout.Edge)
	if ROW.height * rowScale >= TOUCH then
		return row(input, rowScale, ROW.height)
	end
	local lines = math.ceil(input.count / 2)
	-- The title, the edge and the gaps are as many units as they are, and each button as
	-- many as make up its pixels.
	local around = ResultsLayout.Top + (lines - 1) * GAP + ResultsLayout.Edge
	local tallest = (input.down - lines * TOUCH) / around
	local scale = fitScale(
		input,
		WIDTH + (if input.hasKeys then SIDE.keyed else SIDE.least),
		input.content + ResultsLayout.Edge
	)
	scale = math.max(ResultsLayout.SmallestScale, math.min(scale, tallest))
	local side = math.min(input.across / scale - WIDTH, SIDE.most)
	if side < SIDE.least then
		-- Held upright, or no screen anybody plays on.
		return row(input, rowScale, TOUCH / rowScale)
	end
	local least = TOUCH / scale
	local height = math.max(input.content + ResultsLayout.Edge, around + lines * least)
	local tall = math.clamp((height - around) / lines, least, math.max(least, SIDE.highest))
	local wide = math.floor((side - SIDE.edge - GAP) / 2)
	local left = WIDTH
	-- In the middle of what is free under the title.
	local used = lines * tall + (lines - 1) * GAP
	local top = ResultsLayout.Top + (height - ResultsLayout.Top - ResultsLayout.Edge - used) / 2
	local spots = {} :: { Spot }
	-- With an odd one the first has a line to itself.
	local place = if input.count % 2 == 1 then 1 else 0
	for index = 1, input.count do
		local y = top + tall / 2
		if index == 1 and place == 1 then
			spots[index] =
				{ x = left + wide + GAP / 2, y = y, width = wide * 2 + GAP, height = tall }
			place = 2
		else
			local line, column = place // 2, place % 2
			spots[index] = {
				x = left + wide / 2 + column * (wide + GAP),
				y = y + line * (tall + GAP),
				width = wide,
				height = tall,
			}
			place += 1
		end
	end
	local words = wide - (if input.hasKeys then BESIDE_KEY else BESIDE)
	return {
		scale = scale,
		width = WIDTH + side,
		height = height,
		isGrid = true,
		buttons = spots,
		-- Two lines of them, as high as Roblox draws a line.
		textSize = math.floor(math.min(LARGEST_TEXT, words / LONGEST_WORD, (tall - 3) / 2.4)),
	}
end

-- Which button is next to each of them on a controller's D-pad: to the left and right, and
-- for a grid the nearest above and below. Nothing where there is none, so that nobody ends
-- up on something behind the card.
export type Ways = { left: number?, right: number?, up: number?, down: number? }
function ResultsLayout.Ways(buttons: { Spot }): { Ways }
	local ways = {} :: { Ways }
	for index, own in buttons do
		local found, nearest = {} :: { [string]: number }, {} :: { [string]: number }
		for other, spot in buttons do
			local x, y = spot.x - own.x, spot.y - own.y
			local isBeside = math.abs(y) < own.height / 2
			local way = if other == index
				then nil
				elseif isBeside then (if x < 0 then "left" else "right")
				elseif y < 0 then "up"
				else "down"
			-- Straight up or down before across.
			local far = math.abs(x) + math.abs(y)
			if way and far < (nearest[way] or math.huge) then
				found[way], nearest[way] = other, far
			end
		end
		ways[index] = { left = found.left, right = found.right, up = found.up, down = found.down }
	end
	return ways
end

return table.freeze(ResultsLayout)
