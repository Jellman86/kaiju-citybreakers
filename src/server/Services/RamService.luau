--!strict

-- Whoever drives a buggy, a rover, a helicopter, a gunship or a submarine into the kaiju at
-- speed (RamRules). A vehicle is where the server last believed it to be, so its speed and
-- its way are measured here and nobody's device is asked. While nobody is driving anything
-- of the kind, all this does is look for a driver twice a second.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LastBlow = require(script.Parent.Parent.World.LastBlow)
local Launch = require(script.Parent.Parent.World.Launch)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RamRules = require(ReplicatedStorage.Shared.RamRules)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local FIND_SECONDS = 0.5
local LOOK_SECONDS = 1 / 30
local ATTRIBUTE = VehicleContract.Attribute
local READY = RamRules.Attribute.Ready

type Callbacks = {
	-- Wrecks the vehicle with this id.
	wreck: (id: string) -> (),
	-- What everything does to the kaiju just now, against what it says on the tin.
	getKaijuDamageMultiplier: () -> number,
	stagger: (seconds: number) -> (),
	-- The kaiju has been hurt by this much, and that is worth so many points.
	onRam: (player: Player, damage: number, points: number) -> (),
	-- The computer's kaiju has seen it coming, and swings at it.
	answer: (at: Vector3) -> (),
}

type Driven = {
	model: Model,
	id: string,
	driver: Player,
	craft: RamRules.Craft,
	track: RamRules.Track,
	isReady: boolean,
	-- Whether the computer's kaiju will do something about this run-up.
	answers: boolean,
}

local RamService = {}
RamService.__index = RamService

function RamService.new(remote: RemoteEvent, roundService: any, callbacks: Callbacks)
	return setmetatable({
		_remote = remote,
		_roundService = roundService,
		_callbacks = callbacks,
		_driven = {} :: { [Model]: Driven },
		_restsUntil = -math.huge,
		-- How often each player has done it this round.
		_rams = {} :: { [Player]: number },
		_random = Random.new(),
		_findIn = 0,
		_lookIn = 0,
		_connections = {} :: { RBXScriptConnection },
	}, RamService)
end

local function numberOf(model: Model, attribute: string): number
	return tonumber(model:GetAttribute(attribute)) or 0
end

local function driverOf(model: Model): Player?
	local userId = numberOf(model, ATTRIBUTE.DriverUserId)
	local driver = if userId ~= 0 then Players:GetPlayerByUserId(userId) else nil
	return if driver and PlayerRole.IsHuman(driver) then driver else nil
end

function RamService:_setReady(driven: Driven, isReady: boolean)
	if driven.isReady ~= isReady then
		driven.isReady = isReady
		driven.model:SetAttribute(READY, if isReady then true else nil)
		driven.answers = isReady and self._random:NextInteger(1, RamRules.AnswerOneIn) == 1
	end
end

function RamService:_forget(driven: Driven)
	self:_setReady(driven, false)
	self._driven[driven.model] = nil
end

function RamService:Clear()
	for _, driven in self._driven do
		self:_forget(driven)
	end
	table.clear(self._rams)
	self._restsUntil = -math.huge
end

-- Who is driving something that can do it.
function RamService:_find(now: number)
	for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
		if not model:IsA("Model") or self._driven[model] or not model:IsDescendantOf(Workspace) then
			continue
		end
		local craft = RamRules.CraftOf(model:GetAttribute(ATTRIBUTE.Archetype))
		local id = model:GetAttribute(ATTRIBUTE.Id)
		local driver = if craft then driverOf(model) else nil
		if craft and driver and type(id) == "string" then
			self._driven[model] = {
				model = model,
				id = id,
				driver = driver,
				craft = craft,
				track = RamRules.Track(now, numberOf(model, ATTRIBUTE.Health)),
				isReady = false,
				answers = false,
			}
		end
	end
end

-- The kaiju, if it can be rammed at all: not while it evolves.
local function findTarget(): (Model?, Humanoid?, RamRules.Target?)
	local body = KaijuLocator.Character()
	local humanoid = if body then body:FindFirstChildOfClass("Humanoid") else nil
	local root = if body then body:FindFirstChild("HumanoidRootPart") else nil
	if
		not body
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or not body:IsDescendantOf(Workspace)
		or body:FindFirstChildOfClass("ForceField")
	then
		return nil, nil, nil
	end
	local head = body:FindFirstChild("Head")
	return body,
		humanoid,
		{
			middle = root.Position,
			radius = RamRules.BodyRadius * KaijuForm.Of(body).scale,
			feet = root.Position.Y - root.Size.Y / 2 - humanoid.HipHeight,
			head = if head and head:IsA("BasePart")
				then head.Position.Y + head.Size.Y / 2
				else root.Position.Y + root.Size.Y,
		}
end

-- Its body, or whatever sticks out of it on this side: a tail or a foot stops a vehicle too.
local function touches(at: Vector3, body: Model, target: RamRules.Target): boolean
	if not RamRules.IsLevel(at, target) then
		return false
	elseif RamRules.Gap(at, target) <= 0 then
		return true
	end
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { body }
	params.MaxParts = 1
	return #Workspace:GetPartBoundsInRadius(at, RamRules.Reach, params) > 0
end

function RamService:_ram(driven: Driven, humanoid: Humanoid, middle: Vector3)
	local model, driver = driven.model, driven.driver
	local at = model:GetPivot().Position
	local earlier = self._rams[driver] or 0
	local worth, points = RamRules.Worth(driven.craft, earlier)
	self._rams[driver] = earlier + 1
	self._restsUntil = os.clock() + RamRules.RestSeconds
	local character = driver.Character
	if character then
		Launch.Crash(
			character,
			RamRules.Throw(driven.track.heading, at, middle, MoonRules.GravityAt(at)),
			RamRules.LongestTumble
		)
	end
	self:_forget(driven)
	model:SetAttribute(RamRules.Attribute.Wreck, true)
	self._remote:FireAllClients({ at = at, userId = driver.UserId })
	self._callbacks.wreck(driven.id)
	-- Never more than it says, however hard the lonely city's guns hit; less through stone skin.
	local damage = humanoid.MaxHealth
		* worth
		* math.min(1, self._callbacks.getKaijuDamageMultiplier())
	damage = LastBlow.Strike(humanoid, damage, "Ram", driver)
	self._callbacks.stagger(RamRules.StaggerSeconds)
	self._callbacks.onRam(driver, damage, points)
end

function RamService:_look(now: number)
	local body, humanoid, target = findTarget()
	for model, driven in self._driven do
		if
			not body
			or not humanoid
			or not target
			or not model:IsDescendantOf(Workspace)
			or numberOf(model, ATTRIBUTE.Health) <= 0
			or driverOf(model) ~= driven.driver
		then
			self:_forget(driven)
			continue
		end
		local stunnedUntil = numberOf(model, ATTRIBUTE.StunnedUntil)
		if GrabTarget.IsTaken(model) or stunnedUntil > Workspace:GetServerTimeNow() then
			-- The kaiju has hold of it, or has just hit it.
			RamRules.Reset(driven.track)
			self:_setReady(driven, false)
			continue
		end
		local at = model:GetPivot().Position
		local isReady = RamRules.Look(
			driven.track,
			now,
			at,
			numberOf(model, ATTRIBUTE.Health),
			numberOf(model, ATTRIBUTE.MaxHealth),
			target,
			RamRules.HoldFor(driven.craft)
		) and now >= self._restsUntil
		self:_setReady(driven, isReady)
		if not isReady then
			continue
		elseif touches(at, body, target) then
			self:_ram(driven, humanoid, target.middle)
			if humanoid.Health <= 0 then
				return
			end
		elseif
			driven.answers
			and RamRules.Gap(at, target)
				<= RamRules.AnswerReach + RamRules.LeastSpeed * RamRules.AnswerSeconds
		then
			driven.answers = false
			self._callbacks.answer(at)
		end
	end
end

function RamService:_step(dt: number)
	self._findIn -= dt
	self._lookIn -= dt
	local now = os.clock()
	if self._findIn <= 0 then
		self._findIn = FIND_SECONDS
		if self._roundService:GetPhase() == "Active" then
			self:_find(now)
		elseif next(self._driven) or next(self._rams) then
			self:Clear()
		end
	end
	if self._lookIn <= 0 and next(self._driven) then
		self._lookIn = LOOK_SECONDS
		if self._roundService:GetPhase() == "Active" then
			self:_look(now)
		end
	end
end

function RamService:Start()
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			self:_step(dt)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._rams[player] = nil
		end)
	)
end

function RamService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:Clear()
end

-- For trying it in Studio: whatever this player drives hits the kaiju now, wherever it is.
function RamService:Try(player: Player)
	self:_find(os.clock())
	local _, humanoid, target = findTarget()
	for model, driven in self._driven do
		if driven.driver == player and humanoid and target then
			driven.track.heading = (target.middle - model:GetPivot().Position)
				* Vector3.new(1, 0, 1)
			self:_ram(driven, humanoid, target.middle)
			return
		end
	end
end

return RamService
