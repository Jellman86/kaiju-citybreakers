--!strict

-- Total Destruction: how a whole city comes down. Every building counts, the core no more
-- than any other big one. Buildings are weaker than in a Core Attack, one that falls
-- damages those beside it, and once enough of the city has gone the rest gives way by
-- itself, so nobody has to hunt for the last shed.
-- Provisional: no person has played with any of it.
local CityRuin = {}

-- How many buildings it should take, as far as the size of the city allows.
local WANTED = 90
local LEAST, MOST = 0.6, 0.8
-- And if it is the only one, or that round is over before its commander has built anything.
local ONLY = 0.85

-- How much of each blow a building feels, by how many cities there are.
local SHARE = table.freeze({ 0.6, 1.6, 2.6, 3.4 })
-- How much tougher the computer's kaiju is here against two commanders and more, on top of what
-- it is anyway (TeamTuning): a whole city takes it longer than a core does.
CityRuin.TeamKaijuHealth = 1.2

-- A small city is built more solidly, or it would be gone in a minute.
local FULL_SIZE = 130
local TOUGHEST = 0.55

-- Nothing counts for more than this, whatever it can take.
local HEAVIEST = 40

-- What can take this much is a tower, and not a house.
local TOWER = 12

-- What a falling building does to the ones beside it, how near those have to be (between
-- their walls), and how many of them it can reach.
CityRuin.NeighbourShare = 0.3
CityRuin.NeighbourReach = 34
CityRuin.Neighbours = 6
CityRuin.RippleSeconds = 0.45
-- How long the rest of a city takes to come down, and the pause before it does.
CityRuin.FallSeconds = 11
CityRuin.FallDelay = 0.8
-- What a repair gives back to every damaged building in the city.
CityRuin.MendShare = 0.5
-- It can be done from anywhere in the city, and this far outside.
CityRuin.RepairMargin = 60
-- More time for each city than a core takes.
CityRuin.SecondsPerCity = 60

-- In a Core Attack a city goes with its core. At each of these shares of the core's health
-- some of what stands nearest to it comes down, and with the core all the rest.
local CORE_STAGES = table.freeze({ 0.66, 0.33 })
local STAGE_SHARES = table.freeze({ 0.1, 0.18 })
CityRuin.StageSeconds = 2.6

-- How many of those a core with this share of its health left has been through.
function CityRuin.StageOf(healthShare: number): number
	local stage = 0
	for index, share in CORE_STAGES do
		if healthShare <= share then
			stage = index
		end
	end
	return stage
end

-- How many of a city's buildings a stage brings down.
function CityRuin.StageFalls(stage: number, buildings: number): number
	return math.floor(buildings * (STAGE_SHARES[stage] or 0) + 0.5)
end

-- How much of a city has to be broken before it falls.
function CityRuin.Needed(buildings: number, cities: number): number
	if cities == 1 then
		return ONLY
	end
	return math.clamp(WANTED / math.max(1, buildings), LEAST, MOST)
end

function CityRuin.DamageShare(cities: number, buildings: number): number
	return SHARE[math.clamp(cities, 1, #SHARE)] * math.clamp(buildings / FULL_SIZE, TOUGHEST, 1)
end

-- What a building counts for.
function CityRuin.Weight(maxHealth: number): number
	return math.min(maxHealth, HEAVIEST)
end

-- How much of a blow this one feels. A core or a power station stands up to no more than
-- the biggest tower. What a city does for its commanders (`armour`, CityHelp) holds up towers
-- only: a house goes down as fast as ever.
function CityRuin.DamageShareOf(
	maxHealth: number,
	cities: number,
	buildings: number,
	armour: number?
): number
	return CityRuin.DamageShare(cities, buildings)
		* (if maxHealth >= TOWER then armour or 1 else 1)
		* maxHealth
		/ math.max(1, CityRuin.Weight(maxHealth))
end

-- What is left of a city that has lost this much, from its full worth down to nothing, which is when it falls.
function CityRuin.Left(
	whole: number,
	lost: number,
	buildings: number,
	cities: number
): (number, number)
	local most = whole * CityRuin.Needed(buildings, cities)
	return math.max(0, most - lost), most
end

return table.freeze(CityRuin)
