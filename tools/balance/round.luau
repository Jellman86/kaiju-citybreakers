--!strict

-- One whole round, second by second. Nobody has a position: the kaiju is on its way, at a
-- town, resting, or in one of three places in a city, and what is in reach of each is worked
-- out from the map. Every number of the game's comes from its own modules (Figures); what
-- people do is in `PLAY`, and is a guess unless it says otherwise.

local Figures = require("./figures")
local World = require("./world")
local load = require("./shared")

local BroodContract = load("BroodContract")
local CityCoreContract = load("CityCoreContract")
local CityGrowth = load("CityGrowth")
local CityHelp = load("CityHelp")
local Config = load("Config")
local CoreShield = load("CoreShield")
local EarlyRaid = load("EarlyRaid")
local EconomyContract = load("EconomyContract")
local KaijuGrowth = load("KaijuGrowth")
local KaijuRest = load("KaijuRest")
local KaijuRoster = load("KaijuRoster")
local LastStandRules = load("LastStandRules")
local RespawnRules = load("RespawnRules")
local RetreatRules = load("RetreatRules")
local SoloTuning = load("SoloTuning")
local SupplyContract = load("SupplyContract")
local TurretDefinitions = load("TurretDefinitions")
local UnitContract = load("UnitContract")
local WeakSpotContract = load("WeakSpotContract")
local WorksRules = load("WorksRules")

local REGIONS = World.Read()
local STATION, CORE = 90, 170

-- What players and the computer do. All guesses, except where a measurement is named.
local USUAL = table.freeze({
	-- Shares of what somebody who never misses or pauses would do, for a skill of 0 to 1.
	Effort = function(skill: number): number
		return 0.3 + 0.5 * skill
	end,
	-- The computer's kaiju breaks an undefended city in about 80 seconds once it is in it
	-- (docs/PLAYTESTS.md, "The Moon as a full level", one round on each map).
	ComputerEffort = 0.9,
	-- Energy a second in a town, and while wandering through a city.
	TownBite = 7,
	CityBite = 4,
	-- Seconds a player's kaiju spends on a city before it goes for the station.
	Wander = 30,
	-- And how much of that when it comes back to one after a rest.
	Return = 0.35,
	-- How often, in each siege, a player forgets to back off at all: this for somebody who has
	-- never played, nothing for the best.
	FightsToTheEnd = 0.5,
	-- Of the fire it was under, what still finds it on the way out of a city.
	FireBehind = 0.5,
	-- Of the wrecks in a city under attack, how often one is far enough from the kaiju for the
	-- crews to work on. And how much of its strength it loses to those who chase it, by skill.
	WreckInReach = 0.45,
	Chase = 0.12,
	-- Of a kaiju's time, on guns and units in reach: on its way through a city, and once it is
	-- at the station or the core. The rest goes on buildings.
	FightsOnTheWay = 0.6,
	FightsAtWork = 0.3,
	-- Between one gun and the next. A beam or a rock saves the walk now and then.
	WalkToGun = 3.5,
	-- Of a commander's time in a siege, shooting and seeing it.
	Shooting = 0.55,
	-- How often a second a commander in a siege is brought down.
	Downed = 0.012,
	-- From one purchase to the next, walking there included. Longer in a siege.
	ActionSeconds = 8,
	CratesTaken = 0.55,
	-- Of what Figures.Habits says guns and crews get done.
	Fire = 1,
	-- In a last stand (LastStandRules): seconds before a wave has found the kaiju, and how much
	-- of its walk it gives up to break them.
	WaveMeets = 9,
	WaveStops = 0.55,
	-- What the big attacks do more when they come back sooner, and all of it for the rampage
	-- that a double chain brings on: worth less than the waits alone, as nobody keeps up.
	StandOther = 1.4,
	StandUnits = 1.35,
	-- Where a commander's skill of 0 to 1 starts and how much it adds: shots that hit.
	Aim = 0.35,
})

export type Side = {
	-- 0 to 1, or nil for the computer.
	kaiju: number?,
	commanders: { number },
	kaijuId: string,
	region: string,
	soloLevel: number?,
	-- What the commanders buy: "Mixed", one kind of gun, or "Units".
	policy: string?,
	-- Tests of one thing at a time: no unit is ever driven, or the commanders do nothing.
	onFoot: boolean?,
	idle: boolean?,
	-- The factory is theirs from the start: anything but a first round as a commander.
	held: boolean?,
	-- Without a last stand (LastStandRules), to see what it does.
	noStand: boolean?,
	-- Other guesses than the usual, to see how much hangs on them (sure.luau).
	play: any?,
}
export type Outcome = {
	winner: "Kaiju" | "Commanders",
	seconds: number,
	-- The kaiju's health when the last stand began and the least it had in it; nil without one.
	stoodAt: number?,
	leastStood: number?,
	-- What was left: of the kaiju's health, or of the last city's station and core together.
	left: number,
	cities: number,
	retreats: number,
	evolvedAt: { number },
	arrivedAt: number,
	points: number,
	spent: number,
	timeUp: boolean,
	-- Damage done to the kaiju, by what did it.
	by: { [string]: number },
}
type Gun = {
	kind: string,
	tier: number,
	health: number,
	owner: number,
	-- Whether it can reach each of the three places at each tier.
	at: { [string]: { boolean } },
	guard: boolean,
}
type Unit = { id: string, health: number, owner: number }
type City = {
	index: number,
	radius: number,
	apart: number,
	guns: { Gun },
	units: { Unit },
	factory: number,
	automatic: boolean,
	station: number,
	core: number,
	standing: number,
	buildings: number,
	perk: string,
	repairedAt: number,
	aegisAt: number,
	buildReady: number,
	-- What the city sees to itself (CityHelp), and how often it has grown (CityGrowth).
	gunAt: number,
	plateAt: number,
	steps: number,
}
type Commander = {
	skill: number,
	city: number,
	points: number,
	earned: number,
	spent: number,
	busyUntil: number,
	backAt: number,
	downs: number,
	weapon: string,
	pointer: boolean,
	strikeAt: number,
	drives: string?,
	captured: number,
	crateAt: number,
}

local Round = {}
Round.Usual = USUAL

local KIND_OF = { "Core", "Station", "Wander" }

function Round.Run(side: Side, random: any): Outcome
	local PLAY = side.play or USUAL
	local region = REGIONS[side.region]
	local kind = KaijuRoster.Get(side.kaijuId)
	local isComputer = side.kaiju == nil
	local skill = side.kaiju or 0.5
	local alone = isComputer and #side.commanders == 1
	local lone = #side.commanders == 0
	local level = side.soloLevel or SoloTuning.First
	local pacing = SoloTuning.CityPace(level)
	local policy = side.policy or "Mixed"
	local count = if lone then Config.Round.SoloAiCityCount else #side.commanders
	local damageShare = CoreShield.DamageShare(#side.commanders, count)
	local help = CityHelp.For(#side.commanders, not isComputer)
	if help then
		damageShare *= help.Armour
	end
	local otherShare = CoreShield.OtherShare(damageShare)
	local limit = Config.Round.ActiveSeconds + Config.Round.SecondsPerCity * count

	-- The cities -----------------------------------------------------------------
	local function reach(kindOf: string, distances: { [string]: number }): { [string]: { boolean } }
		local at = {} :: { [string]: { boolean } }
		for _, place in KIND_OF do
			local list = {} :: { boolean }
			for tier = 1, 3 do
				table.insert(
					list,
					TurretDefinitions.Get(kindOf, tier).Range >= (distances[place] or math.huge)
				)
			end
			at[place] = list
		end
		return at
	end
	local order = table.clone(region.cities)
	for index = #order, 2, -1 do
		local other = random:NextInteger(1, index)
		order[index], order[other] = order[other], order[index]
	end
	local perks = {} :: { [string]: string }
	for _, definition in CityCoreContract.CityOrder do
		perks[definition.cityId] = definition.perk
	end
	local cities = {} :: { City }
	for index = 1, count do
		local plan = order[index]
		local guns = {} :: { Gun }
		for site, gunKind in plan.guns do
			local at = reach(gunKind, { Wander = plan.radius * random:NextNumber(0.4, 1) })
			for tier = 1, 3 do
				at.Core[tier] = site <= plan.reachCore[tier]
				at.Station[tier] = site <= plan.reachStation[tier]
			end
			table.insert(guns, {
				kind = gunKind,
				tier = if lone then 2 else 1,
				health = Figures.Gun(gunKind, if lone then 2 else 1).health,
				owner = if lone then 0 else -1,
				at = at,
				guard = false,
			})
		end
		for _, gunKind in { "Rocket", "MachineGun" } do
			table.insert(guns, {
				kind = gunKind,
				tier = 1,
				health = Figures.Gun(gunKind, 1).health,
				owner = 0,
				at = reach(gunKind, {
					Station = 60,
					Core = plan.coreToStation,
					Wander = plan.radius * random:NextNumber(0.4, 1),
				}),
				guard = true,
			})
		end
		table.insert(cities, {
			index = index,
			radius = plan.radius,
			apart = plan.coreToStation,
			guns = guns,
			units = {},
			factory = if lone then 1 else 0,
			automatic = lone,
			station = STATION,
			core = CORE,
			standing = plan.buildings,
			buildings = plan.buildings,
			perk = perks[plan.id],
			repairedAt = -math.huge,
			aegisAt = 0,
			buildReady = 0,
			gunAt = 0,
			plateAt = 0,
			steps = 0,
		})
	end
	local function hasPerk(perk: string): boolean
		for _, city in cities do
			if city.core > 0 and city.perk == perk then
				return true
			end
		end
		return false
	end

	local commanders = {} :: { Commander }
	for index, ability in side.commanders do
		table.insert(commanders, {
			skill = ability,
			city = index,
			points = EconomyContract.StartingDefenderPoints,
			earned = EconomyContract.StartingDefenderPoints,
			spent = 0,
			-- To the factory and its ring.
			busyUntil = 22 + 25 * (1 - ability),
			backAt = 0,
			downs = 0,
			weapon = "Blaster",
			pointer = false,
			strikeAt = 0,
			drives = nil,
			captured = 0,
			crateAt = SupplyContract.FirstDelaySeconds + SupplyContract.FallSeconds,
		})
		if side.held then
			commanders[index].busyUntil = 10
			cities[index].factory = 1
			table.insert(cities[index].units, { id = "Tank", health = 180, owner = index })
		end
	end

	-- The kaiju ------------------------------------------------------------------
	local whole = Figures.KaijuHealth(
		kind,
		count,
		if alone then SoloTuning.KaijuHealth(level) elseif help then help.KaijuHealth else 1
	)
	local health = whole
	local grown = {} :: { string }
	local bio, brood, restUntil = 0, 0, 0
	local windUsed = false
	local hurtAt = -math.huge
	local evolvedAt = {} :: { number }
	local pace = (if isComputer then Config.AiKaiju.WalkSpeed else Config.StarterKaiju.WalkSpeed)
		* kind.speed
	local effort = if isComputer then PLAY.ComputerEffort else PLAY.Effort(skill)
	if isComputer then
		-- KaijuMind waits longer between blows when there are few commanders.
		effort *= ({
			Config.AiKaiju.SoloDifficultyScale,
			0.94,
			1.05,
			Config.AiKaiju.MaxDifficultyScale,
		})[#side.commanders]
	end
	local raidsUntil = if alone
		then SoloTuning.HeadStart(level) + SoloTuning.RaidSeconds(level)
		else 0
	local delay = if isComputer
		then Config.AiKaiju.LandfallPauseSeconds + (if alone then SoloTuning.HeadStart(level) else 0)
		else 6 + 8 * (1 - skill)
	local function speedOut(): number
		return pace
			* Config.KaijuStride.OpenCountryMultiplier
			* (if table.find(grown, KaijuGrowth.Stride) then 1.22 else 1)
			-- A player sprints about a third of the way.
			* (if isComputer then 1 else 1.12)
			* 0.9
	end
	local where, togo, target = "Way", 0, 0
	local towards = "Town"
	togo = region.lairToTown
	local townLeft = region.townEnergy
	local placeUntil = 0
	local retreatAt = 0.12 + 0.45 * skill * random:NextNumber(0.5, 1.3)
	local forgets = random:NextNumber() < PLAY.FightsToTheEnd * (1 - skill)
	local leftFrom = "Wander"
	local retreats, arrivedAt, packCallAt, packUntil = 0, 0, 0, 0
	local packBites = 0
	local might = Figures.Might(kind, grown, isComputer)
	local mightAt = 0
	local flight = RetreatRules.For(kind.id)
	local runs, ranAt, ceiling = 0, -math.huge, 1
	local by = {} :: { [string]: number }
	-- The last stand: when it began, how many waves have come, and who is still out there.
	local standAt: number?, waves, stoodAt, leastStood = nil, 0, nil :: number?, 1
	local field = {} :: { Unit }
	local kindOfStand = LastStandRules.KindOf(not isComputer, #side.commanders)

	local function grow()
		if #grown >= 3 or bio < EconomyContract.EvolutionThresholds[#grown + 1] then
			return
		end
		local dealt = EconomyContract.DealEvolutions({
			has = function(id: string): boolean
				return table.find(grown, id) ~= nil
			end,
			leaps = kind.leaps,
			isPlayer = not isComputer,
			dealt = {},
			pick = function(most: number): number
				return random:NextInteger(1, most)
			end,
		})
		table.insert(grown, dealt[random:NextInteger(1, #dealt)])
		bio = 0
		table.insert(evolvedAt, 0)
	end
	local function hasGrown(id: string): boolean
		return table.find(grown, id) ~= nil
	end

	local function finish(winner: "Kaiju" | "Commanders", seconds: number, timeUp: boolean): Outcome
		local standing, left = 0, 0
		for _, city in cities do
			if city.core > 0 then
				standing += 1
				left = math.max(left, (city.core + city.station) / (CORE + STATION))
			end
		end
		local points, spent = 0, 0
		for _, commander in commanders do
			points += commander.earned
			spent += commander.spent
		end
		return {
			winner = winner,
			seconds = seconds,
			left = if winner == "Kaiju" then health / whole else left,
			cities = count - standing,
			retreats = retreats,
			evolvedAt = evolvedAt,
			arrivedAt = arrivedAt,
			points = points / math.max(1, #commanders),
			spent = spent / math.max(1, #commanders),
			timeUp = timeUp,
			by = by,
			stoodAt = stoodAt,
			leastStood = if stoodAt then leastStood else nil,
		}
	end

	for now = 1, limit do
		local city = if target > 0 then cities[target] else nil
		local isYoung = #grown == 0
		local inCity = where == "Wander" or where == "Station" or where == "Core"
		local siege = false
		for _, each in cities do
			siege = siege or each.station < STATION or each.core < CORE
		end

		local function eat(energy: number, isFight: boolean)
			if now >= restUntil and not (isFight and #grown == 0) then
				bio += energy
			end
			brood = math.min(BroodContract.MaximumEnergy, brood + energy)
			local before = #grown
			grow()
			if #grown > before then
				evolvedAt[#evolvedAt] = now
				restUntil = now + EconomyContract.EvolutionRestSeconds
			end
		end

		-- What it takes -------------------------------------------------------------
		local taken = 0
		local function hurt(amount: number, source: string, owner: number, share: number?)
			if hasGrown(KaijuGrowth.Hide) then
				amount *= 0.75
			end
			if lone then
				amount *= Config.Round.SoloAiDamageScale * SoloTuning.CityDamage(level) * SoloTuning.Mobilised(
					now
				)
			end
			taken += amount
			by[source] = (by[source] or 0) + amount
			local commander = commanders[owner]
			if commander then
				local pay = amount
					* (share or EconomyContract.DamagePointMultiplier)
					* (if isYoung then EconomyContract.YoungKaijuPoints else 1)
				commander.points += pay
				commander.earned += pay
			end
		end
		local best: { [number]: number } = {}
		if city and (inCity or where == "Leaving") then
			local place = if inCity then where else leftFrom
			local fire = PLAY.Fire * (if inCity then 1 else PLAY.FireBehind)
			local cadence = if hasPerk("TurretOvercharge") then 1.2 else 1
			for _, gun in city.guns do
				if gun.health > 0 and gun.owner >= 0 and gun.at[place][gun.tier] then
					local figure = Figures.Gun(gun.kind, gun.tier)
					-- A minigun looks to the pack first.
					local free = if gun.kind == "Minigun" and now < packUntil then 0.4 else 1
					hurt(figure.typical * figure.sight * cadence * free * fire, "guns", gun.owner)
					if gun.owner > 0 then
						best[gun.owner] =
							math.max(best[gun.owner] or 0, figure.typical * 1.2 * cadence)
					end
				end
			end
			for _, unit in city.units do
				local figure = Figures.Unit(unit.id, math.max(1, city.factory))
				hurt(
					figure.crew * Figures.Habits.CrewUptime * fire,
					"units",
					unit.owner,
					UnitContract.DamagePointShare
				)
			end
			if not isYoung then
				hurt(Figures.Jets() * fire * (if standAt then 1.5 else 1), "jets", 0)
			end
		end
		-- Those who have come out to meet it, for as long as it is outside.
		local isMet = false
		if standAt and not side.noStand then
			local each = LastStandRules.Waves[kindOfStand]
			while waves < LastStandRules.WavesBy(kindOfStand, now - standAt - PLAY.WaveMeets) do
				waves += 1
				for _, id in each[waves] do
					local tier = 1
					for _, other in cities do
						tier = if other.core > 0 then math.max(1, other.factory) else tier
					end
					table.insert(
						field,
						{ id = id, health = Figures.Unit(id, tier).health, owner = 0 }
					)
				end
			end
			if not inCity then
				for _, unit in field do
					hurt(Figures.Unit(unit.id, 1).crew * Figures.Habits.CrewUptime, "waves", 0)
				end
				hurt(Figures.Jets(), "jets", 0)
				isMet = #field > 0
			elseif city and #field > 0 then
				for _, unit in field do
					table.insert(city.units, unit)
				end
				table.clear(field)
			end
		end

		-- Commanders -----------------------------------------------------------------
		for index, commander in commanders do
			local home = cities[commander.city]
			if side.idle then
				break
			end
			if home.core <= 0 then
				-- On to a city that stands, with something to start again with.
				for _, other in cities do
					if other.core > 0 then
						commander.city = other.index
						break
					end
				end
				home = cities[commander.city]
				commander.points += EconomyContract.NewCityPoints
				commander.earned += EconomyContract.NewCityPoints
				commander.busyUntil = now + 14
				commander.drives = nil
			end
			local function earn(points: number)
				commander.points += points
				commander.earned += points
			end
			if now % EconomyContract.UpkeepIntervalSeconds == 0 then
				earn(
					math.round(
						(
							EconomyContract.UpkeepBasePoints
							+ EconomyContract.UpkeepMaxBuildingBonus
								* home.standing
								/ home.buildings
						) * (if hasPerk("EconomyBoost") then 1.35 else 1)
					)
				)
			end
			if now < commander.backAt then
				continue
			end
			local underAttack = inCity and target == commander.city
			if now >= commander.crateAt then
				local prepares = not siege and now < Config.Round.Stage1MobilizationSeconds
				commander.crateAt = now
					+ (
						if prepares
							then SupplyContract.MobilizationIntervalSeconds
							else SupplyContract.SiegeIntervalSeconds
					)
				if random:NextNumber() < PLAY.CratesTaken * (if underAttack then 0.4 else 1) then
					earn(SupplyContract.Points)
				end
			end
			if alone then
				for _, wave in EarlyRaid.Waves do
					if now == wave.anyway + 15 then
						-- Twelve or so points for each.
						earn(wave.count * 12)
					end
				end
			end

			if underAttack and city then
				-- The best thing they have: what they carry, a gun, or what they drive.
				local aim = PLAY.Aim + 0.5 * commander.skill
				local spots = 0.05 + 0.3 * commander.skill
				local bonus = 1 + spots * (WeakSpotContract.DamageMultiplier - 1)
				local own = Figures.Weapon(commander.weapon)
				local ride: string? = nil
				if not side.onFoot then
					for _, unit in city.units do
						local driven = Figures.Unit(unit.id, math.max(1, city.factory)).driven
						-- Not everybody likes flying.
						if
							driven * 0.7 > own and (commander.skill > 0.4 or unit.id ~= "Gunship")
						then
							own, ride = driven, unit.id
						end
					end
				end
				local manned = best[index] or 0
				if manned * 0.8 > own then
					own, ride = manned, nil
				end
				commander.drives = ride
				local busy = if now < packUntil then 0.45 else 1
				hurt(
					own * aim * bonus * PLAY.Shooting * busy,
					if ride then "driving" else "by hand",
					index
				)
				-- Each broken spot pays.
				local spotDamage = own
					* aim
					* spots
					* WeakSpotContract.DamageMultiplier
					* PLAY.Shooting
				if random:NextNumber() < spotDamage / (whole * WeakSpotContract.BreakFraction) then
					earn(WeakSpotContract.BreakPoints)
				end
				if commander.pointer and now >= commander.strikeAt then
					commander.strikeAt = now + load("AirstrikeRules").CooldownSeconds + 10
					local worth = Figures.Strike(
						if side.region == "deep"
							then "Submarine"
							elseif side.region == "moon" then "Warship"
							else "Bombers"
					)
					if random:NextNumber() < 0.35 + 0.5 * commander.skill then
						hurt(worth * 0.45, "strikes", index)
					end
				end
				if
					random:NextNumber()
					< PLAY.Downed * (if isComputer then 0.7 else 0.6 + 0.8 * skill)
				then
					commander.downs += 1
					commander.backAt = now + RespawnRules.Wait(commander.downs)
					if not isComputer then
						local trophy = Config.Rampage.Trophy
						health = math.min(whole, health + whole * trophy.HealShare)
						eat(trophy.Energy, true)
					end
				end
			end

			-- Spending ---------------------------------------------------------------
			if now < commander.busyUntil then
				continue
			end
			commander.busyUntil = now
				+ PLAY.ActionSeconds
					* (1.6 - commander.skill)
					* (if underAttack then 1.7 else 1)
			if home.factory == 0 then
				home.factory = 1
				-- The first tank is free.
				table.insert(home.units, { id = "Tank", health = 180, owner = index })
				continue
			end
			local free: Gun? = nil
			for _, gun in home.guns do
				if gun.owner < 0 and gun.health > 0 then
					free = gun
					break
				end
			end
			if free and not underAttack then
				free.owner = index
				earn(EconomyContract.CaptureRewardPoints)
				commander.busyUntil = now + 14 + 12 * (1 - commander.skill)
				continue
			end
			local function pay(cost: number): boolean
				if commander.points < cost then
					return false
				end
				commander.points -= cost
				commander.spent += cost
				return true
			end
			local repair = EconomyContract.CoreRepair
			if
				home.core < CORE * 0.6
				and now - home.repairedAt >= repair.CooldownSeconds
				and pay(repair.Cost)
			then
				home.repairedAt = now
				home.core =
					math.min(CORE, home.core + CoreShield.Mend(CORE, repair.Fraction, damageShare))
				continue
			end
			if commander.weapon == "Blaster" and now > 200 and commander.points > 260 then
				commander.weapon = "Longshot"
				pay(80)
				continue
			end
			if
				not commander.pointer
				and now > 260
				and commander.points > 320
				and commander.skill > 0.4
			then
				commander.pointer = true
				pay(160)
				continue
			end
			-- Guns: what is broken first, then new ones up to a few, then better ones.
			local mine, cheapest, cheapestCost = 0, nil :: Gun?, math.huge
			local wreck: number? = nil
			local hurtGun: Gun? = nil
			for slot, gun in home.guns do
				if gun.owner ~= index and not (gun.owner == 0 and gun.guard) then
					continue
				end
				if gun.health <= 0 then
					wreck = slot
					continue
				end
				if not gun.guard then
					mine += 1
				end
				if gun.health < Figures.Gun(gun.kind, gun.tier).health * 0.6 then
					hurtGun = gun
				end
				local cost = EconomyContract.GetUpgradeCost(gun.kind, gun.tier + 1)
				if gun.tier < 3 and cost and cost < cheapestCost then
					cheapest, cheapestCost = gun, cost
				end
			end
			if wreck and not underAttack then
				local gun = home.guns[wreck]
				if pay(EconomyContract.GetRebuildCost(gun.kind) or 0) then
					gun.tier, gun.health = 1, Figures.Gun(gun.kind, 1).health
					continue
				end
			end
			if hurtGun and not underAttack then
				local most = Figures.Gun(hurtGun.kind, hurtGun.tier).health
				if
					pay(
						EconomyContract.GetRepairCost(
							hurtGun.kind,
							hurtGun.tier,
							hurtGun.health / most
						) or 0
					)
				then
					hurtGun.health = most
					continue
				end
			end
			local wantsUnits = policy == "Units"
				or (policy == "Mixed" and #home.units < 2 and mine >= 4)
			if wantsUnits then
				local tier = home.factory
				local cost = UnitContract.UpgradeCost[tier + 1]
				if cost and #home.units >= 2 and commander.points >= cost then
					pay(cost)
					home.factory += 1
					continue
				end
				local wanted = if tier >= 3 and random:NextNumber() < 0.4
					then "SiegeTank"
					elseif tier >= 2 and random:NextNumber() < 0.5 then "Gunship"
					else "Tank"
				local unit = UnitContract.Get(wanted)
				local ofKind = 0
				for _, other in home.units do
					ofKind += if other.id == wanted then 1 else 0
				end
				if
					unit
					and ofKind < unit.limit
					and #home.units < UnitContract.Capacity[tier]
					and pay(unit.cost)
				then
					table.insert(home.units, {
						id = wanted,
						health = Figures.Unit(wanted, tier).health,
						owner = index,
					})
					commander.busyUntil = now + WorksRules.Seconds(wanted, tier)
					continue
				elseif policy == "Units" then
					continue
				end
			end
			local choice = if policy == "Mixed" or policy == "Units"
				then TurretDefinitions.Kinds[random:NextInteger(1, 4)]
				else policy
			-- A few, then better ones, then more: what the goal card tells them to do.
			local wantsNew = mine < 5
				or (not cheapest and mine < 3 + Config.Turrets.MaximumPlacedPerPlayer)
			if wantsNew then
				if pay(EconomyContract.GetPlacementCost(choice) or 0) then
					-- Between the core and the station, a street or two to the side.
					local along = home.apart * random:NextNumber(0.1, 0.9)
					local aside = random:NextNumber(40, 150)
					table.insert(home.guns, {
						kind = choice,
						tier = 1,
						health = Figures.Gun(choice, 1).health,
						owner = index,
						at = reach(choice, {
							Core = math.sqrt(along ^ 2 + aside ^ 2),
							Station = math.sqrt((home.apart - along) ^ 2 + aside ^ 2),
							Wander = home.radius * random:NextNumber(0.3, 0.9),
						}),
						guard = false,
					})
				end
			elseif cheapest and pay(cheapestCost) then
				local before = Figures.Gun(cheapest.kind, cheapest.tier).health
				cheapest.tier += 1
				cheapest.health += Figures.Gun(cheapest.kind, cheapest.tier).health - before
			end
		end

		-- What a city does for its commander -------------------------------------------
		for index, each in cities do
			if not help or each.core <= 0 then
				continue
			end
			local near = inCity and target == index
			if
				each.factory > 0
				and now >= each.buildReady
				and CityHelp.HasRoom(#each.units, UnitContract.Capacity[each.factory])
			then
				local counts = {} :: { [string]: number }
				for _, unit in each.units do
					counts[unit.id] = (counts[unit.id] or 0) + 1
				end
				local wanted = if each.factory >= 3 and not counts.SiegeTank
					then "SiegeTank"
					elseif each.factory >= 2 and (counts.Gunship or 0) < math.min(
						3,
						counts.Tank or 0
					) then "Gunship"
					else "Tank"
				each.buildReady = now + help.UnitSeconds + WorksRules.Seconds(wanted, each.factory)
				table.insert(each.units, {
					id = wanted,
					health = Figures.Unit(wanted, each.factory).health,
					owner = index,
				})
			end
			if now >= each.gunAt then
				for _, gun in each.guns do
					local most = Figures.Gun(gun.kind, gun.tier).health
					if gun.owner < 0 or gun.health >= most then
						continue
					elseif gun.health > 0 then
						gun.health = math.min(most, gun.health + most * help.GunShare)
					elseif not near or random:NextNumber() < PLAY.WreckInReach then
						gun.tier = 1
						gun.health = Figures.Gun(gun.kind, 1).health
					else
						continue
					end
					each.gunAt = now + help.GunSeconds
					break
				end
			end
			-- While it is being hit they stay away (CityHelp.CalmSeconds).
			if now >= each.plateAt and not (near and where ~= "Wander") then
				each.plateAt = now + help.PlateSeconds
				if each.station > 0 then
					each.station = math.min(STATION, each.station + STATION * help.PlateShare)
				else
					each.core = math.min(CORE, each.core + CORE * help.PlateShare)
				end
			end
		end

		-- Cities the computer runs ------------------------------------------------------
		for _, each in cities do
			if each.automatic and each.core > 0 then
				each.factory = math.clamp(1 + now // 110, 1, 3)
				local most = ({ 3, 5, 6 })[each.factory] + CityGrowth.Room(now, pacing)
				while each.steps < CityGrowth.Steps(now, pacing) do
					each.steps += 1
					local worst: Gun? = nil
					for _, gun in each.guns do
						if
							gun.health > 0
							and gun.tier < 3
							and (not worst or gun.tier < worst.tier)
						then
							worst = gun
						end
					end
					if worst then
						local before = Figures.Gun(worst.kind, worst.tier).health
						worst.tier += 1
						worst.health += Figures.Gun(worst.kind, worst.tier).health - before
					end
				end
				if #each.units < most and now >= each.buildReady then
					each.buildReady = now + Config.Factories.DefaultSpawnIntervalSeconds
					local counts = {} :: { [string]: number }
					for _, unit in each.units do
						counts[unit.id] = (counts[unit.id] or 0) + 1
					end
					local wanted = if each.factory >= 3 and not counts.SiegeTank
						then "SiegeTank"
						elseif
							each.factory >= 2 and (counts.Gunship or 0) < (counts.Tank or 0)
						then "Gunship"
						else "Tank"
					table.insert(each.units, {
						id = wanted,
						health = Figures.Unit(wanted, each.factory).health,
						owner = 0,
					})
				end
			end
		end

		-- The kaiju's turn ----------------------------------------------------------------
		health -= taken
		if taken > 0.5 then
			hurtAt = now
		end
		if
			health > 0
			and health < whole * KaijuGrowth.WindAt
			and hasGrown(KaijuGrowth.Wind)
			and not windUsed
		then
			windUsed = true
			health += whole * KaijuGrowth.WindHeal
		end
		if health <= 0 then
			health = 0
			return finish("Commanders", now, false)
		end
		local away = not inCity and where ~= "Leaving"
		local rate = KaijuRest.Rate(away, now - hurtAt, isComputer)
		if isComputer and where == "Rest" then
			health = math.max(health, math.min(whole * ceiling, health + whole * rate))
		else
			health = math.min(whole, health + whole * rate)
		end

		if now < delay then
			continue
		end
		if mightAt ~= #grown then
			mightAt = #grown
			might = Figures.Might(kind, grown, isComputer)
		end
		if isMet and #field > 0 then
			local slot = random:NextInteger(1, #field)
			local breaks = field[slot].health
				/ math.max(1, might.vehicle * PLAY.StandUnits * effort)
			if random:NextNumber() < 1 / (breaks + PLAY.WalkToGun * 1.6) then
				table.remove(field, slot)
				eat(EconomyContract.BioEnergyReward.VehicleDestroyed, true)
			end
		end
		if stoodAt then
			leastStood = math.min(leastStood, health / whole)
		end
		if where == "Way" then
			togo -= speedOut() * (if isMet then 1 - PLAY.WaveStops else 1)
			-- Perigon goes over the hills in leaps.
			if kind.leaps then
				togo -= speedOut() * 0.5
			end
			if togo <= 0 then
				if towards == "Town" then
					where = "Town"
				else
					where = "Wander"
					forgets = random:NextNumber() < PLAY.FightsToTheEnd * (1 - skill)
					arrivedAt = if arrivedAt == 0 then now else arrivedAt
					placeUntil = now
						+ (
							if isComputer
								then math.min(
									Config.AiKaiju.MaxCityRampageSeconds,
									random:NextNumber(45, 75)
								)
								else PLAY.Wander
									* random:NextNumber(0.4, 1.6)
									-- Back from a rest it knows where it was going.
									* (if retreats > 0 then PLAY.Return else 1)
						)
				end
			end
		elseif where == "Town" then
			local bite =
				math.min(townLeft, PLAY.TownBite * (if isComputer then 0.85 else 0.5 + skill))
			townLeft -= bite
			eat(bite, false)
			if townLeft <= 0 then
				townLeft = region.townEnergy
				togo = region.townToTown
				where = "Way"
			elseif #grown > 0 and now >= raidsUntil then
				towards = "City"
				togo = region.townToCity
				where = "Way"
			end
		elseif where == "Leaving" then
			togo -= pace * 1.5
			if togo <= 0 then
				where = "Rest"
			end
		elseif where == "Rest" then
			if isComputer then
				if
					now - ranAt >= flight.BackBy
					or (now - ranAt >= flight.BackFrom and health >= whole * ceiling * 0.98)
				then
					where, towards = "Way", "City"
					togo = flight.Ideal
				end
			elseif health >= whole * 0.88 or limit - now < 100 then
				where = "Way"
				towards = "City"
				togo = 700
			end
		end

		-- The next city to go for: the one it was at, or the first that stands.
		if towards == "City" and (target == 0 or cities[target].core <= 0) then
			target = 0
			for index, each in cities do
				if each.core > 0 then
					target = index
					break
				end
			end
		end

		if
			city
			and (where == "Wander" or where == "Station" or where == "Core")
			and city.core > 0
		then
			local time = effort
			-- Its pack: a call whenever there is enough to pay for one.
			if #commanders > 0 and brood >= BroodContract.Cost and now >= packCallAt then
				brood -= BroodContract.Cost
				packCallAt = now
					+ BroodContract.CooldownSeconds
					+ (if isComputer then 14 else 30 * (1 - skill))
				local pack = Figures.Pack(kind.id, #grown, #commanders, if alone then level else 0)
				local fire = 14
				for _, gun in city.guns do
					if gun.health > 0 and gun.owner >= 0 and gun.at[where][gun.tier] then
						fire += Figures.Gun(gun.kind, gun.tier).pack * 0.2
					end
				end
				packUntil = now + math.clamp(pack.health / fire, 4, 30)
				packBites = pack.bites * 0.35
				for _, commander in commanders do
					if commander.city == target then
						commander.points += pack.points * 0.7
						commander.earned += pack.points * 0.7
					end
				end
			end
			-- Guns and units in reach take some of its time.
			local shooters = {} :: { Gun }
			for _, gun in city.guns do
				if gun.health > 0 and gun.at[where][gun.tier] then
					table.insert(shooters, gun)
				end
			end
			local fights = if #shooters + #city.units == 0
				then 0
				elseif where == "Wander" then PLAY.FightsOnTheWay
				else PLAY.FightsAtWork
			local gunShare = #shooters / math.max(1, #shooters + #city.units)
			if #shooters > 0 then
				local gun = shooters[random:NextInteger(1, #shooters)]
				if now < packUntil then
					gun.health -= packBites
				end
				-- Reaching one takes longer than breaking it.
				local breaks = gun.health / math.max(1, might.turret * time)
				if random:NextNumber() < fights * gunShare / (breaks + PLAY.WalkToGun) then
					gun.health = 0
				end
				if gun.health <= 0 then
					gun.health = 0
					eat(EconomyContract.BioEnergyReward.TurretDestroyed, true)
				end
			end
			if #city.units > 0 then
				local slot = random:NextInteger(1, #city.units)
				local unit = city.units[slot]
				local breaks = unit.health
					/ math.max(1, might.vehicle * time * (if standAt then PLAY.StandUnits else 1))
				if
					random:NextNumber()
					< fights * (1 - gunShare) / (breaks + PLAY.WalkToGun * 1.6)
				then
					table.remove(city.units, slot)
					eat(EconomyContract.BioEnergyReward.VehicleDestroyed, true)
				end
			end
			-- And the rest goes on the city.
			local blow = might.plain * damageShare
				+ might.other * otherShare * (if standAt then PLAY.StandOther else 1)
			local onto = blow * time * (1 - fights)
			if where == "Wander" then
				eat(PLAY.CityBite * time * 1.3, false)
				city.standing = math.max(0, city.standing - 0.45 * time)
				if hasGrown(KaijuGrowth.Eater) then
					health = math.min(whole, health + whole * KaijuGrowth.EaterShare * 0.45 * time)
				end
				if now >= placeUntil then
					where = if city.station > 0 then "Station" else "Core"
					placeUntil = now + city.radius * 0.5 / pace
				end
			elseif where == "Station" and now >= placeUntil then
				city.station -= onto
				if city.station <= 0 then
					city.station = 0
					health =
						math.min(whole, health + whole * Config.Round.KaijuPowerStationHealFraction)
					eat(EconomyContract.BioEnergyReward.PowerStationDestroyed, false)
					where = "Core"
					placeUntil = now + city.apart / pace
				end
			elseif where == "Core" and now >= placeUntil then
				city.core -= onto
				if hasPerk("AegisShield") and now >= city.aegisAt then
					city.aegisAt = now + 25
					city.core = math.min(CORE, city.core + CoreShield.Mend(CORE, 0.15, damageShare))
				end
				if city.core <= 0 then
					city.core = 0
					local feast = hasGrown(KaijuGrowth.Core)
					if feast then
						whole += KaijuGrowth.CoreHealth
					end
					health = math.min(
						whole,
						health
							+ whole
								* (if feast then 0.35 else Config.Round.KaijuCoreKillHealFraction)
					)
					local standing = false
					for _, each in cities do
						standing = standing or each.core > 0
					end
					if not standing then
						return finish("Kaiju", now, false)
					end
					target = 0
					where = "Way"
					togo = region.cityToCity
					local still = 0
					for _, each in cities do
						still += if each.core > 0 then 1 else 0
					end
					if LastStandRules.IsDue(count, still, limit - now) then
						stoodAt = health / whole
						if not side.noStand then
							standAt = now + math.ceil(LastStandRules.AfterSeconds)
							for _, each in cities do
								for _, gun in each.guns do
									if each.core > 0 and gun.health <= 0 then
										gun.tier = if lone then 2 else 1
										gun.owner = math.max(gun.owner, 0)
										gun.health = Figures.Gun(gun.kind, gun.tier).health
									end
								end
							end
						end
					end
				end
			end
			-- Time to go? A player's kaiju backs off to heal. The computer's goes for another
			-- city if there is one, and otherwise fights on (KaijuMind:_checkAbandonOrCover).
			local nearlyDone = where == "Core" and city.core < CORE * 0.35
			if where ~= "Way" and not nearlyDone then
				-- The computer's runs from a fight it is losing (RetreatRules), and is shot at
				-- by whoever goes after it.
				local line = flight.Line + flight.Haste / 2 - (if runs > 0 then flight.Wiser else 0)
				if
					isComputer
					and #grown > 0
					and runs < flight.Most
					and health <= whole * line
					and health > whole * flight.TooLate
					and limit - now >= flight.LastSeconds
					and now - ranAt >= flight.AgainSeconds + flight.BackBy
					and taken / whole > onto / (CORE + STATION)
				then
					runs += 1
					ranAt = now
					leftFrom = where
					where, togo = "Leaving", flight.Ideal * 0.6
					retreats += 1
					local best = 0
					for _, commander in commanders do
						best = math.max(best, commander.skill)
					end
					local shot = PLAY.Chase * best * random:NextNumber(0, 2)
					health -= whole * math.min(shot, health / whole - 0.02)
					ceiling =
						math.max(flight.CeilingLeast, flight.Ceiling - shot * flight.ChasedCost)
					continue
				end
				if not isComputer and not forgets and health < whole * retreatAt then
					leftFrom = where
					where = "Leaving"
					togo = city.radius * 0.8 + KaijuRest.Margin
					retreats += 1
				elseif
					isComputer
					and count > 1
					and taken * 8 > whole * Config.AiKaiju.RetreatDamageFraction
				then
					for index, each in cities do
						if index ~= target and each.core > 0 then
							target = index
							where = "Way"
							togo = region.cityToCity
							retreats += 1
							break
						end
					end
				end
			end
		end
	end
	return finish("Commanders", limit, true)
end

return table.freeze(Round)
