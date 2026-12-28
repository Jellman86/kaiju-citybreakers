--!strict

-- Tells Roblox's own analytics how far each player gets and how each round went, for the
-- owner to look at in the Creator Dashboard. It costs nothing, no player ever sees it and
-- nothing goes anywhere but Roblox. Roblox leaves out whatever Studio sends.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JourneySteps = require(ReplicatedStorage.Shared.JourneySteps)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

export type Round = {
	map: string,
	mode: string,
	kaiju: string,
	kaijuWon: boolean,
	seconds: number,
}

-- One name for every round, and what it was in its fields: there may only be a hundred
-- names, and three fields.
local ROUND_EVENT = "RoundPlayed"
-- And one for each of the places away from the cities, to see whether anybody goes there.
export type Outing = "AirbaseTaken" | "PlaneFlown" | "NestWoken" | "NestBroken"

local JourneyService = {}
JourneyService.__index = JourneyService

function JourneyService.new()
	return setmetatable({
		_reached = {} :: { [Player]: number },
		_connections = {} :: { RBXScriptConnection },
	}, JourneyService)
end

-- Counting is never worth a round: whatever goes wrong with it stays in here.
local function count(what: () -> ())
	local ok, problem = pcall(what)
	if not ok then
		warn(`[JourneyService] {problem}`)
	end
end

function JourneyService:_reach(player: Player, moment: JourneySteps.Moment)
	local reached = self._reached[player]
	local step = if reached then JourneySteps.Next(reached, moment) else nil
	if step then
		self._reached[player] = step
		count(function()
			AnalyticsService:LogOnboardingFunnelStepEvent(player, step, JourneySteps.Name(step))
		end)
	end
end

function JourneyService:_watch(player: Player)
	if self._reached[player] then
		return
	end
	self._reached[player] = 0
	self:_reach(player, "Joined")
	local function look()
		if LobbyContract.IsQueued(player) then
			self:_reach(player, "Chose")
		end
		if PlayerRole.IsKaiju(player) or PlayerRole.IsHuman(player) then
			self:_reach(player, "Started")
		end
	end
	-- These go when the player does.
	player:GetAttributeChangedSignal(LobbyContract.Attribute.Queued):Connect(look)
	player:GetAttributeChangedSignal(PlayerRole.Attribute):Connect(look)
	look()
end

-- They broke, built, hurt or took something.
function JourneyService:Did(player: Player)
	self:_reach(player, "Did")
end

-- `value` is how long a plane was up, in seconds.
function JourneyService:Went(player: Player?, outing: Outing, map: string, value: number?)
	if not player or player.Parent ~= Players then
		return
	end
	count(function()
		AnalyticsService:LogCustomEvent(player, outing, math.floor(value or 1), {
			[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = map,
		})
	end)
end

-- The round is decided, and everybody who played it still has the side they played for.
function JourneyService:Finished(round: Round)
	for _, player in Players:GetPlayers() do
		local wasKaiju = PlayerRole.IsKaiju(player)
		if not wasKaiju and not PlayerRole.IsHuman(player) then
			continue
		end
		self:_reach(player, "Finished")
		count(function()
			AnalyticsService:LogCustomEvent(player, ROUND_EVENT, math.floor(round.seconds), {
				[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = if wasKaiju
					-- These may not have a comma in them.
					then `Kaiju {round.kaiju}`
					else `Commander against {round.kaiju}`,
				[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = `{round.map} {round.mode}`,
				[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = if wasKaiju
						== round.kaijuWon
					then "Won"
					else "Lost",
			})
		end)
	end
end

function JourneyService:Start()
	table.insert(
		self._connections,
		Players.PlayerAdded:Connect(function(player)
			self:_watch(player)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._reached[player] = nil
		end)
	)
	for _, player in Players:GetPlayers() do
		self:_watch(player)
	end
end

function JourneyService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._reached)
end

return JourneyService
