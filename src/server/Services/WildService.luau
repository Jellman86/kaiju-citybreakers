--!strict

-- Wakes the wild places one at a time and sees who gets to each of them first
-- (WildRules). Everything that is said about it is an attribute on one folder; clients
-- draw the rest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WildLayout = require(ReplicatedStorage.Shared.World.WildLayout)
local WildRules = require(ReplicatedStorage.Shared.WildRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local STEP_SECONDS = 0.2
local ATTRIBUTE = WildRules.Attribute

export type Callbacks = {
	onKaiju: () -> (),
	onCommanders: (holders: { Player }) -> (),
}

local WildService = {}
WildService.__index = WildService

function WildService.new(roundService: any, callbacks: Callbacks)
	local folder = Instance.new("Folder")
	folder.Name = WildRules.FolderName
	folder.Parent = ReplicatedStorage
	local self = setmetatable({
		_roundService = roundService,
		_callbacks = callbacks,
		_folder = folder,
		_solids = nil :: Folder?,
		_ids = {} :: { string },
		_running = false,
		_awake = nil :: WorldPlan.WildPlace?,
		_last = nil :: string?,
		_wakeAt = math.huge,
		_sleepAt = math.huge,
		_kaiju = 0,
		_commanders = 0,
		_accumulator = 0,
		_connection = nil :: RBXScriptConnection?,
	}, WildService)
	folder:SetAttribute(ATTRIBUTE.LastCount, 0)
	self:_publish()
	return self
end

function WildService:_set(name: string, value: any)
	if self._folder:GetAttribute(name) ~= value then
		self._folder:SetAttribute(name, value)
	end
end

function WildService:_publish()
	local awake: WorldPlan.WildPlace? = self._awake
	self:_set(ATTRIBUTE.Awake, if awake then awake.id else "")
	-- Whole hundredths: nobody can see less, and it is sent to everybody.
	self:_set(ATTRIBUTE.Kaiju, math.floor(self._kaiju * 100 + 0.5) / 100)
	self:_set(ATTRIBUTE.Commanders, math.floor(self._commanders * 100 + 0.5) / 100)
end

-- What stands in a place can be walked into, but not broken.
function WildService:_build()
	local solids = Instance.new("Folder")
	solids.Name = "WildSolids"
	for _, place in WorldPlan.WildPlaces do
		for _, solid in WildLayout.Solids(place) do
			local part = Instance.new("Part")
			part.Name = place.id
			part.Shape = if solid.round then Enum.PartType.Cylinder else Enum.PartType.Block
			part.Size = solid.size
			part.CFrame = solid.frame
			part.Anchored = true
			part.CanTouch = false
			part.Transparency = 1
			part.Material = Enum.Material.Rock
			part.CastShadow = false
			part.Parent = solids
		end
	end
	solids.Parent = Workspace
	self._solids = solids
end

-- A new round, on the map called `mapId`.
function WildService:Begin(mapId: string)
	self:Clear()
	table.clear(self._ids)
	for _, place in WorldPlan.WildPlacesOf(mapId) do
		table.insert(self._ids, place.id)
	end
	self._last = nil
	self._running = true
	self._wakeAt = os.clock() + WildRules.FirstAfterSeconds
end

function WildService:Clear()
	self._running = false
	self._awake = nil
	self._kaiju, self._commanders = 0, 0
	self._wakeAt, self._sleepAt = math.huge, math.huge
	self:_set(ATTRIBUTE.Contested, false)
	self:_publish()
end

-- The place that is awake, and for how much longer.
function WildService:GetAwake(): (WorldPlan.WildPlace?, number)
	return self._awake, self._sleepAt - os.clock()
end

function WildService:_wake(id: string, now: number)
	local place = WorldPlan.WildPlace(id)
	if not place then
		return
	end
	self._awake = place
	self._last = id
	self._kaiju, self._commanders = 0, 0
	self._sleepAt = now + WildRules.AwakeSeconds
	local clock = Workspace:GetServerTimeNow()
	self:_set(ATTRIBUTE.Since, clock)
	self:_set(ATTRIBUTE.Until, clock + WildRules.AwakeSeconds)
	self:_publish()
end

function WildService:_finish(side: WildRules.Side, now: number)
	local place: WorldPlan.WildPlace? = self._awake
	if not place then
		return
	end
	self._awake = nil
	self._kaiju, self._commanders = 0, 0
	self._sleepAt = math.huge
	self._wakeAt = now + WildRules.RestSeconds
	self:_set(ATTRIBUTE.LastPlace, place.id)
	self:_set(ATTRIBUTE.LastSide, side)
	self:_set(ATTRIBUTE.Contested, false)
	self:_publish()
	self:_set(ATTRIBUTE.LastCount, (self._folder:GetAttribute(ATTRIBUTE.LastCount) or 0) + 1)
end

-- Commanders on their own feet in the ring.
local function holdersOf(place: WorldPlan.WildPlace): { Player }
	local holders = {} :: { Player }
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if
			root
			and root:IsA("BasePart")
			and humanoid
			and humanoid.Health > 0
			and PlayerRole.IsHuman(player)
			and VehicleContract.IsOnFoot(player)
			and math.abs(root.Position.Y - place.center.Y) < WildRules.CommanderCeiling
			and WildRules.IsInRing(place.center, root.Position, WildRules.CommanderRadius)
		then
			table.insert(holders, player)
		end
	end
	return holders
end

function WildService:_nearestToKaiju(): string?
	local kaiju = KaijuLocator.Character()
	if not kaiju then
		return nil
	end
	local where = kaiju:GetPivot().Position * Vector3.new(1, 0, 1)
	local nearest: string? = nil
	local shortest = math.huge
	for _, id in self._ids do
		local place = WorldPlan.WildPlace(id)
		local away = if place
			then (place.center * Vector3.new(1, 0, 1) - where).Magnitude
			else math.huge
		if away < shortest then
			nearest, shortest = id, away
		end
	end
	return nearest
end

function WildService:_step(dt: number, now: number)
	local place: WorldPlan.WildPlace? = self._awake
	if not place then
		if now < self._wakeAt then
			return
		end
		local _, left = self._roundService:GetActiveSeconds()
		if left < WildRules.LastCallSeconds then
			return
		end
		local id = WildRules.Next(self._ids, self._last, self:_nearestToKaiju(), function(count)
			return math.random(count)
		end)
		if id then
			self:_wake(id, now)
		end
		return
	end
	local kaiju = KaijuLocator.Character()
	local root = kaiju and kaiju:FindFirstChild("HumanoidRootPart")
	local humanoid = kaiju and kaiju:FindFirstChildOfClass("Humanoid")
	local where = if root
			and root:IsA("BasePart")
			and humanoid
			and humanoid.Health > 0
		then root.Position
		else nil
	local isHome = where ~= nil and WildRules.IsInRing(place.center, where, WildRules.KaijuRadius)
	local holders = holdersOf(place)
	local contested = where ~= nil
		and WildRules.IsInRing(place.center, where, WildRules.ContestRadius)
	self._kaiju = WildRules.AdvanceKaiju(self._kaiju, isHome, dt)
	self._commanders = WildRules.AdvanceCommanders(self._commanders, #holders, contested, dt)
	self:_set(ATTRIBUTE.Contested, contested and #holders > 0)
	if self._kaiju >= 1 then
		self:_finish("Kaiju", now)
		self._callbacks.onKaiju()
	elseif self._commanders >= 1 then
		self:_finish("Commander", now)
		self._callbacks.onCommanders(holders)
	elseif now >= self._sleepAt and not isHome and #holders == 0 then
		-- It waits for whoever is in the ring already.
		self:_finish("Nobody", now)
	else
		self:_publish()
	end
end

function WildService:Start()
	self:_build()
	self._connection = RunService.Heartbeat:Connect(function(dt)
		if not self._running or self._roundService:GetPhase() ~= "Active" then
			self._accumulator = 0
			return
		end
		self._accumulator += dt
		if self._accumulator >= STEP_SECONDS then
			local step = math.min(self._accumulator, 0.5)
			self._accumulator = 0
			self:_step(step, os.clock())
		end
	end)
end

function WildService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self:Clear()
	if self._solids then
		self._solids:Destroy()
		self._solids = nil
	end
	self._folder:Destroy()
end

return WildService
