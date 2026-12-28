--!strict

-- Who is in line for the next game. Two things have to be true of them. They can see
-- it: a phone or iPad can be connected for a long while before that, loading, watching
-- the video some players see first, then behind the title card. And they have asked to
-- play: anybody else is welcome to stay in the lobby and watch.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local GoOn = require(ReplicatedStorage.Shared.GoOn)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)

-- A player whose title card never reports back is counted in after this long.
local PATIENCE_SECONDS = 25

local PlayerReadiness = {}

local settled = {} :: { [Player]: boolean }
local connectedAt = {} :: { [Player]: number }
local reading = {} :: { [Player]: boolean }
-- Who has put the card of the last round away.
local done = {} :: { [Player]: boolean }
-- Who has done anything at all in the round that is on.
local awake = {} :: { [Player]: boolean }

-- The client says its title card has gone. It can only make itself wait longer.
function PlayerReadiness.MarkSettled(player: Player)
	if player.Parent == Players then
		settled[player] = true
	end
end

function PlayerReadiness.IsSettled(player: Player): boolean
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

function PlayerReadiness.SetQueued(player: Player, queued: boolean)
	if player.Parent == Players then
		player:SetAttribute(LobbyContract.Attribute.Queued, queued)
		-- That has been answered now.
		player:SetAttribute(GoOn.Attribute, nil)
	end
end

function PlayerReadiness.IsReady(player: Player): boolean
	return LobbyContract.IsQueued(player) and PlayerReadiness.IsSettled(player)
end

function PlayerReadiness.SetChoosing(player: Player, choosing: boolean)
	if player.Parent == Players then
		player:SetAttribute(LobbyContract.Attribute.Choosing, choosing)
	end
end

function PlayerReadiness.SetReading(player: Player, isReading: boolean)
	reading[player] = if isReading and player.Parent == Players then true else nil
end

-- In the middle of the chooser or of how to play.
function PlayerReadiness.IsBusy(player: Player): boolean
	return reading[player] == true or player:GetAttribute(LobbyContract.Attribute.Choosing) == true
end

function PlayerReadiness.IsEverybodyReady(): boolean
	for _, player in Players:GetPlayers() do
		if not PlayerReadiness.IsReady(player) then
			return false
		end
	end
	return #Players:GetPlayers() > 0
end

-- They have put the card away. If it was for another game they are in line by now, and
-- otherwise they are staying in the lobby.
function PlayerReadiness.SetDone(player: Player)
	if player.Parent == Players then
		done[player] = true
		player:SetAttribute(GoOn.Attribute, nil)
	end
end

function PlayerReadiness.NoteAwake(player: Player)
	if player.Parent == Players then
		awake[player] = true
	end
end

function PlayerReadiness.ClearAwake()
	table.clear(awake)
end

-- The round is over: whoever was there for it is in the next one unless they say no.
function PlayerReadiness.Expect(player: Player)
	if
		player.Parent == Players
		and awake[player]
		and not LobbyContract.IsQueued(player)
		and ReplicatedStorage:GetAttribute(GoOn.OffAttribute) ~= true
	then
		player:SetAttribute(GoOn.Attribute, true)
	end
end

-- And who that is, once there has been time to. Nobody who is in the middle of choosing
-- something else, or whose device has gone to sleep.
function PlayerReadiness.TakeExpected(): { Player }
	local list = {} :: { Player }
	for _, player in Players:GetPlayers() do
		if player:GetAttribute(GoOn.Attribute) == true then
			player:SetAttribute(GoOn.Attribute, nil)
			if
				not LobbyContract.IsQueued(player)
				and not PlayerReadiness.IsBusy(player)
				and PlayerReadiness.IsSettled(player)
			then
				table.insert(list, player)
			end
		end
	end
	return list
end

function PlayerReadiness.ClearDone()
	table.clear(done)
end

-- Whether nobody is looking at how the last round went any more.
function PlayerReadiness.IsEverybodyDone(): boolean
	for _, player in Players:GetPlayers() do
		if not done[player] and not PlayerReadiness.IsReady(player) then
			return false
		end
	end
	return #Players:GetPlayers() > 0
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
	reading[player] = nil
	done[player] = nil
	awake[player] = nil
end

return table.freeze(PlayerReadiness)
