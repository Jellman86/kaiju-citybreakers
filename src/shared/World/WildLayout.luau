--!strict

-- What stands in each wild place, and where. The server makes the parts that can be
-- walked into out of it and every client draws the rest, so both have to agree.
-- Nothing stands in the middle, where the ring is, that is taller than a flower.
local WorldPlan = require(script.Parent.WorldPlan)

export type Piece = {
	prop: string,
	frame: CFrame,
	scale: number,
	-- Whether it has a lit half (`<prop>_Glow`), which shines while the place is awake.
	lit: boolean,
}
-- A cylinder is round about its X axis, as Roblox has it.
export type Solid = { round: boolean, size: Vector3, frame: CFrame }

local WildLayout = {}

local UPRIGHT = CFrame.Angles(0, 0, math.pi / 2)
local GOLDEN = 2.39996
local CORALS = { "CoralBranch", "CoralFan", "CoralBrain", "CoralTube", "CoralTable" }
local LAKE = Vector3.new(1010, 0, 900)

-- Looking from the middle towards the landmark. It stands on the far side for whoever
-- comes from the middle of the map, and at the lake it stands in the water.
function WildLayout.Frame(place: WorldPlan.WildPlace): CFrame
	local center = place.center
	local origin = WorldPlan.RegionAt(center.X).originX
	local towards = if place.id == "MirrorLake"
		then LAKE - center
		else center - Vector3.new(origin, 0, 0)
	return CFrame.lookAlong(center, Vector3.new(towards.X, 0, towards.Z).Unit)
end

-- The same every time, everywhere: a number from 0 to 1 out of a whole one.
local function pick(index: number, salt: number): number
	local value = math.sin(index * 127.1 + salt * 311.7) * 43758.5453
	return value - math.floor(value)
end

-- `count` places spread evenly over a band round the middle, by angle and distance.
local function scatter(
	count: number,
	near: number,
	far: number,
	salt: number,
	place: (index: number, spot: CFrame, distance: number) -> ()
)
	for index = 1, count do
		local share = (index - 0.5 + (pick(index, salt) - 0.5) * 0.8) / count
		local distance = math.sqrt(near * near + (far * far - near * near) * share)
		local angle = index * GOLDEN + salt
		place(
			index,
			CFrame.new(math.sin(angle) * distance, 0, -math.cos(angle) * distance)
				* CFrame.Angles(0, pick(index, salt + 1) * math.pi * 2, 0),
			distance
		)
	end
end

type Build = {
	frame: CFrame,
	pieces: { Piece },
	solids: { Solid },
}

local function add(build: Build, prop: string, at: CFrame, scale: number, lit: boolean)
	table.insert(build.pieces, { prop = prop, frame = build.frame * at, scale = scale, lit = lit })
end

-- `at` is where its foot is.
local function pillar(build: Build, at: CFrame, radius: number, height: number)
	table.insert(build.solids, {
		round = true,
		size = Vector3.new(height, radius * 2, radius * 2),
		frame = build.frame * at * CFrame.new(0, height / 2, 0) * UPRIGHT,
	})
end

local function block(build: Build, at: CFrame, size: Vector3)
	table.insert(build.solids, { round = false, size = size, frame = build.frame * at })
end

local function awayFromLandmark(spot: CFrame, reach: number): boolean
	return (spot.Position - Vector3.new(0, 0, -94)).Magnitude > reach
end

local function whisperingWood(build: Build)
	add(build, "HeartTree", CFrame.new(0, -0.5, -94), 1.3, true)
	pillar(build, CFrame.new(0, 0, -94), 10, 58)
	scatter(22, 12, 104, 3, function(index, spot)
		if awayFromLandmark(spot, 24) then
			add(build, "Flowers", spot, 1.3 + pick(index, 9) * 0.6, true)
		end
	end)
end

local function mirrorLake(build: Build, place: WorldPlan.WildPlace)
	-- On the water, which is level with the sea.
	local water = -place.center.Y + 0.15
	add(build, "GreatLily", CFrame.new(0, water, -112), 1.2, true)
	for index, spot in
		{
			{ -52, -92 },
			{ 58, -88 },
			{ -74, -132 },
			{ 66, -138 },
			{ -20, -168 },
			{ 30, -172 },
		} :: { { number } }
	do
		add(
			build,
			"LilyPads",
			CFrame.new(spot[1], water, spot[2]) * CFrame.Angles(0, index * 1.7, 0),
			1.1 + pick(index, 4) * 0.7,
			true
		)
	end
	scatter(15, 10, 66, 6, function(index, spot)
		add(build, "Flowers", spot, 1.1 + pick(index, 9) * 0.5, true)
	end)
end

local STONES = 9
local function oldStones(build: Build)
	for index = 0, STONES - 1 do
		local around = CFrame.Angles(0, index * math.pi * 2 / STONES, 0) * CFrame.new(0, 0, -88)
		if index == 0 then
			add(build, "StoneGate", around, 1.35, true)
			for _, side in { -1, 1 } do
				block(build, around * CFrame.new(side * 12.2, 17, 0), Vector3.new(9.5, 36, 6.6))
			end
			block(build, around * CFrame.new(0, 39, 0), Vector3.new(39, 7, 8.2))
			continue
		end
		local scale = 0.95 + pick(index, 2) * 0.35
		local at = around
			* CFrame.Angles((pick(index, 5) - 0.5) * 0.16, 0, (pick(index, 7) - 0.5) * 0.14)
		if index == 3 then
			-- One of them came down long ago.
			at = around * CFrame.new(0, 1.4, 14) * CFrame.Angles(math.rad(-86), 0, 0.2)
		end
		add(build, "StandingStone", at, scale, true)
		block(build, at * CFrame.new(0, 11 * scale, 0), Vector3.new(7.6, 25, 4.4) * scale)
	end
	scatter(34, 9, 112, 11, function(index, spot, distance)
		if math.abs(distance - 88) > 9 then
			add(build, "Flowers", spot, 1.2 + pick(index, 9) * 0.6, true)
		end
	end)
end

local ARCH_ROCKS = 11
local function coralGardens(build: Build)
	-- The sea has worn a way through an old head of rock, and everything grows on it.
	for index = 0, ARCH_ROCKS do
		local turn = math.pi * index / ARCH_ROCKS
		local high = math.sin(turn)
		add(
			build,
			"ReefRock",
			CFrame.new(math.cos(turn) * 37, high * 52 - 7, -94 + (pick(index, 13) - 0.5) * 7)
				* CFrame.Angles(0, 0, turn - math.pi / 2)
				* CFrame.Angles(pick(index, 14) * 6, 0, 0),
			(2.3 - high * 0.85) * (0.9 + pick(index, 15) * 0.25),
			false
		)
	end
	for index, spot in
		{
			{ "CoralFan", 1.5, 1.6 },
			{ "CoralTable", 1.18, 1.3 },
			{ "CoralBranch", 1.78, 1.5 },
			{ "CoralTube", 2.12, 1.7 },
			{ "CoralFan", 0.82, 1.3 },
			{ "CoralBranch", 0.62, 1.2 },
			{ "CoralBrain", 2.5, 1.3 },
		} :: { { any } }
	do
		local turn = spot[2]
		add(
			build,
			spot[1],
			CFrame.new(math.cos(turn) * 43, math.sin(turn) * 57 - 7, -94)
				* CFrame.Angles(0, 0, (turn - math.pi / 2) * 0.7)
				* CFrame.Angles(0, index * 1.9, 0),
			spot[3],
			false
		)
	end
	for _, side in { -1, 1 } do
		pillar(build, CFrame.new(side * 34, 0, -94), 13, 26)
	end
	scatter(40, 68, 126, 5, function(index, spot)
		if awayFromLandmark(spot, 46) then
			local size = 1.3 + pick(index, 9) * 1.1
			add(build, CORALS[index % #CORALS + 1], spot, size, false)
		end
	end)
	scatter(13, 10, 58, 8, function(index, spot)
		add(build, "SmallAnemone", spot, 0.8 + pick(index, 9) * 0.6, true)
	end)
end

local function hull(build: Build, at: CFrame, scale: number, from: number, to: number)
	-- The hull lies along the look of its frame, `from` to `to` ahead of its broken end.
	block(
		build,
		at * CFrame.new(0, 7.5 * scale, -(from + to) / 2 * scale),
		Vector3.new(17, 15, to - from) * scale
	)
end

local function sunkenFleet(build: Build)
	local bow = CFrame.new(-66, -3, -88)
		* CFrame.Angles(0, math.rad(62), 0)
		* CFrame.Angles(0, 0, 0.2)
	add(build, "WarshipBow", bow, 1.5, true)
	hull(build, bow, 1.5, 0, 36)
	local stern = CFrame.new(44, -3, -96)
		* CFrame.Angles(0, math.rad(58), 0)
		* CFrame.Angles(0, 0, -0.16)
	add(build, "WarshipStern", stern, 1.5, true)
	hull(build, stern, 1.5, -42, 0)
	block(build, stern * CFrame.new(0, 30, 17), Vector3.new(20, 20, 24))
	-- Another came down on its tail and stands half in the sand.
	local lost = CFrame.new(104, -14, 44)
		* CFrame.Angles(0, math.rad(-150), 0)
		* CFrame.Angles(math.rad(27), 0, 0.12)
	add(build, "WarshipBow", lost, 1.25, true)
	hull(build, lost, 1.25, 0, 40)
	scatter(30, 70, 134, 4, function(index, spot)
		local clear = (spot.Position - Vector3.new(-85, 0, -98)).Magnitude > 40
			and (spot.Position - Vector3.new(66, 0, -84)).Magnitude > 44
			and (spot.Position - Vector3.new(114, 0, 62)).Magnitude > 34
		if clear then
			local kelp = index % 3 ~= 0
			add(
				build,
				if kelp then "KelpTall" else CORALS[index % #CORALS + 1],
				spot,
				1.1 + pick(index, 9) * 0.6,
				false
			)
		end
	end)
	scatter(6, 20, 56, 9, function(index, spot)
		add(build, "ReefRock", spot, 0.4 + pick(index, 9) * 0.2, false)
	end)
end

local function jellyGarden(build: Build)
	for _, giant in
		{ { 0, -94, 1.75 }, { -80, -60, 1.05 }, { 86, -54, 1.2 }, { 100, 34, 0.8 } } :: { { number } }
	do
		local at = CFrame.new(giant[1], 0, giant[2]) * CFrame.Angles(0, giant[1], 0)
		add(build, "GiantAnemone", at, giant[3], true)
		pillar(build, at, 7 * giant[3], 16 * giant[3])
	end
	scatter(34, 12, 122, 7, function(index, spot)
		if awayFromLandmark(spot, 26) then
			add(build, "SmallAnemone", spot, 0.9 + pick(index, 9) * 0.9, true)
		end
	end)
end

-- They have been growing for as long as there has been a moon.
local function crystalGarden(build: Build)
	for index, giant in
		{ { 0, -96, 1.5 }, { -78, -58, 1 }, { 84, -50, 1.15 }, { -104, 34, 0.8 }, { 96, 52, 0.9 } } :: { { number } }
	do
		local at = CFrame.new(giant[1], 0, giant[2]) * CFrame.Angles(0, index * 1.9, 0)
		add(build, "MoonCrystal", at, giant[3], true)
		pillar(build, at, 9 * giant[3], 26 * giant[3])
	end
	scatter(34, 14, 122, 7, function(index, spot)
		if awayFromLandmark(spot, 30) then
			-- Close to the middle they are no taller than a flower.
			local near = spot.Position.Magnitude < 60
			add(
				build,
				"MoonCrystalSmall",
				spot,
				(if near then 0.4 else 0.8) + pick(index, 9) * 0.5,
				true
			)
		end
	end)
end

-- Something came down here long before the first people did.
local function fallenStar(build: Build)
	local ship = CFrame.new(0, -1, -122) * CFrame.Angles(0, 0.5, 0)
	add(build, "FallenShip", ship, 0.95, true)
	pillar(build, ship, 24, 15)
	for step = 0, 15 do
		-- The ring round it, in short straight pieces. It is broken in three places.
		local angle = step * math.pi / 8
		block(
			build,
			ship * CFrame.Angles(0, angle, 0) * CFrame.new(0, 7, -60),
			Vector3.new(21, 15, 24)
		)
	end
	for index = 0, 4 do
		local at = CFrame.Angles(0, math.rad(118 + index * 31), 0) * CFrame.new(0, 0, -92)
		add(build, "AlienPillar", at, 0.9 + pick(index, 3) * 0.3, true)
		block(build, at * CFrame.new(0, 16, 0), Vector3.new(6.4, 34, 5))
	end
	scatter(16, 12, 100, 5, function(index, spot)
		if (spot.Position - ship.Position).Magnitude > 92 then
			add(build, "MoonCrystalSmall", spot, 0.4 + pick(index, 9) * 0.3, true)
		end
	end)
end

-- The first ship of all, the ones that followed it, and what they sent ahead.
local function lostLanders(build: Build)
	for index, ship in
		{
			-- Across, along, scale, turn, and how far it leans.
			{ 0, -96, 2.3, 20, 0 },
			{ -84, -44, 1.3, 75, 0.12 },
			{ 88, -30, 1.45, 140, -0.09 },
			{ -98, 46, 1.05, 200, 0.2 },
			{ 74, 74, 1.15, 255, 0 },
		} :: { { number } }
	do
		local at = CFrame.new(ship[1], if index == 1 then 0 else -0.8 * ship[3], ship[2])
			* CFrame.Angles(0, math.rad(ship[4]), 0)
			* CFrame.Angles(0, 0, ship[5])
		add(build, "OldLander", at, ship[3], true)
		pillar(build, at, 7.6 * ship[3], 15 * ship[3])
	end
	scatter(11, 26, 118, 6, function(index, spot)
		if awayFromLandmark(spot, 40) and spot.Position.Magnitude > 24 then
			add(build, "OldProbe", spot, 0.9 + pick(index, 9) * 0.7, true)
		end
	end)
	scatter(18, 40, 122, 12, function(index, spot)
		if awayFromLandmark(spot, 40) then
			add(build, "MoonBoulder", spot, 0.14 + pick(index, 9) * 0.2, false)
		end
	end)
end

local BUILDERS: { [string]: (build: Build, place: WorldPlan.WildPlace) -> () } = {
	WhisperingWood = whisperingWood,
	MirrorLake = mirrorLake,
	OldStones = oldStones,
	CoralGardens = coralGardens,
	SunkenFleet = sunkenFleet,
	JellyGarden = jellyGarden,
	CrystalGarden = crystalGarden,
	FallenStar = fallenStar,
	LostLanders = lostLanders,
}

local function lay(place: WorldPlan.WildPlace): Build
	local build: Build = { frame = WildLayout.Frame(place), pieces = {}, solids = {} }
	BUILDERS[place.id](build, place)
	return build
end

function WildLayout.Pieces(place: WorldPlan.WildPlace): { Piece }
	return lay(place).pieces
end

function WildLayout.Solids(place: WorldPlan.WildPlace): { Solid }
	return lay(place).solids
end

return table.freeze(WildLayout)
