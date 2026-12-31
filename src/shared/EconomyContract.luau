--!strict

local EconomyContract = {}

EconomyContract.PlayerAttribute = table.freeze({
	DefenderPoints = "DefenderPoints",
	BioEnergy = "BioEnergy",
	EvolutionLevel = "EvolutionLevel",
	EvolutionChoicesPending = "EvolutionChoicesPending",
	-- What it will choose from next, before it has the energy for it.
	EvolutionOffer = "EvolutionOffer",
	-- Server time from which what a kaiju eats counts towards its next evolution.
	EvolutionRestUntil = "EvolutionRestUntil",
	UnlockedEvolutions = "UnlockedEvolutions",
})

EconomyContract.StartingDefenderPoints = 150
EconomyContract.CaptureRewardPoints = 120
EconomyContract.UpkeepIntervalSeconds = 4
EconomyContract.UpkeepBasePoints = 2
EconomyContract.UpkeepMaxBuildingBonus = 5
EconomyContract.DamagePointMultiplier = 0.35
-- What a gun that fires by itself hits pays far less, as with a crew's own tank
-- (UnitContract.DamagePointShare). At the full rate guns bought more guns: a round ended with
-- thousands of points and nothing left to choose (tools/balance/guns.luau).
EconomyContract.GunPointShare = 0.12
EconomyContract.ManualPilotPointBonus = 1.35

EconomyContract.BioEnergyReward = table.freeze({
	TurretDestroyed = 45,
	VehicleDestroyed = 35,
	-- For its pack only.
	CoreDestroyed = 150,
	-- On top of what it is worth as a building.
	PowerStationDestroyed = 40,
	-- The same: no more planes come from there.
	HangarDestroyed = 45,
	StructureBaseFallback = 15,
})

EconomyContract.TurretPlaceCost = table.freeze({
	MachineGun = 80,
	Minigun = 120,
	Cannon = 150,
	Rocket = 170,
})

-- By kind, or nobody would better a cheap gun: five new machine guns did twice as much
-- for the price of one at the top.
EconomyContract.TurretUpgradeCost = table.freeze({
	MachineGun = table.freeze({ [2] = 60, [3] = 100 }),
	Minigun = table.freeze({ [2] = 90, [3] = 150 }),
	Cannon = table.freeze({ [2] = 110, [3] = 190 }),
	Rocket = table.freeze({ [2] = 130, [3] = 210 }),
})

-- For every commander whose city falls, to start again with in the next one.
EconomyContract.NewCityPoints = 300

-- What a hit on the kaiju pays until it has evolved for the first time. It gives the
-- commanders a reason to go after it while the cities are still safe.
EconomyContract.YoungKaijuPoints = 2
-- How much of its blows, and its pack's, a gun takes until then. It can walk into a city
-- from the first second, and the commanders need that time to build. Not nothing: guns
-- that cannot be hurt could shoot it for free.
EconomyContract.YoungKaijuGunDamage = 0.3

-- Mending a gun costs a share of what went into it, by how much of it is gone. A
-- wreck is put up again for less than a new gun, but it starts from tier 1. All
-- provisional.
EconomyContract.TurretRepair = table.freeze({
	ValueShare = 0.4,
	RebuildShare = 0.6,
	-- What comes back for one that is taken down, to stand somewhere better.
	TakeDownShare = 0.6,
	-- Offered in place of the upgrade below this share of its health.
	OfferBelow = 0.9,
	-- Not while it is being hit, and a wreck not while the kaiju stands over it.
	CalmSeconds = 4,
	KaijuDistance = 170,
	-- How long the wreck of a gun a commander built stays, to be put up again.
	WreckSeconds = 30,
})

-- What goes with every gun's tier. What it fires is in TurretDefinitions.
export type TierStats = {
	healthMultiplier: number,
	-- Its lights, its shots and the word over it.
	crestColor: Color3?,
}

EconomyContract.TurretTiers = table.freeze({
	[1] = table.freeze({ healthMultiplier = 1.0, crestColor = nil }),
	[2] = table.freeze({
		healthMultiplier = 1.5,
		crestColor = Color3.fromRGB(255, 188, 62),
	}),
	[3] = table.freeze({
		healthMultiplier = 2.1,
		crestColor = Color3.fromRGB(53, 225, 211),
	}),
} :: { [number]: TierStats })

EconomyContract.MaxPlacementDistance = 180
EconomyContract.MinPlacementNormalY = 0.85
-- The biggest gun is 23 studs across.
EconomyContract.MinTurretSpacing = 22
EconomyContract.MaxTurretTier = 3

EconomyContract.CoreRepair = table.freeze({
	Cost = 180,
	Fraction = 0.25,
	CooldownSeconds = 30,
	MaxDistance = 260,
})

-- What each evolution takes, from nothing. Until the first only buildings and wild
-- places count, which with the cities closed (CoreShield) means a town. After each one
-- the kaiju rests: without that, one city's middle was all three evolutions in a row. What
-- it eats then still counts, but for half, and never for the last bite: a minute in which
-- smashing moves nothing on the screen was the dullest of the round. All provisional.
EconomyContract.EvolutionThresholds = table.freeze({ 140, 240, 320 })
EconomyContract.EvolutionRestSeconds = 40
-- Once it has evolved all it can, the ring goes on filling: so much is a free rampage
-- (RampageRules.Enrage), again and again.
EconomyContract.FrenzyEnergy = 240
EconomyContract.RestingFoodShare = 0.5
EconomyContract.RestingFull = 0.9

-- What the ring wants to be full: the next evolution, or a rampage when there is none left.
function EconomyContract.RingEnergy(level: number): number
	return EconomyContract.EvolutionThresholds[level + 1] or EconomyContract.FrenzyEnergy
end

-- How far along the next evolution is after a bite, resting or not.
function EconomyContract.Eat(
	energy: number,
	bite: number,
	threshold: number?,
	resting: boolean
): number
	if not resting then
		return energy + bite
	end
	local most = (threshold or 0) * EconomyContract.RestingFull
	return math.max(energy, math.min(most, energy + bite * EconomyContract.RestingFoodShare))
end
-- How long nothing hurts a kaiju that has just evolved: it is watching itself do it.
EconomyContract.EvolveShelterSeconds = 3

export type EvolutionDef = {
	id: string,
	branch: "Siege" | "Juggernaut" | "Mobility",
	title: string,
	description: string,
	-- What it comes to, in two or three words.
	stat: string,
	-- Of no use to the computer's kaiju, or no fun against it.
	onlyPlayers: boolean?,
	-- Of no use to one that leaps over whole cities anyway (KaijuRoster).
	notForLeapers: boolean?,
}

-- Five of each kind, and only one of each is dealt at a time, so that no two rounds offer
-- the same. Most of them change what a kaiju does, not a number: a new move is worth
-- another round and another 5 per cent is not (a design belief, see docs/DECISIONS.md).
EconomyContract.EvolutionBranches = table.freeze({ "Siege", "Juggernaut", "Mobility" })
EconomyContract.Evolutions = table.freeze({
	table.freeze({
		id = "siege_shockwave",
		branch = "Siege",
		title = "Seismic Smash",
		description = "Every smash rips a crack down the street",
		stat = "LONG-RANGE SMASH",
	}),
	table.freeze({
		id = "siege_overbeam",
		branch = "Siege",
		title = "Focused Power",
		description = "A bigger special that hits harder",
		stat = "+30% REACH",
	}),
	table.freeze({
		id = "siege_arm",
		branch = "Siege",
		title = "Strong Arm",
		description = "Everything you throw goes off like a bomb",
		stat = "HUGE EXPLOSIONS",
	}),
	table.freeze({
		id = "siege_chain",
		branch = "Siege",
		title = "Chain Reaction",
		description = "Buildings you flatten blow up the ones next door",
		stat = "BOOM! BOOM! BOOM!",
	}),
	table.freeze({
		id = "siege_temper",
		branch = "Siege",
		title = "Bad Temper",
		description = "You go on a rampage much sooner, and for longer",
		stat = "MORE RAMPAGES",
	}),
	table.freeze({
		id = "jug_mineral_hide",
		branch = "Juggernaut",
		title = "Mineral Hide",
		description = "Grow a coat of rock armour",
		stat = "25% TOUGHER",
	}),
	table.freeze({
		id = "jug_core_feast",
		branch = "Juggernaut",
		title = "Core Feast",
		description = "Beat a city to heal and grow tougher",
		stat = "+800 HEALTH",
	}),
	table.freeze({
		id = "jug_second_wind",
		branch = "Juggernaut",
		title = "Second Wind",
		description = "Nearly beaten? Roar, heal and knock them all back",
		stat = "ONE BIG COMEBACK",
	}),
	table.freeze({
		id = "jug_big_eater",
		branch = "Juggernaut",
		title = "Big Eater",
		description = "Every building you flatten heals you",
		stat = "SMASH TO HEAL",
	}),
	table.freeze({
		id = "jug_pack",
		branch = "Juggernaut",
		title = "Pack Leader",
		description = "Twice as many answer when you call your pack",
		stat = "DOUBLE PACK",
	}),
	table.freeze({
		id = "mob_stride",
		branch = "Mobility",
		title = "Titanic Stride",
		description = "Longer legs, bigger steps",
		stat = "+22% SPEED",
	}),
	table.freeze({
		id = "mob_aa_pulse",
		branch = "Mobility",
		title = "Skybreaker Pulse",
		description = "Lightning strikes the nearest vehicle",
		stat = "2x VEHICLE DAMAGE",
	}),
	table.freeze({
		id = "mob_meteor",
		branch = "Mobility",
		title = "Meteor Stomp",
		description = "Jump twice as high and land like a bomb",
		stat = "SUPER JUMP",
		onlyPlayers = true,
		notForLeapers = true,
	}),
	table.freeze({
		id = "mob_bulldozer",
		branch = "Mobility",
		title = "Bulldozer",
		description = "Your charge goes twice as far and hits twice as hard",
		stat = "2x CHARGE",
	}),
	table.freeze({
		id = "mob_quiet",
		branch = "Mobility",
		title = "Quiet Feet",
		description = "Guns, tanks and helicopters take twice as long to spot you",
		stat = "HARD TO SPOT",
		onlyPlayers = true,
	}),
} :: { EvolutionDef })

-- What a commander starts with who joins this far into a round. The income is what
-- a city that is mostly standing pays, up to about six minutes of it.
function EconomyContract.LateStartingPoints(elapsedSeconds: number): number
	local perSecond = (EconomyContract.UpkeepBasePoints + EconomyContract.UpkeepMaxBuildingBonus)
		/ EconomyContract.UpkeepIntervalSeconds
	return EconomyContract.StartingDefenderPoints
		+ math.round(math.clamp(elapsedSeconds, 0, 360) * perSecond)
end

function EconomyContract.GetEvolutionDef(id: string): EvolutionDef?
	for _, def in EconomyContract.Evolutions do
		if def.id == id then
			return def
		end
	end
	return nil
end

export type Deal = {
	has: (id: string) -> boolean,
	-- The kaiju it is for: whether its jump is a great leap already, and whether somebody
	-- plays it.
	leaps: boolean?,
	isPlayer: boolean,
	-- How often each has been dealt here, over all the rounds so far.
	dealt: { [string]: number },
	-- One of this many, by chance.
	pick: (count: number) -> number,
}

-- What a kaiju may choose from next: one of each kind that it has not got. Always one of
-- those that have come up least, so a few rounds in a row show all of them.
function EconomyContract.DealEvolutions(deal: Deal): { string }
	local choices = {} :: { string }
	for _, branch in EconomyContract.EvolutionBranches do
		local fresh = {} :: { string }
		local fewest = math.huge
		for _, def in EconomyContract.Evolutions do
			if
				def.branch ~= branch
				or deal.has(def.id)
				or (def.onlyPlayers and not deal.isPlayer)
				or (def.notForLeapers and deal.leaps)
			then
				continue
			end
			local times = deal.dealt[def.id] or 0
			if times < fewest then
				fewest = times
				table.clear(fresh)
			end
			if times == fewest then
				table.insert(fresh, def.id)
			end
		end
		if #fresh > 0 then
			table.insert(choices, fresh[deal.pick(#fresh)])
		end
	end
	return choices
end

function EconomyContract.GetPlacementCost(archetype: any): number?
	if type(archetype) ~= "string" then
		return nil
	end
	return (EconomyContract.TurretPlaceCost :: { [string]: number })[archetype]
end

local function toFive(cost: number): number
	return math.max(5, math.floor(cost / 5 + 0.5) * 5)
end

-- All that has gone into a gun by the time it is at that tier.
local function valueAt(archetype: any, tier: number): number?
	local value = EconomyContract.GetPlacementCost(archetype)
	if not value then
		return nil
	end
	for reached = 2, tier do
		value += EconomyContract.GetUpgradeCost(archetype, reached) or 0
	end
	return value
end

-- `left` is the share of its health it still has.
function EconomyContract.GetRepairCost(archetype: any, tier: number, left: number): number?
	local value = valueAt(archetype, tier)
	return if value
		then toFive(value * EconomyContract.TurretRepair.ValueShare * math.clamp(1 - left, 0, 1))
		else nil
end

-- What taking one down gives back. Less for one that is half shot to pieces.
function EconomyContract.GetTakeDownRefund(archetype: any, tier: any, left: any): number?
	if type(tier) ~= "number" or type(left) ~= "number" then
		return nil
	end
	local value = valueAt(archetype, tier)
	return if value
		then toFive(value * EconomyContract.TurretRepair.TakeDownShare * math.clamp(left, 0, 1))
		else nil
end

function EconomyContract.GetRebuildCost(archetype: any): number?
	local value = EconomyContract.GetPlacementCost(archetype)
	return if value then toFive(value * EconomyContract.TurretRepair.RebuildShare) else nil
end

function EconomyContract.GetUpgradeCost(archetype: any, nextTier: number): number?
	local costs = (EconomyContract.TurretUpgradeCost :: { [string]: { [number]: number } })[archetype]
	return if costs then costs[nextTier] else nil
end

return table.freeze(EconomyContract)
