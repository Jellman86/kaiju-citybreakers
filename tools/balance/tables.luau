--!strict

-- Every number that matters, side by side: guns, vehicles, what people carry, the kaiju, how
-- long it lasts in a city, and what both sides earn.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tools/balance/tables.luau
-- "Effective" is with walls in the way and shots that miss (Figures.Habits); the rest is what
-- lands when everything does.

local Figures = require("./figures")
local load = require("./shared")

local AirWing = load("AirWing")
local AirstrikeRules = load("AirstrikeRules")
local BroodContract = load("BroodContract")
local Config = load("Config")
local CoreShield = load("CoreShield")
local EconomyContract = load("EconomyContract")
local KaijuGrowth = load("KaijuGrowth")
local KaijuRest = load("KaijuRest")
local KaijuRoster = load("KaijuRoster")
local SoloTuning = load("SoloTuning")
local SupplyContract = load("SupplyContract")
local TurretDefinitions = load("TurretDefinitions")
local UnitContract = load("UnitContract")
local WeakSpotContract = load("WeakSpotContract")
local WeaponContract = load("WeaponContract")
local WildRules = load("WildRules")

local function row(pattern: string, ...: any)
	print(string.format(pattern, ...))
end

print("== GUNS (damage a second to the kaiju; cost with all its upgrades)")
row(
	"%-15s %4s %6s %5s %7s %7s %9s %6s %6s %9s %9s %8s",
	"",
	"tier",
	"health",
	"cost",
	"at 150",
	"longest",
	"effective",
	"range",
	"pack",
	"cost/dmg",
	"cost/hp",
	"next pays"
)
for _, kind in TurretDefinitions.Kinds do
	for tier = 1, 3 do
		local gun = Figures.Gun(kind, tier)
		local before = if tier > 1 then Figures.Gun(kind, tier - 1) else nil
		row(
			"%-15s %4d %6d %5d %7.1f %7.1f %9.1f %6d %6.0f %9.1f %9.2f %8s",
			gun.profile.Name,
			tier,
			gun.health,
			gun.cost,
			gun.typical,
			gun.longest,
			gun.typical * gun.sight,
			gun.range,
			gun.pack,
			gun.cost / gun.typical,
			gun.cost / gun.health,
			if before
				then string.format(
					"%.1f",
					(gun.cost - before.cost) / (gun.typical - before.typical)
				)
				else "-"
		)
	end
end
print(
	'"next pays": points for each extra damage a second when this tier is bought. A new gun of the first tier is the thing to beat.'
)

print("\n== VEHICLES (tier 1 health; crew and driven are damage a second to the kaiju)")
for _, id in UnitContract.Shelf do
	local figure = Figures.Unit(id, UnitContract.Units[id].tier)
	row(
		"%-10s factory %d  cost %3d  limit %d  health %3.0f (%3.0f at tier 3)  crew %4.1f  driven %4.1f  range %3d  cost/crew dmg %5s  cost/driven dmg %4s  cost/hp %.2f",
		id,
		figure.unit.tier,
		figure.unit.cost,
		figure.unit.limit,
		figure.health,
		Figures.Unit(id, 3).health,
		figure.crew,
		figure.driven,
		figure.unit.range,
		if figure.crew > 0 then string.format("%.1f", figure.unit.cost / figure.crew) else "-",
		if figure.driven > 0 then string.format("%.1f", figure.unit.cost / figure.driven) else "-",
		figure.unit.cost / figure.health
	)
end
row(
	"factory tiers cost %d and %d; a city's two jets do %.1f a second between them, %d health each",
	UnitContract.UpgradeCost[2],
	UnitContract.UpgradeCost[3],
	Figures.Jets(),
	AirWing.Health
)

print("\n== WHAT A COMMANDER CARRIES (never missing; x2.5 on a yellow spot)")
for _, weapon in WeaponContract.Order do
	if weapon.kind ~= "Laser" then
		row(
			"%-16s cost %3d  %4.1f a second  %4.1f on a spot  range %4d%s",
			weapon.label,
			weapon.cost,
			Figures.Weapon(weapon.id),
			Figures.Weapon(weapon.id) * WeakSpotContract.DamageMultiplier,
			weapon.range,
			if weapon.isTreasure then "  (treasure)" else ""
		)
	end
end
for _, kind in { "Bombers", "Submarine", "Warship" } do
	local all, seconds = Figures.Strike(kind, 18000)
	row(
		"%-16s cost %3d  %4d if all of it lands, every %d s: %.1f a second",
		kind,
		WeaponContract.Get("Designator").cost,
		all,
		AirstrikeRules.CooldownSeconds + seconds,
		all / (AirstrikeRules.CooldownSeconds + seconds)
	)
end
row("robot friend: %.1f a second", Figures.Helper())
row(
	"breaking a yellow spot of a %d kaiju takes %.0f damage: %.1f s with the blaster, and pays %d",
	Config.Round.KaijuHealthBase,
	Config.Round.KaijuHealthBase * WeakSpotContract.BreakFraction,
	Config.Round.KaijuHealthBase
		* WeakSpotContract.BreakFraction
		/ (Figures.Weapon("Blaster") * WeakSpotContract.DamageMultiplier),
	WeakSpotContract.BreakPoints
)

print("\n== THE KAIJU (a player who never misses; seconds to break each thing)")
local STAGES = {
	{ name = "young", grown = {} },
	{ name = "Smash", grown = { KaijuGrowth.Smash } },
	{
		name = "Smash+Power+Pulse",
		grown = { KaijuGrowth.Smash, KaijuGrowth.Power, KaijuGrowth.Pulse },
	},
} :: { { name: string, grown: { string } } }
row(
	"%-10s %-18s %6s | %5s %5s %5s | %5s %5s %5s | %5s %5s %5s | %17s %17s | %s",
	"",
	"",
	"health",
	"gun1",
	"gun2",
	"gun3",
	"tank",
	"siege",
	"ship",
	"b 6",
	"b 12",
	"b 30",
	"station 1/2/4/AI",
	"core 1/2/4/AI",
	"computer's core, 1 city"
)
for _, kind in KaijuRoster.Order do
	for _, stage in STAGES do
		local might = Figures.Might(kind, stage.grown, false)
		local gunShare = if #stage.grown == 0 then EconomyContract.YoungKaijuGunDamage else 1
		local function gun(tier: number): number
			return Figures.Gun("Cannon", tier).health / (might.turret * gunShare)
		end
		local function against(health: number, share: number, mine: Figures.Might): number
			return health / (mine.plain * share + mine.other * CoreShield.OtherShare(share))
		end
		local function each(health: number): string
			return string.format(
				"%.0f/%.0f/%.0f/%.0f",
				against(health, CoreShield.DamageShare(1, 1), might),
				against(health, CoreShield.DamageShare(2, 2), might),
				against(health, CoreShield.DamageShare(4, 4), might),
				against(health, CoreShield.DamageShare(0, 3), might)
			)
		end
		row(
			"%-10s %-18s %6.0f | %5.1f %5.1f %5.1f | %5.1f %5.1f %5.1f | %5.1f %5.1f %5.1f | %17s %17s | %.0f",
			kind.id,
			stage.name,
			Figures.KaijuHealth(kind, 1, 1),
			gun(1),
			gun(2),
			gun(3),
			Figures.Unit("Tank", 1).health / might.vehicle,
			Figures.Unit("SiegeTank", 3).health / might.vehicle,
			2 * Config.Combat.FlierBeamRestSeconds,
			6 / (might.plain + might.other),
			12 / (might.plain + might.other),
			30 / (might.plain + might.other),
			each(90),
			each(170),
			against(170, CoreShield.DamageShare(1, 1), Figures.Might(kind, stage.grown, true))
		)
	end
end
print("(a young kaiju cannot hurt a city at all; its row shows what it could do otherwise)")

print(
	"\n== HOW LONG A BRONTIDE LASTS STANDING IN A CITY (seconds, effective fire; heals none of it)"
)
-- What a city has by then: guns by tier, crews, and people shooting.
local CITIES = {
	{ minute = 2, guns = { 5, 0, 0 }, tanks = 1 },
	{ minute = 5, guns = { 4, 4, 0 }, tanks = 2 },
	{ minute = 8, guns = { 2, 5, 3 }, tanks = 3 },
	{ minute = 11, guns = { 2, 2, 7 }, tanks = 4 },
	{ minute = 14, guns = { 2, 0, 11 }, tanks = 4 },
}
local brontide = KaijuRoster.Get("brontide")
local function fire(guns: { number }, tanks: number, people: number): number
	local sum = Figures.Jets()
	for tier, count in guns do
		local each = 0
		for _, kind in TurretDefinitions.Kinds do
			local gun = Figures.Gun(kind, tier)
			each += gun.typical * gun.sight / #TurretDefinitions.Kinds
		end
		sum += each * count
	end
	sum += tanks * Figures.Unit("Tank", 1).crew * Figures.Habits.CrewUptime
	return sum + people * Figures.Weapon("Blaster") * 0.6 * 1.3
end
for _, city in CITIES do
	local text = {} :: { string }
	for _, people in { 1, 2, 4 } do
		local health = Figures.KaijuHealth(brontide, people, 1)
		table.insert(
			text,
			string.format(
				"%d commanders %3.0f s (%3.0f a second)",
				people,
				health / fire(city.guns, city.tanks, people),
				fire(city.guns, city.tanks, people)
			)
		)
	end
	local level = SoloTuning.First
	local computers = fire({ 2, 3, 0 }, if city.minute < 4 then 3 else 6, 0)
		* Config.Round.SoloAiDamageScale
		* SoloTuning.CityDamage(level)
		* SoloTuning.Mobilised(city.minute * 60)
	row(
		"minute %2d: %s | the computer's city %3.0f s (%3.0f a second)",
		city.minute,
		table.concat(text, "  "),
		Figures.KaijuHealth(brontide, Config.Round.SoloAiCityCount, 1) / computers,
		computers
	)
end
row(
	"left alone in the country it heals %.0f health a second",
	KaijuRest.Rate(true, 99, false) * Figures.KaijuHealth(brontide, 1, 1)
)

print("\n== INCOME")
local upkeep = (EconomyContract.UpkeepBasePoints + EconomyContract.UpkeepMaxBuildingBonus)
	* 60
	/ EconomyContract.UpkeepIntervalSeconds
local early, late =
	SupplyContract.Points * 60 / SupplyContract.MobilizationIntervalSeconds,
	SupplyContract.Points * 60 / SupplyContract.SiegeIntervalSeconds
row(
	"commander, a minute: %d for a whole city; crates %d while the city gets ready, %d after",
	upkeep,
	early,
	late
)
row(
	"once: %d to start with, %d for each of 3 guns taken, %d and %d for a wild place",
	EconomyContract.StartingDefenderPoints,
	EconomyContract.CaptureRewardPoints,
	WildRules.HolderPoints,
	WildRules.TeamPoints
)
local health = Figures.KaijuHealth(brontide, 1, 1)
row(
	"for hurting the kaiju: %.2f a point of damage, %.2f for a unit's crew. Bringing a Brontide from full to a fifth pays %d; a tier 3 cannon costs %d",
	EconomyContract.DamagePointMultiplier,
	UnitContract.DamagePointShare,
	health * 0.8 * EconomyContract.DamagePointMultiplier,
	Figures.Gun("Cannon", 3).cost
)
local minute = {} :: { string }
for _, city in CITIES do
	table.insert(
		minute,
		string.format(
			"minute %d: %d",
			city.minute,
			fire(city.guns, city.tanks, 1) * 60 * EconomyContract.DamagePointMultiplier
		)
	)
end
row("a minute of siege pays one commander about %s", table.concat(minute, ", "))
row(
	"eight guns of the top tier cost between %d and %d",
	8 * Figures.Gun("MachineGun", 3).cost,
	8 * Figures.Gun("Rocket", 3).cost
)
row(
	"kaiju: evolves at %s energy, with %d s of rest after each. A town holds about 290, a station %d, a gun %d, a vehicle %d; a call costs %d",
	table.concat(EconomyContract.EvolutionThresholds, ", "),
	EconomyContract.EvolutionRestSeconds,
	EconomyContract.BioEnergyReward.PowerStationDestroyed,
	EconomyContract.BioEnergyReward.TurretDestroyed,
	EconomyContract.BioEnergyReward.VehicleDestroyed,
	BroodContract.Cost
)

print("\n== ONE CALL OF ITS YOUNG (one commander)")
for _, kind in KaijuRoster.Order do
	for level = 0, 3 do
		local pack = Figures.Pack(kind.id, level, 1, 0)
		row(
			"%-10s %d: health %3.0f, bites a gun for %3.0f a second between them, pays %3d",
			kind.id,
			level,
			pack.health,
			pack.bites,
			pack.points
		)
	end
end
