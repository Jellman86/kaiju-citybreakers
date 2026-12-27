--!strict

-- Sends a few of the computer's kaiju's young into each commander's city while the kaiju
-- itself is still busy with the towns (EarlyRaid). Nobody who plays the kaiju gets any of
-- this: they have a pack of their own to call.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local EarlyRaid = require(ReplicatedStorage.Shared.EarlyRaid)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local HORIZONTAL = Vector3.new(1, 0, 1)
local LOOK_SECONDS = 1
-- A city's last streets lie outside its circle.
local OUTSKIRTS = 160
-- How long the rest of a wave may take to find room before it stays at home.
local COMING_SECONDS = 45

type Callbacks = {
	isComputers: () -> boolean,
	-- Has one come up at each of those places for that commander. Says how many did, and
	-- whether there are as many about as there may be.
	send: (places: { Vector3 }, player: Player) -> (number, boolean),
}

local RaidService = {}
RaidService.__index = RaidService

function RaidService.new(roundService: any, callbacks: Callbacks)
	return setmetatable({
		_roundService = roundService,
		_callbacks = callbacks,
		-- How many waves each commander has had.
		_waves = {} :: { [Player]: number },
		-- Where the rest of a wave is still to come up. One a second makes a fight of it;
		-- a single gun mows down a row of them.
		_coming = {} :: { [Player]: { places: { Vector3 }, till: number } },
		_clock = 0,
		_connection = nil :: RBXScriptConnection?,
	}, RaidService)
end

-- The guns this city holds, leaving out the two its power station came with, and the one
-- nearest the middle of it.
local function gunsOf(city: WorldPlan.CityPlan): (number, Vector3?)
	local count = 0
	local nearest: Vector3? = nil
	local shortest = math.huge
	for _, gun in CollectionService:GetTagged(TurretContract.Tag) do
		if
			not gun:IsA("Model")
			or gun:GetAttribute(TurretContract.Attribute.OwnerTeam) ~= PlayerRole.Human
			or gun:GetAttribute(TurretContract.Attribute.GuardsStation) == true
			or (tonumber(gun:GetAttribute(TurretContract.Attribute.Health)) or 0) <= 0
		then
			continue
		end
		local position = gun:GetPivot().Position
		local distance = ((position - city.center) * HORIZONTAL).Magnitude
		if distance < city.radius + OUTSKIRTS then
			count += 1
			if distance < shortest then
				nearest, shortest = position, distance
			end
		end
	end
	return count, nearest
end

function RaidService:_look()
	if self._roundService:GetPhase() ~= "Active" or not self._callbacks.isComputers() then
		table.clear(self._waves)
		table.clear(self._coming)
		return
	end
	for player, coming in self._coming do
		local place = table.remove(coming.places)
		if not place or os.clock() > coming.till or not PlayerRole.IsHuman(player) then
			self._coming[player] = nil
		else
			local _, isFull = self._callbacks.send({ place }, player)
			if isFull then
				-- With as many about as there may be, it waits for one of them to go.
				table.insert(coming.places, place)
			end
		end
	end
	local kaiju = KaijuLocator.Character()
	if not kaiju then
		return
	end
	local from = kaiju:GetPivot().Position
	local elapsed = self._roundService:GetActiveSeconds()
	for _, player in Players:GetPlayers() do
		local wave = EarlyRaid.Waves[(self._waves[player] or 0) + 1]
		local cityId = player:GetAttribute("AssignedCityId")
		local city = if type(cityId) == "string" then WorldPlan.CityById(cityId) else nil
		if not wave or not city or not PlayerRole.IsHuman(player) then
			continue
		end
		local guns, gun = gunsOf(city)
		local when = EarlyRaid.When(wave, elapsed, guns)
		if when == "Wait" then
			continue
		end
		if when == "Missed" then
			self._waves[player] = (self._waves[player] or 0) + 1
			continue
		elseif
			((from - city.center) * HORIZONTAL).Magnitude < city.radius + EarlyRaid.KaijuNear
		then
			-- It may well move on before it is too late for this one.
			continue
		end
		-- Where they are, so that they see it happen; the city they left behind otherwise.
		local character = player.Character
		local at = if character then character:GetPivot().Position else nil
		if not at or ((at - city.center) * HORIZONTAL).Magnitude > city.radius + OUTSKIRTS then
			at = gun or city.center
		end
		local places =
			EarlyRaid.Places(WorldPlan.Get().streets, city.cityId, at :: Vector3, from, wave.count)
		local first = table.remove(places)
		if first and self._callbacks.send({ first }, player) > 0 then
			self._waves[player] = (self._waves[player] or 0) + 1
			self._coming[player] = { places = places, till = os.clock() + COMING_SECONDS }
			player:SetAttribute(EarlyRaid.Attribute, Workspace:GetServerTimeNow())
		end
	end
end

function RaidService:Start()
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= LOOK_SECONDS then
			self._clock = 0
			self:_look()
		end
	end)
end

function RaidService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	table.clear(self._waves)
	table.clear(self._coming)
end

return RaidService
