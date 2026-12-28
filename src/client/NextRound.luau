--!strict

-- What the next round will be, for the card in the lobby and the one after a round. The
-- server works it out the same way when it draws (TwistService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local RunRules = require(ReplicatedStorage.Shared.RunRules)

local player = Players.LocalPlayer

local NextRound = {}

-- If it starts with whoever has asked for it by now, and this player.
function NextRound.Kind(): RunRules.Kind
	if ReplicatedStorage:GetAttribute(RoundTwist.OffAttribute) == true then
		return "WarmUp"
	end
	local count, veterans = 0, 0
	for _, other in Players:GetPlayers() do
		if other == player or LobbyContract.IsQueued(other) then
			count += 1
			if other:GetAttribute(RunRules.VeteranAttribute) == true then
				veterans += 1
			end
		end
	end
	local marks = player:GetAttribute(RunRules.MarksAttribute)
	return RunRules.KindFor(if type(marks) == "string" then #marks else 0, count, veterans)
end

return table.freeze(NextRound)
