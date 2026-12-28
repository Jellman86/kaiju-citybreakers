--!strict

-- What somebody new is shown in their first round, and in which order (FirstRound, and the
-- card's own words from GuideRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/first_round.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

local function load(path: string): any
	return luau.load(fs.readFile(path), { debugName = path })()
end

local FirstRound = load("src/shared/FirstRound.luau")
local GuideRules = load("src/shared/GuideRules.luau")
local EarlyRaid = luau.load(fs.readFile("src/shared/EarlyRaid.luau"), {
	debugName = "EarlyRaid",
	environment = { Vector3 = Vector3 } :: { [string]: any },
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

local function with(base: { [string]: any }, more: { [string]: any }?): { [string]: any }
	local made = table.clone(base)
	for key, value in more or {} :: { [string]: any } do
		made[key] = value
	end
	return made
end

local BUSY = {
	isKaiju = false,
	elapsed = 50,
	stageSeconds = 10,
	factoryOpen = true,
	isArmed = false,
	youngNear = false,
	hasEvolved = false,
	treasures = 2,
	treasuresBefore = 2,
	treasureDistance = 1500,
}

local CARD = {
	input = "Keyboard",
	mode = "OnFoot",
	factoryOpen = true,
	factoryLost = false,
	factoryPosition = Vector3.new(280, 0, 0),
	factoryDistance = 60,
	gunsHeld = 3,
	points = 400,
	tier = 1,
	units = 1,
	capacity = 3,
	tanks = 1,
	shopOpen = false,
	console = Vector3.new(270, 0, 0),
	consoleDistance = 40,
	hasDriven = true,
	kaijuSpotted = true,
	kaijuToCore = 2500,
	kaijuDistance = 2500,
	kaijuName = "Tecton",
	hasHitWeakSpot = false,
	isYoung = true,
	treasure = {
		id = "plane",
		name = "Crashed Plane",
		distance = 1500,
		inRing = false,
		progress = 0,
	},
	wild = {
		name = "Whisper Woods",
		distance = 600,
		inRing = false,
		progress = 0,
		secondsLeft = 90,
		points = 500,
	},
}

local function card(more: { [string]: any }): any
	return GuideRules.Commander(with(CARD, more))
end

test("one stage after another, and none of them twice", function()
	assert(FirstRound.Next("First", with(BUSY, { factoryOpen = false })) == "First")
	assert(FirstRound.Next("First", BUSY) == "Learning")
	assert(FirstRound.Next("Learning", BUSY) == "Learning", "too early for a treasure")
	assert(FirstRound.Next("Open", with(BUSY, { factoryOpen = false })) == "Open")
end)

test("the treasure waits for the first young, but not for ever", function()
	local raided = with(BUSY, { elapsed = 80, raidAgo = 15, youngNear = true, isArmed = true })
	assert(FirstRound.Next("Learning", raided) == "Learning", "they are biting its guns")
	assert(FirstRound.Next("Learning", with(raided, { youngNear = false })) == "Treasure")
	assert(
		FirstRound.Next("Learning", with(raided, { youngNear = false, isArmed = false }))
			== "Learning",
		"three guns first"
	)
	assert(
		FirstRound.Next("Learning", with(raided, { youngNear = false, raidAgo = 3 })) == "Learning",
		"they have only begun to come"
	)
	assert(
		FirstRound.Next("Learning", with(raided, { elapsed = FirstRound.TreasureBy })) == "Treasure"
	)
end)

test("a raid from the round before is no news", function()
	local again = with(BUSY, { elapsed = 40, raidAgo = 500, isArmed = true })
	assert(FirstRound.Next("Learning", again) == "Learning")
end)

test("against a person no young come ahead, so guns enough and a little time will do", function()
	local ready = with(BUSY, { isArmed = true, elapsed = FirstRound.NoYoungBy })
	assert(FirstRound.Next("Learning", ready) == "Treasure")
	assert(FirstRound.Next("Learning", with(ready, { elapsed = 60 })) == "Learning")
	assert(FirstRound.NoYoungBy > EarlyRaid.Waves[1].after + 5, "it would not wait for them")
	assert(FirstRound.TreasureBy > EarlyRaid.Waves[1].anyway, "nor for the latest of them")
end)

test("then the rest, once a treasure has gone or nobody goes for it", function()
	assert(FirstRound.Next("Treasure", BUSY) == "Treasure")
	assert(FirstRound.Next("Treasure", with(BUSY, { treasures = 1 })) == "Open", "one has gone")
	local slow = with(BUSY, { stageSeconds = FirstRound.TreasureSeconds })
	assert(FirstRound.Next("Treasure", slow) == "Open", "not interested")
	assert(FirstRound.Next("Treasure", with(slow, { treasureDistance = 200 })) == "Treasure")
	slow.stageSeconds = FirstRound.TreasureMost
	assert(FirstRound.Next("Treasure", with(slow, { treasureDistance = 200 })) == "Open")
	local none = with(BUSY, { elapsed = 200, treasures = 0, treasuresBefore = 0 })
	assert(FirstRound.Next("Learning", none) == "Open", "there is none")
end)

test("a kaiju learns its buttons until it has evolved", function()
	local kaiju = with(BUSY, { isKaiju = true, factoryOpen = false, elapsed = 300 })
	assert(FirstRound.Next("First", kaiju) == "Learning")
	assert(FirstRound.Next("Learning", kaiju) == "Learning")
	assert(FirstRound.Next("Learning", with(kaiju, { hasEvolved = true })) == "Treasure")
end)

test("each stage shows one thing more, and whoever knows the game sees everything", function()
	local shown = {
		First = {},
		Learning = { "Sites" },
		Treasure = { "Sites", "Treasure" },
		Open = { "Sites", "Treasure", "Wild", "Supplies" },
	}
	for _, thing in { "Sites", "Treasure", "Wild", "Supplies" } do
		for stage, things in shown do
			assert(
				FirstRound.Shows(stage, thing) == (table.find(things, thing) ~= nil),
				`{thing} at {stage}`
			)
		end
		assert(FirstRound.Shows(nil, thing), thing)
	end
end)

test("ROAR and PACK come when there is a use for them, and TAUNT in the second round", function()
	for _, id in { "roar", "brood", "taunt", "smash" } do
		assert(FirstRound.HasButton(nil, id, false, false), "whoever knows the game has it all")
	end
	for _, stage in { "First", "Learning", "Treasure", "Open" } do
		assert(FirstRound.HasButton(stage, "smash", false, false))
		assert(not FirstRound.HasButton(stage, "taunt", true, true))
		for _, id in { "roar", "brood" } do
			assert(not FirstRound.HasButton(stage, id, false, false), id)
			assert(FirstRound.HasButton(stage, id, true, false), "it has evolved")
			assert(FirstRound.HasButton(stage, id, false, true), "it was on the card")
		end
	end
end)

test("the card: guns, the shop, no errands, a treasure, and then the wild place", function()
	local ready = card({ stage = "Learning", points = 20 })
	assert(ready.id == "ready", ready.id)
	assert(card({ stage = "Learning", points = 100 }).id == "army", "the city comes first")
	assert(card({ stage = "Treasure", points = 100 }).id == "army", "before any treasure")
	local step = card({ stage = "Learning", gunsHeld = 1, freeGun = Vector3.new(9, 0, 0) })
	assert(step.id == "guns", step.id)
	-- Whatever is unfinished: a gun, a tank to drive, points to spend.
	step = card({
		stage = "Treasure",
		gunsHeld = 1,
		freeGun = Vector3.new(9, 0, 0),
		hasDriven = false,
	})
	assert(step.id == "treasure" and step.title == "TREASURE AT THE CRASHED PLANE", step.title)
	assert(step.detail:find("before the kaiju") and #step.detail <= 80, step.detail)
	assert(card({ stage = "Treasure", factoryOpen = false }).id == "factory", "that comes first")
	local none = with(CARD, { stage = "Open", points = 20 })
	none.treasure = nil
	step = GuideRules.Commander(none :: any)
	assert(step.id == "wild", step.id)
end)

test("a ring that somebody new stands in is on the card, whatever the stage", function()
	local treasure = with(CARD.treasure, { inRing = true })
	assert(card({ stage = "Learning", treasure = treasure }).title == "TAKE THE TREASURE")
	local wild = with(CARD.wild, { inRing = true })
	assert(card({ stage = "Learning", wild = wild }).title == "HOLD THE RING")
end)

test("nobody is sent into the country with the kaiju on its way", function()
	for _, stage in { "Treasure", "Open" } do
		local near = { stage = stage, isYoung = false, kaijuToCore = 1000 }
		local id = card(near).id
		assert(id ~= "treasure" and id ~= "wild", `{stage}: {id}`)
		assert(card(with(near, { kaijuToCore = 2000 })).id == "treasure", stage)
		local nearly = with(CARD.treasure, { distance = 200 })
		assert(card(with(near, { treasure = nearly })).id == "treasure", "nearly there")
	end
end)

test("the second lot of young does not call anybody back from a treasure", function()
	local far =
		{ stage = "Treasure", points = 20, young = Vector3.new(900, 0, 0), youngDistance = 900 }
	assert(card(far).id == "treasure", card(far).id)
	assert(card(with(far, { youngDistance = 80 })).id == "young", "they are at their feet")
	assert(card(with(far, { stage = "Open" })).id == "young", "not on the way to anything")
end)

test("the first few young are on the card, but not in the middle of a capture", function()
	local at = {
		stage = "First",
		factoryOpen = false,
		factoryDistance = 40,
		young = Vector3.new(30, 0, 0),
		youngDistance = 60,
	}
	assert(card(with(at, { factoryDistance = 300 })).id == "young")
	assert(card(at).id == "young", "at the ring, and nothing begun")
	assert(card(with(at, { factoryProgress = 0.3 })).id == "factory", "finish that first")
	assert(card(with(at, { factoryOpen = true, stage = "Learning" })).id == "young")
end)

test("a kaiju is not sent to a treasure or home before it has evolved", function()
	local state = {
		input = "Gamepad",
		specialName = "Rocks",
		powerName = "Quake",
		hasUsedPower = false,
		canTakeCar = false,
		hasThrownCar = false,
		canCallBrood = false,
		hasCalledBrood = false,
		evolutionReady = false,
		hasBroken = true,
		hasCharged = false,
		hasUsedSpecial = false,
		isYoung = true,
		energy = 40,
		nextEvolutionAt = 140,
		coresLeft = 3,
		coresTotal = 3,
		coreDistance = 1500,
		settlementName = "Millbrook",
		settlementDistance = 300,
		treasure = CARD.treasure,
		wild = CARD.wild,
	}
	state.treasure = with(state.treasure, { distance = 900 }) :: any
	local function id(stage: string?): string
		return GuideRules.Kaiju(with(state, { stage = stage })).id
	end
	assert(id("Learning") == "charge", id("Learning"))
	assert(id("Treasure") == "treasure", id("Treasure"))
	assert(id("Open") == "wild" and id(nil) == "wild", "as it is for everybody")
end)

test("a first round against the computer, second by second", function()
	local stage, stageAt = "First", 0
	local seen = {} :: { string }
	for now = 0, 260 do
		-- The first few young from 0:20 to 0:28. The factory at 0:38, guns at 0:46, 0:54 and
		-- 1:02, more young from 1:05 to 1:25, the
		-- treasure at 2:10. The kaiju evolves at 2:40 and arrives at 3:40. What there is to spend
		-- is spent at 1:35.
		local guns = math.clamp((now - 38) // 8, 0, 3)
		local isGreeted = now >= 20 and now < 28
		local hasYoung = isGreeted or (now >= 65 and now < 85)
		local left = if now >= 130 then 1 else 2
		local after = FirstRound.Next(stage, {
			isKaiju = false,
			elapsed = now,
			stageSeconds = now - stageAt,
			factoryOpen = now >= 38,
			isArmed = guns >= 3,
			raidAgo = if now >= 65 then now - 65 else nil,
			youngNear = hasYoung,
			hasEvolved = false,
			treasures = left,
			treasuresBefore = 2,
			treasureDistance = 1500,
		})
		if after ~= stage then
			stage, stageAt = after, now
		end
		local id = card({
			stage = stage,
			factoryOpen = now >= 38,
			points = if now < 95 then 150 else 20,
			gunsHeld = guns,
			freeGun = Vector3.new(9, 0, 0),
			young = if hasYoung then Vector3.new(40, 0, 0) else nil,
			youngDistance = if hasYoung then 40 else nil,
			isYoung = now < 160,
			kaijuToCore = if now < 160 then 2500 else 2500 - (now - 160) * 32,
			current = seen[#seen],
			-- The other one is on the far side of the map.
			treasure = with(CARD.treasure, { distance = if now >= 130 then 4000 else 1500 }),
		}).id
		if id ~= seen[#seen] then
			table.insert(seen, id)
		end
	end
	local order = table.concat(seen, " ")
	assert(
		order:find("^factory young factory guns army young army treasure wild") ~= nil
			and order:find("fight") ~= nil,
		order
	)
end)

print(`FIRST ROUND: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
