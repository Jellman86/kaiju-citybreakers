--!strict

-- The ways a battle can be won by the kaiju. Players vote for one in the lobby, next to
-- the map.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

export type Mode = {
	id: string,
	name: string,
	detail: string,
	accent: Color3,
}

local GameMode = {}

-- What a player has voted for in the coming round. Nothing until they press it.
GameMode.VoteAttribute = "ModeVote"
local IN_PLAY = "ModeInPlay"

-- A power station and then a core in every city.
local CORES: Mode = table.freeze({
	id = "cores",
	name = "Core Attack",
	detail = "Each city has one glowing core. Break them all to win.",
	accent = Color3.fromRGB(53, 225, 211),
})

-- No core and no shield: the whole city has to come down (CityRuin).
local RUIN: Mode = table.freeze({
	id = "ruin",
	name = "Total Destruction",
	detail = "No cores. The kaiju has to flatten whole cities!",
	accent = Color3.fromRGB(255, 122, 62),
})

GameMode.Order = table.freeze({ CORES, RUIN }) :: { Mode }
GameMode.Default = CORES

function GameMode.Find(id: any): Mode?
	for _, mode in GameMode.Order do
		if mode.id == id then
			return mode
		end
	end
	return nil
end

-- Falls back to the first, so an unknown id can never break a round.
function GameMode.Get(id: any): Mode
	return GameMode.Find(id) or CORES
end

-- What this round is played by, or the last one was.
function GameMode.InPlay(): Mode
	return GameMode.Get(ReplicatedStorage:GetAttribute(IN_PLAY))
end

-- Only the server says so.
function GameMode.SetInPlay(mode: Mode)
	ReplicatedStorage:SetAttribute(IN_PLAY, mode.id)
end

function GameMode.IsRuin(): boolean
	return GameMode.InPlay().id == RUIN.id
end

return table.freeze(GameMode)
