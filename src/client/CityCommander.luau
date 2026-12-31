--!strict

-- Who commands a city now: whoever started there or has moved in since, or nobody, and then the
-- computer does.
local Players = game:GetService("Players")

local PlayerRole = require(game:GetService("ReplicatedStorage").Shared.PlayerRole)

local CityCommander = {}

function CityCommander.Of(cityId: string): Player?
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) and player:GetAttribute("AssignedCityId") == cityId then
			return player
		end
	end
	return nil
end

return table.freeze(CityCommander)
