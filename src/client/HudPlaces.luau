--!strict

-- Where the short messages of a fight go, and how large, so that none of them lies on
-- another or on something to press (tests/lune/hud_places.luau). Everything is in points
-- of the room below Roblox's own bar.
--
-- `scale` is HudScale.Get for the floor that is given with each.
local HudPlaces = {}

-- The line of news across the top (KaijuIntelController).
HudPlaces.NoticeHeight = 42
HudPlaces.NoticeFloor = 0.8
-- A phone's foot of the sights: above the health plate, and left of the buttons to fight
-- with. What belongs there hangs from its lower edge.
HudPlaces.Foot = UDim2.new(0.5, -35, 1, -126)
HudPlaces.FootFloor = 0.6
local AIR = 8
local PHONE_NOTICE = table.freeze({ kaiju = 120, commander = 78 })

function HudPlaces.NoticeTop(
	scale: number,
	isTouch: boolean,
	isCompact: boolean,
	isKaiju: boolean
): number
	if isCompact then
		-- A phone has the middle of the screen for the aim and nothing else: over it for a
		-- commander, under it for a kaiju, whose camera looks from higher up.
		return if isKaiju then PHONE_NOTICE.kaiju else PHONE_NOTICE.commander
	end
	-- Under the clock, the cities, and how the one that matters is doing.
	return math.round(152 * scale) + (if isTouch then 22 else 0)
end

-- Right under that line, on everything but a phone.
function HudPlaces.UnderNotice(noticeTop: number, noticeScale: number): number
	return noticeTop + math.round(HudPlaces.NoticeHeight * noticeScale) + AIR
end

-- The goal of a rampage, right under the goal line (GuideController). On a phone the
-- button for roaring begins right where it ends.
function HudPlaces.ChallengeTop(scale: number, isCompact: boolean): number
	return 14 + math.round(104 * scale) + math.round(90 * scale) + (if isCompact then 0 else 6)
end

-- The middle of a button that is there for show (ActionPad): between what is told at the
-- top and the stick at the bottom, and never on a phone's one line of that goal.
function HudPlaces.AsideMiddle(down: number, extent: number): number
	return math.round(math.max(down * 0.665, 192 + extent / 2))
end

return table.freeze(HudPlaces)
