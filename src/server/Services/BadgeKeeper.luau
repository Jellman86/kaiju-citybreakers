--!strict

-- Gives out the badges (BadgeBook), and knows by the first of them who has played before: they
-- need not be shown how it goes again. That is all the game remembers from one visit to the
-- next, and Roblox keeps it with the rest of what a player owns, so nothing is saved here.
local BadgeService = game:GetService("BadgeService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BadgeBook = require(script.Parent.BadgeBook)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

-- Roblox does not always answer the first time.
local TRIES = 3
local WAIT_SECONDS = 3

-- What is asked of Roblox. Either may take a while, and may fail.
export type Source = {
	owned: (userId: number, ids: { number }) -> { number },
	award: (userId: number, id: number) -> (),
}

local ROBLOX: Source = {
	owned = function(userId, ids)
		local list = {}
		for _, badge in BadgeService:GetUserBadgesAsync(userId, ids) do
			table.insert(list, badge.BadgeId)
		end
		return list
	end,
	award = function(userId, id)
		BadgeService:AwardBadgeAsync(userId, id)
	end,
}

local BadgeKeeper = {}
BadgeKeeper.__index = BadgeKeeper

-- `onKnown` is told of everybody who has been to the end of a round on another day.
function BadgeKeeper.new(onKnown: (player: Player) -> (), source: Source?)
	return setmetatable({
		_onKnown = onKnown,
		_source = source or ROBLOX,
		-- What each of them has, as far as we know, or is just being given.
		_has = {} :: { [Player]: { [BadgeBook.Key]: boolean } },
		_connections = {} :: { RBXScriptConnection },
	}, BadgeKeeper)
end

-- A badge is never worth a round: whatever goes wrong with it stays in here.
local function ask(player: Player, what: () -> ()): boolean
	for try = 1, TRIES do
		local ok, problem = pcall(what)
		if ok then
			return true
		elseif try == TRIES then
			warn(`[BadgeKeeper] {problem}`)
		else
			task.wait(WAIT_SECONDS * try)
			if player.Parent ~= Players then
				break
			end
		end
	end
	return false
end

function BadgeKeeper:_meet(player: Player)
	if self._has[player] then
		return
	end
	local has = {} :: { [BadgeBook.Key]: boolean }
	self._has[player] = has
	local made = BadgeBook.Made()
	if #made == 0 then
		return
	end
	task.spawn(function()
		local owned = {} :: { number }
		ask(player, function()
			owned = self._source.owned(player.UserId, made)
		end)
		if player.Parent ~= Players then
			return
		end
		local isKnown = false
		for _, id in owned do
			local key = BadgeBook.KeyOf(id)
			if key then
				has[key] = true
				isKnown = isKnown or key == "First"
			end
		end
		if isKnown then
			self._onKnown(player)
		end
	end)
end

-- They have done it. Nothing happens if they have the badge.
function BadgeKeeper:Earn(player: Player?, key: BadgeBook.Key)
	local has = if player then self._has[player] else nil
	local id = BadgeBook.Ids[key]
	if not player or not has or has[key] or id == 0 then
		return
	end
	has[key] = true
	task.spawn(function()
		local isGiven = ask(player, function()
			self._source.award(player.UserId, id)
		end)
		if not isGiven then
			-- The next time they do it is another chance.
			has[key] = nil
		end
	end)
end

-- The round is decided, and everybody who played it still has the side they played for.
function BadgeKeeper:Finished(kaijuWon: boolean, map: string)
	for _, player in Players:GetPlayers() do
		local isKaiju = PlayerRole.IsKaiju(player)
		if isKaiju or PlayerRole.IsHuman(player) then
			for _, key in BadgeBook.ForRound(isKaiju, kaijuWon, map) do
				self:Earn(player, key)
			end
		end
	end
end

function BadgeKeeper:Start()
	table.insert(
		self._connections,
		Players.PlayerAdded:Connect(function(player)
			self:_meet(player)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._has[player] = nil
		end)
	)
	for _, player in Players:GetPlayers() do
		self:_meet(player)
	end
end

function BadgeKeeper:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._has)
end

return BadgeKeeper
