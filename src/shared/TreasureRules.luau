--!strict

-- The places where something waits for whoever is first (WorldPlan.TreasuresOf): two on
-- each map, one prize in each, once a round. Nothing here can be had in any other way,
-- which is the whole reason to go. That it is reason enough is a hypothesis, and every
-- number is provisional (docs/DECISIONS.md says how both are to be measured).
local TreasureRules = {}

-- One folder in ReplicatedStorage, with a child for each place, says it all.
TreasureRules.FolderName = "Treasures"
TreasureRules.Attribute = table.freeze({
	-- Whether something is waiting there now.
	Open = "Open",
	-- How far each side is with it, 0 to 1.
	Kaiju = "KaijuShare",
	Commanders = "CommanderShare",
	-- Commanders are in the ring, but the kaiju is too close for them to get on.
	Contested = "Contested",
	-- Who had it, once it has gone: a side, and the player if there was one.
	TakenBy = "TakenBy",
	TakenByUser = "TakenByUser",
})

export type Side = "Kaiju" | "Commander"

TreasureRules.KaijuRadius = 60
TreasureRules.KaijuSeconds = 5
TreasureRules.CommanderRadius = 40
TreasureRules.CommanderSeconds = 6
-- How far above the ground still counts as being there.
TreasureRules.CommanderCeiling = 26
-- A kaiju this near stops commanders getting anywhere with it.
TreasureRules.ContestRadius = 100
-- Left alone, what was done comes undone at this share of the speed.
TreasureRules.Fade = 0.5
-- The computer's kaiju lets people have the first go at them.
TreasureRules.ComputerFromSeconds = 150

-- What a commander gets at each: a weapon (WeaponContract) or a helper.
-- What a kaiju gets: a power, or a giant for its pack.
export type Power = "FireFists" | "StoneSkin" | "StarHeart"
export type Helper = "HelperGuardian" | "HelperRay" | "HelperPod"
export type Prizes = { weapon: string?, helper: Helper?, power: Power? }
local PRIZES: { [string]: Prizes } = table.freeze({
	CrashedPlane = { weapon = "Railgun", power = "FireFists" :: Power },
	SunkenTemple = { weapon = "Trident", power = "StoneSkin" :: Power },
	AlienWreck = { weapon = "RayGun", power = "StarHeart" :: Power },
	OldGuardian = { helper = "HelperGuardian" :: Helper },
	GiantBones = { helper = "HelperRay" :: Helper },
	AlienNest = { helper = "HelperPod" :: Helper },
})

function TreasureRules.PrizesOf(placeId: string): Prizes
	return PRIZES[placeId] or {}
end

-- On the kaiju's body.
TreasureRules.PowerAttribute = "TreasurePower"
-- Fire Fists: every smash that lands sets off a blast (CombatService:Blast), but no more
-- often than this.
TreasureRules.FireFistSeconds = 1.1
-- Stone Skin: how much of any harm still gets through.
TreasureRules.StoneSkinShare = 0.7
-- Star Heart: what its special attack does, as so many times the usual.
TreasureRules.StarHeartTimes = 1.4

function TreasureRules.Has(character: Instance?, power: Power): boolean
	return character ~= nil and character:GetAttribute(TreasureRules.PowerAttribute) == power
end

-- On whoever has a helper: which, and where it shot last.
TreasureRules.HelperAttribute = "Helper"
TreasureRules.HelperShotAttribute = "HelperShotAt"
-- They have names, which are the same in every language.
TreasureRules.HelperNames = table.freeze({
	HelperGuardian = "RUSTY",
	HelperRay = "PEARL",
	HelperPod = "BLIP",
}) :: { [string]: string }
-- About half of what a blaster does, but it never stops and never misses.
TreasureRules.HelperSeconds = 0.9
TreasureRules.HelperReach = 230
TreasureRules.HelperKaijuDamage = 6
TreasureRules.HelperPackDamage = 12
-- Where it hangs, seen from whoever it belongs to.
TreasureRules.HelperOffset = Vector3.new(-6.5, 4.5, 1)

-- How far on a side is after `dt` more seconds.
function TreasureRules.Advance(
	share: number,
	isInside: boolean,
	contested: boolean,
	seconds: number,
	dt: number
): number
	if isInside and contested then
		return share
	end
	local rate = if isInside then 1 else -TreasureRules.Fade
	return math.clamp(share + rate * dt / seconds, 0, 1)
end

return table.freeze(TreasureRules)
