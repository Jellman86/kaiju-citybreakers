--!strict

-- Exercises the pure KaijuMind decision module outside Studio using Lune.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame

local function loadModule(path: string): any
	local source = fs.readFile(path)
	local env = setmetatable({
		Vector3 = Vector3,
		CFrame = CFrame,
	}, { __index = _G })
	local loaded = luau.load(source, { debugName = path, environment = env })
	return loaded()
end

local Config = loadModule("src/shared/Config.luau")
local KaijuMind = loadModule("src/server/World/KaijuMind.luau")

local function makeMindConfig(): { [string]: any }
	local cfg = table.clone(Config.AiKaiju)
	cfg.BeamRange = Config.Combat.BeamRange
	cfg.StrikeReach = 40
	cfg.QuakeInnerRadius = Config.Combat.QuakeRings[2].radius
	cfg.QuakeOuterRadius = Config.Combat.QuakeRings[3].radius
	return cfg
end

local function isFinite(n: any): boolean
	return type(n) == "number" and n == n and n > -math.huge and n < math.huge
end

local function isFiniteVec(v: any): boolean
	return typeof(v) == "Vector3" and isFinite(v.X) and isFinite(v.Y) and isFinite(v.Z)
end

local function assertDecisionValid(decision: any, context: string)
	assert(type(decision) == "table", `{context}: decision must be a table`)
	assert(isFiniteVec(decision.moveDirection), `{context}: moveDirection NaN or invalid`)
	assert(isFiniteVec(decision.facing), `{context}: facing NaN or invalid`)
	assert(isFiniteVec(decision.aimPosition), `{context}: aimPosition NaN or invalid`)
	if decision.moveTarget ~= nil then
		assert(isFiniteVec(decision.moveTarget), `{context}: moveTarget NaN or invalid`)
	end
	assert(
		decision.facing.Magnitude > 0.9 and decision.facing.Magnitude < 1.1,
		`{context}: facing not unit`
	)
	assert(
		isFinite(decision.cooldownScale) and decision.cooldownScale > 0,
		`{context}: cooldownScale invalid`
	)
	assert(
		isFinite(decision.paceScale) and decision.paceScale >= 1 and decision.paceScale <= 2,
		`{context}: paceScale invalid`
	)
	assert(isFinite(decision.aimErrorRadians), `{context}: aimErrorRadians invalid`)
	assert(isFinite(decision.aimLeadSeconds), `{context}: aimLeadSeconds invalid`)
	assert(isFinite(decision.reactionLagSeconds), `{context}: reactionLagSeconds invalid`)
	assert(isFinite(decision.beamDurationSeconds), `{context}: beamDurationSeconds invalid`)
end

local function makeCity(id: string, pos: any, overrides: { [string]: any }?): { [string]: any }
	local city = {
		cityId = id,
		position = pos,
		radius = 360,
		coreHealth = 600,
		coreMaxHealth = 600,
		coreState = "Intact",
		perk = "TurretOvercharge",
		coreStructureId = `core_{id}`,
		defencePower = 40,
		commanderCount = 1,
	}
	if overrides then
		for k, v in overrides do
			city[k] = v
		end
	end
	return city
end

local function makeThreat(id: string, overrides: { [string]: any }?): { [string]: any }
	local threat = {
		id = id,
		kind = "Vehicle",
		subKind = "Tank",
		position = Vector3.new(100, 15, 0),
		velocity = Vector3.zero,
		radius = 8,
		health = 180,
		maxHealth = 180,
		dps = 11,
		burstDamage = 26,
		range = 240,
		tier = 1,
		isPiloted = false,
		isAirborne = false,
		altitudeOffset = 0,
		supportStructureId = nil,
		supportPosition = nil,
		supportRadius = nil,
		recentlyFiredAtKaiju = false,
		hasSpawnShield = false,
		cityId = nil,
	}
	if overrides then
		for k, v in overrides do
			threat[k] = v
		end
	end
	return threat
end

local function makeBaseObs(overrides: { [string]: any }?): { [string]: any }
	local obs = {
		now = 20,
		dt = 0.15,
		position = Vector3.new(0, 15, 0),
		forward = Vector3.new(1, 0, 0),
		health = 2400,
		maxHealth = 2400,
		roundTimeLeft = 360,
		isBusy = false,
		isStaggered = false,
		isSlowed = false,
		weakSpotEvent = nil,
		recentDamage = 0,
		recentDamageSources = nil,
		commanderCount = 2,
		activeTurretCount = 6,
		cooldowns = {
			smashReadyAt = 0,
			specialReadyAt = 0,
			chargeReadyAt = 0,
			commanderReadyAt = 0,
		},
		cities = {
			makeCity("ArcPowerPlant", Vector3.new(900, 15, 0)),
		},
		towns = {},
		threats = {},
		buildings = {},
	}
	if overrides then
		for k, v in overrides do
			obs[k] = v
		end
	end
	return obs
end

local passed = 0
local failed = 0

local function runTest(name: string, fn: () -> ())
	local ok, err = pcall(fn)
	if ok then
		passed += 1
		print(`[PASS] {name}`)
	else
		failed += 1
		print(`[FAIL] {name}: {err}`)
	end
end

-- 1. Prefers a Siege Tank over a closer Scout drone.
runTest("prefers siege tank to scout", function()
	local mind = KaijuMind.new("brontide", "Beam", makeMindConfig(), 42)
	local scout = makeThreat("veh:scout1", {
		subKind = "Scout",
		position = Vector3.new(60, 40, 0),
		dps = 0,
		burstDamage = 0,
		range = 0,
		isAirborne = true,
		altitudeOffset = 25,
	})
	local siege = makeThreat("veh:siege1", {
		subKind = "SiegeTank",
		position = Vector3.new(135, 15, 10),
		dps = 18,
		burstDamage = 80,
		range = 300,
		recentlyFiredAtKaiju = true,
	})
	local obs = makeBaseObs({
		threats = { scout, siege },
		cooldowns = {
			smashReadyAt = 0,
			specialReadyAt = 100,
			chargeReadyAt = 100,
			commanderReadyAt = 0,
		},
	})
	local decision = mind:Step(obs)
	assertDecisionValid(decision, "siege vs scout")
	assert(
		decision.focusId == "veh:siege1",
		`expected focus veh:siege1, got {tostring(decision.focusId)}`
	)
end)

-- 2. Does not dither between two equal targets over many ticks.
runTest("does not dither between equal targets", function()
	local mind = KaijuMind.new("tecton", "Quake", makeMindConfig(), 101)
	local tankA = makeThreat("veh:tankA", {
		position = Vector3.new(110, 15, -35),
		dps = 14,
		burstDamage = 26,
	})
	local tankB = makeThreat("veh:tankB", {
		position = Vector3.new(110, 15, 35),
		dps = 14,
		burstDamage = 26,
	})
	local firstFocus: string? = nil
	local switches = 0
	for step = 1, 35 do
		local now = 20 + step * 0.15
		-- Slightly jiggle distances symmetrically each tick to try to provoke thrashing.
		local jitter = if step % 2 == 0 then 3 else -3
		tankA.position = Vector3.new(110 + jitter, 15, -35)
		tankB.position = Vector3.new(110 - jitter, 15, 35)
		local obs = makeBaseObs({
			now = now,
			threats = { tankA, tankB },
			cooldowns = {
				smashReadyAt = 100,
				specialReadyAt = 100,
				chargeReadyAt = 100,
				commanderReadyAt = 0,
			},
		})
		local d = mind:Step(obs)
		assertDecisionValid(d, `dither step {step}`)
		if not firstFocus then
			firstFocus = d.focusId
		elseif d.focusId ~= firstFocus then
			switches += 1
			firstFocus = d.focusId
		end
	end
	assert(firstFocus == "veh:tankA" or firstFocus == "veh:tankB", "must focus one of the tanks")
	assert(switches == 0, `expected 0 focus switches between equal tanks, got {switches}`)
end)

-- 3. Tecton holds Quake for a group, fires immediately on a group, and never holds forever.
runTest("holds quake for a group but not forever", function()
	local cfg = makeMindConfig()
	local mind = KaijuMind.new("tecton", "Quake", cfg, 77)
	local loneTank = makeThreat("veh:lone", {
		position = Vector3.new(52, 15, 0),
		dps = 11,
		burstDamage = 26,
	})
	local obs = makeBaseObs({
		now = 20,
		threats = { loneTank },
		cooldowns = {
			smashReadyAt = 25,
			specialReadyAt = 0,
			chargeReadyAt = 100,
			commanderReadyAt = 0,
		},
	})
	local first = mind:Step(obs)
	assertDecisionValid(first, "quake hold initial")
	assert(
		first.action ~= "Quake",
		`expected Tecton to hold quake for one weak tank, got {first.action}`
	)

	-- Keep ticking past QuakeMaxHoldSeconds: Tecton must fire eventually.
	local firedAt: number? = nil
	for step = 1, 50 do
		local now = 20 + step * 0.15
		obs.now = now
		local d = mind:Step(obs)
		assertDecisionValid(d, `quake patience step {step}`)
		if d.action == "Quake" then
			firedAt = now
			break
		end
	end
	assert(firedAt ~= nil, "Tecton never fired quake even after QuakeMaxHoldSeconds")
	assert(
		(firedAt :: number) - 20 >= cfg.QuakeMaxHoldSeconds - 0.2,
		"Tecton fired quake too early"
	)

	-- Against a cluster of three threats, a fresh Tecton fires immediately.
	local mind2 = KaijuMind.new("tecton", "Quake", cfg, 78)
	local groupObs = makeBaseObs({
		now = 20,
		threats = {
			makeThreat("veh:t1", { position = Vector3.new(45, 15, 0), dps = 18, burstDamage = 40 }),
			makeThreat(
				"veh:t2",
				{ position = Vector3.new(50, 15, 22), dps = 18, burstDamage = 40 }
			),
			makeThreat(
				"veh:t3",
				{ position = Vector3.new(42, 15, -20), dps = 18, burstDamage = 40 }
			),
		},
		cooldowns = {
			smashReadyAt = 25,
			specialReadyAt = 0,
			chargeReadyAt = 100,
			commanderReadyAt = 0,
		},
	})
	local immediate = mind2:Step(groupObs)
	assertDecisionValid(immediate, "quake group")
	assert(immediate.action == "Quake", `expected immediate Quake on group, got {immediate.action}`)
end)

-- 4. Abandons a losing attack to switch to a softer city (or cover/flank when alone).
runTest("abandons a losing attack", function()
	local mind = KaijuMind.new("brontide", "Beam", makeMindConfig(), 9)
	local fortress = makeCity("TitanFortress", Vector3.new(120, 15, 0), {
		defencePower = 260,
		commanderCount = 2,
		coreHealth = 580,
	})
	local softCity = makeCity("AzureHarbour", Vector3.new(-700, 15, 0), {
		defencePower = 20,
		commanderCount = 0,
		coreHealth = 600,
	})
	-- Force start on fortress by presenting fortress first when far, then hammer it.
	local initObs = makeBaseObs({
		now = 20,
		position = Vector3.new(80, 15, 0),
		cities = { fortress },
	})
	local d0 = mind:Step(initObs)
	assert(d0.targetCityId == "TitanFortress", "must start targeting TitanFortress")

	-- Now both cities are present and the kaiju takes brutal crossfire loss (>10% HP).
	local switched = false
	local hp = 2400
	for step = 1, 8 do
		hp -= 50
		local obs = makeBaseObs({
			now = 20 + step * 0.15,
			position = Vector3.new(80, 15, 0),
			health = hp,
			maxHealth = 2400,
			recentDamage = 50,
			cities = { fortress, softCity },
			threats = {
				makeThreat("turret:1", {
					kind = "Turret",
					position = Vector3.new(150, 15, 25),
					dps = 65,
					burstDamage = 75,
					recentlyFiredAtKaiju = true,
				}),
				makeThreat("turret:2", {
					kind = "Turret",
					position = Vector3.new(150, 15, -25),
					dps = 65,
					burstDamage = 75,
					recentlyFiredAtKaiju = true,
				}),
			},
		})
		local d = mind:Step(obs)
		assertDecisionValid(d, `abandon step {step}`)
		if d.targetCityId == "AzureHarbour" then
			switched = true
			break
		end
	end
	assert(switched, "expected kaiju to abandon heavily defended TitanFortress for AzureHarbour")

	-- When only 1 city stands, heavy shelling drives it behind a tall building or onto a flank.
	local mindSolo = KaijuMind.new("brontide", "Beam", makeMindConfig(), 12)
	local tookCoverOrFlank = false
	local soloHp = 2400
	for step = 1, 8 do
		soloHp -= 55
		local obs = makeBaseObs({
			now = 20 + step * 0.15,
			position = Vector3.new(0, 15, 0),
			health = soloHp,
			maxHealth = 2400,
			recentDamage = 55,
			cities = { fortress },
			buildings = {
				{
					id = "tall_cover",
					position = Vector3.new(35, 15, 55),
					radius = 22,
					height = 95,
					isCore = false,
					cityId = "TitanFortress",
				},
			},
			threats = {
				makeThreat("turret:a", {
					kind = "Turret",
					position = Vector3.new(140, 15, 10),
					dps = 70,
					burstDamage = 75,
					recentlyFiredAtKaiju = true,
				}),
				makeThreat("turret:b", {
					kind = "Turret",
					position = Vector3.new(140, 15, -30),
					dps = 70,
					burstDamage = 75,
					recentlyFiredAtKaiju = true,
				}),
			},
		})
		local d = mindSolo:Step(obs)
		assertDecisionValid(d, `cover/flank step {step}`)
		if d.mode == "Cover" or d.mode == "Flank" then
			tookCoverOrFlank = true
			break
		end
	end
	assert(tookCoverOrFlank, "expected kaiju to take Cover or Flank when shelled in the last city")
end)

-- 4b. A group of tanks that is killing it matters more than the next building or
-- a healthy core.
local function tankPackFocus(stage: string, tankCount: number, damagePerStep: number, core: number)
	local mind = KaijuMind.new("brontide", "Beam", makeMindConfig(), 61)
	local hp = 4200
	local onTanks, steps = 0, 0
	local retreated = false
	local slowest = math.huge
	for step = 0, 60 do
		local tanks, sources = {}, {}
		for index = 1, tankCount do
			local id = `veh:pack{index}`
			table.insert(
				tanks,
				makeThreat(id, {
					position = Vector3.new(170, 15, (index - (tankCount + 1) / 2) * 24),
					recentlyFiredAtKaiju = true,
				})
			)
			table.insert(sources, { id = id, amount = damagePerStep / tankCount })
		end
		hp -= damagePerStep
		local buildings = if stage == "Core"
			then {
				{
					id = "core_ArcPowerPlant",
					position = Vector3.new(-90, 15, 0),
					radius = 22,
					height = 60,
					isCore = true,
				},
			}
			else {
				{
					id = "block",
					position = Vector3.new(-50, 15, 0),
					radius = 14,
					height = 40,
					isCore = false,
				},
			}
		local d = mind:Step(makeBaseObs({
			now = 20 + step * 0.15,
			health = hp,
			maxHealth = 4200,
			recentDamage = damagePerStep,
			recentDamageSources = sources,
			threats = tanks,
			buildings = buildings,
			-- Late enough in the round that the city stage goes straight to the core.
			roundTimeLeft = if stage == "Core" then 69 else 360,
			cities = {
				makeCity("ArcPowerPlant", Vector3.new(-90, 15, 0), { coreHealth = core }),
			},
			cooldowns = {
				smashReadyAt = 0,
				specialReadyAt = 1000,
				chargeReadyAt = 1000,
				commanderReadyAt = 0,
			},
		}))
		assertDecisionValid(d, `tank pack {stage} step {step}`)
		if step >= 33 and d.action == "Move" and d.focusKind == "Vehicle" then
			slowest = math.min(slowest, d.paceScale)
		end
		if d.mode == "Flank" or d.mode == "Cover" then
			retreated = true
		end
		-- Give it five seconds to notice, then watch the next four.
		if step >= 33 then
			steps += 1
			if d.focusId and string.sub(d.focusId, 1, 4) == "veh:" then
				onTanks += 1
			end
		end
	end
	return onTanks / steps, retreated, slowest
end

runTest("turns on a tank group that is killing it", function()
	-- Six tanks took 3,500 health in a minute in the recorded round: 9 a step.
	local share, retreated, slowest = tankPackFocus("Rampage", 6, 9, 600)
	assert(share > 0.8, `should fight the tanks instead of a building, got {share}`)
	assert(not retreated, "running from tanks that can follow only costs it health")
	assert(slowest > 1.4, `should run at them, a tank reverses faster than it walks: {slowest}`)
end)

runTest("still finishes a dying core under tank fire", function()
	local share = tankPackFocus("Core", 6, 9, 60)
	assert(share < 0.2, `a nearly dead core comes first, got {share}`)
end)

-- With two cities to break and little time for each, it stays at the one it is at.
runTest("leaves no city for another when there is no time for a detour", function()
	local each = Config.AiKaiju.HurrySeconds
	local function leaves(timeLeft: number): boolean
		local mind = KaijuMind.new("brontide", "Beam", makeMindConfig(), 9)
		local here = makeCity("TitanFortress", Vector3.new(120, 15, 0), { defencePower = 260 })
		local there = makeCity("AzureHarbour", Vector3.new(-700, 15, 0), { defencePower = 20 })
		mind:Step(makeBaseObs({ position = Vector3.new(80, 15, 0), cities = { here } }))
		local guns = {}
		for index = 1, 2 do
			guns[index] = makeThreat(`turret:{index}`, {
				kind = "Turret",
				position = Vector3.new(150, 15, index * 25),
				dps = 65,
				recentlyFiredAtKaiju = true,
			})
		end
		local decision: any
		for step = 1, 8 do
			decision = mind:Step(makeBaseObs({
				now = 20 + step * 0.15,
				position = Vector3.new(80, 15, 0),
				health = 2400 - 50 * step,
				recentDamage = 50,
				roundTimeLeft = timeLeft,
				cities = { here, there },
				threats = guns,
			}))
			if decision.targetCityId == "AzureHarbour" then
				return true
			end
		end
		return false
	end
	assert(leaves(each * 2 + 20), "with time for both it does go where it is easier")
	assert(not leaves(each * 2 - 20), "without it stays")
end)

-- A city's power station comes before its core, and the core once it is down.
runTest("goes for the power station first, and then the core", function()
	local core, station = Vector3.new(200, 15, 0), Vector3.new(-38, 15, 0)
	local function look(standing: boolean): any
		local mind = KaijuMind.new("tecton", "Rocks", makeMindConfig(), 12)
		local decision: any
		for step = 0, 20 do
			decision = mind:Step(makeBaseObs({
				now = 400 + step * 0.15,
				roundTimeLeft = 69,
				position = Vector3.new(0, 15, 0),
				forward = Vector3.new(-1, 0, 0),
				cities = {
					makeCity("ArcPowerPlant", core, {
						station = if standing
							then { position = station, structureId = "power_ArcPowerPlant" }
							else nil,
					}),
				},
				buildings = {
					{
						id = "core_ArcPowerPlant",
						position = core,
						radius = 22,
						height = 60,
						isCore = true,
					},
					if standing
						then {
							id = "power_ArcPowerPlant",
							position = station,
							radius = 40,
							height = 72,
							isCore = true,
						}
						else nil,
				},
			}))
			assertDecisionValid(decision, "power station")
		end
		return decision
	end
	local first = look(true)
	assert(first.focusId == "station:ArcPowerPlant", `went for {tostring(first.focusId)}`)
	assert(first.aimPosition.X < 0, `aimed at {first.aimPosition}`)
	local second = look(false)
	assert(second.focusId == "core:ArcPowerPlant", `went for {tostring(second.focusId)}`)
	assert(second.moveDirection.X > 0, `walked {second.moveDirection}`)
end)

-- 5. Still finishes a nearly dead core even under heavy fire.
-- Until it has evolved it stays out of the cities, however long that takes.
runTest("raids one town after another until it has evolved", function()
	local city = Vector3.new(900, 15, 0)
	local towns = {
		{ position = Vector3.new(-300, 15, 0), standingBuildings = 3 },
		{ position = Vector3.new(-900, 15, 0), standingBuildings = 3 },
	}
	local mind = KaijuMind.new("brontide", "Beam", makeMindConfig(), 7)
	local at = Vector3.new(0, 15, 0)
	local seen = { 0, 0 }
	local function step(now: number, isYoung: boolean): any
		local buildings = {} :: { any }
		for index, town in towns do
			for number = 1, town.standingBuildings do
				table.insert(buildings, {
					id = `town{index}_{number}`,
					position = town.position + Vector3.new(number * 30, 0, 0),
					radius = 12,
					height = 20,
					isCore = false,
				})
			end
		end
		local decision = mind:Step(makeBaseObs({
			now = now,
			roundTimeLeft = 600,
			position = at,
			isYoung = isYoung,
			towns = towns,
			buildings = buildings,
			cities = {
				makeCity("ArcPowerPlant", city, {
					station = {
						position = city - Vector3.new(200, 0, 0),
						structureId = "power_ArcPowerPlant",
					},
				}),
			},
		}))
		assertDecisionValid(decision, "young")
		return decision
	end
	local now = 20
	for _ = 1, 1600 do
		now += 0.15
		local decision = step(now, true)
		assert(decision.mode ~= "CoreAssault", "it went for a station it cannot hurt")
		at += decision.moveDirection * 46 * 0.15
		for index, town in towns do
			if (town.position - at).Magnitude < 260 then
				seen[index] += 1
				-- The first one is gone within a few seconds of its getting there.
				if index == 1 and seen[1] > 60 then
					town.standingBuildings = 0
				end
			end
		end
	end
	assert(seen[1] > 0 and seen[2] > 0, `at the first {seen[1]}, at the second {seen[2]}`)
	assert(at.X < 300, `it ended up at the city: {at}`)
	local reached = false
	for _ = 1, 1600 do
		now += 0.15
		local decision = step(now, false)
		at += decision.moveDirection * 46 * 0.15
		reached = reached or decision.mode == "CoreAssault"
	end
	assert(reached, "it never went for the city once it had evolved")
end)

runTest("finishes a nearly dead core", function()
	local mind = KaijuMind.new("brontide", "Beam", makeMindConfig(), 33)
	local dyingCity = makeCity("ArcPowerPlant", Vector3.new(38, 15, 0), {
		coreHealth = 90,
		coreMaxHealth = 600,
		coreState = "Damaged",
		defencePower = 240,
	})
	local otherCity = makeCity("CentralCity", Vector3.new(-1200, 15, 0), {
		coreHealth = 600,
		defencePower = 10,
	})
	local obs = makeBaseObs({
		now = 40,
		position = Vector3.new(0, 15, 0),
		forward = Vector3.new(1, 0, 0),
		health = 1600,
		maxHealth = 2400,
		recentDamage = 320,
		cities = { dyingCity, otherCity },
		buildings = {
			{
				id = "core_ArcPowerPlant",
				position = Vector3.new(38, 15, 0),
				radius = 20,
				height = 65,
				isCore = true,
				cityId = "ArcPowerPlant",
			},
		},
		threats = {
			makeThreat("turret:guard1", {
				kind = "Turret",
				position = Vector3.new(150, 15, 80),
				dps = 75,
				burstDamage = 75,
				recentlyFiredAtKaiju = true,
			}),
			makeThreat("turret:guard2", {
				kind = "Turret",
				position = Vector3.new(150, 15, -80),
				dps = 75,
				burstDamage = 75,
				recentlyFiredAtKaiju = true,
			}),
		},
		cooldowns = {
			smashReadyAt = 0,
			specialReadyAt = 100,
			chargeReadyAt = 100,
			commanderReadyAt = 0,
		},
	})
	local d = mind:Step(obs)
	assertDecisionValid(d, "finish core")
	assert(
		d.targetCityId == "ArcPowerPlant",
		`expected to stay on ArcPowerPlant, got {tostring(d.targetCityId)}`
	)
	assert(d.focusKind == "Core", `expected focusKind Core, got {d.focusKind}`)
	assert(d.action == "Smash", `expected Smash on nearly dead core, got {d.action}`)
end)

-- 6. Treats a lone weak player gently (slower cooldowns, wider aim error, respects shields/cooldown).
runTest("treats a lone weak player gently", function()
	local cfg = makeMindConfig()
	local soloMind = KaijuMind.new("brontide", "Beam", cfg, 55)
	local squadMind = KaijuMind.new("brontide", "Beam", cfg, 55)

	local soloObs = makeBaseObs({
		commanderCount = 1,
		activeTurretCount = 2,
	})
	local squadObs = makeBaseObs({
		commanderCount = 4,
		activeTurretCount = 12,
	})
	local soloDec = soloMind:Step(soloObs)
	local squadDec = squadMind:Step(squadObs)
	assertDecisionValid(soloDec, "solo scaling")
	assertDecisionValid(squadDec, "squad scaling")
	assert(
		soloDec.cooldownScale > squadDec.cooldownScale,
		`expected slower solo cooldownScale ({soloDec.cooldownScale}) than squad ({squadDec.cooldownScale})`
	)
	assert(
		soloDec.aimErrorRadians > squadDec.aimErrorRadians,
		`expected larger solo aim error ({soloDec.aimErrorRadians}) than squad ({squadDec.aimErrorRadians})`
	)
	assert(
		soloDec.reactionLagSeconds > squadDec.reactionLagSeconds,
		`expected higher solo reaction lag ({soloDec.reactionLagSeconds}) than squad ({squadDec.reactionLagSeconds})`
	)

	-- Must completely ignore a spawn-shielded commander and respect commander cooldown.
	local shieldedCmd = makeThreat("cmd:1", {
		kind = "Commander",
		subKind = "Commander",
		position = Vector3.new(25, 15, 0),
		dps = 17,
		burstDamage = 6,
		hasSpawnShield = true,
	})
	local shieldObs = makeBaseObs({
		commanderCount = 1,
		activeTurretCount = 1,
		threats = { shieldedCmd },
	})
	local dShield = soloMind:Step(shieldObs)
	assert(dShield.focusKind ~= "Commander", "must ignore spawn-shielded commander")

	shieldedCmd.hasSpawnShield = false
	shieldObs.cooldowns.commanderReadyAt = 99
	local dCooldown = soloMind:Step(shieldObs)
	assert(dCooldown.focusKind ~= "Commander", "must respect commander attack cooldown")
end)

-- 7. Boss phases escalate with roars and faster cooldowns, and weak-spot hits trigger guarded reaction on cooldown.
runTest("phases and weak-spot reaction", function()
	local mind = KaijuMind.new("tecton", "Quake", makeMindConfig(), 88)
	local obs = makeBaseObs({ now = 20, health = 2400, maxHealth = 2400 })
	local d1 = mind:Step(obs)
	assert(d1.phase == "Confident", "starts Confident")

	obs.now = 21
	obs.health = 1350 -- 56% -> Angry
	local d2 = mind:Step(obs)
	assert(d2.phase == "Angry" and d2.phaseChanged and d2.roar, "must roar entering Angry")
	assert(d2.cooldownScale < d1.cooldownScale, "Angry must speed up cooldowns")

	obs.now = 28
	obs.health = 500 -- 21% -> Desperate
	local d3 = mind:Step(obs)
	assert(d3.phase == "Desperate" and d3.phaseChanged and d3.roar, "must roar entering Desperate")
	assert(d3.cooldownScale < d2.cooldownScale, "Desperate must speed up cooldowns further")

	-- Weak-spot break triggers GuardWeakSpot once, then respects long cooldown.
	obs.now = 30
	obs.weakSpotEvent = {
		spotId = "chest",
		shooterPosition = Vector3.new(90, 15, 0),
		shooterId = "cmd:7",
		broken = true,
		at = 29.9,
	}
	local dGuard = mind:Step(obs)
	assert(dGuard.mode == "GuardWeakSpot", `expected GuardWeakSpot after break, got {dGuard.mode}`)
	-- Immediately firing another weak-spot event 4s later should NOT re-trigger GuardWeakSpot.
	obs.now = 34
	obs.weakSpotEvent = {
		spotId = "chest",
		shooterPosition = Vector3.new(90, 15, 0),
		shooterId = "cmd:7",
		broken = true,
		at = 33.9,
	}
	local dNoSpam = mind:Step(obs)
	assert(dNoSpam.mode ~= "GuardWeakSpot", "weak-spot reaction must respect long cooldown")
end)

-- 8. Brontide queues a multi-target beam sweep across clustered vehicles, and Tecton topples rooftop support.
runTest("personality: brontide sweep and tecton rooftop topple", function()
	local brontide = KaijuMind.new("brontide", "Beam", makeMindConfig(), 17)
	local sweepObs = makeBaseObs({
		now = 25,
		forward = Vector3.new(1, 0, 0),
		threats = {
			makeThreat(
				"veh:a",
				{ position = Vector3.new(130, 15, -25), dps = 25, burstDamage = 40 }
			),
			makeThreat("veh:b", { position = Vector3.new(145, 15, 0), dps = 25, burstDamage = 40 }),
			makeThreat(
				"veh:c",
				{ position = Vector3.new(135, 15, 25), dps = 25, burstDamage = 40 }
			),
		},
	})
	local dBeam = brontide:Step(sweepObs)
	assertDecisionValid(dBeam, "brontide sweep")
	assert(dBeam.action == "Beam", `expected Beam, got {dBeam.action}`)
	assert(#dBeam.sweepTargetIds >= 2, `expected multi-target sweep, got {#dBeam.sweepTargetIds}`)

	local tecton = KaijuMind.new("tecton", "Quake", makeMindConfig(), 19)
	local roofObs = makeBaseObs({
		now = 25,
		threats = {
			makeThreat("turret:roof", {
				kind = "Turret",
				subKind = "Rocket",
				position = Vector3.new(80, 110, 0),
				altitudeOffset = 95,
				dps = 50,
				burstDamage = 75,
				supportStructureId = "tower_42",
				supportPosition = Vector3.new(80, 15, 0),
				supportRadius = 22,
			}),
		},
		cooldowns = {
			smashReadyAt = 0,
			specialReadyAt = 100,
			chargeReadyAt = 100,
			commanderReadyAt = 0,
		},
	})
	local dRoof = tecton:Step(roofObs)
	assertDecisionValid(dRoof, "tecton rooftop")
	assert(
		dRoof.focusId == "support:tower_42" and dRoof.mode == "ToppleSupport",
		`expected Tecton to topple rooftop support, got {tostring(dRoof.focusId)} ({dRoof.mode})`
	)
end)

-- However long it spent eating towns, it still tears through a city's streets before it
-- goes for the station, and that is what gives whoever defends it their time.
runTest("time in the towns is not time in the city", function()
	local mind = KaijuMind.new("perigon", "Beam", makeMindConfig(), 7)
	local town = Vector3.new(300, 15, 0)
	local city = makeCity("ArcPowerPlant", Vector3.new(1400, 15, 0))
	local function look(now: number, position: any, isYoung: boolean, buildings: any)
		return mind:Step(makeBaseObs({
			now = now,
			position = position,
			isYoung = isYoung,
			roundTimeLeft = 720 - now,
			commanderCount = 1,
			cities = { city },
			towns = if isYoung
				then { { id = "TownA", position = town, standingBuildings = 4 } }
				else {},
			buildings = buildings,
		}))
	end
	local house = {
		id = "house",
		position = town + Vector3.new(40, 0, 0),
		radius = 14,
		height = 30,
		isCore = false,
		cityId = "TownA",
		health = 24,
	}
	for now = 1, 110 do
		look(now, town, true, { house })
	end
	look(111, town, false, {})
	assert((mind :: any)._cityStage == "Rampage", `went for the {(mind :: any)._cityStage}`)
	-- It stands among the buildings of the city, and has plenty of them left.
	local stop = (mind :: any)._rampagePoints[1]
	local block = table.clone(house)
	block.id, block.position, block.cityId = "block", stop + Vector3.new(40, 0, 0), "ArcPowerPlant"
	for now = 112, 135 do
		look(now, stop, false, { block })
	end
	assert((mind :: any)._cityStage == "Rampage", "gave up on the streets at once")
	for now = 136, 230 do
		look(now, stop, false, { block })
	end
	assert((mind :: any)._cityStage == "Core", "and still gets to the core")
end)

-- A city it cannot hurt yet can still hurt it.
runTest("goes round a city's guns while it is still feeding", function()
	local mind = KaijuMind.new("perigon", "Beam", makeMindConfig(), 7)
	local city = makeCity("ArcPowerPlant", Vector3.new(700, 15, 0))
	local behind, aside = Vector3.new(1400, 15, 0), Vector3.new(0, 15, 1800)
	local position = Vector3.new(0, 15, 0)
	mind:Step(makeBaseObs({
		now = 5,
		position = position,
		isYoung = true,
		cities = { city },
		towns = {
			{ id = "Behind", position = behind, standingBuildings = 9 },
			{ id = "Aside", position = aside, standingBuildings = 9 },
		},
	}))
	assert((mind :: any)._townTargetPos == aside, "walked past the guns")

	-- Guns that fire at it from the city do not call it over either.
	local house = {
		id = "house",
		position = aside + Vector3.new(60, 0, 0),
		radius = 14,
		height = 30,
		isCore = false,
		cityId = "TownA",
		health = 24,
	}
	local decision: any = nil
	for now = 6, 20 do
		decision = mind:Step(makeBaseObs({
			now = now,
			position = aside,
			isYoung = true,
			cities = { city },
			towns = { { id = "Aside", position = aside, standingBuildings = 9 } },
			buildings = { house },
			threats = {
				makeThreat("turret:guard", {
					kind = "Turret",
					subKind = "Rocket",
					position = aside + Vector3.new(0, 0, -330),
					dps = 26,
					burstDamage = 40,
					recentlyFiredAtKaiju = true,
				}),
			},
		}))
	end
	assert(decision.focusId ~= "turret:guard", "left its meal for a gun")
end)

-- 9. Simulated full round always makes progress and finishes all cities cleanly.
runTest("simulated full round ends with progress", function()
	local cfg = makeMindConfig()
	for _, spec in { { "brontide", "Beam" }, { "tecton", "Quake" } } do
		local mind = KaijuMind.new(spec[1], spec[2], cfg, 500)
		local cities = {
			makeCity(
				"ArcPowerPlant",
				Vector3.new(700, 15, 0),
				{ coreHealth = 600, defencePower = 50 }
			),
			makeCity(
				"CentralCity",
				Vector3.new(0, 15, 750),
				{ coreHealth = 600, defencePower = 40 }
			),
		}
		local buildings = {}
		for _, city in cities do
			table.insert(buildings, {
				id = city.coreStructureId,
				position = city.position,
				radius = 22,
				height = 70,
				isCore = true,
				cityId = city.cityId,
				health = 600,
			})
			for i = 1, 6 do
				local angle = i * (math.pi / 3)
				table.insert(buildings, {
					id = `{city.cityId}_b{i}`,
					position = city.position
						+ Vector3.new(math.cos(angle) * 160, 0, math.sin(angle) * 160),
					radius = 18,
					height = 50,
					isCore = false,
					cityId = city.cityId,
					health = 24,
				})
			end
		end
		local threats = {
			makeThreat("turret:arc1", {
				kind = "Turret",
				position = Vector3.new(610, 15, 60),
				dps = 20,
				burstDamage = 35,
				health = 200,
				maxHealth = 200,
			}),
			makeThreat("veh:tank1", {
				position = Vector3.new(60, 15, 620),
				dps = 12,
				burstDamage = 26,
				health = 180,
				maxHealth = 180,
			}),
		}

		local pos = Vector3.new(0, 15, 0)
		local forward = Vector3.new(1, 0, 0)
		local hp = 2850
		local maxHp = 2850
		local smashAt, specialAt, chargeAt, busyUntil = 0, 10, 6, 0
		local coresDestroyed = 0
		local buildingsDestroyed = 0

		for tick = 1, 2200 do
			local now = tick * 0.15
			local livingBuildings = {}
			for _, b in buildings do
				if b.health > 0 then
					table.insert(livingBuildings, b)
				end
			end
			local livingThreats = {}
			local dmg = 0
			for _, t in threats do
				if t.health > 0 then
					table.insert(livingThreats, t)
					if (t.position - pos).Magnitude < t.range then
						dmg += t.dps * 0.15 * 0.5
					end
				end
			end
			hp = math.max(150, hp - dmg)

			local obs = {
				now = now,
				dt = 0.15,
				position = pos,
				forward = forward,
				health = hp,
				maxHealth = maxHp,
				roundTimeLeft = math.max(0, 420 - now),
				isBusy = now < busyUntil,
				isStaggered = false,
				isSlowed = false,
				weakSpotEvent = nil,
				recentDamage = dmg,
				recentDamageSources = nil,
				commanderCount = 2,
				activeTurretCount = #livingThreats,
				cooldowns = {
					smashReadyAt = smashAt,
					specialReadyAt = specialAt,
					chargeReadyAt = chargeAt,
					commanderReadyAt = 0,
				},
				cities = cities,
				towns = {},
				threats = livingThreats,
				buildings = livingBuildings,
			}

			local d = mind:Step(obs)
			assertDecisionValid(d, `full round {spec[1]} tick {tick}`)
			forward = d.facing

			if d.action == "Move" then
				local stepDir = d.moveDirection
				if stepDir.Magnitude > 0.01 then
					pos += stepDir * (cfg.WalkSpeed * 0.15)
				end
			elseif d.action == "Charge" then
				chargeAt = now + cfg.ChargeCooldownSeconds * d.cooldownScale
				busyUntil = now + 0.6
				pos += d.facing * 70
			elseif d.action == "Smash" then
				smashAt = now + cfg.SmashIntervalSeconds * d.cooldownScale
				busyUntil = now + 0.55
				for _, t in threats do
					if t.health > 0 and (t.position - pos).Magnitude < 65 then
						t.health -= 110
					end
				end
				for _, b in buildings do
					if b.health > 0 and (b.position - pos).Magnitude < 65 + b.radius then
						b.health -= if b.isCore then 95 else 24
						if b.health <= 0 then
							buildingsDestroyed += 1
						end
					end
				end
			elseif d.action == "Beam" then
				specialAt = now + cfg.BeamCooldownSeconds * d.cooldownScale
				busyUntil = now + 2.5
				for _, t in threats do
					if t.health > 0 and (t.position - pos).Magnitude < 320 then
						t.health -= 180
						break
					end
				end
				for _, b in buildings do
					if b.health > 0 and b.isCore and (b.position - pos).Magnitude < 320 then
						b.health -= 120
						if b.health <= 0 then
							buildingsDestroyed += 1
						end
					end
				end
			elseif d.action == "Quake" then
				specialAt = now + cfg.QuakeCooldownSeconds * d.cooldownScale
				busyUntil = now + 1.1
				for _, t in threats do
					if t.health > 0 and (t.position - pos).Magnitude < 104 then
						t.health -= 140
					end
				end
				for _, b in buildings do
					if b.health > 0 and (b.position - pos).Magnitude < 104 + b.radius then
						b.health -= if b.isCore then 130 else 24
						if b.health <= 0 then
							buildingsDestroyed += 1
						end
					end
				end
			end

			local aliveCores = 0
			for _, city in cities do
				for _, b in buildings do
					if b.id == city.coreStructureId then
						city.coreHealth = math.max(0, b.health)
						if city.coreHealth <= 0 and city.coreState ~= "Destroyed" then
							city.coreState = "Destroyed"
							coresDestroyed += 1
							hp = math.min(maxHp, hp + maxHp * 0.22)
						end
					end
				end
				if city.coreState ~= "Destroyed" then
					aliveCores += 1
				end
			end
			if aliveCores == 0 then
				break
			end
		end

		assert(
			coresDestroyed == 2,
			`{spec[1]} full round expected 2 cores destroyed, got {coresDestroyed} (buildings: {buildingsDestroyed})`
		)
	end
end)

-- 10. 400 randomised fuzz runs asserting zero errors and zero NaN values.
runTest("400 randomised fuzz runs with no errors or NaN", function()
	local cfg = makeMindConfig()
	local rngState = 987654321
	local function rand(lo: number?, hi: number?): number
		rngState = (rngState * 48271) % 2147483647
		local u = rngState / 2147483647
		local a = lo or 0
		local b = hi or 1
		return a + (b - a) * u
	end

	for run = 1, 400 do
		local isBrontide = run % 2 == 0
		local mind = KaijuMind.new(
			if isBrontide then "brontide" else "tecton",
			if isBrontide then "Beam" else "Quake",
			cfg,
			run * 31
		)
		local cityCount = math.floor(rand(0, 4.99))
		local cities = {}
		for c = 1, cityCount do
			table.insert(
				cities,
				makeCity(`City{c}`, Vector3.new(rand(-1800, 1800), 15, rand(-1800, 1800)), {
					coreHealth = rand(0, 600),
					coreMaxHealth = 600,
					coreState = if rand() < 0.15 then "Destroyed" else "Intact",
					defencePower = rand(0, 350),
					commanderCount = math.floor(rand(0, 3.99)),
				})
			)
		end

		local pos = Vector3.new(rand(-1500, 1500), 15, rand(-1500, 1500))
		local fwd = Vector3.new(rand(-1, 1), 0, rand(-1, 1))
		local maxHp = math.max(100, rand(1200, 4000))
		local hp = rand(0, maxHp)

		for step = 1, 12 do
			local now = 10 + step * rand(0.05, 0.6)
			local threatCount = math.floor(rand(0, 8.99))
			local threats = {}
			for t = 1, threatCount do
				local roll = rand()
				local kind = if roll < 0.35
					then "Turret"
					elseif roll < 0.8 then "Vehicle"
					else "Commander"
				table.insert(
					threats,
					makeThreat(`t_{run}_{t}`, {
						kind = kind,
						subKind = if kind == "Turret"
							then "Cannon"
							elseif kind == "Commander" then "Commander"
							else "Tank",
						position = pos
							+ Vector3.new(rand(-450, 450), rand(0, 120), rand(-450, 450)),
						velocity = Vector3.new(rand(-80, 80), rand(-10, 10), rand(-80, 80)),
						dps = rand(0, 110),
						burstDamage = rand(0, 120),
						health = rand(0, 400),
						maxHealth = 400,
						isPiloted = rand() < 0.35,
						isAirborne = rand() < 0.25,
						altitudeOffset = rand(-10, 110),
						recentlyFiredAtKaiju = rand() < 0.4,
						hasSpawnShield = rand() < 0.2,
					})
				)
			end

			local buildings = {}
			for b = 1, math.floor(rand(0, 6.99)) do
				table.insert(buildings, {
					id = `b_{run}_{b}`,
					position = pos + Vector3.new(rand(-240, 240), 15, rand(-240, 240)),
					radius = rand(10, 35),
					height = rand(16, 140),
					isCore = rand() < 0.1,
					cityId = "City1",
				})
			end

			local wsEvent = nil
			if rand() < 0.18 then
				wsEvent = {
					spotId = if rand() < 0.5 then "chest" else "back",
					shooterPosition = pos + Vector3.new(rand(-180, 180), 15, rand(-180, 180)),
					shooterId = `t_{run}_1`,
					broken = rand() < 0.5,
					at = now - 0.05,
				}
			end

			local obs = {
				now = now,
				dt = rand(0, 0.5),
				position = pos,
				forward = fwd,
				health = hp,
				maxHealth = maxHp,
				roundTimeLeft = rand(0, 420),
				isBusy = rand() < 0.15,
				isStaggered = rand() < 0.1,
				isSlowed = rand() < 0.2,
				weakSpotEvent = wsEvent,
				recentDamage = rand(0, 400),
				recentDamageSources = if rand() < 0.3
					then { { id = `t_{run}_1`, amount = rand(1, 150) } }
					else nil,
				commanderCount = math.floor(rand(0, 4.99)),
				activeTurretCount = math.floor(rand(0, 20.99)),
				cooldowns = {
					smashReadyAt = now + rand(-5, 5),
					specialReadyAt = now + rand(-5, 15),
					chargeReadyAt = now + rand(-5, 10),
					commanderReadyAt = now + rand(-5, 8),
				},
				cities = cities,
				towns = {
					{
						position = Vector3.new(0, 15, 0),
						standingBuildings = math.floor(rand(0, 5)),
					},
				},
				threats = threats,
				buildings = buildings,
			}

			local d = mind:Step(obs)
			assertDecisionValid(d, `fuzz run {run} step {step}`)
			pos += d.moveDirection * 6
			fwd = d.facing
			hp = math.max(0, hp - rand(0, 80))
		end
	end
end)

-- A smash and a quake go up as well as out, so a gunship at its shoulder is fair game.
runTest("swats a gunship that hovers beside it, but not one far above", function()
	local function facing(altitude: number): any
		local mind = KaijuMind.new("maelgrim", "Beam", makeMindConfig(), 7)
		local obs = makeBaseObs({
			threats = {
				makeThreat("veh:ship", {
					subKind = "Gunship",
					position = Vector3.new(30, 15 + altitude, 0),
					altitudeOffset = altitude,
					isAirborne = true,
					dps = 40,
					burstDamage = 60,
					recentlyFiredAtKaiju = true,
				}),
			},
			cooldowns = {
				smashReadyAt = 0,
				specialReadyAt = 100,
				chargeReadyAt = 100,
				commanderReadyAt = 100,
			},
		})
		obs.forward = Vector3.new(1, 0, 0)
		for step = 1, 12 do
			obs.now += 0.1
			local decision = mind:Step(obs)
			if decision.action == "Smash" then
				return true
			end
			if decision.facing then
				obs.forward = decision.facing
			end
		end
		return false
	end
	assert(facing(44), "left it alone")
	assert(not facing(60), "swung at one out of reach")
end)

-- Somebody far off who keeps hitting it: it stares, warns, and answers.
local function sniperObs(now: number, sniper: any, overrides: { [string]: any }?): any
	local obs = makeBaseObs({
		now = now,
		commanderCount = 1,
		threats = { sniper },
		recentDamage = 6,
		recentDamageSources = { { id = sniper.id, amount = 6 } },
		cooldowns = {
			smashReadyAt = 0,
			specialReadyAt = 0,
			powerReadyAt = 0,
			chargeReadyAt = 0,
			commanderReadyAt = 0,
		},
	})
	for key, value in overrides or {} do
		obs[key] = value
	end
	return obs
end

local function makeSniper(overrides: { [string]: any }?): any
	return makeThreat(
		"cmd:7",
		(function()
			local sniper: any = {
				kind = "Commander",
				subKind = "Commander",
				position = Vector3.new(260, 20, 40),
				radius = 2,
				health = 100,
				maxHealth = 100,
				dps = 17,
				burstDamage = 6,
				range = 320,
				isPiloted = true,
				recentlyFiredAtKaiju = true,
				inSight = true,
			}
			for key, value in overrides or {} do
				sniper[key] = value
			end
			return sniper
		end)()
	)
end

-- Steps until it does `wanted`, or gives up after `seconds`.
local function stepUntil(
	mind: any,
	sniper: any,
	from: number,
	seconds: number,
	wanted: string,
	extra: any?
): (any?, number)
	local now = from
	while now < from + seconds do
		now += 0.15
		local decision = mind:Step(sniperObs(now, sniper, extra))
		assertDecisionValid(decision, wanted)
		if decision.action == wanted then
			return decision, now
		end
	end
	return nil, now
end

runTest("a distant shooter is called out, then answered where they stood", function()
	local cfg = makeMindConfig()
	local mind = KaijuMind.new("brontide", "Beam", cfg, 5)
	local sniper = makeSniper()
	local stood = sniper.position
	local call, at = stepUntil(mind, sniper, 20, 15, "CallOut")
	assert(call, "it never noticed")
	assert(at - 20 > 0.5, "it noticed before it was properly hurt")
	local decision: any = call
	assert(decision.calledOutId == "cmd:7", tostring(decision.calledOutId))
	assert(decision.roar, "it has to be heard")
	-- A lone commander gets longer than the plain figure to move.
	assert(decision.callOutSeconds > cfg.CallOutSeconds, `{decision.callOutSeconds} s`)
	assert(decision.facing:Dot((stood * Vector3.new(1, 0, 1)).Unit) > 0.95, "it looks elsewhere")
	sniper.position += Vector3.new(0, 0, 60)
	local answer = mind:Step(sniperObs(at + decision.callOutSeconds, sniper, {
		forward = decision.facing,
	}))
	assert(answer.action == "Beam", answer.action)
	assert(answer.aimTargetId == "cmd:7", tostring(answer.aimTargetId))
	assert((answer.aimPosition - stood).Magnitude < 1, "it aims at where they were")
	local again, later = stepUntil(mind, sniper, at + 4, 60, "CallOut")
	assert(again, "it never minds again")
	assert(later - at >= cfg.CallOutCooldownSeconds, `again after {later - at} s`)
end)

runTest("rocks answer a distant shooter for a kaiju with no beam", function()
	local mind = KaijuMind.new("tecton", "Quake", makeMindConfig(), 6)
	local sniper = makeSniper()
	local call, at = stepUntil(mind, sniper, 20, 15, "CallOut")
	assert(call, "it never noticed")
	local decision: any = call
	local answer = mind:Step(sniperObs(at + decision.callOutSeconds, sniper, {
		forward = decision.facing,
	}))
	assert(answer.action == "Barrage", answer.action)
end)

runTest("it does not call out who it cannot see, reach or blame", function()
	for name, case in
		{
			hidden = { sniper = { inSight = false } },
			tooFar = { sniper = { position = Vector3.new(640, 20, 0) } },
			shielded = { sniper = { hasSpawnShield = true } },
			harmless = { sniper = {}, extra = { recentDamageSources = {} } },
			notReady = {
				sniper = {},
				extra = {
					cooldowns = {
						smashReadyAt = 0,
						specialReadyAt = 900,
						powerReadyAt = 900,
						chargeReadyAt = 0,
						commanderReadyAt = 0,
					},
				},
			},
		} :: { [string]: any }
	do
		local mind = KaijuMind.new("brontide", "Beam", makeMindConfig(), 7)
		local call = stepUntil(mind, makeSniper(case.sniper), 20, 12, "CallOut", case.extra)
		assert(not call, name)
	end
end)

runTest("a stagger breaks off the answer", function()
	local mind = KaijuMind.new("brontide", "Beam", makeMindConfig(), 8)
	local sniper = makeSniper()
	local call, at = stepUntil(mind, sniper, 20, 15, "CallOut")
	local decision: any = call
	mind:Step(sniperObs(at + 0.5, sniper, { isStaggered = true, isBusy = true }))
	local answer = mind:Step(sniperObs(at + decision.callOutSeconds, sniper, {
		forward = decision.facing,
	}))
	assert(answer.aimTargetId ~= "cmd:7", "it fired anyway")
end)

-- Beside a core at full health, with somebody a way off who may have made a fool of it.
local function besideCore(coreHealth: number, joker: { [string]: any }): any
	local mind = KaijuMind.new("brontide", "Beam", makeMindConfig(), 9)
	local city = makeCity("home", Vector3.new(-60, 15, 0), { coreHealth = coreHealth })
	local core = {
		id = "core_home",
		position = Vector3.new(-60, 15, 0),
		radius = 22,
		height = 60,
		isCore = true,
		cityId = "home",
	}
	local decision
	for tick = 0, 20 do
		-- It goes for the core first, and then they start.
		local isOn = tick >= 10
		local threat = makeSniper({
			position = Vector3.new(180, 15, 0),
			recentlyFiredAtKaiju = false,
			pull = if isOn then joker.pull else nil,
		});
		(mind :: any)._cityStage = "Core"
		decision = mind:Step(makeBaseObs({
			now = 20 + tick * 0.5,
			dt = 0.5,
			commanderCount = 1,
			cities = { city },
			buildings = { core },
			threats = { threat },
			cooldowns = {
				smashReadyAt = 0,
				specialReadyAt = 900,
				chargeReadyAt = 900,
				powerReadyAt = 900,
				commanderReadyAt = joker.readyAt or 0,
			},
		}))
		assertDecisionValid(decision, "teased")
	end
	return decision
end

runTest("it leaves a core for a commander who makes a fool of it, and for no other", function()
	local pull = 145
	local ignored = besideCore(600, {})
	assert(ignored.focusKind == "Core", `it wants {ignored.focusKind}`)
	local lured = besideCore(600, { pull = pull })
	assert(lured.focusId == "cmd:7", tostring(lured.focusId))
	assert(lured.action == "Move" and lured.moveDirection.X > 0.7, lured.action)
	local rested = besideCore(600, { pull = pull, readyAt = 900 })
	assert(rested.focusId == "cmd:7", "it can walk up to them before it may hit them again")
	local busy = besideCore(100, { pull = pull })
	assert(busy.focusKind == "Core", "a core that is nearly down comes first")
end)

runTest("it goes where somebody new is waiting for it, and else where it is easier", function()
	local function firstCity(isExpected: boolean, seed: number): string?
		local mind = KaijuMind.new("brontide", "Beam", makeMindConfig(), seed)
		local near = makeCity("AzureHarbour", Vector3.new(300, 15, 0), { defencePower = 0 })
		local theirs = makeCity("TitanFortress", Vector3.new(-1500, 15, 0), {
			defencePower = 260,
			commanderCount = 1,
			isExpected = isExpected,
		})
		return mind:Step(makeBaseObs({ now = 20, cities = { near, theirs } })).targetCityId
	end
	for seed = 1, 12 do
		assert(firstCity(true, seed) == "TitanFortress", "somebody new waits in vain")
		assert(firstCity(false, seed) == "AzureHarbour", "it goes for the hard one")
	end
end)

print(`\nSummary: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
