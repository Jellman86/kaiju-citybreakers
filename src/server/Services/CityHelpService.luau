--!strict

-- The cities fight with you. Against a person's kaiju, commanders get help from the
-- cities themselves, the more the fewer they are: what CityHelp says, done once a second here and on the factory's own line
-- (FactoryService). It is also what makes the computer's cities better as a round against a
-- lone kaiju goes on (CityGrowth).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")
local Workspace = game:GetService("Workspace")

local CityGrowth = require(ReplicatedStorage.Shared.CityGrowth)
local CityHelp = require(ReplicatedStorage.Shared.CityHelp)
local LastMinute = require(ReplicatedStorage.Shared.LastMinute)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RunRules = require(ReplicatedStorage.Shared.RunRules)
local SoloTuning = require(ReplicatedStorage.Shared.SoloTuning)

local LOOK_SECONDS = 1

type Links = {
	roundService: any,
	cityCoreService: any,
	turretService: any,
	factoryService: any,
	isKaijuPlayed: () -> boolean,
	-- How good the lone kaiju is by now (SoloTuning).
	getSoloLevel: () -> any,
}

-- When a city's crews next see to a gun, and to its power station or core.
type Crew = { gunAt: number, plateAt: number }

local CityHelpService = {}
CityHelpService.__index = CityHelpService

-- Somebody trying things out in Studio. There is nothing to find here in a real game.
local function tried(name: string): any
	return if RunService:IsStudio() then ServerStorage:GetAttribute(name) else nil
end

function CityHelpService.new(links: Links)
	return setmetatable({
		_links = links,
		_crews = {} :: { [string]: Crew },
		-- What this round brings with it.
		_help = nil :: CityHelp.Help?,
		-- How often the computer's cities have been made better this round.
		_grown = 0,
		_clock = 0,
		_connections = {} :: { RBXScriptConnection },
	}, CityHelpService)
end

-- What a round of this many commanders brings with it, if anything.
function CityHelpService:For(commanders: number, isKaijuPlayed: boolean): CityHelp.Help?
	local forced = tried(CityHelp.Try.Help)
	if type(forced) == "number" and commanders > 0 then
		return CityHelp.For(forced, true)
	end
	return CityHelp.For(commanders, isKaijuPlayed)
end

-- Every commander starts with their factory open and a tank on the line: the first thing to do
-- is to drive it, and the guns teach the rings.
function CityHelpService:OpenFactories()
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) and tried(CityHelp.Try.Factory) ~= false then
			-- Somebody new sits in it the moment it is done. Whoever has played before may want
			-- to do something else first.
			self._links.factoryService:Grant(
				player,
				player:GetAttribute(RunRules.VeteranAttribute) ~= true
			)
		end
	end
end

-- Where a commander of this city is put down as a round starts: beside that tank and not across
-- the city from it. Nil for the hub.
function CityHelpService:StartPlace(cityId: any): CFrame?
	if type(cityId) ~= "string" or tried(CityHelp.Try.Factory) == false then
		return nil
	end
	return self._links.factoryService:StartPlace(cityId)
end

-- Whether there are parts for a gun in this round's supply crates.
function CityHelpService:HasParts(): boolean
	local help: CityHelp.Help? = self._help
	return help ~= nil and help.CrateTiers > 0
end

-- Whoever has opened one gets them put in. Says whether there was a gun to be made better.
function CityHelpService:OpenCrate(player: Player): boolean
	local help: CityHelp.Help? = self._help
	local cityId = player:GetAttribute("AssignedCityId")
	local did = false
	for _ = 1, if help and type(cityId) == "string" then help.CrateTiers else 0 do
		did = self._links.turretService:GrowCity(cityId, true) or did
	end
	return did
end

function CityHelpService:_work(cityId: string, help: CityHelp.Help, now: number)
	local crew = self._crews[cityId]
	if not crew then
		crew = { gunAt = now + help.GunSeconds, plateAt = now + help.PlateSeconds }
		self._crews[cityId] = crew
	end
	-- Asked every time, because it has to see for itself when the building was hit. In the
	-- last minute nobody mends anything for them.
	local share = if now >= crew.plateAt and not LastMinute.IsOn() then help.PlateShare else 0
	if self._links.cityCoreService:CrewPlate(cityId, share, CityHelp.CalmSeconds) then
		crew.plateAt = now + help.PlateSeconds
	end
	if now < crew.gunAt then
		return
	end
	local did = self._links.turretService:CrewWork(cityId, help.GunShare)
	if did then
		crew.gunAt = now + help.GunSeconds
	end
	if did == "Rebuilt" then
		for _, player in Players:GetPlayers() do
			if PlayerRole.IsHuman(player) and player:GetAttribute("AssignedCityId") == cityId then
				player:SetAttribute(CityHelp.MendedAttribute, Workspace:GetServerTimeNow())
			end
		end
	end
end

-- The computer's cities, against a lone kaiju. Says how much more room their factories have.
function CityHelpService:_grow(): number
	local cityCoreService = self._links.cityCoreService
	if not cityCoreService:IsSoloAiCity() then
		return 0
	end
	local seconds = self._links.roundService:GetActiveSeconds()
	seconds += tonumber(tried(CityGrowth.TryAttribute)) or 0
	local pace = SoloTuning.CityPace(self._links.getSoloLevel())
	local cityIds: { string } = cityCoreService:GetActiveCityIds()
	local fallen = 0
	for _, cityId in cityIds do
		fallen += if cityCoreService:IsCityStanding(cityId) then 0 else 1
	end
	-- One at a time, however many are due.
	if self._grown < CityGrowth.Steps(seconds, pace, fallen) then
		self._grown += 1
		for _, cityId in cityIds do
			if cityCoreService:IsCityStanding(cityId) then
				self._links.turretService:GrowCity(cityId)
			end
		end
	end
	return CityGrowth.Room(seconds, pace, fallen)
end

function CityHelpService:_look()
	if self._links.roundService:GetPhase() ~= "Active" then
		self._grown = 0
		self._help = nil
		table.clear(self._crews)
		return
	end
	local cities = {} :: { [string]: boolean }
	local commanders = 0
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) then
			commanders += 1
			local cityId = player:GetAttribute("AssignedCityId")
			if type(cityId) == "string" then
				cities[cityId] = true
			end
		end
	end
	local help = self:For(commanders, self._links.isKaijuPlayed())
	self._help = help
	self._links.factoryService:SetHelp(help, self:_grow())
	if not help then
		return
	end
	local now = os.clock()
	for cityId in cities do
		if self._links.cityCoreService:IsCityStanding(cityId) then
			self:_work(cityId, help, now)
		end
	end
end

function CityHelpService:Start()
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			self._clock += dt
			if self._clock >= LOOK_SECONDS then
				self._clock = 0
				self:_look()
			end
		end)
	)
	if RunService:IsStudio() then
		table.insert(
			self._connections,
			ServerStorage:GetAttributeChangedSignal(CityHelp.Try.Factory):Connect(function()
				if self._links.roundService:GetPhase() == "Active" then
					self:OpenFactories()
				end
			end)
		)
	end
end

function CityHelpService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._crews)
end

return CityHelpService
