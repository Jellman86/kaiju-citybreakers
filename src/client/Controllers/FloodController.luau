--!strict

-- Plays a flood in The Deep on this device: the glass, the water, what it does to the
-- cars and trees, and a warning to whoever is in its way.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DeepScene = require(script.Parent.Parent.World.DeepScene)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local FloodVisual = require(script.Parent.Parent.Effects.FloodVisual)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Realm = require(script.Parent.Parent.World.Realm)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

-- From further off than this there is only the far side of a dome to look at.
local SEEN = 1500
local WASH_SECONDS = 0.08

type Running = { flood: FloodVisual.Flood, startedAt: number }

local FloodController = {}
FloodController.__index = FloodController

function FloodController.new(remote: RemoteEvent, cityDecorController: any, intelController: any)
	return setmetatable({
		_remote = remote,
		_decor = cityDecorController,
		_intel = intelController,
		_running = {} :: { Running },
		_washClock = 0,
		_connections = {} :: { RBXScriptConnection },
	}, FloodController)
end

function FloodController:_warn(city: WorldPlan.CityPlan)
	local player = Players.LocalPlayer
	if PlayerRole.IsKaiju(player) then
		self._intel:SeaBreaksIn("Kaiju")
		return
	elseif not PlayerRole.IsHuman(player) then
		return
	end
	local character = player.Character
	local offset = if character then character:GetPivot().Position - city.center else nil
	if offset and Vector2.new(offset.X, offset.Z).Magnitude < WorldPlan.DomeRadius then
		self._intel:SeaBreaksIn("Here")
	elseif player:GetAttribute("AssignedCityId") == city.cityId then
		self._intel:SeaBreaksIn("Home")
	end
end

function FloodController:_begin(order: any)
	local city = WorldPlan.CityById(order.cityId)
	local camera = workspace.CurrentCamera
	if not city or not camera then
		return
	end
	DeepScene.Break(order.cityId, order.sectors, order.giant)
	if not order.startedAt then
		return
	end
	self:_warn(city)
	if (camera.CFrame.Position - city.center).Magnitude > SEEN then
		return
	end
	local dome = WorldPlan.DomeOf(city)
	table.insert(self._running, {
		flood = FloodVisual.Begin(dome, FloodRules.Breach(dome, order.giant)),
		startedAt = order.startedAt,
	})
end

function FloodController:_step(dt: number)
	if #self._running == 0 then
		return
	end
	local now = workspace:GetServerTimeNow()
	self._washClock += dt
	local washes = self._washClock >= WASH_SECONDS
	if washes then
		self._washClock = 0
	end
	for index = #self._running, 1, -1 do
		local running = self._running[index]
		local seconds = math.max(0, now - running.startedAt)
		if not FloodVisual.Step(running.flood, seconds) then
			FloodVisual.End(running.flood)
			table.remove(self._running, index)
		elseif washes and seconds < FloodRules.RushSeconds + WASH_SECONDS * 3 then
			local dome, breach = running.flood.dome, running.flood.breach
			self._decor:Wash(dome, breach, FloodRules.Rush(dome, seconds))
		end
	end
end

-- Dry streets for a new round.
function FloodController:Clear()
	for _, running in self._running do
		FloodVisual.End(running.flood)
	end
	table.clear(self._running)
end

function FloodController:Start()
	table.insert(
		self._connections,
		self._remote.OnClientEvent:Connect(function(order)
			self:_begin(order)
		end)
	)
	local ready = false
	table.insert(
		self._connections,
		Realm.Observe(function(region)
			if not ready and region == WorldPlan.Deep then
				ready = true
				task.spawn(FloodVisual.Preload)
			end
		end)
	)
	table.insert(
		self._connections,
		RunService.PreRender:Connect(function(dt)
			self:_step(dt)
		end)
	)
end

function FloodController:Destroy()
	self:Clear()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
end

return FloodController
