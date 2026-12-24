--!strict

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TouchButtons = require(script.Parent.Parent.TouchButtons)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local FIRE_REQUEST_SECONDS = 0.15
local ACTION_FIRE = "TankCannonFire"
local ACTION_EXIT = "TankDriverExit"
-- Above Roblox's own jump and vehicle-seat bindings, which share these keys.
local SEAT_PRIORITY = Enum.ContextActionPriority.High.Value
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
	self._actionsBound = false
	self._attributeConnection = nil :: RBXScriptConnection?
	self._tagAddedConnection = nil :: RBXScriptConnection?
	self._tagRemovedConnection = nil :: RBXScriptConnection?
	self._renderConnection = nil :: RBXScriptConnection?
	self._releaseButtons = nil :: (() -> ())?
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

function VehicleController:_send(action: string)
	if not self:_isDriving() then
		return
	end
	self._sequence += 1
	local seat = self._seat
	local barrel = self._vehicle:FindFirstChild(VehicleContract.Authoring.BarrelName, true)
	self._vehicleControlRemote:FireServer({
		action = action,
		vehicleId = self._vehicleId,
		sequence = self._sequence,
		throttle = if seat then seat.ThrottleFloat else 0,
		steer = if seat then seat.SteerFloat else 0,
		aimDirection = self._aimController:GetAimDirectionFrom(
			if barrel and barrel:IsA("BasePart") then barrel.Position else nil
		),
	})
end

function VehicleController:_bindActions()
	if self._actionsBound then
		return
	end
	self._actionsBound = true
	ContextActionService:BindActionAtPriority(
		ACTION_FIRE,
		function(_actionName, inputState)
			if inputState == Enum.UserInputState.Begin and not PanelState.TakesInput() then
				local now = os.clock()
				-- The server knows how long this gun takes to reload.
				if now - self._lastFireAt >= FIRE_REQUEST_SECONDS then
					self._lastFireAt = now
					self:_send(VehicleContract.ControlAction.Fire)
				end
			end
			return Enum.ContextActionResult.Sink
		end,
		true,
		SEAT_PRIORITY,
		Enum.UserInputType.MouseButton1,
		Enum.KeyCode.F,
		Enum.KeyCode.ButtonR2
	)
	ContextActionService:SetTitle(ACTION_FIRE, "FIRE")
	ContextActionService:SetDescription(ACTION_FIRE, "Fire the tank cannon at the reticle")

	ContextActionService:BindActionAtPriority(ACTION_EXIT, function(_actionName, inputState)
		if inputState == Enum.UserInputState.Begin and not PanelState.TakesInput() then
			self:_send(VehicleContract.ControlAction.Exit)
		end
		return Enum.ContextActionResult.Sink
	end, true, SEAT_PRIORITY, Enum.KeyCode.E, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle(ACTION_EXIT, "EXIT")
	ContextActionService:SetDescription(ACTION_EXIT, "Leave the tank and return control to AI")

	self._releaseButtons = TouchButtons.Arrange({
		{ action = ACTION_FIRE, color = TouchButtons.Color.Fire },
		{ action = ACTION_EXIT, color = TouchButtons.Color.Exit },
	})
end

function VehicleController:_unbindActions()
	if not self._actionsBound then
		return
	end
	self._actionsBound = false
	ContextActionService:UnbindAction(ACTION_FIRE)
	ContextActionService:UnbindAction(ACTION_EXIT)
	if self._releaseButtons then
		self._releaseButtons()
		self._releaseButtons = nil
	end
end

function VehicleController:_refreshVehicle()
	local value = player:GetAttribute(VehicleContract.PlayerAttribute)
	local vehicleId = if type(value) == "string" then value else ""
	if vehicleId == "" or not PlayerRole.IsHuman(player) then
		self:_unbindActions()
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
		or vehicle:GetAttribute(VehicleContract.Attribute.Archetype) ~= VehicleContract.Archetype.Tank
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
	self:_bindActions()
end

function VehicleController:_update(deltaTime: number)
	if not self:_isDriving() then
		self:_refreshVehicle()
		return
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
	self:_unbindActions()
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
