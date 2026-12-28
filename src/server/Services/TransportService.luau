--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local FactoryContract = require(ReplicatedStorage.Shared.FactoryContract)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local FreeBody = require(script.Parent.Parent.World.FreeBody)
local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local RamRules = require(ReplicatedStorage.Shared.RamRules)
local RateLimiter = require(ReplicatedStorage.Shared.RateLimiter)
local SafeDescent = require(script.Parent.Parent.World.SafeDescent)
local ThrusterMarks = require(script.Parent.Parent.World.ThrusterMarks)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VehicleDrive = require(ReplicatedStorage.Shared.VehicleDrive)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

-- The middle of a helicopter over the pad it stands on.
local HELICOPTER_STANDS = 4.6

type MobilityKind = "Recon" | "ArcadeHeli"

type MobilityRecord = {
	id: string,
	kind: MobilityKind,
	homeFrame: CFrame,
	hubId: string,
	model: Model,
	seat: VehicleSeat,
	prompt: ProximityPrompt,
	driver: Player?,
	allowance: VehicleDrive.Allowance,
	resetAt: number,
	health: number,
	maxHealth: number,
	-- When it can be driven again.
	stunnedUntil: number,
	promptConn: RBXScriptConnection?,
	occupantConn: RBXScriptConnection?,
}

local RESPAWN_SECONDS = 15
local SKYLARK_GLOW = Color3.fromRGB(255, 236, 170)
local SKYLARK_FOOT = CFrame.new(0, -4.4, 0)
-- In the cabin, behind the big window. The submarine's is in the same place.
local SKYLARK_SEAT = CFrame.new(0, -1.2, -3.6)
local SEA_GLOW = Color3.fromRGB(150, 246, 236)
-- In the duct at its tail. Clients turn it about its own upright axis.
local SEA_BUS_SCREW = CFrame.new(0, 6.1, 14.6) * CFrame.Angles(math.pi / 2, 0, 0)
local BUGGY_GLOW = Color3.fromRGB(255, 214, 120)
-- Where the wheels turn, measured from the ground in the middle of the buggy.
local BUGGY_AXLES = table.freeze({
	SteeringWheel = Vector3.new(3.6, 1.75, -3.75),
	Wheel = Vector3.new(3.6, 1.75, 3.6),
})
-- Low enough that a head stays under the roof.
local BUGGY_SEAT = CFrame.new(-1.5, 1.7, 0.5)
local ROVER_GLOW = Color3.fromRGB(255, 226, 160)
local ROVER_AXLES = table.freeze({
	SteeringWheel = Vector3.new(3.72, 1.8, -3.75),
	Wheel = Vector3.new(3.72, 1.8, 3.6),
})
local ROVER_SEAT = CFrame.new(-1.15, 2.7, 0.5)
-- How often a driver the server disagrees with is put back.
local RESET_SECONDS = 0.25

local TransportService = {}
TransportService.__index = TransportService

local function makePart(
	parent: Instance,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = offset
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = true
	part.CollisionGroup = DestructibleContract.DamageHitboxCollisionGroup
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

function TransportService.new(
	mobilityRemote: RemoteEvent,
	roundService: any,
	enemyService: any,
	onVehicleDestroyed: ((model: Model) -> ())?
)
	local self = setmetatable({}, TransportService)
	self._remote = mobilityRemote
	self._roundService = roundService
	self._enemyService = enemyService
	self._onVehicleDestroyed = onVehicleDestroyed
	self._getRespawnMultiplier = nil :: (() -> number)?
	self._getToughness = nil :: (() -> number)?
	self._folder = nil :: Folder?
	self._records = {} :: { [string]: MobilityRecord }
	self._connections = {} :: { RBXScriptConnection }
	self._heartbeat = nil :: RBXScriptConnection?
	self._lastPhase = "Waiting"
	self._roundGeneration = 0
	self._rateLimiter = RateLimiter.new()
	self._groundParams = RaycastParams.new()
	self._groundParams.FilterType = Enum.RaycastFilterType.Exclude
	self._groundParams.IgnoreWater = false
	return self
end

function TransportService:_buildVehicle(
	kind: MobilityKind,
	hubId: string,
	spawnFrame: CFrame
): MobilityRecord
	local folder = self._folder
	assert(folder ~= nil, "Transport folder must exist")
	local model = Instance.new("Model")
	local id = `hub_{string.lower(hubId)}_{string.lower(kind)}`
	model.Name = if kind == "Recon" then "FastReconTransport" else "ArcadeHelicopter"

	local isHeli = kind == "ArcadeHeli"
	local root = makePart(
		model,
		"VehicleRoot",
		if isHeli then Vector3.new(9, 8, 18) else Vector3.new(9, 6, 14),
		CFrame.new(0, 3, 0),
		if isHeli then Color3.fromRGB(58, 122, 168) else Color3.fromRGB(224, 178, 56),
		Enum.Material.Metal
	)
	model.PrimaryPart = root
	-- The simple root stays as the hit volume; the props are what players see.
	root.Transparency = 1
	root.CastShadow = false
	local isMoon = WorldPlan.IsMoon(spawnFrame.X)
	if not isHeli then
		PropPieces.PlaceLit(
			if isMoon then "MoonRover" else "Buggy",
			CFrame.identity,
			model,
			if isMoon then ROVER_GLOW else BUGGY_GLOW
		)
		if isMoon then
			ThrusterMarks.Add(root, "MoonRover", root.CFrame:Inverse(), 1)
		end
		for name, axle in if isMoon then ROVER_AXLES else BUGGY_AXLES do
			for _, side in { -1, 1 } do
				-- Clients roll and steer these by name.
				local wheel = PropPieces.Place(
					if isMoon then "MoonWheel" else "BuggyWheel",
					CFrame.new(side * axle.X, axle.Y, axle.Z),
					model
				)
				wheel.Name = name
			end
		end
	end
	-- Under water it is a submarine that handles just the same.
	local isSub = isHeli and WorldPlan.IsDeep(spawnFrame.X)
	if isSub then
		PropPieces.PlaceLit("SeaBus", SKYLARK_FOOT, model, SEA_GLOW)
		local screw = PropPieces.Place("SeaScrew", SKYLARK_FOOT * SEA_BUS_SCREW, model, 0.86)
		screw.Name = "Rotor"
	elseif isHeli and isMoon then
		PropPieces.PlaceLit("Hopper", SKYLARK_FOOT, model, ROVER_GLOW)
		ThrusterMarks.Add(root, "Hopper", root.CFrame:Inverse() * SKYLARK_FOOT, 1)
	elseif isHeli then
		PropPieces.PlaceLit("Skylark", SKYLARK_FOOT, model, SKYLARK_GLOW)
		-- Clients spin these by name.
		local rotor = PropPieces.Place("HeliBlades", SKYLARK_FOOT * CFrame.new(0, 12.3, 0), model)
		rotor.Name = "Rotor"
		local tail =
			PropPieces.Place("TailBlades", SKYLARK_FOOT * CFrame.new(1.3, 9.4, 18.6), model)
		tail.Name = "TailRotor"
	end

	local seat = Instance.new("VehicleSeat")
	seat.Name = VehicleContract.Authoring.DriverSeatName
	seat.Size = Vector3.new(3, 1, 3)
	seat.CFrame = if isHeli then SKYLARK_SEAT elseif isMoon then ROVER_SEAT else BUGGY_SEAT
	seat.Transparency = 1
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	seat.HeadsUpDisplay = false
	seat.Disabled = true
	seat.Parent = model

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = VehicleContract.RidePrompt
	prompt.Style = Enum.ProximityPromptStyle.Custom
	prompt.ActionText = if isSub
		then "Drive submarine"
		elseif isMoon then (if isHeli then "Fly hopper" else "Drive moon rover")
		elseif isHeli then "Fly helicopter"
		else "Drive buggy"
	prompt.ObjectText = if isSub
		then "Submarine"
		elseif isMoon then (if isHeli then "Hopper" else "Moon rover")
		elseif isHeli then "Helicopter"
		else "Buggy"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = VehicleContract.RideReach
	prompt.RequiresLineOfSight = false
	prompt.Parent = seat

	model:PivotTo(spawnFrame)
	model:SetAttribute(VehicleContract.Attribute.Id, id)
	model:SetAttribute(VehicleContract.Attribute.OwnerTeam, FactoryContract.Team.Human)
	model:SetAttribute(VehicleContract.Attribute.Archetype, kind)
	model:SetAttribute(VehicleContract.Attribute.State, VehicleContract.State.Advancing)
	model:SetAttribute(VehicleContract.Attribute.DriverUserId, 0)
	local health = math.round(
		(if isHeli then 140 else 120) * (if self._getToughness then self._getToughness() else 1)
	)
	model:SetAttribute(VehicleContract.Attribute.Health, health)
	model:SetAttribute(VehicleContract.Attribute.MaxHealth, health)
	-- Clients draw vehicles as one moving unit, so they must arrive whole.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	CollectionService:AddTag(model, VehicleContract.Tag)
	model.Parent = folder

	local record: MobilityRecord = {
		id = id,
		kind = kind,
		homeFrame = spawnFrame,
		hubId = hubId,
		model = model,
		seat = seat,
		prompt = prompt,
		driver = nil,
		allowance = VehicleDrive.NewAllowance(os.clock()),
		resetAt = -math.huge,
		health = health,
		maxHealth = health,
		stunnedUntil = 0,
		promptConn = nil,
		occupantConn = nil,
	}

	record.promptConn = prompt.Triggered:Connect(function(player)
		self:_assignDriver(record, player)
	end)
	record.occupantConn = seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		if not record.driver then
			local occ = seat.Occupant
			if occ then
				local weld = seat:FindFirstChild("SeatWeld")
				if weld then
					weld:Destroy()
				end
				task.defer(function()
					if occ.Parent then
						occ.Sit = false
					end
				end)
			end
			seat.Disabled = true
			return
		end
		local char = record.driver.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hum or seat.Occupant ~= hum then
			self:_releaseDriver(record, false)
		end
	end)
	self._records[id] = record
	return record
end

function TransportService:_assignDriver(record: MobilityRecord, player: Player)
	if record.driver or record.health <= 0 or not PlayerRole.IsHuman(player) then
		return
	end
	local activeTank = player:GetAttribute(VehicleContract.PlayerAttribute)
	local activeTurret = player:GetAttribute("ActiveTurretId")
	local activeMobility = player:GetAttribute("ActiveMobilityVehicleId")
	if
		(type(activeTank) == "string" and activeTank ~= "")
		or (type(activeTurret) == "string" and activeTurret ~= "")
		or (type(activeMobility) == "string" and activeMobility ~= "")
	then
		return
	end
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if
		not char
		or not hum
		or hum.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or not FreeBody.Is(char, root)
		or (root.Position - record.seat.Position).Magnitude > 24
	then
		return
	end
	record.driver = player
	record.allowance = VehicleDrive.NewAllowance(os.clock())
	record.resetAt = -math.huge
	record.prompt.Enabled = false
	record.model:SetAttribute(VehicleContract.Attribute.DriverUserId, player.UserId)
	record.model:SetAttribute(
		VehicleContract.Attribute.State,
		VehicleContract.State.PlayerControlled
	)
	-- The kind goes first: the client binds its controls when the id arrives.
	player:SetAttribute("ActiveMobilityKind", record.kind)
	player:SetAttribute("ActiveMobilityVehicleId", record.id)
	record.seat.Disabled = false
	record.seat:Sit(hum)
	task.defer(function()
		if record.driver == player and record.seat.Occupant ~= hum then
			self:_releaseDriver(record, false)
		end
	end)
end

function TransportService:_releaseDriver(record: MobilityRecord, blownOut: boolean)
	local driver = record.driver
	record.driver = nil
	record.seat.Disabled = true
	record.prompt.Enabled = record.health > 0
	record.model:SetAttribute(VehicleContract.Attribute.DriverUserId, 0)
	record.model:SetAttribute(VehicleContract.Attribute.State, VehicleContract.State.Advancing)
	local weld = record.seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	if driver then
		if driver:GetAttribute("ActiveMobilityVehicleId") == record.id then
			driver:SetAttribute("ActiveMobilityVehicleId", "")
			driver:SetAttribute("ActiveMobilityKind", "")
		end
		local char = driver.Character
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local root = char and char:FindFirstChild("HumanoidRootPart")
		if hum then
			hum.Sit = false
		end
		if root and root:IsA("BasePart") then
			local base = record.model:GetPivot()
			local exitPos = base.Position + base.RightVector * 9 + Vector3.new(0, 3, 0)
			local params = self._groundParams
			params.FilterDescendantsInstances = { record.model, char }
			if record.kind == "Recon" and not blownOut then
				local down = self:_standing(base)
				if base.Position.Y > down.Position.Y + 4 then
					-- Left at the top of a hop on the moon, it comes down.
					base = down
					record.model:PivotTo(base)
				end
			end
			for _, offset in
				{
					base.RightVector * 9,
					-base.RightVector * 9,
					-base.LookVector * 12,
					Vector3.new(0, 9, 0),
				}
			do
				if not workspace:Raycast(base.Position + Vector3.new(0, 3, 0), offset, params) then
					exitPos = base.Position + offset + Vector3.new(0, 2, 0)
					break
				end
			end
			root.CFrame = CFrame.new(exitPos)
			root.AssemblyLinearVelocity = Vector3.zero
		end
		SafeDescent.Begin(char, blownOut)
	end
end

function TransportService:ReleasePlayer(player: Player)
	for _, record in self._records do
		if record.driver == player then
			self:_releaseDriver(record, false)
		end
	end
end

function TransportService:_handleControl(player: Player, payload: any)
	if type(payload) ~= "table" or not PlayerRole.IsHuman(player) then
		return
	end
	local bucket = if payload.action == "exit" then "mobilityExit" else "mobility"
	local minInterval = if payload.action == "exit" then 0.12 else 0.025
	if not self._rateLimiter:Allow(player, bucket, minInterval) then
		return
	end
	local id = payload.vehicleId
	local record = if type(id) == "string" then self._records[id] else nil
	if not record or record.driver ~= player or record.health <= 0 then
		return
	end
	if payload.action == "exit" then
		-- Nobody climbs out of a kaiju's fist, or in mid-throw. They wriggle (GrabService).
		if not GrabTarget.IsTaken(record.model) then
			self:_releaseDriver(record, false)
		end
		return
	end
	if os.clock() < record.stunnedUntil then
		-- Standing still earns it no headstart for afterwards.
		record.allowance = VehicleDrive.NewAllowance(os.clock())
		return
	end
	if not MathValidation.IsFiniteCFrame(payload.pose) then
		return
	end
	-- The driver's device moves it; the server takes its word as far as it can be
	-- true, and otherwise sends the vehicle back to where it was.
	local claimed = payload.pose :: CFrame
	local current = record.model:GetPivot()
	local now = os.clock()
	local isHeli = record.kind == "ArcadeHeli"
	local accepted = VehicleDrive.Check(
		{
			kind = if isHeli then "Copter" else "Buggy",
			speed = if isHeli then VehicleDrive.CopterSpeed else VehicleDrive.BuggySpeed,
		},
		record.allowance,
		current.Position,
		claimed.Position,
		now,
		VehicleDrive.Params({ record.model, player.Character :: any })
	)
	if accepted then
		record.model:PivotTo(
			CFrame.new(accepted) * CFrame.Angles(0, VehicleDrive.YawOf(claimed.LookVector), 0)
		)
	elseif now - record.resetAt > RESET_SECONDS then
		record.resetAt = now
		record.model:SetAttribute(
			VehicleDrive.ResetAttribute,
			current + Vector3.new(0, (now % 1) * 0.01, 0)
		)
	end
end

function TransportService:GetTargets(): { any }
	local out = {}
	for _, record in self._records do
		if record.health > 0 and record.model.PrimaryPart then
			table.insert(out, {
				id = record.id,
				team = FactoryContract.Team.Human,
				character = record.model,
				rootPart = record.model.PrimaryPart,
				userId = if record.driver then record.driver.UserId else 0,
				parked = record.driver == nil,
			})
		end
	end
	return out
end

function TransportService:SetRespawnMultiplierProvider(fn: () -> number)
	self._getRespawnMultiplier = fn
end

-- How tough a vehicle is that appears now, compared with an ordinary one.
function TransportService:SetToughnessProvider(fn: () -> number)
	self._getToughness = fn
end

-- Holds it where it is; see PilotedVehicle for the driver's side of it.
function TransportService:Stun(id: string, seconds: number)
	local record = self._records[id]
	if not record or record.health <= 0 then
		return
	end
	record.stunnedUntil = math.max(record.stunnedUntil, os.clock() + seconds)
	record.model:SetAttribute(
		VehicleContract.Attribute.StunnedUntil,
		workspace:GetServerTimeNow() + record.stunnedUntil - os.clock()
	)
end

function TransportService:Damage(id: string, amount: number): boolean
	local record = self._records[id]
	if not record or record.health <= 0 or not MathValidation.IsFinitePositiveNumber(amount) then
		return false
	end
	record.health = math.max(0, record.health - amount)
	record.model:SetAttribute(VehicleContract.Attribute.Health, record.health)
	if record.health <= 0 then
		local kind = record.kind
		local homeFrame, hubId = record.homeFrame, record.hubId
		local gen = self._roundGeneration
		self:_releaseDriver(record, true)
		if record.promptConn then
			record.promptConn:Disconnect()
		end
		if record.occupantConn then
			record.occupantConn:Disconnect()
		end
		self._records[id] = nil
		-- Clients bring it down and blow it up; see VehicleCrash.
		local model = record.model
		model:SetAttribute(VehicleContract.Attribute.State, VehicleContract.State.Defeated)
		CollectionService:RemoveTag(model, VehicleContract.Tag)
		for _, descendant in model:GetDescendants() do
			if descendant:IsA("BasePart") then
				descendant.CanQuery = false
			end
		end
		task.delay(VehicleContract.WreckSeconds, function()
			model:Destroy()
		end)
		if self._onVehicleDestroyed then
			self._onVehicleDestroyed(model)
		end
		local delaySeconds = RESPAWN_SECONDS
			* (if self._getRespawnMultiplier then self._getRespawnMultiplier() else 1.0)
			* (
				if model:GetAttribute(RamRules.Attribute.Wreck) == true
					then RamRules.RespawnTimes
					else 1
			)
		task.delay(delaySeconds, function()
			if
				self._roundGeneration == gen
				and self._folder
				and self._roundService:GetPhase() == "Active"
				and not self._records[id]
			then
				self:_buildVehicle(kind, hubId, homeFrame)
			end
		end)
	end
	return true
end

-- The same spot with the buggy's wheels on the ground.
function TransportService:_standing(frame: CFrame): CFrame
	local below = workspace:Raycast(
		frame.Position + Vector3.new(0, 20, 0),
		Vector3.new(0, -200, 0),
		self._groundParams
	)
	local height = if below then below.Position.Y else frame.Position.Y
	return frame.Rotation
		+ Vector3.new(frame.Position.X, height + VehicleDrive.BuggyClearance, frame.Position.Z)
end

function TransportService:_spawnHubVehicles()
	self:_clear()
	local folder = Instance.new("Folder")
	folder.Name = "MobilityVehicles"
	folder.Parent = workspace
	self._folder = folder
	if Config.World.LivingIsland then
		for _, city in WorldPlan.CitiesOf(MapRoster.InPlay().id) do
			-- In a row with the tank that comes from the factory (FactoryService.Grant).
			local row = WorldPlan.Row
			self:_buildVehicle(
				"ArcadeHeli",
				city.cityId,
				city.hub * row.Helicopter + Vector3.new(0, HELICOPTER_STANDS, 0)
			)
			self:_buildVehicle(
				"Recon",
				city.cityId,
				self:_standing(city.hub * row.Buggy) + Vector3.new(0, row.Paving, 0)
			)
		end
		return
	end
	local humanSpawn = workspace:FindFirstChild("HumanSpawn", true)
	local base = if humanSpawn and humanSpawn:IsA("BasePart")
		then humanSpawn.Position
		else Vector3.new(200, 4, 180)
	self:_buildVehicle("Recon", "lab", CFrame.new(base + Vector3.new(22, 2, 0)))
	self:_buildVehicle("ArcadeHeli", "lab", CFrame.new(base + Vector3.new(-24, 16, 0)))
end

function TransportService:_clear()
	self._roundGeneration += 1
	for id, record in self._records do
		self:_releaseDriver(record, false)
		if record.promptConn then
			record.promptConn:Disconnect()
		end
		if record.occupantConn then
			record.occupantConn:Disconnect()
		end
		record.model:Destroy()
		self._records[id] = nil
	end
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

function TransportService:_step()
	for _, record in self._records do
		if not record.driver then
			-- Defensive seat-hijack guard in case a forced Seat:Sit bypassed
			-- Disabled = true before Occupant changed signals settled.
			local stray = record.seat.Occupant
			if stray then
				local weld = record.seat:FindFirstChild("SeatWeld")
				if weld then
					weld:Destroy()
				end
				stray.Sit = false
				record.seat.Disabled = true
			end
			continue
		end
		local driver = record.driver
		local driverChar = driver.Character
		local driverHum = driverChar and driverChar:FindFirstChildOfClass("Humanoid")
		if
			driver.Parent ~= Players
			or not PlayerRole.IsHuman(driver)
			or not driverHum
			or driverHum.Health <= 0
			or record.seat.Occupant ~= driverHum
		then
			self:_releaseDriver(record, false)
			continue
		end
	end
end

function TransportService:Start()
	self._enemyService:RegisterTargetProvider("MobilityVehicles", self)
	table.insert(
		self._connections,
		self._remote.OnServerEvent:Connect(function(player, payload)
			self:_handleControl(player, payload)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._rateLimiter:ClearPlayer(player)
			self:ReleasePlayer(player)
		end)
	)
	self._heartbeat = RunService.Heartbeat:Connect(function()
		local phase = self._roundService:GetPhase()
		if phase ~= self._lastPhase then
			self._lastPhase = phase
			if phase == "Active" then
				self:_spawnHubVehicles()
			elseif phase == "Waiting" or phase == "Countdown" or phase == "Results" then
				self:_clear()
			end
		end
		if phase == "Active" then
			self:_step()
		end
	end)
end

function TransportService:Stop()
	if self._heartbeat then
		self._heartbeat:Disconnect()
		self._heartbeat = nil
	end
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
	self._rateLimiter:ClearAll()
	self._enemyService:UnregisterTargetProvider("MobilityVehicles")
	self:_clear()
end

return TransportService
