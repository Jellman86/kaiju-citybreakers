--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ActionPad = require(script.Parent.Parent.ActionPad)
local Config = require(ReplicatedStorage.Shared.Config)
local ControlMode = require(script.Parent.Parent.ControlMode)
local Driving = require(script.Parent.Parent.Driving)
local PilotedVehicle = require(script.Parent.Parent.PilotedVehicle)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VehicleDrive = require(ReplicatedStorage.Shared.VehicleDrive)

local FIRE_REQUEST_SECONDS = 0.15
-- How far from the sights it has to be sent, and for how long, before a gunship whose guns
-- have been quiet turns its nose the way it flies.
local LEAVING = -0.55
local LEAVING_SECONDS, QUIET_SECONDS = 0.5, 2.5
local KEY = Enum.KeyCode
local player = Players.LocalPlayer

local VehicleController = {}
VehicleController.__index = VehicleController

local function findVehicle(vehicleId: string): Model?
	for _, instance in CollectionService:GetTagged(VehicleContract.Tag) do
		if
			instance:IsA("Model")
			and instance:GetAttribute(VehicleContract.Attribute.Id) == vehicleId
		then
			return instance
		end
	end
	return nil
end

function VehicleController.new(vehicleControlRemote: RemoteEvent, aimController: any)
	local self = setmetatable({}, VehicleController)
	self._vehicleControlRemote = vehicleControlRemote
	self._aimController = aimController
	self._vehicle = nil :: Model?
	self._seat = nil :: VehicleSeat?
	self._vehicleId = ""
	self._sequence = 0
	self._sendAccumulator = 0
	self._lastFireAt = -math.huge
	self._pad = nil :: any
	self._flying = false
	self._reversing = false
	self._missileAt = -math.huge
	self._leftAt = 0
	self._turnedAway = false
	self._attributeConnection = nil :: RBXScriptConnection?
	self._tagAddedConnection = nil :: RBXScriptConnection?
	self._tagRemovedConnection = nil :: RBXScriptConnection?
	self._renderConnection = nil :: RBXScriptConnection?
	return self
end

function VehicleController:_isDriving(): boolean
	return self._vehicle ~= nil
		and self._vehicle.Parent ~= nil
		and self._vehicleId ~= ""
		and PlayerRole.IsHuman(player)
		and player:GetAttribute(VehicleContract.PlayerAttribute) == self._vehicleId
		and self._vehicle:GetAttribute(VehicleContract.Attribute.DriverUserId) == player.UserId
end

-- Where a gunship points. Its nose is on the sights, so it can circle something and shoot
-- all the while. Sent away from what it looks at with its guns quiet, it turns round and
-- flies off nose first; the first shot brings the nose back.
function VehicleController:_nose(way: Vector3): Vector3
	local aim = self._aimController:GetAimDirection()
	local flat = aim * Vector3.new(1, 0, 1)
	local leaves = way.Magnitude > 0.35
		and flat.Magnitude > 0.05
		and way.Unit:Dot(flat.Unit) < (if self._turnedAway then -0.2 else LEAVING)
	local now = os.clock()
	if not leaves then
		self._leftAt = now
	end
	self._turnedAway = leaves
		and now - math.max(self._lastFireAt, self._missileAt) > QUIET_SECONDS
		and now - self._leftAt > LEAVING_SECONDS
	return if self._turnedAway then way else aim
end

-- What the driver is asking for right now, read once a frame.
function VehicleController:_read(): VehicleDrive.Input
	local pad = self._pad
	local stick = Driving.Stick(pad, self._seat)
	if self._flying then
		local climb = if pad
			then (if pad:IsDown("up") then 1 else 0) - (if pad:IsDown("down") then 1 else 0)
			else 0
		local way = Driving.World(stick)
		return {
			throttle = 0,
			steer = 0,
			climb = climb,
			move = way + Vector3.new(0, climb, 0),
			aim = self:_nose(way),
		}
	end
	local pose = PilotedVehicle.Pose() or CFrame.identity
	local throttle, steer, reversing = Driving.Steer(stick, pose.LookVector, self._reversing, true)
	self._reversing = reversing
	return {
		throttle = throttle,
		steer = steer,
		climb = 0,
		move = Vector3.zero,
		aim = Vector3.zero,
	}
end

function VehicleController:_send(action: string)
	if not self:_isDriving() then
		return
	end
	self._sequence += 1
	local barrel = self._vehicle:FindFirstChild(VehicleContract.Authoring.BarrelName, true)
	self._vehicleControlRemote:FireServer({
		action = action,
		vehicleId = self._vehicleId,
		sequence = self._sequence,
		pose = PilotedVehicle.Pose(),
		aimPoint = self._aimController:GetAimPoint(),
		aimDirection = self._aimController:GetAimDirectionFrom(
			if barrel and barrel:IsA("BasePart") then barrel.Position else nil
		),
	})
end

function VehicleController:_fire()
	local now = os.clock()
	-- The server knows how long this gun takes to reload.
	if now - self._lastFireAt >= FIRE_REQUEST_SECONDS then
		self._lastFireAt = now
		self:_send(VehicleContract.ControlAction.Fire)
	end
end

function VehicleController:_fireMissiles()
	local now = os.clock()
	if now - self._missileAt >= Config.Factories.GunshipMissileSeconds then
		self._missileAt = now
		self:_send(VehicleContract.ControlAction.Missile)
	end
end

function VehicleController:_openPad()
	if self._pad then
		return
	end
	local color = ActionPad.Color
	local actions: { ActionPad.Action } = {
		{
			id = "fire",
			label = "FIRE",
			keys = { KEY.MouseLeftButton, KEY.F },
			pad = { KEY.ButtonR2 },
			color = color.Fire,
			pressed = function()
				self:_fire()
			end,
		},
	}
	if self._flying then
		table.insert(actions, {
			id = "missile",
			label = "MISSILES",
			keys = { KEY.MouseRightButton, KEY.R },
			pad = { KEY.ButtonL2, KEY.ButtonX },
			color = color.Power,
			pressed = function()
				self:_fireMissiles()
			end,
		})
		table.insert(actions, {
			id = "up",
			label = "UP",
			keys = { KEY.Space },
			pad = { KEY.ButtonA },
			color = color.Move,
		})
		table.insert(actions, {
			id = "down",
			label = "DOWN",
			keys = { KEY.C, KEY.LeftControl },
			pad = { KEY.ButtonL1 },
			color = color.Move,
		})
	end
	table.insert(actions, {
		id = "exit",
		label = "GET OUT",
		keys = { KEY.E },
		pad = { KEY.ButtonB },
		color = color.Exit,
		pressed = function()
			self:_send(VehicleContract.ControlAction.Exit)
		end,
	})
	table.insert(actions, {
		id = "drive",
		label = if self._flying then "FLY" else "DRIVE",
		kind = "Stick",
		pad = { KEY.Thumbstick1 },
	})
	self._pad = ActionPad.Open("Vehicle", ActionPad.Priority.Seat, actions)
end

function VehicleController:_closePad()
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
end

function VehicleController:_refreshVehicle()
	local value = player:GetAttribute(VehicleContract.PlayerAttribute)
	local vehicleId = if type(value) == "string" then value else ""
	if
		vehicleId == ""
		or not PlayerRole.IsHuman(player)
		-- JetController's.
		or ControlMode.IsInJet()
	then
		self:_closePad()
		if self._vehicle then
			PilotedVehicle.End()
		end
		self._vehicle = nil
		self._seat = nil
		self._vehicleId = ""
		return
	end
	if self._vehicleId == vehicleId and self:_isDriving() then
		return
	end
	local vehicle = findVehicle(vehicleId)
	if
		not vehicle
		or vehicle:GetAttribute(VehicleContract.Attribute.DriverUserId) ~= player.UserId
	then
		return
	end
	local seat = vehicle:FindFirstChild(VehicleContract.Authoring.DriverSeatName, true)
	if not seat or not seat:IsA("VehicleSeat") then
		return
	end
	self._vehicle = vehicle
	self._seat = seat
	self._vehicleId = vehicleId
	self._sequence = 0
	self._sendAccumulator = 0
	self._lastFireAt = -math.huge
	self._flying = vehicle:GetAttribute(VehicleContract.Attribute.Archetype)
		== VehicleContract.Archetype.Helicopter
	self._reversing = false
	self._missileAt = -math.huge
	self:_closePad()
	self:_openPad()
	local kind = vehicle:GetAttribute(UnitContract.VehicleAttribute.Unit)
	local unit = if type(kind) == "string" then UnitContract.Get(kind) else nil
	if unit then
		PilotedVehicle.Begin(
			vehicle,
			{ kind = if self._flying then "Gunship" else "Tank", speed = unit.speed },
			function()
				return self:_read()
			end
		)
	end
end

function VehicleController:_update(deltaTime: number)
	if not self:_isDriving() then
		self:_refreshVehicle()
		return
	end
	local pad = self._pad
	if pad then
		if pad:IsDown("fire") then
			self:_fire()
		end
		if self._flying then
			pad:SetWait(
				"missile",
				Config.Factories.GunshipMissileSeconds - (os.clock() - self._missileAt)
			)
		end
	end
	self._sendAccumulator += deltaTime
	if self._sendAccumulator < Config.Factories.VehicleControlSendIntervalSeconds then
		return
	end
	self._sendAccumulator %= Config.Factories.VehicleControlSendIntervalSeconds
	self:_send(VehicleContract.ControlAction.Input)
end

function VehicleController:Start()
	self._attributeConnection = player
		:GetAttributeChangedSignal(VehicleContract.PlayerAttribute)
		:Connect(function()
			self:_refreshVehicle()
		end)
	self._tagAddedConnection = CollectionService:GetInstanceAddedSignal(VehicleContract.Tag)
		:Connect(function()
			self:_refreshVehicle()
		end)
	self._tagRemovedConnection = CollectionService:GetInstanceRemovedSignal(VehicleContract.Tag)
		:Connect(function(instance)
			if instance == self._vehicle then
				self:_refreshVehicle()
			end
		end)
	self._renderConnection = RunService.RenderStepped:Connect(function(deltaTime)
		self:_update(deltaTime)
	end)
	self:_refreshVehicle()
end

function VehicleController:Destroy()
	self:_closePad()
	if self._vehicle then
		PilotedVehicle.End()
	end
	for _, connection in
		{
			self._attributeConnection,
			self._tagAddedConnection,
			self._tagRemovedConnection,
			self._renderConnection,
		}
	do
		if connection then
			connection:Disconnect()
		end
	end
	self._attributeConnection = nil
	self._tagAddedConnection = nil
	self._tagRemovedConnection = nil
	self._renderConnection = nil
	self._vehicle = nil
	self._seat = nil
	self._vehicleId = ""
end

return VehicleController
