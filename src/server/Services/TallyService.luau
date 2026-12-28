--!strict

-- Counts what each player does in a round, for the card at the end of it, and remembers
-- the best they have done since they joined. Every number is one the server saw happen.
-- What is worth showing, and what it earns, is up to RoundTally. Nothing is saved: whoever
-- leaves the server starts again.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BodyThrow = require(ReplicatedStorage.Shared.BodyThrow)
local FlightBook = require(ReplicatedStorage.Shared.FlightBook)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RamRules = require(ReplicatedStorage.Shared.RamRules)
local RoundTally = require(ReplicatedStorage.Shared.RoundTally)

type Counts = RoundTally.Counts
type Side = RoundTally.Side

-- How often a body in the air is measured, and for how long at the most.
local LOOK_SECONDS = 0.1
-- After its owner's device and Launch have both given up on it.
local FLIGHT_GRACE_SECONDS = 2

local function longestFlight(): number
	return LaunchRules.Longest(LaunchRules.LongestFlight, workspace.Gravity) + FLIGHT_GRACE_SECONDS
end

local TallyService = {}
TallyService.__index = TallyService

function TallyService.new()
	return setmetatable({
		_open = false,
		_counts = {} :: { [number]: Counts },
		_cards = {} :: { [number]: RoundTally.Card },
		_stars = nil :: RoundTally.Stars?,
		_players = 0,
		-- By player, and then by side: a good kaiju is not measured against their own guns.
		_bests = {} :: { [number]: { [Side]: Counts } },
		-- Told how many metres each of them flew, once they are down.
		_onFlight = nil :: ((player: Player, metres: number) -> ())?,
		_connections = {} :: { RBXScriptConnection },
	}, TallyService)
end

function TallyService:Clear()
	self._open = false
	self._players = 0
	self._stars = nil
	table.clear(self._counts)
	table.clear(self._cards)
end

function TallyService:Begin()
	self:Clear()
	self._open = true
end

function TallyService:_of(player: Player): Counts
	local counts = self._counts[player.UserId]
	if not counts then
		counts = {}
		self._counts[player.UserId] = counts
	end
	return counts
end

function TallyService:Count(player: Player?, stat: string, amount: number?)
	if self._open and player then
		local counts = self:_of(player)
		counts[stat] = (counts[stat] or 0) + (amount or 1)
	end
end

-- For a number that is only as good as its best try.
function TallyService:Most(player: Player?, stat: string, value: number)
	if self._open and player then
		local counts = self:_of(player)
		counts[stat] = math.max(counts[stat] or 0, value)
	end
end

-- The round is decided. Works out everybody's card, and what they have to beat next time.
-- `sides` has whoever played to the end and is still here. If the kaiju has walked out they
-- have nothing to beat and set no records, and all of them did well.
function TallyService:Settle(
	sides: { [Player]: Side },
	standing: number,
	isRuin: boolean,
	winner: Side?,
	isForfeit: boolean?
)
	if not self._open then
		return
	end
	self._open = false
	local stars: RoundTally.Stars = {}
	local mostDone, first = -1, math.huge
	for player, side in sides do
		local counts = self:_of(player)
		if side == "Commander" then
			counts.Standing = standing
		end
		local card: RoundTally.Card
		if isForfeit then
			card = RoundTally.Card(side, counts, nil, isRuin, true)
		else
			local bests = self._bests[player.UserId] or {}
			self._bests[player.UserId] = bests
			card = RoundTally.Card(side, counts, bests[side], isRuin, side == winner)
			bests[side] = RoundTally.Bests(side, counts, bests[side])
		end
		self._cards[player.UserId] = card
		self._players += 1
		local star = { name = player.DisplayName, title = card.title }
		if side == "Kaiju" then
			stars.kaiju = star
			continue
		end
		-- Two who did exactly as much: whoever has the lower number, so it is not chance.
		local done = RoundTally.Score(counts)
		if done > mostDone or (done == mostDone and player.UserId < first) then
			mostDone, first = done, player.UserId
			stars.commander = star
		end
	end
	self._stars = if self._players > 0 then stars else nil
end

-- Whether they have been to the end of a round here before, on that side if it matters.
function TallyService:HasPlayed(player: Player, side: Side?): boolean
	local bests = self._bests[player.UserId]
	return bests ~= nil and (side == nil or bests[side] ~= nil)
end

function TallyService:CardFor(player: Player): RoundTally.Card?
	return self._cards[player.UserId]
end

-- Somebody who played alone was the best by themselves, and need not be told so. Whoever
-- was only watching still wants to know who it was.
function TallyService:StarsFor(player: Player): RoundTally.Stars?
	return if self._players > 1 or not self._cards[player.UserId] then self._stars else nil
end

function TallyService:SetFlightCallback(onFlight: (player: Player, metres: number) -> ())
	self._onFlight = onFlight
end

-- Sent flying: one more for the kaiju, and as far as it goes for whoever is in the air.
-- The server throws a knocked-out body itself, so it knows where that is (Launch).
function TallyService:_follow(player: Player, character: Model)
	local from = character:GetAttribute(LaunchRules.FlungAttribute)
	if not self._open or typeof(from) ~= "Vector3" then
		return
	end
	self:Count(player, "Flights")
	for _, other in Players:GetPlayers() do
		if PlayerRole.IsKaiju(other) then
			self:Count(other, "Flung")
		end
	end
	local startedAt, furthest = os.clock(), 0
	local longest = longestFlight()
	while self._open and os.clock() - startedAt < longest do
		local middle = BodyThrow.Middle(character)
		-- With no flight to go on, they have saved themselves (Flights): it was a flight as
		-- far as that, and no knock-out. Another one is counted by itself.
		if
			not middle
			or not character.Parent
			or character:GetAttribute(LaunchRules.FlungAttribute) ~= from
		then
			break
		end
		furthest = math.max(furthest, LaunchRules.Distance(from, middle.Position))
		self:Most(player, "Furthest", furthest)
		FlightBook.Claim(player.DisplayName, player.UserId, furthest)
		if character:GetAttribute(LaunchRules.GoneAttribute) then
			break
		end
		task.wait(LOOK_SECONDS)
	end
	if self._open and self._onFlight then
		self._onFlight(player, furthest)
	end
end

-- Thrown clear of a crash of their own doing. That one is moved by its owner's device, so no
-- more than a throw can do is believed.
function TallyService:_followCleared(player: Player, character: Model)
	local from = character:GetAttribute(LaunchRules.ClearedAttribute)
	local startedAt = os.clock()
	local longest = longestFlight()
	while
		self._open
		and typeof(from) == "Vector3"
		and character.Parent
		and character:GetAttribute(LaunchRules.ClearedAttribute) == from
		and os.clock() - startedAt < longest
	do
		local middle = BodyThrow.Middle(character)
		if not middle then
			return
		end
		local metres =
			math.min(RamRules.FurthestMetres, LaunchRules.Distance(from, middle.Position))
		self:Most(player, "Furthest", metres)
		FlightBook.Claim(player.DisplayName, player.UserId, metres)
		task.wait(LOOK_SECONDS)
	end
end

function TallyService:_watch(player: Player)
	-- Both go with the player, so nobody has to undo them.
	local function look(character: Model)
		character:GetAttributeChangedSignal(LaunchRules.FlungAttribute):Connect(function()
			self:_follow(player, character)
		end)
		character:GetAttributeChangedSignal(LaunchRules.ClearedAttribute):Connect(function()
			self:_followCleared(player, character)
		end)
	end
	player.CharacterAdded:Connect(look)
	if player.Character then
		look(player.Character)
	end
end

function TallyService:Start()
	table.insert(
		self._connections,
		Players.PlayerAdded:Connect(function(player)
			self:_watch(player)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._counts[player.UserId] = nil
			self._cards[player.UserId] = nil
			self._bests[player.UserId] = nil
		end)
	)
	for _, player in Players:GetPlayers() do
		self:_watch(player)
	end
end

function TallyService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:Clear()
end

return TallyService
