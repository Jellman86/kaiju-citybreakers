--!strict

-- The last act of a round (LastStandRules): once every city but one has fallen, this has that
-- city's wrecked guns put up again, sends free units out to meet the kaiju in waves, and makes
-- the kaiju's big attacks ready. That it is going on is written on ReplicatedStorage, and
-- whoever else has a part in it reads it there: the airbase, the chain, the kaiju's cooldowns,
-- the music and the screen. Once a round at most, and it lasts until the round is over.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

local ATTRIBUTE = LastStandRules.Attribute
local LOOK_SECONDS = 0.4
-- The place of the first of them is sent to every screen, so not for every step it takes.
local FRONT_STEP = 12

type Links = {
	roundService: any,
	cityCoreService: any,
	turretService: any,
	factoryService: any,
	combatService: any,
	getKaijuPlayer: () -> Player?,
}

type Stand = {
	cityId: string,
	kind: LastStandRules.Kind,
	startedAt: number,
	-- How many waves have been called up, and who of them has yet to set out.
	called: number,
	coming: { string },
	nextUnitAt: number,
	nextTellAt: number,
	-- The city's guns that lay in ruins when it began.
	wrecks: { Model },
}

local LastStandService = {}
LastStandService.__index = LastStandService

function LastStandService.new(links: Links)
	return setmetatable({
		_links = links,
		-- Whether there may still be one in this round.
		_isOpen = false,
		-- Since when there has been only one city left.
		_dueSince = nil :: number?,
		_stand = nil :: Stand?,
		_clock = 0,
		_connection = nil :: RBXScriptConnection?,
	}, LastStandService)
end

local function set(name: string, value: any)
	if ReplicatedStorage:GetAttribute(name) ~= value then
		ReplicatedStorage:SetAttribute(name, value)
	end
end

-- Where the commanders are, and how many there are with one in that city.
local function commandersIn(cityId: string): ({ Vector3 }, number, boolean)
	local places = {} :: { Vector3 }
	local count, isHeld = 0, false
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) then
			count += 1
			isHeld = isHeld or player:GetAttribute("AssignedCityId") == cityId
			local character = player.Character
			if character then
				table.insert(places, character:GetPivot().Position)
			end
		end
	end
	return places, count, isHeld
end

function LastStandService:_lastCity(): string?
	local cityCoreService = self._links.cityCoreService
	for _, cityId in cityCoreService:GetActiveCityIds() do
		if cityCoreService:IsCityStanding(cityId) then
			return cityId
		end
	end
	return nil
end

function LastStandService:_start(cityId: string, now: number)
	local links = self._links
	local kaijuPlayer = links.getKaijuPlayer()
	local _, commanders = commandersIn(cityId)
	self._isOpen = false
	self._stand = {
		cityId = cityId,
		kind = LastStandRules.KindOf(kaijuPlayer ~= nil, commanders),
		startedAt = now,
		called = 0,
		coming = {},
		nextUnitAt = now,
		nextTellAt = now,
		wrecks = links.turretService:WrecksOf(cityId),
	}
	-- When it began comes last, because that is what everybody waits for.
	set(ATTRIBUTE.City, cityId)
	set(ATTRIBUTE.At, Workspace:GetServerTimeNow())
	links.factoryService:MarchAll(cityId, LastStandRules.MarchSeconds)
	if kaijuPlayer then
		links.combatService:Recharge(kaijuPlayer)
	end
end

function LastStandService:_go(stand: Stand, now: number)
	local links = self._links
	local places, _, isHeld = commandersIn(stand.cityId)
	-- One gun at a time, all along the street. Those the kaiju stands beside have to wait.
	if now - stand.startedAt < LastStandRules.MarchSeconds then
		for index, wreck in stand.wrecks do
			if links.turretService:RaiseWreck(wreck, not isHeld) then
				table.remove(stand.wrecks, index)
				break
			end
		end
	end
	local due = LastStandRules.WavesBy(stand.kind, now - stand.startedAt)
	while stand.called < due do
		stand.called += 1
		for _, unitId in LastStandRules.Waves[stand.kind][stand.called] do
			table.insert(stand.coming, unitId)
		end
	end
	local kaiju = KaijuLocator.Character()
	if not kaiju then
		return
	end
	local at = kaiju:GetPivot().Position
	local factoryService = links.factoryService
	if
		#stand.coming > 0
		and now >= stand.nextUnitAt
		and factoryService:CountAlive() < LastStandRules.MostAlive
	then
		stand.nextUnitAt = now + LastStandRules.UnitSeconds
		local unitId = table.remove(stand.coming, 1) :: string
		factoryService:March(stand.cityId, unitId, at, places, LastStandRules.MarchSeconds)
	end
	if now >= stand.nextTellAt then
		stand.nextTellAt = now + LastStandRules.TellSeconds
		factoryService:TellMarchers(at)
	end
	local front = factoryService:MarchersAt(at, LastStandRules.FrontNear)
	local before = ReplicatedStorage:GetAttribute(ATTRIBUTE.Front)
	if not front or typeof(before) ~= "Vector3" or (front - before).Magnitude > FRONT_STEP then
		set(ATTRIBUTE.Front, front)
	end
end

function LastStandService:_look()
	local links = self._links
	if links.roundService:GetPhase() ~= "Active" then
		return
	end
	local now = os.clock()
	local stand = self._stand
	if stand then
		self:_go(stand, now)
		return
	elseif not self._isOpen then
		return
	end
	local _, left = links.roundService:GetActiveSeconds()
	local cities = links.cityCoreService:GetActiveCityCount()
	if not LastStandRules.IsDue(cities, links.cityCoreService:GetAliveCoreCount(), left) then
		self._dueSince = nil
		return
	end
	local since = self._dueSince or now
	self._dueSince = since
	local cityId = self:_lastCity()
	if cityId and now - since >= LastStandRules.AfterSeconds then
		self:_start(cityId, now)
	end
end

-- A round has begun, and there may be one in it.
function LastStandService:Begin()
	self:Clear()
	self._isOpen = true
end

-- The round is decided or over. Whatever was sent goes with the rest of the units.
function LastStandService:Clear()
	self._isOpen = false
	self._dueSince = nil
	self._stand = nil
	set(ATTRIBUTE.At, nil)
	set(ATTRIBUTE.City, nil)
	set(ATTRIBUTE.Front, nil)
end

function LastStandService:Start()
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= LOOK_SECONDS then
			self._clock = 0
			self:_look()
		end
	end)
end

function LastStandService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self:Clear()
end

return LastStandService
