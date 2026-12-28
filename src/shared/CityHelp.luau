--!strict

-- The fewer commanders there are against a person's kaiju, the more their cities look after
-- themselves: the factory line builds a unit for nothing when nobody has ordered one, and
-- crews put wrecked guns up again and mend the power station or the core. Commanders run out
-- of time to buy things long before they run out of points (docs/DECISIONS.md), so it is time
-- they are given. Plain numbers and sums; CityHelpService and FactoryService do the work.
-- Provisional: no person has played with any of it.
local CityHelp = {}

export type Help = {
	-- How long the line has to have stood idle before it starts on something by itself.
	UnitSeconds: number,
	-- Between two guns that the crews see to, and what share of its health a damaged one gets.
	GunSeconds: number,
	GunShare: number,
	-- Between two plates on the power station or the core, and what share of its health one is.
	PlateSeconds: number,
	PlateShare: number,
	-- Of what the power station and the core would otherwise feel of a blow (CoreShield).
	Armour: number,
	-- Parts in every supply crate: whoever opens one has a gun of their city made better by so
	-- many tiers, for nothing.
	CrateTiers: number,
	-- And the kaiju is tougher by this much: more, the more there are to face. Never less than
	-- 1: a city that fights back is what makes it even, not a softer kaiju.
	KaijuHealth: number,
}

local BY_COMMANDERS = table.freeze({
	table.freeze({
		-- A gun put up again much sooner than this would make breaking it feel pointless.
		UnitSeconds = 15,
		GunSeconds = 15,
		GunShare = 0.2,
		PlateSeconds = 5,
		PlateShare = 0.025,
		Armour = 0.68,
		CrateTiers = 1,
		KaijuHealth = 1.15,
	}),
	table.freeze({
		UnitSeconds = 50,
		GunSeconds = 45,
		GunShare = 0.25,
		PlateSeconds = 10,
		PlateShare = 0.02,
		Armour = 0.8,
		CrateTiers = 1,
		KaijuHealth = 1.2,
	}),
	table.freeze({
		UnitSeconds = 60,
		GunSeconds = 60,
		GunShare = 0.25,
		PlateSeconds = 15,
		PlateShare = 0.02,
		Armour = 0.85,
		CrateTiers = 1,
		KaijuHealth = 1.2,
	}),
	table.freeze({
		UnitSeconds = 90,
		GunSeconds = 90,
		GunShare = 0.25,
		PlateSeconds = 15,
		PlateShare = 0.02,
		Armour = 1,
		CrateTiers = 1,
		KaijuHealth = 1.35,
	}),
}) :: { Help }

-- Nothing against the computer's kaiju: SoloTuning and TeamTuning see to that one.
function CityHelp.For(commanders: number, isKaijuPlayed: boolean): Help?
	return if isKaijuPlayed then BY_COMMANDERS[commanders] else nil
end

-- The crews only lay a plate when nobody has hit the building for this long. A blow always
-- counts: what they mend is what a kaiju that was driven off left behind.
CityHelp.CalmSeconds = 6

-- On the player: what their city has just built them, and what its crews have just put right,
-- each with the server time of it.
CityHelp.SentAttribute = "CitySent"
CityHelp.MendedAttribute = "CityMended"
-- A unit of the same kind is not news again for this long.
CityHelp.SameNewsSeconds = 90

-- On ServerStorage, in Studio only. A number: help as for that many commanders, even against
-- the computer's kaiju. And true: every commander has their factory from the start.
CityHelp.Try = table.freeze({ Help = "ForceCityHelp", Factory = "ForceFactoryHeld" })

function CityHelp.Sent(unitId: string, at: number): string
	return `{unitId}|{at}`
end

function CityHelp.ReadSent(value: any): (string?, number)
	if type(value) ~= "string" then
		return nil, 0
	end
	local unitId, at = string.match(value, "^(%a+)|([%d%.]+)$")
	return unitId, tonumber(at) or 0
end

-- One place in the squad is always left for something the commander wants to buy.
function CityHelp.HasRoom(units: number, capacity: number): boolean
	return units < capacity - 1
end

return table.freeze(CityHelp)
