--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local CameraController = {}
CameraController.__index = CameraController

local RENDER_STEP_NAME = "SharedThirdPersonCamera"
local player = Players.LocalPlayer

local function isKaiju(): boolean
	return PlayerRole.IsKaiju(player)
end

local function getCameraMetrics()
	local activeVehicleId = player:GetAttribute(VehicleContract.PlayerAttribute)
	if type(activeVehicleId) == "string" and activeVehicleId ~= "" then
		return Config.Vehicle
	end
	return if isKaiju() then Config.StarterKaiju else Config.Human
end

local function usesMouseCamera(): boolean
	return (PlayerRole.IsKaiju(player) or PlayerRole.IsHuman(player))
		and player:GetAttribute("MenuOpen") ~= true
		and player:GetAttribute("NeedsEvacuation") ~= true
		and UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
end

local function getCharacterRoot(): (Model?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not rootPart or not rootPart:IsA("BasePart") then
		return character, nil
	end

	return character, rootPart
end

function CameraController.new()
	local self = setmetatable({}, CameraController)

	self._characterAddedConnection = nil :: RBXScriptConnection?
	self._inputChangedConnection = nil :: RBXScriptConnection?
	self._preferredInputConnection = nil :: RBXScriptConnection?
	self._roleConnection = nil :: RBXScriptConnection?
	self._vehicleConnection = nil :: RBXScriptConnection?
	self._menuConnection = nil :: RBXScriptConnection?
	self._mouseCameraEnabled = false
	self._yaw = 0
	self._pitch = 0
	self._distance = Config.StarterKaiju.CameraMaxZoom

	return self
end

function CameraController:_configureCharacter(character: Model)
	local metrics = getCameraMetrics()
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.CameraOffset = Vector3.new(0, metrics.CameraFocusHeight, 0)
	end

	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = metrics.CameraFieldOfView
	end
	player.CameraMinZoomDistance = metrics.CameraMinZoom
	player.CameraMaxZoomDistance = metrics.CameraMaxZoom
	self._distance = math.clamp(self._distance, metrics.CameraMinZoom, metrics.CameraMaxZoom)
end

function CameraController:_setMouseCaptured(isCaptured: boolean)
	UserInputService.MouseBehavior = if isCaptured
		then Enum.MouseBehavior.LockCenter
		else Enum.MouseBehavior.Default
	UserInputService.MouseIconEnabled = not isCaptured
end

function CameraController:_enableMouseCamera()
	if self._mouseCameraEnabled or not usesMouseCamera() then
		return
	end

	local camera = Workspace.CurrentCamera
	local _, rootPart = getCharacterRoot()
	if not camera or not rootPart then
		return
	end

	local cameraLook = camera.CFrame.LookVector
	local metrics = getCameraMetrics()
	self._yaw = math.atan2(-cameraLook.X, -cameraLook.Z)
	self._pitch = math.clamp(
		math.asin(math.clamp(cameraLook.Y, -1, 1)),
		math.rad(metrics.CameraPitchMinDegrees),
		math.rad(metrics.CameraPitchMaxDegrees)
	)

	local focusPosition = rootPart.Position + Vector3.new(0, metrics.CameraFocusHeight, 0)
	self._distance = math.clamp(
		(camera.CFrame.Position - focusPosition).Magnitude,
		metrics.CameraMinZoom,
		metrics.CameraMaxZoom
	)

	camera.CameraType = Enum.CameraType.Scriptable
	self._mouseCameraEnabled = true
	self:_setMouseCaptured(not GuiService.MenuIsOpen)
end

function CameraController:_disableMouseCamera()
	if not self._mouseCameraEnabled then
		return
	end

	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Custom
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end

	self._mouseCameraEnabled = false
	self:_setMouseCaptured(false)
end

function CameraController:_updateInputMode()
	if usesMouseCamera() then
		self:_enableMouseCamera()
	else
		self:_disableMouseCamera()
	end
end

function CameraController:_updateCamera()
	if not usesMouseCamera() then
		return
	end
	if not self._mouseCameraEnabled then
		self:_enableMouseCamera()
	end

	local character, rootPart = getCharacterRoot()
	local camera = Workspace.CurrentCamera
	if not self._mouseCameraEnabled or not character or not rootPart or not camera then
		return
	end

	local menuIsOpen = GuiService.MenuIsOpen
	self:_setMouseCaptured(not menuIsOpen)
	if not menuIsOpen then
		local metrics = getCameraMetrics()
		local mouseDelta = UserInputService:GetMouseDelta()
		self._yaw -= mouseDelta.X * metrics.MouseCameraSensitivity
		self._pitch = math.clamp(
			self._pitch - mouseDelta.Y * metrics.MouseCameraSensitivity,
			math.rad(metrics.CameraPitchMinDegrees),
			math.rad(metrics.CameraPitchMaxDegrees)
		)
	end

	local metrics = getCameraMetrics()
	local cameraRotation = CFrame.fromOrientation(self._pitch, self._yaw, 0)
	local focusPosition = rootPart.Position
		+ Vector3.new(0, metrics.CameraFocusHeight, 0)
		+ cameraRotation.RightVector * metrics.CameraShoulderOffset
	local desiredPosition = focusPosition - cameraRotation.LookVector * self._distance

	local raycastParams = RaycastParams.new()
	raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	local cameraFilter = { character }
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local seatPart = humanoid and humanoid.SeatPart
	local seatedModel = seatPart and seatPart:FindFirstAncestorOfClass("Model")
	if seatedModel then
		table.insert(cameraFilter, seatedModel)
	end
	raycastParams.FilterDescendantsInstances = cameraFilter
	if PlayerRole.IsKaiju(player) then
		-- A giant's camera only respects the land; buildings in the way turn
		-- translucent instead (see CityVisualController).
		raycastParams.FilterType = Enum.RaycastFilterType.Include
		raycastParams.FilterDescendantsInstances = { Workspace.Terrain }
		raycastParams.IgnoreWater = true
	end

	local collision =
		Workspace:Raycast(focusPosition, desiredPosition - focusPosition, raycastParams)
	local cameraPosition = if collision
		then collision.Position + collision.Normal * metrics.CameraCollisionPadding
		else desiredPosition

	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(cameraPosition, cameraPosition + cameraRotation.LookVector)
	camera.Focus = CFrame.new(focusPosition)
end

function CameraController:Start()
	local metrics = getCameraMetrics()
	player.CameraMinZoomDistance = metrics.CameraMinZoom
	player.CameraMaxZoomDistance = metrics.CameraMaxZoom

	self._characterAddedConnection = player.CharacterAdded:Connect(function(character)
		self:_configureCharacter(character)
		self._mouseCameraEnabled = false
		self:_updateInputMode()
	end)

	self._preferredInputConnection = UserInputService:GetPropertyChangedSignal("PreferredInput")
		:Connect(function()
			self:_updateInputMode()
		end)
	self._roleConnection = player:GetAttributeChangedSignal(PlayerRole.Attribute):Connect(function()
		self:_disableMouseCamera()
		if player.Character then
			self:_configureCharacter(player.Character)
		end
		self._distance = getCameraMetrics().CameraMaxZoom
		self:_updateInputMode()
	end)
	self._vehicleConnection = player
		:GetAttributeChangedSignal(VehicleContract.PlayerAttribute)
		:Connect(function()
			self:_disableMouseCamera()
			if player.Character then
				self:_configureCharacter(player.Character)
			end
			self._distance = getCameraMetrics().CameraMaxZoom
			self:_updateInputMode()
		end)
	self._menuConnection = player:GetAttributeChangedSignal("MenuOpen"):Connect(function()
		self:_updateInputMode()
	end)
	self._evacConnection = player:GetAttributeChangedSignal("NeedsEvacuation"):Connect(function()
		self:_updateInputMode()
	end)

	self._inputChangedConnection = UserInputService.InputChanged:Connect(
		function(input, gameProcessedEvent)
			if gameProcessedEvent or not self._mouseCameraEnabled then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseWheel then
				local currentMetrics = getCameraMetrics()
				self._distance = math.clamp(
					self._distance - input.Position.Z * currentMetrics.CameraZoomStep,
					currentMetrics.CameraMinZoom,
					currentMetrics.CameraMaxZoom
				)
			end
		end
	)

	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value, function()
		self:_updateCamera()
	end)

	if player.Character then
		self:_configureCharacter(player.Character)
	end
	self:_updateInputMode()
end

function CameraController:Destroy()
	RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	if self._characterAddedConnection then
		self._characterAddedConnection:Disconnect()
		self._characterAddedConnection = nil
	end
	if self._preferredInputConnection then
		self._preferredInputConnection:Disconnect()
		self._preferredInputConnection = nil
	end
	if self._roleConnection then
		self._roleConnection:Disconnect()
		self._roleConnection = nil
	end
	if self._vehicleConnection then
		self._vehicleConnection:Disconnect()
		self._vehicleConnection = nil
	end
	if self._menuConnection then
		self._menuConnection:Disconnect()
		self._menuConnection = nil
	end
	if self._evacConnection then
		self._evacConnection:Disconnect()
		self._evacConnection = nil
	end
	if self._inputChangedConnection then
		self._inputChangedConnection:Disconnect()
		self._inputChangedConnection = nil
	end
	self:_disableMouseCamera()
end

return CameraController
