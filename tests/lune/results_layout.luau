--!strict

-- Whether the buttons of the results card are large enough for a thumb, on the card and
-- apart from each other on every screen, whether their words fit in every language, and
-- where a controller's D-pad goes from each of them (ResultsLayout).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/results_layout.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local Layout = luau.load(
	fs.readFile("src/client/ResultsLayout.luau"),
	{ debugName = "ResultsLayout" }
)() :: any

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

-- The room there is on each of them, without what Roblox and the phone keep for
-- themselves and without the clock, and how large the card would like to be (HudScale).
local SCREENS = {
	{ name = "small phone", across = 624, down = 253, scale = 0.7, isPhone = true },
	{ name = "iPhone SE", across = 651, down = 268, scale = 0.7, isPhone = true },
	{ name = "iPhone 14", across = 710, down = 262, scale = 0.7, isPhone = true },
	{ name = "iPhone Pro Max", across = 798, down = 301, scale = 0.7, isPhone = true },
	{ name = "iPad mini", across = 1117, down = 622, scale = 1, isPhone = false },
	{ name = "iPad", across = 1008, down = 646, scale = 1, isPhone = false },
	{ name = "laptop", across = 1264, down = 598, scale = 1, isPhone = false },
	{ name = "television", across = 1904, down = 944, scale = 1.32, isPhone = false },
}
-- From a card for somebody who only watched to one with everything on it.
local CONTENTS = { 162, 226, 330, 440, 464 }

type Case = { name: string, screen: any, layout: any, count: number, hasKeys: boolean }
local cases = {} :: { Case }
for _, screen in SCREENS do
	for _, content in CONTENTS do
		for _, hasKeys in { false, true } do
			for count = 3, 4 do
				table.insert(cases, {
					name = `{screen.name}, {content} high, {count} buttons{if hasKeys
						then " with keys"
						else ""}`,
					screen = screen,
					count = count,
					hasKeys = hasKeys,
					layout = Layout.Fit({
						across = screen.across,
						down = screen.down,
						scale = screen.scale,
						content = content,
						count = count,
						hasKeys = hasKeys,
					}),
				})
			end
		end
	end
end

test("the card is on the screen, and large enough to read", function()
	for _, case in cases do
		local own, screen = case.layout, case.screen
		assert(own.scale >= Layout.SmallestScale and own.scale <= screen.scale, case.name)
		assert(own.width * own.scale <= screen.across + 0.5, `{case.name}: too wide`)
		assert(own.height * own.scale <= screen.down + 0.5, `{case.name}: too high`)
	end
end)

test("every button is large enough for a thumb", function()
	for _, case in cases do
		assert(#case.layout.buttons == case.count, case.name)
		for _, spot in case.layout.buttons do
			local high, wide = spot.height * case.layout.scale, spot.width * case.layout.scale
			assert(high >= 43.99, `{case.name}: {high} pixels high`)
			assert(wide >= 64, `{case.name}: {wide} pixels wide`)
		end
	end
end)

test("they are on the card, and not on each other or on anything else", function()
	for _, case in cases do
		local own = case.layout
		for index, spot in own.buttons do
			local left, right = spot.x - spot.width / 2, spot.x + spot.width / 2
			local top, bottom = spot.y - spot.height / 2, spot.y + spot.height / 2
			assert(left >= 0 and right <= own.width - 20, `{case.name}: over the side`)
			assert(bottom <= own.height - 23.9, `{case.name}: over the edge`)
			assert(top >= Layout.Top - 0.01, `{case.name}: over the title`)
			assert(not own.isGrid or left >= Layout.Width - 0.01, `{case.name}: over the numbers`)
			for other = index + 1, #own.buttons do
				local next = own.buttons[other]
				assert(
					math.abs(next.x - spot.x) >= (next.width + spot.width) / 2 + 9
						or math.abs(next.y - spot.y) >= (next.height + spot.height) / 2 + 9,
					`{case.name}: {index} and {other} touch`
				)
			end
		end
	end
end)

test("two by two on a phone, and a row wherever that is high enough", function()
	for _, case in cases do
		if not case.screen.isPhone then
			assert(not case.layout.isGrid, case.name)
		end
	end
	local phone = Layout.Fit({
		across = 651,
		down = 268,
		scale = 0.7,
		content = 440,
		count = 4,
		hasKeys = false,
	})
	assert(phone.isGrid)
	-- Held upright there is no room next to it.
	local upright = Layout.Fit({
		across = 374,
		down = 540,
		scale = 1,
		content = 440,
		count = 4,
		hasKeys = false,
	})
	assert(not upright.isGrid and upright.buttons[1].height * upright.scale >= 43.99)
end)

test("the D-pad reaches every button, and goes back the way it came", function()
	local back = { left = "right", right = "left", up = "down", down = "up" }
	for _, case in cases do
		local ways = Layout.Ways(case.layout.buttons)
		local reached, waiting = { [1] = true }, { 1 }
		while #waiting > 0 do
			local at = table.remove(waiting) :: number
			for _, to in ways[at] do
				if not reached[to] then
					reached[to] = true
					table.insert(waiting, to)
				end
			end
		end
		for index = 1, case.count do
			assert(reached[index], `{case.name}: no way to {index}`)
			for way, to in ways[index] do
				assert(ways[to][back[way]] ~= nil, `{case.name}: no way back from {to}`)
			end
		end
		if case.layout.isGrid and case.count == 4 then
			assert(ways[1].right == 2 and ways[1].down == 3 and ways[4].up == 2)
			assert(ways[4].left == 3 and ways[1].left == nil and ways[1].up == nil)
		end
	end
end)

-- How wide each letter of the buttons' font is (Barlow Black), as a share of its size.
-- Those that are not here are Japanese or Korean, and fill a square.
local LETTERS = {
	A = 0.714,
	B = 0.615,
	C = 0.609,
	D = 0.618,
	E = 0.57,
	F = 0.554,
	G = 0.611,
	H = 0.611,
	I = 0.266,
	J = 0.587,
	K = 0.636,
	L = 0.574,
	M = 0.714,
	N = 0.658,
	O = 0.621,
	P = 0.6,
	R = 0.615,
	S = 0.602,
	T = 0.595,
	U = 0.617,
	V = 0.645,
	W = 0.937,
	Y = 0.651,
	Z = 0.562,
	["Ä"] = 0.714,
	["Ê"] = 0.57,
	["Ó"] = 0.621,
	["Ą"] = 0.714,
	["Ę"] = 0.57,
	["Ğ"] = 0.611,
	["İ"] = 0.266,
	["Ń"] = 0.658,
	["Ş"] = 0.602,
	["Ź"] = 0.562,
	[" "] = 0.2,
} :: { [string]: number }
local LINE = 1.2
-- UiKit.KeyButton: what is beside the words, and that of the key called ENTER.
local BESIDE, BESIDE_KEY, BESIDE_ENTER = 20, 56, 72
local NAMES =
	{ "PLAY AGAIN", "SWAP SIDES", "BE THE KAIJU", "BE A COMMANDER", "CHANGE MAP", "LOBBY" }

local function widthOf(words: string): number
	local width = 0
	for _, code in utf8.codes(words) do
		width += LETTERS[utf8.char(code)] or 1
	end
	return width
end

-- What cannot be broken: words, or single letters where the language has no spaces.
local function pieces(words: string, isUnspaced: boolean): { string }
	if not isUnspaced then
		return string.split(words, " ")
	end
	local list = {}
	for _, code in utf8.codes(words) do
		table.insert(list, utf8.char(code))
	end
	return list
end

local function fits(
	words: { string },
	gap: number,
	size: number,
	wide: number,
	high: number
): boolean
	local lines, at = 1, 0
	for _, word in words do
		local width = widthOf(word) * size
		if width > wide then
			return false
		end
		if at > 0 and at + gap * size + width > wide then
			lines += 1
			at = width
		else
			at += (if at > 0 then gap * size else 0) + width
		end
	end
	return lines * LINE * size <= high
end

-- Of each name in every language, English first. None of them has a comma in it.
local rows = {} :: { [string]: { string } }
for _, line in string.split(fs.readFile("src/localization/strings.csv"), "\n") do
	local fields = string.split((string.gsub(line, "\r$", "")), ",")
	if table.find(NAMES, fields[2]) and not rows[fields[2]] then
		local words = { fields[2] }
		for column = 5, 14 do
			table.insert(words, fields[column])
		end
		rows[fields[2]] = words
	end
end

test("the words on them fit in every language", function()
	local JAPANESE = 10
	for _, case in cases do
		local own = case.layout
		-- As ResultsCard orders them: alone, and with one other player.
		local orders = if case.count == 3
			then { { "PLAY AGAIN", "CHANGE MAP", "LOBBY" } }
			else {
				{ "PLAY AGAIN", "BE THE KAIJU", "CHANGE MAP", "LOBBY" },
				{ "PLAY AGAIN", "BE A COMMANDER", "CHANGE MAP", "LOBBY" },
				{ "SWAP SIDES", "PLAY AGAIN", "CHANGE MAP", "LOBBY" },
			}
		for _, order in orders do
			for index, name in order do
				local spot = own.buttons[index]
				local beside = if not case.hasKeys
					then BESIDE
					elseif name == "PLAY AGAIN" then BESIDE_ENTER
					else BESIDE_KEY
				local words = assert(rows[name], `{name} is not translated`)
				assert(#words == 11)
				for language, said in words do
					local list = pieces(said, language == JAPANESE)
					local gap = if language == JAPANESE then 0 else LETTERS[" "]
					-- English is never made smaller, and the rest no smaller than LocaleFit does.
					local least = if language == 1
						then own.textSize
						else math.floor(own.textSize * 0.55)
					local size = own.textSize
					while
						size > least
						and not fits(list, gap, size, spot.width - beside, spot.height - 3)
					do
						size -= 1
					end
					assert(
						fits(list, gap, size, spot.width - beside, spot.height - 3),
						`{case.name}: {said} is cut off at {size}`
					)
					assert(
						size * own.scale >= 9,
						`{case.name}: {said} is {size * own.scale} pixels`
					)
				end
			end
		end
	end
end)

print(`results_layout: {passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
