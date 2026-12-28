--!strict

-- Who has voted for what, on this server. A vote is something a player pressed for the
-- coming round: it is there for everybody to see while they are still choosing, and gone
-- once that round starts or they walk away from the pad (VoteRules counts them).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FillRules = require(ReplicatedStorage.Shared.FillRules)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local PlayerReadiness = require(script.Parent.PlayerReadiness)
local VoteRules = require(ReplicatedStorage.Shared.VoteRules)

export type Outcome = {
	map: VoteRules.Result,
	mode: VoteRules.Result,
	fill: VoteRules.Result,
}

local VoteService = {}

-- How many votes in a row each player has not had their way in.
local missed = {} :: { [string]: { [Player]: number } }
missed[MapRoster.VoteAttribute] = {}
missed[GameMode.VoteAttribute] = {}
missed[FillRules.VoteAttribute] = {}

local function pickAny(count: number): number
	return math.random(count)
end

local function ballots(attribute: string): { VoteRules.Ballot }
	local list = {} :: { VoteRules.Ballot }
	for _, player in PlayerReadiness.GetReady() do
		local choice = player:GetAttribute(attribute)
		table.insert(list, {
			name = player.DisplayName,
			choice = if type(choice) == "string" then choice else nil,
			missed = missed[attribute][player] or 0,
		})
	end
	return list
end

-- Only a map that is open and a mode there is. Nothing takes a vote back.
function VoteService.SetMap(player: Player, id: any)
	local map = MapRoster.FindOpen(id)
	player:SetAttribute(MapRoster.VoteAttribute, if map then map.id else nil)
end

function VoteService.SetMode(player: Player, id: any)
	local mode = GameMode.Find(id)
	player:SetAttribute(GameMode.VoteAttribute, if mode then mode.id else nil)
end

function VoteService.SetFill(player: Player, id: any)
	local fill = FillRules.Find(id)
	player:SetAttribute(FillRules.VoteAttribute, if fill then fill.id else nil)
end

function VoteService.Clear(player: Player)
	player:SetAttribute(FillRules.VoteAttribute, nil)
	player:SetAttribute(MapRoster.VoteAttribute, nil)
	player:SetAttribute(GameMode.VoteAttribute, nil)
end

-- What it comes to for whoever is in line now.
function VoteService.Count(): Outcome
	local maps, modes, fills = {}, {}, {}
	for _, map in MapRoster.Order do
		if map.open and MapRoster.IsReady(map) then
			table.insert(maps, map.id)
		end
	end
	for _, mode in GameMode.Order do
		table.insert(modes, mode.id)
	end
	for _, fill in FillRules.Order do
		table.insert(fills, fill.id)
	end
	return {
		map = VoteRules.Count(
			maps,
			ballots(MapRoster.VoteAttribute),
			MapRoster.Usual().id,
			pickAny
		),
		mode = VoteRules.Count(
			modes,
			ballots(GameMode.VoteAttribute),
			GameMode.InPlay().id,
			pickAny
		),
		fill = VoteRules.Count(
			fills,
			ballots(FillRules.VoteAttribute),
			(
				FillRules.Find(ReplicatedStorage:GetAttribute(FillRules.UsualAttribute))
				or FillRules.Default
			).id,
			pickAny
		),
	}
end

-- The round it was for has started: whoever missed out has the next draw coming to them.
function VoteService.Settle(outcome: Outcome)
	ReplicatedStorage:SetAttribute(FillRules.UsualAttribute, outcome.fill.id)
	for attribute, winner in
		{
			[MapRoster.VoteAttribute] = outcome.map.id,
			[GameMode.VoteAttribute] = outcome.mode.id,
			[FillRules.VoteAttribute] = outcome.fill.id,
		}
	do
		for _, player in Players:GetPlayers() do
			local choice = player:GetAttribute(attribute)
			if PlayerReadiness.IsReady(player) and type(choice) == "string" then
				missed[attribute][player] =
					VoteRules.Missed(missed[attribute][player] or 0, choice, winner)
			end
		end
	end
end

function VoteService.Forget(player: Player)
	for _, players in missed do
		players[player] = nil
	end
end

return table.freeze(VoteService)
