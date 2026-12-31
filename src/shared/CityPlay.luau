--!strict

-- Which cities are in this round, and which of those have fallen, for both sides to ask. Only
-- the server says so (CityCoreService).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type State = "Standing" | "Fallen"

local CityPlay = {}

local PREFIX = "CityPlay_"

-- Nil for a city that this round is not about.
function CityPlay.Get(cityId: string): State?
	local state = ReplicatedStorage:GetAttribute(PREFIX .. cityId)
	return if state == "Standing" or state == "Fallen" then state else nil
end

function CityPlay.Set(cityId: string, state: State?)
	if ReplicatedStorage:GetAttribute(PREFIX .. cityId) ~= state then
		ReplicatedStorage:SetAttribute(PREFIX .. cityId, state)
	end
end

-- Why a commander cannot build in this city, or nil. In any other one they can, whoever's it is.
function CityPlay.BuildProblem(cityId: string?): string?
	local state = if cityId then CityPlay.Get(cityId) else nil
	if not cityId then
		return "ONLY IN A CITY"
	elseif state == "Fallen" then
		return "THIS CITY HAS FALLEN"
	end
	return if state then nil else "THE KAIJU IS NOT AFTER THIS CITY"
end

return table.freeze(CityPlay)
