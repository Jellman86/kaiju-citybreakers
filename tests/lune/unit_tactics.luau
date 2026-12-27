--!strict

-- Standalone Lune test suite for the pure UnitTactics module.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/unit_tactics.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local function loadUnitTactics(): any
	local source = fs.readFile("src/server/World/UnitTactics.luau")
	local env: { [string]: any } = {
		Vector3 = Vector3,
		CFrame = CFrame,
		math = math,
		table = table,
		string = string,
		pairs = pairs,
		ipairs = ipairs,
		next = next,
		type = type,
		typeof = roblox.typeof or type,
		tostring = tostring,
		tonumber = tonumber,
		select = select,
		pcall = pcall,
		xpcall = xpcall,
		error = error,
		assert = assert,
		setmetatable = setmetatable,
		getmetatable = getmetatable,
		rawget = rawget,
		rawset = rawset,
		rawequal = rawequal,
	}
	local fn = luau.load(source, {
		debugName = "UnitTactics",
		environment = env,
	})
	return fn()
end

local UnitTactics = loadUnitTactics()

local passed = 0
local failed = 0

local function isFinite(n: number): boolean
	return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

local function isFiniteVec(v: any): boolean
	return v ~= nil and isFinite(v.X) and isFinite(v.Y) and isFinite(v.Z)
end

local function flatDist(a: any, b: any): number
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function check(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print(`PASS: {name}`)
	else
		failed += 1
		print(`FAIL: {name} -> {tostring(err)}`)
	end
end

-- 1. Squad slot separation & siege tank hanging back
check("squad slots separate tanks and keep siege tank behind", function()
	local kaijuPos = Vector3.new(0, 14, 0)
	local cityAnchor = Vector3.new(0, 14, 420)
	local units = {
		{
			id = "t1",
			position = Vector3.new(-20, 14, 300),
			range = 240,
			isSiege = false,
			shotsFired = 0,
			orderIndex = 1,
		},
		{
			id = "t2",
			position = Vector3.new(0, 14, 310),
			range = 240,
			isSiege = false,
			shotsFired = 0,
			orderIndex = 2,
		},
		{
			id = "t3",
			position = Vector3.new(20, 14, 300),
			range = 240,
			isSiege = false,
			shotsFired = 0,
			orderIndex = 3,
		},
		{
			id = "t4",
			position = Vector3.new(40, 14, 290),
			range = 240,
			isSiege = false,
			shotsFired = 0,
			orderIndex = 4,
		},
		{
			id = "s1",
			position = Vector3.new(0, 14, 340),
			range = 300,
			isSiege = true,
			shotsFired = 0,
			orderIndex = 5,
		},
	}
	local slots = UnitTactics.AssignSquadSlots(kaijuPos, cityAnchor, units, nil)
	local ids = { "t1", "t2", "t3", "t4", "s1" }
	for _, id in ids do
		assert(isFiniteVec(slots[id]), `missing or non-finite slot for {id}`)
	end
	-- All pairs should be well separated (outside single quake clump).
	for i = 1, #ids do
		for j = i + 1, #ids do
			local sep = flatDist(slots[ids[i]], slots[ids[j]])
			assert(sep >= 58, `slots {ids[i]} and {ids[j]} too close: {sep}`)
		end
	end
	-- Siege tank should sit strictly further from the kaiju than the frontline tanks.
	local siegeDist = flatDist(slots.s1, kaijuPos)
	local maxTankDist = 0
	for _, id in { "t1", "t2", "t3", "t4" } do
		local d = flatDist(slots[id], kaijuPos)
		assert(d >= 145 and d <= 230, `tank {id} distance out of band: {d}`)
		if d > maxTankDist then
			maxTankDist = d
		end
	end
	assert(
		siegeDist > maxTankDist + 15,
		`siege tank ({siegeDist}) not behind tanks ({maxTankDist})`
	)
	-- Siege tank should also stay on the city-anchor side (positive Z).
	assert(slots.s1.Z > kaijuPos.Z, `siege tank not on defending side: Z={slots.s1.Z}`)
end)

-- 2. Slot prefers road-reachable LOS candidates and relocates after shots
check("slots prefer road-reachable LOS spots and relocate after shots", function()
	local kaijuPos = Vector3.new(0, 10, 0)
	local anchor = Vector3.new(0, 10, 300)
	local roadGood = Vector3.new(80, 10, 165)
	local roadBlocked = Vector3.new(-80, 10, 165)
	local candidates = {
		{ position = roadBlocked, hasLineOfSight = false, roadReachable = true },
		{ position = roadGood, hasLineOfSight = true, roadReachable = true },
	}
	local units = {
		{
			id = "t1",
			position = Vector3.new(0, 10, 220),
			range = 240,
			isSiege = false,
			shotsFired = 0,
			orderIndex = 1,
		},
	}
	local slots = UnitTactics.AssignSquadSlots(kaijuPos, anchor, units, candidates)
	assert(flatDist(slots.t1, roadGood) < 5, "tank should pick the road-reachable LOS candidate")

	-- Before reaching relocateShots, keeping the same valid slot should stay stable.
	local steady = UnitTactics.AssignSquadSlots(kaijuPos, anchor, {
		{
			id = "t1",
			position = roadGood,
			range = 240,
			isSiege = false,
			currentSlot = roadGood,
			shotsFired = 1,
			orderIndex = 1,
		},
	}, candidates)
	assert(flatDist(steady.t1, roadGood) < 5, "valid slot should remain steady before relocation")

	-- After 3 shots, relocation should trigger and pick a shifted slot.
	assert(
		UnitTactics.ShouldRelocateSlot(roadGood, roadGood, kaijuPos, 240, false, 3, true, 0),
		"should relocate after 3 shots"
	)
	local shifted = UnitTactics.AssignSquadSlots(kaijuPos, anchor, {
		{
			id = "t1",
			position = roadGood,
			range = 240,
			isSiege = false,
			currentSlot = roadGood,
			shotsFired = 3,
			orderIndex = 1,
		},
	}, nil)
	assert(flatDist(shifted.t1, roadGood) >= 40, "relocated slot should move noticeably")
end)

-- 2b. A tank with a clear shot stops and shoots; one that needs a slot takes a near one
check("tanks hold with a clear shot and approach on the near side", function()
	local kaijuPos = Vector3.new(0, 10, 0)
	local inRange = Vector3.new(0, 10, 190)
	assert(UnitTactics.ShouldHoldAndFire(inRange, kaijuPos, 240, false, true, false), "clear shot")
	assert(
		not UnitTactics.ShouldHoldAndFire(inRange, kaijuPos, 240, false, false, true),
		"no shot, no holding"
	)
	local edge = Vector3.new(0, 10, 225)
	assert(
		not UnitTactics.ShouldHoldAndFire(edge, kaijuPos, 240, false, true, false),
		"an arriving tank should close to a comfortable distance"
	)
	assert(
		UnitTactics.ShouldHoldAndFire(edge, kaijuPos, 240, false, true, true),
		"a parked tank should not creep after a small step back"
	)
	-- Whatever side the city is on, the approach side is the one to shoot from.
	for turn = 0, 7 do
		local angle = turn * math.pi / 4
		local from = Vector3.new(math.cos(angle) * 700, 10, math.sin(angle) * 700)
		local slots = UnitTactics.AssignSquadSlots(kaijuPos, Vector3.new(0, 10, 900), {
			{
				id = "t1",
				position = from,
				range = 240,
				isSiege = false,
				shotsFired = 0,
				orderIndex = 1,
			},
		})
		local detour = flatDist(slots.t1, from) - (700 - 180)
		assert(detour < 90, `tank from {turn} drives {detour} studs further than it needs to`)
	end
end)

-- 2c. In a city only the junctions count, and a corner with no view is given up
check("city tanks only take reachable spots and leave blind corners", function()
	local kaijuPos = Vector3.new(0, 10, 0)
	local near = Vector3.new(0, 10, 200)
	local side = Vector3.new(170, 10, 80)
	local candidates = {
		{ position = near, hasLineOfSight = true, roadReachable = true },
		{ position = side, hasLineOfSight = true, roadReachable = true },
	}
	local options = {
		isOpenGround = function(_position: Vector3): boolean
			return false
		end,
	}
	local function slotFor(blind: boolean): Vector3
		return UnitTactics.AssignSquadSlots(kaijuPos, Vector3.new(0, 10, 900), {
			{
				id = "t1",
				position = near,
				range = 240,
				isSiege = false,
				currentSlot = near,
				slotBlind = blind,
				shotsFired = 0,
				orderIndex = 1,
			},
		}, candidates, options).t1
	end
	assert(flatDist(slotFor(false), near) < 1, "stays at a corner it can shoot from")
	assert(flatDist(slotFor(true), side) < 1, "leaves a corner it cannot see from")
end)

-- 3. Tank reverses while facing kaiju when closed on; strike tanks rally briefly then push
check("tank reverses facing kaiju and strike rally never stalls", function()
	local kaijuPos = Vector3.new(0, 10, 0)
	local move = UnitTactics.DecideTankMovement(
		Vector3.new(0, 10, 90),
		Vector3.new(0, 10, 180),
		kaijuPos,
		false,
		false,
		nil
	)
	assert(move.mode == "Reverse", `expected Reverse when kaiju is close, got {move.mode}`)
	assert(move.destination.Z > 90, "reverse destination should move away from kaiju")
	assert(move.faceTarget == kaijuPos, "reversing tank should face the kaiju")

	-- Strike rally waits briefly when an ally is trailing behind, then pushes after maxWait.
	local waitNow, rallyPt = UnitTactics.DecideStrikeRally(
		Vector3.new(0, 10, 360),
		kaijuPos,
		{ Vector3.new(0, 10, 620) },
		10,
		12
	)
	assert(waitNow == true, "lead strike tank should pause briefly for trailing ally")
	assert(isFiniteVec(rallyPt), "rally point must be finite")

	local waitExpired = UnitTactics.DecideStrikeRally(
		Vector3.new(0, 10, 360),
		kaijuPos,
		{ Vector3.new(0, 10, 620) },
		10,
		16
	)
	assert(waitExpired == false, "strike tank must not wait past maxWaitSeconds")
end)

-- 4. Hurt unit withdraws and does NOT flap between states
check(
	"hurt unit withdraws, holds reserve without flapping, returns when core endangered",
	function()
		local cityPos = Vector3.new(0, 10, 800)
		local corePos = Vector3.new(0, 10, 820)
		local kaijuPos = Vector3.new(0, 10, 200)
		local state = "Fighting"
		local changedAt = 0
		local unitPos = Vector3.new(0, 10, 400)
		local transitions = 0

		-- Drop to 25% HP with no free repair and walk back toward city across 30 seconds.
		for step = 1, 60 do
			local now = 10 + step * 0.5
			local dec = UnitTactics.DecidePreservation({
				state = state,
				stateChangedAt = changedAt,
				healthFraction = 0.25,
				unitPos = unitPos,
				cityPos = cityPos,
				corePos = corePos,
				coreHealthFraction = 1.0,
				kaijuPos = kaijuPos,
				range = 240,
				now = now,
			})
			if dec.changed then
				state = dec.state
				changedAt = now
				transitions += 1
			end
			if state == "Retreating" and dec.fallbackGoal then
				local delta = dec.fallbackGoal - unitPos
				if delta.Magnitude > 1 then
					unitPos = unitPos + delta.Unit * math.min(delta.Magnitude, 18)
				end
			end
		end

		assert(state == "HoldingReserve", `expected HoldingReserve at safety, got {state}`)
		assert(
			transitions == 2,
			`expected exactly Fighting->Retreating->HoldingReserve (2), got {transitions}`
		)

		-- Now kaiju threatens the core: wounded unit must return to fight!
		local recall = UnitTactics.DecidePreservation({
			state = state,
			stateChangedAt = changedAt,
			healthFraction = 0.25,
			unitPos = unitPos,
			cityPos = cityPos,
			corePos = corePos,
			coreHealthFraction = 0.45,
			kaijuPos = Vector3.new(0, 10, 620),
			range = 240,
			now = 60,
		})
		assert(recall.state == "Fighting", "wounded unit must return when core is in danger")

		-- Kaiju following closely also forces a retreating unit to turn and fight.
		local pursued = UnitTactics.DecidePreservation({
			state = "Retreating",
			stateChangedAt = 10,
			healthFraction = 0.25,
			unitPos = Vector3.new(0, 10, 500),
			cityPos = cityPos,
			corePos = corePos,
			coreHealthFraction = 1.0,
			kaijuPos = Vector3.new(0, 10, 380),
			range = 240,
			now = 20,
		})
		assert(
			pursued.state == "Fighting",
			"retreating unit must turn and fight if kaiju pursues closely"
		)
	end
)

local function seen(id: string, distance: number, changes: any?): any
	local target = {
		id = id,
		position = Vector3.new(0, 10, distance),
		velocity = Vector3.zero,
		distance = distance,
		health = 30,
		maxHealth = 30,
		incomingDamage = 0,
		isKaiju = false,
		distToCore = 300,
		isYoung = true,
		flies = false,
	}
	for name, value in changes or {} do
		target[name] = value
	end
	return target
end

check("what something is there for comes before the kaiju, for as long as there is any", function()
	local origin = Vector3.new(0, 10, 0)
	local kaiju = seen("kaiju", 60, {
		isKaiju = true,
		isYoung = false,
		health = 6000,
		maxHealth = 6000,
		distToCore = 20,
	})
	local runner = seen("runner", 200)
	local flier = seen("flier", 205, { flies = true })
	local field = { kaiju, runner, flier }
	local function pick(first: any, targets: any): string?
		return (UnitTactics.SelectTurretTarget(origin, 210, 0, "kaiju", targets, { first = first }))
	end
	assert(pick(nil, field) == "kaiju", "without a taste of its own it takes the kaiju")
	assert(pick("Pack", field) ~= "kaiju", "a minigun leaves the kaiju for its pack")
	assert(pick("Pack", { kaiju, flier }) == "flier", "those that fly are of the pack too")
	assert(pick("Fliers", field) == "flier", "a rocket goes past the runner for the flier")
	assert(pick("Fliers", { kaiju, runner }) == "kaiju", "with none flying it is as before")
	assert(pick("Pack", { kaiju, seen("far", 260) }) == "kaiju", "out of range does not count")
	assert(
		pick("Pack", { kaiju, seen("doomed", 100, { incomingDamage = 30 }) }) == "kaiju",
		"nor does what enough is on its way to"
	)
	assert(
		pick("Pack", { kaiju, seen("robot", 100, { isYoung = false }) }) == "kaiju",
		"a stray robot is nobody's pack"
	)
	local gunship = UnitTactics.SelectVehicleTarget(
		origin,
		210,
		700,
		"kaiju",
		{},
		field,
		{ first = "Fliers" }
	)
	assert(gunship == "flier", `a gunship took {tostring(gunship)}`)
end)

check("a salvo is shared out and none of it is wasted", function()
	local function count(orders: { string }, id: string): number
		local many = 0
		for _, order in orders do
			many += if order == id then 1 else 0
		end
		return many
	end
	local two = { { id = "a", health = 30 }, { id = "b", health = 50 } }
	local silo = UnitTactics.ShareSalvo(6, 69, two, "kaiju")
	assert(#silo == 6 and count(silo, "a") == 1 and count(silo, "b") == 1, "one each is enough")
	assert(count(silo, "kaiju") == 4, "and the kaiju has the rest")
	local tough = UnitTactics.ShareSalvo(6, 69, { { id = "a", health = 90 } }, "kaiju")
	assert(count(tough, "a") == 2, "a tough one takes two")
	local small = UnitTactics.ShareSalvo(2, 37, { two[1], two[2], two[1] }, "kaiju")
	assert(#small == 2 and count(small, "kaiju") == 0, "never more than there are")
	local alone = UnitTactics.ShareSalvo(6, 69, two, nil)
	assert(#alone == 6 and count(alone, "a") == 3 and count(alone, "b") == 3, "with no kaiju")
	assert(#UnitTactics.ShareSalvo(4, 40, {}, nil) == 0, "nobody at all")
end)

-- 5. Target choice prefers threats, focuses fire, and avoids overkill
check("target choice prefers threats, focuses squad fire and avoids overkill", function()
	local origin = Vector3.new(0, 10, 0)
	local targets = {
		{
			id = "rogue_dying",
			position = Vector3.new(0, 10, 80),
			velocity = Vector3.zero,
			distance = 80,
			health = 35,
			maxHealth = 280,
			incomingDamage = 75, -- already doomed by in-flight shell
			isKaiju = false,
			distToCore = 400,
		},
		{
			id = "rogue_healthy",
			position = Vector3.new(0, 10, 120),
			velocity = Vector3.zero,
			distance = 120,
			health = 200,
			maxHealth = 280,
			incomingDamage = 0,
			isKaiju = false,
			distToCore = 400,
		},
	}
	local chosenTurret = UnitTactics.SelectTurretTarget(origin, 280, 90, "", targets)
	assert(
		chosenTurret == "rogue_healthy",
		`turret should avoid overkill, got {tostring(chosenTurret)}`
	)

	-- Kaiju threatening core beats a closer rogue.
	local mixed = {
		{
			id = "rogue_1",
			position = Vector3.new(0, 10, 110),
			velocity = Vector3.new(18, 0, 0),
			distance = 110,
			health = 200,
			maxHealth = 280,
			incomingDamage = 0,
			isKaiju = false,
			distToCore = 500,
		},
		{
			id = "kaiju_1",
			position = Vector3.new(0, 10, 190),
			velocity = Vector3.new(25, 0, 0),
			distance = 190,
			health = 1800,
			maxHealth = 2400,
			incomingDamage = 0,
			isKaiju = true,
			distToCore = 150,
		},
	}
	local priority = UnitTactics.SelectTurretTarget(origin, 280, 190, "", mixed)
	assert(priority == "kaiju_1", `should prioritise kaiju near core, got {tostring(priority)}`)

	-- Squad focus fire draws units onto the same target.
	local pair = {
		{
			id = "enemy_a",
			position = Vector3.new(0, 10, 130),
			velocity = Vector3.zero,
			distance = 130,
			health = 240,
			maxHealth = 280,
			incomingDamage = 0,
			isKaiju = false,
			distToCore = 300,
		},
		{
			id = "enemy_b",
			position = Vector3.new(0, 10, 140),
			velocity = Vector3.zero,
			distance = 140,
			health = 240,
			maxHealth = 280,
			incomingDamage = 0,
			isKaiju = false,
			distToCore = 300,
		},
	}
	local focused = UnitTactics.SelectVehicleTarget(origin, 240, 150, "", { enemy_b = 3 }, pair)
	assert(
		focused == "enemy_b",
		`squad focus should concentrate on enemy_b, got {tostring(focused)}`
	)
end)

-- 6. Lead prediction hits a steadily moving target accurately
check("lead prediction hits a steadily moving target", function()
	local origin = Vector3.new(0, 15, 0)
	local targetPos = Vector3.new(210, 15, 0)
	local targetVel = Vector3.new(0, 0, 42)
	local speed = 190 -- Cannon shell speed
	local aimPos, leadTime = UnitTactics.PredictIntercept(origin, targetPos, targetVel, speed, 3.0)
	assert(leadTime > 0.8 and leadTime < 1.5, `unexpected leadTime {leadTime}`)
	local dir = (aimPos - origin).Unit
	local shellAtT = origin + dir * (speed * leadTime)
	local targetAtT = targetPos + targetVel * leadTime
	local missError = (shellAtT - targetAtT).Magnitude
	assert(missError < 0.05, `shell missed steady target by {missError} studs`)

	-- Slow rocket also solves exact intercept within lead cap.
	local rocketAim, rocketT = UnitTactics.PredictIntercept(
		origin,
		Vector3.new(160, 15, 0),
		Vector3.new(0, 0, 30),
		90,
		2.4
	)
	local rDir = (rocketAim - origin).Unit
	local rMiss = (
		origin
		+ rDir * (90 * rocketT)
		- (Vector3.new(160, 15, 0) + Vector3.new(0, 0, 30) * rocketT)
	).Magnitude
	assert(rMiss < 0.05, `rocket missed steady target by {rMiss} studs`)
end)

-- 7. Scouts follow heading and split search goals
check("scouts follow kaiju heading and split across distinct search goals", function()
	local lastSeen = Vector3.new(0, 20, 0)
	local headingVel = Vector3.new(0, 0, -40) -- heading north (-Z)
	local settlements = {
		{ id = "NorthCity", position = Vector3.new(0, 20, -600), isCity = true, isStanding = true },
		{
			id = "NorthTown",
			position = Vector3.new(140, 20, -420),
			isCity = false,
			isStanding = true,
		},
		{ id = "SouthCity", position = Vector3.new(0, 20, 600), isCity = true, isStanding = true },
		{ id = "EastTown", position = Vector3.new(500, 20, 0), isCity = false, isStanding = true },
	}
	-- Mark initial trail point checked so scouts pick settlements.
	local visited = { __last_heading__ = 100 }
	local goal1, id1 = UnitTactics.ChooseScoutSearchGoal(
		Vector3.new(0, 100, 100),
		lastSeen,
		headingVel,
		10,
		settlements,
		{},
		visited,
		105
	)
	assert(
		id1 == "NorthCity" or id1 == "NorthTown",
		`scout 1 should search ahead on heading, got {tostring(id1)}`
	)

	local goal2, id2 = UnitTactics.ChooseScoutSearchGoal(
		Vector3.new(10, 100, 100),
		lastSeen,
		headingVel,
		10,
		settlements,
		{ goal1 },
		visited,
		105
	)
	assert(id2 ~= id1, `scout 2 should split from scout 1, both picked {tostring(id1)}`)
	assert(flatDist(goal1, goal2) > 150, "scouts must search well separated locations")

	-- Hurt scout pulls further out and climbs higher.
	local calm = UnitTactics.ComputeScoutOrbit(480, 1, 2, false, 105)
	local hurt = UnitTactics.ComputeScoutOrbit(480, 1, 2, true, 105)
	assert(hurt.radius > calm.radius + 40, "hurt scout should orbit further out")
	assert(hurt.clearance > calm.clearance + 20, "hurt scout should climb higher")
end)

-- 8. Fair dodging: happens after 0.4..0.8s delay and NOT always
check("dodging triggers after delay, fails sometimes, and scatters/climbs sensibly", function()
	local quake = {
		id = 1,
		kind = "Quake",
		origin = Vector3.new(0, 10, 0),
		direction = Vector3.new(0, 0, -1),
		radius = 104,
		range = 104,
		startedAt = 10.0,
		endsAt = 11.2,
	}
	local blankMemory = {
		threatId = 0,
		willReact = false,
		reactAt = 0,
		dodgeUntil = 0,
		dodgeGoal = nil,
		climbBoost = 0,
	}

	-- Before minimum delay (0.4s): never dodges.
	local earlyDodge, _, _, mem1 = UnitTactics.EvaluateDodge(
		Vector3.new(60, 10, 0),
		"Tank",
		false,
		quake,
		blankMemory,
		10.25,
		0.9, -- will react
		0.5, -- 0.6s delay
		0.5
	)
	assert(earlyDodge == false, "unit must not dodge before human reaction delay")

	-- After delay (10.65s): tank scatters radially outward from quake.
	local lateDodge, dodgeGoal, _, _ = UnitTactics.EvaluateDodge(
		Vector3.new(60, 10, 0),
		"Tank",
		false,
		quake,
		mem1,
		10.65,
		0.9,
		0.5,
		0.5
	)
	assert(lateDodge == true and dodgeGoal ~= nil, "reacting tank should dodge quake after delay")
	assert(dodgeGoal.X > 60, "tank should scatter outward away from quake origin")

	-- Failure rate: across 200 evenly spaced failRolls, roughly 28% must NOT dodge.
	local dodgedCount = 0
	for i = 1, 200 do
		local roll = (i - 0.5) / 200
		local _, _, _, m = UnitTactics.EvaluateDodge(
			Vector3.new(60, 10, 0),
			"Tank",
			false,
			quake,
			blankMemory,
			10.1,
			roll,
			0.2,
			0.5
		)
		local did = UnitTactics.EvaluateDodge(
			Vector3.new(60, 10, 0),
			"Tank",
			false,
			quake,
			m,
			10.85,
			roll,
			0.2,
			0.5
		)
		if did then
			dodgedCount += 1
		end
	end
	assert(
		dodgedCount >= 120 and dodgedCount <= 160,
		`expected ~72% dodge rate, got {dodgedCount}/200`
	)

	-- Gunship dodging a Beam slides sideways and climbs.
	local beam = {
		id = 2,
		kind = "Beam",
		origin = Vector3.new(0, 20, 0),
		direction = Vector3.new(0, 0, -1),
		radius = 13,
		range = 480,
		startedAt = 20.0,
		endsAt = 24.0,
	}
	local _, _, _, bm = UnitTactics.EvaluateDodge(
		Vector3.new(8, 55, -180),
		"Gunship",
		true,
		beam,
		blankMemory,
		20.1,
		0.8,
		0.25,
		0.7
	)
	local airDodge, airGoal, airClimb = UnitTactics.EvaluateDodge(
		Vector3.new(8, 55, -180),
		"Gunship",
		true,
		beam,
		bm,
		20.6,
		0.8,
		0.25,
		0.7
	)
	assert(airDodge == true and airGoal ~= nil, "gunship should break off from beam")
	assert(airClimb > 15, `gunship should climb when dodging beam, got {airClimb}`)
	assert(math.abs(airGoal.X) > 30, "gunship should slide sideways out of beam corridor")
end)

-- 9. Gunship attack passes vary direction and height and break away
check("gunship flies varied attack passes and breaks away", function()
	local state = {
		phase = "Approach",
		phaseStartedAt = 0,
		passAngle = 0,
		passClearance = 48,
		passIndex = 0,
		side = 1,
	}
	local seenPhases: { [string]: boolean } = {}
	local initialAngle: number? = nil
	local angleChanged = false
	local unitPos = Vector3.new(200, 60, 0)
	local targetPos = Vector3.new(0, 15, 0)
	for step = 1, 60 do
		local now = step * 0.4
		local plan, nextState = UnitTactics.StepGunshipPass(
			unitPos,
			targetPos,
			210,
			1,
			state,
			now,
			(step % 7) / 7,
			(step % 5) / 5
		)
		state = nextState
		seenPhases[state.phase] = true
		if initialAngle == nil then
			initialAngle = state.passAngle
		elseif math.abs(state.passAngle - (initialAngle :: number)) > 0.5 then
			angleChanged = true
		end
		-- Advance toward waypoint.
		local delta = plan.goal - unitPos
		if delta.Magnitude > 1 then
			unitPos = unitPos + delta.Unit * math.min(delta.Magnitude, 22)
		end
	end
	assert(
		seenPhases.Approach and seenPhases.AttackPass and seenPhases.BreakAway,
		"gunship must cycle through Approach, AttackPass and BreakAway"
	)
	assert(angleChanged, "gunship must vary its pass heading between passes")
end)

-- 10. AI city buying fits the situation and reinforces neighbours with a home guard
check("AI city buys situationally and reinforces neighbours while keeping a home guard", function()
	local limits = { Scout = 2, Tank = 6, Gunship = 3, SiegeTank = 1 }
	-- Unseen kaiju -> Scout first.
	local unseen = UnitTactics.DecideAiFactoryBuild({
		tier = 1,
		totalUnits = 0,
		capacity = 2,
		counts = { Scout = 0, Tank = 0, Gunship = 0, SiegeTank = 0 },
		limits = limits,
		kaijuSpotted = false,
		kaijuDistToCity = 1500,
		kaijuDistToCore = 1500,
		kaijuSpeed = 20,
		anyCoreUnderAttack = false,
		ownCoreHealthFraction = 1,
		secondsToNextTier = 90,
	})
	assert(unseen == "Scout", `expected Scout when kaiju unseen, got {unseen}`)

	-- Fast kaiju at tier 2 -> Gunship to slow it.
	local fast = UnitTactics.DecideAiFactoryBuild({
		tier = 2,
		totalUnits = 1,
		capacity = 3,
		counts = { Scout = 1, Tank = 0, Gunship = 0, SiegeTank = 0 },
		limits = limits,
		kaijuSpotted = true,
		kaijuDistToCity = 900,
		kaijuDistToCore = 950,
		kaijuSpeed = 48,
		anyCoreUnderAttack = false,
		ownCoreHealthFraction = 1,
		secondsToNextTier = 60,
	})
	assert(fast == "Gunship", `expected Gunship against fast kaiju, got {fast}`)

	-- Kaiju at core at tier 2 just before tier 3 with 1 slot left -> Save for SiegeTank.
	local saving = UnitTactics.DecideAiFactoryBuild({
		tier = 2,
		totalUnits = 2,
		capacity = 3,
		counts = { Scout = 0, Tank = 2, Gunship = 0, SiegeTank = 0 },
		limits = limits,
		kaijuSpotted = true,
		kaijuDistToCity = 250,
		kaijuDistToCore = 200,
		kaijuSpeed = 25,
		anyCoreUnderAttack = true,
		ownCoreHealthFraction = 0.7,
		secondsToNextTier = 12,
	})
	assert(saving == "Save", `expected Save when tier 3 is close and core threatened, got {saving}`)

	-- Kaiju at core at tier 3 -> SiegeTank.
	local siege = UnitTactics.DecideAiFactoryBuild({
		tier = 3,
		totalUnits = 2,
		capacity = 4,
		counts = { Scout = 0, Tank = 2, Gunship = 0, SiegeTank = 0 },
		limits = limits,
		kaijuSpotted = true,
		kaijuDistToCity = 250,
		kaijuDistToCore = 200,
		kaijuSpeed = 25,
		anyCoreUnderAttack = true,
		ownCoreHealthFraction = 0.7,
		secondsToNextTier = 0,
	})
	assert(siege == "SiegeTank", `expected SiegeTank at tier 3 when core threatened, got {siege}`)

	-- Cross-city reinforcement keeps a home guard and sends surplus.
	local cities = {
		{
			cityId = "CityA",
			center = Vector3.new(-1500, 15, 0),
			radius = 450,
			coreHealthFraction = 1,
			standing = true,
		},
		{
			cityId = "CityB",
			center = Vector3.new(1500, 15, 0),
			radius = 450,
			coreHealthFraction = 0.65,
			standing = true,
		},
	}
	local targetCity, sent = UnitTactics.DecideAiCityReinforcement(
		"CityA",
		cities,
		Vector3.new(1350, 15, 0),
		true,
		{ "u1", "u2", "u3" },
		1
	)
	assert(targetCity == "CityB", `expected CityA to reinforce CityB, got {tostring(targetCity)}`)
	assert(not sent.u1, "u1 must remain as home guard")
	assert(sent.u2 and sent.u3, "surplus units should reinforce threatened neighbour")

	-- Help from elsewhere is limited: a city must not empty itself for another.
	local _, few = UnitTactics.DecideAiCityReinforcement(
		"CityA",
		cities,
		Vector3.new(1350, 15, 0),
		true,
		{ "u1", "u2", "u3", "u4" },
		1,
		nil,
		2
	)
	assert(few.u3 and few.u4 and not few.u1 and not few.u2, "two and no more, the last first")
	local _, none = UnitTactics.DecideAiCityReinforcement(
		"CityA",
		cities,
		Vector3.new(1350, 15, 0),
		true,
		{ "u1", "u2" },
		1,
		nil,
		0
	)
	assert(next(none) == nil, "nobody left to send")
end)

-- 11. Rogue robot flanks, checks LOS, searches along heading, and backs off
check("rogue robot checks LOS, flanks, backs off and sweeps search points", function()
	-- Blocked LOS in attack range -> Chase instead of attacking through a wall.
	local blocked = UnitTactics.DecideRogueAction({
		position = Vector3.new(0, 10, 0),
		healthFraction = 1,
		enraged = false,
		flankSide = 1,
		flankSwitchAt = 20,
		nextAttackReadyAt = 0,
		backoffUntil = 0,
		attackRange = 24,
		lungeRange = 58,
		targetPos = Vector3.new(0, 10, 20),
		hasLineOfSight = false,
		distance = 20,
		lastKnownPos = Vector3.new(0, 10, 20),
		lastKnownVel = Vector3.zero,
		searchStep = 0,
		now = 10,
		jitterRoll = 0.5,
	})
	assert(blocked.action == "Chase", `rogue must not attack through wall, got {blocked.action}`)

	-- Backoff window -> Backoff away from target.
	local backoff = UnitTactics.DecideRogueAction({
		position = Vector3.new(0, 10, 0),
		healthFraction = 0.25,
		enraged = true,
		flankSide = 1,
		flankSwitchAt = 20,
		nextAttackReadyAt = 0,
		backoffUntil = 12,
		attackRange = 24,
		lungeRange = 58,
		targetPos = Vector3.new(0, 10, 20),
		hasLineOfSight = true,
		distance = 20,
		lastKnownPos = Vector3.new(0, 10, 20),
		lastKnownVel = Vector3.zero,
		searchStep = 0,
		now = 10,
		jitterRoll = 0.5,
	})
	assert(
		backoff.action == "Backoff" and backoff.moveGoal.Z < 0,
		"rogue should back away during backoff"
	)

	-- Lost target -> searches along lastKnownVel before returning to patrol.
	local search1 = UnitTactics.DecideRogueAction({
		position = Vector3.new(0, 10, 20),
		healthFraction = 1,
		enraged = false,
		flankSide = 1,
		flankSwitchAt = 20,
		nextAttackReadyAt = 0,
		backoffUntil = 0,
		attackRange = 24,
		lungeRange = 58,
		targetPos = nil,
		hasLineOfSight = false,
		distance = nil,
		lastKnownPos = Vector3.new(0, 10, 20),
		lastKnownVel = Vector3.new(20, 0, 0),
		searchStep = 0,
		now = 10,
		jitterRoll = 0.5,
	})
	assert(
		search1.action == "Search" and search1.nextSearchStep == 1,
		"rogue should advance search sweep after checking last known spot"
	)
end)

-- 12. 400 randomised fuzz runs asserting zero errors and zero NaN/inf
check("400 randomised fuzz runs produce no errors or NaN", function()
	local seed = 424242
	local function rand(): number
		seed = (seed * 1664525 + 1013904223) % 4294967296
		return seed / 4294967296
	end
	local function randRange(lo: number, hi: number): number
		return lo + (hi - lo) * rand()
	end
	local function randVec(scale: number): any
		return Vector3.new(randRange(-scale, scale), randRange(-20, 120), randRange(-scale, scale))
	end

	local threatKinds = { "None", "Quake", "Charge", "Beam" }
	local presStates = { "Fighting", "Retreating", "HoldingReserve" }
	local gunshipPhases = { "Approach", "AttackPass", "BreakAway" }

	for run = 1, 400 do
		local now = randRange(0, 500)
		local kaijuPos = randVec(2000)
		local anchorPos = randVec(2000)

		local aim, leadT = UnitTactics.PredictIntercept(
			randVec(500),
			randVec(500),
			randVec(80),
			randRange(0, 700),
			randRange(0, 4)
		)
		assert(isFiniteVec(aim) and isFinite(leadT), `NaN in PredictIntercept run {run}`)

		local hitChance = UnitTactics.EstimateHitChance(
			randVec(500),
			randVec(500),
			randVec(80),
			randRange(0, 700),
			randRange(1, 400),
			rand() > 0.5
		)
		assert(isFinite(hitChance) and hitChance >= 0 and hitChance <= 1, `bad hitChance run {run}`)

		local unitCount = math.floor(randRange(1, 7))
		local units = {}
		for i = 1, unitCount do
			table.insert(units, {
				id = `u{i}`,
				position = randVec(2000),
				range = if i == unitCount and rand() > 0.5 then 300 else 240,
				isSiege = i == unitCount and rand() > 0.5,
				shotsFired = math.floor(randRange(0, 5)),
				orderIndex = i,
			})
		end
		local slots = UnitTactics.AssignSquadSlots(kaijuPos, anchorPos, units, nil)
		for _, u in units do
			assert(isFiniteVec(slots[u.id]), `NaN slot run {run}`)
			local move = UnitTactics.DecideTankMovement(
				u.position,
				slots[u.id],
				kaijuPos,
				u.isSiege,
				rand() > 0.5,
				randVec(2000)
			)
			assert(isFiniteVec(move.destination), `NaN tank move run {run}`)
		end

		local pres = UnitTactics.DecidePreservation({
			state = presStates[math.floor(randRange(1, 3.99))],
			stateChangedAt = randRange(0, now),
			healthFraction = randRange(0, 1),
			unitPos = randVec(2000),
			cityPos = anchorPos,
			corePos = anchorPos,
			coreHealthFraction = randRange(0, 1),
			kaijuPos = if rand() > 0.2 then kaijuPos else nil,
			range = randRange(150, 320),
			now = now,
		})
		assert(
			pres.fallbackGoal == nil or isFiniteVec(pres.fallbackGoal),
			`NaN preservation run {run}`
		)

		local threat = {
			id = run,
			kind = threatKinds[math.floor(randRange(1, 4.99))],
			origin = kaijuPos,
			direction = randVec(1),
			radius = randRange(40, 140),
			range = randRange(100, 600),
			startedAt = now - randRange(0, 1.5),
			endsAt = now + randRange(0.1, 4),
		}
		local _, dGoal, dClimb = UnitTactics.EvaluateDodge(
			kaijuPos + randVec(160),
			if rand() > 0.5 then "Gunship" else "Tank",
			rand() > 0.5,
			threat,
			{
				threatId = 0,
				willReact = false,
				reactAt = 0,
				dodgeUntil = 0,
				dodgeGoal = nil,
				climbBoost = 0,
			},
			now,
			rand(),
			rand(),
			rand()
		)
		assert((dGoal == nil or isFiniteVec(dGoal)) and isFinite(dClimb), `NaN dodge run {run}`)

		local gPlan = UnitTactics.StepGunshipPass(randVec(1500), kaijuPos, 210, run % 4, {
			phase = gunshipPhases[math.floor(randRange(1, 3.99))],
			phaseStartedAt = now - randRange(0, 5),
			passAngle = randRange(-3.14, 3.14),
			passClearance = randRange(40, 80),
			passIndex = run % 5,
			side = if rand() > 0.5 then 1 else -1,
		}, now, rand(), rand())
		assert(isFiniteVec(gPlan.goal) and isFinite(gPlan.clearance), `NaN gunship pass run {run}`)

		local sGoal = UnitTactics.ChooseScoutSearchGoal(
			randVec(2000),
			kaijuPos,
			randVec(60),
			randRange(0, 60),
			{
				{ id = "C1", position = randVec(2000), isCity = true, isStanding = rand() > 0.3 },
				{ id = "T1", position = randVec(2000), isCity = false, isStanding = true },
			},
			{ randVec(2000) },
			{},
			now
		)
		assert(isFiniteVec(sGoal), `NaN scout goal run {run}`)

		local _, idleAim = UnitTactics.ComputeTurretIdleAim(
			randVec(1000),
			randVec(1),
			run,
			now,
			if rand() > 0.3 then kaijuPos else nil
		)
		assert(isFiniteVec(idleAim), `NaN idle aim run {run}`)

		local rogueDec = UnitTactics.DecideRogueAction({
			position = randVec(500),
			healthFraction = randRange(0, 1),
			enraged = rand() > 0.5,
			flankSide = if rand() > 0.5 then 1 else -1,
			flankSwitchAt = now + randRange(-2, 4),
			nextAttackReadyAt = now + randRange(-2, 2),
			backoffUntil = now + randRange(-2, 2),
			attackRange = 24,
			lungeRange = 58,
			targetPos = if rand() > 0.3 then randVec(500) else nil,
			hasLineOfSight = rand() > 0.3,
			distance = randRange(1, 200),
			lastKnownPos = if rand() > 0.3 then randVec(500) else nil,
			lastKnownVel = randVec(40),
			searchStep = math.floor(randRange(0, 3.99)),
			now = now,
			jitterRoll = rand(),
		})
		assert(
			rogueDec.moveGoal == nil or isFiniteVec(rogueDec.moveGoal),
			`NaN rogue move run {run}`
		)
	end
end)

-- Going round the kaiju instead of over it
check("aircraft skirt the kaiju from any side and still arrive", function()
	local center = Vector3.new(40, 0, -30)
	for step = 0, 35 do
		local angle = step / 36 * math.pi * 2
		local position = center + Vector3.new(math.cos(angle) * 240, 60, math.sin(angle) * 240)
		for turn = 1, 5 do
			local heading = angle + math.pi * (0.5 + turn / 6)
			local goal = center + Vector3.new(math.cos(heading) * 200, 60, math.sin(heading) * 200)
			local at, closest, arrived = position, math.huge, false
			for _ = 1, 260 do
				local leg = UnitTactics.SkirtPoint(at, goal, center, 95)
				assert(isFiniteVec(leg), "non-finite leg")
				local offset = Vector3.new(leg.X - at.X, 0, leg.Z - at.Z)
				if offset.Magnitude > 0.1 then
					at += offset.Unit * math.min(offset.Magnitude, 5.6)
				end
				closest = math.min(closest, flatDist(at, center))
				if flatDist(at, goal) < 12 then
					arrived = true
					break
				end
			end
			assert(arrived, `never arrived, from {step} turn {turn}`)
			assert(closest > 85, `flew within {closest} of the kaiju`)
		end
	end
	local inside = UnitTactics.SkirtPoint(center + Vector3.new(20, 0, 0), center, center, 95)
	assert(flatDist(inside, center) > 60, "stayed on top of the kaiju")
	local on = UnitTactics.SkirtPoint(center, center, center, 95)
	assert(isFiniteVec(on), "directly above gives a bad point")
end)

check("a tank knows a charge at it from a kaiju passing by", function()
	local unit, kaiju = Vector3.new(120, 0, 0), Vector3.zero
	assert(UnitTactics.IsHunted(unit, kaiju, Vector3.new(40, 0, 0), 128), "missed a charge")
	assert(not UnitTactics.IsHunted(unit, kaiju, Vector3.new(0, 0, 40), 128), "walking past")
	assert(not UnitTactics.IsHunted(unit, kaiju, Vector3.new(-40, 0, 0), 128), "walking away")
	assert(not UnitTactics.IsHunted(unit, kaiju, Vector3.zero, 128), "standing still")
	assert(not UnitTactics.IsHunted(unit * 3, kaiju, Vector3.new(40, 0, 0), 128), "far away")
end)

-- A street grid, 60 studs a block.
local function streetGrid(size: number): any
	local graph = {}
	for x = 1, size do
		for z = 1, size do
			table.insert(graph, { position = Vector3.new(x * 60, 0, z * 60), links = {} })
		end
	end
	for index in graph do
		local x, z = (index - 1) // size + 1, (index - 1) % size + 1
		for _, step in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local nx, nz = x + step[1], z + step[2]
			if nx >= 1 and nx <= size and nz >= 1 and nz <= size then
				table.insert(graph[index].links, { to = (nx - 1) * size + nz, cost = 60 })
			end
		end
	end
	return graph
end

check("a hunted tank gets further along the streets than by backing up", function()
	local graph = streetGrid(9)
	-- On the middle junction, with the kaiju running at it from 110 studs west.
	local start = (5 - 1) * 9 + 5
	local unit = graph[start].position
	local threat = unit - Vector3.new(110, 0, 0)
	local route =
		UnitTactics.FindEscapeRoute(graph, { { index = start, cost = 0 } }, threat, 48, 34)
	assert(route and #route >= 3, "no way out on an open grid")
	for index = 2, #route do
		assert(flatDist(route[index], threat) > 100, "the way out passes the kaiju")
	end

	local function survive(speed: number, drive: (any, number) -> any): number
		local tank, kaiju, time = unit, threat, 0
		while flatDist(tank, kaiju) > 45 and time < 20 do
			time += 0.1
			tank = drive(tank, speed * 0.1)
			local offset = Vector3.new(tank.X - kaiju.X, 0, tank.Z - kaiju.Z)
			kaiju += offset.Unit * math.min(offset.Magnitude, 4.8)
		end
		return time
	end
	local leg = 2
	local fleeing = survive(34, function(tank, step)
		local target = route[leg]
		if target and flatDist(tank, target) < step then
			leg += 1
			return target
		end
		return if target then tank + (target - tank).Unit * step else tank
	end)
	local reversing = survive(34 * 0.62, function(tank, step)
		return tank + Vector3.new(step, 0, 0)
	end)
	assert(fleeing > reversing * 1.4, `fled {fleeing}s, backed up {reversing}s`)
end)

check("a cornered tank is told there is no way out", function()
	local graph = streetGrid(2)
	local route = UnitTactics.FindEscapeRoute(
		graph,
		{ { index = 1, cost = 0 } },
		Vector3.new(80, 0, 80),
		48,
		34
	)
	assert(route == nil, "ran past the kaiju")
	assert(
		UnitTactics.FindEscapeRoute(graph, {}, Vector3.zero, 48, 34) == nil,
		"no exits still gave a route"
	)
end)

check("waiting tanks form up on the side the kaiju is coming from", function()
	local graph = streetGrid(9)
	local junctions = {}
	for _, node in graph do
		table.insert(junctions, node.position)
	end
	local center = Vector3.new(300, 0, 300)
	local units = {}
	for index = 1, 5 do
		table.insert(units, {
			id = `t{index}`,
			position = Vector3.new(60 * index, 0, 60),
			isSiege = index == 5,
			orderIndex = index,
		})
	end
	local slots =
		UnitTactics.AssignScreenSlots(center, 240, Vector3.new(2000, 0, 300), units, junctions, 55)
	for index, unit in units do
		local slot = slots[unit.id]
		assert(slot and slot.X > center.X, `{unit.id} waits on the wrong side`)
		for other = index + 1, #units do
			assert(flatDist(slot, slots[units[other].id]) >= 55, "two tanks share a junction")
		end
	end
	assert(slots.t5.X < slots.t1.X, "the siege tank is not behind")
	-- Asked again from where they now stand, nobody moves.
	for _, unit in units do
		unit.currentSlot = slots[unit.id]
		unit.position = slots[unit.id]
	end
	local again =
		UnitTactics.AssignScreenSlots(center, 240, Vector3.new(1990, 0, 330), units, junctions, 55)
	for _, unit in units do
		assert(flatDist(again[unit.id], slots[unit.id]) < 1, `{unit.id} shuffled for nothing`)
	end
end)

check("a tank never steps into another, but may always step out", function()
	local other = { Vector3.new(20, 0, 0) }
	local at = Vector3.new(0, 0, 0)
	assert(UnitTactics.StepIsClear(at, Vector3.new(2, 0, 0), other, 17.5), "stopped too soon")
	assert(not UnitTactics.StepIsClear(at, Vector3.new(4, 0, 0), other, 17.5), "drove into it")
	local inside = Vector3.new(14, 0, 0)
	assert(UnitTactics.StepIsClear(inside, Vector3.new(12, 0, 0), other, 17.5), "is trapped")
	-- Height is ignored: one on a bridge is judged like one beside it.
	assert(not UnitTactics.StepIsClear(at, Vector3.new(4, 9, 0), other, 17.5), "went by height")
end)

check("tanks that stopped in a heap shuffle apart and then stand still", function()
	local tanks = {
		Vector3.new(0, 0, 0),
		Vector3.new(0, 0, 0),
		Vector3.new(5, 0, 1),
		Vector3.new(-3, 0, 6),
	}
	for _ = 1, 100 do
		for index, position in tanks do
			local others = {}
			for other, at in tanks do
				if other ~= index then
					table.insert(others, at)
				end
			end
			local way = UnitTactics.WayToRoom(position, Vector3.xAxis, others, 25)
			if way then
				tanks[index] = position + way * 0.9
			end
		end
	end
	for index, position in tanks do
		for other = index + 1, #tanks do
			local gap = flatDist(position, tanks[other])
			assert(gap > 17.5, `tanks {index} and {other} are still {gap} apart`)
		end
	end
	assert(
		UnitTactics.WayToRoom(Vector3.zero, Vector3.xAxis, { Vector3.new(26, 0, 0) }, 25) == nil,
		"moved with room to spare"
	)
end)

print(`\nSummary: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
