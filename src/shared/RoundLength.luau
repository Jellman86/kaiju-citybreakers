--!strict

-- How long a round may last. Every city in play is another walk, another power
-- station and another core.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local RoundLength = {}

function RoundLength.For(cities: number): number
	return Config.Round.ActiveSeconds + Config.Round.SecondsPerCity * math.max(0, cities)
end

return table.freeze(RoundLength)
