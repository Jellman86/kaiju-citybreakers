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

WeaponContract.Order = table.freeze({ BLASTER, LONGSHOT, LAUNCHER, DESIGNATOR }) :: { Definition }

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
