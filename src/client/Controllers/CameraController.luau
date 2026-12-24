--!strict

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local ControlMode = require(script.Parent.Parent.ControlMode)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

local SPAWN_SETTLE_SECONDS = 2
local SPAWN_JUMP_STUDS = 30

local CameraController = {}
CameraController.__index = CameraController

local RENDER_STEP_NAME = "SharedThirdPersonCamera"
local FOLLOW_STEP_NAME = "VehicleTurnFollow"
local ZOOM_SETTLE_SECONDS = 0.15
local player = Players.LocalPlayer

local function isKaiju(): boolean
	return PlayerRole.IsKaiju(player)
end

local function getCameraMetrics()
	local mode = ControlMode.Get()
	if mode == "Tank" then
		return Config.Vehicle
	elseif mode == "Mobility" then
		return if player:GetAttribute("ActiveMobilityKind") == "ArcadeHeli"
			then Config.HelicopterCamera
			else Config.Vehicle
	elseif mode == "Turret" then
		return Config.TurretCamera
	end
	if player:GetAttribute("RoundActive") ~= true then
		-- A fallen kaiju is still kaiju-sized until the round is cleared away.
		local character = player.Character
		return if character and character:GetAttribute("KaijuId")
			then Config.StarterKaiju
			else Config.Lobby
	end
	return if isKaiju() then Config.StarterKaiju else Config.Human
end

-- In a round everyone starts zoomed out; on the command deck that is over the rail.
local function getStartingDistance(): number
	local metrics = getCameraMetrics()
	return if metrics == Config.Lobby
		then metrics.CameraMinZoom + (metrics.CameraMaxZoom - metrics.CameraMinZoom) * 0.25
		else metrics.CameraMaxZoom
end

local function usesMouseCamera(): boolean
	return (PlayerRole.IsKaiju(player) or PlayerRole.IsHuman(player))
		-- Between rounds the pointer belongs to the menus.
		and player:GetAttribute("RoundActive") == true
		and not PanelState.IsOpen()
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

-- Manning a gun puts the view behind the gun, not behind the gunner.
local function getMannedTurret(): Model?
	local mode, turretId = ControlMode.Get()
	if mode ~= "Turret" then
		return nil
	end
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		if turret:IsA("Model") and turret:GetAttribute(TurretContract.Attribute.Id) == turretId then
			return turret
		end
	end
	return nil
end

function CameraController.new()
	local self = setmetatable({}, CameraController)

	self._characterAddedConnection = nil :: RBXScriptConnection?
	self._inputChangedConnection = nil :: RBXScriptConnection?
	self._preferredInputConnection = nil :: RBXScriptConnection?
	self._roleConnection = nil :: RBXScriptConnection?
	self._modeConnections = {} :: { RBXScriptConnection }
	self._turret = nil :: Model?
	self._turretAnchor = nil :: Part?
	self._vehicleYaw = nil :: number?
	self._panelConnections = {} :: { RBXScriptConnection }
	self._mouseCameraEnabled = false
	self._zoomToken = 0
	self._yaw = 0
	self._pitch = 0
	self._distance = Config.StarterKaiju.CameraMaxZoom

	return self
end

local function setZoomRange(minimum: number, maximum: number)
	-- Roblox clamps each limit against the other, so open the range before closing it.
	player.CameraMaxZoomDistance = math.max(maximum, player.CameraMinZoomDistance)
	player.CameraMinZoomDistance = minimum
	player.CameraMaxZoomDistance = maximum
end

-- Puts the camera at a distance the player can then zoom away from. Roblox's own
-- camera (touch and gamepad) has no setter for it, so its range closes for a moment.
function CameraController:_moveToDistance(distance: number)
	self._distance = distance
	self._zoomToken += 1
	local token = self._zoomToken
	if usesMouseCamera() then
		return
	end
	setZoomRange(distance, distance)
	task.delay(ZOOM_SETTLE_SECONDS, function()
		if token == self._zoomToken then
			local metrics = getCameraMetrics()
			setZoomRange(metrics.CameraMinZoom, metrics.CameraMaxZoom)
		end
	end)
end

function CameraController:_configureCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if player.Character ~= character then
		return
	end
	-- Read after the wait: the round may have started in the meantime.
	local metrics = getCameraMetrics()
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.CameraOffset = Vector3.new(0, metrics.CameraFocusHeight, 0)
	end

	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = metrics.CameraFieldOfView
	end
	setZoomRange(metrics.CameraMinZoom, metrics.CameraMaxZoom)
	self._distance = math.clamp(self._distance, metrics.CameraMinZoom, metrics.CameraMaxZoom)
end

function CameraController:_applySubject()
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local turret = self._turret
	if self._turretAnchor then
		self._turretAnchor:Destroy()
		self._turretAnchor = nil
	end
	if camera then
		if turret and turret.Parent then
			-- A still point above the gun: the muzzle swings with the aim, and a view
			-- hung from it would swing too.
			local anchor = Instance.new("Part")
			anchor.Name = "TurretCameraAnchor"
			anchor.Anchored = true
			anchor.CanCollide = false
			anchor.CanQuery = false
			anchor.CanTouch = false
			anchor.Transparency = 1
			anchor.Size = Vector3.one
			anchor.Position = turret:GetPivot().Position
				+ Vector3.new(0, Config.TurretCamera.CameraFocusHeight, 0)
			anchor.Parent = Workspace
			self._turretAnchor = anchor
			camera.CameraSubject = anchor
		elseif humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

-- A new character starts by looking the way it is facing: spawns point at whatever
-- the player should see first. The server moves it to its spawn a moment after it
-- appears here, so a jump in the first seconds turns the view again.
function CameraController:_faceForward(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") then
		return
	end
	local started, last = os.clock(), nil :: Vector3?
	while player.Character == character and os.clock() - started < SPAWN_SETTLE_SECONDS do
		local position = root.Position
		local camera = Workspace.CurrentCamera
		if camera and (not last or (position - last).Magnitude > SPAWN_JUMP_STUDS) then
			local look = root.CFrame.LookVector
			if last then
				self:_moveToDistance(getStartingDistance())
			end
			if self._mouseCameraEnabled then
				self._yaw = math.atan2(-look.X, -look.Z)
			else
				local eye = position - look * getStartingDistance() + Vector3.new(0, 6, 0)
				camera.CFrame = CFrame.lookAt(eye, position + Vector3.new(0, 2, 0))
			end
		end
		last = position
		RunService.Heartbeat:Wait()
	end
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
		self:_applySubject()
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

-- Steering turns the view with the vehicle, on top of whatever the player is
-- doing with the mouse, stick or thumb.
function CameraController:_followVehicleTurn()
	local mode = ControlMode.Get()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	if not seat or (mode ~= "Tank" and mode ~= "Mobility") then
		self._vehicleYaw = nil
		return
	end
	local look = seat.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local previous = self._vehicleYaw
	self._vehicleYaw = yaw
	if not previous then
		return
	end
	local turn = (yaw - previous + math.pi) % (math.pi * 2) - math.pi
	if math.abs(turn) < 1e-5 then
		return
	end
	if self._mouseCameraEnabled then
		self._yaw += turn
		return
	end
	local camera = Workspace.CurrentCamera
	if camera then
		local focus = CFrame.new(camera.Focus.Position)
		camera.CFrame = focus * CFrame.Angles(0, turn, 0) * focus:ToObjectSpace(camera.CFrame)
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

	local metrics = getCameraMetrics()
	local menuIsOpen = GuiService.MenuIsOpen
	self:_setMouseCaptured(not menuIsOpen)
	if not menuIsOpen then
		local mouseDelta = UserInputService:GetMouseDelta()
		self._yaw -= mouseDelta.X * metrics.MouseCameraSensitivity
		self._pitch = math.clamp(
			self._pitch - mouseDelta.Y * metrics.MouseCameraSensitivity,
			math.rad(metrics.CameraPitchMinDegrees),
			math.rad(metrics.CameraPitchMaxDegrees)
		)
	end

	local cameraRotation = CFrame.fromOrientation(self._pitch, self._yaw, 0)
	local turret = self._turret
	local anchor = if turret and turret.Parent
		then turret:GetPivot().Position
		else rootPart.Position
	local focusPosition = anchor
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
	if turret then
		table.insert(cameraFilter, turret)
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
	setZoomRange(metrics.CameraMinZoom, metrics.CameraMaxZoom)

	self._characterAddedConnection = player.CharacterAdded:Connect(function(character)
		self:_configureCharacter(character)
		if player.Character == character then
			self:_moveToDistance(getStartingDistance())
		end
		self:_disableMouseCamera()
		-- Roblox moves its own camera to a new character only when nothing has
		-- changed the camera's type. Touch and gamepad rely on it, so make sure.
		local camera = Workspace.CurrentCamera
		if camera and player.Character == character and not usesMouseCamera() then
			camera.CameraType = Enum.CameraType.Custom
			self:_applySubject()
		end
		self:_updateInputMode()
		self:_faceForward(character)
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
		self:_moveToDistance(getStartingDistance())
		self:_updateInputMode()
	end)
	self._modeConnections = ControlMode.OnChanged(function()
		local yaw, pitch = self._yaw, self._pitch
		self._turret = getMannedTurret()
		self:_disableMouseCamera()
		if player.Character then
			self:_configureCharacter(player.Character)
		end
		self:_applySubject()
		local zoom = getCameraMetrics()
		self:_moveToDistance(zoom.CameraMinZoom + (zoom.CameraMaxZoom - zoom.CameraMinZoom) * 0.7)
		self:_updateInputMode()
		self._yaw, self._pitch = yaw, pitch
	end)
	self._panelConnections = PanelState.OnChanged(function()
		self:_updateInputMode()
	end)
	self._roundConnection = player:GetAttributeChangedSignal("RoundActive"):Connect(function()
		self:_disableMouseCamera()
		if player.Character then
			self:_configureCharacter(player.Character)
		end
		self:_moveToDistance(getStartingDistance())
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

	RunService:BindToRenderStep(FOLLOW_STEP_NAME, Enum.RenderPriority.Camera.Value - 1, function()
		self:_followVehicleTurn()
	end)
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
	RunService:UnbindFromRenderStep(FOLLOW_STEP_NAME)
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
	for _, connection in self._modeConnections do
		connection:Disconnect()
	end
	table.clear(self._modeConnections)
	for _, connection in self._panelConnections do
		connection:Disconnect()
	end
	table.clear(self._panelConnections)
	if self._roundConnection then
		self._roundConnection:Disconnect()
		self._roundConnection = nil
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
	if self._turretAnchor then
		self._turretAnchor:Destroy()
		self._turretAnchor = nil
	end
end

return CameraController
