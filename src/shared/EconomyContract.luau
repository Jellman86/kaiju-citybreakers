--!strict

local EconomyContract = {}

EconomyContract.PlayerAttribute = table.freeze({
	DefenderPoints = "DefenderPoints",
	BioEnergy = "BioEnergy",
	EvolutionLevel = "EvolutionLevel",
	EvolutionChoicesPending = "EvolutionChoicesPending",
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
EconomyContract.ManualPilotPointBonus = 1.35

EconomyContract.BioEnergyReward = table.freeze({
	TurretDestroyed = 45,
	VehicleDestroyed = 35,
	-- For its pack only.
	CoreDestroyed = 150,
	-- On top of what it is worth as a building.
	PowerStationDestroyed = 40,
	StructureBaseFallback = 15,
})

EconomyContract.TurretPlaceCost = table.freeze({
	MachineGun = 80,
	Minigun = 120,
	Cannon = 150,
	Rocket = 200,
})

-- By kind, or nobody would better a cheap gun: five new machine guns did twice as much
-- for the price of one at the top.
EconomyContract.TurretUpgradeCost = table.freeze({
	MachineGun = table.freeze({ [2] = 60, [3] = 100 }),
	Minigun = table.freeze({ [2] = 90, [3] = 150 }),
	Cannon = table.freeze({ [2] = 110, [3] = 190 }),
	Rocket = table.freeze({ [2] = 150, [3] = 250 }),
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
-- the kaiju rests, and what it eats then only feeds its pack: without that, one city's
-- middle was all three evolutions in a row. All provisional.
EconomyContract.EvolutionThresholds = table.freeze({ 140, 240, 380 })
EconomyContract.EvolutionRestSeconds = 60
-- How long nothing hurts a kaiju that has just evolved: it is watching itself do it.
EconomyContract.EvolveShelterSeconds = 3

export type EvolutionDef = {
	id: string,
	branch: "Siege" | "Juggernaut" | "Mobility",
	title: string,
	description: string,
	-- What it comes to, in two or three words.
	stat: string,
}

EconomyContract.Evolutions = table.freeze({
	table.freeze({
		id = "siege_shockwave",
		branch = "Siege",
		title = "Seismic Smash",
		description = "Every smash shakes the ground around it",
		stat = "+35% SMASH",
	}),
	table.freeze({
		id = "siege_overbeam",
		branch = "Siege",
		title = "Focused Power",
		description = "A bigger special that hits harder",
		stat = "+30% REACH",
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
		stat = "+400 HEALTH",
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

-- What a kaiju may choose from next: the first it has not got of each kind.
function EconomyContract.NextEvolutions(has: (id: string) -> boolean): { string }
	local choices = {} :: { string }
	for _, branch in { "Siege", "Juggernaut", "Mobility" } do
		for _, def in EconomyContract.Evolutions do
			if def.branch == branch and not has(def.id) then
				table.insert(choices, def.id)
				break
			end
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

-- `left` is the share of its health it still has.
function EconomyContract.GetRepairCost(archetype: any, tier: number, left: number): number?
	local value = EconomyContract.GetPlacementCost(archetype)
	if not value then
		return nil
	end
	for reached = 2, tier do
		value += EconomyContract.GetUpgradeCost(archetype, reached) or 0
	end
	return toFive(value * EconomyContract.TurretRepair.ValueShare * math.clamp(1 - left, 0, 1))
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
