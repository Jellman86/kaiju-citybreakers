--!strict

-- When the computer's kaiju runs from a city, how it is chased and how it comes back: the
-- rules by themselves (KaijuRetreat), what the mind makes of them (KaijuMind), and whether
-- there is anywhere to go on the three real maps (Refuges, KaijuNavigator).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/kaiju_retreat.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local WorldPlan = require("./support/plan")()
local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local function load(path: string, more: { [string]: any }?): any
	local env = { Vector3 = Vector3, CFrame = CFrame } :: { [string]: any }
	for name, value in more or {} do
		env[name] = value
	end
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = setmetatable(env, { __index = _G }) :: any,
	})()
end

local RetreatRules = load("src/shared/RetreatRules.luau")
local Config = load("src/shared/Config.luau")
local KaijuRest = load("src/shared/KaijuRest.luau")
local KaijuRetreat = load("src/server/World/KaijuRetreat.luau")
local KaijuMind = load("src/server/World/KaijuMind.luau")
local Refuges = load("src/server/World/Refuges.luau")
local KaijuNavigator = load("src/server/World/KaijuNavigator.luau", {
	game = {
		GetService = function(): any
			return { Shared = { World = { WorldPlan = "WorldPlan" } } }
		end,
	},
	require = function(): any
		return WorldPlan
	end,
	task = { wait = function() end },
})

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

local function flat(a: any, b: any): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

-- A round city at the middle of nowhere, a kaiju in it that walks where it is told and
-- heals as KaijuRest has it, and guns. Steps through the real mind.
local STEP = 0.25
local MAX = 10000

type World = { [string]: any }

local function sidesOf(center: any, radius: number): { any }
	local sides = {}
	for index = 1, 12 do
		local angle = index / 12 * math.pi * 2
		table.insert(
			sides,
			center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * (radius * 1.1 + 170)
		)
	end
	return sides
end

local function city(id: string, center: any, changes: { [string]: any }?): any
	local made: { [string]: any } = {
		cityId = id,
		position = center,
		middle = center,
		radius = 400,
		coreHealth = 600,
		coreMaxHealth = 600,
		coreState = "Intact",
		perk = "None",
		coreStructureId = `core_{id}`,
		station = {
			position = center + Vector3.new(180, 0, 0),
			structureId = `station_{id}`,
			left = 1,
		},
		sides = sidesOf(center, 400),
		defencePower = 40,
		commanderCount = 1,
	}
	for key, value in changes or {} do
		made[key] = value
	end
	return made
end

local function gun(id: string, position: any, changes: { [string]: any }?): any
	local made: { [string]: any } = {
		id = id,
		kind = "Turret",
		subKind = "Cannon",
		position = position,
		velocity = Vector3.zero,
		radius = 8,
		health = 300,
		maxHealth = 300,
		dps = 30,
		burstDamage = 30,
		range = 300,
		tier = 1,
		isPiloted = false,
		isAirborne = false,
		altitudeOffset = 0,
		recentlyFiredAtKaiju = false,
		hasSpawnShield = false,
	}
	for key, value in changes or {} do
		made[key] = value
	end
	return made
end

local REFUGES = {
	{ id = "Home", kind = "Lair", position = Vector3.new(0, 0, 1700) },
	{ id = "Wood", kind = "Wild", position = Vector3.new(1500, 0, 300) },
	{ id = "Meadow", kind = "Open", position = Vector3.new(-1200, 0, -400) },
}

local function newWorld(kindId: string, changes: { [string]: any }?): World
	local cfg = table.clone(Config.AiKaiju)
	cfg.BeamRange = Config.Combat.BeamRange
	cfg.StrikeReach = 62
	cfg.QuakeInnerRadius = 74
	cfg.QuakeOuterRadius = 104
	local retreat = KaijuRetreat.new(RetreatRules.For(kindId))
	local world: World = {
		kindId = kindId,
		retreat = retreat,
		mind = KaijuMind.new(
			kindId,
			if kindId == "tecton" or kindId == "perigon" then "Quake" else "Beam",
			cfg,
			7,
			retreat
		),
		now = 300,
		position = Vector3.new(200, 0, 150),
		forward = Vector3.new(1, 0, 0),
		health = 0.62,
		timeLeft = 500,
		cities = { city("Alpha", Vector3.zero) },
		threats = {
			gun("turret:a", Vector3.new(330, 0, 200)),
			gun("turret:b", Vector3.new(90, 0, 60)),
		},
		refuges = REFUGES,
		commanders = 1,
		-- Shares of its health a second, in the city, on the way and at rest.
		cityHurt = 0.01,
		roadHurt = 0,
		restHurt = 0,
		by = "turret:a",
		canMove = true,
		hurtAt = -100,
		log = {},
		peak = 0,
	}
	for key, value in changes or {} do
		world[key] = value
	end
	return world
end

-- One look and what comes of it.
local function look(world: World, extra: { [string]: any }?): any
	world.now += STEP
	world.timeLeft -= STEP
	local stage = world.retreat:Stage()
	local inCity = false
	for _, place in world.cities do
		inCity = inCity
			or (place.coreState ~= "Destroyed" and flat(world.position, place.position) < 570)
	end
	local rate = if inCity
		then world.cityHurt
		elseif stage == "Resting" then world.restHurt
		else world.roadHurt
	local lost = math.min(world.health, rate * STEP)
	world.health -= lost
	if lost > 0 then
		world.hurtAt = world.now
	end
	local heals = if world.health <= 0
		then 0
		else KaijuRest.Rate(not inCity, world.now - world.hurtAt, true)
	local ceiling = world.retreat:Ceiling() or 1
	world.health = math.max(world.health, math.min(ceiling, world.health + heals * STEP))
	local obs: { [string]: any } = {
		now = world.now,
		dt = STEP,
		position = world.position,
		forward = world.forward,
		health = world.health * MAX,
		maxHealth = MAX,
		roundTimeLeft = world.timeLeft,
		isBusy = false,
		isStaggered = false,
		isSlowed = false,
		recentDamage = lost * MAX,
		recentDamageSources = if lost > 0 then { { id = world.by, amount = lost * MAX } } else {},
		commanderCount = world.commanders,
		activeTurretCount = 6,
		cooldowns = {
			smashReadyAt = 0,
			specialReadyAt = math.huge,
			chargeReadyAt = math.huge,
			commanderReadyAt = 0,
		},
		cities = world.cities,
		towns = {},
		threats = world.threats,
		buildings = {},
		refuges = world.refuges,
	}
	for key, value in extra or {} do
		obs[key] = value
	end
	local decision = world.mind:Step(obs)
	assert(decision.paceScale >= 1 and decision.paceScale <= 2, "pace")
	assert(math.abs(decision.facing.Magnitude - 1) < 0.01, "facing")
	world.forward = decision.facing
	if decision.retreat and world.canMove and decision.action == "Move" and not obs.isBusy then
		local goal = decision.moveTarget or world.position + decision.moveDirection * 100
		local way = (goal - world.position) * Vector3.new(1, 0, 1)
		local stride = 31 * decision.paceScale * STEP
		if way.Magnitude > stride then
			world.position += way.Unit * stride
		end
	end
	if decision.retreat ~= world.stage then
		world.stage = decision.retreat
		table.insert(world.log, {
			stage = decision.retreat,
			at = world.now,
			health = world.health,
			position = world.position,
		})
	end
	if decision.retreat then
		world.peak = math.max(world.peak, world.health)
	end
	return decision
end

local function run(world: World, seconds: number, extra: { [string]: any }?): any
	local decision
	for _ = 1, math.floor(seconds / STEP) do
		decision = look(world, extra)
		if world.health <= 0 then
			break
		end
	end
	return decision
end

local function untilStage(world: World, stage: string?, seconds: number, extra: any?): any?
	for _ = 1, math.floor(seconds / STEP) do
		local decision = look(world, extra)
		if decision.retreat == stage then
			return decision
		elseif world.health <= 0 then
			return nil
		end
	end
	return nil
end

test("a kaiju that loses badly in a city roars and runs", function()
	local world = newWorld("brontide")
	local decision = untilStage(world, "Running", 40)
	assert(decision, `still there with {world.health}`)
	assert(decision.roar and decision.mode == "Flee" and decision.action == "Move")
	assert(decision.paceScale > 1.5 and decision.usePathfinder, "it runs")
	assert(world.health > 0.4 and world.health < 0.55, `{world.health}`)
end)

test("one that is winning stays, however much it hurts", function()
	local world = newWorld("brontide")
	for _ = 1, 160 do
		world.cities[1].coreHealth = math.max(240, world.cities[1].coreHealth - 4)
		if world.cities[1].station then
			world.cities[1].station.left = math.max(0, world.cities[1].station.left - 0.02)
		end
		assert(look(world).retreat == nil, `it ran at {world.health}`)
		if world.health < 0.3 then
			break
		end
	end
	assert(world.health < 0.45, "it was hurt enough to")
end)

test("a slow trickle and a healthy kaiju are no reason to run", function()
	local slow = newWorld("brontide", { health = 0.4, cityHurt = 0.0008 })
	run(slow, 60)
	assert(#slow.log == 0, "nothing much was happening")
	local whole = newWorld("brontide", { health = 1, cityHurt = 0.01 })
	run(whole, 40)
	assert(#whole.log == 0, `it had {whole.health}`)
end)

test("never with the core nearly down, in the last minutes, or while it is young", function()
	local core = city("Alpha", Vector3.zero, { coreHealth = 200 })
	core.station = nil
	local cases: { [string]: any } = {
		finishing = { world = { cities = { core } } },
		late = { world = { timeLeft = 149 } },
		young = { world = {}, extra = { isYoung = true } },
	}
	for name, case in cases do
		local world = newWorld("brontide", case.world)
		run(world, 45, case.extra)
		assert(#world.log == 0, name)
	end
end)

test("a kaiju nearly finished off stays and goes down, in a city or out of it", function()
	local world = newWorld("brontide", { health = 0.13 })
	run(world, 30)
	assert(#world.log == 0 and world.health <= 0, `{world.health}`)
	local out = newWorld("brontide", {
		position = Vector3.new(0, 0, 1000),
		health = 0.3,
		roadHurt = 0.02,
	})
	out.canMove = false
	run(out, 40)
	assert(#out.log == 0 and out.health <= 0, "it was in the open")
end)

test("left alone it heals to its ceiling and is back in forty to sixty seconds", function()
	for _, kindId in { "brontide", "tecton", "maelgrim", "perigon" } do
		local world = newWorld(kindId)
		assert(untilStage(world, "Running", 60), kindId)
		assert(untilStage(world, "Resting", 50), `{kindId} never got there`)
		local chase = world.log[2].at - world.log[1].at
		assert(chase > 15 and chase < 45, `{kindId} ran for {chase}`)
		assert(untilStage(world, "Returning", 60), `{kindId} never came back`)
		local gone = world.log[3].at - world.log[1].at
		assert(gone >= 36 and gone <= 61, `{kindId} was gone for {gone}`)
		local rules = RetreatRules.For(kindId)
		assert(world.peak <= rules.Ceiling + 0.001, `{kindId} healed to {world.peak}`)
		assert(world.peak > rules.Ceiling - 0.12, `{kindId} only healed to {world.peak}`)
		assert(untilStage(world, nil, 80), `{kindId} never arrived`)
	end
end)

test("chased, it heals much less and gets up sooner", function()
	local alone, chased =
		newWorld("tecton"), newWorld("tecton", { roadHurt = 0.004, restHurt = 0.006 })
	for _, world in { alone, chased } do
		assert(untilStage(world, "Running", 60))
		assert(untilStage(world, "Returning", 90))
	end
	assert(
		chased.health < alone.health - 0.15,
		`{chased.health} chased and {alone.health} left alone`
	)
	local hard = newWorld("tecton", { roadHurt = 0.004, restHurt = 0.02 })
	assert(untilStage(hard, "Resting", 90))
	local at = hard.now
	assert(untilStage(hard, "Returning", 30))
	assert(hard.now - at < 8, `it sat there for {hard.now - at}`)
end)

test("a good enough chase finishes it off", function()
	local world = newWorld("brontide", { roadHurt = 0.02, restHurt = 0.03 })
	run(world, 200)
	assert(world.health <= 0, `{world.health}`)
end)

test("it runs twice at the most, and not twice running", function()
	local world = newWorld("brontide", { timeLeft = 3000 })
	local runs = {} :: { number }
	for _ = 1, 4 do
		if untilStage(world, "Running", 200) then
			table.insert(runs, world.now)
			assert(untilStage(world, nil, 200), "it got lost")
			local back = world.now
			-- It fights where it is put; what it breaks is not looked at here.
			world.position = Vector3.new(-150, 0, 100)
			world.health = 0.6
			local again = untilStage(world, "Running", 40)
			assert(not again or world.now - back > 40, "it had only just come back")
			if again then
				table.insert(runs, world.now)
				assert(untilStage(world, nil, 200))
				world.position = Vector3.new(-150, 0, 100)
				world.health = 0.6
			end
		end
	end
	assert(world.retreat:Times() == 2, `{world.retreat:Times()} times`)
end)

test("it comes back from another side with something else in mind", function()
	local world = newWorld("brontide", { timeLeft = 3000 })
	local came = world.position
	assert(untilStage(world, "Running", 60))
	assert(untilStage(world, "Returning", 90))
	local decision = untilStage(world, nil, 90)
	assert(decision, "it never got there")
	local cosine = (world.position.Unit):Dot(came.Unit)
	assert(cosine < 0.6, `from the same side: {cosine}`)
	-- One gun did all the harm, so that is where it goes.
	assert(world.mind._cityStage == "Rampage" and world.mind._grudge["turret:a"], "not the guns")
	local goes = look(world)
	assert(goes.moveTarget and flat(goes.moveTarget, Vector3.new(330, 0, 200)) < 1, "not to it")

	world.position, world.health = Vector3.new(-200, 0, 100), 0.95
	assert(untilStage(world, "Running", 90), "a second time")
	assert(untilStage(world, "Returning", 90))
	assert(untilStage(world, nil, 90))
	assert(world.mind._cityStage == "Core", "the power station is next")
end)

test("somebody close who hurts it gets one blow, and then it goes on", function()
	local world = newWorld("brontide")
	assert(untilStage(world, "Running", 60))
	run(world, 14)
	local tank = gun("veh:1", Vector3.zero, { kind = "Vehicle", recentlyFiredAtKaiju = true })
	table.insert(world.threats, tank)
	local blows, stood, from = 0, 0, world.position
	tank.position = world.position - world.forward * 45
	for _ = 1, 20 do
		local decision = look(world)
		blows += if decision.action == "Smash" then 1 else 0
		stood += if decision.action ~= "Move" then 1 else 0
		if blows == 1 and decision.action == "Move" then
			break
		end
		assert(blows <= 1, "it stayed to fight")
	end
	assert(blows == 1, "it took it lying down")
	assert(stood * STEP <= 2.5, `it stood for {stood * STEP} seconds`)
	run(world, 4)
	assert(flat(world.position, from) > 120, "and did not go on")
	-- A gunship over its head is out of reach, and no reason to stop.
	tank.isAirborne, tank.altitudeOffset = true, 120
	for _ = 1, 12 do
		tank.position = world.position
		assert(look(world).action ~= "Smash")
	end
end)

test("dead or absent commanders change nothing about it", function()
	for _, count in { 0, 1, 4 } do
		local world = newWorld("maelgrim", { commanders = count, threats = {}, by = "turret:gone" })
		assert(untilStage(world, "Running", 60), `{count}`)
		assert(untilStage(world, "Returning", 90), `{count}`)
		assert(untilStage(world, nil, 90), `{count}`)
	end
end)

test("with nowhere to go it fights on, and that is not one of its two", function()
	local world = newWorld("brontide", { refuges = {} })
	run(world, 45)
	assert(#world.log == 0 and world.retreat:Times() == 0)
	local far = newWorld("brontide", {
		refuges = {
			{ id = "Near", kind = "Open", position = Vector3.new(500, 0, 300) },
			{ id = "Far", kind = "Lair", position = Vector3.new(0, 0, 6000) },
		},
	})
	run(far, 45)
	assert(#far.log == 0, "one is in the city and the other across the map")
end)

test("it does not run into another city, nor past one if it can help it", function()
	local beta = city("Beta", Vector3.new(0, 0, 1700))
	local world =
		newWorld("tecton", { cities = { city("Alpha", Vector3.zero), beta }, health = 0.44 })
	world.cities[1].defencePower = 10
	assert(untilStage(world, "Running", 60), "it never ran")
	assert(untilStage(world, "Resting", 60))
	assert(flat(world.position, beta.position) > 700, "it went to rest in Beta")
end)

test("the city it meant to come back to may be gone by then, or every city", function()
	local alpha, beta = city("Alpha", Vector3.zero), city("Beta", Vector3.new(0, 0, -3500))
	local world = newWorld("tecton", { cities = { alpha, beta }, health = 0.44 })
	assert(untilStage(world, "Running", 60))
	assert(untilStage(world, "Resting", 60))
	alpha.coreState = "Destroyed"
	run(world, 200)
	assert(world.mind:GetTargetCityId() == "Beta", tostring(world.mind:GetTargetCityId()))
	local last = newWorld("tecton", { health = 0.44 })
	assert(untilStage(last, "Resting", 90))
	last.cities[1].coreState = "Destroyed"
	run(last, 90)
	assert(last.retreat:Stage() == nil, "it waits for ever")
end)

test("wedged, it tries another way and then turns and fights", function()
	local world = newWorld("brontide", { canMove = false })
	assert(untilStage(world, "Running", 60))
	local goals = {}
	local count = 0
	for _ = 1, 400 do
		local decision = look(world)
		if decision.retreat ~= "Running" then
			break
		end
		local goal = tostring(decision.moveTarget)
		if not goals[goal] then
			goals[goal] = true
			count += 1
		end
	end
	assert(count >= 2, `{count} ways tried`)
	assert(world.retreat:Stage() == nil, "it is still trying")
end)

test("wedged in open country it rests where it is, and on the way back it gives up", function()
	local world = newWorld("brontide")
	assert(untilStage(world, "Running", 60))
	run(world, 13)
	world.canMove = false
	assert(untilStage(world, "Resting", 20), "it pushed at a cliff")
	assert(untilStage(world, "Returning", 60))
	assert(untilStage(world, nil, 20), "it pushed at a cliff on the way back")
end)

test("being thrown, floored or held is not being stuck", function()
	local world = newWorld("brontide")
	assert(untilStage(world, "Running", 60))
	local goal = look(world).moveTarget
	world.canMove = false
	run(world, 7, { isBusy = true })
	run(world, 7, { isStaggered = true })
	run(world, 5, { isBusy = true })
	local decision = look(world)
	assert(decision.retreat == "Running" and flat(decision.moveTarget, goal) < 1, "it gave up")
end)

test("what hurts it in the middle of an attack is counted too", function()
	local world = newWorld("tecton", { restHurt = 0.03 })
	assert(untilStage(world, "Resting", 100))
	run(world, 3.5, { isBusy = true })
	assert(look(world).retreat == "Returning", "it did not notice")
end)

test("with little time left it does not sit about", function()
	local world = newWorld("tecton", { timeLeft = 175 })
	assert(untilStage(world, "Running", 24), "it had time to")
	untilStage(world, "Resting", 60)
	world.timeLeft = 70
	assert(look(world).retreat == "Returning")
end)

test("it can be made to run at any time, for trying it out", function()
	local world = newWorld("brontide", { cityHurt = 0, health = 0.42 })
	run(world, 5)
	assert(#world.log == 0)
	world.mind:ForceRetreat()
	assert(look(world).retreat == "Running")
	local plain = KaijuMind.new("brontide", "Beam", Config.AiKaiju, 1)
	plain:ForceRetreat()
end)

test("each of them has a mood of its own", function()
	local tecton, brontide = RetreatRules.For("tecton"), RetreatRules.For("brontide")
	local maelgrim, perigon = RetreatRules.For("maelgrim"), RetreatRules.For("perigon")
	assert(tecton.Line < brontide.Line, "Tecton is the stubborn one")
	assert(brontide.BackBy < tecton.BackFrom, "Brontide is back first")
	assert(maelgrim.OtherSide > brontide.OtherSide, "Maelgrim is the sly one")
	assert(perigon.Ideal > brontide.Ideal, "Perigon leaps further")
	for _, rules in { tecton, brontide, maelgrim, perigon } do
		assert(rules.Ceiling >= 0.7 and rules.Ceiling <= 0.8 and rules.Most == 2)
	end
end)

-- The real maps.
local LAIRS =
	{ StormPeak = "brontide", Quarry = "tecton", Rift = "maelgrim", GreatCrater = "perigon" }
local navigators: { [string]: any } = {}
for _, region in WorldPlan.Regions do
	navigators[region.id] = KaijuNavigator.new(region)
	navigators[region.id]:Prepare()
end

local function walk(region: string, from: any, to: any): number?
	local path = navigators[region]:FindPath(from, to, function()
		return true
	end)
	-- One point is what it gives back when it has found no way.
	if #path < 2 then
		return nil
	end
	local length, last = 0, from
	for _, point in path do
		length += flat(point, last)
		last = point
	end
	return length
end

test("a kaiju wades beside a bridge, and not between its towers", function()
	local spans = 0
	for _, highway in WorldPlan.Get().highways do
		local first, last = nil :: any, nil :: any
		for _, point in highway.points do
			if point.bridge then
				first, last = first or point.position, point.position
			end
		end
		if not first then
			continue
		end
		spans += 1
		local along = ((last - first) * Vector3.new(1, 0, 1)).Unit
		local navigator = navigators[WorldPlan.RegionAt(first.X).id]
		for _, way in { 1, -1 } do
			local from, to = first - along * 260, last + along * 260
			local path = navigator:FindPath(
				if way > 0 then from else to,
				if way > 0 then to else from,
				function()
					return true
				end
			)
			assert(#path >= 2, "no way over the river")
			local before = path[1]
			for _, point in path do
				for step = 0, 12 do
					local at = before:Lerp(point, step / 12)
					for _, tower in { first, first:Lerp(last, 0.5), last } do
						assert(flat(at, tower) > highway.halfWidth, `{at} is on the bridge`)
					end
				end
				before = point
			end
		end
	end
	assert(spans > 0, "there is a bridge on the island")
end)

test("from every city there is a way to a refuge, twice, and one back from another side", function()
	for lairId, kindId in LAIRS do
		local lair = WorldPlan.Lairs[lairId]
		local rules = RetreatRules.For(kindId)
		local refuges = Refuges.For(WorldPlan, lairId)
		for _, place in WorldPlan.CitiesOf(lair.region) do
			local sides = Refuges.Sides(WorldPlan, place)
			assert(#sides >= 4, `{place.cityId}: {#sides} ways in`)
			local all = {}
			for _, other in WorldPlan.CitiesOf(lair.region) do
				table.insert(all, {
					id = other.cityId,
					center = other.center,
					radius = other.radius,
					left = 1,
					isFinishing = false,
					hasStation = true,
					sides = Refuges.Sides(WorldPlan, other),
				})
			end
			local own = all[1]
			for _, other in all do
				own = if other.id == place.cityId then other else own
			end
			local retreat = KaijuRetreat.new(rules)
			local position = place.corePosition
			local cameFrom = place.center
				+ ((lair.center - place.center) * Vector3.new(1, 0, 1)).Unit * place.radius
			local function view(changes: { [string]: any }): any
				local seen: { [string]: any } = {
					now = 0,
					position = position,
					health = 0.4,
					lost = 0,
					isYoung = false,
					isHeld = false,
					city = own,
					cities = all,
					refuges = refuges,
					hurt = {},
					placeOf = function(): any
						return nil
					end,
				}
				for key, value in changes do
					seen[key] = value
				end
				return seen
			end
			retreat:Step(view({ position = cameFrom }))
			for turn = 1, 2 do
				retreat:Force()
				local now = turn * 1000
				local order = retreat:Step(view({ now = now }))
				assert(order, `{place.cityId}: nowhere to run the {turn}. time`)
				local length = walk(lair.region, position, order.goal)
				assert(length, `{place.cityId}: no way to {order.goal}`)
				local seconds = length / (31 * rules.Pace)
				print(
					`        {kindId} from {place.cityId}: {math.round(length)} studs, {math.round(
						seconds
					)} s on foot`
				)
				assert(seconds > 15 and seconds < 52, `{place.cityId}: {seconds} seconds`)
				retreat:Step(view({ now = now + 1, position = order.goal, health = rules.Ceiling }))
				local back = retreat:Step(
					view({ now = now + 70, position = order.goal, health = rules.Ceiling })
				)
				assert(back and back.stage == "Returning", `{place.cityId}: not coming back`)
				local round = walk(lair.region, order.goal, back.goal)
				assert(round, `{place.cityId}: no way back to {back.goal}`)
				assert(round / (31 * rules.BackPace) < 65, `{place.cityId}: {round} studs back`)
				local a = ((cameFrom - place.center) * Vector3.new(1, 0, 1)).Unit
				local b = ((back.goal - place.center) * Vector3.new(1, 0, 1)).Unit
				local apart = math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
				assert(apart > 25, `{place.cityId}: {apart} degrees round`)
				-- It is there.
				retreat:Step(
					view({ now = now + 100, position = back.goal, health = rules.Ceiling })
				)
				retreat:Step(view({ now = now + 101, position = cameFrom }))
			end
		end
	end
end)

test("nowhere it goes to rest is near a city, a town or a treasure", function()
	for lairId in LAIRS do
		for _, refuge in Refuges.For(WorldPlan, lairId) do
			local at = refuge.position
			assert(WorldPlan.IsClearOfCities(at, KaijuRest.Margin), refuge.id)
			for _, treasure in WorldPlan.TreasuresOf(WorldPlan.Lairs[lairId].region) do
				assert(flat(at, treasure.center) > 200, `{refuge.id} is at {treasure.id}`)
			end
		end
	end
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
