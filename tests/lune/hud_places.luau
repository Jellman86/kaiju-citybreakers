--!strict

-- Whether the short messages of a fight (news, RAM SPEED!, STEER!, HANG ON AND SHOOT!,
-- FREE!, a rampage's goal) keep off each other, off the goal card and off what a thumb has
-- to press, on every screen (HudPlaces).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/hud_places.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local HudPlaces = luau.load(fs.readFile("src/client/HudPlaces.luau"), {
	debugName = "HudPlaces",
	environment = { UDim2 = roblox.UDim2 },
})() :: any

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

type Screen = {
	name: string,
	across: number,
	-- Without what Roblox keeps at the top, and with it.
	down: number,
	view: number,
	isTouch: boolean,
	isSofa: boolean?,
}
local SCREENS = {
	{ name = "iPhone SE", across = 667, down = 317, view = 375, isTouch = true },
	{ name = "iPhone 14", across = 750, down = 311, view = 390, isTouch = true },
	{ name = "iPhone Pro Max", across = 838, down = 351, view = 430, isTouch = true },
	{ name = "iPad", across = 1080, down = 752, view = 810, isTouch = true },
	{ name = "laptop", across = 1280, down = 662, view = 720, isTouch = false },
	{
		name = "television",
		across = 1920,
		down = 1022,
		view = 1080,
		isTouch = false,
		isSofa = true,
	},
} :: { Screen }

-- As HudScale does it.
local function scaleOf(screen: Screen, floor: number): number
	return if screen.isSofa then 1.32 else math.clamp(screen.view / 620, floor, 1)
end
local function isCompact(screen: Screen): boolean
	return screen.view < 500
end

type Box = { name: string, left: number, top: number, right: number, bottom: number }
local function box(name: string, left: number, top: number, wide: number, high: number): Box
	return { name = name, left = left, top = top, right = left + wide, bottom = top + high }
end

local function apart(screen: Screen, a: Box, b: Box, slack: number?)
	local room = slack or 0
	local across = math.min(a.right, b.right) - math.max(a.left, b.left)
	local down = math.min(a.bottom, b.bottom) - math.max(a.top, b.top)
	assert(
		across <= room or down <= room,
		`{screen.name}: {a.name} ({a.top}..{a.bottom}) lies on {b.name} ({b.top}..{b.bottom})`
	)
end

-- As wide as the screen: how long the news is depends on the language.
local function notice(screen: Screen, isKaiju: boolean): Box
	local top =
		HudPlaces.NoticeTop(scaleOf(screen, 0.64), screen.isTouch, isCompact(screen), isKaiju)
	local high = HudPlaces.NoticeHeight * scaleOf(screen, HudPlaces.NoticeFloor)
	return box("the news", 0, top, screen.across, high)
end

-- What hangs from the foot of the sights on a phone.
local function foot(screen: Screen, name: string, wide: number, high: number, floor: number): Box
	local scale = scaleOf(screen, floor)
	local at = HudPlaces.Foot
	local middle = screen.across * at.X.Scale + at.X.Offset
	local bottom = screen.down * at.Y.Scale + at.Y.Offset
	return box(name, middle - wide * scale / 2, bottom - high * scale, wide * scale, high * scale)
end

-- GuideController.
local function goal(screen: Screen, isKaiju: boolean): Box
	local scale = scaleOf(screen, 0.74)
	local top = if isKaiju then 14 + math.round(104 * scale) elseif screen.isTouch then 58 else 12
	return box("the goal", 12, top, 356 * scale, 90 * scale)
end

-- HealthPlateController: 126 from the bottom with the fuel on it.
local function health(screen: Screen): Box
	return box("the health plate", 0, screen.down - 126, screen.across, 60)
end

local function flightHint(screen: Screen): Box
	if isCompact(screen) then
		return foot(screen, "STEER!", 410, 58, HudPlaces.FootFloor)
	end
	local scale = scaleOf(screen, HudPlaces.FootFloor)
	local high = 58 * scale
	return box(
		"STEER!",
		(screen.across - 410 * scale) / 2,
		screen.down * 0.68 - high / 2,
		410 * scale,
		high
	)
end

local function ramPlate(screen: Screen): Box
	if isCompact(screen) then
		return foot(screen, "RAM SPEED!", 300, 62, HudPlaces.FootFloor)
	end
	local scale = scaleOf(screen, HudPlaces.FootFloor)
	local top =
		HudPlaces.UnderNotice(notice(screen, false).top, scaleOf(screen, HudPlaces.NoticeFloor))
	return box("RAM SPEED!", (screen.across - 300 * scale) / 2, top, 300 * scale, 62 * scale)
end

test("RAM SPEED! and STEER! keep off the news, the goal and the health", function()
	for _, screen in SCREENS do
		for _, plate in { ramPlate(screen), flightHint(screen) } do
			apart(screen, plate, notice(screen, false))
			apart(screen, plate, goal(screen, false))
			apart(screen, plate, health(screen))
		end
	end
end)

test("STEER! keeps off how far they have flown", function()
	-- DownedController: that ends at 0.4 of the way down, and where they land is below it.
	for _, screen in SCREENS do
		local high = 44 * scaleOf(screen, 0.6)
		local line = box("the distance", 0, 0, screen.across, screen.down * 0.4 + high)
		-- Its letters end before their box does.
		apart(screen, flightHint(screen), line, 4)
	end
end)

test("the cards of a climb keep off the health on a phone", function()
	for _, screen in SCREENS do
		if isCompact(screen) then
			local climb = foot(screen, "HANG ON AND SHOOT!", 330, 74, HudPlaces.FootFloor)
			local free = foot(screen, "FREE!", 400, 86, 0.64)
			for _, card in { climb, free } do
				apart(screen, card, health(screen))
				apart(screen, card, notice(screen, false))
			end
		end
	end
end)

test("a rampage's goal keeps off the goal above it and off ROAR", function()
	for _, screen in SCREENS do
		local scale = scaleOf(screen, 0.74)
		local top = HudPlaces.ChallengeTop(scale, isCompact(screen))
		-- One line of it, which is all a phone shows.
		local card = box("the rampage's goal", 12, top, 356 * scale, 44 * scale)
		apart(screen, card, goal(screen, true), 1)
		if screen.isTouch then
			-- ActionPad, for what is done for show.
			local extent = math.clamp(math.round(screen.down * 0.12), 46, 64)
			local roar = box(
				"ROAR",
				32,
				HudPlaces.AsideMiddle(screen.down, extent) - extent / 2,
				extent,
				extent
			)
			apart(screen, card, roar)
		end
	end
end)

print(`hud_places: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
