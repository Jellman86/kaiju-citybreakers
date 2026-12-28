--!strict

-- How long a commander who is taken down stays out of the fight. Each time in the
-- same round costs a little more, so rushing the kaiju over and over is a choice
-- with a price. Whoever is the only commander always waits the first time's: nobody else is
-- there to hold the city meanwhile. All of these are provisional.
local RespawnRules = {}

-- Server time at which the player comes back. Absent while they are in the fight.
RespawnRules.Attribute = "RespawnAt"
-- The city they come back in, when they picked one that is not their own.
RespawnRules.CityAttribute = "ReturnCity"
RespawnRules.FirstSeconds = 15
RespawnRules.ExtraSeconds = 5
RespawnRules.LongestSeconds = 30

-- `commanders` is how many people command in this round, whoever is down included.
function RespawnRules.Wait(timesDown: number, commanders: number): number
	if commanders <= 1 then
		return RespawnRules.FirstSeconds
	end
	return math.min(
		RespawnRules.LongestSeconds,
		RespawnRules.FirstSeconds + math.max(0, timesDown - 1) * RespawnRules.ExtraSeconds
	)
end

return table.freeze(RespawnRules)
