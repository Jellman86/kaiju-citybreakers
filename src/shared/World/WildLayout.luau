--!strict

-- What stands in each wild place, and where. The server makes the parts that can be
-- walked into out of it and every client draws the rest, so both have to agree.
-- Nothing stands in the middle, where the ring is, that is taller than a flower.
local FindSolids = require(script.Parent.FindSolids)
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

-- One of the big finds, with everything on it that can be walked into.
local function find(build: Build, prop: string, at: CFrame, scale: number, lit: boolean)
	add(build, prop, at, scale, lit)
	for _, box in FindSolids[prop] do
		block(
			build,
			at * CFrame.new(Vector3.new(box[1], box[2], box[3]) * scale),
			Vector3.new(box[4], box[5], box[6]) * scale
		)
	end
end

local function facing(x: number, y: number, z: number, degrees: number): CFrame
	return CFrame.new(x, y, z) * CFrame.Angles(0, math.rad(degrees), 0)
end

-- Turned to look at the middle, or straight away from it.
local function inwards(x: number, z: number): CFrame
	return CFrame.lookAt(Vector3.new(x, 0, z), Vector3.zero)
end

local function outwards(x: number, z: number): CFrame
	return inwards(x, z) * CFrame.Angles(0, math.pi, 0)
end

-- Something round that can be walked into: how far round and how high, before it is resized.
local function stand(
	build: Build,
	prop: string,
	at: CFrame,
	scale: number,
	lit: boolean,
	radius: number,
	height: number
)
	add(build, prop, at, scale, lit)
	pillar(build, at, radius * scale, height * scale)
end

-- `scatter`, but not where one of these stands: across, along and how far round it.
local function scatterClear(
	count: number,
	near: number,
	far: number,
	salt: number,
	taken: { { number } },
	place: (index: number, spot: CFrame, distance: number) -> ()
)
	scatter(count, near, far, salt, function(index, spot, distance)
		for _, round in taken do
			if (spot.Position - Vector3.new(round[1], 0, round[2])).Magnitude < round[3] then
				return
			end
		end
		place(index, spot, distance)
	end)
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
	for index, clump in
		{
			{ -62, -28, 1.5 },
			{ 66, 18, 1.4 },
			{ -20, -78, 1.1 },
			{ 25, -74, 1.3 },
			{ -88, 32, 1.1 },
			{ 44, 84, 1.2 },
			{ -44, 88, 0.9 },
			{ 92, -52, 1.6 },
		} :: { { number } }
	do
		local at = CFrame.new(clump[1], 0, clump[2]) * CFrame.Angles(0, index * 1.9, 0)
		stand(build, "GlowShrooms", at, clump[3], true, 1.6, 7)
	end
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
	-- Somebody still comes down to the shore to light these.
	for _, lamp in { { -52, -18 }, { 50, 14 }, { -36, 48 } } :: { { number } } do
		stand(build, "CampLantern", inwards(lamp[1], lamp[2]), 1.1, true, 0.8, 11)
	end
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
	for _, side in { -1, 1 } do
		stand(build, "TempleFire", inwards(side * 40, -44), 0.9, true, 3.4, 7)
		stand(build, "TempleFire", inwards(side * 44, 42), 0.9, true, 3.4, 7)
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
	-- He is only resting his legs. The octopus has the helmet.
	stand(build, "OldDiver", inwards(38, 43), 1.5, true, 3.4, 9)
	stand(build, "SeaLantern", inwards(-52, 40), 1, true, 1.2, 16)
	stand(build, "SeaLantern", inwards(-20, -66), 0.9, true, 1.2, 16)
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
	for index = 1, 9 do
		local angle = index * math.pi * 2 / 9 + 0.35
		local at = inwards(math.sin(angle) * 72, -math.cos(angle) * 72)
		if awayFromLandmark(at, 26) then
			stand(build, "SeaLantern", at, 1 + pick(index, 3) * 0.7, true, 1.2, 16)
		end
	end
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
	-- They got out and set up here. One of them left in a hurry.
	add(build, "AlienConsole", outwards(-58, -34), 1.1, true)
	block(build, outwards(-58, -34) * CFrame.new(0, 3, 0), Vector3.new(13, 6, 9))
	stand(build, "AlienSuit", inwards(56, -30), 1.1, false, 3.6, 7)
	for _, lamp in { { -48, 16 }, { 50, 12 }, { -30, -56 }, { 34, -54 } } :: { { number } } do
		stand(build, "AlienLamp", inwards(lamp[1], lamp[2]), 1.1, true, 0.9, 12)
	end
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
	-- Somebody else has been to have a look at them.
	stand(build, "AlienSuit", inwards(-44, 40), 1, false, 3.6, 7)
	stand(build, "AlienLamp", inwards(-58, 30), 1, true, 0.9, 12)
end

-- It broke in two where it came down, and what it was carrying lies between the halves.
local function crashedPlane(build: Build)
	find(build, "PlaneNose", facing(8, 0, -72, -7), 1.15, false)
	find(build, "PlaneTail", facing(-18, 0, 106, 24), 1.15, false)
	for index, crate in
		{ { -42, 26 }, { -62, 20 }, { 44, 40 }, { 52, -22 }, { -40, -38 }, { 14, 60 }, { 70, 30 } } :: { { number } }
	do
		local size = 1 + pick(index, 4) * 0.5
		add(
			build,
			"WorksCrate",
			facing(crate[1], -0.3, crate[2], index * 77)
				* CFrame.Angles((pick(index, 5) - 0.5) * 0.5, 0, 0),
			size,
			false
		)
	end
	-- Where the crew waited to be found.
	local tent = CFrame.lookAt(Vector3.new(-84, 0, 54), Vector3.new(-56, 0, 42))
	add(build, "CampTent", tent, 1.15, false)
	block(build, tent * CFrame.new(0, 3, 4), Vector3.new(16, 6, 6))
	stand(build, "CampFire", inwards(-56, 42), 1.3, true, 2.4, 3)
	for _, lamp in { { -72, 14 }, { 30, -50 }, { 50, 22 } } :: { { number } } do
		stand(build, "CampLantern", inwards(lamp[1], lamp[2]), 1.15, true, 0.8, 11)
	end
	local taken = { { 8, -90, 66 }, { -18, 104, 48 }, { -72, 46, 30 } }
	scatterClear(26, 40, 132, 6, taken, function(index, spot)
		add(build, "Flowers", spot, 1.1 + pick(index, 9) * 0.6, true)
	end)
end

-- It sat down when the war was over, and nobody came to tell it what to do next.
local function oldGuardian(build: Build)
	find(build, "OldGuardian", facing(0, 0, -168, 180), 1, true)
	find(build, "GuardianArm", facing(84, 0, -46, 128), 1, false)
	for index, stone in { { -78, -58, 1 }, { -96, 24, 0.75 }, { 92, 44, 0.85 } } :: { { number } } do
		local at = facing(stone[1], 0, stone[2], index * 65) * CFrame.Angles(0.08, 0, -0.1)
		add(build, "StandingStone", at, stone[3], false)
		block(build, at * CFrame.new(0, 11 * stone[3], 0), Vector3.new(7.6, 25, 4.4) * stone[3])
	end
	-- What drove it rolled out when it sat down, and has not stopped.
	stand(build, "GuardianHeart", inwards(-52, -56), 1.3, true, 5.6, 6)
	for index, clump in
		{
			{ -30, -84, 1.1 },
			{ 44, -84, 1.3 },
			{ 108, -14, 1.4 },
			{ -92, -16, 1.2 },
			{ -98, 62, 1 },
			{ 70, 82, 1.1 },
			{ -58, -96, 1.5 },
		} :: { { number } }
	do
		local at = CFrame.new(clump[1], 0, clump[2]) * CFrame.Angles(0, index * 2.3, 0)
		stand(build, "GlowShrooms", at, clump[3], true, 1.6, 7)
	end
	local taken = { { 0, -150, 92 }, { 84, -46, 48 }, { -52, -56, 16 } }
	scatterClear(36, 40, 150, 4, taken, function(index, spot)
		add(build, "Flowers", spot, 1.2 + pick(index, 9) * 0.6, true)
	end)
end

-- The way into a city that went down before there were any maps.
local function sunkenTemple(build: Build)
	find(build, "SunkenGate", facing(0, 0, -100, 180), 1.1, false)
	find(build, "ColossusHead", facing(-96, 0, -34, 252), 0.9, true)
	find(build, "ColossusHand", facing(92, 0, -40, 118), 1, false)
	-- An avenue up to it: fires between, and what is left of the columns.
	for _, side in { -1, 1 } do
		stand(build, "TempleFire", inwards(side * 34, 30), 1.2, true, 3.4, 7)
		stand(build, "TempleFire", inwards(side * 38, -46), 1.2, true, 3.4, 7)
		stand(build, "TempleStatue", outwards(side * 36, 94), 1.15, true, 5.6, 26)
	end
	stand(build, "TempleColumn", inwards(60, 34), 1, false, 5.2, 42)
	stand(build, "TempleColumn", inwards(-62, 40), 0.85, false, 5.2, 42)
	stand(build, "TempleColumn", inwards(48, -84), 1.1, false, 5.2, 42)
	local fallen = facing(74, 0, 70, 38)
	add(build, "TempleColumnDown", fallen, 1, false)
	block(build, fallen * CFrame.new(0, 5, 0), Vector3.new(47, 11, 11))
	local taken = {
		{ 0, -100, 62 },
		{ -96, -34, 50 },
		{ 92, -40, 40 },
		{ 74, 70, 34 },
		{ 0, 96, 62 },
		{ -62, 40, 14 },
		{ 60, 34, 14 },
	}
	scatterClear(34, 60, 150, 7, taken, function(index, spot)
		local size = 1.1 + pick(index, 9)
		add(
			build,
			if index % 3 == 0 then "KelpTall" else CORALS[index % #CORALS + 1],
			spot,
			size,
			false
		)
	end)
	scatterClear(12, 40, 120, 3, taken, function(index, spot)
		add(build, "SmallAnemone", spot, 0.9 + pick(index, 9) * 0.6, true)
	end)
end

-- Something the size of a train came here to die. The rest of them are smaller.
local function giantBones(build: Build)
	find(build, "WhaleBones", facing(26, 0, -166, 164), 1, false)
	find(build, "WhaleBones", facing(-126, -2, 26, 74), 0.42, false)
	for index = 1, 11 do
		-- They have grown up wherever it lay down.
		local angle = index * GOLDEN
		local at = inwards(math.sin(angle) * (52 + index * 5), -math.cos(angle) * (52 + index * 5))
		if (at.Position - Vector3.new(26, 0, -150)).Magnitude > 62 then
			stand(build, "SeaLantern", at, 0.9 + pick(index, 4) * 0.8, true, 1.2, 16)
		end
	end
	local taken = { { 0, -90, 46 }, { 26, -150, 84 }, { -126, 26, 52 } }
	scatterClear(34, 58, 160, 9, taken, function(index, spot)
		add(
			build,
			if index % 4 == 0 then "ReefRock" else CORALS[index % #CORALS + 1],
			spot,
			if index % 4 == 0 then 0.5 + pick(index, 9) * 0.5 else 1 + pick(index, 9),
			false
		)
	end)
	scatterClear(16, 40, 130, 5, taken, function(index, spot)
		add(build, "SmallAnemone", spot, 0.9 + pick(index, 9) * 0.7, true)
	end)
end

-- What came down here was not made by people. The ring was its hull; the seed was what
-- drove it, and there is room to stand inside.
local function alienWreck(build: Build)
	find(build, "WreckRing", facing(0, 0, -128, 6), 1, true)
	find(build, "WreckHeart", facing(-104, 0, 20, 262), 1, true)
	for index, shard in
		{
			{ 96, -44, 1.1 },
			{ 118, 34, 0.8 },
			{ 74, 92, 0.7 },
			{ -44, 104, 0.9 },
			{ -72, -66, 0.75 },
		} :: { { number } }
	do
		local at = facing(shard[1], -1, shard[2], index * 83)
			* CFrame.Angles((pick(index, 3) - 0.5) * 0.5, 0, 0)
		find(build, "WreckShard", at, shard[3], true)
	end
	-- The crew sleeps on. One pod has been open for some time.
	for index, pod in
		{ { -56, -62 }, { -32, -78 }, { 0, -84 }, { 32, -78 }, { 54, -60 } } :: { { number } }
	do
		local isOpen = index == 4
		stand(
			build,
			if isOpen then "SleeperPodOpen" else "SleeperPod",
			inwards(pod[1], pod[2]),
			1.15,
			true,
			4.8,
			15
		)
	end
	stand(build, "AlienSuit", inwards(58, 28), 1.2, false, 3.6, 7)
	add(build, "AlienConsole", outwards(66, -6), 1.2, true)
	block(build, outwards(66, -6) * CFrame.new(0, 3, 0), Vector3.new(14, 7, 10))
	for _, lamp in { { -44, -18 }, { 46, -26 }, { -50, 52 }, { 34, 62 } } :: { { number } } do
		stand(build, "AlienLamp", inwards(lamp[1], lamp[2]), 1.2, true, 0.9, 12)
	end
	scatterClear(18, 60, 150, 8, { { 0, -128, 60 }, { -104, 20, 48 } }, function(index, spot)
		add(build, "MoonBoulder", spot, 0.12 + pick(index, 9) * 0.22, false)
	end)
end

-- Eggs, by the look of them, and one of them the size of a house.
local function alienNest(build: Build)
	find(build, "WreckPod", facing(0, 1, -92, 180), 3, true)
	for index, egg in
		{
			{ -52, -72, 1.5 },
			{ 56, -66, 1.3 },
			{ -84, -20, 1 },
			{ 82, -8, 1.1 },
			{ -72, 46, 1.2 },
			{ 64, 58, 0.9 },
			{ 8, 88, 1.2 },
			{ 34, -112, 1 },
			{ -34, -122, 1.1 },
		} :: { { number } }
	do
		local at = facing(egg[1], 0, egg[2], pick(index, 6) * 360)
			* CFrame.Angles((pick(index, 2) - 0.5) * 0.4, 0, (pick(index, 8) - 0.5) * 0.4)
		find(build, "WreckPod", at, egg[3], true)
	end
	for index, heap in
		{
			{ -26, -62, 1.3 },
			{ 28, -66, 1.5 },
			{ -52, 14, 1.2 },
			{ 54, 22, 1.4 },
			{ -20, 58, 1.1 },
			{ 22, 114, 1.6 },
			{ -104, -58, 1.8 },
			{ 104, -48, 1.7 },
		} :: { { number } }
	do
		local at = CFrame.new(heap[1], 0, heap[2]) * CFrame.Angles(0, index * 1.7, 0)
		stand(build, "AlienEggs", at, heap[3], true, 4.4, 5)
	end
	-- Whoever is looking after them.
	stand(build, "SleeperPod", inwards(-46, -98), 1.3, true, 4.8, 15)
	stand(build, "SleeperPodOpen", inwards(50, -100), 1.3, true, 4.8, 15)
	for index = 0, 4 do
		local at = CFrame.Angles(0, math.rad(100 + index * 40), 0) * CFrame.new(0, 0, -124)
		add(build, "AlienPillar", at, 0.8 + pick(index, 3) * 0.4, true)
		block(build, at * CFrame.new(0, 16, 0), Vector3.new(6.4, 34, 5))
	end
	scatterClear(16, 40, 128, 13, { { 0, -92, 40 } }, function(index, spot)
		add(build, "MoonCrystalSmall", spot, 0.4 + pick(index, 9) * 0.4, true)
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
	CrashedPlane = crashedPlane,
	OldGuardian = oldGuardian,
	SunkenTemple = sunkenTemple,
	GiantBones = giantBones,
	AlienWreck = alienWreck,
	AlienNest = alienNest,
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
