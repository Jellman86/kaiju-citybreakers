--!strict

-- What a commander can carry. Everyone starts with the blaster; the others are
-- bought at the factory and kept for the round. They are meant as choices rather
-- than upgrades: each does about the same damage over time in a different way.
-- All numbers are provisional.
export type Kind = "Hitscan" | "Rocket" | "Laser"
export type Definition = {
	id: string,
	label: string,
	-- On a touch button, where space is short.
	short: string,
	role: string,
	cost: number,
	kind: Kind,
	cooldown: number,
	damage: number,
	range: number,
	color: Color3,
	-- Not for sale: it waits somewhere for whoever is first (TreasureRules).
	isTreasure: boolean?,
	-- Its shot goes on through whatever stands in the way.
	pierces: boolean?,
	-- To how many more of a pack it jumps, how far each time, and how much of it is left.
	chain: { count: number, reach: number, share: number }?,
	-- Every hit holds the kaiju up a little.
	slows: boolean?,
}

local WeaponContract = {}

WeaponContract.EquippedAttribute = "CommanderWeapon"
WeaponContract.OwnedPrefix = "OwnsWeapon"
WeaponContract.Default = "Blaster"
WeaponContract.RocketSplash = 15
-- Against hatchlings and the rogue robot; the kaiju takes `damage`.
WeaponContract.RocketUnitDamage = 70

local BLASTER: Definition = table.freeze({
	id = "Blaster",
	label = "Blaster",
	short = "BLASTER",
	role = "Fast and steady. Hold to keep firing.",
	cost = 0,
	kind = "Hitscan" :: Kind,
	cooldown = 0.35,
	damage = 6,
	range = 320,
	color = Color3.fromRGB(86, 190, 255),
})
local LONGSHOT: Definition = table.freeze({
	id = "Longshot",
	label = "Longshot rifle",
	short = "RIFLE",
	role = "One heavy shot from far away. Great on yellow spots.",
	cost = 80,
	kind = "Hitscan" :: Kind,
	cooldown = 1.5,
	damage = 25,
	range = 760,
	color = Color3.fromRGB(255, 226, 120),
})
local LAUNCHER: Definition = table.freeze({
	id = "Launcher",
	label = "Rocket launcher",
	short = "ROCKETS",
	role = "Follows your sights. Great against a kaiju's pack.",
	cost = 120,
	kind = "Rocket" :: Kind,
	cooldown = 2.4,
	damage = 38,
	range = 520,
	color = Color3.fromRGB(255, 150, 70),
})

-- Harmless itself: it is what it calls in that hurts. See AirstrikeRules.
local DESIGNATOR: Definition = table.freeze({
	id = "Designator",
	label = "Laser pointer",
	short = "LASER",
	role = "Hold it on the kaiju to call in a big strike.",
	cost = 160,
	kind = "Laser" :: Kind,
	-- How often it says where it is pointing.
	cooldown = 0.2,
	damage = 0,
	range = 900,
	color = Color3.fromRGB(255, 64, 92),
})

-- One on each map. There is no other like it in the round, so each may well be better
-- than anything in the shop: about half as much again as the rifle or the rockets.
local RAILGUN: Definition = table.freeze({
	id = "Railgun",
	label = "Rail gun",
	short = "RAIL GUN",
	role = "Shoots straight through buildings.",
	cost = 0,
	kind = "Hitscan" :: Kind,
	cooldown = 1.7,
	damage = 44,
	range = 1100,
	color = Color3.fromRGB(150, 220, 255),
	isTreasure = true,
	pierces = true,
})
local TRIDENT: Definition = table.freeze({
	id = "Trident",
	label = "Storm trident",
	short = "TRIDENT",
	role = "Lightning that jumps from one monster to the next.",
	cost = 0,
	kind = "Hitscan" :: Kind,
	cooldown = 0.7,
	damage = 17,
	range = 460,
	color = Color3.fromRGB(96, 255, 206),
	isTreasure = true,
	chain = table.freeze({ count = 3, reach = 70, share = 0.7 }),
})
local RAY_GUN: Definition = table.freeze({
	id = "RayGun",
	label = "Alien ray gun",
	short = "RAY GUN",
	role = "Fires very fast. Every hit slows the kaiju down.",
	cost = 0,
	kind = "Hitscan" :: Kind,
	cooldown = 0.24,
	damage = 6,
	range = 420,
	color = Color3.fromRGB(178, 110, 255),
	isTreasure = true,
	slows = true,
})

WeaponContract.Order = table.freeze({
	BLASTER,
	LONGSHOT,
	LAUNCHER,
	DESIGNATOR,
	RAILGUN,
	TRIDENT,
	RAY_GUN,
}) :: { Definition }

function WeaponContract.Get(id: any): Definition?
	for _, weapon in WeaponContract.Order do
		if weapon.id == id then
			return weapon
		end
	end
	return nil
end

function WeaponContract.Owns(player: Player, id: string): boolean
	return id == WeaponContract.Default
		or player:GetAttribute(WeaponContract.OwnedPrefix .. id) == true
end

function WeaponContract.Equipped(player: Player): Definition
	local weapon = WeaponContract.Get(player:GetAttribute(WeaponContract.EquippedAttribute))
	return if weapon and WeaponContract.Owns(player, weapon.id) then weapon else BLASTER
end

-- The next one this player owns, for a single "change weapon" button.
function WeaponContract.Next(player: Player): Definition
	local current = WeaponContract.Equipped(player)
	local index = table.find(WeaponContract.Order, current) or 1
	for offset = 1, #WeaponContract.Order do
		local candidate = WeaponContract.Order[(index - 1 + offset) % #WeaponContract.Order + 1]
		if WeaponContract.Owns(player, candidate.id) then
			return candidate
		end
	end
	return current
end

return table.freeze(WeaponContract)
