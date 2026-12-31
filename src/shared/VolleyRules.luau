--!strict

-- A special that is many throws, one after another, each at wherever the sights are by
-- then or at whatever they have hold of (LockRules). Tecton tears rocks out of the street.
-- Perigon calls down stars, which fly straight, fast and a long way, and turn after what
-- they were sent at: it is the one to bring a sky full of aircraft down. All numbers are
-- provisional.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local LockRules = require(ReplicatedStorage.Shared.LockRules)

export type Load = {
	splash: number,
	damage: number,
	structures: number,
	turretDamage: number,
	vehicleDamage: number,
	humanDamage: number,
}
export type Volley = {
	weapon: LockRules.Weapon,
	cooldown: number,
	windup: number,
	-- How many, how many more with the Focused Power upgrade, and how far apart.
	shots: number,
	extra: number,
	interval: number,
	range: number,
	speed: number,
	gravity: number,
	-- How far off the sights each may land.
	spread: number,
	-- With nothing where the sights are it flies on for this much longer.
	overrun: number,
	load: Load,
}

local VolleyRules = {}

local combat = Config.Combat

VolleyRules.Rocks = table.freeze({
	weapon = "Rocks" :: LockRules.Weapon,
	cooldown = combat.BarrageCooldownSeconds,
	windup = combat.BarrageWindupSeconds,
	shots = combat.BarrageRocks,
	extra = combat.BarrageExtraRocks,
	interval = combat.BarrageIntervalSeconds,
	range = combat.BoulderRange,
	speed = combat.BoulderSpeed,
	gravity = combat.BoulderGravity,
	spread = combat.BarrageSpread,
	overrun = 2,
	load = table.freeze({
		splash = combat.BoulderSplash,
		damage = combat.BoulderDamage,
		structures = combat.BoulderStructures,
		turretDamage = combat.BoulderTurretDamage,
		vehicleDamage = combat.BoulderVehicleDamage,
		humanDamage = combat.BoulderHumanDamage,
	}),
}) :: Volley

-- Less than a rock each, and more of them: all of them together do to a building what
-- the rocks do.
VolleyRules.Stars = table.freeze({
	weapon = "Stars" :: LockRules.Weapon,
	cooldown = 7,
	windup = 0.6,
	shots = 12,
	extra = 5,
	interval = 0.17,
	range = 520,
	speed = 330,
	gravity = 0,
	spread = 9,
	overrun = 0.5,
	load = table.freeze({
		splash = 17,
		damage = 3.7,
		structures = 3,
		turretDamage = 85,
		vehicleDamage = 70,
		humanDamage = 30,
	}),
}) :: Volley

-- `special` as in KaijuRoster. Nil for one that has a beam.
function VolleyRules.Of(special: string): Volley?
	return if special == "Barrage"
		then VolleyRules.Rocks
		elseif special == "Stars" then VolleyRules.Stars
		else nil
end

function VolleyRules.Get(weapon: string?): Volley
	return if weapon == "Stars" then VolleyRules.Stars else VolleyRules.Rocks
end

function VolleyRules.Count(volley: Volley, isFocused: boolean): number
	return volley.shots + (if isFocused then volley.extra else 0)
end

-- From the first press to the last throw.
function VolleyRules.Seconds(volley: Volley, count: number): number
	return volley.windup + count * volley.interval
end

-- How long before another special can be started.
function VolleyRules.Cooldown(special: string): number
	local volley = VolleyRules.Of(special)
	return if volley then volley.cooldown else combat.BeamCooldownSeconds
end

-- Where the next one leaves from, seen from the kaiju: rocks out of either hand, stars
-- from the ring they turn in over its head.
function VolleyRules.From(volley: Volley, index: number): Vector3
	if volley.weapon == "Stars" then
		local turn = index * 2.4
		return Vector3.new(math.cos(turn) * 19, 47 + math.sin(index * 1.7) * 5, math.sin(turn) * 11)
	end
	return Vector3.new(if index % 2 == 0 then -15 else 15, 34, -9)
end

return table.freeze(VolleyRules)
