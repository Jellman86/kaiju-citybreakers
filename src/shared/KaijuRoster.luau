--!strict

-- Every kaiju a player can choose. They share the same rig, controls and rules;
-- what differs is the body, the pace, the toughness and the special attack.
-- All multipliers are provisional and relative to Brontide.
export type Special = "Beam" | "Barrage" | "Leap"
export type Power = "Clap" | "Quake" | "Whirlpool"
export type Kind = {
	id: string,
	name: string,
	-- Whose body it wears, by name, while it has none of its own.
	body: string?,
	title: string,
	summary: string,
	special: Special,
	specialLabel: string,
	power: Power,
	powerLabel: string,
	-- What its hatchlings are called together.
	broodLabel: string,
	-- Where on its map it wakes: a key of WorldPlan.Lairs.
	lair: string,
	accent: Color3,
	-- Its picture in the chooser.
	portrait: string,
	speed: number,
	chargeSpeed: number,
	health: number,
	smash: number,
	-- How much higher the camera sits, so that it sees over this one's back.
	cameraRise: number,
}

local KaijuRoster = {}

-- The model, inside the character, that holds the visible body.
KaijuRoster.ShellName = "KaijuVisual"
KaijuRoster.CharacterAttribute = "KaijuId"
-- What a player would like to be, and what they are this round.
KaijuRoster.ChoiceAttribute = "KaijuChoice"
KaijuRoster.ActiveAttribute = "ActiveKaijuId"

local BRONTIDE: Kind = table.freeze({
	id = "brontide",
	name = "Brontide",
	title = "Storm bull",
	summary = "Fast. Burns with a lightning beam and stuns with thunder.",
	special = "Beam" :: Special,
	specialLabel = "BEAM",
	power = "Clap" :: Power,
	powerLabel = "THUNDER",
	broodLabel = "STORM PACK",
	lair = "StormPeak",
	accent = Color3.fromRGB(196, 124, 255),
	portrait = "rbxassetid://71723431381047",
	speed = 1,
	chargeSpeed = 1,
	health = 1,
	smash = 1,
	cameraRise = 0,
})

local TECTON: Kind = table.freeze({
	id = "tecton",
	name = "Tecton",
	title = "Rock giant",
	summary = "Slow and tough. Hurls a storm of rocks and shakes whole blocks.",
	special = "Barrage" :: Special,
	specialLabel = "ROCKS",
	power = "Quake" :: Power,
	powerLabel = "QUAKE",
	broodLabel = "ROCK PACK",
	lair = "Quarry",
	accent = Color3.fromRGB(255, 150, 56),
	portrait = "rbxassetid://127112991074900",
	speed = 0.86,
	chargeSpeed = 0.9,
	health = 1.18,
	smash = 1.25,
	cameraRise = 0,
})

local MAELGRIM: Kind = table.freeze({
	id = "maelgrim",
	name = "Maelgrim",
	title = "Beast of the deep",
	summary = "Blasts with a freezing beam and drags whole squads into its whirlpool.",
	special = "Beam" :: Special,
	specialLabel = "BEAM",
	power = "Whirlpool" :: Power,
	powerLabel = "WHIRLPOOL",
	broodLabel = "REEF PACK",
	lair = "Rift",
	accent = Color3.fromRGB(96, 255, 230),
	portrait = "rbxassetid://131295317982182",
	speed = 0.94,
	chargeSpeed = 1,
	health = 1.08,
	smash = 1.08,
	cameraRise = 13,
})

-- Being tried out on the moon, in a borrowed body and under a working name.
local PERIGON: Kind = table.freeze({
	id = "perigon",
	name = "Perigon",
	body = "Brontide",
	title = "Moon stalker",
	summary = "Leaps right across the map and lands like a meteor.",
	special = "Leap" :: Special,
	specialLabel = "LEAP",
	power = "Quake" :: Power,
	powerLabel = "QUAKE",
	broodLabel = "MOON PACK",
	lair = "GreatCrater",
	accent = Color3.fromRGB(150, 214, 255),
	portrait = "rbxassetid://71723431381047",
	speed = 1.04,
	chargeSpeed = 1,
	health = 1,
	smash = 1,
	cameraRise = 0,
})

-- See the same line in WorldPlan.
local MOON_OPEN = false
KaijuRoster.Order = table.freeze(
	if MOON_OPEN then { BRONTIDE, TECTON, MAELGRIM, PERIGON } else { BRONTIDE, TECTON, MAELGRIM }
) :: { Kind }

function KaijuRoster.Find(id: any): Kind?
	for _, kind in KaijuRoster.Order do
		if kind.id == id then
			return kind
		end
	end
	return nil
end

-- The name its meshes and everything that grows on it are filed under.
function KaijuRoster.BodyName(kind: Kind): string
	return kind.body or kind.name
end

-- Falls back to the first kaiju, so an unknown id can never break a round.
function KaijuRoster.Get(id: any): Kind
	return KaijuRoster.Find(id) or BRONTIDE
end

function KaijuRoster.Of(character: Model?): Kind
	return KaijuRoster.Get(
		if character then character:GetAttribute(KaijuRoster.CharacterAttribute) else nil
	)
end

return table.freeze(KaijuRoster)
