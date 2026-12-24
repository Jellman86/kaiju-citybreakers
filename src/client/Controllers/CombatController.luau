--!strict

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local BeamVisual = require(script.Parent.Parent.Effects.BeamVisual)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local KaijuPoser = require(script.Parent.Parent.Effects.KaijuPoser)
local Sfx = require(script.Parent.Parent.Effects.Sfx)

type AbilityResult = Types.AbilityResult

local ACTION_BASIC_ATTACK = "KaijuBasicAttack"
local ACTION_CHARGE = "KaijuCharge"
local ACTION_BEAM = "KaijuEnergyBeam"
local ACTION_HUMAN_FIRE = "HumanBlasterFire"
local TOUCH_BUTTON_MIN_SIZE = 72
local TOUCH_BUTTON_MAX_SIZE = 96
local TOUCH_BUTTON_FRAME_HEIGHT_RATIO = 0.25
local TOUCH_BUTTON_GAP_RATIO = 0.16
local player = Players.LocalPlayer

local CombatController = {}
CombatController.__index = CombatController

function CombatController.new(
	abilityRequestRemote: RemoteEvent,
	abilityResultRemote: RemoteEvent,
	aimController: any
)
	local self = setmetatable({}, CombatController)

	self._abilityRequestRemote = abilityRequestRemote
	self._abilityResultRemote = abilityResultRemote
	self._aimController = aimController
	self._chargeCooldownVisualToken = 0
	self._beamCooldownVisualToken = 0
	self._beamChannelToken = 0
	self._activeBeamSequence = nil :: number?
	self._beamVisual = nil :: any
	self._sequence = 0
	self._lastRequestedAt = -math.huge
	self._lastChargeRequestedAt = -math.huge
	self._plantedUntil = -math.huge
	self._lastBeamRequestedAt = -math.huge
	self._lastHumanFireRequestedAt = -math.huge
	self._predictedSmashSequence = nil :: number?
	self._poser = KaijuPoser.new()
	self._kindConnection = nil :: RBXScriptConnection?
	self._jumpLayoutConnections = {} :: { RBXScriptConnection }
	self._playerGuiDescendantAddedConnection = nil :: RBXScriptConnection?
	self._resultConnection = nil :: RBXScriptConnection?
	self._touchLayoutConnection = nil :: RBXScriptConnection?
	self._touchLayoutPositionConnection = nil :: RBXScriptConnection?
	self._roleConnection = nil :: RBXScriptConnection?
	self._roundConnection = nil :: RBXScriptConnection?
	self._vehicleConnection = nil :: RBXScriptConnection?
	self._turretPilotConnection = nil :: RBXScriptConnection?
	self._mobilityConnection = nil :: RBXScriptConnection?
	self._aimReticleGui = nil :: ScreenGui?
	self._reticleRenderConnection = nil :: RBXScriptConnection?
	self._actionsBound = false
	self._beamVisual = BeamVisual.new(function()
		self:_pulseCamera(3.5, 0.025, 0.11)
	end)

	return self
end

function CombatController:_createAimReticle()
	if self._aimReticleGui then
		return
	end
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	if not playerGui then
		return
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = "CombatAimHud"
	-- Same origin as the camera viewport, so an aim point needs no conversion.
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15

	local reticle = Instance.new("Frame")
	reticle.Name = "AimReticle"
	reticle.AnchorPoint = Vector2.new(0.5, 0.5)
	reticle.Position = UDim2.fromScale(0.5, 0.5)
	reticle.Size = UDim2.fromOffset(26, 26)
	reticle.BackgroundTransparency = 1
	reticle.Active = false
	reticle.Parent = gui

	for _, definition in
		{
			{ name = "Top", position = UDim2.fromOffset(12, 1), size = UDim2.fromOffset(2, 7) },
			{ name = "Bottom", position = UDim2.fromOffset(12, 18), size = UDim2.fromOffset(2, 7) },
			{ name = "Left", position = UDim2.fromOffset(1, 12), size = UDim2.fromOffset(7, 2) },
			{ name = "Right", position = UDim2.fromOffset(18, 12), size = UDim2.fromOffset(7, 2) },
		}
	do
		local line = Instance.new("Frame")
		line.Name = definition.name
		line.Position = definition.position
		line.Size = definition.size
		line.BackgroundColor3 = Color3.fromRGB(230, 249, 255)
		line.BackgroundTransparency = 0.12
		line.BorderSizePixel = 0
		line.Parent = reticle
	end

	gui.Parent = playerGui
	self._aimReticleGui = gui
	self._reticleRenderConnection = RunService.RenderStepped:Connect(function()
		-- Only show a sight when there is something to aim at.
		gui.Enabled = player:GetAttribute("RoundActive") == true and not PanelState.IsOpen()
		if gui.Enabled then
			local point = self._aimController:GetAimViewportPoint()
			reticle.Position = UDim2.fromOffset(point.X, point.Y)
		end
	end)
end

function CombatController:_destroyAimReticle()
	if self._reticleRenderConnection then
		self._reticleRenderConnection:Disconnect()
		self._reticleRenderConnection = nil
	end
	if self._aimReticleGui then
		self._aimReticleGui:Destroy()
		self._aimReticleGui = nil
	end
end

function CombatController:_requestHumanFire()
	local activeVehicleId = player:GetAttribute(VehicleContract.PlayerAttribute)
	local activeTurretId = player:GetAttribute("ActiveTurretId")
	local activeMobilityId = player:GetAttribute("ActiveMobilityVehicleId")
	if
		not PlayerRole.IsHuman(player)
		or (type(activeVehicleId) == "string" and activeVehicleId ~= "")
		or (type(activeTurretId) == "string" and activeTurretId ~= "")
		or (type(activeMobilityId) == "string" and activeMobilityId ~= "")
	then
		return
	end
	local now = os.clock()
	if now - self._lastHumanFireRequestedAt < Config.Combat.HumanFireCooldownSeconds then
		return
	end

	self._lastHumanFireRequestedAt = now
	self._sequence += 1
	self._abilityRequestRemote:FireServer({
		abilityId = "humanFire",
		sequence = self._sequence,
		aimDirection = self._aimController:GetAimDirection(),
	})
end

local function activeKind(): KaijuRoster.Kind
	return KaijuRoster.Get(player:GetAttribute(KaijuRoster.ActiveAttribute))
end

local function specialCooldown(): number
	return if activeKind().special == "Quake"
		then Config.Combat.QuakeCooldownSeconds
		else Config.Combat.BeamCooldownSeconds
end

-- The third attack is whatever this kaiju is known for.
function CombatController:_requestSpecial()
	if activeKind().special == "Quake" then
		self:_requestQuake()
	else
		self:_requestBeam()
	end
end

function CombatController:_requestQuake()
	local character = player.Character
	if not PlayerRole.IsKaiju(player) or not character then
		return
	end
	local now = os.clock()
	if now - self._lastBeamRequestedAt < Config.Combat.QuakeCooldownSeconds then
		return
	end
	self._lastBeamRequestedAt = now
	self._sequence += 1
	self._abilityRequestRemote:FireServer({ abilityId = "quake", sequence = self._sequence })
	local center = CombatVisuals.QuakeWindup(character)
	self:_plant(character)
	self._poser:Play(character, "Quake", function()
		CombatVisuals.Quake(character, center)
		self:_pulseCamera(9, 0.06, 0.4)
	end)
	self:_startBeamCooldownVisual()
end

-- Both fists are in the air: the kaiju stands still until they land, so the quake
-- goes off under it and where the warning showed.
function CombatController:_plant(character: Model)
	self._plantedUntil = os.clock() + Config.Combat.QuakeWindupSeconds
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.WalkSpeed == 0 then
		return
	end
	local speed = humanoid.WalkSpeed
	humanoid.WalkSpeed = 0
	task.delay(Config.Combat.QuakeWindupSeconds + 0.1, function()
		-- An evolution may have set a new speed meanwhile; leave that alone.
		if humanoid.Parent and humanoid.WalkSpeed == 0 then
			humanoid.WalkSpeed = speed
		end
	end)
end

function CombatController:_requestBeam()
	if not PlayerRole.IsKaiju(player) then
		return
	end
	local now = os.clock()
	if now - self._lastBeamRequestedAt < Config.Combat.BeamCooldownSeconds then
		return
	end

	self._lastBeamRequestedAt = now
	self._sequence += 1
	local sequence = self._sequence
	local aimDirection = self._aimController:GetAimDirection()
	self._abilityRequestRemote:FireServer({
		abilityId = "beam",
		sequence = sequence,
		aimDirection = aimDirection,
	})
	self._activeBeamSequence = sequence
	self._beamChannelToken += 1
	local channelToken = self._beamChannelToken
	task.spawn(function()
		local endsAt = os.clock() + Config.Combat.BeamDurationSeconds
		while
			self._beamChannelToken == channelToken
			and self._activeBeamSequence == sequence
			and os.clock() < endsAt
		do
			task.wait(Config.Combat.BeamAimUpdateIntervalSeconds)
			if self._beamChannelToken ~= channelToken then
				break
			end
			self._abilityRequestRemote:FireServer({
				abilityId = "beamAim",
				sequence = sequence,
				aimDirection = self._aimController:GetAimDirection(),
			})
		end
	end)
	self:_emitBeamMuzzleFeedback(aimDirection)
	if player.Character then
		self._poser:Play(player.Character, "Beam")
	end
	local head = player.Character and player.Character:FindFirstChild("Head")
	if head and head:IsA("BasePart") then
		Sfx.Play("BeamStart", head.Position)
	end
	self:_startBeamCooldownVisual()
end

-- Seconds until charge and the special can be used again.
function CombatController:GetCooldowns(): (number, number)
	local now = os.clock()
	return math.max(0, Config.Combat.ChargeCooldownSeconds - (now - self._lastChargeRequestedAt)),
		math.max(0, specialCooldown() - (now - self._lastBeamRequestedAt))
end

function CombatController:_requestBasicAttack()
	if not PlayerRole.IsKaiju(player) then
		return
	end
	local now = os.clock()
	if
		now - self._lastRequestedAt < Config.Combat.BasicAttackCooldownSeconds
		-- A swing now would replace the quake it is in the middle of.
		or now < self._plantedUntil
	then
		return
	end

	self._lastRequestedAt = now
	self._sequence += 1
	local sequence = self._sequence
	local character = player.Character
	self._predictedSmashSequence = sequence
	if not character then
		self._abilityRequestRemote:FireServer({
			abilityId = "basic",
			sequence = sequence,
			aimDirection = self._aimController:GetAimDirection(),
		})
		return
	end

	self._poser:Play(character, "Smash", function()
		if
			self._predictedSmashSequence == sequence
			and player.Character == character
			and PlayerRole.IsKaiju(player)
		then
			self._abilityRequestRemote:FireServer({
				abilityId = "basic",
				sequence = sequence,
				aimDirection = self._aimController:GetAimDirection(),
			})
		end
	end)
end

function CombatController:_resetBeamCooldownVisual()
	self._beamCooldownVisualToken += 1
	ContextActionService:SetTitle(ACTION_BEAM, activeKind().specialLabel)
	local button = ContextActionService:GetButton(ACTION_BEAM)
	if button and button:IsA("ImageButton") then
		button.ImageTransparency = 0
	end
end

function CombatController:_startBeamCooldownVisual()
	self._beamCooldownVisualToken += 1
	local visualToken = self._beamCooldownVisualToken

	task.spawn(function()
		while visualToken == self._beamCooldownVisualToken do
			local remaining = specialCooldown() - (os.clock() - self._lastBeamRequestedAt)
			if remaining <= 0 then
				break
			end

			ContextActionService:SetTitle(ACTION_BEAM, string.format("%.1f", remaining))
			local button = ContextActionService:GetButton(ACTION_BEAM)
			if button and button:IsA("ImageButton") then
				button.ImageTransparency = 0.42
			end
			task.wait(0.1)
		end

		if visualToken == self._beamCooldownVisualToken then
			self:_resetBeamCooldownVisual()
		end
	end)
end

function CombatController:_requestCharge()
	if not PlayerRole.IsKaiju(player) then
		return
	end
	local now = os.clock()
	if
		now - self._lastChargeRequestedAt < Config.Combat.ChargeCooldownSeconds
		or now < self._plantedUntil
	then
		return
	end

	self._lastChargeRequestedAt = now
	self._sequence += 1
	self._abilityRequestRemote:FireServer({
		abilityId = "charge",
		sequence = self._sequence,
		aimDirection = self._aimController:GetAimDirection(),
	})
	if player.Character then
		self._poser:Play(player.Character, "Charge")
	end
	self:_startChargeCooldownVisual()
end

function CombatController:_resetChargeCooldownVisual()
	self._chargeCooldownVisualToken += 1
	ContextActionService:SetTitle(ACTION_CHARGE, "CHARGE")
	local button = ContextActionService:GetButton(ACTION_CHARGE)
	if button and button:IsA("ImageButton") then
		button.ImageTransparency = 0
	end
end

function CombatController:_startChargeCooldownVisual()
	self._chargeCooldownVisualToken += 1
	local visualToken = self._chargeCooldownVisualToken

	task.spawn(function()
		while visualToken == self._chargeCooldownVisualToken do
			local remaining = Config.Combat.ChargeCooldownSeconds
				- (os.clock() - self._lastChargeRequestedAt)
			if remaining <= 0 then
				break
			end

			ContextActionService:SetTitle(ACTION_CHARGE, string.format("%.1f", remaining))
			local button = ContextActionService:GetButton(ACTION_CHARGE)
			if button and button:IsA("ImageButton") then
				button.ImageTransparency = 0.42
			end
			task.wait(0.1)
		end

		if visualToken == self._chargeCooldownVisualToken then
			self:_resetChargeCooldownVisual()
		end
	end)
end

function CombatController:_pulseCamera(
	fieldOfViewKick: number,
	kickSeconds: number,
	settleSeconds: number
)
	if player:GetAttribute("ReducedEffects") == true then
		return
	end
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end

	local outward = TweenService:Create(camera, TweenInfo.new(kickSeconds, Enum.EasingStyle.Quad), {
		FieldOfView = Config.StarterKaiju.CameraFieldOfView + fieldOfViewKick,
	})
	local inward = TweenService:Create(
		camera,
		TweenInfo.new(settleSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			FieldOfView = Config.StarterKaiju.CameraFieldOfView,
		}
	)
	outward:Play()
	outward.Completed:Once(function()
		inward:Play()
	end)
end

function CombatController:_emitBeamMuzzleFeedback(aimDirection: Vector3)
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not rootPart or not rootPart:IsA("BasePart") then
		return
	end

	local shell = character:FindFirstChild(KaijuRoster.ShellName)
	local muzzle = shell and shell:FindFirstChild("Muzzle")
	local origin = if muzzle and muzzle:IsA("BasePart")
		then muzzle.Position + aimDirection * (muzzle.Size.Z * 0.5)
		else rootPart.Position
			+ Vector3.new(0, Config.Combat.BeamOriginHeight, 0)
			+ aimDirection * 5

	local attachment = Instance.new("Attachment")
	attachment.Name = "BeamMuzzleBurst"
	attachment.Position = origin
	attachment.Parent = workspace.Terrain

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "BeamChargeSparks"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(250, 226, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(168, 78, 255)),
	})
	emitter.LightEmission = 1
	emitter.Lifetime = NumberRange.new(0.12, 0.22)
	emitter.Speed = NumberRange.new(10, 18)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rate = 0
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Parent = attachment
	emitter:Emit(26)

	local light = Instance.new("PointLight")
	light.Name = "BeamMuzzleLight"
	light.Color = Color3.fromRGB(204, 128, 255)
	light.Brightness = 4
	light.Range = 22
	light.Shadows = false
	light.Parent = attachment
	TweenService:Create(
		light,
		TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Brightness = 0, Range = 5 }
	):Play()
	Debris:AddItem(attachment, 0.45)
end

local function styleTouchButton(button: ImageButton, color: Color3, buttonSize: number)
	button.AnchorPoint = Vector2.zero
	button.Size = UDim2.fromOffset(buttonSize, buttonSize)
	button.ImageColor3 = color

	local stroke = button:FindFirstChild("KaijuButtonStroke")
	if not stroke then
		stroke = Instance.new("UIStroke")
		stroke.Name = "KaijuButtonStroke"
		stroke.Color = Color3.fromRGB(235, 248, 245)
		stroke.Thickness = 3
		stroke.Transparency = 0.2
		stroke.Parent = button
	end

	local corner = button:FindFirstChild("KaijuButtonCorner")
	if not corner then
		corner = Instance.new("UICorner")
		corner.Name = "KaijuButtonCorner"
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = button
	end
end

local function overlapsGuiObject(
	localPosition: Vector2,
	buttonSize: number,
	buttonFrame: GuiObject,
	other: GuiObject,
	clearance: number
): boolean
	if not other.Visible or other.AbsoluteSize.X <= 0 or other.AbsoluteSize.Y <= 0 then
		return false
	end

	local buttonTopLeft = buttonFrame.AbsolutePosition + localPosition
	local buttonBottomRight = buttonTopLeft + Vector2.new(buttonSize, buttonSize)
	local clearanceVector = Vector2.new(clearance, clearance)
	local otherTopLeft = other.AbsolutePosition - clearanceVector
	local otherBottomRight = other.AbsolutePosition + other.AbsoluteSize + clearanceVector

	return buttonTopLeft.X < otherBottomRight.X
		and buttonBottomRight.X > otherTopLeft.X
		and buttonTopLeft.Y < otherBottomRight.Y
		and buttonBottomRight.Y > otherTopLeft.Y
end

function CombatController:_layoutTouchButtons()
	local smashButton = ContextActionService:GetButton(ACTION_BASIC_ATTACK)
	local chargeButton = ContextActionService:GetButton(ACTION_CHARGE)
	local beamButton = ContextActionService:GetButton(ACTION_BEAM)
	if
		not smashButton
		or not smashButton:IsA("ImageButton")
		or not chargeButton
		or not chargeButton:IsA("ImageButton")
		or not beamButton
		or not beamButton:IsA("ImageButton")
	then
		return
	end
	smashButton.Name = "SmashTouchButton"
	chargeButton.Name = "ChargeTouchButton"
	beamButton.Name = "BeamTouchButton"

	local buttonFrame = smashButton.Parent
	if not buttonFrame or not buttonFrame:IsA("GuiObject") then
		return
	end

	local frameSize = buttonFrame.AbsoluteSize
	local buttonSize = math.clamp(
		math.round(frameSize.Y * TOUCH_BUTTON_FRAME_HEIGHT_RATIO),
		TOUCH_BUTTON_MIN_SIZE,
		TOUCH_BUTTON_MAX_SIZE
	)
	local gap = math.max(12, math.round(buttonSize * TOUCH_BUTTON_GAP_RATIO))
	local margin = gap
	local rightColumnX = math.max(margin, math.round(frameSize.X - margin - buttonSize))
	local bottomRowY = math.max(margin, math.round(frameSize.Y - margin - buttonSize))
	local requiredSideBySideWidth = buttonSize * 3 + gap * 2 + margin * 2

	local smashPosition = Vector2.new(rightColumnX, bottomRowY)
	local chargePosition: Vector2
	local beamPosition: Vector2
	if frameSize.X >= requiredSideBySideWidth then
		chargePosition = Vector2.new(rightColumnX - buttonSize - gap, bottomRowY)
		beamPosition = Vector2.new(rightColumnX - (buttonSize + gap) * 2, bottomRowY)
	else
		chargePosition = Vector2.new(rightColumnX, math.max(margin, bottomRowY - buttonSize - gap))
		beamPosition =
			Vector2.new(rightColumnX, math.max(margin, bottomRowY - (buttonSize + gap) * 2))
	end

	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local jumpButton = playerGui and playerGui:FindFirstChild("JumpButton", true)
	if
		jumpButton
		and jumpButton:IsA("GuiObject")
		and (
			overlapsGuiObject(smashPosition, buttonSize, buttonFrame, jumpButton, gap)
			or overlapsGuiObject(chargePosition, buttonSize, buttonFrame, jumpButton, gap)
			or overlapsGuiObject(beamPosition, buttonSize, buttonFrame, jumpButton, gap)
		)
	then
		local jumpLeftInFrame = jumpButton.AbsolutePosition.X - buttonFrame.AbsolutePosition.X
		local screenLeftInFrame = -buttonFrame.AbsolutePosition.X
		local smashLeftOfJumpX = math.round(jumpLeftInFrame - gap - buttonSize)
		local chargeLeftOfJumpX = smashLeftOfJumpX - buttonSize - gap
		local beamLeftOfJumpX = chargeLeftOfJumpX - buttonSize - gap

		if beamLeftOfJumpX >= screenLeftInFrame + margin then
			smashPosition = Vector2.new(smashLeftOfJumpX, bottomRowY)
			chargePosition = Vector2.new(chargeLeftOfJumpX, bottomRowY)
			beamPosition = Vector2.new(beamLeftOfJumpX, bottomRowY)
		else
			local obstacleColumnX = math.max(screenLeftInFrame + margin, smashLeftOfJumpX)
			smashPosition = Vector2.new(obstacleColumnX, bottomRowY)
			chargePosition =
				Vector2.new(obstacleColumnX, math.max(margin, bottomRowY - buttonSize - gap))
			beamPosition =
				Vector2.new(obstacleColumnX, math.max(margin, bottomRowY - (buttonSize + gap) * 2))
		end
	end

	ContextActionService:SetPosition(
		ACTION_BASIC_ATTACK,
		UDim2.fromOffset(smashPosition.X, smashPosition.Y)
	)
	ContextActionService:SetPosition(
		ACTION_CHARGE,
		UDim2.fromOffset(chargePosition.X, chargePosition.Y)
	)
	ContextActionService:SetPosition(ACTION_BEAM, UDim2.fromOffset(beamPosition.X, beamPosition.Y))
	styleTouchButton(smashButton, Color3.fromRGB(230, 105, 59), buttonSize)
	styleTouchButton(chargeButton, Color3.fromRGB(35, 190, 178), buttonSize)
	styleTouchButton(
		beamButton,
		if activeKind().special == "Quake"
			then activeKind().accent
			else Color3.fromRGB(34, 133, 222),
		buttonSize
	)
end

function CombatController:_layoutHumanTouchButton()
	local fireButton = ContextActionService:GetButton(ACTION_HUMAN_FIRE)
	if not fireButton or not fireButton:IsA("ImageButton") then
		return
	end
	fireButton.Name = "HumanFireTouchButton"
	local buttonFrame = fireButton.Parent
	if not buttonFrame or not buttonFrame:IsA("GuiObject") then
		return
	end

	local frameSize = buttonFrame.AbsoluteSize
	local buttonSize = math.clamp(
		math.round(frameSize.Y * TOUCH_BUTTON_FRAME_HEIGHT_RATIO),
		TOUCH_BUTTON_MIN_SIZE,
		TOUCH_BUTTON_MAX_SIZE
	)
	local gap = math.max(12, math.round(buttonSize * TOUCH_BUTTON_GAP_RATIO))
	local position = Vector2.new(
		math.max(gap, math.round(frameSize.X - gap - buttonSize)),
		math.max(gap, math.round(frameSize.Y - gap - buttonSize))
	)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local jumpButton = playerGui and playerGui:FindFirstChild("JumpButton", true)
	if
		jumpButton
		and jumpButton:IsA("GuiObject")
		and overlapsGuiObject(position, buttonSize, buttonFrame, jumpButton, gap)
	then
		local jumpLeftInFrame = jumpButton.AbsolutePosition.X - buttonFrame.AbsolutePosition.X
		local screenLeftInFrame = -buttonFrame.AbsolutePosition.X
		position = Vector2.new(
			math.max(screenLeftInFrame + gap, math.round(jumpLeftInFrame - gap - buttonSize)),
			position.Y
		)
	end

	ContextActionService:SetPosition(ACTION_HUMAN_FIRE, UDim2.fromOffset(position.X, position.Y))
	styleTouchButton(fireButton, Color3.fromRGB(52, 145, 230), buttonSize)
end

function CombatController:_layoutRoleTouchButtons()
	if PlayerRole.IsKaiju(player) then
		self:_layoutTouchButtons()
	elseif PlayerRole.IsHuman(player) then
		local activeVehicleId = player:GetAttribute(VehicleContract.PlayerAttribute)
		if type(activeVehicleId) == "string" and activeVehicleId ~= "" then
			return
		end
		self:_layoutHumanTouchButton()
	end
end

function CombatController:_disconnectJumpLayoutConnections()
	for _, connection in self._jumpLayoutConnections do
		connection:Disconnect()
	end
	table.clear(self._jumpLayoutConnections)
end

function CombatController:_watchJumpButton(instance: Instance)
	if instance.Name ~= "JumpButton" or not instance:IsA("GuiObject") then
		return
	end

	self:_disconnectJumpLayoutConnections()
	local jumpButton = instance :: GuiObject
	local function relayout()
		task.defer(function()
			if jumpButton.Parent then
				self:_layoutRoleTouchButtons()
			end
		end)
	end

	for _, propertyName in { "AbsolutePosition", "AbsoluteSize", "Visible" } do
		table.insert(
			self._jumpLayoutConnections,
			jumpButton:GetPropertyChangedSignal(propertyName):Connect(relayout)
		)
	end
	relayout()
end

function CombatController:_disconnectTouchLayout()
	if self._touchLayoutConnection then
		self._touchLayoutConnection:Disconnect()
		self._touchLayoutConnection = nil
	end
	if self._touchLayoutPositionConnection then
		self._touchLayoutPositionConnection:Disconnect()
		self._touchLayoutPositionConnection = nil
	end
end

function CombatController:_unbindActions()
	if not self._actionsBound then
		return
	end
	self._actionsBound = false
	self._predictedSmashSequence = nil
	self._poser:Reset()
	self:_destroyAimReticle()
	self:_resetChargeCooldownVisual()
	self:_resetBeamCooldownVisual()
	self._beamChannelToken += 1
	self._activeBeamSequence = nil
	self._beamVisual:Finish()
	ContextActionService:UnbindAction(ACTION_BASIC_ATTACK)
	ContextActionService:UnbindAction(ACTION_CHARGE)
	ContextActionService:UnbindAction(ACTION_BEAM)
	ContextActionService:UnbindAction(ACTION_HUMAN_FIRE)
	self:_disconnectTouchLayout()
end

function CombatController:_bindActions()
	local role = PlayerRole.Get(player)
	if self._actionsBound or not role or role == PlayerRole.Spectator then
		return
	end
	if player:GetAttribute("RoundActive") ~= true then
		return
	end
	self._actionsBound = true
	self:_createAimReticle()
	if role == PlayerRole.Human then
		local activeVehicleId = player:GetAttribute(VehicleContract.PlayerAttribute)
		local activeTurretId = player:GetAttribute("ActiveTurretId")
		local activeMobilityId = player:GetAttribute("ActiveMobilityVehicleId")
		if
			(type(activeVehicleId) == "string" and activeVehicleId ~= "")
			or (type(activeTurretId) == "string" and activeTurretId ~= "")
			or (type(activeMobilityId) == "string" and activeMobilityId ~= "")
		then
			return
		end
		ContextActionService:BindAction(ACTION_HUMAN_FIRE, function(_actionName, inputState)
			if inputState == Enum.UserInputState.Begin and not PanelState.TakesInput() then
				self:_requestHumanFire()
			end
			return Enum.ContextActionResult.Sink
		end, true, Enum.UserInputType.MouseButton1, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)
		ContextActionService:SetTitle(ACTION_HUMAN_FIRE, "FIRE")
		ContextActionService:SetDescription(ACTION_HUMAN_FIRE, "Fire at the kaiju")
		task.defer(function()
			if not self._actionsBound or not PlayerRole.IsHuman(player) then
				return
			end
			self:_layoutRoleTouchButtons()
			local button = ContextActionService:GetButton(ACTION_HUMAN_FIRE)
			local buttonFrame = button and button.Parent
			if buttonFrame and buttonFrame:IsA("GuiObject") then
				self:_disconnectTouchLayout()
				self._touchLayoutConnection = buttonFrame
					:GetPropertyChangedSignal("AbsoluteSize")
					:Connect(function()
						self:_layoutRoleTouchButtons()
					end)
				self._touchLayoutPositionConnection = buttonFrame
					:GetPropertyChangedSignal("AbsolutePosition")
					:Connect(function()
						self:_layoutRoleTouchButtons()
					end)
			end
		end)
		return
	end

	ContextActionService:BindAction(ACTION_BASIC_ATTACK, function(_actionName, inputState)
		if inputState == Enum.UserInputState.Begin and not PanelState.TakesInput() then
			self:_requestBasicAttack()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.UserInputType.MouseButton1, Enum.KeyCode.E, Enum.KeyCode.ButtonR2)
	ContextActionService:SetTitle(ACTION_BASIC_ATTACK, "SMASH")
	ContextActionService:SetDescription(ACTION_BASIC_ATTACK, "Smash whatever is in front of you")
	ContextActionService:BindAction(ACTION_CHARGE, function(_actionName, inputState)
		if inputState == Enum.UserInputState.Begin and not PanelState.TakesInput() then
			self:_requestCharge()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.Q, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle(ACTION_CHARGE, "CHARGE")
	ContextActionService:SetDescription(ACTION_CHARGE, "Charge the way you are facing")
	ContextActionService:BindAction(ACTION_BEAM, function(_actionName, inputState)
		if inputState == Enum.UserInputState.Begin and not PanelState.TakesInput() then
			self:_requestSpecial()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.UserInputType.MouseButton2, Enum.KeyCode.R, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle(ACTION_BEAM, activeKind().specialLabel)
	ContextActionService:SetDescription(ACTION_BEAM, "Use this kaiju's special attack")
	task.defer(function()
		if not self._actionsBound then
			return
		end
		self:_layoutRoleTouchButtons()
		local button = ContextActionService:GetButton(ACTION_BASIC_ATTACK)
		local buttonFrame = button and button.Parent
		if buttonFrame and buttonFrame:IsA("GuiObject") then
			self:_disconnectTouchLayout()
			self._touchLayoutConnection = buttonFrame
				:GetPropertyChangedSignal("AbsoluteSize")
				:Connect(function()
					self:_layoutRoleTouchButtons()
				end)
			self._touchLayoutPositionConnection = buttonFrame
				:GetPropertyChangedSignal("AbsolutePosition")
				:Connect(function()
					self:_layoutRoleTouchButtons()
				end)
		end
	end)
end

function CombatController:_updateRoleBindings()
	self:_unbindActions()
	self:_bindActions()
end

function CombatController:Start()
	local playerGui = player:WaitForChild("PlayerGui")
	self._playerGuiDescendantAddedConnection = playerGui.DescendantAdded:Connect(function(instance)
		if instance.Name == "JumpButton" then
			self:_watchJumpButton(instance)
		end
	end)
	local existingJumpButton = playerGui:FindFirstChild("JumpButton", true)
	if existingJumpButton then
		self:_watchJumpButton(existingJumpButton)
	end

	self._roleConnection = player:GetAttributeChangedSignal(PlayerRole.Attribute):Connect(function()
		self:_updateRoleBindings()
	end)
	self._roundConnection = player:GetAttributeChangedSignal("RoundActive"):Connect(function()
		self:_updateRoleBindings()
	end)
	self._kindConnection = player
		:GetAttributeChangedSignal(KaijuRoster.ActiveAttribute)
		:Connect(function()
			self:_updateRoleBindings()
		end)
	self._vehicleConnection = player
		:GetAttributeChangedSignal(VehicleContract.PlayerAttribute)
		:Connect(function()
			self:_updateRoleBindings()
		end)
	self._turretPilotConnection = player
		:GetAttributeChangedSignal("ActiveTurretId")
		:Connect(function()
			self:_updateRoleBindings()
		end)
	self._mobilityConnection = player
		:GetAttributeChangedSignal("ActiveMobilityVehicleId")
		:Connect(function()
			self:_updateRoleBindings()
		end)
	self:_updateRoleBindings()

	self._resultConnection = self._abilityResultRemote.OnClientEvent:Connect(
		function(result: AbilityResult)
			if not result.accepted then
				if
					result.abilityId == "basic"
					and result.sequence == self._predictedSmashSequence
				then
					self._predictedSmashSequence = nil
				end
				-- Nothing happened, so it can be tried again as soon as it looks ready.
				local retry = result.reason ~= "cooldown"
				if retry and result.abilityId == "charge" then
					self._lastChargeRequestedAt = -math.huge
				elseif retry and (result.abilityId == "quake" or result.abilityId == "beam") then
					self._lastBeamRequestedAt = -math.huge
					self._plantedUntil = -math.huge
				end
				if result.reason == "cooldown" and result.abilityId == "charge" then
					return
				elseif result.abilityId == "charge" then
					self:_resetChargeCooldownVisual()
				elseif result.abilityId == "quake" then
					self._poser:Reset()
					self:_resetBeamCooldownVisual()
				elseif result.abilityId == "beam" then
					self._poser:Release()
					self._beamChannelToken += 1
					self._activeBeamSequence = nil
					self._beamVisual:Finish()
					self:_resetBeamCooldownVisual()
				end
				return
			end
			if result.abilityId == "basic" then
				local wasPredicted = result.sequence == self._predictedSmashSequence
				if wasPredicted then
					self._predictedSmashSequence = nil
				elseif player.Character then
					self._poser:Play(player.Character, "Smash")
				end
				if result.effectTarget then
					CombatVisuals.SmashImpact(result.effectTarget, result.hitCount > 0)
				end
				if result.hitCount > 0 then
					self:_pulseCamera(5, 0.055, 0.2)
				end
			elseif result.abilityId == "charge" then
				self:_pulseCamera(8, 0.06, 0.28)
				CombatVisuals.Charge(player.Character)
			elseif result.abilityId == "chargeImpact" and result.effectTarget then
				self:_pulseCamera(5, 0.04, 0.2)
				CombatVisuals.Flash(result.effectTarget, Color3.fromRGB(255, 147, 61), 5)
			elseif
				result.abilityId == "beamTick"
				and result.effectOrigin
				and result.effectTarget
			then
				self._beamVisual:Emit(result.effectOrigin, result.effectTarget, result.hitCount > 0)
			elseif result.abilityId == "beamEnd" then
				self._beamChannelToken += 1
				self._activeBeamSequence = nil
				self._beamVisual:Finish()
				self._poser:Release()
			elseif
				result.abilityId == "humanFire"
				and result.effectOrigin
				and result.effectTarget
			then
				CombatVisuals.BlasterShot(
					result.effectOrigin,
					result.effectTarget,
					result.hitCount > 0
				)
			elseif result.hitCount > 0 then
				self:_pulseCamera(3, 0.08, 0.18)
			end
		end
	)
end

function CombatController:Destroy()
	self:_unbindActions()
	self._beamVisual:Destroy()
	self._poser:Destroy()
	self:_disconnectJumpLayoutConnections()
	if self._resultConnection then
		self._resultConnection:Disconnect()
		self._resultConnection = nil
	end
	if self._playerGuiDescendantAddedConnection then
		self._playerGuiDescendantAddedConnection:Disconnect()
		self._playerGuiDescendantAddedConnection = nil
	end
	self:_disconnectTouchLayout()
	if self._roleConnection then
		self._roleConnection:Disconnect()
		self._roleConnection = nil
	end
	if self._roundConnection then
		self._roundConnection:Disconnect()
		self._roundConnection = nil
	end
	if self._kindConnection then
		self._kindConnection:Disconnect()
		self._kindConnection = nil
	end
	if self._vehicleConnection then
		self._vehicleConnection:Disconnect()
		self._vehicleConnection = nil
	end
	if self._turretPilotConnection then
		self._turretPilotConnection:Disconnect()
		self._turretPilotConnection = nil
	end
	if self._mobilityConnection then
		self._mobilityConnection:Disconnect()
		self._mobilityConnection = nil
	end
end

return CombatController
