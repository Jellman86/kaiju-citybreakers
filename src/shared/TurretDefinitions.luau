--!strict

-- What each gun is at each of its three tiers. An upgrade is a new weapon, not a
-- tougher copy of the old one, so every number is written out. All provisional.
--
-- The four kinds have different jobs:
--   MachineGun  steady at a middling range; at its top tier it bursts among packs.
--   Minigun     the most damage of all, but only up close, and it has to spin up. It
--               goes for the kaiju's pack before the kaiju.
--   Cannon      artillery: slow shells that burst wide, from further off each tier.
--   Rocket      missiles that chase; at its top tier they come down from above. They go
--               for whatever flies before the kaiju.

export type Profile = {
	Id: string,
	Tier: number,
	-- What players call it.
	Name: string,
	Effect: string,
	AttackKind: string,
	FireIntervalSeconds: number,
	-- How long it takes to get a target in its sights, or its barrels turning.
	TargetLockSeconds: number,
	Range: number,
	-- Damage is for one shot, whatever it is made up of. Against the kaiju every tier does
	-- about 1.8 times what the one below it does each second: 20, 37 and 65, and the minigun
	-- a third more. The top of a gun is what a kaiju has to be afraid of, not the number of
	-- small ones (docs/DECISIONS.md).
	HumanDamage: number,
	KaijuDamage: number,
	-- What it does to robots and hatchlings, where that differs.
	UnitDamage: number?,
	-- What it does to a kaiju's young when it aims itself. They are small and quick, so
	-- most of a burst goes past them.
	PackDamage: number?,
	ProjectileSpeed: number,
	ProjectileLifetimeSeconds: number,
	ImpactRadius: number,
	-- How many bullets are drawn, or missiles are launched, for one shot.
	Rounds: number,
	-- Whether it stands still and fires at the sky.
	Upright: boolean?,
	-- What it shoots at before anything else, left to itself.
	First: ("Pack" | "Fliers")?,
}

local PROFILES: { [string]: { Profile } } = {
	MachineGun = {
		{
			Id = "MachineGun",
			Tier = 1,
			Name = "Machine gun",
			Effect = "Bullet",
			AttackKind = "Hitscan",
			FireIntervalSeconds = 0.4,
			TargetLockSeconds = 0.45,
			Range = 270,
			HumanDamage = 4,
			KaijuDamage = 8.5,
			UnitDamage = 12,
			ProjectileSpeed = 0,
			ProjectileLifetimeSeconds = 0,
			ImpactRadius = 0,
			Rounds = 1,
		},
		{
			Id = "MachineGun",
			Tier = 2,
			Name = "Twin guns",
			Effect = "Bullet",
			AttackKind = "Hitscan",
			FireIntervalSeconds = 0.4,
			TargetLockSeconds = 0.45,
			Range = 300,
			HumanDamage = 6,
			KaijuDamage = 15,
			UnitDamage = 21,
			ProjectileSpeed = 0,
			ProjectileLifetimeSeconds = 0,
			ImpactRadius = 0,
			Rounds = 2,
		},
		{
			Id = "MachineGun",
			Tier = 3,
			Name = "Flak guns",
			Effect = "Flak",
			AttackKind = "Hitscan",
			FireIntervalSeconds = 0.5,
			TargetLockSeconds = 0.45,
			Range = 330,
			HumanDamage = 8,
			KaijuDamage = 31,
			UnitDamage = 45,
			ProjectileSpeed = 0,
			ProjectileLifetimeSeconds = 0,
			-- Its shells go off beside whatever they reach.
			ImpactRadius = 18,
			Rounds = 4,
		},
	},
	Minigun = {
		{
			Id = "Minigun",
			Tier = 1,
			Name = "Minigun",
			Effect = "Minigun",
			AttackKind = "Hitscan",
			FireIntervalSeconds = 0.25,
			TargetLockSeconds = 0.8,
			Range = 210,
			HumanDamage = 2,
			KaijuDamage = 6.5,
			UnitDamage = 9,
			PackDamage = 4,
			ProjectileSpeed = 0,
			ProjectileLifetimeSeconds = 0,
			ImpactRadius = 0,
			Rounds = 3,
			First = "Pack",
		},
		{
			Id = "Minigun",
			Tier = 2,
			Name = "Twin miniguns",
			Effect = "Minigun",
			AttackKind = "Hitscan",
			FireIntervalSeconds = 0.25,
			TargetLockSeconds = 0.8,
			Range = 220,
			HumanDamage = 3,
			KaijuDamage = 12,
			UnitDamage = 16,
			PackDamage = 6,
			ProjectileSpeed = 0,
			ProjectileLifetimeSeconds = 0,
			ImpactRadius = 0,
			Rounds = 6,
			First = "Pack",
		},
		{
			Id = "Minigun",
			Tier = 3,
			Name = "Storm guns",
			Effect = "Minigun",
			AttackKind = "Hitscan",
			FireIntervalSeconds = 0.25,
			TargetLockSeconds = 0.9,
			Range = 235,
			HumanDamage = 5,
			KaijuDamage = 22,
			UnitDamage = 28,
			PackDamage = 8,
			ProjectileSpeed = 0,
			ProjectileLifetimeSeconds = 0,
			ImpactRadius = 0,
			Rounds = 10,
			First = "Pack",
		},
	},
	Cannon = {
		{
			Id = "Cannon",
			Tier = 1,
			Name = "Cannon",
			Effect = "CannonShell",
			AttackKind = "Projectile",
			-- One big shell at a time, lobbed over the roofs, that bursts over an area.
			FireIntervalSeconds = 2.2,
			TargetLockSeconds = 0.75,
			Range = 350,
			HumanDamage = 24,
			KaijuDamage = 46,
			UnitDamage = 48,
			-- Over the ground; ShellArc adds the climb.
			ProjectileSpeed = 175,
			ProjectileLifetimeSeconds = 4.5,
			ImpactRadius = 26,
			Rounds = 1,
		},
		{
			Id = "Cannon",
			Tier = 2,
			Name = "Long cannon",
			Effect = "CannonShell",
			AttackKind = "Projectile",
			FireIntervalSeconds = 2.6,
			TargetLockSeconds = 0.75,
			Range = 460,
			HumanDamage = 32,
			KaijuDamage = 96,
			UnitDamage = 80,
			ProjectileSpeed = 235,
			ProjectileLifetimeSeconds = 4.5,
			ImpactRadius = 30,
			Rounds = 1,
		},
		{
			Id = "Cannon",
			Tier = 3,
			Name = "Auto cannon",
			Effect = "CannonShell",
			AttackKind = "Projectile",
			FireIntervalSeconds = 0.9,
			TargetLockSeconds = 0.6,
			Range = 620,
			HumanDamage = 24,
			KaijuDamage = 56,
			UnitDamage = 48,
			ProjectileSpeed = 330,
			ProjectileLifetimeSeconds = 4.5,
			ImpactRadius = 20,
			Rounds = 1,
		},
	},
	Rocket = {
		{
			Id = "Rocket",
			Tier = 1,
			Name = "Rockets",
			Effect = "Rocket",
			AttackKind = "Projectile",
			FireIntervalSeconds = 2.4,
			TargetLockSeconds = 1.1,
			Range = 420,
			HumanDamage = 30,
			KaijuDamage = 52,
			UnitDamage = 75,
			-- Missiles make their own speed; this is what the aim is led by.
			ProjectileSpeed = 150,
			ProjectileLifetimeSeconds = 4,
			ImpactRadius = 20,
			Rounds = 2,
			First = "Fliers",
		},
		{
			Id = "Rocket",
			Tier = 2,
			Name = "Rocket rack",
			Effect = "Rocket",
			AttackKind = "Projectile",
			FireIntervalSeconds = 3.2,
			TargetLockSeconds = 1.1,
			Range = 460,
			HumanDamage = 60,
			KaijuDamage = 120,
			UnitDamage = 172,
			ProjectileSpeed = 150,
			ProjectileLifetimeSeconds = 4,
			ImpactRadius = 20,
			Rounds = 4,
			First = "Fliers",
		},
		{
			Id = "Rocket",
			Tier = 3,
			Name = "Missile silo",
			Effect = "Rocket",
			AttackKind = "Projectile",
			FireIntervalSeconds = 4.6,
			TargetLockSeconds = 1.1,
			-- The furthest of any gun, and it fires over the roofs.
			Range = 780,
			HumanDamage = 120,
			KaijuDamage = 300,
			UnitDamage = 414,
			ProjectileSpeed = 150,
			ProjectileLifetimeSeconds = 4,
			ImpactRadius = 20,
			Rounds = 6,
			First = "Fliers",
			Upright = true,
		},
	},
}

local TurretDefinitions = {}

TurretDefinitions.MaxTier = 3
TurretDefinitions.Kinds = table.freeze({ "MachineGun", "Minigun", "Cannon", "Rocket" })

-- Without a tier, the gun as it is first built.
function TurretDefinitions.Get(archetype: any, tier: any): Profile?
	local tiers = if type(archetype) == "string" then PROFILES[archetype] else nil
	if not tiers then
		return nil
	end
	local index = if type(tier) == "number" then math.floor(tier) else 1
	return tiers[math.clamp(index, 1, #tiers)]
end

-- What it does to a kaiju each second, if everything lands.
function TurretDefinitions.DamagePerSecond(profile: Profile): number
	return profile.KaijuDamage / profile.FireIntervalSeconds
end

return table.freeze(TurretDefinitions)
