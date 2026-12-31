--!strict

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CityRuin = require(ReplicatedStorage.Shared.CityRuin)
local Config = require(ReplicatedStorage.Shared.Config)
local InputKind = require(script.Parent.Parent.InputKind)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local ControlMode = require(script.Parent.Parent.ControlMode)
local Driving = require(script.Parent.Parent.Driving)
local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local GrabVisual = require(script.Parent.Parent.Effects.GrabVisual)
local PilotedVehicle = require(script.Parent.Parent.PilotedVehicle)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuSprint = require(ReplicatedStorage.Shared.KaijuSprint)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local Sights = require(script.Parent.Parent.Sights)
local SprintController = require(script.Parent.SprintController)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local SPAWN_SETTLE_SECONDS = 2
local SPAWN_JUMP_STUDS = 30
-- Roblox's camera turns to a direction of its own a frame or two after a character
-- appears, so ours is held for a moment on touch and gamepad.
local SPAWN_HOLD_SECONDS = 0.35

local CameraController = {}
CameraController.__index = CameraController

local RENDER_STEP_NAME = "SharedThirdPersonCamera"
local FOLLOW_STEP_NAME = "VehicleTurnFollow"
local SHOULDER_STEP_NAME = "CommanderShoulderCamera"
local ZOOM_SETTLE_SECONDS = 0.15
local KAIJU_ZOOM_PER_LEVEL = 0.12
local KAIJU_RISE_PER_LEVEL = 16
-- How quickly the view steps back to show something, and returns.
local AWE_SECONDS = 0.7
local player = Players.LocalPlayer

local function isKaiju(): boolean
	return PlayerRole.IsKaiju(player)
end

-- A kaiju that has evolved is seen from further back and from higher up, over what has
-- grown on its back.
local KAIJU_VIEWS = {} :: { any }
for level = 0, KaijuForm.Last do
	local view: any = table.clone(Config.StarterKaiju)
	view.CameraMaxZoom *= 1 + KAIJU_ZOOM_PER_LEVEL * level
	view.CameraMinZoom *= 1 + KAIJU_ZOOM_PER_LEVEL * level
	view.CameraFocusHeight += KAIJU_RISE_PER_LEVEL * level
	KAIJU_VIEWS[level + 1] = view
end

local function kaijuView(): any
	return KAIJU_VIEWS[KaijuForm.Level(player.Character) + 1]
end

-- Drives this long after the player last looked about before the view comes round, and
-- how briskly it does, by wheel and by stick.
local LOOK_SECONDS = 1.1
local LOOKED_ABOUT = math.cos(math.rad(0.35))
local DRIFT_PACE = 0.15
local WHEEL_DRIFT = 2.2
local STICK_DRIFT = 1.3
local RIDE_FIELD_OF_VIEW = 9

local function getCameraMetrics()
	local mode = ControlMode.Get()
	if mode == "Tank" then
		return if ControlMode.IsInJet()
				or player:GetAttribute(VehicleContract.PlayerKindAttribute) == "Gunship"
			then Config.HelicopterCamera
			else Config.Vehicle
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
		return if character and character:GetAttribute("KaijuId") then kaijuView() else Config.Lobby
	end
	return if isKaiju() then kaijuView() else Config.Human
end

local function focusHeight(metrics: any): number
	return metrics.CameraFocusHeight
		+ if table.find(KAIJU_VIEWS, metrics)
			then KaijuRoster.Of(player.Character).cameraRise
			else 0
end

-- A commander on foot in a round is seen over the shoulder, whatever they play on.
local function usesShoulderCamera(): boolean
	return getCameraMetrics() == Config.Human and PlayerRole.IsHuman(player)
end

-- Where the camera goes: out to the shoulder, then back, stopping at walls.
local function shoulderPosition(
	focus: Vector3,
	rotation: CFrame,
	shoulder: number,
	distance: number,
	padding: number,
	params: RaycastParams
): (Vector3, Vector3)
	local side = rotation.RightVector * shoulder
	local wall = Workspace:Raycast(focus, side * 1.3, params)
	if wall then
		side = side.Unit * math.max(0, wall.Distance - math.abs(shoulder) * 0.3)
	end
	local from = focus + side
	local back = -rotation.LookVector * distance
	local behind = Workspace:Raycast(from, back, params)
	return if behind then behind.Position + behind.Normal * padding else from + back, from
end

-- These are asked with every frame, so there is one of each. A giant's view only stops at
-- the land.
local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Include
landParams.FilterDescendantsInstances = { Workspace.Terrain }
landParams.IgnoreWater = true
local cameraParams = RaycastParams.new()
cameraParams.FilterType = Enum.RaycastFilterType.Exclude
local shoulderFilter = RaycastParams.new()
shoulderFilter.FilterType = Enum.RaycastFilterType.Exclude
shoulderFilter.RespectCanCollide = true
local shoulderOf: Model? = nil

local function shoulderParams(character: Model): RaycastParams
	if shoulderOf ~= character then
		shoulderOf = character
		shoulderFilter.FilterDescendantsInstances = { character }
	end
	return shoulderFilter
end

-- In a round everyone starts zoomed out; on the command deck that is over the rail.
local function getStartingDistance(): number
	local metrics = getCameraMetrics()
	return if metrics == Config.Lobby
		then metrics.CameraMinZoom + (metrics.CameraMaxZoom - metrics.CameraMinZoom) * 0.25
		elseif metrics == Config.Human then Config.Human.CameraStartZoom
		else metrics.CameraMaxZoom
end

local function usesMouseCamera(): boolean
	return (PlayerRole.IsKaiju(player) or PlayerRole.IsHuman(player))
		-- Between rounds the pointer belongs to the menus.
		and player:GetAttribute("RoundActive") == true
		and not PanelState.IsOpen()
		and player:GetAttribute("NeedsEvacuation") ~= true
		and not PanelState.IsDown()
		and InputKind.Get() == Enum.PreferredInput.KeyboardAndMouse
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
	self._growthConnection = nil :: RBXScriptConnection?
	self._modeConnections = {} :: { RBXScriptConnection }
	self._turret = nil :: Model?
	self._turretAnchor = nil :: Part?
	self._vehicleYaw = nil :: number?
	self._climbYaw = nil :: number?
	self._seatSeen = nil :: BasePart?
	self._panelConnections = {} :: { RBXScriptConnection }
	self._mouseCameraEnabled = false
	self._zoomToken = 0
	self._yaw = 0
	self._pitch = 0
	self._distance = Config.StarterKaiju.CameraMaxZoom
	-- 0 is the ordinary view, 1 is careful aim.
	self._sighted = 0
	self._rush = 0
	self._lastRotation = nil :: CFrame?
	-- Where the view points as far as we have turned it, when the player last turned
	-- it, and how wide speed has opened it.
	self._ownLook = nil :: Vector3?
	self._lookedAt = -math.huge
	self._ride = 0
	-- How far the view has stepped back to take in a falling city, and until when it does.
	self._awe = 0
	self._aweUntil = 0
	self._fallen = {} :: { [string]: boolean }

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
		humanoid.CameraOffset = Vector3.new(0, focusHeight(metrics), 0)
	end

	local camera = Workspace.CurrentCamera
	if camera then
		camera.FieldOfView = metrics.CameraFieldOfView
	end
	setZoomRange(metrics.CameraMinZoom, metrics.CameraMaxZoom)
	self._distance = math.clamp(self._distance, metrics.CameraMinZoom, metrics.CameraMaxZoom)
end

-- Steps back as the kaiju it is behind grows.
function CameraController:_followGrowth(character: Model)
	if self._growthConnection then
		self._growthConnection:Disconnect()
	end
	self._growthConnection = character
		:GetAttributeChangedSignal(KaijuGrowth.Attribute)
		:Connect(function()
			if player.Character ~= character or ControlMode.Get() ~= "OnFoot" then
				return
			end
			self:_configureCharacter(character)
			self:_moveToDistance(getStartingDistance())
		end)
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

-- A little way behind a character, looking where it looks.
local function viewBehind(root: BasePart): CFrame
	local position = root.Position
	local eye = position - root.CFrame.LookVector * getStartingDistance() + Vector3.new(0, 6, 0)
	return CFrame.lookAt(eye, position + Vector3.new(0, 2, 0))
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
	local holdUntil = 0
	while player.Character == character and os.clock() - started < SPAWN_SETTLE_SECONDS do
		local position = root.Position
		local camera = Workspace.CurrentCamera
		local look = root.CFrame.LookVector
		if not last or (position - last).Magnitude > SPAWN_JUMP_STUDS then
			holdUntil = os.clock() + SPAWN_HOLD_SECONDS
			if last then
				self:_moveToDistance(getStartingDistance())
			end
			if self._mouseCameraEnabled then
				self._yaw = math.atan2(-look.X, -look.Z)
			end
		end
		if
			camera
			and os.clock() < holdUntil
			and not self._mouseCameraEnabled
			and camera.CameraType == Enum.CameraType.Custom
		then
			camera.CFrame = viewBehind(root)
		end
		last = position
		RunService.Heartbeat:Wait()
	end
end

-- For whatever has had the camera for a scene to hand it back: behind the player's own
-- character, looking the way it faces. Without a character the view is still theirs, and
-- goes to the next one when it appears.
function CameraController:TakeBack()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	self:_disableMouseCamera()
	camera.CameraType = Enum.CameraType.Custom
	camera.FieldOfView = getCameraMetrics().CameraFieldOfView
	self:_applySubject()
	local _, root = getCharacterRoot()
	if root then
		camera.CFrame = viewBehind(root)
		camera.Focus = root.CFrame
	end
	self:_moveToDistance(getStartingDistance())
	self:_updateInputMode()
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

	local focusPosition = rootPart.Position + Vector3.new(0, focusHeight(metrics), 0)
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

-- Sitting in a vehicle makes Roblox's camera follow the seat: it drops our height
-- above the vehicle and swings round by itself. Sticks and thumbs steer by where the
-- camera looks, so a view that turns on its own would fight the driver.
local function keepOwnSubject()
	local camera = Workspace.CurrentCamera
	local subject = camera and camera.CameraSubject
	if camera and subject and subject:IsA("VehicleSeat") then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			camera.CameraSubject = humanoid
		end
	end
end

-- Turns the view about whoever it is looking at.
function CameraController:_turnView(turn: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	elseif self._mouseCameraEnabled then
		self._yaw += turn
		return
	end
	local focus = CFrame.new(camera.Focus.Position)
	camera.CFrame = focus * CFrame.Angles(0, turn, 0) * focus:ToObjectSpace(camera.CFrame)
end

-- Hanging on to the kaiju's back: the view swings round to it, since that is what there is
-- to shoot at, and then turns when it turns.
function CameraController:_followClimb()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local camera = Workspace.CurrentCamera
	if not ClimbRules.IsOn(character) or not root or not root:IsA("BasePart") or not camera then
		self._climbYaw = nil
		return
	end
	local look = root.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local before = self._climbYaw
	self._climbYaw = yaw
	local view = camera.CFrame.LookVector
	local turn = yaw - (before or math.atan2(-view.X, -view.Z))
	self:_turnView((turn + math.pi) % (math.pi * 2) - math.pi)
end

-- Whoever climbs into something looks out over its nose from then on. They came up to it
-- from any side at all, and a stick steers by the view: without this the first push sent a
-- helicopter off backwards.
function CameraController:_lookOverNose(seat: BasePart)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local look = seat.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	if self._mouseCameraEnabled then
		self._yaw = yaw
		return
	end
	local view = camera.CFrame.LookVector
	local turn = yaw - math.atan2(-view.X, -view.Z)
	local focus = CFrame.new(camera.Focus.Position)
	camera.CFrame = focus * CFrame.Angles(0, turn, 0) * focus:ToObjectSpace(camera.CFrame)
end

-- Steering with a wheel turns the view with the vehicle, on top of whatever the
-- player is doing with the mouse. A stick or a thumb steers by where the camera looks,
-- so there the view only drifts round behind, the way Roblox's own does on foot. It
-- leaves alone anyone who is looking about, and everything with a gun, which points
-- where they look.
function CameraController:_followVehicleTurn(deltaTime: number)
	local mode = ControlMode.Get()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = if humanoid and not ControlMode.IsInJet() then humanoid.SeatPart else nil
	local ridden = seat and seat:FindFirstAncestorOfClass("Model")
	local drives = seat ~= nil and (mode == "Tank" or mode == "Mobility")
	if seat and drives and self._seatSeen ~= seat then
		self:_lookOverNose(seat)
	end
	self._seatSeen = if drives then seat else nil
	if
		not seat
		-- A kaiju is turning it, or it is going head over heels.
		or (ridden ~= nil and GrabTarget.IsTaken(ridden))
		or (mode ~= "Tank" and mode ~= "Mobility")
		or (mode == "Tank" and not Driving.TurnsWithWheel())
		or (
			mode == "Tank"
			and player:GetAttribute(VehicleContract.PlayerKindAttribute) == "Gunship"
		)
	then
		self._vehicleYaw = nil
		self._ownLook = nil
		return
	end
	local look = seat.CFrame.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local previous = self._vehicleYaw
	self._vehicleYaw = yaw
	if not previous then
		return
	end
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local wheel = Driving.TurnsWithWheel()
	local turn = if wheel then (yaw - previous + math.pi) % (math.pi * 2) - math.pi else 0
	if mode == "Mobility" then
		turn += self:_driftBehind(camera, yaw, wheel, deltaTime)
	end
	if self._mouseCameraEnabled then
		self._yaw += turn
		self._ownLook = CFrame.fromOrientation(self._pitch, self._yaw, 0).LookVector
		return
	end
	if math.abs(turn) > 1e-5 then
		local focus = CFrame.new(camera.Focus.Position)
		camera.CFrame = focus * CFrame.Angles(0, turn, 0) * focus:ToObjectSpace(camera.CFrame)
	end
	self._ownLook = camera.CFrame.LookVector
end

-- How far to swing in behind a car that is being driven along.
function CameraController:_driftBehind(
	camera: Camera,
	yaw: number,
	wheel: boolean,
	deltaTime: number
): number
	local pace = PilotedVehicle.Pace()
	if
		pace < DRIFT_PACE
		or PilotedVehicle.Reversing()
		or Driving.ComesTowards()
		or os.clock() - self._lookedAt < LOOK_SECONDS
	then
		return 0
	end
	local look = camera.CFrame.LookVector
	local behind = (yaw - math.atan2(-look.X, -look.Z) + math.pi) % (math.pi * 2) - math.pi
	return behind * (1 - math.exp(-deltaTime * pace * (if wheel then WHEEL_DRIFT else STICK_DRIFT)))
end

-- After the camera has had its turn: notices the player looking about, and opens the
-- view up with speed.
function CameraController:_updateRide(deltaTime: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local own = self._ownLook
	if own and camera.CFrame.LookVector:Dot(own) < LOOKED_ABOUT then
		self._lookedAt = os.clock()
	end
	if not PilotedVehicle.Pose() or ControlMode.IsInJet() then
		self._ride = 0
		return
	end
	self._ride += (PilotedVehicle.Pace() - self._ride) * (1 - math.exp(-deltaTime * 3))
	camera.FieldOfView = getCameraMetrics().CameraFieldOfView + RIDE_FIELD_OF_VIEW * self._ride
end

-- What there is to see at the fall of a city is seen: the player of a kaiju close to one
-- gets a wider view until most of it is down. They go on steering it all the while.
function CameraController:WatchCities(snapshot: any)
	if snapshot.phase ~= "Active" then
		table.clear(self._fallen)
		return
	end
	local character = player.Character
	for _, core in snapshot.coreSnapshots or {} do
		if core.state ~= "Destroyed" or self._fallen[core.cityId] then
			continue
		end
		self._fallen[core.cityId] = true
		if
			isKaiju()
			and character
			and core.position
			and (core.position - character:GetPivot().Position).Magnitude
				< Config.StarterKaiju.CameraAweRange
		then
			self._aweUntil = os.clock() + CityRuin.FallDelay + CityRuin.FallSeconds * 0.8
		end
	end
end

-- After the camera has had its turn, whoever moves it, so that no zoom has to change.
function CameraController:_updateAwe(deltaTime: number)
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local ends = if character then character:GetAttribute(RampageRules.RageAttribute) else nil
	local isCalm = player:GetAttribute("ReducedEffects") == true
	local wanted = if not isKaiju()
			or player:GetAttribute("RoundActive") ~= true
			or isCalm
		then 0
		elseif os.clock() < self._aweUntil then 1
		elseif
			type(ends) == "number" and Workspace:GetServerTimeNow() < ends
		then Config.StarterKaiju.CameraRageShare
		else 0
	self._awe += (wanted - self._awe) * (1 - math.exp(-deltaTime / AWE_SECONDS))
	if self._awe < 0.004 then
		self._awe = 0
	elseif camera and PanelState.IsDown() == false then
		local look = camera.CFrame.LookVector
		local back = (
			Vector3.yAxis * Config.StarterKaiju.CameraAweRise
			- look * Config.StarterKaiju.CameraAweDistance
		) * self._awe
		local hill = Workspace:Raycast(camera.CFrame.Position, back, landParams)
		camera.CFrame += if hill then back.Unit * math.max(0, hill.Distance - 4) else back
	end
end

-- Beside the gun and not behind it, for sticks and thumbs, whose camera is Roblox's.
function CameraController:_stepAside()
	local camera = Workspace.CurrentCamera
	if
		camera
		and self._turret
		and self._turretAnchor
		and not self._mouseCameraEnabled
		and camera.CameraType == Enum.CameraType.Custom
	then
		camera.CFrame += camera.CFrame.RightVector * Config.TurretCamera.CameraShoulderOffset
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
	if ControlMode.IsInJet() then
		-- JetController has the view.
		return
	end
	if not menuIsOpen then
		local mouseDelta = UserInputService:GetMouseDelta()
		local sensitivity = metrics.MouseCameraSensitivity
			* (1 + (Config.Human.SightedSensitivity - 1) * self._sighted)
		self._yaw -= mouseDelta.X * sensitivity
		self._pitch = math.clamp(
			self._pitch - mouseDelta.Y * sensitivity,
			math.rad(metrics.CameraPitchMinDegrees),
			math.rad(metrics.CameraPitchMaxDegrees)
		)
	end

	local cameraRotation = CFrame.fromOrientation(self._pitch, self._yaw, 0)
	if usesShoulderCamera() then
		local human = Config.Human
		local head = rootPart.Position + Vector3.new(0, human.CameraFocusHeight, 0)
		local position, from = shoulderPosition(
			head,
			cameraRotation,
			human.CameraShoulderOffset
				+ (human.SightedShoulderOffset - human.CameraShoulderOffset) * self._sighted,
			self._distance + (human.SightedZoom - self._distance) * self._sighted,
			human.CameraCollisionPadding,
			shoulderParams(character)
		)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(position, position + cameraRotation.LookVector)
		camera.Focus = CFrame.new(from)
		return
	end

	local turret = self._turret
	local anchor = if turret and turret.Parent
		then turret:GetPivot().Position
		else rootPart.Position
	local focusPosition = anchor
		+ Vector3.new(0, focusHeight(metrics), 0)
		+ cameraRotation.RightVector * metrics.CameraShoulderOffset
	local desiredPosition = focusPosition - cameraRotation.LookVector * self._distance

	-- A giant's camera only respects the land; buildings in the way turn translucent
	-- instead (see CityVisualController).
	local raycastParams = landParams
	if not PlayerRole.IsKaiju(player) then
		raycastParams = cameraParams
		local cameraFilter = { character }
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local seatPart = humanoid and humanoid.SeatPart
		local seatedModel = seatPart and seatPart:FindFirstAncestorOfClass("Model")
		if seatedModel then
			table.insert(cameraFilter, seatedModel)
			-- Nor whoever is holding it, or there is nothing to see but the inside of a hand.
			local holder = GrabVisual.HolderOf(seatedModel)
			if holder then
				table.insert(cameraFilter, holder)
			end
		end
		if turret then
			table.insert(cameraFilter, turret)
		end
		raycastParams.FilterDescendantsInstances = cameraFilter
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

-- Moves in while the player takes aim, and out again.
function CameraController:_updateSights(deltaTime: number)
	local human = Config.Human
	local wanted = if usesShoulderCamera() and Sights.Held() then 1 else 0
	local before = self._sighted
	self._sighted += (wanted - before) * (1 - math.exp(-deltaTime / human.SightedSeconds))
	if math.abs(self._sighted - wanted) < 0.004 then
		self._sighted = wanted
	end
	-- A run opens the view up a little, which is most of what makes it feel quick.
	local wasRushing = self._rush
	local character = player.Character
	local rushing = if (usesShoulderCamera() and SprintController.IsRunning())
			or (character and character:GetAttribute(KaijuSprint.Attribute) == true)
		then 1
		else 0
	self._rush += (rushing - wasRushing) * (1 - math.exp(-deltaTime / 0.16))
	if math.abs(self._rush - rushing) < 0.004 then
		self._rush = rushing
	end
	local camera = Workspace.CurrentCamera
	if camera and (self._sighted > 0 or before > 0 or self._rush > 0 or wasRushing > 0) then
		camera.FieldOfView = getCameraMetrics().CameraFieldOfView
			+ (human.SightedFieldOfView - human.CameraFieldOfView) * self._sighted
			+ human.SprintFieldOfView * self._rush
	end
end

-- Roblox's own camera, which sticks and thumbs drive, looks at the middle of the
-- player's back. This moves it over the shoulder after it has done its work; it
-- only keeps the way it looks from one frame to the next, so it never notices.
function CameraController:_updateShoulder(deltaTime: number)
	self:_updateSights(deltaTime)
	local camera = Workspace.CurrentCamera
	local character, rootPart = getCharacterRoot()
	if
		self._mouseCameraEnabled
		or not camera
		or not character
		or not rootPart
		or camera.CameraType ~= Enum.CameraType.Custom
		or not usesShoulderCamera()
	then
		self._lastRotation = nil
		return
	end
	local human = Config.Human
	local rotation = camera.CFrame.Rotation
	local last = self._lastRotation
	if last and self._sighted > 0 then
		-- A gentler stick while aiming.
		local share = 1 + (human.SightedSensitivity - 1) * self._sighted
		local slowed = last:Lerp(rotation, share).LookVector
		rotation = CFrame.lookAt(Vector3.zero, slowed)
	end
	self._lastRotation = rotation
	local distance = (camera.CFrame.Position - camera.Focus.Position).Magnitude
	local position = shoulderPosition(
		rootPart.Position + Vector3.new(0, human.CameraFocusHeight, 0),
		rotation,
		human.CameraShoulderOffset
			+ (human.SightedShoulderOffset - human.CameraShoulderOffset) * self._sighted,
		distance + (math.min(distance, human.SightedZoom) - distance) * self._sighted,
		human.CameraCollisionPadding,
		shoulderParams(character)
	)
	camera.CFrame = rotation + position
end

function CameraController:Start()
	local metrics = getCameraMetrics()
	setZoomRange(metrics.CameraMinZoom, metrics.CameraMaxZoom)

	self._characterAddedConnection = player.CharacterAdded:Connect(function(character)
		self:_followGrowth(character)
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

	self._preferredInputConnection = InputKind.Changed:Connect(function()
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
	-- While they are down the camera belongs to DownedController.
	self._downConnection = player
		:GetAttributeChangedSignal(RespawnRules.Attribute)
		:Connect(function()
			if PanelState.IsDown() then
				self:_disableMouseCamera()
				return
			end
			local camera = Workspace.CurrentCamera
			if camera then
				camera.CameraType = Enum.CameraType.Custom
			end
			self:_applySubject()
			self:_updateInputMode()
			if player.Character then
				self:_faceForward(player.Character)
			end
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

	RunService:BindToRenderStep(
		FOLLOW_STEP_NAME,
		Enum.RenderPriority.Camera.Value - 1,
		function(deltaTime)
			keepOwnSubject()
			self:_followVehicleTurn(deltaTime)
			self:_followClimb()
		end
	)
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value, function()
		self:_updateCamera()
	end)
	RunService:BindToRenderStep(
		SHOULDER_STEP_NAME,
		Enum.RenderPriority.Camera.Value + 1,
		function(deltaTime)
			self:_updateShoulder(deltaTime)
			self:_updateRide(deltaTime)
			self:_stepAside()
			self:_updateAwe(deltaTime)
		end
	)

	if player.Character then
		self:_followGrowth(player.Character)
		self:_configureCharacter(player.Character)
	end
	self:_updateInputMode()
end

function CameraController:Destroy()
	RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	RunService:UnbindFromRenderStep(FOLLOW_STEP_NAME)
	RunService:UnbindFromRenderStep(SHOULDER_STEP_NAME)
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
	if self._growthConnection then
		self._growthConnection:Disconnect()
		self._growthConnection = nil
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
	if self._downConnection then
		self._downConnection:Disconnect()
		self._downConnection = nil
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
