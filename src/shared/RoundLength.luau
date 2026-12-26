--!strict

-- How long a round may last. Every city in play is another walk, another power
-- station and another core, or a great deal more to flatten.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityRuin = require(ReplicatedStorage.Shared.CityRuin)
local Config = require(ReplicatedStorage.Shared.Config)
local GameMode = require(ReplicatedStorage.Shared.GameMode)

local RoundLength = {}

function RoundLength.For(cities: number): number
	local each = Config.Round.SecondsPerCity
		+ (if GameMode.IsRuin() then CityRuin.SecondsPerCity else 0)
	return Config.Round.ActiveSeconds + each * math.max(0, cities)
end

-- How long everybody looks at how it ended. A whole city takes a while to come down, and
-- it is the best thing there is to see.
function RoundLength.Finale(winnerTeam: string?): number
	return if winnerTeam == "Kaiju" and GameMode.IsRuin()
		then CityRuin.FallDelay + CityRuin.FallSeconds + 1.5
		else Config.Round.FinaleSeconds
end

return table.freeze(RoundLength)
