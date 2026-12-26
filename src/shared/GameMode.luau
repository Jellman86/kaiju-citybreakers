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

-- What a player has voted for.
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

-- Falls back to the first, so an unknown id can never break a round.
function GameMode.Get(id: any): Mode
	for _, mode in GameMode.Order do
		if mode.id == id then
			return mode
		end
	end
	return CORES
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

-- The one with the most votes. `pick` breaks a tie: given how many are level, it says
-- which.
function GameMode.Winner(votes: { any }, pick: (count: number) -> number): Mode
	local counts = {} :: { [string]: number }
	local most = 0
	for _, id in votes do
		local mode = GameMode.Get(id)
		counts[mode.id] = (counts[mode.id] or 0) + 1
		most = math.max(most, counts[mode.id])
	end
	local level = {} :: { Mode }
	for _, mode in GameMode.Order do
		if most > 0 and counts[mode.id] == most then
			table.insert(level, mode)
		end
	end
	return if #level > 0 then level[math.clamp(pick(#level), 1, #level)] else CORES
end

return table.freeze(GameMode)
