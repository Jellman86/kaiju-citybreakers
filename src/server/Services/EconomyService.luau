--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)

local EconomyService = {}
EconomyService.__index = EconomyService

function EconomyService.new(
	roundService: any,
	onEvolutionThreshold: ((kaijuPlayer: Player, choices: { string }) -> ())?
)
	local self = setmetatable({}, EconomyService)
	self._roundService = roundService
	self._onEvolutionThreshold = onEvolutionThreshold
	self._getUpkeepMultiplier = nil :: (() -> number)?
	self._onAiEvolved = nil :: ((evolutionId: string) -> ())?
	self._aiKaiju = false
	self._defenderPoints = {} :: { [Player]: number }
	-- Whoever has been a commander this round, and what they had when they left the
	-- game. Coming back must not be worth more than staying.
	self._served = {} :: { [number]: boolean }
	self._leftWith = {} :: { [number]: number }
	self._bioEnergy = 0
	self._broodEnergy = 0
	self._evolutionLevel = 0
	-- Server time at which it has rested from the last one.
	self._restUntil = 0
	self._pendingChoices = {} :: { string }
	-- What it chooses from next, and how often each has come up on this server.
	self._offer = {} :: { string }
	self._dealt = {} :: { [string]: number }
	self._leaps = false
	self._unlocked = {} :: { [string]: boolean }
	self._upkeepAccumulator = 0
	self._heartbeat = nil :: RBXScriptConnection?
	self._playerAddedConnection = nil :: RBXScriptConnection?
	self._playerRemovingConnection = nil :: RBXScriptConnection?
	return self
end

function EconomyService:_syncPlayerPoints(player: Player)
	local points = math.max(0, math.floor(self._defenderPoints[player] or 0))
	player:SetAttribute(EconomyContract.PlayerAttribute.DefenderPoints, points)
end

function EconomyService:_syncKaijuEnergy(kaijuPlayer: Player?)
	local target = kaijuPlayer
	if not target then
		for _, p in Players:GetPlayers() do
			if PlayerRole.IsKaiju(p) then
				target = p
				break
			end
		end
	end
	if not target then
		return
	end
	target:SetAttribute(EconomyContract.PlayerAttribute.BioEnergy, math.floor(self._bioEnergy))
	target:SetAttribute(BroodContract.PlayerAttribute.Energy, math.floor(self._broodEnergy))
	target:SetAttribute(EconomyContract.PlayerAttribute.EvolutionLevel, self._evolutionLevel)
	target:SetAttribute(EconomyContract.PlayerAttribute.EvolutionRestUntil, self._restUntil)
	target:SetAttribute(
		EconomyContract.PlayerAttribute.EvolutionChoicesPending,
		table.concat(self._pendingChoices, ",")
	)
	target:SetAttribute(
		EconomyContract.PlayerAttribute.EvolutionOffer,
		table.concat(self._offer, ",")
	)
	local unlockedList = {} :: { string }
	for id, active in self._unlocked do
		if active then
			table.insert(unlockedList, id)
		end
	end
	table.sort(unlockedList)
	target:SetAttribute(
		EconomyContract.PlayerAttribute.UnlockedEvolutions,
		table.concat(unlockedList, ",")
	)
end

function EconomyService:ResetForRound(defenders: { Player }, kaijuPlayer: Player?)
	table.clear(self._defenderPoints)
	table.clear(self._served)
	table.clear(self._leftWith)
	self._aiKaiju = kaijuPlayer == nil
	self._bioEnergy = 0
	self._broodEnergy = 0
	self._evolutionLevel = 0
	self._restUntil = 0
	table.clear(self._pendingChoices)
	table.clear(self._offer)
	table.clear(self._unlocked)
	self._leaps = false
	self._upkeepAccumulator = 0

	for _, player in Players:GetPlayers() do
		self._defenderPoints[player] = 0
		player:SetAttribute(EconomyContract.PlayerAttribute.BioEnergy, 0)
		player:SetAttribute(BroodContract.PlayerAttribute.Energy, 0)
		player:SetAttribute(EconomyContract.PlayerAttribute.EvolutionLevel, 0)
		player:SetAttribute(EconomyContract.PlayerAttribute.EvolutionChoicesPending, "")
		player:SetAttribute(EconomyContract.PlayerAttribute.EvolutionOffer, "")
		player:SetAttribute(EconomyContract.PlayerAttribute.EvolutionRestUntil, 0)
		player:SetAttribute(EconomyContract.PlayerAttribute.UnlockedEvolutions, "")
		self:_syncPlayerPoints(player)
	end
	for _, defender in defenders do
		self._served[defender.UserId] = true
		self._defenderPoints[defender] = EconomyContract.StartingDefenderPoints
		self:_syncPlayerPoints(defender)
	end
	self:_syncKaijuEnergy(kaijuPlayer)
end

-- On top of what everybody starts with. Before the round, when nothing can be earned yet.
function EconomyService:AddHeadStart(player: Player, points: number)
	if points > 0 and self._defenderPoints[player] then
		self._defenderPoints[player] += points
		self:_syncPlayerPoints(player)
	end
end

-- What a commander who joins late starts with: about what they would have been
-- paid for their city by now. One who is back has what they left with.
function EconomyService:AddDefender(player: Player, elapsedSeconds: number)
	local userId = player.UserId
	if not self._served[userId] then
		self._served[userId] = true
		self._defenderPoints[player] = EconomyContract.LateStartingPoints(elapsedSeconds)
	elseif self._leftWith[userId] then
		self._defenderPoints[player] = self._leftWith[userId]
		self._leftWith[userId] = nil
	end
	self:_syncPlayerPoints(player)
end

function EconomyService:GetPoints(player: Player): number
	return math.floor(self._defenderPoints[player] or 0)
end

function EconomyService:AwardPoints(player: Player?, amount: number)
	if
		not player
		or player.Parent ~= Players
		or not PlayerRole.IsHuman(player)
		or self._roundService:GetPhase() ~= "Active"
		or type(amount) ~= "number"
		or amount ~= amount
		or amount <= 0
	then
		return
	end
	-- Fractions are kept: a gunship earns less than one point a round.
	self._defenderPoints[player] = (self._defenderPoints[player] or 0)
		+ amount * RoundTwist.PointTimes()
	self:_syncPlayerPoints(player)
end

function EconomyService:TrySpend(player: Player, cost: number): boolean
	if
		not PlayerRole.IsHuman(player)
		or self._roundService:GetPhase() ~= "Active"
		or type(cost) ~= "number"
		or cost ~= cost
		or cost <= 0
	then
		return false
	end
	local current = self._defenderPoints[player] or 0
	if current < cost then
		return false
	end
	self._defenderPoints[player] = current - math.floor(cost)
	self:_syncPlayerPoints(player)
	return true
end

-- All of it feeds the pack. What comes of a fight, or of a core, does not always make
-- the kaiju itself grow (`from`).
function EconomyService:AwardBioEnergy(
	kaijuPlayer: Player?,
	amount: number,
	from: "Food" | "Fight" | "Core"
): number
	if
		self._roundService:GetPhase() ~= "Active"
		or type(amount) ~= "number"
		or amount ~= amount
		or amount <= 0
	then
		return 0
	end
	amount *= RoundTwist.EnergyTimes()
	local before = self._bioEnergy
	if from == "Food" or (from == "Fight" and self._evolutionLevel > 0) then
		self._bioEnergy = EconomyContract.Eat(
			self._bioEnergy,
			amount,
			EconomyContract.RingEnergy(self._evolutionLevel),
			workspace:GetServerTimeNow() < self._restUntil
		)
		if self._evolutionLevel >= #EconomyContract.EvolutionThresholds then
			self._bioEnergy = math.min(self._bioEnergy, EconomyContract.FrenzyEnergy)
		end
	end
	local gained = self._bioEnergy - before
	self._broodEnergy = math.min(BroodContract.MaximumEnergy, self._broodEnergy + amount)
	local targetKaiju = kaijuPlayer
	if not targetKaiju then
		for _, p in Players:GetPlayers() do
			if PlayerRole.IsKaiju(p) then
				targetKaiju = p
				break
			end
		end
	end
	if targetKaiju then
		self:_checkEvolutionThreshold(targetKaiju)
		self:_syncKaijuEnergy(targetKaiju)
	elseif self._aiKaiju then
		self:_evolveAi()
	end
	return gained
end

function EconomyService:SetAiEvolutionCallback(callback: (evolutionId: string) -> ())
	self._onAiEvolved = callback
end

-- The computer-run kaiju evolves on the same thresholds, choosing at random.
function EconomyService:_evolveAi()
	local threshold = EconomyContract.EvolutionThresholds[self._evolutionLevel + 1]
	if not threshold or self._bioEnergy < threshold then
		return
	end
	local choices = self:_pickEvolutionChoices()
	if #choices == 0 then
		return
	end
	local evolutionId = choices[math.random(1, #choices)]
	self:_grow(evolutionId)
	if self._onAiEvolved then
		self._onAiEvolved(evolutionId)
	end
end

-- Once it is settled which kaiju this round has.
function EconomyService:DealEvolutions(leaps: boolean)
	self._leaps = leaps
	self:_deal()
	self:_syncKaijuEnergy(nil)
end

function EconomyService:_deal()
	self._offer = EconomyContract.DealEvolutions({
		has = function(id)
			-- Nobody has to spend an evolution on what this round gives away.
			return self._unlocked[id] == true or RoundTwist.Gives(id)
		end,
		leaps = self._leaps,
		isPlayer = not self._aiKaiju,
		dealt = self._dealt,
		pick = function(count)
			return math.random(count)
		end,
	})
	for _, id in self._offer do
		self._dealt[id] = (self._dealt[id] or 0) + 1
	end
end

function EconomyService:_grow(evolutionId: string)
	self._unlocked[evolutionId] = true
	self:_deal()
	self._evolutionLevel += 1
	self._bioEnergy = 0
	self._restUntil = workspace:GetServerTimeNow() + EconomyContract.EvolutionRestSeconds
end

function EconomyService:_pickEvolutionChoices(): { string }
	if #self._offer == 0 then
		self:_deal()
	end
	return table.clone(self._offer)
end

function EconomyService:_checkEvolutionThreshold(kaijuPlayer: Player)
	if #self._pendingChoices > 0 then
		return
	end
	local nextIndex = self._evolutionLevel + 1
	local threshold = EconomyContract.EvolutionThresholds[nextIndex]
	if not threshold or self._bioEnergy < threshold then
		return
	end
	local choices = self:_pickEvolutionChoices()
	if #choices == 0 then
		return
	end
	self._pendingChoices = choices
	if self._onEvolutionThreshold then
		self._onEvolutionThreshold(kaijuPlayer, choices)
	end
end

function EconomyService:UnlockEvolution(kaijuPlayer: Player, evolutionId: string): boolean
	if
		not PlayerRole.IsKaiju(kaijuPlayer)
		or self._roundService:GetPhase() ~= "Active"
		or #self._pendingChoices == 0
	then
		return false
	end
	local allowed = false
	for _, id in self._pendingChoices do
		if id == evolutionId then
			allowed = true
			break
		end
	end
	if not allowed then
		return false
	end
	table.clear(self._pendingChoices)
	self:_grow(evolutionId)
	self:_syncKaijuEnergy(kaijuPlayer)
	return true
end

-- The ring is full with nothing left to evolve into, so it is spent on a rampage. Only for a
-- player's kaiju.
function EconomyService:TakeFrenzy(kaijuPlayer: Player): boolean
	if
		self._evolutionLevel < #EconomyContract.EvolutionThresholds
		or self._bioEnergy < EconomyContract.FrenzyEnergy
	then
		return false
	end
	self._bioEnergy = 0
	self:_syncKaijuEnergy(kaijuPlayer)
	return true
end

function EconomyService:HasEvolution(evolutionId: string): boolean
	return self._unlocked[evolutionId] == true
end

function EconomyService:GetEvolutions(): { string }
	local list = {}
	for id, active in self._unlocked do
		if active then
			table.insert(list, id)
		end
	end
	return list
end

function EconomyService:GetEvolutionLevel(): number
	return self._evolutionLevel
end

-- Whether what it eats now brings the next evolution nearer. Not while it rests from the
-- last one, and not once there is one to choose.
function EconomyService:IsGrowing(): boolean
	return workspace:GetServerTimeNow() >= self._restUntil and #self._pendingChoices == 0
end

-- What is left to call hatchlings with. Evolutions keep their own count.
function EconomyService:GetBroodEnergy(): number
	return self._broodEnergy
end

function EconomyService:TrySpendBrood(cost: number): boolean
	if self._broodEnergy < cost then
		return false
	end
	self._broodEnergy -= cost
	self:_syncKaijuEnergy(nil)
	return true
end

function EconomyService:SetUpkeepMultiplierProvider(fn: () -> number)
	self._getUpkeepMultiplier = fn
end

function EconomyService:_awardIntactCityUpkeep()
	-- Commanders are paid for the city they are defending, not the whole island.
	local total = {} :: { [string]: number }
	local intact = {} :: { [string]: number }
	for _, instance in CollectionService:GetTagged(DestructibleContract.Tag) do
		local cityId = instance:GetAttribute("HomeCityId")
		if type(cityId) == "string" then
			total[cityId] = (total[cityId] or 0) + 1
			if instance:GetAttribute(DestructibleContract.Attribute.State) ~= "Collapsed" then
				intact[cityId] = (intact[cityId] or 0) + 1
			end
		end
	end
	local mult = if self._getUpkeepMultiplier then self._getUpkeepMultiplier() else 1.0
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) then
			local cityId = player:GetAttribute("AssignedCityId")
			local ratio = 0
			if type(cityId) == "string" and total[cityId] then
				ratio = (intact[cityId] or 0) / total[cityId]
			end
			self:AwardPoints(
				player,
				math.round(
					(
						EconomyContract.UpkeepBasePoints
						+ EconomyContract.UpkeepMaxBuildingBonus * ratio
					) * mult
				)
			)
		end
	end
end

function EconomyService:Start()
	self._playerAddedConnection = Players.PlayerAdded:Connect(function(player)
		self._defenderPoints[player] = 0
		self:_syncPlayerPoints(player)
	end)
	self._playerRemovingConnection = Players.PlayerRemoving:Connect(function(player)
		if self._served[player.UserId] then
			self._leftWith[player.UserId] = self._defenderPoints[player] or 0
		end
		self._defenderPoints[player] = nil
	end)
	for _, player in Players:GetPlayers() do
		self._defenderPoints[player] = 0
		self:_syncPlayerPoints(player)
	end

	self._heartbeat = RunService.Heartbeat:Connect(function(dt)
		if self._roundService:GetPhase() ~= "Active" then
			self._upkeepAccumulator = 0
			return
		end
		self._upkeepAccumulator += dt
		if self._upkeepAccumulator >= EconomyContract.UpkeepIntervalSeconds then
			self._upkeepAccumulator -= EconomyContract.UpkeepIntervalSeconds
			self:_awardIntactCityUpkeep()
		end
	end)
end

function EconomyService:Stop()
	if self._heartbeat then
		self._heartbeat:Disconnect()
		self._heartbeat = nil
	end
	if self._playerAddedConnection then
		self._playerAddedConnection:Disconnect()
		self._playerAddedConnection = nil
	end
	if self._playerRemovingConnection then
		self._playerRemovingConnection:Disconnect()
		self._playerRemovingConnection = nil
	end
	table.clear(self._defenderPoints)
	table.clear(self._pendingChoices)
	table.clear(self._unlocked)
end

return EconomyService
