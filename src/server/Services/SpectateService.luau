--!strict

-- Lets somebody in the lobby watch the battle from close up. The world only exists on
-- a player's device around the place the server says they are looking at, so the server
-- picks what to look at and moves that place along with it; the client flies the camera.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local UPDATE_SECONDS = 0.2
local ATTRIBUTE = LobbyContract.Attribute

type View = { key: string, name: string, at: Vector3 }
type Watcher = { index: number, focus: BasePart }
type Sources = {
	isRoundActive: () -> boolean,
	-- The ids of the cities being fought over.
	getCityIds: () -> { string },
}

local SpectateService = {}
SpectateService.__index = SpectateService

function SpectateService.new(sources: Sources)
	local self = setmetatable({}, SpectateService)
	self._sources = sources
	self._watchers = {} :: { [Player]: Watcher }
	self._running = false
	self._removing = nil :: RBXScriptConnection?
	return self
end

-- The kaiju first, then every commander, then the cities.
function SpectateService:_views(): { View }
	local views = {} :: { View }
	local character = KaijuLocator.Character()
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		table.insert(views, {
			key = "kaiju",
			name = string.upper(KaijuRoster.Of(character).name),
			at = root.Position,
		})
	end
	for _, player in Players:GetPlayers() do
		local body = player.Character
		local middle = if body then body:FindFirstChild("HumanoidRootPart") else nil
		if PlayerRole.IsHuman(player) and middle and middle:IsA("BasePart") then
			table.insert(views, {
				key = "player",
				name = string.upper(player.DisplayName),
				at = middle.Position,
			})
		end
	end
	for _, cityId in self._sources.getCityIds() do
		local city = WorldPlan.CityById(cityId)
		if city then
			table.insert(views, {
				key = "city",
				name = string.upper(city.displayName),
				at = city.center,
			})
		end
	end
	return views
end

local function anchor(player: Player, held: boolean)
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if root and root:IsA("BasePart") then
		root.Anchored = held
	end
end

function SpectateService:Stop(player: Player)
	local watcher = self._watchers[player]
	if not watcher then
		return
	end
	self._watchers[player] = nil
	if player.Parent == Players then
		player.ReplicationFocus = nil
		player:SetAttribute(ATTRIBUTE.Watching, nil)
		player:SetAttribute(ATTRIBUTE.WatchAt, nil)
		-- Whoever has just been given a part in the round has a new body by now.
		anchor(player, false)
	end
	watcher.focus:Destroy()
end

function SpectateService:_canWatch(player: Player): boolean
	return self._sources.isRoundActive() and PlayerRole.IsSpectator(player)
end

function SpectateService:_look(player: Player, watcher: Watcher, views: { View })
	local view = views[(watcher.index - 1) % #views + 1]
	watcher.focus.Position = view.at
	player:SetAttribute(ATTRIBUTE.WatchAt, view.at)
	player:SetAttribute(ATTRIBUTE.WatchName, view.name)
	player:SetAttribute(ATTRIBUTE.Watching, view.key)
end

-- Starts watching, or goes on to the next thing to look at.
function SpectateService:Watch(player: Player, step: number)
	local views = self:_views()
	if not self:_canWatch(player) or #views == 0 then
		return
	end
	local watcher = self._watchers[player]
	if watcher then
		watcher.index = (watcher.index - 1 + step) % #views + 1
	else
		local focus = Instance.new("Part")
		focus.Name = "WatchFocus"
		focus.Size = Vector3.one
		focus.Transparency = 1
		focus.Anchored = true
		focus.CanCollide = false
		focus.CanQuery = false
		focus.CanTouch = false
		focus.Position = views[1].at
		focus.Parent = workspace
		watcher = { index = 1, focus = focus }
		self._watchers[player] = watcher
		player.ReplicationFocus = focus
		anchor(player, true)
	end
	self:_look(player, watcher, views)
end

function SpectateService:Start()
	self._running = true
	self._removing = Players.PlayerRemoving:Connect(function(player)
		self:Stop(player)
	end)
	task.spawn(function()
		while self._running do
			task.wait(UPDATE_SECONDS)
			if next(self._watchers) == nil then
				continue
			end
			local views = self:_views()
			for player, watcher in table.clone(self._watchers) do
				if #views == 0 or not self:_canWatch(player) then
					self:Stop(player)
				else
					self:_look(player, watcher, views)
				end
			end
		end
	end)
end

function SpectateService:Destroy()
	self._running = false
	if self._removing then
		self._removing:Disconnect()
		self._removing = nil
	end
	for player in table.clone(self._watchers) do
		self:Stop(player)
	end
end

return SpectateService
