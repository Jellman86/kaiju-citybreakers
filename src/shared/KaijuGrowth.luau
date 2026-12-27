--!strict

-- What an evolved kaiju has grown. The server writes it on the body itself, so
-- everybody who draws an attack knows how big to draw it.
local KaijuGrowth = {}

KaijuGrowth.Attribute = "KaijuGrowths"

KaijuGrowth.Smash = "siege_shockwave"
KaijuGrowth.Power = "siege_overbeam"
KaijuGrowth.Arm = "siege_arm"
KaijuGrowth.Chain = "siege_chain"
KaijuGrowth.Temper = "siege_temper"
KaijuGrowth.Hide = "jug_mineral_hide"
KaijuGrowth.Core = "jug_core_feast"
KaijuGrowth.Wind = "jug_second_wind"
KaijuGrowth.Eater = "jug_big_eater"
KaijuGrowth.Leader = "jug_pack"
KaijuGrowth.Stride = "mob_stride"
KaijuGrowth.Pulse = "mob_aa_pulse"
KaijuGrowth.Meteor = "mob_meteor"
KaijuGrowth.Bulldozer = "mob_bulldozer"
KaijuGrowth.Quiet = "mob_quiet"

-- All of these numbers are provisional.
-- Seismic Smash: a crack that runs on from the fist, one burst after another.
KaijuGrowth.Crack = table.freeze({
	bursts = 4,
	step = 38,
	seconds = 0.1,
	radius = 32,
	-- Of a whole blow, and to how many buildings at each burst.
	share = 0.5,
	structures = 3,
})
-- Skybreaker Pulse: strikes whatever vehicle is nearest, by itself.
KaijuGrowth.PulseSeconds = 3.5
KaijuGrowth.PulseRange = 170
KaijuGrowth.PulseDamage = 45
-- Strong Arm: what anything thrown does, as so many times what it usually does.
KaijuGrowth.StrongArm = table.freeze({ splash = 1.9, damage = 1.8, structures = 7, wait = 0.5 })
-- Chain Reaction: a building that comes down goes off a moment later. What it brings down
-- with it goes off as well, and there it ends. None of that is food, or it would be an
-- evolution in itself.
KaijuGrowth.Blast = table.freeze({
	wait = 0.32,
	generations = 2,
	splash = 46,
	damage = 13,
	structures = 2,
	turretDamage = 60,
	vehicleDamage = 60,
	humanDamage = 25,
})
-- Core Feast: what each core it breaks adds to its whole health.
KaijuGrowth.CoreHealth = 800
-- Big Eater: of its whole health, for each building.
KaijuGrowth.EaterShare = 0.012
-- Second Wind: comes at this share of its health, once, and gives back this much.
KaijuGrowth.WindAt = 0.2
-- On the body, from the moment it has come (server time).
KaijuGrowth.WindAttribute = "SecondWindAt"
KaijuGrowth.WindHeal = 0.45
-- Meteor Stomp. A jump this high, as so many times the usual, and what it does coming
-- down from at least that far up. Jumping again at once is only a jump.
KaijuGrowth.JumpTimes = 2.3
KaijuGrowth.Stomp = table.freeze({
	from = 48,
	restSeconds = 4,
	splash = 58,
	damage = 24,
	structures = 6,
	turretDamage = 120,
	vehicleDamage = 100,
	humanDamage = 45,
})
-- Bulldozer: how much longer the charge lasts, how much harder it hits, and how many
-- things it takes to stop it.
KaijuGrowth.Bulldoze = table.freeze({ seconds = 2, damage = 2, structures = 9 })
-- Quiet Feet: how fast it is noticed, and how far it is heard.
KaijuGrowth.QuietShare = 0.5

-- Whose pieces it grows. There are two kinds for each branch, and a kaiju with two powers
-- of one branch wears both.
local PIECES: { [string]: { string } } = table.freeze({
	siege = { KaijuGrowth.Smash, KaijuGrowth.Power },
	jug = { KaijuGrowth.Hide, KaijuGrowth.Core },
	mob = { KaijuGrowth.Stride, KaijuGrowth.Pulse },
})
local FIRST: { [string]: string } = table.freeze({
	[KaijuGrowth.Chain] = KaijuGrowth.Power,
	[KaijuGrowth.Temper] = KaijuGrowth.Power,
	[KaijuGrowth.Wind] = KaijuGrowth.Core,
	[KaijuGrowth.Eater] = KaijuGrowth.Core,
})

-- `before` is everything it had grown until now, in order.
function KaijuGrowth.PiecesOf(id: string, before: { string }): string?
	local worn = {} :: { [string]: boolean }
	local list = table.clone(before)
	table.insert(list, id)
	local chosen: string? = nil
	for _, grown in list do
		local pair = PIECES[string.match(grown, "^%a+") or ""]
		if not pair then
			chosen = nil
			continue
		end
		local first = if table.find(pair, grown) then grown else FIRST[grown] or pair[1]
		chosen = if not worn[first]
			then first
			elseif not worn[pair[1]] then pair[1]
			elseif not worn[pair[2]] then pair[2]
			else nil
		if chosen then
			worn[chosen] = true
		end
	end
	return chosen
end

-- There is one kaiju, and it is asked for this many times a frame, so the last answer is
-- kept. Nobody may change what they are given.
local lastText = ""
local lastList: { string } = table.freeze({}) :: any
local none: { string } = lastList

function KaijuGrowth.Parse(list: any): { string }
	if type(list) ~= "string" or list == "" then
		return none
	elseif list ~= lastText then
		lastText, lastList = list, table.freeze(string.split(list, ","))
	end
	return lastList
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

-- How many times as long as usual its charge goes on.
function KaijuGrowth.ChargeTimes(character: Model?): number
	return if KaijuGrowth.Has(character, KaijuGrowth.Bulldozer)
		then KaijuGrowth.Bulldoze.seconds
		else 1
end

-- How much bigger its attacks are drawn, whatever it chose.
function KaijuGrowth.Size(character: Model?): number
	return 1 + 0.12 * KaijuGrowth.Level(character)
end

return table.freeze(KaijuGrowth)
