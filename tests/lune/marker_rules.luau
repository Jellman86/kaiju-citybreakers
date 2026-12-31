--!strict

-- How loud each marker in the world is, and that no two of them ever cover each other
-- (MarkerRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/marker_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local MarkerRules =
	luau.load(fs.readFile("src/shared/MarkerRules.luau"), { debugName = "MarkerRules" })() :: any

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

local VIEW = { width = 1080, height = 810 }
local MOST = 6
local GOAL = MarkerRules.GoalRank

type Marker = { [string]: any }

-- A pin with its name under it, as MarkerLayer measures one on an iPad.
local function marker(id: string, x: number, y: number, more: Marker?): Marker
	local made: Marker = {
		id = id,
		x = x,
		y = y,
		worldX = x * 100,
		worldZ = y * 100,
		rank = 1,
		distance = 500,
		full = false,
		asks = false,
		icon = { left = -17, top = -24, right = 17, bottom = 16 },
		words = { left = -70, top = 17, right = 70, bottom = 35 },
	}
	for key, value in more or {} :: Marker do
		made[key] = value
	end
	return made
end

local function moved(box: any, place: any): any
	return {
		left = box.left + place.x,
		right = box.right + place.x,
		top = box.top + place.y,
		bottom = box.bottom + place.y,
	}
end

local function overlap(a: any, b: any): boolean
	return a.left < b.right and b.left < a.right and a.top < b.bottom and b.top < a.bottom
end

-- Everything that is drawn, as { of = id, box = box }.
local function drawn(markers: { Marker }, places: any): { any }
	local boxes = {}
	for _, one in markers do
		local place = places[one.id]
		if place and place.shown then
			table.insert(boxes, { of = one.id, box = moved(one.icon, place) })
			if place.words then
				table.insert(boxes, { of = one.id, box = moved(one.words, place) })
			end
		end
	end
	return boxes
end

local function assertClear(markers: { Marker }, places: any)
	local boxes = drawn(markers, places)
	for index, first in boxes do
		for other = index + 1, #boxes do
			local second = boxes[other]
			assert(
				first.of == second.of or not overlap(first.box, second.box),
				`{first.of} covers {second.of}`
			)
		end
	end
end

-- Long enough for everything to have slid to where it belongs.
local function settled(markers: { Marker }, taken: { any }?): any
	return MarkerRules.Arrange(markers, taken or {}, VIEW, MOST, 10)
end

test("the goal card's own marker is the loud one, whichever controller draws it", function()
	local Goal = MarkerRules.GoalMarker
	assert(Goal("factory", false) == "Goal")
	assert(Goal("guns", false) == "Goal")
	-- These cards say to follow a marker that somebody else puts up.
	assert(Goal("hunt", false) == "Kaiju")
	assert(Goal("strike", false) == "Kaiju")
	assert(Goal("fight", false) == "Core")
	assert(Goal("wild", false) == "Wild")
	assert(Goal("wild", true) == "Wild")
	assert(Goal("city", true) == "Core")
	assert(Goal("generator", true) == "Core")
	assert(Goal("core", true) == "Core")
	assert(Goal("grow", true) == "Goal")
end)

test("with the guide switched off a kaiju still has one place to go", function()
	assert(MarkerRules.GoalMarker(nil, true) == "Core")
	assert(MarkerRules.GoalMarker(nil, false) == nil)
end)

test("only the goal is loud, and for commanders the kaiju as well", function()
	local Full = MarkerRules.IsFull
	assert(Full("Goal", "Goal", false))
	assert(Full("Kaiju", "Goal", false))
	for _, id in { "Core", "Supplies", "Site1", "Site2", "Wild" } do
		assert(not Full(id, "Goal", false), id)
		assert(not Full(id, "Goal", true), id)
	end
	assert(Full("Core", "Core", true))
	assert(not Full("Site1", nil, false))
	assert(Full(MarkerRules.LastStand, "Core", true), "those who are coming")
end)

test("a quiet marker speaks when it is near, and does not stutter at the edge", function()
	local Near = MarkerRules.IsNear
	local edge = MarkerRules.Near.Commander
	assert(Near(edge - 1, false, false))
	assert(not Near(edge + 1, false, false))
	assert(Near(edge + 1, false, true), "a step back does not take its name away")
	assert(not Near(edge * 1.5, false, true))
	assert(not Near(nil, false, false))
	-- A kaiju is ten times the size, and near is further off for it.
	assert(Near(edge + 30, true, false))
end)

test("a quiet marker speaks when it is looked straight at", function()
	local Look = MarkerRules.IsLookedAt
	assert(Look(0, 810, false))
	assert(Look(60, 810, false))
	assert(not Look(200, 810, false))
	assert(not Look(60, 375, false), "the same angle is fewer points on a phone")
	local edge = MarkerRules.LookShare * 810
	assert(Look(edge + 2, 810, true) and not Look(edge + 2, 810, false))
end)

test("a marker with room for it stays exactly where it wants to be", function()
	local one = marker("Goal", 500, 400, { full = true })
	local place = settled({ one }).Goal
	assert(place.shown and place.words and place.x == 500 and place.y == 400)
end)

test("a quiet marker is only a picture until it is asked", function()
	assert(not settled({ marker("Core", 500, 400) }).Core.words)
	assert(settled({ marker("Core", 500, 400, { asks = true }) }).Core.words)
end)

test("the picture that started this: everything at the left edge of an iPad", function()
	local markers = {
		marker("Kaiju", 108, 300, { rank = 5, full = true }),
		marker("Goal", 108, 330, { rank = GOAL, full = true }),
		marker("Core", 108, 345, { rank = 3, asks = true }),
		marker("Supplies", 108, 350, { rank = 2, asks = true }),
		marker("Site1", 108, 340, { rank = 1, asks = true, distance = 80 }),
		marker("Site2", 108, 341, { rank = 1, asks = true, distance = 90 }),
	}
	local places = settled(markers)
	assertClear(markers, places)
	assert(places.Goal.shown and places.Goal.words)
	assert(places.Goal.y == 330, "the goal is the one that does not make way")
	assert(places.Kaiju.shown and places.Kaiju.words)
end)

test("the less important one loses its words, and both keep their pictures", function()
	local markers = {
		marker("Core", 400, 400, { rank = 3, asks = true }),
		marker("Site1", 460, 400, { rank = 1, asks = true }),
	}
	local places = settled(markers)
	assertClear(markers, places)
	assert(places.Core.shown and places.Core.words)
	assert(places.Site1.shown and not places.Site1.words)
	assert(places.Site1.y == 400)
end)

test("words never cost another marker its picture", function()
	-- The name of the first would lie right over the second.
	local markers = {
		marker("Core", 400, 400, { rank = 3, asks = true }),
		marker("Site1", 440, 424, { rank = 1 }),
	}
	local places = settled(markers)
	assertClear(markers, places)
	assert(places.Site1.shown and not places.Core.words)
end)

test("a quiet one is nudged a little, and fades out rather than wander off", function()
	local near = {
		marker("Core", 400, 400, { rank = 3 }),
		marker("Site1", 402, 405, { rank = 1 }),
	}
	local places = settled(near)
	assertClear(near, places)
	assert(places.Site1.shown and places.Site1.y ~= 405)
	local wall = { { left = 300, right = 500, top = 200, bottom = 600 } }
	assert(not settled({ marker("Site1", 400, 400) }, wall).Site1.shown)
end)

test("the goal comes in from the edge until there is room for it", function()
	local card = { { left = 0, right = 280, top = 0, bottom = 810 } }
	local place = settled({ marker("Goal", 108, 300, { rank = GOAL, full = true }) }, card).Goal
	assert(place.shown and place.words and place.x > 280)
end)

test("a long name is not cut off by the side of the screen", function()
	local words = { left = -130, top = 17, right = 130, bottom = 35 }
	local place = settled({ marker("Goal", 108, 300, { full = true, words = words }) }).Goal
	assert(place.x - 130 >= 0)
	place = settled({ marker("Goal", 972, 300, { full = true, words = words }) }).Goal
	assert(place.x + 130 <= VIEW.width)
end)

test("two markers on one thing are one marker", function()
	local markers = {
		marker("Goal", 400, 400, { rank = GOAL, full = true, worldX = 0, worldZ = 0 }),
		marker("Site1", 400, 520, { worldX = 20, worldZ = 20 }),
	}
	local places = settled(markers)
	assert(places.Goal.shown and not places.Site1.shown)
	-- The kaiju standing on the place you have to go to is still the kaiju.
	markers[2] = marker("Kaiju", 400, 420, { rank = 5, full = true, worldX = 20, worldZ = 20 })
	places = settled(markers)
	assertClear(markers, places)
	assert(places.Goal.shown and places.Kaiju.shown)
end)

test("a small screen has room for fewer, and the least important go first", function()
	local markers = {}
	for index = 1, 6 do
		table.insert(markers, marker(`M{index}`, 100 * index, 300, { rank = index }))
	end
	local places = MarkerRules.Arrange(markers, {}, VIEW, 4, 10)
	assert(places.M6.shown and places.M3.shown)
	assert(not places.M2.shown and not places.M1.shown)
end)

test("a name that was there a moment ago does not flicker", function()
	-- Three points apart: enough to keep a name, not enough to get one.
	local function apart(had: boolean): boolean
		local markers = {
			marker("Core", 400, 400, { rank = 3, asks = true }),
			marker("Site1", 543, 400, { rank = 1, asks = true, hadWords = had }),
		}
		return settled(markers).Site1.words
	end
	assert(apart(true) and not apart(false))
end)

test("whatever moves where, nothing that is drawn covers anything else", function()
	local random = 7
	local function roll(low: number, high: number): number
		random = (random * 16807) % 2147483647
		return low + (high - low) * (random / 2147483647)
	end
	local panels = {
		{ left = 12, right = 270, top = 58, bottom = 130 },
		{ left = 320, right = 760, top = 610, bottom = 810 },
		{ left = 750, right = 1080, top = 480, bottom = 810 },
		{ left = 0, right = 300, top = 580, bottom = 810 },
	}
	local goalSeen, frames = 0, 0
	for _ = 1, 300 do
		local markers = {}
		for index, id in { "Goal", "Kaiju", "Core", "Supplies", "Wild", "Site1", "Site2" } do
			local half = roll(40, 110)
			markers[index] = marker(id, roll(108, 972), roll(104, 580), {
				rank = if index == 1 then GOAL else 8 - index,
				full = index <= 2,
				words = { left = -half, top = 17, right = half, bottom = 35 },
			})
		end
		local speed = roll(0, 900)
		-- A turn of the camera takes them all along, while they slide to their places.
		for _ = 1, 12 do
			for _, one in markers do
				one.x = math.clamp(one.x + speed / 60, 108, 972)
				one.asks = roll(0, 1) > 0.4
			end
			local places = MarkerRules.Arrange(markers, panels, VIEW, MOST, 1 / 60)
			assertClear(markers, places)
			for _, one in markers do
				local place = places[one.id]
				one.shiftX, one.shiftY = place.shiftX, place.shiftY
				one.hadWords = place.words
			end
			frames += 1
			goalSeen += if places.Goal.shown and places.Goal.words then 1 else 0
		end
	end
	assert(goalSeen == frames, `the goal was missing in {frames - goalSeen} of {frames}`)
end)

test("in the first minute of a new commander only the goal has a name", function()
	assert(MarkerRules.IsFull("Goal", "Goal", false, true))
	assert(not MarkerRules.IsFull("Kaiju", "Goal", false, true))
	assert(MarkerRules.IsFull("Kaiju", "Goal", false, false))
end)

print(`MARKER RULES: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
