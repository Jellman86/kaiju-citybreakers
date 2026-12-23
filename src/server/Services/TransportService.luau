--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FactoryContract = require(ReplicatedStorage.Shared.FactoryContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

type MobilityKind = "Recon" | "ArcadeHeli"

type MobilityRecord = {
	id: string,
	kind: MobilityKind,
	model: Model,
	seat: VehicleSeat,
	prompt: ProximityPrompt,
	driver: Player?,
	throttle: number,
	steer: number,
	altitudeInput: number,
	targetAltitude: number,
	lastControlAt: number,
	health: number,
	maxHealth: number,
	promptConn: RBXScriptConnection?,
	occupantConn: RBXScriptConnection?,
}

local RECON_SPEED = 55
local HELI_SPEED = 68
local HELI_CLIMB_SPEED = 32
local HELI_MIN_HEIGHT_ABOVE_GROUND = 10
local HELI_MAX_ALTITUDE = 105
local RESPAWN_SECONDS = 15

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
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

local function applySafeEjection(character: Model?)
	if not character then
		return
	end
	local ff = Instance.new("ForceField")
	ff.Name = "MobilityEjectShield"
	ff.Parent = character
	task.delay(3, function()
		if ff.Parent then
			ff:Destroy()
		end
	end)
end

function TransportService.new(mobilityRemote: RemoteEvent, roundService: any, enemyService: any)
	local self = setmetatable({}, TransportService)
	self._remote = mobilityRemote
	self._roundService = roundService
	self._enemyService = enemyService
	self._getRespawnMultiplier = nil :: (() -> number)?
	self._folder = nil :: Folder?
	self._records = {} :: { [string]: MobilityRecord }
	self._connections = {} :: { RBXScriptConnection }
	self._heartbeat = nil :: RBXScriptConnection?
	self._lastPhase = "Waiting"
	return self
end

function TransportService:_buildVehicle(kind: MobilityKind, spawnPos: Vector3): MobilityRecord
	local folder = self._folder
	assert(folder ~= nil, "Transport folder must exist")
	local model = Instance.new("Model")
	local id = `hub_{string.lower(kind)}`
	model.Name = if kind == "Recon" then "FastReconTransport" else "ArcadeHelicopter"

	local isHeli = kind == "ArcadeHeli"
	local root = makePart(
		model,
		"VehicleRoot",
		if isHeli then Vector3.new(9, 6, 18) else Vector3.new(8, 4.5, 13),
		CFrame.new(0, 3, 0),
		if isHeli then Color3.fromRGB(58, 122, 168) else Color3.fromRGB(224, 178, 56),
		Enum.Material.Metal
	)
	model.PrimaryPart = root
	if isHeli then
		makePart(
			model,
			"Rotor",
			Vector3.new(24, 0.5, 2.2),
			CFrame.new(0, 7, 0),
			Color3.fromRGB(36, 42, 48),
			Enum.Material.Metal
		)
	end

	local seat = Instance.new("VehicleSeat")
	seat.Name = VehicleContract.Authoring.DriverSeatName
	seat.Size = Vector3.new(3, 1, 3)
	seat.CFrame = CFrame.new(0, 5.4, 0)
	seat.Transparency = 1
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	seat.HeadsUpDisplay = false
	seat.Disabled = true
	seat.Parent = model

	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = if isHeli then "Fly Helicopter" else "Drive Recon"
	prompt.ObjectText = if isHeli then "Arcade Chopper" else "Fast Transport"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.GamepadKeyCode = Enum.KeyCode.ButtonX
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 20
	prompt.RequiresLineOfSight = false
	prompt.Parent = seat

	model:PivotTo(CFrame.new(spawnPos))
	model:SetAttribute(VehicleContract.Attribute.Id, id)
	model:SetAttribute(VehicleContract.Attribute.OwnerTeam, FactoryContract.Team.Human)
	model:SetAttribute(VehicleContract.Attribute.Archetype, kind)
	model:SetAttribute(VehicleContract.Attribute.State, VehicleContract.State.Advancing)
	model:SetAttribute(VehicleContract.Attribute.DriverUserId, 0)
	model:SetAttribute(VehicleContract.Attribute.Health, if isHeli then 140 else 120)
	model:SetAttribute(VehicleContract.Attribute.MaxHealth, if isHeli then 140 else 120)
	CollectionService:AddTag(model, VehicleContract.Tag)
	model.Parent = folder

	local record: MobilityRecord = {
		id = id,
		kind = kind,
		model = model,
		seat = seat,
		prompt = prompt,
		driver = nil,
		throttle = 0,
		steer = 0,
		altitudeInput = 0,
		targetAltitude = spawnPos.Y,
		lastControlAt = -math.huge,
		health = if isHeli then 140 else 120,
		maxHealth = if isHeli then 140 else 120,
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
		if seat.Occupant ~= hum then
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
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if
		not char
		or not hum
		or hum.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or (root.Position - record.seat.Position).Magnitude > 24
	then
		return
	end
	record.driver = player
	record.throttle = 0
	record.steer = 0
	record.altitudeInput = 0
	record.targetAltitude = record.model:GetPivot().Position.Y
	record.lastControlAt = os.clock()
	record.prompt.Enabled = false
	record.model:SetAttribute(VehicleContract.Attribute.DriverUserId, player.UserId)
	record.model:SetAttribute(
		VehicleContract.Attribute.State,
		VehicleContract.State.PlayerControlled
	)
	player:SetAttribute("ActiveMobilityVehicleId", record.id)
	player:SetAttribute("ActiveMobilityKind", record.kind)
	record.seat.Disabled = false
	record.seat:Sit(hum)
end

function TransportService:_releaseDriver(record: MobilityRecord, safeEject: boolean)
	local driver = record.driver
	record.driver = nil
	record.throttle = 0
	record.steer = 0
	record.altitudeInput = 0
	record.seat.Disabled = true
	record.prompt.Enabled = record.health > 0
	record.model:SetAttribute(VehicleContract.Attribute.DriverUserId, 0)
	record.model:SetAttribute(VehicleContract.Attribute.State, VehicleContract.State.Advancing)
	if driver then
		if driver:GetAttribute("ActiveMobilityVehicleId") == record.id then
			driver:SetAttribute("ActiveMobilityVehicleId", "")
			driver:SetAttribute("ActiveMobilityKind", "")
		end
		local weld = record.seat:FindFirstChild("SeatWeld")
		if weld then
			weld:Destroy()
		end
		if safeEject then
			applySafeEjection(driver.Character)
		end
	end
end

function TransportService:_handleControl(player: Player, payload: any)
	if type(payload) ~= "table" or not PlayerRole.IsHuman(player) then
		return
	end
	local id = payload.vehicleId
	local record = if type(id) == "string" then self._records[id] else nil
	if not record or record.driver ~= player or record.health <= 0 then
		return
	end
	if payload.action == "exit" then
		self:_releaseDriver(record, record.kind == "ArcadeHeli")
		return
	end
	if
		typeof(payload.throttle) == "number"
		and typeof(payload.steer) == "number"
		and payload.throttle == payload.throttle
		and payload.steer == payload.steer
	then
		record.throttle = math.clamp(payload.throttle, -1, 1)
		record.steer = math.clamp(payload.steer, -1, 1)
		record.altitudeInput = if typeof(payload.altitude) == "number"
			then math.clamp(payload.altitude, -1, 1)
			else 0
		record.lastControlAt = os.clock()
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
			})
		end
	end
	return out
end

function TransportService:SetRespawnMultiplierProvider(fn: () -> number)
	self._getRespawnMultiplier = fn
end

function TransportService:Damage(id: string, amount: number): boolean
	local record = self._records[id]
	if not record or record.health <= 0 or amount <= 0 then
		return false
	end
	record.health = math.max(0, record.health - amount)
	record.model:SetAttribute(VehicleContract.Attribute.Health, record.health)
	if record.health <= 0 then
		local kind = record.kind
		local spawnPos = record.model:GetPivot().Position
		self:_releaseDriver(record, true)
		if record.promptConn then
			record.promptConn:Disconnect()
		end
		if record.occupantConn then
			record.occupantConn:Disconnect()
		end
		record.model:Destroy()
		self._records[id] = nil
		local delaySeconds = RESPAWN_SECONDS
			* (if self._getRespawnMultiplier then self._getRespawnMultiplier() else 1.0)
		task.delay(delaySeconds, function()
			if self._folder and self._roundService:GetPhase() == "Active" then
				self:_buildVehicle(
					kind,
					Vector3.new(spawnPos.X, if kind == "ArcadeHeli" then 18 else 4, spawnPos.Z)
				)
			end
		end)
	end
	return true
end

function TransportService:_spawnHubVehicles()
	self:_clear()
	local folder = Instance.new("Folder")
	folder.Name = "MobilityVehicles"
	folder.Parent = workspace
	self._folder = folder
	local humanSpawn = workspace:FindFirstChild("HumanSpawn", true)
	local base = if humanSpawn and humanSpawn:IsA("BasePart")
		then humanSpawn.Position
		else Vector3.new(200, 4, 180)
	self:_buildVehicle("Recon", base + Vector3.new(22, 2, 0))
	self:_buildVehicle("ArcadeHeli", base + Vector3.new(-24, 16, 0))
end

function TransportService:_clear()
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

function TransportService:_step(dt: number)
	local now = os.clock()
	for _, record in self._records do
		if record.kind == "ArcadeHeli" then
			local rotor = record.model:FindFirstChild("Rotor")
			if rotor and rotor:IsA("BasePart") then
				rotor.CFrame = rotor.CFrame * CFrame.Angles(0, dt * 16, 0)
			end
		end
		if not record.driver then
			continue
		end
		local active = now - record.lastControlAt <= 0.75
		local throttle = if active then record.throttle else 0
		local steer = if active then record.steer else 0
		local alt = if active then record.altitudeInput else 0
		local current = record.model:GetPivot()
		local speed = if record.kind == "ArcadeHeli" then HELI_SPEED else RECON_SPEED
		local yaw = math.rad(100) * -steer * dt
		local rotated = current * CFrame.Angles(0, yaw, 0)
		local nextPos = current.Position + rotated.LookVector * throttle * speed * dt

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local filter: { Instance } = { record.model }
		if record.driver.Character then
			table.insert(filter, record.driver.Character)
		end
		params.FilterDescendantsInstances = filter
		params.IgnoreWater = false
		local ground =
			workspace:Raycast(nextPos + Vector3.new(0, 60, 0), Vector3.new(0, -180, 0), params)
		if record.kind == "ArcadeHeli" then
			record.targetAltitude = math.clamp(
				record.targetAltitude + alt * HELI_CLIMB_SPEED * dt,
				if ground then ground.Position.Y + HELI_MIN_HEIGHT_ABOVE_GROUND else 12,
				HELI_MAX_ALTITUDE
			)
			nextPos = Vector3.new(nextPos.X, record.targetAltitude, nextPos.Z)
		elseif ground then
			nextPos = Vector3.new(nextPos.X, ground.Position.Y + 2.5, nextPos.Z)
		end
		record.model:PivotTo(CFrame.lookAt(nextPos, nextPos + rotated.LookVector))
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
			for _, record in self._records do
				if record.driver == player then
					self:_releaseDriver(record, false)
				end
			end
		end)
	)
	self._heartbeat = RunService.Heartbeat:Connect(function(dt)
		local phase = self._roundService:GetPhase()
		if phase ~= self._lastPhase then
			self._lastPhase = phase
			if phase == "Active" then
				self:_spawnHubVehicles()
			elseif phase == "Waiting" or phase == "Countdown" then
				self:_clear()
			end
		end
		if phase == "Active" then
			self:_step(dt)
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
	self._enemyService:UnregisterTargetProvider("MobilityVehicles")
	self:_clear()
end

return TransportService
