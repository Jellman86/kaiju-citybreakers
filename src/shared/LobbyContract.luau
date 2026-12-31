--!strict

-- What the server and the clients agree on about the lobby: the pad that starts a
-- game, the scopes to watch one through, and what a player has asked to be.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

export type Side = "Kaiju" | "Commander"
-- What the chooser sends. The server checks every part of it. The map and the mode are votes,
-- and only there if somebody pressed them.
export type Choice = {
	map: string?,
	mode: string?,
	fill: string?,
	side: Side,
	kaiju: string?,
	city: string?,
}

local LobbyContract = {}

LobbyContract.FolderName = "CommandOverlook"
-- The scenery on the deck, which is a model of its own (server/World/LobbyDressing).
LobbyContract.DressingName = "LobbyDressing"
-- What in it moves, on each client and only while that player is in the lobby: tags on
-- what turns, what waves and what steams, and the attributes that say how.
LobbyContract.Life = table.freeze({
	Turns = "LobbyTurns",
	Waves = "LobbyWaves",
	Steam = "LobbySteam",
	Rate = "Rate",
	Phase = "Phase",
	Swing = "Swing",
})
LobbyContract.PadTag = "PlayPad"
LobbyContract.PadRadius = 10.4
LobbyContract.ButtonTag = "TutorialButton"
LobbyContract.ScopeTag = "ViewScope"
LobbyContract.ScreenTag = "BattleScreen"
LobbyContract.PromptName = "LobbyPrompt"
LobbyContract.Reach = 14

LobbyContract.Attribute = table.freeze({
	-- On a player: whether they are in line for the next game, and whether they are
	-- still making up their mind.
	Queued = "Queued",
	Choosing = "Choosing",
	WouldDefend = "KaijuOptOut",
	-- The city they would like to command.
	City = "CityWish",
	-- On a player who is watching: what, and where it was a moment ago.
	Watching = "Watching",
	WatchName = "WatchName",
	WatchAt = "WatchAt",
})
LobbyContract.WatchRemote = "WatchBattle"

function LobbyContract.IsQueued(player: Player): boolean
	return player:GetAttribute(LobbyContract.Attribute.Queued) == true
end

-- Whether what they see is the lobby: neither playing nor watching through a scope.
function LobbyContract.IsInLobby(player: Player): boolean
	return PlayerRole.IsSpectator(player)
		and player:GetAttribute(LobbyContract.Attribute.Watching) == nil
end

function LobbyContract.SideOf(player: Player): Side
	return if player:GetAttribute(LobbyContract.Attribute.WouldDefend) == true
		then "Commander"
		else "Kaiju"
end

-- Whether somebody in the lobby can still take a city in the game being played.
function LobbyContract.CanJoinNow(player: Player, secondsLeft: number): boolean
	if
		player:GetAttribute("RoundActive") ~= true
		or not PlayerRole.IsSpectator(player)
		or secondsLeft < Config.Round.LateJoinSeconds
	then
		return false
	end
	local commanders = 0
	for _, other in Players:GetPlayers() do
		if PlayerRole.IsHuman(other) then
			commanders += 1
		end
	end
	return commanders < Config.Round.MaxDefenders
end

-- Whether somebody standing here is on the pad with its middle there.
function LobbyContract.IsOnPad(position: Vector3, middle: Vector3): boolean
	local offset = position - middle
	return Vector2.new(offset.X, offset.Z).Magnitude < LobbyContract.PadRadius
		and offset.Y > -1
		and offset.Y < 12
end

return table.freeze(LobbyContract)
