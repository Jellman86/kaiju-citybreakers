--!strict

-- Gives commanders something to go out for: crates of build points that land in
-- the streets of their own city. Touching one is enough, on foot or in a
-- vehicle, and the kaiju can flatten it first.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local SupplyContract = require(ReplicatedStorage.Shared.SupplyContract)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local ATTRIBUTE = SupplyContract.Attribute
local STATE = SupplyContract.State
local STEP_SECONDS = 0.2
local PLACEMENT_ATTEMPTS = 24
local CRATE_SPACING = 60
local GUN_CLEARANCE = 26
-- Long enough for every client to show what happened to it.
local FAREWELL_SECONDS = 3
local FLAT = Vector3.new(1, 0, 1)

type Drop = {
	record: Configuration,
	position: Vector3,
	landsAt: number,
	-- Whom a crate was sent to. A rock is nobody's.
	commander: Player?,
	points: number,
	lifetime: number,
	-- Once, when it comes down.
	onLanded: (() -> ())?,
}

-- What else is in a crate: whether there is anything, and what opening it does.
type Parts = { has: () -> boolean, open: (player: Player) -> boolean }

local SupplyDropService = {}
SupplyDropService.__index = SupplyDropService

function SupplyDropService.new(
	roundService: any,
	economyService: any,
	isCityStanding: (cityId: string) -> boolean,
	onCrushed: (isRock: boolean) -> ()
)
	local self = setmetatable({}, SupplyDropService)
	self._roundService = roundService
	self._economyService = economyService
	self._isCityStanding = isCityStanding
	self._onCrushed = onCrushed
	self._parts = nil :: Parts?
	-- Made at once, because clients look for it before the island is finished.
	self._folder = SupplyContract.GetFolder()
	self._drops = {} :: { Drop }
	self._nextDropAt = {} :: { [Player]: number }
	self._random = Random.new()
	self._serial = 0
	self._clock = 0
	self._connections = {} :: { RBXScriptConnection }
	return self
end

function SupplyDropService:SetParts(parts: Parts)
	self._parts = parts
end

local function livingRoot(character: Model?): BasePart?
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return root
	end
	return nil
end

function SupplyDropService:_findSpot(cityId: string, commander: Vector3, kaiju: Vector3?): Vector3?
	local city = WorldPlan.CityById(cityId)
	if not city then
		return nil
	end
	-- Measure the trip from the commander only while they are at home.
	local from = if ((commander - city.center) * FLAT).Magnitude < city.radius * 1.3
		then commander
		else city.hub.Position
	local streets = {} :: { WorldPlan.StreetPlan }
	for _, street in WorldPlan.Get().streets do
		if street.cityId == cityId then
			table.insert(streets, street)
		end
	end
	if #streets == 0 then
		return nil
	end
	for _ = 1, PLACEMENT_ATTEMPTS do
		local street = streets[self._random:NextInteger(1, #streets)]
		local spot = street.from:Lerp(street.to, self._random:NextNumber(0.25, 0.75))
		local travel = ((spot - from) * FLAT).Magnitude
		local clear = travel >= SupplyContract.MinimumTravel
			and travel <= SupplyContract.MaximumTravel
			and (not kaiju or ((spot - kaiju) * FLAT).Magnitude >= SupplyContract.KaijuClearance)
		for _, drop in self._drops do
			if ((drop.position - spot) * FLAT).Magnitude < CRATE_SPACING then
				clear = false
			end
		end
		for _, gun in CollectionService:GetTagged(TurretContract.Tag) do
			if
				gun:IsA("Model")
				and ((gun:GetPivot().Position - spot) * FLAT).Magnitude < GUN_CLEARANCE
			then
				clear = false
			end
		end
		if clear then
			return spot
		end
	end
	return nil
end

function SupplyDropService:_record(
	position: Vector3,
	landsAt: number,
	points: number
): Configuration
	self._serial += 1
	local record = Instance.new("Configuration")
	record.Name = `Supply{self._serial}`
	record:SetAttribute(ATTRIBUTE.Position, position)
	record:SetAttribute(ATTRIBUTE.LandsAt, landsAt)
	record:SetAttribute(ATTRIBUTE.Points, points * RoundTwist.PointTimes())
	record:SetAttribute(ATTRIBUTE.State, STATE.Open)
	return record
end

function SupplyDropService:_drop(commander: Player, cityId: string, position: Vector3)
	local landsAt = workspace:GetServerTimeNow() + SupplyContract.FallSeconds
	local record = self:_record(position, landsAt, SupplyContract.Points)
	record:SetAttribute(ATTRIBUTE.CityId, cityId)
	local parts: Parts? = self._parts
	record:SetAttribute(ATTRIBUTE.Parts, parts ~= nil and parts.has())
	record.Parent = self._folder
	table.insert(self._drops, {
		record = record,
		position = position,
		landsAt = landsAt,
		commander = commander,
		points = SupplyContract.Points,
		lifetime = SupplyContract.LifetimeSeconds,
	})
end

-- A rock from the sky (TwistService). It comes down hard, and is worth something to
-- whoever gets to it first: the kaiju eats it, a commander is paid for it.
function SupplyDropService:DropRock(position: Vector3, onLanded: () -> ())
	local rock = RoundTwist.Rock
	local landsAt = workspace:GetServerTimeNow() + rock.fallSeconds
	local record = self:_record(position, landsAt, rock.points)
	record:SetAttribute(ATTRIBUTE.Kind, SupplyContract.Rock)
	record.Parent = self._folder
	table.insert(self._drops, {
		record = record,
		position = position,
		landsAt = landsAt,
		points = rock.points,
		lifetime = rock.restSeconds,
		onLanded = onLanded,
	})
end

local function isRock(drop: Drop): boolean
	return drop.commander == nil
end

function SupplyDropService:CountRocks(): number
	local count = 0
	for _, drop in self._drops do
		if isRock(drop) then
			count += 1
		end
	end
	return count
end

function SupplyDropService:_close(index: number, state: string, collector: Player?)
	local drop = table.remove(self._drops, index)
	if not drop then
		return
	end
	if collector then
		drop.record:SetAttribute(ATTRIBUTE.CollectorUserId, collector.UserId)
	end
	drop.record:SetAttribute(ATTRIBUTE.State, state)
	task.delay(FAREWELL_SECONDS, function()
		drop.record:Destroy()
	end)
end

function SupplyDropService:_schedule(now: number, kaiju: Vector3?)
	for _, player in Players:GetPlayers() do
		local root = if PlayerRole.IsHuman(player) then livingRoot(player.Character) else nil
		local cityId = player:GetAttribute("AssignedCityId")
		if not root or type(cityId) ~= "string" or not self._isCityStanding(cityId) then
			continue
		end
		local dueAt = self._nextDropAt[player]
		if not dueAt then
			self._nextDropAt[player] = now + SupplyContract.FirstDelaySeconds
			continue
		elseif now < dueAt then
			continue
		end
		local waiting = 0
		for _, drop in self._drops do
			if drop.commander == player then
				waiting += 1
			end
		end
		local interval = if self._roundService:GetStage() == "Siege"
			then SupplyContract.SiegeIntervalSeconds
			else SupplyContract.MobilizationIntervalSeconds
		self._nextDropAt[player] = now + interval
		if waiting < SupplyContract.MaximumPerCommander then
			local spot = self:_findSpot(cityId, root.Position, kaiju)
			if spot then
				self:_drop(player, cityId, spot)
			end
		end
	end
end

function SupplyDropService:_resolve(now: number, kaiju: Vector3?)
	for index = #self._drops, 1, -1 do
		local drop = self._drops[index]
		if now < drop.landsAt then
			continue
		end
		local onLanded = drop.onLanded
		if onLanded then
			drop.onLanded = nil
			onLanded()
		end
		if kaiju and ((kaiju - drop.position) * FLAT).Magnitude < SupplyContract.CrushRadius then
			self:_close(index, STATE.Crushed)
			self._onCrushed(isRock(drop))
			continue
		end
		local collector: Player? = nil
		local nearest = SupplyContract.CollectRadius
		for _, player in Players:GetPlayers() do
			local root = if PlayerRole.IsHuman(player) then livingRoot(player.Character) else nil
			if not root then
				continue
			end
			local offset = root.Position - drop.position
			local distance = (offset * FLAT).Magnitude
			if distance < nearest and math.abs(offset.Y) < SupplyContract.CollectHeight then
				collector, nearest = player, distance
			end
		end
		if collector then
			local parts: Parts? = self._parts
			if parts and drop.record:GetAttribute(ATTRIBUTE.Parts) == true then
				drop.record:SetAttribute(ATTRIBUTE.Upgraded, parts.open(collector))
			end
			self:_close(index, STATE.Collected, collector)
			self._economyService:AwardPoints(collector, drop.points)
		elseif now > drop.landsAt + drop.lifetime then
			self:_close(index, STATE.Expired)
		end
	end
end

function SupplyDropService:Clear()
	for _, drop in self._drops do
		drop.record:Destroy()
	end
	table.clear(self._drops)
	table.clear(self._nextDropAt)
end

function SupplyDropService:Start()
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			self._clock += dt
			if self._clock < STEP_SECONDS then
				return
			end
			self._clock = 0
			if self._roundService:GetPhase() ~= "Active" then
				if #self._drops > 0 then
					self:Clear()
				end
				return
			end
			local now = workspace:GetServerTimeNow()
			local root = livingRoot(KaijuLocator.Character())
			local kaiju = if root then root.Position else nil
			self:_schedule(now, kaiju)
			self:_resolve(now, kaiju)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._nextDropAt[player] = nil
		end)
	)
end

function SupplyDropService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:Clear()
end

return SupplyDropService
