--!strict

-- How loud each marker in the world is, and where on the screen it goes.
--
-- A commander used to begin with six names and six distances on top of each other. So
-- only the thing the goal card is about says what it is, and for commanders the kaiju.
-- Everything else is a small picture, which gives its name and distance to whoever is
-- near it or looks straight at it. No name ever covers another, or another's picture.
--
-- Plain numbers in, plain numbers out, so that it can be tested outside Roblox.
-- MarkerLayer draws what this says.
local MarkerRules = {}

export type Box = { left: number, top: number, right: number, bottom: number }

export type Marker = {
	id: string,
	-- Where it wants to be, and what it stands for in the world.
	x: number,
	y: number,
	worldX: number,
	worldZ: number,
	-- Of two that want the same place, the higher one has it.
	rank: number,
	distance: number,
	-- Always says what it is, or only when asked, and whether somebody is asking.
	full: boolean,
	asks: boolean,
	-- How far its picture and its words reach from that point.
	icon: Box,
	words: Box,
	-- How it was drawn the last time; nothing for one that has only just come up.
	shiftX: number?,
	shiftY: number?,
	hadWords: boolean?,
}

export type Place = {
	x: number,
	y: number,
	shiftX: number,
	shiftY: number,
	shown: boolean,
	words: boolean,
}

-- Above everything a controller can ask for.
MarkerRules.GoalRank = 10
-- Where those come from who make the last stand. It is up only while they are on their
-- way, and it is what the kaiju has to know then.
MarkerRules.LastStand = "LastStand"

-- In studs. A kaiju is ten times the size of a commander, but it has a goal, a small goal and a
-- pack to read about already.
MarkerRules.Near = table.freeze({ Commander = 160, Kaiju = 200 })
-- Straight at it is within this share of the height of the screen from the sights.
MarkerRules.LookShare = 0.09
-- Once it has said its name, it takes this much more to make it stop.
local STAY = 1.2

local GAP = 4
-- Room a name needs on either side before it comes up, so that it does not flicker.
local NEW_WORDS_GAP = 10
-- A quiet marker moves out of the way by this many of its own heights at most.
local QUIET_REACH = 1.6
local INWARD_TRIES, INWARD_STEP = 8, 0.06
-- The band of the screen that markers are kept in.
local LOW, HIGH = 0.1, 0.82
local SLIDE_SPEED = 12
-- Two markers for things this close together are about the same thing.
local SAME_PLACE = 45

-- The cards that point at a marker which somebody else puts up. All others have one of
-- their own, or need none.
local POINTS_AT: { [string]: string } = table.freeze({
	hunt = "Kaiju",
	strike = "Kaiju",
	shoot = "Kaiju",
	chase = "Kaiju",
	-- One for each of them: the layer takes the nearest.
	treasure = "Treasure",
	wild = "Wild",
	fight = "Core",
	city = "Core",
	generator = "Core",
	core = "Core",
})

-- Which marker the goal card is about.
function MarkerRules.GoalMarker(step: string?, isKaiju: boolean): string?
	if not step then
		-- The guide is off. A kaiju still wants to know where the next city is.
		return if isKaiju then "Core" else nil
	end
	return POINTS_AT[step] or "Goal"
end

-- In the first minute of a new commander (`isQuiet`) only the goal has a name.
function MarkerRules.IsFull(id: string, goal: string?, isKaiju: boolean, isQuiet: boolean?): boolean
	return id == goal
		or (id == "Kaiju" and not isKaiju and not isQuiet)
		or id == MarkerRules.LastStand
end

function MarkerRules.IsNear(distance: number?, isKaiju: boolean, had: boolean?): boolean
	local near = if isKaiju then MarkerRules.Near.Kaiju else MarkerRules.Near.Commander
	return distance ~= nil and distance < near * (if had then STAY else 1)
end

-- `offAim` is how far it is from the sights, in the same points as the height.
function MarkerRules.IsLookedAt(offAim: number, viewHeight: number, had: boolean?): boolean
	return offAim < viewHeight * MarkerRules.LookShare * (if had then STAY else 1)
end

local function clash(
	boxes: { Box },
	box: Box,
	x: number,
	y: number,
	beside: number,
	above: number
): Box?
	for _, other in boxes do
		if
			x + box.left < other.right + beside
			and x + box.right > other.left - beside
			and y + box.top < other.bottom + above
			and y + box.bottom > other.top - above
		then
			return other
		end
	end
	return nil
end

local function put(boxes: { Box }, box: Box, x: number, y: number)
	table.insert(boxes, {
		left = x + box.left,
		right = x + box.right,
		top = y + box.top,
		bottom = y + box.bottom,
	})
end

local function both(a: Box, b: Box): Box
	return {
		left = math.min(a.left, b.left),
		right = math.max(a.right, b.right),
		top = math.min(a.top, b.top),
		bottom = math.max(a.bottom, b.bottom),
	}
end

-- The nearest free height above or below where it wants to be.
local function findRoom(
	boxes: { Box },
	box: Box,
	x: number,
	y: number,
	low: number,
	high: number,
	reach: number
): number?
	if not clash(boxes, box, x, y, GAP, GAP) then
		return y
	end
	local best: number? = nil
	for _, way in { -1, 1 } do
		local at = y
		for _ = 1, #boxes + 1 do
			local other = clash(boxes, box, x, at, GAP, GAP)
			if not other then
				if at >= low and at <= high and math.abs(at - y) <= reach then
					if not best or math.abs(at - y) < math.abs(best - y) then
						best = at
					end
				end
				break
			end
			at = if way < 0
				then other.top - GAP - box.bottom - 0.5
				else other.bottom + GAP - box.top + 0.5
		end
	end
	return best
end

type Work = { marker: Marker, place: Place, canSpeak: boolean }

-- Where every marker goes and which of them say what they are. `taken` is what they must
-- keep clear of: cards, buttons, the player's own health. `most` is how many there is
-- room for on a screen of this size.
function MarkerRules.Arrange(
	markers: { Marker },
	taken: { Box },
	view: { width: number, height: number },
	most: number,
	dt: number
): { [string]: Place }
	local order = table.clone(markers)
	table.sort(order, function(a, b)
		if a.full ~= b.full then
			return a.full
		elseif a.rank ~= b.rank then
			return a.rank > b.rank
		elseif a.distance ~= b.distance then
			return a.distance < b.distance
		end
		return a.id < b.id
	end)

	-- Where each of them belongs.
	local places = {} :: { [string]: Place }
	local list = {} :: { Work }
	local reserved = table.clone(taken)
	local low, high = view.height * LOW, view.height * HIGH
	for index, marker in order do
		local place: Place =
			{ x = marker.x, y = marker.y, shiftX = 0, shiftY = 0, shown = false, words = false }
		places[marker.id] = place
		if index > most then
			continue
		end
		local isRepeated = false
		if not marker.full then
			for _, other in list do
				local x = other.marker.worldX - marker.worldX
				local z = other.marker.worldZ - marker.worldZ
				isRepeated = isRepeated or x * x + z * z < SAME_PLACE * SAME_PLACE
			end
		end
		if isRepeated then
			continue
		end
		local whole = both(marker.icon, marker.words)
		-- One with something to say stands far enough in for all of it to be read.
		local x = if marker.full or marker.asks
			then math.max(-whole.left, math.min(marker.x, view.width - whole.right))
			else marker.x
		local canSpeak = marker.full
		local y: number? = nil
		if marker.full then
			-- Never left out: it comes in from the edge until there is somewhere for it,
			-- and gives up its words before it gives up its place.
			local inwards = if x < view.width / 2 then 1 else -1
			for _, box in { whole, marker.icon } do
				canSpeak = box == whole
				for step = 0, INWARD_TRIES do
					local tried = x + inwards * step * view.width * INWARD_STEP
					y = findRoom(reserved, box, tried, marker.y, low, high, math.huge)
					if y then
						x = tried
						break
					end
				end
				if y then
					break
				end
			end
		else
			local reach = (marker.icon.bottom - marker.icon.top) * QUIET_REACH
			y = findRoom(reserved, marker.icon, x, marker.y, low, high, reach)
		end
		if not y then
			continue
		end
		put(reserved, if canSpeak then whole else marker.icon, x, y)
		-- It slides there rather than jumping, unless it has only just come up.
		local slide = math.min(1, dt * SLIDE_SPEED)
		local toX, toY = x - marker.x, y - marker.y
		local fromX, fromY = marker.shiftX or toX, marker.shiftY or toY
		place.shiftX = fromX + (toX - fromX) * slide
		place.shiftY = fromY + (toY - fromY) * slide
		place.x, place.y = marker.x + place.shiftX, marker.y + place.shiftY
		place.shown = true
		table.insert(list, { marker = marker, place = place, canSpeak = canSpeak })
	end

	-- What can be drawn while they are still on their way there. The loud ones come
	-- first, then every picture, and only then the names of the quiet ones: a name is
	-- never worth another marker's picture.
	local drawn = {} :: { Box }
	for _, work in list do
		local marker, place = work.marker, work.place
		if clash(drawn, marker.icon, place.x, place.y, 0, 0) then
			place.shown = false
			continue
		end
		if work.canSpeak and not clash(drawn, marker.words, place.x, place.y, 0, 0) then
			place.words = true
			put(drawn, marker.words, place.x, place.y)
		end
		put(drawn, marker.icon, place.x, place.y)
	end
	for _, work in list do
		local marker, place = work.marker, work.place
		local gap = if marker.hadWords then 0 else NEW_WORDS_GAP
		if
			place.shown
			and marker.asks
			and not place.words
			and not clash(taken, marker.words, place.x, place.y, gap, 0)
		then
			-- Its own picture is right above, and does not count.
			local isFree = true
			for _, box in drawn do
				local isOwn = box.left == place.x + marker.icon.left
					and box.top == place.y + marker.icon.top
				if not isOwn and clash({ box }, marker.words, place.x, place.y, gap, 0) then
					isFree = false
					break
				end
			end
			if isFree then
				place.words = true
				put(drawn, marker.words, place.x, place.y)
			end
		end
	end
	return places
end

return table.freeze(MarkerRules)
