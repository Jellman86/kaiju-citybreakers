--!strict

-- One whole round, second by second. Nobody has a position: the kaiju is on its way, at a
-- town, resting, or in one of three places in a city, and what is in reach of each is worked
-- out from the map. Every number of the game's comes from its own modules (Figures); what
-- people do is in `PLAY`, and is a guess unless it says otherwise.

local Figures = require("./figures")
local World = require("./world")
local load = require("./shared")

local AirbaseContract = load("AirbaseContract")
local AirstrikeRules = load("AirstrikeRules")
local BroodContract = load("BroodContract")
local CityCoreContract = load("CityCoreContract")
local CityGrowth = load("CityGrowth")
local CityHelp = load("CityHelp")
local CityRuin = load("CityRuin")
local ClimbRules = load("ClimbRules")
local Config = load("Config")
local CoreShield = load("CoreShield")
local EarlyRaid = load("EarlyRaid")
local EconomyContract = load("EconomyContract")
local FillRules = load("FillRules")
local GameMode = load("GameMode")
local HeartRules = load("HeartRules")
local JetContract = load("JetContract")
local JackpotRules = load("JackpotRules")
local KaijuGrowth = load("KaijuGrowth")
local KaijuRest = load("KaijuRest")
local KaijuRoster = load("KaijuRoster")
local KaijuSprint = load("KaijuSprint")
local MineRules = load("MineRules")
local NestContract = load("NestContract")
local RamRules = load("RamRules")
local LastMinute = load("LastMinute")
local LastStandRules = load("LastStandRules")
local RespawnRules = load("RespawnRules")
local RetreatRules = load("RetreatRules")
local RoundLength = load("RoundLength")
local RoundTwist = load("RoundTwist")
local SoloTuning = load("SoloTuning")
local SupplyContract = load("SupplyContract")
local TauntRules = load("TauntRules")
local TeamTuning = load("TeamTuning")
local TimberRules = load("TimberRules")
local TreasureRules = load("TreasureRules")
local TurretDefinitions = load("TurretDefinitions")
local UnitContract = load("UnitContract")
local WeakSpotContract = load("WeakSpotContract")
local WeaponContract = load("WeaponContract")
local WorksRules = load("WorksRules")
local WorldPlan = load("WorldPlan")

local REGIONS = World.Read()
local STATION, CORE = 90, 170
-- As in TransportService: a free buggy or helicopter is back after this, or twice as long if
-- somebody drove it into the kaiju.
local RIDE_SECONDS = 15

-- What players and the computer do. All guesses, except where a measurement is named.
local USUAL = table.freeze({
	-- Shares of what somebody who never misses or pauses would do, for a skill of 0 to 1.
	Effort = function(skill: number): number
		return 0.3 + 0.5 * skill
	end,
	-- The computer's kaiju breaks an undefended city in about 80 seconds once it is in it
	-- (docs/PLAYTESTS.md, "The Moon as a full level", one round on each map).
	ComputerEffort = 0.9,
	-- And how much of what shortens its waits (KaijuMind: more commanders, more guns, less
	-- health) comes out as harm done. The blows themselves take as long as ever.
	ComputerQuickness = 0.8,
	-- Going round to a flank, half of it behind a tall building: what still finds it.
	Flanking = 0.7,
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
	-- Of the time that the kaiju is in somebody else's city, how much they fight there and not
	-- see to their own. Nobody knows; `sure.luau` and `last_stand.luau` have it at nothing.
	Helps = 0,
	-- How often a second a commander in a siege is brought down.
	Downed = 0.012,
	-- From one purchase to the next, walking there included. Longer in a siege.
	ActionSeconds = 8,
	-- Of the crates that come down, so many are opened: this, and so much more by skill.
	CratesTaken = 0.35,
	CratesSkill = 0.4,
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
	-- Of the time of a computer's kaiju that has turned on the rescuers of a lone commander.
	FightsRescuers = 0.85,
	-- Where a commander's skill of 0 to 1 starts and how much it adds: shots that hit.
	Aim = 0.35,

	-- Everything from here on came with the night of 27 December 2026. Nobody has played with
	-- any of it, so these are plain guesses.
	-- How much of a run a player remembers to make, of what KaijuSprint allows out there.
	Sprints = 0.75,
	-- A second, for a commander in a siege who has what it takes: setting off to ram it, to
	-- climb it or to make a face at it. A little more than once a minute, all three together.
	Rams = 0.012,
	Climbs = 0.008,
	Taunts = 0.005,
	-- Seconds without shooting that a ram costs, thrown clear and shielded.
	RamSeconds = 9,
	ClimbUpSeconds = 5,
	-- A person shakes them off after so long on average.
	ShakenAfter = 5,
	-- While it is down everybody turns round and shoots.
	Rushes = 0.85,
	-- How often a calm commander thinks of a mine, and what one second does to each mine that
	-- lies in a city the kaiju walks about in, and in one where it stands and hits a core.
	Lays = 0.35,
	Treads = 0.011,
	TreadsAtWork = 0.003,
	Sweeps = 0.004,
	NextMine = 0.25,
	-- How often a falling tower, or a building that explodes, has a gun under it.
	Crushes = 0.1,
	-- Who goes for a treasure: this and half as much again as their skill.
	Treasure = 0.15,
	-- Of the star rocks that fall, how many somebody gets to.
	Rocks = 0.35,
	-- Having both big attacks ready at once saves half of their wait, on average.
	Readied = 0.5,
	-- What the dark leaves of a crew's fire, before what RoundTwist.Sight says.
	Dark = 0.4,
	-- And how often in a second a kaiju that walks about in it comes near to a gun.
	Stumbles = 0.04,

	-- Airbases, planes and nests, from 28 December 2026. Plain guesses, too, but for what a pilot
	-- does in a second: jet_pilot.luau flies that.
	-- How often somebody with nothing better to do goes to take the airbase (and by skill), and
	-- how long that is, there and back.
	TakesAirbase = 0.3,
	AirbaseSeconds = 22,
	-- They go when they can afford nothing else, which is when the card says so (GuideRules).
	ShortOf = 90,
	-- A second in a siege, setting off to fly, for somebody who can; and how long they are up.
	FliesOff = 0.03,
	FlightSeconds = 45,
	Pilot = function(skill: number): number
		return 12.5 + 21 * skill ^ 2.6
	end,
	-- A second up there, being caught by the kaiju or flying into a house.
	PlaneLost = 0.02,
	-- How many yellow spots a pilot hits, to somebody on foot, and how often one that still flies
	-- at the end is flown into the kaiju.
	PilotSharp = 0.4,
	PlaneRams = 0.35,
	-- To the base and up, with nothing shot at meanwhile.
	SetOffSeconds = 12,
	PlaneCost = JetContract.Cost,
	-- How often a kaiju goes by a nest on its way to a city: a player, more by skill, and the
	-- computer. How much further that is.
	SeeksNest = 0.35,
	SeeksNestSkill = 0.4,
	ComputerSeeksNest = 0.6,
	NestDetour = 280,
	-- Of the time with a nest awake, how much there is a razorwing about: they do not last long.
	WingsUp = 0.45,
	-- While there is one: what aircraft and pilots still do, what a gunship loses in a second,
	-- how much of a rocket launcher's fire goes at it, and what it costs the people below.
	WingsAir = 0.5,
	WingsGunship = 6,
	WingsRockets = 0.5,
	WingsShooting = 0.88,
	WingsDowned = 0.004,
	-- A second, somebody out there breaking a nest that is awake.
	BreaksNest = 0.004,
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
	-- The factory is theirs from the start, as it always is.
	held: boolean?,
	-- Which sort of round of a run it is (RunRules), and how often each twist has come up.
	kind: string?,
	drawn: { [string]: number }?,
	-- Without a last stand (LastStandRules), or without a last minute, to see what they do.
	noStand: boolean?,
	noMinute: boolean?,
	-- This twist and no other, whatever sort of round it is.
	twist: string?,
	-- Total Destruction: every city has to come down whole (CityRuin).
	ruin: boolean?,
	-- As it was in version 37: every airbase open from the start, no planes to fly, no nests.
	noAir: boolean?,
	-- How many guns of their own somebody may have in one city, if not what the game says.
	gunLimit: number?,
	-- And what the hits of a gun that fires by itself pay.
	gunShare: number?,
	-- What they voted for about the empty cities (FillRules), if not what is usual.
	fill: string?,
	-- Instead of `Helps` below.
	helps: number?,
	-- Other guesses than the usual, to see how much hangs on them (sure.luau).
	play: any?,
}
export type Outcome = {
	-- The most guns of their own that anybody had in one city.
	mostGuns: number,
	winner: "Kaiju" | "Commanders",
	seconds: number,
	-- The kaiju's health when the last stand began and the least it had in it; nil without one.
	stoodAt: number?,
	leastStood: number?,
	-- Whether it was still going on in the last minute.
	standInMinute: boolean,
	-- What was left: of the kaiju's health, or of the last city's station and core together.
	left: number,
	cities: number,
	retreats: number,
	-- How often the computer's kaiju left a city that hurt it for another.
	changes: number,
	evolvedAt: { number },
	arrivedAt: number,
	points: number,
	spent: number,
	timeUp: boolean,
	-- Damage done to the kaiju, by what did it, and what paid the commanders.
	by: { [string]: number },
	paid: { [string]: number },
	-- When a kaiju in a city was first shot at. The longest the kaiju walked, and the longest it
	-- was away from the fight, walking and resting together. The longest a commander was dead, and
	-- had nothing to do: dead, on the way to another city, or out of points in a quiet one.
	fightAt: number,
	walk: number,
	away: number,
	dead: number,
	quiet: number,
	-- Health the kaiju lost in the worst ten seconds, as a share of all of it.
	worst: number,
	-- How long it was at a power station, and at a core until its heart was loose, for every one
	-- that it broke. Without the time it was away in between.
	stations: { number },
	cores: { number },
	-- Planes bought, and nests woken.
	planes: number,
	nests: number,
	-- What each city in turn cost the kaiju, as a share of its health, healed or not.
	cost: { number },
	twists: { string },
}
type Gun = {
	kind: string,
	tier: number,
	health: number,
	owner: number,
	-- Whether it can reach each of the three places at each tier.
	at: { [string]: { boolean } },
	-- How far off they are, where it has made the kaiju out in the dark, and its health then.
	far: { [string]: number },
	sees: string?,
	was: number?,
	guard: boolean,
	-- Bought by the commander, who may only have so many of those.
	isBuilt: boolean?,
}
type Unit = { id: string, health: number, owner: number }
type City = {
	id: string,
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
	-- Whose mines lie in its streets, 0 for the city's own. And whether the kaiju goes for its
	-- heart, once it is time.
	mines: { number },
	heart: boolean,
	-- When the computer's kaiju, having left it for another, may think of it again.
	shunnedUntil: number,
	tall: number,
	stationFor: number,
	-- How far its station and its core have cracked (CityRuin.StageOf).
	stationCracks: number,
	coreCracks: number,
	coreFor: number,
	-- Whether its aircraft fly, and how many of them have a commander in them.
	airOpen: boolean,
	piloted: number,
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
	-- Until when they shoot at nothing, because they are up to something.
	awayUntil: number,
	rams: number,
	ramAt: number,
	climbAt: number,
	climbsUntil: number,
	tauntAt: number,
	minesPaid: number,
	treasureAt: number,
	hasHelper: boolean,
	-- Until when they fly, and how many planes they have had.
	fliesUntil: number,
	planes: number,
	actions: number,
	actionsBefore: number,
	didAt: number,
}

local Round = {}
Round.Usual = USUAL
Round.Station, Round.Core = STATION, CORE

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
	local helps = side.helps or PLAY.Helps
	local count = if lone
		then Config.Round.SoloAiCityCount
		else FillRules.Cities(#side.commanders, side.fill or FillRules.Default.id)
	local damageShare =
		CoreShield.DamageShare(#side.commanders, FillRules.SolidCities(#side.commanders, count))
	local help = CityHelp.For(#side.commanders, not isComputer)
	local isRuin = side.ruin == true
	local armour = if help then help.Armour else 1
	GameMode.SetInPlay(GameMode.Get(if isRuin then "ruin" else "cores"))
	if help then
		damageShare *= help.Armour
	end
	local otherShare = CoreShield.OtherShare(damageShare)
	local limit = RoundLength.For(count)
	local function pick(most: number): number
		return random:NextInteger(1, most)
	end
	local sort = side.kind or "WarmUp"
	local drawn = side.drawn or {}
	local twists = RoundTwist.Draw({
		map = side.region,
		kind = sort,
		last = {},
		drawn = drawn,
		pick = pick,
	})
	if side.twist then
		twists = { RoundTwist.Get(side.twist) }
	end
	RoundTwist.SetInPlay(twists, sort)
	local twistIds = {} :: { string }
	for _, twist in twists do
		table.insert(twistIds, twist.id)
		drawn[twist.id] = (drawn[twist.id] or 0) + 1
	end
	local pointTimes = RoundTwist.PointTimes()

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
		local isRun = index > #side.commanders -- By the computer.
		local plan = order[index]
		local guns = {} :: { Gun }
		for site, gunKind in plan.guns do
			local far = {
				Wander = plan.radius * random:NextNumber(0.4, 1),
				Core = plan.toCore[site],
				Station = plan.toStation[site],
			}
			local at = reach(gunKind, { Wander = far.Wander })
			for tier = 1, 3 do
				at.Core[tier] = site <= plan.reachCore[tier]
				at.Station[tier] = site <= plan.reachStation[tier]
			end
			table.insert(guns, {
				kind = gunKind,
				tier = if isRun then 2 else 1,
				health = Figures.Gun(gunKind, if isRun then 2 else 1).health,
				owner = if isRun then 0 else -1,
				at = at,
				far = far,
				guard = false,
			})
		end
		for _, gunKind in { "Rocket", "MachineGun" } do
			local far = {
				Station = 60,
				Core = plan.coreToStation,
				Wander = plan.radius * random:NextNumber(0.4, 1),
			}
			table.insert(guns, {
				kind = gunKind,
				tier = 1,
				health = Figures.Gun(gunKind, 1).health,
				owner = 0,
				at = reach(gunKind, far),
				far = far,
				guard = true,
			})
		end
		table.insert(cities, {
			index = index,
			radius = plan.radius,
			apart = plan.coreToStation,
			guns = guns,
			units = {},
			factory = if isRun then 1 else 0,
			automatic = isRun,
			id = plan.id,
			-- In Total Destruction `core` is what is left of the whole city.
			station = if isRuin then 0 else STATION,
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
			mines = if isRun then table.create(MineRules.ComputersEach, 0) else {},
			heart = random:NextNumber()
				< (if isComputer then HeartRules.AiChance else 0.4 + 0.5 * skill),
			shunnedUntil = 0,
			tall = plan.tall,
			stationFor = 0,
			stationCracks = 0,
			coreCracks = 0,
			coreFor = 0,
			airOpen = isRun or side.noAir == true,
			piloted = 0,
		})
	end
	-- In which order the kaiju goes to them.
	local route = table.create(count, 0)
	for index in route do
		route[index] = index
	end
	if count > #side.commanders and not lone then
		for index = count, 2, -1 do
			local other = random:NextInteger(1, index)
			route[index], route[other] = route[other], route[index]
		end
	end
	-- Until when the nest it woke hatches, or before when it cannot be woken again.
	local nestAwake, nestRests = false, 0
	local planes, nestsWoken = 0, 0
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
			awayUntil = 0,
			rams = 0,
			ramAt = 0,
			climbAt = 0,
			climbsUntil = 0,
			tauntAt = 0,
			minesPaid = 0,
			treasureAt = if random:NextNumber() < PLAY.Treasure * (1 + 1.5 * ability)
				then random:NextInteger(70, 200)
				else math.huge,
			hasHelper = false,
			fliesUntil = 0,
			planes = 0,
			actions = 0,
			actionsBefore = 0,
			didAt = 22,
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
		FillRules.HealthCities(#side.commanders, count),
		(
			if alone
				then SoloTuning.KaijuHealth(level)
				elseif isComputer then TeamTuning.KaijuHealth(#side.commanders, side.soloLevel)
					* (if isRuin then CityRuin.TeamKaijuHealth else 1)
				elseif help and not (isRuin and count == 1) then help.KaijuHealth
				else 1
		) * RoundTwist.KaijuHealth()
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
	-- As in KaijuMind: less health makes it quicker and keeps it longer in a hard fight, and so
	-- do more commanders and more guns.
	local ai = Config.AiKaiju
	local mood = 1
	local function takeStock()
		local share = health / whole
		mood = if share <= ai.PhaseDesperateHealthFraction
			then 3
			elseif share <= ai.PhaseAngryHealthFraction then 2
			else 1
		local guns = 0
		for _, each in cities do
			for _, gun in each.guns do
				guns += if each.core > 0 and gun.owner >= 0 and gun.health > 0 then 1 else 0
			end
		end
		local boost = math.clamp((guns - 4) * 0.015, -0.04, 0.12)
		local scale = math.clamp(
			({ ai.SoloDifficultyScale, 0.94, 1.05, ai.MaxDifficultyScale })[#side.commanders]
				+ (if #side.commanders == 1 and guns <= 3 then math.min(boost, 0) else boost),
			ai.SoloDifficultyScale,
			ai.MaxDifficultyScale
		)
		local wait = ({ 1, ai.AngryCooldownMultiplier, ai.DesperateCooldownMultiplier })[mood]
		local quicker = 1 / math.clamp(wait / scale, 0.58, 1.45)
		effort = PLAY.ComputerEffort * (1 + PLAY.ComputerQuickness * (quicker - 1))
	end
	-- How long it wrecks the place before it goes for the station: its stops, but no more than so
	-- long after it set out for that city.
	local setOutAt, stops, flankUntil, leaveReady = 0, 0, 0, 0
	-- What is left of the round for the city it is at, if the others are to get their share.
	local function forThis(now: number): number
		local others = -1
		for _, each in cities do
			others += if each.core > 0 then 1 else 0
		end
		return limit - now - ai.HurrySeconds * others
	end
	local function isHurried(now: number): boolean
		return forThis(now) < ai.HurrySeconds
	end
	local function plan(now: number)
		if not isComputer then
			return
		end
		setOutAt = now
		stops = (
			{ random:NextNumber(60, 90), random:NextNumber(40, 60), random:NextNumber(15, 25) }
		)[mood]
		if isHurried(now) then
			stops = math.min(stops, random:NextNumber(25, 35))
		end
	end
	-- What the scouts of the computer's kaiju make of a city.
	local function defence(city: City): number
		local power = 0
		for _, gun in city.guns do
			if gun.health > 0 and gun.owner >= 0 then
				power += Figures.Gun(gun.kind, gun.tier).typical
			end
		end
		for _, unit in city.units do
			power += Figures.Unit(unit.id, math.max(1, city.factory)).crew
		end
		return power
	end
	local raidsUntil = if alone
		then SoloTuning.HeadStart(level) + SoloTuning.RaidSeconds(level)
		else 0
	local delay = if isComputer
		then Config.AiKaiju.LandfallPauseSeconds + (if alone then SoloTuning.HeadStart(level) else 0)
		else 6 + 8 * (1 - skill)
	-- Out in the open a run lasts longer than it takes to get its breath back.
	local runs = KaijuSprint.Seconds / KaijuSprint.OpenShare
	local sprint = 1
		+ PLAY.Sprints
			* (KaijuSprint.Boost - 1)
			* runs
			/ (runs + KaijuSprint.BreathSeconds + KaijuSprint.RefillSeconds)
	local function speedOut(): number
		return pace
			* Config.KaijuStride.OpenCountryMultiplier
			* (if table.find(grown, KaijuGrowth.Stride) then 1.22 else 1)
			* (if isComputer then 1 else sprint)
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
	-- What a repair gives back of a city, in Total Destruction.
	local mendable = 0
	local changes = 0
	local retreats, arrivedAt, packCallAt, packUntil = 0, 0, 0, 0
	local packBites = 0
	local might = Figures.Might(kind, grown, isComputer)
	local mightAt = 0
	-- What it found (TreasureRules), and when it goes to look.
	local treasure: string? = nil
	local searchAt = if isComputer
		then TreasureRules.ComputerFromSeconds + 20
		elseif random:NextNumber() < PLAY.Treasure * (1 + 1.5 * skill) then random:NextInteger(
			60,
			160
		)
		else math.huge
	local prizes = {} :: { any }
	for _, place in WorldPlan.TreasuresOf(side.region) do
		table.insert(prizes, TreasureRules.PrizesOf(place.id))
	end
	-- Seconds it is held up for, and when it last fell over.
	local held, fellAt, downUntil = 0, -math.huge, 0
	local spots, litAt = { 0, 0 }, { 0, 0 }
	local purse = JackpotRules.New(0)
	local ramRests, minesSpent, mineRow, lureAt = 0, 0, {} :: { number }, 0
	local goalAt = Config.Rampage.Challenge.FirstAfterSeconds + 30
	local ready = 0
	local bonusPaid = 0
	local paid = {} :: { [string]: number }
	local fightAt, walk, away, dead, quiet, worst = 0, 0, 0, 0, 0, 0
	local walkStreak, awayStreak = 0, 0
	local lately = table.create(10, 0)
	local cost = table.create(count, 0)
	local stations, cores = {} :: { number }, {} :: { number }
	local flight = RetreatRules.For(kind.id)
	local flights, ranAt, ceiling = 0, -math.huge, 1
	local by = {} :: { [string]: number }
	-- The last stand: when it began, how many waves have come, and who is still out there.
	local standAt: number?, waves, stoodAt, leastStood = nil, 0, nil :: number?, 1
	local field = {} :: { Unit }
	-- Until when the computer's kaiju has eyes only for those who came to the rescue.
	local turnsUntil: number? = nil
	local kindOfStand = LastStandRules.KindOf(not isComputer, #side.commanders, count)

	-- With one city it begins when the shield is down, and else when all the others have gone.
	local function stand(now: number)
		if stoodAt then
			return
		end
		stoodAt = health / whole
		if side.noStand then
			return
		end
		standAt = now + math.ceil(LastStandRules.After(count))
		if kindOfStand == "Rescue" then
			health = math.min(whole, health + whole * LastStandRules.RescueHeal)
		end
		local raised = 0
		for _, each in cities do
			for _, gun in each.guns do
				if
					each.core > 0
					and gun.health <= 0
					and raised < LastStandRules.Guns[kindOfStand]
				then
					raised += 1
					gun.tier = if each.automatic then 2 else 1
					gun.owner = math.max(gun.owner, 0)
					gun.health = Figures.Gun(gun.kind, gun.tier).health
				end
			end
		end
	end

	local function grow()
		if #grown >= 3 or bio < EconomyContract.EvolutionThresholds[#grown + 1] then
			return
		end
		local dealt = EconomyContract.DealEvolutions({
			has = function(id: string): boolean
				return table.find(grown, id) ~= nil or RoundTwist.Gives(id)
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
		return table.find(grown, id) ~= nil or RoundTwist.Gives(id)
	end
	local function credit(commander: Commander, points: number, source: string)
		points *= pointTimes
		commander.points += points
		commander.earned += points
		paid[source] = (paid[source] or 0) + points
	end
	-- Only its feet, for a person: they still hit whatever is in reach.
	local function stagger(seconds: number)
		held =
			math.max(held, seconds * (if isComputer then 1 else 1 - WeakSpotContract.StaggerSpeed))
	end

	-- The poorest gun of theirs that stands gets better (TurretService:GrowCity).
	local function improve(at: City)
		local worstGun: Gun? = nil
		for _, gun in at.guns do
			if
				gun.health > 0
				and gun.owner >= 0
				and gun.tier < 3
				and (not worstGun or gun.tier < worstGun.tier)
			then
				worstGun = gun
			end
		end
		if worstGun then
			local before = Figures.Gun(worstGun.kind, worstGun.tier).health
			worstGun.tier += 1
			worstGun.health += Figures.Gun(worstGun.kind, worstGun.tier).health - before
		end
	end

	local mostGuns = 0
	local function finish(winner: "Kaiju" | "Commanders", seconds: number, timeUp: boolean): Outcome
		local standing, left = 0, 0
		for _, city in cities do
			if city.core > 0 then
				standing += 1
				left = math.max(
					left,
					if isRuin
						then city.core / CORE
						else (city.core + city.station) / (CORE + STATION)
				)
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
			changes = changes,
			evolvedAt = evolvedAt,
			arrivedAt = arrivedAt,
			points = points / math.max(1, #commanders),
			mostGuns = mostGuns,
			spent = spent / math.max(1, #commanders),
			timeUp = timeUp,
			by = by,
			paid = paid,
			fightAt = fightAt,
			walk = walk,
			away = away,
			dead = dead,
			quiet = quiet,
			worst = worst,
			stations = stations,
			cores = cores,
			planes = planes,
			nests = nestsWoken,
			cost = cost,
			twists = twistIds,
			stoodAt = stoodAt,
			standInMinute = standAt ~= nil and LastMinute.IsOn(),
			leastStood = if stoodAt then leastStood else nil,
		}
	end

	for now = 1, limit do
		if isComputer then
			takeStock()
		end
		LastMinute.Set(not side.noMinute and LastMinute.IsDue(limit - now))
		local city = if target > 0 then cities[target] else nil
		local isYoung = #grown == 0
		local inCity = where == "Wander" or where == "Station" or where == "Core"
		local siege = false
		for _, each in cities do
			siege = siege or (not isRuin and each.station < STATION) or each.core < CORE
		end

		local function eat(energy: number, isFight: boolean)
			energy *= RoundTwist.EnergyTimes()
			if not (isFight and #grown == 0) then
				bio = EconomyContract.Eat(
					bio,
					energy,
					EconomyContract.EvolutionThresholds[#grown + 1],
					now < restUntil
				)
			end
			brood = math.min(BroodContract.MaximumEnergy, brood + energy)
			local before = #grown
			grow()
			if #grown > before then
				evolvedAt[#evolvedAt] = now
				restUntil = now + EconomyContract.EvolutionRestSeconds
				bonusPaid = 0
			end
		end
		-- A station or a core has cracked, which readies its big attacks (RampageService).
		local function crack()
			if not isComputer then
				local worth = Config.Rampage.Feats.Cracked
				ready += 1
				health = math.min(whole, health + whole * worth.HealShare)
				eat(worth.Energy, true)
			end
		end
		if now == 1 and RoundTwist.Is(RoundTwist.HeadStart) then
			eat(EconomyContract.EvolutionThresholds[1] / RoundTwist.EnergyTimes(), false)
			for _, commander in commanders do
				credit(commander, RoundTwist.ExtraPoints() / pointTimes, "head start")
			end
			if raidsUntil <= now then
				towards, togo = "City", region.townToCity
				plan(now)
			end
		end

		-- What flies ------------------------------------------------------------------
		local wings = nestAwake and random:NextNumber() < PLAY.WingsUp
		if
			nestAwake
			and #commanders > 0
			and not siege
			and random:NextNumber() < PLAY.BreaksNest
		then
			nestAwake, nestRests = false, now + NestContract.RestSeconds
			credit(commanders[pick(#commanders)], NestContract.BreakPoints, "nests")
		end
		local airShare = if wings then PLAY.WingsAir else 1
		for _, each in cities do
			each.piloted = 0
		end
		for _, commander in commanders do
			if now < commander.fliesUntil then
				cities[commander.city].piloted += 1
			end
		end

		-- What it takes -------------------------------------------------------------
		local taken = 0
		-- What is left of any harm by the time it feels it.
		local felt = (if hasGrown(KaijuGrowth.Hide) then 0.75 else 1)
			* (if treasure == "StoneSkin" then TreasureRules.StoneSkinShare else 1)
		if lone then
			felt *= Config.Round.SoloAiDamageScale * SoloTuning.CityDamage(level) * SoloTuning.Mobilised(
				now
			)
		end
		local function hurt(amount: number, source: string, owner: number, share: number?)
			amount *= felt * LastMinute.HitTimes()
			taken += amount
			by[source] = (by[source] or 0) + amount
			local commander = commanders[owner]
			if commander then
				credit(
					commander,
					amount
						* (share or EconomyContract.DamagePointMultiplier)
						* (if isYoung or (isComputer and where == "Leaving")
							then EconomyContract.YoungKaijuPoints
							else 1)
						* RoundTwist.HitTimes(),
					"hits"
				)
			end
		end
		-- A share of its health and never more, whatever makes other harm worse.
		local function bite(share: number, source: string)
			local amount = whole * share * math.min(1, felt) * LastMinute.HitTimes()
			taken += amount
			by[source] = (by[source] or 0) + amount
		end
		local best: { [number]: number } = {}
		-- What is aimed at it, as KaijuMind adds it up: all of it, by how many, and by tanks.
		local crossfire, aiming, tanks = 0, 0, 0
		if city and (inCity or where == "Leaving") then
			local place = if inCity then where else leftFrom
			local fire = PLAY.Fire
				* (if inCity then 1 else PLAY.FireBehind)
				* (if now < flankUntil then PLAY.Flanking else 1)
			-- On a dark night crews see less far, and so do guns until they have seen it once.
			local dark = if RoundTwist.Is(RoundTwist.Night)
				then PLAY.Dark + (1 - PLAY.Dark) * RoundTwist.Sight()
				else 1
			local cadence = if hasPerk("TurretOvercharge") then 1.2 else 1
			for _, gun in city.guns do
				if gun.health > 0 and gun.owner >= 0 and gun.at[place][gun.tier] then
					-- Once it has seen the kaiju, or was hit by it, it keeps it for as long as that
					-- stays where it is. One that walks about comes nearer to some of them.
					if gun.sees ~= place then
						local range = TurretDefinitions.Get(gun.kind, gun.tier).Range
						local far = gun.far[place]
						if
							place == "Wander"
							and far > range * RoundTwist.GunSight()
							and gun.health >= (gun.was or 0)
							and random:NextNumber() > PLAY.Stumbles
						then
							gun.was = gun.health
							continue
						end
						gun.sees = place
					end
					gun.was = gun.health
					local figure = Figures.Gun(gun.kind, gun.tier)
					-- A minigun looks to the pack first.
					local free = if gun.kind == "Minigun" and now < packUntil
						then 0.4 -- And a rocket launcher to whatever flies.

						elseif gun.kind == "Rocket" and wings then PLAY.WingsRockets
						else 1
					crossfire += figure.typical * 1.35
					aiming += 1
					hurt(
						figure.typical * figure.sight * cadence * free * fire,
						"guns",
						gun.owner,
						side.gunShare or EconomyContract.GunPointShare
					)
					if gun.owner > 0 then
						best[gun.owner] =
							math.max(best[gun.owner] or 0, figure.typical * 1.2 * cadence)
					end
				end
			end
			for _, unit in city.units do
				local figure = Figures.Unit(unit.id, math.max(1, city.factory))
				hurt(
					figure.crew * Figures.Habits.CrewUptime * fire * dark,
					"units",
					unit.owner,
					UnitContract.DamagePointShare
				)
				crossfire += figure.crew * 1.35
				aiming += 1
				tanks += if unit.id == "Gunship" then 0 else figure.crew * 1.35
			end
			if not isYoung then
				local isLast = standAt ~= nil and now >= standAt and count > 1
				if city.airOpen or isLast then
					hurt(
						Figures.Jets()
							* math.max(0, 1 - city.piloted / JetContract.PerBase)
							* airShare
							* fire
							* (if isLast then 1.5 else 1),
						"jets",
						0
					)
				end
			end
			if wings then
				for slot = #city.units, 1, -1 do
					local unit = city.units[slot]
					if unit.id == "Gunship" then
						unit.health -= PLAY.WingsGunship
						if unit.health <= 0 then
							table.remove(city.units, slot)
						end
						break
					end
				end
			end
		end
		-- Those who have come out to meet it, for as long as it is outside.
		local isMet = false
		if standAt and now >= standAt then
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
				if kindOfStand == "Rescue" and not turnsUntil then
					turnsUntil = now + LastStandRules.LureSeconds
				end
			end
		end

		-- Commanders -----------------------------------------------------------------
		for index, commander in commanders do
			local home = cities[commander.city]
			if side.idle then
				break
			end
			if now < commander.backAt then
				dead = math.max(dead, commander.backAt - now + 1)
			end
			quiet = math.max(quiet, now - commander.didAt)
			if home.core <= 0 then
				-- On to a city that stands, with something to start again with.
				for _, other in cities do
					if other.core > 0 then
						commander.city = other.index
						break
					end
				end
				home = cities[commander.city]
				credit(commander, EconomyContract.NewCityPoints, "new city")
				commander.busyUntil = now + 14
				commander.actions = commander.actionsBefore
				commander.drives = nil
			end
			local function earn(points: number, source: string)
				credit(commander, points, source)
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
					),
					"city"
				)
			end
			if now < commander.backAt then
				continue
			end
			local underAttack = inCity
				and (target == commander.city or (helps > 0 and random:NextNumber() < helps))
			if now >= commander.crateAt then
				local prepares = not siege and now < Config.Round.Stage1MobilizationSeconds
				commander.crateAt = now
					+ (
						if prepares
							then SupplyContract.MobilizationIntervalSeconds
							else SupplyContract.SiegeIntervalSeconds
					)
				if
					random:NextNumber()
					< (PLAY.CratesTaken + PLAY.CratesSkill * commander.skill)
						* (if underAttack then 0.4 else 1)
				then
					earn(SupplyContract.Points, "crates")
					for _ = 1, if help then help.CrateTiers else 0 do
						improve(home)
					end
				end
			end
			if alone then
				for _, wave in EarlyRaid.Waves do
					if now == wave.anyway + 15 then
						-- Twelve or so points for each.
						earn(wave.count * 12, "pack")
					end
				end
			end

			-- Somebody has to walk there, and the kaiju may have been first.
			if now >= commander.treasureAt and not underAttack and #prizes > 0 then
				commander.treasureAt = math.huge
				local prize = table.remove(prizes, pick(#prizes))
				if prize.weapon then
					commander.weapon = prize.weapon
				else
					commander.hasHelper = true
				end
				commander.busyUntil = now + 45
				commander.actions += 1
			end

			if underAttack and city then
				commander.didAt = now
				-- The best thing they have: what they carry, a gun, or what they drive.
				local aim = PLAY.Aim + 0.5 * commander.skill
				local sharp = 0.05 + 0.3 * commander.skill
				local own = Figures.Weapon(commander.weapon)
				local ride: string? = nil
				-- Up on its back: nothing but what they carry, and right beside a yellow spot.
				local climbs = now < commander.climbsUntil
				if climbs then
					own *= ClimbRules.DamageTimes
					aim = math.min(0.95, aim + 0.25)
					sharp = 0.6
				elseif not side.onFoot then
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
				if manned * 0.8 > own and not climbs then
					own, ride = manned, nil
				end
				commander.drives = ride
				local source = if climbs then "climbing" elseif ride then "driving" else "by hand"
				local isDown = now < downUntil
				local shooting = if climbs
					then 0.95
					elseif isDown then PLAY.Rushes
					else PLAY.Shooting * (if now < packUntil then 0.45 else 1) * (if wings
						then PLAY.WingsShooting
						else 1)
				local base = if now < commander.awayUntil then 0 else own * aim * shooting
				-- In a plane: what a pilot does, and nothing on the ground gets at them.
				local flies = now < commander.fliesUntil
				if flies then
					local isUp = now >= commander.awayUntil
					base = if isUp then PLAY.Pilot(commander.skill) * airShare else 0
					-- Of what hits, about a third is bullets, and those may find a yellow spot.
					sharp, source = sharp * PLAY.PilotSharp, "flying"
					local isCaught = random:NextNumber()
						< PLAY.PlaneLost * (1.4 - commander.skill) * (if wings then 1.6 else 1)
					if isUp and (isCaught or now + 1 >= commander.fliesUntil) then
						commander.fliesUntil = now
						commander.awayUntil = now + 5
						if
							not isCaught
							and random:NextNumber() < PLAY.PlaneRams
							and now >= ramRests
						then
							-- The last thing it is good for.
							local share, points = RamRules.Worth(RamRules.Craft.Jet, commander.rams)
							commander.rams += 1
							ramRests = now + RamRules.RestSeconds
							bite(share, "rams")
							stagger(RamRules.StaggerSeconds)
							earn(points, "rams")
						elseif isCaught then
							eat(EconomyContract.BioEnergyReward.VehicleDestroyed, true)
						end
					end
				elseif
					not side.noAir
					and not side.onFoot
					and home.airOpen
					and home.piloted < JetContract.PerBase
					and commander.points >= PLAY.PlaneCost
					and random:NextNumber() < PLAY.FliesOff * (0.4 + commander.skill)
				then
					-- To the base, and up.
					commander.points -= PLAY.PlaneCost
					commander.spent += PLAY.PlaneCost
					commander.planes += 1
					planes += 1
					commander.awayUntil = now + PLAY.SetOffSeconds
					commander.fliesUntil = now
						+ PLAY.SetOffSeconds
						+ PLAY.FlightSeconds * random:NextNumber(0.5, 1.5)
				end
				-- The one on its back is the second of them.
				local spot = if climbs then 2 else index % 2 + 1
				if now < litAt[spot] and not climbs then
					spot = 3 - spot
				end
				local onSpot = if now < litAt[spot] then 0 else sharp
				local spotted = base * onSpot * WeakSpotContract.DamageMultiplier
				hurt(base * (1 - onSpot) + spotted, source, index)
				if isDown and base > 0 then
					local _, extra =
						JackpotRules.Strike(purse, now, whole, base * (1 - onSpot) * felt)
					hurt(extra / felt, "jackpot", index)
				end
				spots[spot] += spotted * felt
				if spots[spot] >= whole * WeakSpotContract.BreakFraction then
					spots[spot] = 0
					litAt[spot] = now + WeakSpotContract.BrokenSeconds
					earn(WeakSpotContract.BreakPoints, "yellow spots")
					stagger(WeakSpotContract.StaggerSeconds)
					if WeakSpotContract.Floors(now - fellAt, true) then
						fellAt = now
						downUntil = now + WeakSpotContract.FallSeconds
						held = math.max(held, WeakSpotContract.FallSeconds)
					end
				end
				if commander.hasHelper then
					hurt(Figures.Helper(), "helpers", index)
				end
				-- Something bold, now and then. Nobody does two of these at once.
				if now >= commander.awayUntil and not climbs and not flies then
					local dares = 0.5 + commander.skill
					if
						not side.onFoot
						and now >= commander.ramAt
						and now >= ramRests
						and random:NextNumber() < PLAY.Rams * dares
					then
						local craft = RamRules.Craft.Recon
						commander.awayUntil = now + PLAY.RamSeconds
						commander.ramAt = now + RIDE_SECONDS * RamRules.RespawnTimes
						local dodges = if isComputer
							then 0.8 / RamRules.AnswerOneIn
							else 0.25 + 0.4 * skill
						if random:NextNumber() >= dodges then
							local share, points = RamRules.Worth(craft, commander.rams)
							commander.rams += 1
							ramRests = now + RamRules.RestSeconds
							bite(share, "rams")
							stagger(RamRules.StaggerSeconds)
							earn(points, "rams")
						end
					elseif
						now >= commander.climbAt
						and commander.skill > 0.3
						and random:NextNumber() < PLAY.Climbs * dares
					then
						local patience = if isComputer
							then random:NextNumber(
								ClimbRules.AiPatience.Min,
								ClimbRules.AiPatience.Max
							) + ClimbRules.AiWarnSeconds
							else PLAY.ShakenAfter * random:NextNumber(0.6, 1.4)
						local up = math.min(ClimbRules.HoldSeconds, patience)
						commander.awayUntil = now + PLAY.ClimbUpSeconds
						commander.climbsUntil = commander.awayUntil + up
						commander.climbAt = commander.climbsUntil + ClimbRules.RestSeconds
					elseif
						now >= commander.tauntAt and random:NextNumber() < PLAY.Taunts * dares
					then
						commander.awayUntil = now + 3
						commander.tauntAt = now + TauntRules.PaySeconds
						if random:NextNumber() < 0.5 + 0.4 * commander.skill then
							earn(TauntRules.Points, "taunts")
						end
						if isComputer and now >= lureAt then
							held = math.max(held, TauntRules.LureSeconds / 2)
							lureAt = now + TauntRules.LureSeconds + TauntRules.LureRestSeconds
						end
					end
				end
				if commander.pointer and now >= commander.strikeAt then
					commander.strikeAt = now + AirstrikeRules.CooldownSeconds + 10
					local worth = Figures.Strike(
						if side.region == "deep"
							then "Submarine"
							elseif side.region == "moon" then "Warship"
							else "Bombers",
						whole
					)
					if random:NextNumber() < 0.35 + 0.5 * commander.skill then
						hurt(worth * 0.45, "strikes", index)
					end
				end
				if
					not flies
					and random:NextNumber()
						< (PLAY.Downed + (if wings then PLAY.WingsDowned else 0)) * (if isComputer
							then 0.7
							else 0.6 + 0.8 * skill)
				then
					commander.downs += 1
					commander.backAt = now + RespawnRules.Wait(commander.downs, #commanders)
					commander.climbsUntil = 0
					if RoundTwist.Is(RoundTwist.MegaFling) then
						earn(RoundTwist.FlightPay(random:NextInteger(40, 160)), "flights")
					end
					if not isComputer then
						ready += 1
						local trophy = Config.Rampage.Trophy
						health = math.min(whole, health + whole * trophy.HealShare)
						eat(trophy.Energy, true)
					end
				end
			end

			-- Spending ---------------------------------------------------------------
			if now < commander.busyUntil then
				if commander.actions > commander.actionsBefore then
					commander.didAt = now
				end
				continue
			end
			commander.actionsBefore = commander.actions
			commander.busyUntil = now
				+ PLAY.ActionSeconds
					* (1.6 - commander.skill)
					* (if underAttack then 1.7 else 1)
			if home.factory == 0 then
				home.factory = 1
				commander.actions += 1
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
				earn(EconomyContract.CaptureRewardPoints, "captures")
				commander.actions += 1
				commander.busyUntil = now + 14 + 12 * (1 - commander.skill)
				continue
			end
			-- Out to the airbase, once the guns are taken.
			if
				not home.airOpen
				and not underAttack
				and (commander.points < PLAY.ShortOf or now > 170)
				and random:NextNumber() < PLAY.TakesAirbase + 0.5 * commander.skill
			then
				home.airOpen = true
				earn(AirbaseContract.RewardPoints, "airbase")
				commander.actions += 1
				commander.busyUntil = now + PLAY.AirbaseSeconds + 16 * (1 - commander.skill)
				continue
			end
			local function pay(cost: number): boolean
				if commander.points < cost then
					return false
				end
				commander.points -= cost
				commander.spent += cost
				commander.actions += 1
				return true
			end
			local repair = EconomyContract.CoreRepair
			if
				home.core < CORE * 0.6
				and now - home.repairedAt >= repair.CooldownSeconds
				and pay(repair.Cost)
			then
				home.repairedAt = now
				home.core = math.min(
					CORE,
					home.core
						+ (
							if isRuin
								then CORE * mendable
								else CoreShield.Mend(CORE, repair.Fraction, damageShare)
						)
				)
				continue
			end
			if commander.weapon == "Blaster" and now > 200 and commander.points > 260 then
				commander.weapon = "Longshot"
				pay(WeaponContract.Get("Longshot").cost)
				continue
			end
			if
				not commander.pointer
				and now > 260
				and commander.points > 320
				and commander.skill > 0.4
			then
				commander.pointer = true
				pay(WeaponContract.Get("Designator").cost)
				continue
			end
			if not underAttack and random:NextNumber() < PLAY.Lays then
				local laid = 0
				for _, owner in home.mines do
					laid += if owner == index then 1 else 0
				end
				if laid < MineRules.MostEach and pay(MineRules.Cost) then
					table.insert(home.mines, index)
					commander.busyUntil = now + PLAY.ActionSeconds * 0.6
					continue
				end
			end
			-- Guns: what is broken first, then new ones up to a few, then better ones.
			local mine, built = 0, 0
			local cheapest, cheapestCost = nil :: Gun?, math.huge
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
				built += if gun.isBuilt then 1 else 0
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
			local wantsNew = built < (side.gunLimit or Config.Turrets.MaximumPlacedPerPlayer)
				and (mine < 5 or not cheapest)
			mostGuns = math.max(mostGuns, built)
			if wantsNew then
				if pay(EconomyContract.GetPlacementCost(choice) or 0) then
					-- Between the core and the station, a street or two to the side.
					local along = home.apart * random:NextNumber(0.1, 0.9)
					local aside = random:NextNumber(40, 150)
					local far = {
						Core = math.sqrt(along ^ 2 + aside ^ 2),
						Station = math.sqrt((home.apart - along) ^ 2 + aside ^ 2),
						Wander = home.radius * random:NextNumber(0.3, 0.9),
					}
					table.insert(home.guns, {
						kind = choice,
						tier = 1,
						health = Figures.Gun(choice, 1).health,
						owner = index,
						at = reach(choice, far),
						far = far,
						guard = false,
						isBuilt = true,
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
			if
				now >= each.plateAt
				and not LastMinute.IsOn()
				and not (near and where ~= "Wander")
			then
				each.plateAt = now + help.PlateSeconds
				if each.station > 0 then
					each.station = math.min(STATION, each.station + STATION * help.PlateShare)
				elseif isRuin then
					local share = help.PlateShare / EconomyContract.CoreRepair.Fraction
					if each.core < CORE then
						each.core = math.min(CORE, each.core + CORE * mendable * share)
					end
				else
					each.core = math.min(CORE, each.core + CORE * help.PlateShare)
				end
			end
		end

		-- Cities the computer runs ------------------------------------------------------
		local fallen = 0
		for _, each in cities do
			fallen += if each.core > 0 then 0 else 1
		end
		for _, each in cities do
			if each.automatic and each.core > 0 then
				each.factory = math.clamp(1 + now // 110, 1, 3)
				local most = ({ 3, 5, 6 })[each.factory] + CityGrowth.Room(now, pacing, fallen)
				while each.steps < CityGrowth.Steps(now, pacing, fallen) do
					each.steps += 1
					improve(each)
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
		local nth = 1
		for _, each in cities do
			nth += if each.core > 0 then 0 else 1
		end
		cost[math.min(nth, count)] += taken / whole
		if taken > 0.5 then
			hurtAt = now
			if inCity and fightAt == 0 then
				fightAt = now
			end
		end
		table.remove(lately, 1)
		table.insert(lately, taken / whole)
		local loses = 0
		for _, share in lately do
			loses += share
		end
		worst = math.max(worst, loses)
		local walks = where == "Way" or where == "Leaving"
		walkStreak = if walks then walkStreak + 1 else 0
		awayStreak = if walks or where == "Rest" then awayStreak + 1 else 0
		walk, away = math.max(walk, walkStreak), math.max(away, awayStreak)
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
		local isOut = not inCity and where ~= "Leaving"
		local rate = KaijuRest.Rate(isOut, now - hurtAt, isComputer)
		if isComputer and where == "Rest" then
			health = math.max(health, math.min(whole * ceiling, health + whole * rate))
		else
			health = math.min(whole, health + whole * rate)
		end

		if now < delay then
			continue
		end
		-- A treasure costs a player a detour, and the computer goes when it is out there anyway.
		if now >= searchAt and not inCity then
			searchAt = math.huge
			if #prizes > 0 and (not isComputer or random:NextNumber() < 0.5) then
				local prize = table.remove(prizes, pick(#prizes))
				if prize.power then
					treasure, mightAt = prize.power, -1
				else
					brood = math.min(BroodContract.MaximumEnergy, brood + BroodContract.Cost)
				end
				togo += 500
			end
		end
		-- By a nest on the way to a city, for what hatches there.
		if
			where == "Way"
			and towards == "City"
			and not side.noAir
			and not nestAwake
			and now >= nestRests
		then
			-- It thinks about it once on each way.
			nestRests = now + 60
			local wants = if isComputer
				then PLAY.ComputerSeeksNest
				else PLAY.SeeksNest + PLAY.SeeksNestSkill * skill
			if random:NextNumber() < wants then
				nestAwake = true
				nestsWoken += 1
				togo += PLAY.NestDetour + speedOut() * NestContract.Seconds
				eat(NestContract.Energy, false)
			end
		end
		if RoundTwist.Is(RoundTwist.Meteors) and now % RoundTwist.RockPace() == 0 then
			local rock = RoundTwist.Rock
			if random:NextNumber() < PLAY.Rocks then
				eat(rock.energy, false)
			end
			if random:NextNumber() < 0.05 then
				taken += rock.kaijuDamage
				health -= rock.kaijuDamage
			end
			if #commanders > 0 and random:NextNumber() < PLAY.Rocks then
				credit(commanders[pick(#commanders)], rock.points, "star rocks")
			end
		end
		if mightAt ~= #grown then
			mightAt = #grown
			might = Figures.Might(kind, grown, isComputer, treasure)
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
								then math.clamp(setOutAt + ai.MaxCityRampageSeconds - now, 0, stops)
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
				plan(now)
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
					or forThis(now) < flight.LastSeconds / 2
					or (now - ranAt >= flight.BackFrom and health >= whole * ceiling * 0.98)
				then
					where, towards = "Way", "City"
					togo = flight.Ideal
					-- Back for the worst guns the first time, and straight for the power the next.
					plan(now + math.floor(togo / (pace * flight.BackPace)))
					stops = if flights == 1 then random:NextNumber(30, 60) else 0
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
			for _, index in route do
				local each = cities[index]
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
			local free = math.max(0, 1 - held)
			local time = effort * free
			held = math.max(0, held - 1)
			-- One small goal after another, for a player: both big attacks at once, and a little
			-- energy or health (RampageService).
			local goals = Config.Rampage.Challenge
			if not isComputer and now >= goalAt and city.core > CORE * goals.CoreNearlyBroken then
				goalAt = now + goals.PauseSeconds + random:NextNumber(20, 60) / (0.5 + skill)
				ready += 1
				local threshold = EconomyContract.EvolutionThresholds[#grown + 1]
				if
					threshold
					and bonusPaid + goals.Energy <= threshold * Config.Rampage.BonusShare
				then
					bonusPaid += goals.Energy
					eat(goals.Energy, false)
				else
					health = math.min(whole, health + whole * goals.HealShare)
				end
			end
			local bursts = ready
			ready = 0
			-- Its feet, and whatever lies in the street.
			if #city.mines > 0 then
				local seen = if isComputer then 1 - 1 / MineRules.SeenOneIn else 1.1 - 0.7 * skill
				local treads = (if where == "Wander" then PLAY.Treads else PLAY.TreadsAtWork) * seen
				local function burst(slot: number)
					if not MineRules.MayGoOff(mineRow, now) then
						return
					end
					table.insert(mineRow, now)
					local owner = commanders[table.remove(city.mines, slot) :: number]
					local share = MineRules.Harm(minesSpent)
					minesSpent += share
					bite(share, "mines")
					health -= whole * share * math.min(1, felt) * LastMinute.HitTimes()
					stagger(MineRules.StaggerFor(share))
					if owner and MineRules.Bites(share) then
						credit(owner, MineRules.PointsFor(owner.minesPaid, share), "mines")
						owner.minesPaid += 1
					end
				end
				for slot = #city.mines, 1, -1 do
					local luck = random:NextNumber()
					if luck < treads then
						burst(slot)
						while #city.mines > 0 and random:NextNumber() < PLAY.NextMine do
							local before = #city.mines
							burst(before)
							if #city.mines == before then
								break
							end
						end
						break
					elseif luck < treads + PLAY.Sweeps then
						table.remove(city.mines, slot)
					end
				end
				if health <= 0 then
					health = 0
					return finish("Commanders", now, false)
				end
			end
			-- Its pack: a call whenever there is enough to pay for one.
			if #commanders > 0 and brood >= BroodContract.Cost and now >= packCallAt then
				brood -= BroodContract.Cost
				packCallAt = now
					+ BroodContract.CooldownSeconds
					+ (if isComputer then 14 else 30 * (1 - skill))
				local pack = Figures.Pack(
					kind.id,
					#grown,
					#commanders,
					if alone then level else 0,
					hasGrown(KaijuGrowth.Leader)
				)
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
						credit(commander, pack.points * 0.7, "pack")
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
				elseif
					where == "Wander" and not (isRuin and now >= placeUntil)
				then PLAY.FightsOnTheWay
				elseif turnsUntil and now < turnsUntil then PLAY.FightsRescuers
				else PLAY.FightsAtWork
			local gunShare = #shooters / math.max(1, #shooters + #city.units)
			if #shooters > 0 then
				local gun = shooters[random:NextInteger(1, #shooters)]
				if now < packUntil then
					gun.health -= packBites
				end
				-- Reaching one takes longer than breaking it.
				local breaks = gun.health / math.max(1, might.turret * time)
				if random:NextNumber() < fights * gunShare * free / (breaks + PLAY.WalkToGun) then
					gun.health = 0
				elseif bursts > 0 and where == "Wander" then
					gun.health -= might.burstTurret * effort * PLAY.Readied * bursts
				end
				-- What falls on it (TimberRules), and what goes off beside it (KaijuGrowth.Blast).
				if where == "Wander" then
					local falls = 0.45 * time * PLAY.Crushes
					if random:NextNumber() < falls * city.tall then
						gun.health -= TimberRules.Harm.gun
					end
					if hasGrown(KaijuGrowth.Chain) and random:NextNumber() < falls * 2 then
						gun.health -= KaijuGrowth.Blast.turretDamage
					end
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
					/ math.max(
						1,
						might.vehicle
							* time
							* (if standAt and now >= standAt then PLAY.StandUnits else 1)
					)
				if
					random:NextNumber()
					< fights * (1 - gunShare) * free / (breaks + PLAY.WalkToGun * 1.6)
				then
					table.remove(city.units, slot)
					eat(EconomyContract.BioEnergyReward.VehicleDestroyed, true)
				end
			end
			-- And the rest goes on the city.
			local other = might.other * (if standAt and now >= standAt then PLAY.StandOther else 1)
			local blow = (might.plain * damageShare + other * otherShare) * LastMinute.HitTimes()
			local onto = blow * time * (1 - fights)
				+ (
					if where == "Wander"
						then 0
						else might.burst * otherShare * effort * PLAY.Readied * bursts
				)
			if where == "Wander" then
				eat(PLAY.CityBite * time * 1.3, false)
				city.standing = math.max(
					0,
					city.standing - 0.45 * time * (if hasGrown(KaijuGrowth.Chain) then 2 else 1)
				)
				if hasGrown(KaijuGrowth.Eater) then
					health = math.min(whole, health + whole * KaijuGrowth.EaterShare * 0.45 * time)
				end
				if isRuin then
					local flat = World.Flatten(city.id, count, might.plain + other, armour)
					mendable = flat.mend
					onto = CORE
						* (1 - fights)
						* free
						/ (
							flat.walk / (pace * (if isComputer then 1 else sprint))
							+ flat.hits / effort / LastMinute.HitTimes()
						)
					if now >= placeUntil then
						city.core -= onto
						city.coreFor += 1
						if
							count == 1
							and city.core <= CORE * LastStandRules.RuinLeft
							and LastStandRules.IsDue(1, 1, limit - now, true)
						then
							stand(now)
						end
					end
				elseif now >= placeUntil or (isComputer and limit - now < 70) then
					where = if city.station > 0 then "Station" else "Core"
					placeUntil = now + city.radius * 0.5 / pace
				end
			elseif where == "Station" and now >= placeUntil then
				city.station -= onto
				local cracks = CityRuin.StageOf(city.station / STATION)
				if city.station > 0 and cracks > city.stationCracks then
					city.stationCracks = cracks
					crack()
				end
				city.stationFor += 1
				if city.station <= 0 then
					table.insert(stations, city.stationFor)
					city.station = 0
					health =
						math.min(whole, health + whole * Config.Round.KaijuPowerStationHealFraction)
					eat(EconomyContract.BioEnergyReward.PowerStationDestroyed, false)
					where = "Core"
					placeUntil = now + city.apart / pace
					if count == 1 and LastStandRules.IsDue(1, 1, limit - now, true) then
						stand(now)
					end
				end
			elseif where == "Core" and now >= placeUntil then
				if city.core > CORE * HeartRules.Share then
					city.coreFor += 1
					if city.core - onto <= CORE * HeartRules.Share then
						table.insert(cores, city.coreFor)
					end
				end
				city.core -= onto
				local cracks = CityRuin.StageOf(city.core / CORE)
				if city.core > 0 and cracks > city.coreCracks then
					city.coreCracks = cracks
					crack()
				end
				if hasPerk("AegisShield") and now >= city.aegisAt then
					city.aegisAt = now + 25
					city.core = math.min(CORE, city.core + CoreShield.Mend(CORE, 0.15, damageShare))
				end
				-- Torn out by the heart (HeartRules), if it thinks of it.
				if city.heart and city.core > 0 and city.core <= CORE * HeartRules.Share then
					city.core = 0
					eat(HeartRules.Energy, true)
				end
			end
			do
				if city.core <= 0 then
					if isRuin then
						table.insert(cores, city.coreFor)
					end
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
					plan(now)
					local still = 0
					for _, each in cities do
						still += if each.core > 0 then 1 else 0
					end
					if LastStandRules.IsDue(count, still, limit - now, false) then
						stand(now)
					end
				end
			end
			-- Time to go? A player's kaiju backs off to heal. The computer's goes for another
			-- city if there is one, and otherwise fights on (KaijuMind:_checkAbandonOrCover).
			local nearlyDone = (isRuin or where == "Core") and city.core < CORE * 0.35
			if where ~= "Way" and not nearlyDone then
				-- The computer's runs from a fight it is losing (RetreatRules), and is shot at
				-- by whoever goes after it.
				local line = flight.Line
					+ flight.Haste / 2
					- (if flights > 0 then flight.Wiser else 0)
				if
					isComputer
					and #grown > 0
					and flights < flight.Most
					and health <= whole * line
					and health > whole * flight.TooLate
					and forThis(now) >= flight.LastSeconds
					and now - ranAt >= flight.AgainSeconds + flight.BackBy
					and taken / whole > onto / (CORE + STATION)
				then
					flights += 1
					ranAt = now
					leftFrom = where
					where, togo = "Leaving", flight.Ideal * 0.6
					retreats += 1
					local hunter = commanders[1]
					for _, commander in commanders do
						if commander.skill > hunter.skill then
							hunter = commander
						end
					end
					local shot = PLAY.Chase * hunter.skill * random:NextNumber(0, 2)
					-- Hits on it pay double for as long as it runs (RetreatRules.IsPrey).
					credit(
						hunter,
						whole
							* shot
							* EconomyContract.DamagePointMultiplier
							* EconomyContract.YoungKaijuPoints
							* RoundTwist.HitTimes(),
						"the chase"
					)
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
				elseif isComputer and now >= leaveReady and limit - now >= 60 then
					local lost = 0
					for second = #lately - ai.RetreatWindowSeconds + 1, #lately do
						lost += lately[second]
					end
					local most = ai.RetreatDamageFraction * ({ 1, 1.25, 1.65 })[mood]
					local others = nth < count
					if
						(
							lost >= most
							or (
								lost >= most * 0.55
								and aiming >= 2
								and crossfire >= ai.HeavyCrossfireDps
							)
						)
						-- Tanks only follow it.
						and tanks <= crossfire * 0.5
						and (others or mood < 3)
					then
						leaveReady = now + ai.AbandonCooldownSeconds
						local softest, least = nil :: City?, defence(city)
						for _, each in cities do
							local power = defence(each)
							if
								each ~= city
								and not isHurried(now)
								and each.core > 0
								and now >= each.shunnedUntil
								and power <= least
							then
								softest, least = each, power
							end
						end
						if softest then
							city.shunnedUntil = now + ai.AbandonedCityCooldownSeconds
							target = softest.index
							where = "Way"
							togo = region.cityToCity
							changes += 1
							plan(now)
						else
							-- Nowhere better: behind a tall building, and in from another side.
							flankUntil = now + ai.FlankDurationSeconds
							held = math.max(held, ai.FlankDurationSeconds)
						end
					end
				end
			end
		end
	end
	return finish("Commanders", limit, true)
end

return table.freeze(Round)
