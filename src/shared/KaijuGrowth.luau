--!strict

-- What an evolved kaiju has grown. The server writes it on the body itself, so
-- everybody who draws an attack knows how big to draw it.
local KaijuGrowth = {}

KaijuGrowth.Attribute = "KaijuGrowths"

KaijuGrowth.Smash = "siege_shockwave"
KaijuGrowth.Power = "siege_overbeam"
KaijuGrowth.Hide = "jug_mineral_hide"
KaijuGrowth.Core = "jug_core_feast"
KaijuGrowth.Stride = "mob_stride"
KaijuGrowth.Pulse = "mob_aa_pulse"

-- Seismic Smash: how far past the fist the ground carries the blow.
KaijuGrowth.ShockRadius = 58
KaijuGrowth.ShockShare = 0.5
KaijuGrowth.ShockStructures = 5
-- Skybreaker Pulse: strikes whatever vehicle is nearest, by itself.
KaijuGrowth.PulseSeconds = 3.5
KaijuGrowth.PulseRange = 170
KaijuGrowth.PulseDamage = 45

function KaijuGrowth.Parse(list: any): { string }
	return if type(list) == "string" and list ~= "" then string.split(list, ",") else {}
end

function KaijuGrowth.List(character: Model?): { string }
	return KaijuGrowth.Parse(
		if character then character:GetAttribute(KaijuGrowth.Attribute) else nil
	)
end

function KaijuGrowth.Has(character: Model?, id: string): boolean
	return table.find(KaijuGrowth.List(character), id) ~= nil
end

function KaijuGrowth.Level(character: Model?): number
	return #KaijuGrowth.List(character)
end

-- How much bigger its attacks are drawn, whatever it chose.
function KaijuGrowth.Size(character: Model?): number
	return 1 + 0.12 * KaijuGrowth.Level(character)
end

return table.freeze(KaijuGrowth)
