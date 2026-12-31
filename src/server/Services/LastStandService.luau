--!strict

-- The last act of a round (LastStandRules): once every city but one has fallen, or the only
-- one has lost its shield, this has that city's wrecked guns put up again, sends free units
-- out to meet the kaiju in waves, and makes the kaiju's big attacks ready. That it is going on
-- is written on ReplicatedStorage, and whoever else has a part in it reads it there: the
-- airbase, the chain, the kaiju's cooldowns, the music and the screen. Once a round at most,
-- and it lasts until the round is over.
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
	healKaiju: (share: number) -> (),
}

-- One that has yet to set out. The first of each wave has a flare go up.
type Coming = { unitId: string, wave: number, isFirst: boolean }

type Stand = {
	cityId: string,
	kind: LastStandRules.Kind,
	startedAt: number,
	-- How many waves have been called up, and who of them has yet to set out.
	called: number,
	coming: { Coming },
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
	local cities = links.cityCoreService:GetActiveCityCount()
	local kind = LastStandRules.KindOf(kaijuPlayer ~= nil, commanders, cities)
	local wrecks = links.turretService:WrecksOf(cityId)
	while #wrecks > LastStandRules.Guns[kind] do
		table.remove(wrecks)
	end
	self._isOpen = false
	self._stand = {
		cityId = cityId,
		kind = kind,
		startedAt = now,
		called = 0,
		coming = {},
		nextUnitAt = now,
		nextTellAt = now,
		wrecks = wrecks,
	}
	-- When it began comes last, because that is what everybody waits for.
	set(ATTRIBUTE.City, cityId)
	set(ATTRIBUTE.Only, if cities == 1 then true else nil)
	set(ATTRIBUTE.At, Workspace:GetServerTimeNow())
	links.factoryService:MarchAll(cityId, LastStandRules.MarchSeconds)
	if kaijuPlayer then
		links.combatService:Recharge(kaijuPlayer)
	elseif kind == "Rescue" then
		links.healKaiju(LastStandRules.RescueHeal)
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
		for index, unitId in LastStandRules.Waves[stand.kind][stand.called] do
			table.insert(
				stand.coming,
				{ unitId = unitId, wave = stand.called, isFirst = index == 1 }
			)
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
		local coming = table.remove(stand.coming, 1) :: Coming
		local from = factoryService:March(
			stand.cityId,
			coming.unitId,
			at,
			places,
			LastStandRules.MarchSeconds,
			coming.wave == 1
		)
		if from and coming.isFirst then
			set(ATTRIBUTE.Flare, from)
		end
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
	local cityId = self:_lastCity()
	local isLaidOpen = cityId ~= nil
		and links.cityCoreService:IsLaidOpen(cityId, LastStandRules.RuinLeft)
	local standing = links.cityCoreService:GetAliveCoreCount()
	if not LastStandRules.IsDue(cities, standing, left, isLaidOpen) then
		self._dueSince = nil
		return
	end
	local since = self._dueSince or now
	self._dueSince = since
	if cityId and now - since >= LastStandRules.After(cities) then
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
	for _, name in
		{ ATTRIBUTE.At, ATTRIBUTE.City, ATTRIBUTE.Only, ATTRIBUTE.Front, ATTRIBUTE.Flare }
	do
		set(name, nil)
	end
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
