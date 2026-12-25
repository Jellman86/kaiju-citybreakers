--!strict

-- How long a commander who is taken down stays out of the fight. Each time in the
-- same round costs a little more, so rushing the kaiju over and over is a choice
-- with a price. All of these are provisional.
local RespawnRules = {}

-- Server time at which the player comes back. Absent while they are in the fight.
RespawnRules.Attribute = "RespawnAt"
-- The city they come back in, when they picked one that is not their own.
RespawnRules.CityAttribute = "ReturnCity"
RespawnRules.FirstSeconds = 15
RespawnRules.ExtraSeconds = 5
RespawnRules.LongestSeconds = 30

function RespawnRules.Wait(timesDown: number): number
	return math.min(
		RespawnRules.LongestSeconds,
		RespawnRules.FirstSeconds + math.max(0, timesDown - 1) * RespawnRules.ExtraSeconds
	)
end

return table.freeze(RespawnRules)
