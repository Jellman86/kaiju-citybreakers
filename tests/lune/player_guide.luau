--!strict

-- Standalone Lune tests for what a lone player is told (GuideRules) and how the
-- computer adjusts to them (SoloTuning).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/player_guide.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

local function load(path: string): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			math = math,
			table = table,
			string = string,
			type = type,
			tostring = tostring,
		} :: { [string]: any },
	})()
end

local GuideRules = load("src/shared/GuideRules.luau")
local SoloTuning = load("src/shared/SoloTuning.luau")
assert(
	GuideRules.TierTwoCost == load("src/shared/UnitContract.luau").UpgradeCost[2],
	"the guide knows what the second tier costs"
)
assert(
	GuideRules.DepotCost == load("src/shared/UnitContract.luau").DepotCost,
	"and what a new factory does"
)

-- What a jet costs is in a module that needs another, so it is read as it is written.
assert(
	string.find(
		fs.readFile("src/shared/JetContract.luau"),
		`JetContract.Cost = {GuideRules.JetCost}\n`,
		1,
		true
	),
	"and what a jet does"
)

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

local function commander(changes: { [string]: any }): any
	local state: { [string]: any } = {
		input = "Keyboard",
		mode = "OnFoot",
		factoryOpen = false,
		factoryLost = false,
		factoryPosition = Vector3.new(280, 0, 0),
		factoryDistance = 280,
		gunsHeld = 0,
		freeGun = Vector3.new(50, 0, 0),
		points = 0,
		tier = 1,
		units = 0,
		capacity = 3,
		tanks = 0,
		shopOpen = false,
		console = Vector3.new(270, 0, 0),
		consoleDistance = 40,
		hasDriven = true,
		kaijuSpotted = false,
		kaijuName = "Tecton",
		hasHitWeakSpot = false,
	}
	for key, value in changes do
		state[key] = value
	end
	return state
end

local function kaiju(changes: { [string]: any }): any
	local state: { [string]: any } = {
		input = "Keyboard",
		specialName = "Rocks",
		powerName = "Quake",
		hasUsedPower = false,
		canTakeCar = false,
		hasThrownCar = false,
		canCallBrood = false,
		hasCalledBrood = false,
		evolutionReady = false,
		hasBroken = false,
		hasCharged = false,
		hasUsedSpecial = false,
		energy = 0,
		nextEvolutionAt = 140,
		coresLeft = 3,
		coresTotal = 3,
		coreName = "Central City",
		coreDistance = 1500,
		settlementName = "Millbrook",
		settlementPosition = Vector3.new(0, 0, 400),
		settlementDistance = 300,
	}
	for key, value in changes do
		state[key] = value
	end
	return state
end

test("whoever has the kaiju beside them is not sent anywhere else", function()
	local near = {
		factoryOpen = true,
		gunsHeld = 1,
		points = 400,
		kaijuSpotted = true,
		kaijuDistance = 200,
		kaijuToCore = 2400,
		treasure = { id = "plane", name = "Plane", distance = 900, inRing = false, progress = 0 },
	}
	local function card(changes: { [string]: any }): any
		local state = commander(near)
		for key, value in changes do
			state[key] = value
		end
		return GuideRules.Commander(state)
	end
	assert(card({}).id == "beside", card({}).id)
	assert(GuideRules.IsAlarm("beside"), "out of sight for a moment does not end it")
	assert(card({ kaijuDistance = GuideRules.BesideIt + 10 }).id ~= "beside")
	assert(
		card({ kaijuDistance = GuideRules.BesideIt + 10, current = "beside" }).id == "beside",
		"no flicker at the edge"
	)
	assert(card({ kaijuSpotted = false }).id ~= "beside", "nobody has seen it")
	assert(card({ shopOpen = true }).id ~= "beside", "not out of the shop")
	local young = Vector3.new(30, 0, 0)
	assert(card({ young = young, youngDistance = 40 }).id == "young", "biting them")
	assert(card({ young = young, youngDistance = 700 }).id == "beside", "somewhere else")
	assert(card({ hasHitWeakSpot = true, kaijuDistance = 60 }).id == "climb")
	for _, mode in { "Turret", "Tank", "Mobility", "OnFoot" } do
		local step = card({ mode = mode })
		assert(step.id == "beside" and step.target == nil and #step.detail > 0, mode)
	end
end)

test("before the kaiju has evolved, all there is to spend goes into the city", function()
	local early = { factoryOpen = true, isYoung = true, gunsHeld = 3, tanks = 1, units = 1 }
	local function card(changes: { [string]: any }): any
		local state = commander(early)
		for key, value in changes do
			state[key] = value
		end
		return GuideRules.Commander(state)
	end
	local weak = Vector3.new(80, 0, 0)
	local treasure = { id = "plane", name = "Plane", distance = 900, inRing = false, progress = 0 }
	for _, stage in { "Learning", "Treasure", false } :: { any } do
		local at = { stage = stage or nil, treasure = treasure, kaijuDistance = 900 }
		local function with(changes: { [string]: any }): any
			for key, value in at do
				changes[key] = value
			end
			return card(changes)
		end
		assert(with({ points = GuideRules.TankCost }).id == "army", tostring(stage))
		local better = with({ points = 70, weakGun = weak })
		assert(better.id == "betterGun" and better.target == weak, better.id)
		-- The guns themselves come before either.
		local guns = with({ points = 200, gunsHeld = 1, weakGun = weak })
		assert(guns.id == "guns" or stage == "Treasure", guns.id)
	end
	assert(card({ points = 20, kaijuDistance = 900 }).id == "hunt", "nothing left to spend")
	assert(card({ points = 100, units = 3, weakGun = weak }).id == "betterGun", "a full army")
	local away = card({ points = 100, coreDistance = 2000, consoleDistance = 2000 })
	assert(away.id ~= "army", "far off, for one tank")
	assert(card({ points = 100, isYoung = false, consoleDistance = 900 }).id ~= "army")
	local field = { position = Vector3.new(900, 0, 0), distance = 900 } :: any
	field.isOpen, field.inRing, field.progress = false, false, 0
	assert(card({ points = 20, kaijuDistance = 900, airbase = field }).id == "airbase")
	for _, input in { "Touch", "Keyboard", "Gamepad", "PlayStation" } do
		local step = card({ points = 70, weakGun = weak, input = input })
		assert(#step.detail <= 90, step.detail)
		assert(#card({ points = 100, input = input }).detail <= 90)
	end
end)

test("the kaiju's young come before the next purchase, but not before a fight at home", function()
	local raid = {
		factoryOpen = true,
		gunsHeld = 1,
		freeGun = Vector3.new(50, 0, 0),
		young = Vector3.new(300, 0, 0),
		youngDistance = 220,
	}
	local step = GuideRules.Commander(commander(raid))
	assert(step.id == "young" and step.target == raid.young, step.id)
	raid.youngDistance = 40
	step = GuideRules.Commander(commander(raid))
	assert(step.id == "young" and step.target == nil, "still a marker on what is in front of them")
	assert(not GuideRules.IsCommanderStepDone("young", commander(raid)))
	assert(GuideRules.IsCommanderStepDone("young", commander({})))
	local shopping = table.clone(raid) :: any
	shopping.shopOpen = true
	assert(GuideRules.Commander(commander(shopping)).id ~= "young", "torn out of the shop")
	local taking = table.clone(raid) :: any
	taking.factoryOpen, taking.factoryDistance = false, 10
	assert(GuideRules.Commander(commander(taking)).id == "factory", "called off its first ring")
	local siege = table.clone(raid) :: any
	siege.kaijuSpotted, siege.kaijuToCore = true, 300
	assert(GuideRules.IsAlarm(GuideRules.Commander(commander(siege)).id))
end)

test("whoever has hit a yellow spot is told about its back, until they have been on it", function()
	local close = {
		factoryOpen = true,
		kaijuSpotted = true,
		kaijuToCore = 300,
		kaijuDistance = 120,
		coreDistance = 200,
		hasHitWeakSpot = true,
	}
	local step = GuideRules.Commander(commander(close))
	assert(step.id == "climb" and GuideRules.IsAlarm("climb"), step.id)
	for _, change in
		{
			{ hasHitWeakSpot = false },
			{ hasClimbed = true },
			{ kaijuDistance = 400 },
			{ mode = "Tank" },
		} :: { any }
	do
		local state = table.clone(close) :: any
		for key, value in change do
			state[key] = value
		end
		assert(GuideRules.Commander(commander(state)).id ~= "climb")
	end
	close.hasClimbed = true
	assert(GuideRules.IsCommanderStepDone("climb", commander(close)))
end)

test("a kaiju smashes something before anybody sends it to a wild place", function()
	local wild = {
		name = "Mirror Lake",
		distance = 300,
		inRing = false,
		progress = 0,
		secondsLeft = 60,
	}
	assert(GuideRules.Kaiju(kaiju({ wild = wild })).id == "walk")
	assert(GuideRules.Kaiju(kaiju({ wild = wild, hasBroken = true })).id == "wild")
end)

test("whoever flies is told about flying, one thing at a time, whatever goes on below", function()
	local siege = { kaijuSpotted = true, kaijuToCore = 40, coreDistance = 60, mode = "Tank" }
	local seen: { [string]: boolean } = {}
	for _, input in { "Touch", "Keyboard", "Gamepad", "PlayStation" } do
		for lesson, id in { Turn = "jetTurn", Lock = "jetLock", Fight = "jetFight" } :: any do
			siege.jet = lesson
			siege.input = input
			local step = GuideRules.Commander(commander(siege))
			assert(step.id == id, step.id)
			assert(#step.detail > 20 and not string.find(step.detail, "nil"), step.detail)
			seen[step.detail] = true
		end
	end
end)

test(
	"the airbase is worth going to once the guns are up, and a plane once it can be paid",
	function()
		local base = {
			position = Vector3.new(500, 0, 0),
			distance = 500,
			isOpen = false,
			inRing = false,
			progress = 0,
		}
		local state: { [string]: any } = {
			factoryOpen = true,
			factoryDistance = 40,
			tanks = 1,
			units = 3,
			gunsHeld = GuideRules.GunGoal,
			airbase = base,
		}
		local step = GuideRules.Commander(commander(state))
		assert(step.id == "airbase" and step.target == base.position, step.id)
		-- What there is to spend comes first, and the way out there while it adds up again.
		state.points, state.consoleDistance = GuideRules.WorthTheWalk, 90
		assert(GuideRules.Commander(commander(state)).id ~= "airbase", "guns and tanks first")
		state.points = GuideRules.TankCost - 1
		assert(GuideRules.Commander(commander(state)).id == "airbase", "nothing to spend")
		state.points = nil
		state.gunsHeld = 1
		assert(GuideRules.Commander(commander(state)).id == "guns", "guns first")
		state.gunsHeld = GuideRules.GunGoal
		state.kaijuSpotted, state.kaijuToCore = true, GuideRules.ComingDistance - 10
		assert(GuideRules.Commander(commander(state)).id ~= "airbase", "not with it on its way")
		base.inRing, base.progress = true, 0.4
		step = GuideRules.Commander(commander(state))
		assert(
			step.id == "airbase" and step.progress == 0.4,
			"whoever is in the ring is told all the same"
		)
		base.inRing, base.isOpen = false, true
		state.kaijuSpotted = false
		state.points = GuideRules.JetCost - 1
		assert(GuideRules.Commander(commander(state)).id ~= "fly", "cannot pay")
		state.points = GuideRules.JetCost
		assert(GuideRules.Commander(commander(state)).id == "fly", "can")
		state.hasFlown = true
		assert(GuideRules.Commander(commander(state)).id ~= "fly", "has done it")
	end
)

test("a teammate's city under attack comes after your own base, and before the rest", function()
	local ally = {
		factoryOpen = true,
		tanks = 1,
		gunsHeld = 3,
		freeGun = false,
		kaijuSpotted = true,
		kaijuToCore = 3600,
		allyName = "Azure Harbour",
		allyPosition = Vector3.new(3000, 0, 0),
		allyDistance = 3600,
		points = 500,
	}
	local step = GuideRules.Commander(commander(ally))
	assert(step.id == "help" and step.title == "HELP AZURE HARBOUR", step.id)
	assert(step.target == ally.allyPosition, "no marker to follow")
	ally.allyDistance = 200
	step = GuideRules.Commander(commander(ally))
	assert(step.id == "help" and step.target == nil, "still sent there after arriving")
	ally.kaijuToCore = 300
	step = GuideRules.Commander(commander(ally))
	assert(GuideRules.IsAlarm(step.id), `your own core comes first, not {step.id}`)
	ally.kaijuToCore = 3600
	ally.gunsHeld = 0
	ally.freeGun = Vector3.new(50, 0, 0) :: any
	step = GuideRules.Commander(commander(ally))
	assert(step.id == "guns", `a base first, not {step.id}`)
end)

test("a wreck is worth going back to only when no gun is free and more are needed", function()
	local wreck = Vector3.new(80, 0, 0)
	local state = { factoryOpen = true, tanks = 1, gunsHeld = 1, brokenGun = wreck }
	local step = GuideRules.Commander(commander(state))
	assert(step.id == "guns", `a gun that costs nothing comes first, not {step.id}`)
	state.freeGun = false :: any
	step = GuideRules.Commander(commander(state))
	assert(step.id == "rebuild" and step.target == wreck, step.id)
	state.gunsHeld = GuideRules.GunGoal
	step = GuideRules.Commander(commander(state))
	assert(step.id ~= "rebuild", "sent to a wreck with guns enough")
end)

test("a new commander is walked from the factory to an army in order", function()
	local steps = {
		{ id = "factory", state = commander({}) },
		{ id = "factory", state = commander({ factoryDistance = 10 }) },
		{
			id = "ride",
			state = commander({ factoryOpen = true, hasDriven = false, ridesDistance = 36 }),
		},
		{ id = "buyTank", state = commander({ factoryOpen = true, points = 120 }) },
		{ id = "guns", state = commander({ factoryOpen = true, tanks = 1, points = 20 }) },
		-- No scout to buy, and no roof to fly to: it is on the map, and the tutorial says it.
		{
			id = "ready",
			state = commander({ factoryOpen = true, tanks = 1, gunsHeld = 3, points = 60 }),
		},
		{
			id = "upgrade",
			state = commander({
				factoryOpen = true,
				tanks = 1,
				gunsHeld = 3,
				points = 220,
			}),
		},
		{
			id = "army",
			state = commander({
				factoryOpen = true,
				tanks = 1,
				gunsHeld = 3,
				points = 100,
				tier = 2,
				units = 2,
				capacity = 5,
			}),
		},
	}
	for index, step in steps do
		local id = GuideRules.Commander(step.state).id
		assert(id == step.id, `step {index}: wanted {step.id}, got {id}`)
	end
end)

test("the kaiju near the core comes before everything but a capture in hand", function()
	local near = { kaijuSpotted = true, kaijuToCore = 400 }
	assert(GuideRules.Commander(commander(near)).id == "fight", "should fight")
	near.factoryDistance = 60
	assert(GuideRules.Commander(commander(near)).id == "factory", "should finish the capture")
	near.kaijuToCore = 120
	assert(GuideRules.Commander(commander(near)).id == "fight", "the core is being hit")
	near.kaijuSpotted = false
	assert(GuideRules.Commander(commander(near)).id == "factory", "nobody can see it")
end)

test("a commander is sent to an empty gun only when one is close", function()
	local state = { kaijuSpotted = true, kaijuToCore = 300, ownGun = Vector3.new(30, 0, 0) }
	state.ownGunDistance = 90
	assert(GuideRules.Commander(commander(state)).id == "manGun", "close")
	state.ownGunDistance = 900
	assert(GuideRules.Commander(commander(state)).id == "fight", "far")
end)

test("shopping sends a commander to the stand, and only when it is worth it", function()
	local rich = { factoryOpen = true, points = 100, gunsHeld = 3, tier = 2 }
	rich.units, rich.capacity, rich.tanks = 1, 5, 1
	local step = GuideRules.Commander(commander(rich))
	assert(
		step.id == "army" and step.targetName == "FACTORY" and step.target,
		"points at the stand"
	)
	rich.consoleDistance = 9
	step = GuideRules.Commander(commander(rich))
	assert(step.target == nil and step.detail:find("Press E"), step.detail)
	rich.consoleDistance = 900
	assert(GuideRules.Commander(commander(rich)).id ~= "army", "too far for one tank")
	rich.points = 300
	assert(GuideRules.Commander(commander(rich)).id == "army", "worth going back for")
end)

test("the jetpack reaches a rooftop, runs dry, and fills again on the ground", function()
	local JetpackRules = load("src/shared/JetpackRules.luau")
	local fuel, burned, speed, height, dt = 1, true, 0, 0, 1 / 60
	while burned do
		fuel, burned = JetpackRules.Step(fuel, true, false, dt)
		if burned then
			speed = JetpackRules.Climb(speed, dt) - 196.2 * dt
			height += speed * dt
		end
	end
	assert(fuel == 0, "a tank has an end")
	assert(height > 85 and height < 140, `climbed {height}`)
	assert(JetpackRules.Climb(90, dt) == 90, "never slows a faster climb")
	for _ = 1, 100 do
		fuel = JetpackRules.Step(fuel, true, true, dt)
	end
	assert(fuel == 1, "full again")
end)

test("a commander waits 15 seconds, then a little longer, unless they are the only one", function()
	local RespawnRules = load("src/shared/RespawnRules.luau")
	local waits = {}
	for times = 1, 6 do
		table.insert(waits, RespawnRules.Wait(times, 2))
		assert(RespawnRules.Wait(times, 1) == 15, "the only commander")
	end
	assert(table.concat(waits, ",") == "15,20,25,25,25,25", table.concat(waits, ","))
end)

test("losing the factory explains the depot", function()
	assert(GuideRules.Commander(commander({ factoryLost = true })).id == "depot", "depot")
end)

test("in the last minute nobody is sent out of the city to heal", function()
	local wild = { name = "Whisper Woods", distance = 600, inRing = false, secondsLeft = 90 }
	local hurt = {
		isLastMinute = true,
		isYoung = false,
		hasBroken = true,
		health = 0.1,
		coreDistance = 400,
		wild = wild,
	}
	local function step(more: { [string]: any })
		local state = table.clone(hurt) :: any
		for key, value in more do
			state[key] = value
		end
		return GuideRules.Kaiju(kaiju(state))
	end
	for _, more in { {}, { generatorDistance = 300 }, { isRuin = true }, { coreDistance = 3000 } } do
		local it = step(more)
		assert(it.title == "ALL OR NOTHING!" and #it.detail <= 80, `{it.title}: {it.detail}`)
	end
	assert(step({ isRuin = true }).detail:find("city"), "there are no cores to win by")
	assert(step({ coreDistance = 60, cityLeft = 0.05 }).title == "RIP OUT ITS HEART!")
	assert(step({ evolutionReady = true }).id == "evolve", "that heals it, and at once")
	assert(step({ isLastMinute = false }).id == "wild", "before that it goes and heals")
	assert(step({ isYoung = true }).id ~= "wild" and step({ isYoung = true }).id ~= "rest")
end)

test("somebody new is told how to run on the way to the first town", function()
	for _, input in { "Touch", "Keyboard", "Gamepad", "PlayStation" } do
		for _, wayOut in { Vector3.new(0, 0, 680), false } do
			local state = kaiju({ stage = "Learning", input = input })
			state.wayOut = wayOut or nil
			local step = GuideRules.Kaiju(state)
			assert(step.id == (if wayOut then "leave" else "walk"), step.id)
			assert(step.detail:find("to go faster") and #step.detail <= 80, step.detail)
		end
	end
end)

test(
	"a new kaiju is sent to the outpost on its way, and on from there once it has smashed",
	function()
		local house, wayOut = Vector3.new(60, 0, 400), Vector3.new(0, 0, 680)
		local function step(distance: number?, more: { [string]: any }?): any
			local state = kaiju({ wayOut = wayOut, stage = "Learning" })
			state.outpost = if distance then house else nil
			state.outpostDistance = distance
			for name, value in more or {} do
				state[name] = value
			end
			return GuideRules.Kaiju(state)
		end
		assert(step(GuideRules.OutpostSeen + 60).id == "leave", "it leaves its lair first")
		local there = step(250)
		assert(there.id == "outpost" and there.target == house, there.id)
		assert(#there.title <= 24 and #there.detail <= 80, there.detail)
		assert(step(250, { wayOut = false }).id == "outpost", "outside its lair as well")
		assert(step(20).id == "smash")
		assert(step(90, { current = "smash" }).id == "smash", "no going back and forth")
		assert(step(250, { hasBroken = true }).id ~= "outpost", "only until its first smash")
		assert(step(nil).id == "leave", "not when it lies flat already")
		assert(
			step(20, { settlementDistance = 20, hasBroken = true, isYoung = true }).id ~= "outpost"
		)
		assert(GuideRules.IsKaijuStepDone("outpost", kaiju({ hasBroken = true })))
		assert(
			not GuideRules.IsKaijuStepDone(
				"outpost",
				kaiju({ outpost = house, outpostDistance = 20 })
			),
			"standing next to it is not smashing it"
		)
	end
)

test("a new kaiju walks, smashes, tries its attacks and then hunts cores", function()
	local steps = {
		{ id = "leave", state = kaiju({ wayOut = Vector3.new(0, 0, 680) }) },
		{ id = "walk", state = kaiju({}) },
		{ id = "smash", state = kaiju({ settlementDistance = 20 }) },
		{ id = "special", state = kaiju({ settlementDistance = 20, hasBroken = true }) },
		{
			id = "power",
			state = kaiju({ settlementDistance = 20, hasBroken = true, hasUsedSpecial = true }),
		},
		{
			id = "car",
			state = kaiju({
				hasBroken = true,
				hasUsedSpecial = true,
				hasCharged = true,
				canTakeCar = true,
				canCallBrood = true,
			}),
		},
		{
			id = "brood",
			state = kaiju({
				hasBroken = true,
				hasUsedSpecial = true,
				hasCharged = true,
				canCallBrood = true,
			}),
		},
		-- A car that comes into reach and leaves it again does not take the card's place.
		{
			id = "charge",
			state = kaiju({ hasBroken = true, hasUsedSpecial = true, canTakeCar = true }),
		},
		{
			id = "city",
			state = kaiju({ hasBroken = true, hasUsedSpecial = true, hasCharged = true }),
		},
		{ id = "core", state = kaiju({ coreDistance = 200 }) },
		{ id = "evolve", state = kaiju({ coreDistance = 200, evolutionReady = true }) },
	}
	for index, step in steps do
		local id = GuideRules.Kaiju(step.state).id
		assert(id == step.id, `step {index}: wanted {step.id}, got {id}`)
	end
end)

test("a round begins with the vehicles that stand there", function()
	local first = {
		factoryOpen = true,
		tanks = 1,
		units = 1,
		hasDriven = false,
		ridesDistance = 36,
		consoleDistance = 420,
	} :: any
	for _, stage in { "Learning", false } :: { any } do
		first.stage = stage or nil
		for _, input in { "Touch", "Keyboard", "Gamepad", "PlayStation" } do
			first.input = input
			local step = GuideRules.Commander(commander(first))
			assert(step.id == "ride" and #step.detail <= 90, step.detail)
			assert(step.target == nil, "they are right there")
		end
	end
	first.ridesDistance = GuideRules.NearRides + 10
	assert(GuideRules.Commander(commander(first)).id ~= "ride", "nobody is sent back for one")
	first.ridesDistance, first.mode = 36, "Mobility"
	assert(GuideRules.Commander(commander(first)).id ~= "ride")
	assert(GuideRules.IsCommanderStepDone("ride", commander(first)), "in the buggy")
	first.mode = "Tank"
	assert(GuideRules.IsCommanderStepDone("ride", commander(first)), "in the tank")
	first.jet = "Turn"
	assert(not GuideRules.IsCommanderStepDone("ride", commander(first)), "a jet is no tank")
end)

test("the slam is taught in a town and running on the way to one", function()
	local known =
		{ hasBroken = true, hasUsedSpecial = true, hasUsedPower = true, hasCharged = true }
	local function at(change: any): any
		local state = table.clone(known) :: any
		state.hasSlammed, state.hasRun = false, false
		for key, value in change do
			state[key] = value
		end
		return kaiju(state)
	end
	for input, jump in { Touch = "JUMP", Keyboard = "SPACE", Gamepad = "A", PlayStation = "CROSS" } do
		local slam = GuideRules.Kaiju(at({ input = input, settlementDistance = 20 }))
		assert(slam.id == "slam" and slam.detail:find(jump, 1, true), slam.detail)
		assert(#slam.detail <= 82, slam.detail)
		local run = GuideRules.Kaiju(at({ input = input, settlementDistance = 400 }))
		assert(run.id == "run" and #run.detail <= 104, run.detail)
	end
	local taught = GuideRules.Kaiju(at({ settlementDistance = 20, hasSlammed = true }))
	assert(taught.id ~= "slam" and taught.id ~= "run", taught.id)
	local ran = GuideRules.Kaiju(at({ settlementDistance = 400, hasRun = true }))
	assert(ran.id ~= "run", ran.id)
	assert(GuideRules.IsKaijuStepDone("slam", at({ hasSlammed = true })), "ticked off")
	assert(not GuideRules.IsKaijuStepDone("run", at({})), "not yet")
end)

test("the ring that evolves is called what is written on it, on every device", function()
	for input, press in
		{
			Touch = "Tap EVOLVE ",
			Keyboard = "Press EVOLVE (V)",
			Gamepad = "Press EVOLVE (D-pad down)",
			PlayStation = "Press EVOLVE (D-pad down)",
		}
	do
		local step = GuideRules.Kaiju(kaiju({ input = input, evolutionReady = true }))
		assert(step.id == "evolve" and string.find(step.detail, press, 1, true), step.detail)
		assert(#step.detail <= 80, step.detail)
	end
end)

test("no input is told to press another input's buttons", function()
	for _, input in { "Touch", "Gamepad", "PlayStation" } do
		for _, state in
			{
				commander({ input = input, factoryOpen = true, points = 500 }),
				commander({ input = input, kaijuSpotted = true, kaijuToCore = 300 }),
				commander({ input = input, factoryLost = true }),
			}
		do
			local detail = GuideRules.Commander(state).detail
			assert(not detail:find("Press E%f[%A]") and not detail:find("^Click"), detail)
			assert(not detail:find("SPACE"), detail)
			if input == "PlayStation" then
				assert(not detail:find("RT%f[%A]") and not detail:find("Press X"), detail)
			end
		end
		local detail = GuideRules.Kaiju(kaiju({ input = input, settlementDistance = 5 })).detail
		assert(not detail:find("Click"), detail)
	end
end)

test("every line fits the card", function()
	local longest = 0
	local function check(step: any)
		assert(#step.title <= 40, step.title)
		longest = math.max(longest, #step.detail)
		assert(#step.detail <= 104, step.detail)
	end
	for _, input in { "Touch", "Keyboard", "Gamepad", "PlayStation" } do
		for _, open in { true, false } do
			for _, points in { 0, 50, 100, 500 } do
				for _, mode in { "OnFoot", "Tank", "Mobility", "Turret" } do
					for _, toCore in { 100, 400, 2000 } do
						check(GuideRules.Commander(commander({
							input = input,
							mode = mode,
							factoryOpen = open,
							points = points,
							kaijuSpotted = true,
							kaijuToCore = toCore,
							ownGun = Vector3.new(1, 0, 0),
							ownGunDistance = 50,
						})))
						check(GuideRules.Commander(commander({
							input = input,
							mode = mode,
							factoryOpen = open,
							kaijuName = "Maelgrim",
							kaijuSpotted = true,
							kaijuToCore = toCore,
							coreDistance = 1500,
						})))
					end
				end
			end
		end
		for _, mode in { "OnFoot", "Tank", "Mobility", "Turret" } do
			for _, distance in { 100, 3000 } do
				local step = GuideRules.Commander(commander({
					input = input,
					mode = mode,
					factoryOpen = true,
					tanks = 1,
					gunsHeld = 3,
					allyName = "Arc Power Plant",
					allyPosition = Vector3.new(3000, 0, 0),
					allyDistance = distance,
				}))
				assert(step.id == "help", step.id)
				check(step)
			end
		end
		for _, distance in { 5, 400 } do
			for _, broken in { true, false } do
				for _, toCore in { 100, 1500 } do
					check(GuideRules.Kaiju(kaiju({
						input = input,
						settlementDistance = distance,
						hasBroken = broken,
						coreDistance = toCore,
						coresLeft = if broken then 2 else 3,
						generatorDistance = toCore + 40,
					})))
				end
				check(GuideRules.Kaiju(kaiju({
					input = input,
					settlementDistance = distance,
					hasBroken = broken,
				})))
				check(GuideRules.Kaiju(kaiju({
					input = input,
					settlementDistance = distance,
					settlementName = "Copper Rise",
					hasBroken = broken,
					coresLeft = 2,
					isYoung = true,
				})))
			end
		end
	end
end)

test("a lesson the player ignores gives way once a core is down", function()
	local step = GuideRules.Kaiju(kaiju({ hasBroken = true, coresLeft = 2 }))
	assert(step.id == "city", `was told to {step.id}`)
end)

test("a badly hurt kaiju is told to back off, unless the core will heal it", function()
	local hurt = { hasBroken = true, health = 0.2, coreDistance = 250 } :: any
	assert(GuideRules.Kaiju(kaiju(hurt)).title == "GET OUT OF THE CITY", "back off")
	hurt.isAway, hurt.coreDistance = true, 900
	assert(GuideRules.Kaiju(kaiju(hurt)).title == "GETTING STRONGER", "and stay there a while")
	hurt.coreDistance = 60
	assert(GuideRules.Kaiju(kaiju(hurt)).id == "core", "the core heals it")
end)

test("a commander far away while the core is hit is told to go back first", function()
	local state = { factoryOpen = true, kaijuSpotted = true, kaijuToCore = 90, coreDistance = 900 }
	local step = GuideRules.Commander(commander(state))
	assert(step.id == "fight" and step.title == "GET TO YOUR CORE", step.title)
	state.coreDistance = 200
	step = GuideRules.Commander(commander(state))
	assert(step.id == "fight" and step.title:find("AT YOUR CORE"), step.title)
end)

test("a commander defends the power station while it stands", function()
	local state = { factoryOpen = true, kaijuSpotted = true, kaijuToCore = 90, coreDistance = 900 }
	state.hasPower = true :: any
	local step = GuideRules.Commander(commander(state))
	assert(step.title == "GET TO YOUR POWER STATION", step.title)
	-- The title says where, so the rest is how to get there, and fits on two lines.
	assert(step.detail:find("fast ride") and #step.detail <= 90, step.detail)
	state.coreDistance = 200
	step = GuideRules.Commander(commander(state))
	assert(step.title:find("AT YOUR POWER STATION"), step.title)
end)

test(
	"a core that is nearly broken is torn open, and not under its shield or in Total Destruction",
	function()
		local function at(changes: { [string]: any }): any
			local state = { hasBroken = true, coreDistance = 120, cityLeft = 0.15 } :: any
			for key, value in changes do
				state[key] = value
			end
			return GuideRules.Kaiju(kaiju(state))
		end
		for input, press in
			{ Touch = "RIP IT OUT!", Keyboard = "T ", Gamepad = "Y ", PlayStation = "TRIANGLE" }
		do
			local step = at({ input = input })
			assert(step.id == "core" and step.title == "RIP OUT ITS HEART!", step.title)
			assert(step.detail:find(press, 1, true) and #step.detail <= 80, step.detail)
		end
		assert(at({ cityLeft = 0.5 }).title == "BREAK THE CORE", "not yet")
		assert(at({ isRuin = true }).title == "FLATTEN THE CITY", "no heart there")
		assert(at({ generatorDistance = 420 }).title ~= "RIP OUT ITS HEART!", "shielded")
		assert(at({ isYoung = true }).title ~= "RIP OUT ITS HEART!", "too weak")
	end
)

test("the kaiju is sent to the power station first, and to the core when it is down", function()
	local at = { hasBroken = true, coreDistance = 250, generatorDistance = 330 } :: any
	assert(GuideRules.Kaiju(kaiju(at)).id == "generator", "the core cannot be hurt yet")
	at.generatorDistance = nil
	assert(GuideRules.Kaiju(kaiju(at)).id == "core", "the station is down")
	at.coreDistance, at.generatorDistance, at.coresLeft = 1500, 1400, 2
	local step = GuideRules.Kaiju(kaiju(at))
	assert(step.id == "city" and step.detail:find("power station"), step.detail)
end)

test("a kaiju nearing a city is told that it can sneak in", function()
	for _, isRuin in { false, true } do
		local at = { hasBroken = true, coresLeft = 2, isRuin = isRuin } :: any
		at.coreDistance = GuideRules.SneakFrom - 50
		local step = GuideRules.Kaiju(kaiju(at))
		assert(step.id == "city" and step.detail:find("see you first"), step.detail)
		assert(#step.detail <= 104, step.detail)
	end
end)

test("a kaiju that has not evolved is sent to a town, never to a city", function()
	local young = {
		isYoung = true,
		hasBroken = true,
		hasUsedSpecial = true,
		hasUsedPower = true,
		hasCharged = true,
		energy = 70,
		coreDistance = 200,
		generatorDistance = 100,
	} :: any
	local step = GuideRules.Kaiju(kaiju(young))
	assert(step.id == "grow" and step.target ~= nil, step.id)
	assert(step.progress == 0.5, `the bar is at {step.progress}`)
	young.settlementDistance = 10
	step = GuideRules.Kaiju(kaiju(young))
	assert(step.id == "grow" and step.target == nil, "it is there")
	young.evolutionReady = true
	assert(GuideRules.Kaiju(kaiju(young)).id == "evolve", "it can evolve now")
	young.evolutionReady, young.isYoung = false, false
	assert(GuideRules.Kaiju(kaiju(young)).id == "generator", "and then take the city on")
end)

test("the briefing tells both sides about the power stations", function()
	for _, isKaiju in { true, false } do
		local said = table.concat(GuideRules.Briefing(isKaiju, 2, "Azure Harbour"), " ")
		assert(said:find("power station") and said:find("shield"), said)
	end
end)

test("in Total Destruction nobody is told about a core or a power station", function()
	for _, isKaiju in { true, false } do
		local said = table.concat(GuideRules.Briefing(isKaiju, 2, "Azure Harbour", true), " ")
		assert(said:find("TOTAL DESTRUCTION") and not said:find("power station"), said)
	end
	local at = { hasBroken = true, coreDistance = 400, isRuin = true, cityLeft = 0.25 } :: any
	local step = GuideRules.Kaiju(kaiju(at))
	assert(step.title == "FLATTEN THE CITY" and step.progress == 0.75, step.title)
	at.coreDistance, at.coresLeft = 1500, 2
	step = GuideRules.Kaiju(kaiju(at))
	assert(step.id == "city" and step.detail:find("Flatten every city"), step.detail)
	local state = { factoryOpen = true, kaijuSpotted = true, kaijuToCore = 90, coreDistance = 900 }
	state.isRuin, state.hasPower = true :: any, true :: any
	assert(GuideRules.Commander(commander(state)).title == "GET TO YOUR CITY")
	state.coreDistance = 500
	assert(GuideRules.Commander(commander(state)).title == "DEFEND YOUR CITY", "already in it")
end)

test("guns come first, then a commander is sent after a kaiju that is small and near", function()
	local state = { factoryOpen = true, mode = "Tank", isYoung = true, kaijuDistance = 900 } :: any
	for guns = 0, 2 do
		state.gunsHeld = guns
		assert(GuideRules.Commander(commander(state)).id == "guns", `with {guns} guns`)
	end
	local none = commander(state)
	none.freeGun = nil
	assert(GuideRules.Commander(none).id ~= "hunt", "no gun to take right now")
	state.gunsHeld = 3
	assert(GuideRules.Commander(commander(state)).id == "hunt")
	state.kaijuDistance = 2400
	assert(GuideRules.Commander(commander(state)).id ~= "hunt", "it is too far")
	state.kaijuDistance, state.isYoung = 900, false
	assert(GuideRules.Commander(commander(state)).id ~= "hunt", "it has evolved")
end)

test("a full factory is not told to buy more", function()
	local full = { factoryOpen = true, points = 150, units = 3, capacity = 3, gunsHeld = 3 }
	local id = GuideRules.Commander(commander(full)).id
	assert(id ~= "buyTank" and id ~= "army", `was told to {id}`)
end)

test("a commander in an unarmed vehicle is told to get out before shooting", function()
	local step = GuideRules.Commander(commander({
		mode = "Mobility",
		kaijuSpotted = true,
		kaijuToCore = 400,
		ownGun = Vector3.new(30, 0, 0),
		ownGunDistance = 90,
	}))
	assert(step.id == "fight" and step.detail:find("get out"), step.detail)
end)

test("standing on a boundary does not swap two steps back and forth", function()
	local alarm = { kaijuSpotted = true, kaijuToCore = 660 }
	assert(GuideRules.Commander(commander(alarm)).id == "factory", "not near enough to start")
	alarm.current = "fight"
	assert(GuideRules.Commander(commander(alarm)).id == "fight", "still near enough to go on")
	local town = { settlementDistance = 80 }
	assert(GuideRules.Kaiju(kaiju(town)).id == "walk", "not in town yet")
	town.current = "smash"
	assert(GuideRules.Kaiju(kaiju(town)).id == "smash", "a step back from the houses")
	local hurt = { hasBroken = true, health = 0.42, coreDistance = 900 } :: any
	assert(GuideRules.Kaiju(kaiju(hurt)).id ~= "rest", "not badly hurt")
	hurt.current = "rest"
	assert(GuideRules.Kaiju(kaiju(hurt)).id == "rest", "rests until it is worth going back")
end)

test("losing makes the computer easier, winning harder, within limits", function()
	local level: any = nil
	assert(SoloTuning.Clamp(level) == SoloTuning.First, "a new player starts at the first level")
	for _ = 1, 10 do
		local nextLevel = SoloTuning.After(level, false)
		assert(SoloTuning.KaijuHealth(nextLevel) <= SoloTuning.KaijuHealth(level), "kaiju")
		assert(SoloTuning.CityDamage(nextLevel) <= SoloTuning.CityDamage(level), "city")
		assert(SoloTuning.CityPace(nextLevel) <= SoloTuning.CityPace(level), "guns")
		assert(SoloTuning.HeadStart(nextLevel) >= SoloTuning.HeadStart(level), "head start")
		assert(SoloTuning.RaidSeconds(nextLevel) >= SoloTuning.RaidSeconds(level), "raids")
		level = nextLevel
	end
	assert(level == SoloTuning.Easiest, "stops at the easiest")
	assert(
		SoloTuning.KaijuHealth(level) > 0.6 and SoloTuning.CityDamage(level) > 0.5,
		"still a fight"
	)
	assert(SoloTuning.Notice(0, false) == nil, "not a word about it to somebody who lost")
	assert(SoloTuning.Notice(0, false, true) == nil, "nor to a kaiju")
	assert(SoloTuning.Notice(0, true) == SoloTuning.Harder)
	for _ = 1, 12 do
		level = SoloTuning.After(level, true)
	end
	assert(level == SoloTuning.Hardest, "stops at the hardest")
	assert(SoloTuning.Notice(level, true) == nil, "says nothing when nothing changes")
	assert(SoloTuning.HeadStart(level) == 0, "no head start for a strong player")
	assert(SoloTuning.RaidSeconds(level) >= 60, "and still time to get ready")
	assert(SoloTuning.Mobilised(0) < 1 and SoloTuning.Mobilised(300) == 1, "cities wake up")
	assert(SoloTuning.Clamp(0 / 0) == SoloTuning.First, "not a number")
end)

test("a lone kaiju that loses gets back to a fair fight quickly", function()
	local hardest = SoloTuning.Hardest
	assert(SoloTuning.After(hardest, false, true) == hardest - 2, "two steps at once")
	assert(SoloTuning.After(hardest, false, false) == hardest - 1, "a commander one")
	assert(
		SoloTuning.After(SoloTuning.First + 1, false, true) == SoloTuning.First,
		"not past where a first round starts"
	)
	assert(SoloTuning.After(SoloTuning.First, false, true) == SoloTuning.First - 1, "then one")
	assert(SoloTuning.After(SoloTuning.First, true, true) == SoloTuning.First + 1, "and one up")
	assert(SoloTuning.CityPace(SoloTuning.First) > 0, "even a first round grows")
end)

test("a kaiju that has run is chased, and one that is coming back is prepared for", function()
	local ready = {
		factoryOpen = true,
		factoryDistance = 400,
		gunsHeld = 3,
		units = 3,
		tanks = 1,
		kaijuSpotted = true,
		kaijuToCore = 1500,
		coreDistance = 100,
		kaijuDistance = 1500,
	}
	local function step(changes: { [string]: any }): any
		local state = commander(ready)
		for key, value in changes do
			state[key] = value
		end
		return GuideRules.Commander(state)
	end
	assert(step({}).id ~= "chase", "it is not running")
	local running = step({ retreat = "Running" })
	assert(running.id == "chase" and running.title == "CHASE IT!", running.title)
	assert(string.find(running.detail, "vehicle"), "on foot it cannot be caught")
	-- Still beside the core, but on its way out.
	local leaving = step({ retreat = "Running", kaijuToCore = 300, kaijuDistance = 300 })
	assert(leaving.id == "chase", leaving.id)
	assert(step({ kaijuToCore = 300, kaijuDistance = 300 }).id ~= "chase", "not running")
	-- The line across the screen says so too, whatever its young are up to further off.
	local young = { retreat = "Running", young = Vector3.new(200, 0, 0), youngDistance = 200 }
	assert(step(young).id == "chase", step(young).id)
	young.youngDistance = 40
	assert(step(young).id == "young", "these are at their feet")
	assert(step({ retreat = "Resting" }).title == "DO NOT LET IT REST!")
	assert(step({ retreat = "Resting", kaijuDistance = 9000 }).id ~= "chase", "too far")
	-- Healing just outside a city is not an attack on it, and the news says to go after it.
	local close = { kaijuToCore = 500, kaijuDistance = 700, coreDistance = 700 }
	assert(GuideRules.IsAlarm(step(close).id), step(close).id)
	for _, change in { { retreat = "Resting" }, { isHealing = true } } do
		for key, value in close do
			(change :: any)[key] = value
		end
		assert(step(change).id == "chase", step(change).id)
		-- The news tells everybody, with a factory or without. Only a ring they stand in waits.
		for name, value in { factoryOpen = false, factoryLost = true, factoryDistance = 900 } do
			(change :: any)[name] = value
		end
		assert(step(change).id == "chase", `without a factory: {step(change).id}`)
		change.factoryLost = false
		assert(step(change).id == "chase", `far from it: {step(change).id}`)
		change.factoryDistance = 20
		assert(step(change).id == "factory", step(change).id)
	end
	-- Only the computer's pays double for being chased.
	local healing = { isHealing = true, kaijuDistance = 100, kaijuToCore = 1500 }
	assert(not string.find(step(healing).detail, "double"), step(healing).detail)
	healing.kaijuDistance = 900
	assert(not string.find(step(healing).detail, "double"), step(healing).detail)
	local back = step({ retreat = "Returning" })
	assert(string.find(back.detail, "coming back"), back.detail)
end)

test(
	"a kaiju is told about a sky nest on its way, and commanders about one that is awake",
	function()
		local nest =
			{ position = Vector3.new(500, 0, 0), distance = 500, inRing = false, progress = 0 }
		local state = {
			hasBroken = true,
			hasUsedSpecial = true,
			hasUsedPower = true,
			hasCharged = true,
			coreDistance = 1500,
			generatorDistance = 1400,
			settlementDistance = 1200,
			nest = nest,
		} :: any
		local function on(): any
			return GuideRules.Kaiju(kaiju(state))
		end
		assert(on().id == "nest" and on().target == nest.position, on().id)
		state.hasWokenNest = true
		assert(on().id == "city", "it knows by now")
		state.hasWokenNest = false
		state.stage = "Treasure"
		assert(on().id ~= "nest", "one thing after another in a first round")
		nest.inRing, nest.distance, nest.progress = true, 20, 0.4
		assert(on().id == "nest" and on().progress == 0.4 and not on().target, on().id)
		state.stage, state.isLastMinute = nil, true
		assert(on().id ~= "nest", "no time for that now")
		nest.inRing, nest.distance = false, GuideRules.NestReach - 100
		local own = {
			factoryOpen = true,
			gunsHeld = GuideRules.GunGoal,
			units = 1,
			nest = nest,
		} :: any
		local step = GuideRules.Commander(commander(own))
		assert(step.id == "nest" and step.target == nest.position, step.id)
		assert(#step.detail <= 104, step.detail)
		nest.distance = GuideRules.NestReach + 100
		assert(GuideRules.Commander(commander(own)).id ~= "nest", "too far to be sent there")
	end
)

print(`\nSummary: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
