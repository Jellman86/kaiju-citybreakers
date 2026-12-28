--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local InputKind = require(script.Parent.Parent.InputKind)
local ControlMode = require(script.Parent.Parent.ControlMode)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local OwnThings = require(script.Parent.Parent.OwnThings)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)

local AimController = {}
AimController.__index = AimController

local RENDER_STEP_NAME = "SharedReticleAim"
local AIM_RESPONSE_SECONDS = 0.18
local SAME_POINT_SECONDS = 0.05
-- A giant swings round; it does not flick. A commander turns as fast as a thumb.
local KAIJU_TURN = math.rad(300)
local COMMANDER_TURN = math.rad(1100)
-- How far off the sights may be, on a stick or a thumb, and still find a target.
local KAIJU_ASSIST = math.rad(3.4)
local COMMANDER_ASSIST = math.rad(2.4)
local ASSIST_RANGE = 700
local ASSIST_SECONDS = 0.1
local MAX_HEAD_YAW = math.rad(38)
local MAX_HEAD_PITCH = math.rad(42)
local player = Players.LocalPlayer

type AimJoint = Motor6D | AnimationConstraint

-- Whether the body keeps facing the way the camera looks. With a mouse it always
-- does. A commander with two sticks strafes, as in any shooter. A kaiju on a stick,
-- and anyone on a touch screen, walks where they push and turns to attack.
local function usesCameraFacing(): boolean
	local preferred = InputKind.Get()
	return (PlayerRole.IsKaiju(player) or PlayerRole.IsHuman(player))
		-- Between rounds the pointer belongs to the menus.
		and player:GetAttribute("RoundActive") == true
		and not PanelState.IsOpen()
		and player:GetAttribute("NeedsEvacuation") ~= true
		and (
			preferred == Enum.PreferredInput.KeyboardAndMouse
			or (preferred == Enum.PreferredInput.Gamepad and PlayerRole.IsHuman(player))
		)
end

local function getCharacterParts(): (Humanoid?, BasePart?)
	local character = player.Character
	if not character then
		return nil, nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not humanoid or not rootPart or not rootPart:IsA("BasePart") then
		return humanoid, nil
	end

	return humanoid, rootPart
end

local cachedJoint: AimJoint? = nil

local function findAimJoint(character: Model): AimJoint?
	local aimMotor = character:FindFirstChild("HeadAimMotor", true)
	if aimMotor and aimMotor:IsA("Motor6D") then
		return aimMotor
	end

	local neck = character:FindFirstChild("Neck", true)
	if neck and neck:IsA("Motor6D") then
		return neck
	end
	if neck and neck:IsA("AnimationConstraint") then
		return neck
	end
	return nil
end

-- Looked for once per body; walking the whole kaiju every frame is not free.
local function getAimJoint(character: Model): AimJoint?
	if not cachedJoint or not cachedJoint:IsDescendantOf(character) then
		cachedJoint = findAimJoint(character)
	end
	return cachedJoint
end

local aimParams = RaycastParams.new()
aimParams.FilterType = Enum.RaycastFilterType.Exclude
aimParams.IgnoreWater = false
-- What the kaiju's young are made of is only there for attacks.
local youngParams = RaycastParams.new()
youngParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
youngParams.FilterType = Enum.RaycastFilterType.Include

local youngSeen = {} :: { Instance }

local function isSameList(one: { Instance }, other: { Instance }): boolean
	if #one ~= #other then
		return false
	end
	for index, thing in one do
		if other[index] ~= thing then
			return false
		end
	end
	return true
end

-- Where a commander's sights rest on one of the kaiju's young, if nothing is in front of
-- it. Without this the shot would go to whatever is behind it, and pass it by.
local function youngUnder(ray: Ray, behind: RaycastResult?): Vector3?
	if not PlayerRole.IsHuman(player) then
		return nil
	end
	local young = CollectionService:GetTagged(BroodContract.Tag)
	if #young == 0 then
		return nil
	end
	if not isSameList(young, youngSeen) then
		youngSeen = young
		youngParams.FilterDescendantsInstances = young
	end
	local hit =
		Workspace:Raycast(ray.Origin, ray.Direction.Unit * Config.Combat.AimQueryRange, youngParams)
	return if hit and (not behind or hit.Distance < behind.Distance) then hit.Position else nil
end

local seenThrough = {} :: { Instance }

-- The list is nearly always the one it was the frame before.
local function seeThrough(things: { Instance })
	if not isSameList(things, seenThrough) then
		seenThrough = things
		aimParams.FilterDescendantsInstances = things
	end
end

local function setAimJointPose(aimJoint: AimJoint, pose: CFrame)
	if aimJoint:IsA("Motor6D") and aimJoint.Name == "HeadAimMotor" then
		-- This dedicated visual pivot is not animator-owned, so C0 survives the
		-- engine animation pass while still remaining client-only presentation.
		aimJoint.C0 = pose
		return
	end

	aimJoint.Transform = pose
end

local function getConstrainedAim(
	rootPart: BasePart,
	aimDirection: Vector3
): (Vector3, number, number)
	local localDirection = rootPart.CFrame:VectorToObjectSpace(aimDirection)
	local yaw =
		math.clamp(-math.atan2(localDirection.X, -localDirection.Z), -MAX_HEAD_YAW, MAX_HEAD_YAW)
	local pitch =
		math.clamp(math.asin(math.clamp(localDirection.Y, -1, 1)), -MAX_HEAD_PITCH, MAX_HEAD_PITCH)
	local constrainedLocalDirection = CFrame.Angles(pitch, yaw, 0).LookVector
	local constrainedWorldDirection =
		rootPart.CFrame:VectorToWorldSpace(constrainedLocalDirection).Unit
	return constrainedWorldDirection, pitch, yaw
end

function AimController.new()
	local self = setmetatable({}, AimController)

	self._characterAddedConnection = nil :: RBXScriptConnection?
	self._preferredInputConnection = nil :: RBXScriptConnection?
	self._roleConnection = nil :: RBXScriptConnection?
	self._smoothedAimDirection = nil :: Vector3?
	self._latestAimDirection = nil :: Vector3?
	self._latestAimPoint = nil :: Vector3?
	self._aimViewportPoint = nil :: Vector2?
	self._viewportAt = 0
	self._faceUntil = -math.huge
	self._braced = false
	self._assist = nil :: BasePart?
	self._assistAt = 0

	return self
end

function AimController:_resetAim()
	self._smoothedAimDirection = nil
	self._latestAimDirection = nil
	self._latestAimPoint = nil
	self._aimViewportPoint = nil
	self._assist = nil
end

-- Turns the body to the sights for a while, whatever the feet are doing.
function AimController:FaceFor(seconds: number)
	self._faceUntil = math.max(self._faceUntil, os.clock() + seconds)
end

-- Braced behind a beam: the body follows the sights, but slowly.
function AimController:SetBraced(braced: boolean)
	self._braced = braced
end

function AimController:_configureCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if humanoid and humanoid:IsA("Humanoid") then
		humanoid.AutoRotate = not usesCameraFacing()
	end
	self:_resetAim()
end

function AimController:_updateAimViewportPoint(camera: Camera): Vector2
	local viewportSize = camera.ViewportSize
	-- The offset clears the player's own body; a gun or vehicle sits in the middle.
	local horizontalOffset = if InputKind.Get() == Enum.PreferredInput.KeyboardAndMouse
			and ControlMode.Get() == "OnFoot"
			-- A commander is looked at over the shoulder, which clears it already.
			and PlayerRole.IsKaiju(player)
		then Config.Combat.DesktopReticleHorizontalOffsetFraction
		else 0
	-- A kaiju fills the middle of its own screen, so it looks over its own head.
	local height = if PlayerRole.IsKaiju(player)
			and player:GetAttribute("RoundActive") == true
		then Config.Combat.KaijuReticleHeightFraction
		else 0.5
	local point = Vector2.new(viewportSize.X * (0.5 + horizontalOffset), viewportSize.Y * height)

	local margin = Vector2.new(
		math.max(24, viewportSize.X * Config.Combat.ReticleSafeMarginFraction),
		math.max(24, viewportSize.Y * Config.Combat.ReticleSafeMarginFraction)
	)
	point = Vector2.new(
		math.clamp(point.X, margin.X, math.max(margin.X, viewportSize.X - margin.X)),
		math.clamp(point.Y, margin.Y, math.max(margin.Y, viewportSize.Y - margin.Y))
	)
	self._aimViewportPoint = point
	self._viewportAt = os.clock()
	return point
end

function AimController:_getDesiredAimDirection(rootPart: BasePart, camera: Camera): Vector3
	local viewportPoint = self._aimViewportPoint or self:_updateAimViewportPoint(camera)
	local aimRay = camera:ViewportPointToRay(viewportPoint.X, viewportPoint.Y)
	if aimRay.Direction.Magnitude <= 0.001 then
		return rootPart.CFrame.LookVector
	end

	seeThrough(OwnThings.List())
	local result = Workspace:Raycast(
		aimRay.Origin,
		aimRay.Direction.Unit * Config.Combat.AimQueryRange,
		aimParams
	)
	local young = youngUnder(aimRay, result)
	local targetPosition = if young
		then young
		elseif result then result.Position
		else aimRay.Origin + aimRay.Direction.Unit * Config.Combat.AimQueryRange
	local assist = self:_findAssist(aimRay)
	if assist then
		targetPosition = assist.Position
	end
	self._latestAimPoint = targetPosition
	local character = player.Character
	local head = if character then character:FindFirstChild("Head") else nil
	local firingOrigin = if head and head:IsA("BasePart") then head.Position else rootPart.Position
	local offset = targetPosition - firingOrigin
	return if offset.Magnitude > 0.001 then offset.Unit else rootPart.CFrame.LookVector
end

-- Sticks and thumbs are not as exact as a mouse. When something worth hitting is
-- almost under the sights, and in plain view, the shot goes to it.
function AimController:_findAssist(ray: Ray): BasePart?
	if
		InputKind.Get() == Enum.PreferredInput.KeyboardAndMouse
		or player:GetAttribute("RoundActive") ~= true
	then
		return nil
	end
	local now = os.clock()
	if now - self._assistAt < ASSIST_SECONDS then
		local held = self._assist
		return if held and held.Parent then held else nil
	end
	self._assistAt = now
	self._assist = nil
	local isKaiju = PlayerRole.IsKaiju(player)
	local widest = if isKaiju then KAIJU_ASSIST else COMMANDER_ASSIST
	local best: BasePart? = nil
	local bestAngle = widest
	local direction = ray.Direction.Unit
	local function consider(part: BasePart?)
		if not part then
			return
		end
		local offset = part.Position - ray.Origin
		local distance = offset.Magnitude
		if distance < 4 or distance > ASSIST_RANGE then
			return
		end
		local angle = math.acos(math.clamp(offset.Unit:Dot(direction), -1, 1))
		if angle < bestAngle then
			best, bestAngle = part, angle
		end
	end
	if isKaiju then
		for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
			if vehicle:IsA("Model") then
				consider(vehicle.PrimaryPart)
			end
		end
		for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
			if
				turret:IsA("Model")
				and turret:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human
				and turret:GetAttribute(TurretContract.Attribute.CaptureState)
					~= TurretContract.State.Destroyed
			then
				consider(turret.PrimaryPart)
			end
		end
		for _, other in Players:GetPlayers() do
			if PlayerRole.IsHuman(other) and other.Character then
				consider(other.Character.PrimaryPart)
			end
		end
	else
		for _, hatchling in CollectionService:GetTagged(BroodContract.Tag) do
			if hatchling:IsA("Model") then
				consider(hatchling.PrimaryPart)
			end
		end
		local kaiju = KaijuLocator.Character()
		local shell = kaiju and kaiju:FindFirstChild(KaijuRoster.ShellName)
		for _, spot in if shell then shell:GetChildren() else {} do
			if
				spot:IsA("BasePart")
				and spot:GetAttribute(WeakSpotContract.Attribute.Id) ~= nil
				and spot:GetAttribute(WeakSpotContract.Attribute.Broken) ~= true
			then
				consider(spot)
			end
		end
	end
	local found = best
	if found then
		-- `aimParams` still holds the filter for this frame.
		local offset = found.Position - ray.Origin
		local blocked = Workspace:Raycast(ray.Origin, offset * 0.97, aimParams)
		-- A weak spot has to be facing us; for anything else its whole body will do.
		local target: Instance? = if found:GetAttribute(WeakSpotContract.Attribute.Id) ~= nil
			then found
			else found:FindFirstAncestorOfClass("Model")
		if
			blocked
			and target
			and blocked.Instance ~= target
			and not blocked.Instance:IsDescendantOf(target)
		then
			return nil
		end
	end
	self._assist = found
	return found
end

function AimController:_turnHead(character: Model, rootPart: BasePart, aimDirection: Vector3)
	local aimJoint = getAimJoint(character)
	if not aimJoint then
		return
	end

	local _, pitch, yaw = getConstrainedAim(rootPart, aimDirection)
	setAimJointPose(aimJoint, CFrame.Angles(pitch, yaw, 0))
end

function AimController:_updateFacing(deltaTime: number)
	local humanoid, rootPart = getCharacterParts()
	local camera = Workspace.CurrentCamera
	if not humanoid or not rootPart or not camera or humanoid.Health <= 0 then
		return
	end
	if not PlayerRole.Get(player) then
		return
	end

	self:_updateAimViewportPoint(camera)
	local desiredDirection = self:_getDesiredAimDirection(rootPart, camera)
	self._latestAimDirection = desiredDirection

	if ControlMode.Get() ~= "OnFoot" then
		if humanoid.AutoRotate then
			humanoid.AutoRotate = false
		end
	elseif LaunchRules.IsFlying(player.Character) then
		-- Head over heels: turning it now would only make it twitch.
		humanoid.AutoRotate = false
	elseif self._braced or os.clock() < self._faceUntil or usesCameraFacing() then
		if humanoid.AutoRotate then
			humanoid.AutoRotate = false
		end
		-- Towards what is under the sights rather than along the camera, which on a
		-- kaiju hangs well behind and above.
		local offset = (self._latestAimPoint or rootPart.Position) - rootPart.Position
		local flat = Vector3.new(offset.X, 0, offset.Z)
		if flat.Magnitude < 30 then
			local cameraForward = camera.CFrame.LookVector
			flat = Vector3.new(cameraForward.X, 0, cameraForward.Z)
		end
		if flat.Magnitude > 0.001 then
			local rate = if self._braced
				then math.rad(Config.Combat.BeamBodyTurnDegreesPerSecond)
				elseif PlayerRole.IsKaiju(player) then KAIJU_TURN
				else COMMANDER_TURN
			local look = rootPart.CFrame.LookVector
			local from = math.atan2(-look.X, -look.Z)
			local to = math.atan2(-flat.X, -flat.Z)
			local turn = (to - from + math.pi) % (math.pi * 2) - math.pi
			local step = rate * deltaTime
			if math.abs(turn) > 1e-4 then
				rootPart.CFrame = CFrame.new(rootPart.Position)
					* CFrame.Angles(0, from + math.clamp(turn, -step, step), 0)
			end
		end
	elseif not humanoid.AutoRotate then
		humanoid.AutoRotate = true
	end

	if not PlayerRole.IsKaiju(player) then
		self._smoothedAimDirection = nil
		return
	end

	local currentDirection = self._smoothedAimDirection or desiredDirection
	local alpha = 1 - math.exp(-deltaTime / AIM_RESPONSE_SECONDS)
	local blendedDirection = currentDirection:Lerp(desiredDirection, alpha)
	local smoothedDirection = if blendedDirection.Magnitude > 0.001
		then blendedDirection.Unit
		else desiredDirection
	self._smoothedAimDirection = getConstrainedAim(rootPart, smoothedDirection)

	local character = player.Character
	if character then
		self:_turnHead(character, rootPart, self._smoothedAimDirection)
	end
end

function AimController:GetAimDirection(): Vector3
	if self._latestAimDirection then
		return self._latestAimDirection
	end

	local _, rootPart = getCharacterParts()
	local camera = Workspace.CurrentCamera
	if rootPart and camera then
		self:_updateAimViewportPoint(camera)
		return self:_getDesiredAimDirection(rootPart, camera)
	end
	return if rootPart then rootPart.CFrame.LookVector else -Vector3.zAxis
end

-- What the sights are on.
function AimController:GetAimPoint(): Vector3
	local point = self._latestAimPoint
	if point then
		return point
	end
	local _, rootPart = getCharacterParts()
	return if rootPart then rootPart.Position + rootPart.CFrame.LookVector * 200 else Vector3.zero
end

-- For weapons that do not fire from the character's head.
function AimController:GetAimDirectionFrom(origin: Vector3?): Vector3
	local point = self._latestAimPoint
	if origin and point then
		local offset = point - origin
		if offset.Magnitude > 1 then
			return offset.Unit
		end
	end
	return self:GetAimDirection()
end

function AimController:GetAimViewportPoint(): Vector2
	local camera = Workspace.CurrentCamera
	if not camera then
		return Vector2.zero
	end
	-- Half a dozen others ask in every frame, and it is worked out once in each of them
	-- while there is somebody to aim.
	local point = self._aimViewportPoint
	if point and os.clock() - self._viewportAt < SAME_POINT_SECONDS then
		return point
	end
	return self:_updateAimViewportPoint(camera)
end

function AimController:Start()
	if player.Character then
		self:_configureCharacter(player.Character)
	end

	self._characterAddedConnection = player.CharacterAdded:Connect(function(character)
		self:_configureCharacter(character)
	end)
	self._preferredInputConnection = InputKind.Changed:Connect(function()
		self:_resetAim()
		if player.Character then
			self:_configureCharacter(player.Character)
		end
	end)
	self._roleConnection = player:GetAttributeChangedSignal(PlayerRole.Attribute):Connect(function()
		self:_resetAim()
		if player.Character then
			self:_configureCharacter(player.Character)
		end
	end)

	RunService:BindToRenderStep(
		RENDER_STEP_NAME,
		-- After CameraController has put the view over the commander's shoulder.
		Enum.RenderPriority.Camera.Value + 2,
		function(deltaTime)
			self:_updateFacing(deltaTime)
		end
	)
end

function AimController:Destroy()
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

	local humanoid = getCharacterParts()
	if humanoid then
		humanoid.AutoRotate = true
	end
	local character = player.Character
	local aimJoint = if character then getAimJoint(character) else nil
	if aimJoint then
		setAimJointPose(aimJoint, CFrame.identity)
	end
end

return AimController
