--!strict

-- Sees who gets to each treasure first (TreasureRules) and says what became of it on one
-- folder of attributes. What the prize then does is up to whoever made this.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local RingWatch = require(script.Parent.Parent.World.RingWatch)
local TreasureRules = require(ReplicatedStorage.Shared.TreasureRules)
local WildRules = require(ReplicatedStorage.Shared.WildRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local STEP_SECONDS = 0.2
local ATTRIBUTE = TreasureRules.Attribute

export type Callbacks = {
	onKaiju: (place: WorldPlan.WildPlace) -> (),
	onCommander: (place: WorldPlan.WildPlace, player: Player) -> (),
}
type Site = {
	place: WorldPlan.WildPlace,
	state: Configuration,
	open: boolean,
	kaiju: number,
	commanders: number,
	-- The commander who has been in the ring longest: it goes to them.
	first: Player?,
}

local TreasureService = {}
TreasureService.__index = TreasureService

function TreasureService.new(roundService: any, callbacks: Callbacks)
	local folder = Instance.new("Folder")
	folder.Name = TreasureRules.FolderName
	local sites = {} :: { Site }
	for _, place in WorldPlan.WildPlaces do
		if place.prize then
			local state = Instance.new("Configuration")
			state.Name = place.id
			state:SetAttribute(ATTRIBUTE.Open, false)
			state.Parent = folder
			table.insert(sites, {
				place = place,
				state = state,
				open = false,
				kaiju = 0,
				commanders = 0,
				first = nil,
			})
		end
	end
	folder.Parent = ReplicatedStorage
	return setmetatable({
		_roundService = roundService,
		_callbacks = callbacks,
		_folder = folder,
		_sites = sites,
		_running = false,
		_accumulator = 0,
		_connection = nil :: RBXScriptConnection?,
	}, TreasureService)
end

local function set(site: Site, name: string, value: any)
	if site.state:GetAttribute(name) ~= value then
		site.state:SetAttribute(name, value)
	end
end

local function publish(site: Site)
	-- Whole hundredths: nobody can see less, and it is sent to everybody.
	set(site, ATTRIBUTE.Kaiju, math.floor(site.kaiju * 100 + 0.5) / 100)
	set(site, ATTRIBUTE.Commanders, math.floor(site.commanders * 100 + 0.5) / 100)
end

local function reset(site: Site, open: boolean)
	site.open, site.kaiju, site.commanders, site.first = open, 0, 0, nil
	set(site, ATTRIBUTE.TakenBy, nil)
	set(site, ATTRIBUTE.TakenByUser, nil)
	set(site, ATTRIBUTE.Contested, false)
	publish(site)
	set(site, ATTRIBUTE.Open, open)
end

-- A new round, on the map called `mapId`.
function TreasureService:Begin(mapId: string)
	for _, site in self._sites do
		reset(site, site.place.region == mapId)
	end
	self._running = true
end

function TreasureService:Clear()
	self._running = false
	for _, site in self._sites do
		reset(site, false)
	end
end

function TreasureService:_take(site: Site, side: TreasureRules.Side, player: Player?)
	site.open = false
	site.kaiju, site.commanders = 0, 0
	set(site, ATTRIBUTE.Contested, false)
	set(site, ATTRIBUTE.TakenByUser, if player then player.UserId else nil)
	set(site, ATTRIBUTE.TakenBy, side)
	publish(site)
	set(site, ATTRIBUTE.Open, false)
end

function TreasureService:_step(site: Site, kaiju: Vector3?, dt: number)
	local center = site.place.center
	local holders =
		RingWatch.Commanders(center, TreasureRules.CommanderRadius, TreasureRules.CommanderCeiling)
	if not site.first or not table.find(holders, site.first) then
		-- What the last one did does not count for the next.
		if site.first and #holders > 0 then
			site.commanders = 0
		end
		site.first = holders[1]
	end
	local isHere = kaiju ~= nil and WildRules.IsInRing(center, kaiju, TreasureRules.KaijuRadius)
	local contested = kaiju ~= nil
		and WildRules.IsInRing(center, kaiju, TreasureRules.ContestRadius)
	site.kaiju = TreasureRules.Advance(site.kaiju, isHere, false, TreasureRules.KaijuSeconds, dt)
	site.commanders = TreasureRules.Advance(
		site.commanders,
		#holders > 0,
		contested,
		TreasureRules.CommanderSeconds,
		dt
	)
	set(site, ATTRIBUTE.Contested, contested and #holders > 0)
	local first = site.first
	if site.kaiju >= 1 then
		self:_take(site, "Kaiju")
		self._callbacks.onKaiju(site.place)
	elseif site.commanders >= 1 and first then
		self:_take(site, "Commander", first)
		self._callbacks.onCommander(site.place, first)
	else
		publish(site)
	end
end

-- The nearest one still to be had, once the computer's kaiju may have it.
function TreasureService:ForComputer(from: Vector3): WorldPlan.WildPlace?
	local running = self._roundService:GetActiveSeconds()
	if not self._running or running < TreasureRules.ComputerFromSeconds then
		return nil
	end
	local best: WorldPlan.WildPlace? = nil
	local shortest = math.huge
	for _, site in self._sites do
		local away = ((site.place.center - from) * Vector3.new(1, 0, 1)).Magnitude
		if site.open and away < shortest then
			best, shortest = site.place, away
		end
	end
	return best
end

function TreasureService:Start()
	self._connection = RunService.Heartbeat:Connect(function(dt)
		if not self._running or self._roundService:GetPhase() ~= "Active" then
			self._accumulator = 0
			return
		end
		self._accumulator += dt
		if self._accumulator < STEP_SECONDS then
			return
		end
		local step = math.min(self._accumulator, 0.5)
		self._accumulator = 0
		local kaiju = RingWatch.Kaiju()
		for _, site in self._sites do
			if site.open then
				self:_step(site, kaiju, step)
			end
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		for _, site in self._sites do
			if site.first == player then
				site.first = nil
			end
		end
	end)
end

function TreasureService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self:Clear()
	self._folder:Destroy()
end

return TreasureService
