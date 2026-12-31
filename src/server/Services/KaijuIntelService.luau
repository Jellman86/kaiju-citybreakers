--!strict

-- Decides whether anyone on the commanders' side can see the kaiju. Towns and
-- cities report it themselves; out in the country it takes a commander or a unit
-- close enough to look.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local KaijuIntel = require(ReplicatedStorage.Shared.KaijuIntel)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PerceptionRules = require(ReplicatedStorage.Shared.PerceptionRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RetreatRules = require(ReplicatedStorage.Shared.RetreatRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local ATTRIBUTE = KaijuIntel.Attribute
local WATCHED = PerceptionRules.Attribute
local STEP_SECONDS = 0.5
local HORIZONTAL = Vector3.new(1, 0, 1)

export type Lookout = { name: string, position: Vector3, sight: number }

local KaijuIntelService = {}
KaijuIntelService.__index = KaijuIntelService

function KaijuIntelService.new(roundService: any)
	local self = setmetatable({}, KaijuIntelService)
	self._roundService = roundService
	self._getLookouts = nil :: (() -> { Lookout })?
	self._folder = nil :: Folder?
	self._connection = nil :: RBXScriptConnection?
	self._accumulator = 0
	self._spotted = false
	self._active = false
	self._position = Vector3.zero
	self._velocity = Vector3.zero
	self._lastSampleAt = -math.huge
	self._seenAt = -math.huge
	self._watchers = {} :: { [string]: { alert: number, noticing: number } }
	self._watched = nil :: Player?
	return self
end

-- Units in the field, supplied by whoever keeps them.
function KaijuIntelService:SetLookoutProvider(provider: () -> { Lookout })
	self._getLookouts = provider
end

-- The last place the kaiju was seen, and whether it is in sight right now.
function KaijuIntelService:Get(): (Vector3?, boolean)
	if not self._active then
		return nil, false
	end
	return self._position, self._spotted
end

-- Last sighting, visibility, estimated horizontal velocity and seconds since last seen.
function KaijuIntelService:GetTracking(): (Vector3?, boolean, Vector3, number)
	if not self._active then
		return nil, false, Vector3.zero, 0
	end
	local now = Workspace:GetServerTimeNow()
	return self._position, self._spotted, self._velocity, math.max(0, now - self._seenAt)
end

-- Tells a player who is the kaiju how many units and guns see them, and how close the
-- next one is to it. Each service reports its own; only what changed is sent.
function KaijuIntelService:ReportWatchers(source: string, alert: number, noticing: number)
	local own = self._watchers[source]
	if not own or own.alert ~= alert or own.noticing ~= noticing then
		self._watchers[source] = { alert = alert, noticing = noticing }
	end
	local seenBy, most = 0, 0
	for _, watcher in self._watchers do
		seenBy += watcher.alert
		most = math.max(most, watcher.noticing)
	end
	local kaiju: Player? = nil
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsKaiju(player) then
			kaiju = player
			break
		end
	end
	local before = self._watched
	if before and before ~= kaiju then
		before:SetAttribute(WATCHED.SeenBy, nil)
		before:SetAttribute(WATCHED.Noticing, nil)
	end
	self._watched = kaiju
	if kaiju then
		if kaiju:GetAttribute(WATCHED.SeenBy) ~= seenBy then
			kaiju:SetAttribute(WATCHED.SeenBy, seenBy)
		end
		if kaiju:GetAttribute(WATCHED.Noticing) ~= most then
			kaiju:SetAttribute(WATCHED.Noticing, most)
		end
	end
end

local function kaijuPosition(): Vector3?
	local body = KaijuLocator.Character()
	local root = if body then body:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if body then body:FindFirstChildOfClass("Humanoid") else nil
	if root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return root.Position
	end
	return nil
end

local function settlementSeeing(position: Vector3): string?
	local plan = WorldPlan.Get()
	for _, group in { plan.cities, plan.towns } do
		local sight = if group == plan.cities
			then KaijuIntel.CityRadar
			else KaijuIntel.SettlementSight
		for _, settlement in group do
			local reach = settlement.radius * 1.1 + sight
			if ((settlement.center - position) * HORIZONTAL).Magnitude < reach then
				return settlement.displayName
			end
		end
	end
	return nil
end

function KaijuIntelService:_seenBy(position: Vector3): string?
	local settlement = settlementSeeing(position)
	if settlement then
		return settlement
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			PlayerRole.IsHuman(player)
			and root
			and root:IsA("BasePart")
			and ((root.Position - position) * HORIZONTAL).Magnitude < KaijuIntel.CommanderSight
		then
			return player.DisplayName
		end
	end
	if self._getLookouts then
		for _, lookout in self._getLookouts() do
			if ((lookout.position - position) * HORIZONTAL).Magnitude < lookout.sight then
				return lookout.name
			end
		end
	end
	-- Hurt and on the run it leaves tracks that nobody could miss, so whoever goes after it
	-- never loses it. The last to have seen it keeps the credit.
	local kaiju = KaijuLocator.Character()
	if
		self._spotted
		and kaiju
		and RetreatRules.IsPrey(kaiju:GetAttribute(RetreatRules.Attribute))
	then
		return tostring((self._folder :: Folder):GetAttribute(ATTRIBUTE.SpottedBy) or "")
	end
	return nil
end

function KaijuIntelService:_step()
	local folder = self._folder :: Folder
	local position = if self._roundService:GetPhase() == "Active" then kaijuPosition() else nil
	if not position then
		if self._active then
			self._active = false
			self._spotted = false
			self._velocity = Vector3.zero
			self._lastSampleAt = -math.huge
			folder:SetAttribute(ATTRIBUTE.Active, false)
			folder:SetAttribute(ATTRIBUTE.Spotted, false)
		end
		return
	end
	local now = Workspace:GetServerTimeNow()
	if not self._active then
		-- Everyone watched it wake up.
		self._active = true
		self._position = position
		self._velocity = Vector3.zero
		self._lastSampleAt = now
		self._seenAt = now
		folder:SetAttribute(ATTRIBUTE.SpottedBy, "")
		folder:SetAttribute(ATTRIBUTE.SeenAt, now)
		folder:SetAttribute(ATTRIBUTE.Position, position)
		folder:SetAttribute(ATTRIBUTE.Active, true)
	end
	local watcher = self:_seenBy(position)
	if watcher then
		self._seenAt = now
	end
	local spotted = now - self._seenAt <= KaijuIntel.LingerSeconds
	if spotted then
		local dt = now - self._lastSampleAt
		if dt >= 0.1 and dt <= 4 then
			local observed = ((position - self._position) * HORIZONTAL) / dt
			-- Smooth velocity so a single stutter does not flip scout search headings.
			self._velocity = self._velocity:Lerp(observed, 0.45)
		end
		self._lastSampleAt = now
		self._position = position
		folder:SetAttribute(ATTRIBUTE.Position, position)
		folder:SetAttribute(ATTRIBUTE.SeenAt, now)
	end
	if watcher and not self._spotted then
		folder:SetAttribute(ATTRIBUTE.SpottedBy, watcher)
	end
	self._spotted = spotted
	folder:SetAttribute(ATTRIBUTE.Spotted, spotted)
end

function KaijuIntelService:Start()
	local folder = Instance.new("Folder")
	folder.Name = KaijuIntel.FolderName
	local units = Instance.new("Folder")
	units.Name = KaijuIntel.UnitsName
	units.Parent = folder
	folder.Parent = ReplicatedStorage
	self._folder = folder
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._accumulator += dt
		if self._accumulator >= STEP_SECONDS then
			self._accumulator = 0
			self:_step()
		end
	end)
end

function KaijuIntelService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return KaijuIntelService
