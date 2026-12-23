--!strict

-- Who is actually looking at the game. A phone or iPad can be connected for a long
-- while before that: loading, watching the video some players see first, then
-- behind the title card. Nobody is given a part in a round until they can see it.
local Players = game:GetService("Players")

-- A player whose title card never reports back is counted in after this long.
local PATIENCE_SECONDS = 25

local PlayerReadiness = {}

local settled = {} :: { [Player]: boolean }
local connectedAt = {} :: { [Player]: number }

-- The client says its title card has gone. It can only make itself wait longer.
function PlayerReadiness.MarkSettled(player: Player)
	if player.Parent == Players then
		settled[player] = true
	end
end

function PlayerReadiness.IsReady(player: Player): boolean
	if player.Parent ~= Players or player.Presence ~= Enum.PlayerPresence.Connected then
		return false
	end
	if settled[player] then
		return true
	end
	local since = connectedAt[player]
	if not since then
		connectedAt[player] = os.clock()
		return false
	end
	return os.clock() - since >= PATIENCE_SECONDS
end

function PlayerReadiness.GetReady(): { Player }
	local ready = {} :: { Player }
	for _, player in Players:GetPlayers() do
		if PlayerReadiness.IsReady(player) then
			table.insert(ready, player)
		end
	end
	return ready
end

function PlayerReadiness.Forget(player: Player)
	settled[player] = nil
	connectedAt[player] = nil
end

return table.freeze(PlayerReadiness)
