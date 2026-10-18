--!strict

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local ACTION_FIRE = "TankCannonFire"
local ACTION_EXIT = "TankDriverExit"
local TOUCH_BUTTON_MIN_SIZE = 72
local TOUCH_BUTTON_MAX_SIZE = 92
local TOUCH_BUTTON_HEIGHT_RATIO = 0.24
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

local function styleTouchButton(button: ImageButton, color: Color3, size: number)
	button.AnchorPoint = Vector2.zero
	button.Size = UDim2.fromOffset(size, size)
	button.ImageColor3 = color

	local stroke = button:FindFirstChild("VehicleButtonStroke")
	if not stroke then
		stroke = Instance.new("UIStroke")
		stroke.Name = "VehicleButtonStroke"
		stroke.Color = Color3.fromRGB(240, 246, 255)
		stroke.Thickness = 3
		stroke.Transparency = 0.18
		stroke.Parent = button
	end
	local corner = button:FindFirstChild("VehicleButtonCorner")
	if not corner then
		corner = Instance.new("UICorner")
		corner.Name = "VehicleButtonCorner"
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = button
	end
end

local function overlaps(
	position: Vector2,
	buttonSize: number,
	buttonFrame: GuiObject,
	other: GuiObject,
	clearance: number
): boolean
	if not other.Visible or other.AbsoluteSize.X <= 0 or other.AbsoluteSize.Y <= 0 then
		return false
	end
	local topLeft = buttonFrame.AbsolutePosition + position
	local bottomRight = topLeft + Vector2.new(buttonSize, buttonSize)
	local padding = Vector2.new(clearance, clearance)
	local otherTopLeft = other.AbsolutePosition - padding
	local otherBottomRight = other.AbsolutePosition + other.AbsoluteSize + padding
	return topLeft.X < otherBottomRight.X
		and bottomRight.X > otherTopLeft.X
		and topLeft.Y < otherBottomRight.Y
		and bottomRight.Y > otherTopLeft.Y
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
	self._layoutSizeConnection = nil :: RBXScriptConnection?
	self._layoutPositionConnection = nil :: RBXScriptConnection?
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
	self._vehicleControlRemote:FireServer({
		action = action,
		vehicleId = self._vehicleId,
		sequence = self._sequence,
		throttle = if seat then seat.ThrottleFloat else 0,
		steer = if seat then seat.SteerFloat else 0,
		aimDirection = self._aimController:GetAimDirection(),
	})
end

function VehicleController:_layoutTouchButtons()
	local fireButton = ContextActionService:GetButton(ACTION_FIRE)
	local exitButton = ContextActionService:GetButton(ACTION_EXIT)
	if
		not fireButton
		or not fireButton:IsA("ImageButton")
		or not exitButton
		or not exitButton:IsA("ImageButton")
	then
		return
	end
	fireButton.Name = "TankFireTouchButton"
	exitButton.Name = "TankExitTouchButton"
	local buttonFrame = fireButton.Parent
	if not buttonFrame or not buttonFrame:IsA("GuiObject") then
		return
	end

	local frameSize = buttonFrame.AbsoluteSize
	local buttonSize = math.clamp(
		math.round(frameSize.Y * TOUCH_BUTTON_HEIGHT_RATIO),
		TOUCH_BUTTON_MIN_SIZE,
		TOUCH_BUTTON_MAX_SIZE
	)
	local gap = math.max(14, math.round(buttonSize * 0.18))
	local firePosition = Vector2.new(
		math.max(gap, math.round(frameSize.X - gap - buttonSize)),
		math.max(gap, math.round(frameSize.Y - gap - buttonSize))
	)
	local exitPosition =
		Vector2.new(firePosition.X, math.max(gap, firePosition.Y - buttonSize - gap))
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local jumpButton = playerGui and playerGui:FindFirstChild("JumpButton", true)
	if
		jumpButton
		and jumpButton:IsA("GuiObject")
		and (
			overlaps(firePosition, buttonSize, buttonFrame, jumpButton, gap)
			or overlaps(exitPosition, buttonSize, buttonFrame, jumpButton, gap)
		)
	then
		local jumpLeft = jumpButton.AbsolutePosition.X - buttonFrame.AbsolutePosition.X
		local left = math.max(gap, math.round(jumpLeft - gap - buttonSize))
		firePosition = Vector2.new(left, firePosition.Y)
		exitPosition = Vector2.new(left, exitPosition.Y)
	end

	ContextActionService:SetPosition(ACTION_FIRE, UDim2.fromOffset(firePosition.X, firePosition.Y))
	ContextActionService:SetPosition(ACTION_EXIT, UDim2.fromOffset(exitPosition.X, exitPosition.Y))
	styleTouchButton(fireButton, Color3.fromRGB(230, 123, 45), buttonSize)
	styleTouchButton(exitButton, Color3.fromRGB(70, 86, 105), buttonSize)
end

function VehicleController:_disconnectLayout()
	if self._layoutSizeConnection then
		self._layoutSizeConnection:Disconnect()
		self._layoutSizeConnection = nil
	end
	if self._layoutPositionConnection then
		self._layoutPositionConnection:Disconnect()
		self._layoutPositionConnection = nil
	end
end

function VehicleController:_bindActions()
	if self._actionsBound then
		return
	end
	self._actionsBound = true
	ContextActionService:BindAction(ACTION_FIRE, function(_actionName, inputState)
		if inputState == Enum.UserInputState.Begin then
			local now = os.clock()
			if now - self._lastFireAt >= Config.Factories.TankPlayerFireIntervalSeconds then
				self._lastFireAt = now
				self:_send(VehicleContract.ControlAction.Fire)
			end
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.UserInputType.MouseButton1, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)
	ContextActionService:SetTitle(ACTION_FIRE, "FIRE")
	ContextActionService:SetDescription(ACTION_FIRE, "Fire the tank cannon at the reticle")

	ContextActionService:BindAction(ACTION_EXIT, function(_actionName, inputState)
		if inputState == Enum.UserInputState.Begin then
			self:_send(VehicleContract.ControlAction.Exit)
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.E, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle(ACTION_EXIT, "EXIT")
	ContextActionService:SetDescription(ACTION_EXIT, "Leave the tank and return control to AI")

	task.defer(function()
		if not self._actionsBound then
			return
		end
		self:_layoutTouchButtons()
		local button = ContextActionService:GetButton(ACTION_FIRE)
		local buttonFrame = button and button.Parent
		if buttonFrame and buttonFrame:IsA("GuiObject") then
			self._layoutSizeConnection = buttonFrame
				:GetPropertyChangedSignal("AbsoluteSize")
				:Connect(function()
					self:_layoutTouchButtons()
				end)
			self._layoutPositionConnection = buttonFrame
				:GetPropertyChangedSignal("AbsolutePosition")
				:Connect(function()
					self:_layoutTouchButtons()
				end)
		end
	end)
end

function VehicleController:_unbindActions()
	if not self._actionsBound then
		return
	end
	self._actionsBound = false
	ContextActionService:UnbindAction(ACTION_FIRE)
	ContextActionService:UnbindAction(ACTION_EXIT)
	self:_disconnectLayout()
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
