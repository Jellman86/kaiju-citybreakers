--!strict

-- Every kaiju a player can choose. They share the same rig, controls and rules;
-- what differs is the body, the pace, the toughness and the special attack.
-- All multipliers are provisional and relative to Brontide.
export type Special = "Beam" | "Quake"
export type Kind = {
	id: string,
	name: string,
	title: string,
	summary: string,
	special: Special,
	specialLabel: string,
	accent: Color3,
	speed: number,
	chargeSpeed: number,
	health: number,
	smash: number,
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
	summary = "Quick, with a lightning beam that crosses a city.",
	special = "Beam" :: Special,
	specialLabel = "BEAM",
	accent = Color3.fromRGB(196, 124, 255),
	speed = 1,
	chargeSpeed = 1,
	health = 1,
	smash = 1,
})

local TECTON: Kind = table.freeze({
	id = "tecton",
	name = "Tecton",
	title = "Walking quarry",
	summary = "Slow and very tough. Its quake breaks a whole block.",
	special = "Quake" :: Special,
	specialLabel = "QUAKE",
	accent = Color3.fromRGB(255, 150, 56),
	speed = 0.86,
	chargeSpeed = 0.9,
	health = 1.18,
	smash = 1.25,
})

KaijuRoster.Order = table.freeze({ BRONTIDE, TECTON }) :: { Kind }

function KaijuRoster.Find(id: any): Kind?
	for _, kind in KaijuRoster.Order do
		if kind.id == id then
			return kind
		end
	end
	return nil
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
