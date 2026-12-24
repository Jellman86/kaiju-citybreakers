--!strict

local EconomyContract = {}

EconomyContract.PlayerAttribute = table.freeze({
	DefenderPoints = "DefenderPoints",
	BioEnergy = "BioEnergy",
	EvolutionLevel = "EvolutionLevel",
	EvolutionChoicesPending = "EvolutionChoicesPending",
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
	CoreDestroyed = 150,
	StructureBaseFallback = 15,
})

EconomyContract.TurretPlaceCost = table.freeze({
	MachineGun = 80,
	Minigun = 120,
	Cannon = 150,
	Rocket = 200,
})

EconomyContract.TurretUpgradeCost = table.freeze({
	[2] = 120,
	[3] = 220,
})

export type TierStats = {
	damageMultiplier: number,
	cadenceMultiplier: number,
	healthMultiplier: number,
	-- How much further its shells burst.
	blastMultiplier: number,
	-- How much bigger its flashes, tracers and shells are drawn.
	sizeMultiplier: number,
	label: string,
	crestColor: Color3?,
}

EconomyContract.TurretTiers = table.freeze({
	[1] = table.freeze({
		damageMultiplier = 1.0,
		cadenceMultiplier = 1.0,
		healthMultiplier = 1.0,
		blastMultiplier = 1.0,
		sizeMultiplier = 1.0,
		label = "T1 Base",
		crestColor = nil,
	}),
	[2] = table.freeze({
		damageMultiplier = 1.45,
		cadenceMultiplier = 1.2,
		healthMultiplier = 1.5,
		blastMultiplier = 1.15,
		sizeMultiplier = 1.4,
		label = "T2 Reinforced",
		crestColor = Color3.fromRGB(255, 188, 62),
	}),
	[3] = table.freeze({
		damageMultiplier = 2.0,
		cadenceMultiplier = 1.45,
		healthMultiplier = 2.1,
		blastMultiplier = 1.3,
		sizeMultiplier = 1.9,
		label = "T3 Overcharged",
		crestColor = Color3.fromRGB(53, 225, 211),
	}),
} :: { [number]: TierStats })

EconomyContract.MaxPlacementDistance = 180
EconomyContract.MinPlacementNormalY = 0.85
EconomyContract.MinTurretSpacing = 14
EconomyContract.MaxTurretTier = 3

EconomyContract.CoreRepair = table.freeze({
	Cost = 180,
	Fraction = 0.25,
	CooldownSeconds = 30,
	MaxDistance = 260,
})

EconomyContract.EvolutionThresholds = table.freeze({ 140, 380, 760 })

export type EvolutionDef = {
	id: string,
	branch: "Siege" | "Juggernaut" | "Mobility",
	title: string,
	description: string,
}

EconomyContract.Evolutions = table.freeze({
	table.freeze({
		id = "siege_shockwave",
		branch = "Siege",
		title = "Seismic Smash",
		description = "Every smash shakes the ground around it. +35% building damage",
	}),
	table.freeze({
		id = "siege_overbeam",
		branch = "Siege",
		title = "Focused Power",
		description = "A bigger special: more reach, more damage",
	}),
	table.freeze({
		id = "jug_mineral_hide",
		branch = "Juggernaut",
		title = "Mineral Hide",
		description = "Rock armour. Take 25% less damage",
	}),
	table.freeze({
		id = "jug_core_feast",
		branch = "Juggernaut",
		title = "Core Feast",
		description = "Break a core: heal 35% and gain 400 max health",
	}),
	table.freeze({
		id = "mob_stride",
		branch = "Mobility",
		title = "Titanic Stride",
		description = "Move 22% faster",
	}),
	table.freeze({
		id = "mob_aa_pulse",
		branch = "Mobility",
		title = "Skybreaker Pulse",
		description = "Lightning strikes the nearest vehicle. 2x damage to vehicles",
	}),
} :: { EvolutionDef })

-- What a commander starts with who joins this far into a round. The income is what
-- a city that is mostly standing pays, up to about three minutes of it.
function EconomyContract.LateStartingPoints(elapsedSeconds: number): number
	local perSecond = (EconomyContract.UpkeepBasePoints + EconomyContract.UpkeepMaxBuildingBonus)
		/ EconomyContract.UpkeepIntervalSeconds
	return EconomyContract.StartingDefenderPoints
		+ math.round(math.clamp(elapsedSeconds, 0, 180) * perSecond)
end

function EconomyContract.GetEvolutionDef(id: string): EvolutionDef?
	for _, def in EconomyContract.Evolutions do
		if def.id == id then
			return def
		end
	end
	return nil
end

function EconomyContract.GetPlacementCost(archetype: any): number?
	if type(archetype) ~= "string" then
		return nil
	end
	return (EconomyContract.TurretPlaceCost :: { [string]: number })[archetype]
end

function EconomyContract.GetUpgradeCost(nextTier: number): number?
	return EconomyContract.TurretUpgradeCost[nextTier]
end

return table.freeze(EconomyContract)
