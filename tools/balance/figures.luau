--!strict

-- What each thing in the game really does, worked out from the shared modules the way the
-- services apply them. Where the answer depends on people or on what stands in the way, the
-- number is in `Figures.Habits`, on its own, with a word on where it comes from.

local load = require("./shared")

local AirWing = load("AirWing")
local AirstrikeRules = load("AirstrikeRules")
local BlowRules = load("BlowRules")
local BroodContract = load("BroodContract")
local CarryRules = load("CarryRules")
local Config = load("Config")
local EconomyContract = load("EconomyContract")
local KaijuGrowth = load("KaijuGrowth")
local LiftRules = load("LiftRules")
local MoonRules = load("MoonRules")
local RoundTwist = load("RoundTwist")
local TreasureRules = load("TreasureRules")
local TurretDefinitions = load("TurretDefinitions")
local UnitContract = load("UnitContract")
local VolleyRules = load("VolleyRules")
local WeaponContract = load("WeaponContract")

local Figures = {}

-- Assumptions. None of these is in the game's code.
Figures.Habits = table.freeze({
	-- How much of the time a gun in reach of a kaiju in a city has a clear shot. Buildings
	-- stand in the way of bullets; shells and missiles go over them. Set so that a kaiju that
	-- stands still in Central City loses about what was measured there: 55 a second before
	-- scales (docs/PLAYTESTS.md, version 37, n = 1).
	SightBullet = 0.24,
	SightLobbed = 0.34,
	SightMissile = 0.34,
	SightSilo = 0.52,
	-- Shells miss somebody who turns, more so the longer they are in the air.
	MissPerSecond = 0.12,
	-- Crews move about, wait behind each other and miss: they fire 52 to 70% of the time they
	-- are in range (docs/PLAYTESTS.md, the first solo rounds), and not all of that lands.
	CrewUptime = 0.35,
	-- Of a jet's missiles, those that are not swatted or lost behind a tower.
	JetUptime = 0.7,
})

local HABITS = Figures.Habits

local function round(value: number): number
	return math.round(value * 10) / 10
end
Figures.Round = round

-- Guns ------------------------------------------------------------------------

local guns = {} :: { [string]: any }
local function gun(kind: string, tier: number): any
	local profile = TurretDefinitions.Get(kind, tier)
	local cost = EconomyContract.GetPlacementCost(kind)
	for reached = 2, tier do
		cost += EconomyContract.GetUpgradeCost(kind, reached)
	end
	local raw = TurretDefinitions.DamagePerSecond(profile)
	local sight = if profile.AttackKind == "Hitscan"
		then HABITS.SightBullet
		elseif profile.Upright then HABITS.SightSilo
		elseif profile.Effect == "Rocket" then HABITS.SightMissile
		else HABITS.SightLobbed
	local function landing(distance: number): number
		if profile.AttackKind == "Hitscan" then
			return 1
		end
		return math.max(0.4, 1 - HABITS.MissPerSecond * distance / profile.ProjectileSpeed)
	end
	return {
		profile = profile,
		cost = cost,
		health = math.round(
			Config.Turrets.MaximumHealth * EconomyContract.TurretTiers[tier].healthMultiplier
		),
		raw = raw,
		range = profile.Range,
		sight = sight,
		typical = raw * landing(math.min(150, profile.Range)),
		longest = raw * landing(profile.Range),
		pack = (profile.PackDamage or profile.UnitDamage or profile.KaijuDamage)
			/ profile.FireIntervalSeconds,
	}
end

function Figures.Gun(kind: string, tier: number): any
	local key = kind .. tier
	guns[key] = guns[key] or gun(kind, tier)
	return guns[key]
end

-- Vehicles ---------------------------------------------------------------------

local units = {} :: { [string]: any }
local function vehicle(id: string, factoryTier: number): any
	local unit = UnitContract.Get(id)
	local factories = Config.Factories
	local share = UnitContract.KaijuShare[unit.tier]
	local isTank = unit.archetype == "Tank"
	local crew, driven = 0, 0
	if unit.damage > 0 then
		local shot = unit.damage * share
		crew = shot / unit.fireInterval
		if isTank then
			driven = shot
				* factories.TankDriverDamageMultiplier
				/ (unit.fireInterval * factories.TankDriverIntervalMultiplier)
		else
			-- Its missiles go through TurretService, which knows no share for the tier.
			crew += 2 * factories.GunshipCrewMissileDamage / factories.GunshipCrewMissileSeconds
			driven = shot * factories.GunshipDamageMultiplier / unit.fireInterval
				+ 2 * factories.GunshipMissileDamage / factories.GunshipMissileSeconds
		end
	end
	return {
		unit = unit,
		health = unit.health * UnitContract.TierHealth[factoryTier],
		crew = crew,
		driven = driven,
	}
end

function Figures.Unit(id: string, factoryTier: number): any
	local key = id .. factoryTier
	units[key] = units[key] or vehicle(id, factoryTier)
	return units[key]
end

-- A city's two aircraft: a pair of missiles for each of four passes, then home to rearm.
function Figures.Jets(): number
	local passSeconds = 14
	local out = AirWing.Passes * passSeconds + 12
	return AirWing.Craft
		* AirWing.Passes
		* 2
		* AirWing.MissileDamage
		/ (out + AirWing.TurnaroundSeconds)
		* HABITS.JetUptime
end

-- What people carry --------------------------------------------------------------

function Figures.Weapon(id: string): number
	local weapon = WeaponContract.Get(id)
	return weapon.damage / weapon.cooldown
end

-- One strike, on a kaiju with this much health that stands still for all of it, and for how
-- long it occupies.
function Figures.Strike(kind: string, most: number): (number, number)
	local volley = AirstrikeRules.Volley[kind]
	return volley.shots * AirstrikeRules.KaijuDamage(kind :: any, most),
		AirstrikeRules.PaintSeconds + AirstrikeRules.InboundSeconds
end

function Figures.Helper(): number
	return TreasureRules.HelperKaijuDamage / TreasureRules.HelperSeconds
end

-- The kaiju ----------------------------------------------------------------------

export type Might = {
	-- Each second on one structure: with bare fists, and with everything else. A core feels
	-- the two differently (CoreShield).
	plain: number,
	other: number,
	-- With its fists and nothing else, all the time.
	fists: number,
	-- On a gun, and on a vehicle, in front of it.
	turret: number,
	vehicle: number,
	-- What it gets out of having both its big attacks ready at once, one more time.
	burst: number,
	burstTurret: number,
}

local function has(grown: { string }, id: string): boolean
	return table.find(grown, id) ~= nil or RoundTwist.Gives(id)
end

-- Somebody who never misses, never waits and does nothing else. `grown` is what it evolved
-- and `treasure` what it found (TreasureRules).
function Figures.Might(kind: any, grown: { string }, isComputer: boolean, treasure: string?): Might
	local combat, ai = Config.Combat, Config.AiKaiju
	local smash = kind.smash * (if has(grown, KaijuGrowth.Smash) then 1.35 else 1)
	local focus = if has(grown, KaijuGrowth.Power) then 1.3 else 1
	local twice = if has(grown, KaijuGrowth.Pulse) then 2 else 1
	local finish = BlowRules.Finish
	-- Right, left, both together.
	local row = if isComputer
		then 3 * ai.SmashIntervalSeconds
		else 3 * combat.BasicAttackCooldownSeconds + finish.RestSeconds
	local plain = combat.BasicAttackDamage * (2 + finish.Times) / row * smash
	local turret = combat.BasicAttackTurretDamage * (2 + finish.TurretTimes) / row
	local vehicles = combat.BasicAttackHumanDamage * (2 + finish.Times) / row * twice

	local busy, other, otherTurret, otherVehicle = 0, 0, 0, 0
	local burst, burstTurret = 0, 0
	local star = if treasure == "StarHeart" then TreasureRules.StarHeartTimes else 1
	local volley = VolleyRules.Of(kind.special)
	if volley then
		local shots = VolleyRules.Count(volley, focus > 1)
		local every = if isComputer then ai.BeamCooldownSeconds else volley.cooldown
		busy += VolleyRules.Seconds(volley, shots) / every
		burst += shots * volley.load.damage * focus * star * (smash / kind.smash)
		burstTurret += shots * volley.load.turretDamage * focus * star
		other += burst / every
		otherTurret += burstTurret / every
		otherVehicle += shots * volley.load.vehicleDamage * focus * twice / every
	else
		local seconds = if isComputer then ai.BeamSeconds else combat.BeamDurationSeconds
		local every = if isComputer then ai.BeamCooldownSeconds else combat.BeamCooldownSeconds
		local samples = seconds / combat.BeamSampleIntervalSeconds
		busy += (seconds + combat.BeamWindupSeconds) / every
		burst += samples * combat.BeamDamage * focus * star
		burstTurret += samples * combat.BeamTurretDamage * focus * star
		other += burst / every
		otherTurret += burstTurret / every
		otherVehicle += samples * combat.BeamVehicleDamage * focus * twice / every
	end
	local power = ({
		Clap = {
			combat.ClapDamage,
			combat.ClapTurretDamage,
			combat.ClapVehicleDamage,
			combat.ClapCooldownSeconds,
			combat.ClapWindupSeconds,
		},
		Quake = {
			combat.QuakeRings[1].damage * kind.smash,
			combat.QuakeRings[1].turretDamage,
			combat.QuakeRings[1].vehicleDamage,
			combat.QuakeCooldownSeconds,
			combat.QuakeWindupSeconds + 0.5,
		},
		Whirlpool = {
			combat.WhirlpoolDamage * focus,
			combat.WhirlpoolTurretDamage * focus,
			combat.WhirlpoolVehicleDamage * focus,
			combat.WhirlpoolCooldownSeconds,
			combat.WhirlpoolWindupSeconds,
		},
		Lift = {
			combat.LiftDamage * focus,
			combat.LiftTurretDamage * focus,
			combat.LiftVehicleDamage * focus,
			combat.LiftCooldownSeconds,
			LiftRules.Whole,
		},
	} :: any)[kind.power]
	local every = if isComputer then ai.QuakeCooldownSeconds else power[4]
	busy += power[5] / every
	burst += power[1] * (smash / kind.smash)
	burstTurret += power[2]
	other += power[1] * (smash / kind.smash) / every
	otherTurret += power[2] / every
	otherVehicle += power[3] * twice / every
	if kind.leaps then
		local wait = MoonRules.LeapCooldown * (if isComputer then ai.LeapCooldownScale else 1)
		busy += 2.4 / wait
		other += MoonRules.Landing.damage * focus * (smash / kind.smash) / wait
		otherTurret += MoonRules.Landing.turretDamage / wait
		otherVehicle += MoonRules.Landing.vehicleDamage * twice / wait
	end
	-- There is a car in reach about every other time.
	local isGiant = RoundTwist.Is(RoundTwist.GiantCars)
	local carEvery = (
		if isComputer
			then CarryRules.AiCooldownSeconds * (if isGiant then RoundTwist.GiantCarWait else 1)
			else CarryRules.CooldownSeconds
	) * 2
	local cars = (if isGiant then RoundTwist.GiantCar.damage else 1)
		* (if has(grown, KaijuGrowth.Arm) then KaijuGrowth.StrongArm.damage else 1)
	busy += 1.2 / carEvery
	other += CarryRules.Damage * cars / carEvery
	otherTurret += CarryRules.TurretDamage * cars / carEvery
	otherVehicle += CarryRules.VehicleDamage * cars * twice / carEvery
	local free = math.max(0.15, 1 - busy)
	if treasure == "FireFists" then
		local blast = KaijuGrowth.Blast
		other += blast.damage * free / TreasureRules.FireFistSeconds
		otherTurret += blast.turretDamage * free / TreasureRules.FireFistSeconds
		otherVehicle += blast.vehicleDamage * free / TreasureRules.FireFistSeconds
	end
	return {
		plain = plain * free,
		fists = plain,
		other = other,
		burst = burst,
		burstTurret = burstTurret,
		turret = turret * free + otherTurret,
		vehicle = vehicles * free + otherVehicle,
	}
end

function Figures.KaijuHealth(kind: any, cities: number, share: number): number
	return (Config.Round.KaijuHealthBase + (cities - 1) * Config.Round.KaijuHealthPerExtraCity)
		* kind.health
		* share
end

-- What one call of its young is: how much they can take, what they do to a gun each second
-- between them, and what they pay.
function Figures.Pack(
	kaijuId: string,
	level: number,
	commanders: number,
	solo: number,
	leads: boolean?
): any
	local toughness, might = BroodContract.Strength(commanders, level, solo)
	local health, bites, points = 0, 0, 0
	for _, mob in BroodContract.Pack(kaijuId, level, leads) do
		health += mob.health * toughness
		-- One that goes off does it once; count it over ten seconds.
		bites += mob.bite.turret * might / (if mob.blastRadius then 10 else mob.biteSeconds)
		points += mob.points
	end
	return { health = health, bites = bites, points = points * RoundTwist.PackPointTimes() }
end

return table.freeze(Figures)
