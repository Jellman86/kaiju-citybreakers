--!strict

-- Plays a broken dome on this device: the glass, the sea coming in or on the moon the air
-- going out, what it does to the cars and trees, and a warning to whoever is in its way.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AirVisual = require(script.Parent.Parent.Effects.AirVisual)
local DeepScene = require(script.Parent.Parent.World.DeepScene)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local FloodVisual = require(script.Parent.Parent.Effects.FloodVisual)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Realm = require(script.Parent.Parent.World.Realm)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

-- From further off than this there is only the far side of a dome to look at.
local SEEN = 1500
local WASH_SECONDS = 0.08

-- One or the other.
type Running = {
	flood: FloodVisual.Flood?,
	leak: AirVisual.Leak?,
	dome: FloodRules.Dome,
	breach: Vector3,
	startedAt: number,
}

local function finish(running: Running)
	if running.flood then
		FloodVisual.End(running.flood)
	elseif running.leak then
		AirVisual.End(running.leak)
	end
end

local function step(running: Running, seconds: number): boolean
	if running.flood then
		return FloodVisual.Step(running.flood, seconds)
	end
	return running.leak ~= nil and AirVisual.Step(running.leak, seconds)
end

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

function FloodController:_say(city: WorldPlan.CityPlan, whom: string)
	if city.region == WorldPlan.Moon.id then
		self._intel:AirRushesOut(whom)
	else
		self._intel:SeaBreaksIn(whom)
	end
end

function FloodController:_warn(city: WorldPlan.CityPlan)
	local player = Players.LocalPlayer
	if PlayerRole.IsKaiju(player) then
		self:_say(city, "Kaiju")
		return
	elseif not PlayerRole.IsHuman(player) then
		return
	end
	local character = player.Character
	local offset = if character then character:GetPivot().Position - city.center else nil
	if offset and Vector2.new(offset.X, offset.Z).Magnitude < WorldPlan.DomeRadius then
		self:_say(city, "Here")
	elseif player:GetAttribute("AssignedCityId") == city.cityId then
		self:_say(city, "Home")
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
	local breach = FloodRules.Breach(dome, order.giant)
	table.insert(self._running, {
		flood = if dome.airless then nil else FloodVisual.Begin(dome, breach),
		leak = if dome.airless then AirVisual.Begin(dome, breach) else nil,
		dome = dome,
		breach = breach,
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
		if not step(running, seconds) then
			finish(running)
			table.remove(self._running, index)
		elseif
			washes
			and seconds
				< (if running.dome.airless
					then FloodRules.LeavingSeconds
					else FloodRules.RushSeconds + WASH_SECONDS * 3)
		then
			self._decor:Wash(
				running.dome,
				running.breach,
				FloodRules.Rush(running.dome, seconds),
				running.startedAt
			)
		end
	end
end

-- Dry streets for a new round.
function FloodController:Clear()
	for _, running in self._running do
		finish(running)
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
