--!strict

local ContextActionService = game:GetService("ContextActionService")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage.Shared.Config)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Types = require(ReplicatedStorage.Shared.Types)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local SmashAnimator = require(script.Parent.Parent.Effects.SmashAnimator)

type AbilityResult = Types.AbilityResult
type BeamVfx = {
	originAttachment: Attachment,
	impactAttachment: Attachment,
	beams: { Beam },
	streamParticles: ParticleEmitter,
	mouthParticles: ParticleEmitter,
	impactSparks: ParticleEmitter,
	impactSmoke: ParticleEmitter,
	impactLight: PointLight,
}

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
	self._beamVisualToken = 0
	self._activeBeamSequence = nil :: number?
	self._beamVfx = nil :: BeamVfx?
	self._beamFadeTweens = {} :: { Tween }
	self._lastBeamImpactAt = -math.huge
	self._sequence = 0
	self._lastRequestedAt = -math.huge
	self._lastChargeRequestedAt = -math.huge
	self._lastBeamRequestedAt = -math.huge
	self._lastHumanFireRequestedAt = -math.huge
	self._predictedSmashSequence = nil :: number?
	self._smashAnimationCount = 0
	self._smashAnimator = SmashAnimator.new()
	self._jumpLayoutConnections = {} :: { RBXScriptConnection }
	self._playerGuiDescendantAddedConnection = nil :: RBXScriptConnection?
	self._resultConnection = nil :: RBXScriptConnection?
	self._touchLayoutConnection = nil :: RBXScriptConnection?
	self._touchLayoutPositionConnection = nil :: RBXScriptConnection?
	self._roleConnection = nil :: RBXScriptConnection?
	self._vehicleConnection = nil :: RBXScriptConnection?
	self._turretPilotConnection = nil :: RBXScriptConnection?
	self._mobilityConnection = nil :: RBXScriptConnection?
	self._aimReticleGui = nil :: ScreenGui?
	self._reticleRenderConnection = nil :: RBXScriptConnection?
	self._actionsBound = false
	player:SetAttribute("ClientSmashAnimationCount", 0)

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
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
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
		if reticle.Parent then
			local point = self._aimController:GetAimViewportPoint()
			local topLeftInset = GuiService:GetGuiInset()
			reticle.Position = UDim2.fromOffset(point.X + topLeftInset.X, point.Y + topLeftInset.Y)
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
	self:_startBeamCooldownVisual()
end

function CombatController:_requestBasicAttack()
	if not PlayerRole.IsKaiju(player) then
		return
	end
	local now = os.clock()
	if now - self._lastRequestedAt < Config.Combat.BasicAttackCooldownSeconds then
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

	local played = self._smashAnimator:Play(character, function()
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
	if played then
		self._smashAnimationCount += 1
		player:SetAttribute("ClientSmashAnimationCount", self._smashAnimationCount)
	end
end

function CombatController:_playConfirmedSmashAnimation()
	local character = player.Character
	if not character then
		return
	end
	if self._smashAnimator:Play(character, function() end) then
		self._smashAnimationCount += 1
		player:SetAttribute("ClientSmashAnimationCount", self._smashAnimationCount)
	end
end

function CombatController:_resetBeamCooldownVisual()
	self._beamCooldownVisualToken += 1
	ContextActionService:SetTitle(ACTION_BEAM, "BEAM")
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
			local remaining = Config.Combat.BeamCooldownSeconds
				- (os.clock() - self._lastBeamRequestedAt)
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
	if now - self._lastChargeRequestedAt < Config.Combat.ChargeCooldownSeconds then
		return
	end

	self._lastChargeRequestedAt = now
	self._sequence += 1
	self._abilityRequestRemote:FireServer({
		abilityId = "charge",
		sequence = self._sequence,
		aimDirection = self._aimController:GetAimDirection(),
	})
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

function CombatController:_emitChargeFeedback()
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not rootPart or not rootPart:IsA("BasePart") then
		return
	end

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "ChargeEnergyBurst"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(224, 255, 251)),
		ColorSequenceKeypoint.new(0.35, Color3.fromRGB(53, 225, 211)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(31, 126, 155)),
	})
	emitter.LightEmission = 0.9
	emitter.Lifetime = NumberRange.new(0.28, 0.48)
	emitter.Speed = NumberRange.new(16, 28)
	emitter.Drag = 4
	emitter.SpreadAngle = Vector2.new(28, 28)
	emitter.EmissionDirection = Enum.NormalId.Back
	emitter.Rate = 0
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.8),
		NumberSequenceKeypoint.new(0.45, 1.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.7, 0.25),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	emitter.Parent = rootPart
	emitter:Emit(28)
	Debris:AddItem(emitter, 1)

	local highlight = Instance.new("Highlight")
	highlight.Name = "ChargeEnergyHighlight"
	highlight.Adornee = character
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.FillColor = Color3.fromRGB(53, 225, 211)
	highlight.FillTransparency = 0.72
	highlight.OutlineColor = Color3.fromRGB(224, 255, 251)
	highlight.OutlineTransparency = 0.08
	highlight.Parent = character

	TweenService:Create(
		highlight,
		TweenInfo.new(0.38, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ FillTransparency = 1, OutlineTransparency = 1 }
	):Play()
	Debris:AddItem(highlight, 0.45)
end

function CombatController:_emitImpactFeedback(position: Vector3, color: Color3, size: number)
	local flash = Instance.new("Part")
	flash.Name = "KaijuImpactFlash"
	flash.Shape = Enum.PartType.Ball
	flash.Size = Vector3.new(size, size, size)
	flash.CFrame = CFrame.new(position)
	flash.Color = color
	flash.Material = Enum.Material.Neon
	flash.Transparency = 0.08
	flash.Anchored = true
	flash.CanCollide = false
	flash.CanTouch = false
	flash.CanQuery = false
	flash.CastShadow = false
	flash.Parent = workspace

	TweenService:Create(
		flash,
		TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(size * 2.8, size * 2.8, size * 2.8), Transparency = 1 }
	):Play()
	Debris:AddItem(flash, 0.25)
end

function CombatController:_emitSmashImpactFeedback(position: Vector3, hit: boolean)
	local dust = Instance.new("Part")
	dust.Name = "SmashImpactDust"
	dust.Shape = Enum.PartType.Ball
	dust.Size = Vector3.new(7, 7, 7)
	dust.CFrame = CFrame.new(position)
	dust.Color = if hit then Color3.fromRGB(118, 104, 89) else Color3.fromRGB(76, 82, 84)
	dust.Material = Enum.Material.SmoothPlastic
	dust.Transparency = 0.48
	dust.Anchored = true
	dust.CanCollide = false
	dust.CanTouch = false
	dust.CanQuery = false
	dust.CastShadow = false
	dust.Parent = workspace

	TweenService:Create(
		dust,
		TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Size = Vector3.new(26, 19, 26), Transparency = 1 }
	):Play()
	Debris:AddItem(dust, 0.3)
end

function CombatController:_emitBeamMuzzleFeedback(aimDirection: Vector3)
	local character = player.Character
	local rootPart = character and character:FindFirstChild("HumanoidRootPart")
	if not rootPart or not rootPart:IsA("BasePart") then
		return
	end

	local shell = character:FindFirstChild("BrontideVisual")
	local muzzle = shell and shell:FindFirstChild("Muzzle")
	local origin = if muzzle and muzzle:IsA("BasePart")
		then muzzle.Position + aimDirection * (muzzle.Size.Z * 0.5)
		else rootPart.Position
			+ Vector3.new(0, Config.Combat.BeamOriginHeight, 0)
			+ aimDirection * 5

	local attachment = Instance.new("Attachment")
	attachment.Name = "BrontideBeamMuzzleBurst"
	attachment.Position = origin
	attachment.Parent = workspace.Terrain

	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "BeamChargeSparks"
	emitter.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(224, 255, 251)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(19, 168, 219)),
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
	light.Color = Color3.fromRGB(75, 224, 255)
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

function CombatController:_ensureBeamVfx(): BeamVfx
	local existing = self._beamVfx
	if existing and existing.originAttachment.Parent and existing.impactAttachment.Parent then
		return existing
	end

	local originAttachment = Instance.new("Attachment")
	originAttachment.Name = "BrontideBeamOrigin"
	originAttachment.Parent = workspace.Terrain
	local impactAttachment = Instance.new("Attachment")
	impactAttachment.Name = "BrontideBeamImpact"
	impactAttachment.Parent = workspace.Terrain

	local beams = {} :: { Beam }
	local function createBeam(
		name: string,
		width: number,
		color: ColorSequence,
		transparency: NumberSequence,
		textureSpeed: number,
		zOffset: number
	): Beam
		local beam = Instance.new("Beam")
		beam.Name = name
		beam.Attachment0 = originAttachment
		beam.Attachment1 = impactAttachment
		beam.Width0 = width
		beam.Width1 = width * 0.82
		beam.Color = color
		beam.Transparency = transparency
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = 5
		beam.FaceCamera = true
		beam.Segments = 10
		beam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.TextureLength = 7
		beam.TextureSpeed = textureSpeed
		beam.ZOffset = zOffset
		beam.Enabled = false
		beam.Parent = originAttachment
		table.insert(beams, beam)
		return beam
	end

	createBeam(
		"EnergyCorona",
		18,
		ColorSequence.new(Color3.fromRGB(8, 91, 175), Color3.fromRGB(35, 225, 255)),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.62),
			NumberSequenceKeypoint.new(0.5, 0.36),
			NumberSequenceKeypoint.new(1, 0.7),
		}),
		1.7,
		0
	)
	createBeam(
		"EnergyFlow",
		11,
		ColorSequence.new(Color3.fromRGB(34, 186, 242), Color3.fromRGB(142, 255, 246)),
		NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.28),
			NumberSequenceKeypoint.new(0.5, 0.08),
			NumberSequenceKeypoint.new(1, 0.34),
		}),
		3.1,
		0.02
	)
	createBeam(
		"EnergyCore",
		4.5,
		ColorSequence.new(Color3.fromRGB(245, 255, 255), Color3.fromRGB(183, 255, 247)),
		NumberSequence.new(0.02),
		4.6,
		0.04
	)

	local streamParticles = Instance.new("ParticleEmitter")
	streamParticles.Name = "BeamStreamParticles"
	streamParticles.Color =
		ColorSequence.new(Color3.fromRGB(218, 255, 251), Color3.fromRGB(20, 154, 231))
	streamParticles.LightEmission = 1
	streamParticles.LightInfluence = 0
	streamParticles.Orientation = Enum.ParticleOrientation.VelocityParallel
	streamParticles.EmissionDirection = Enum.NormalId.Front
	streamParticles.SpreadAngle = Vector2.new(4, 4)
	streamParticles.Rate = 30
	streamParticles.Speed = NumberRange.new(200, 220)
	streamParticles.Lifetime = NumberRange.new(0.3, 0.45)
	streamParticles.Drag = 0
	streamParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3.8),
		NumberSequenceKeypoint.new(0.65, 2.2),
		NumberSequenceKeypoint.new(1, 0),
	})
	streamParticles.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.08),
		NumberSequenceKeypoint.new(0.8, 0.3),
		NumberSequenceKeypoint.new(1, 1),
	})
	streamParticles.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	streamParticles.Enabled = false
	streamParticles.Parent = originAttachment

	local mouthParticles = streamParticles:Clone()
	mouthParticles.Name = "BeamMouthParticles"
	mouthParticles.Orientation = Enum.ParticleOrientation.FacingCamera
	mouthParticles.EmissionDirection = Enum.NormalId.Top
	mouthParticles.SpreadAngle = Vector2.new(180, 180)
	mouthParticles.Rate = 42
	mouthParticles.Speed = NumberRange.new(2, 8)
	mouthParticles.Lifetime = NumberRange.new(0.12, 0.28)
	mouthParticles.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 5.5),
		NumberSequenceKeypoint.new(0.45, 2.4),
		NumberSequenceKeypoint.new(1, 0),
	})
	mouthParticles.Enabled = false
	mouthParticles.Parent = originAttachment

	local impactSparks = streamParticles:Clone()
	impactSparks.Name = "BeamImpactSparks"
	impactSparks.Orientation = Enum.ParticleOrientation.FacingCamera
	impactSparks.EmissionDirection = Enum.NormalId.Top
	impactSparks.SpreadAngle = Vector2.new(180, 180)
	impactSparks.Rate = 22
	impactSparks.Speed = NumberRange.new(22, 58)
	impactSparks.Lifetime = NumberRange.new(0.2, 0.48)
	impactSparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 2.8),
		NumberSequenceKeypoint.new(1, 0),
	})
	impactSparks.Enabled = false
	impactSparks.Parent = impactAttachment

	local impactSmoke = Instance.new("ParticleEmitter")
	impactSmoke.Name = "BeamImpactSmoke"
	impactSmoke.Color = ColorSequence.new(Color3.fromRGB(255, 190, 84), Color3.fromRGB(62, 78, 88))
	impactSmoke.LightEmission = 0.45
	impactSmoke.LightInfluence = 0.25
	impactSmoke.Rate = 10
	impactSmoke.Lifetime = NumberRange.new(0.45, 0.8)
	impactSmoke.Speed = NumberRange.new(5, 14)
	impactSmoke.Drag = 3
	impactSmoke.SpreadAngle = Vector2.new(120, 120)
	impactSmoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 3),
		NumberSequenceKeypoint.new(0.55, 8),
		NumberSequenceKeypoint.new(1, 0),
	})
	impactSmoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.7, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	impactSmoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	impactSmoke.Enabled = false
	impactSmoke.Parent = impactAttachment

	local impactLight = Instance.new("PointLight")
	impactLight.Name = "BeamImpactLight"
	impactLight.Color = Color3.fromRGB(92, 225, 255)
	impactLight.Brightness = 4
	impactLight.Range = 28
	impactLight.Shadows = false
	impactLight.Enabled = false
	impactLight.Parent = impactAttachment

	local vfx: BeamVfx = {
		originAttachment = originAttachment,
		impactAttachment = impactAttachment,
		beams = beams,
		streamParticles = streamParticles,
		mouthParticles = mouthParticles,
		impactSparks = impactSparks,
		impactSmoke = impactSmoke,
		impactLight = impactLight,
	}
	self._beamVfx = vfx
	return vfx
end

function CombatController:_cancelBeamFadeTweens()
	for _, tween in self._beamFadeTweens do
		tween:Cancel()
	end
	table.clear(self._beamFadeTweens)
end

function CombatController:_emitBeam(origin: Vector3, target: Vector3, hit: boolean)
	local delta = target - origin
	local length = delta.Magnitude
	if length < 0.1 then
		return
	end

	self._beamVisualToken += 1
	self:_cancelBeamFadeTweens()
	local vfx = self:_ensureBeamVfx()
	vfx.originAttachment.CFrame = CFrame.lookAt(origin, target)
	vfx.impactAttachment.Position = target
	local widths = { 18, 11, 4.5 }
	local wave = math.sin(os.clock() * 18) * math.min(3.5, length * 0.012)
	for index, beam in vfx.beams do
		beam.Width0 = widths[index]
		beam.Width1 = widths[index] * 0.82
		beam.CurveSize0 = if index == 3 then 0 else wave
		beam.CurveSize1 = if index == 3 then 0 else -wave * 0.7
		beam.Enabled = true
	end
	local particleLifetime = math.clamp(length / 360, 0.22, 1.1)
	local particleSpeed = length / particleLifetime
	vfx.streamParticles.Lifetime = NumberRange.new(particleLifetime * 0.82, particleLifetime)
	vfx.streamParticles.Speed = NumberRange.new(particleSpeed * 0.9, particleSpeed)
	vfx.streamParticles.Enabled = true
	vfx.mouthParticles.Enabled = true
	vfx.impactSparks.Enabled = hit
	vfx.impactSmoke.Enabled = hit
	vfx.impactLight.Enabled = hit

	local now = os.clock()
	if hit and now - self._lastBeamImpactAt >= Config.Combat.BeamSampleIntervalSeconds * 0.9 then
		self._lastBeamImpactAt = now
		self:_pulseCamera(3.5, 0.025, 0.11)
		vfx.impactSparks:Emit(12)
		vfx.impactSmoke:Emit(4)
	end
end

function CombatController:_finishBeamVisual()
	local vfx = self._beamVfx
	if not vfx then
		return
	end
	self._beamVisualToken += 1
	local visualToken = self._beamVisualToken
	self:_cancelBeamFadeTweens()
	vfx.streamParticles.Enabled = false
	vfx.mouthParticles.Enabled = false
	vfx.impactSparks.Enabled = false
	vfx.impactSmoke.Enabled = false
	vfx.impactLight.Enabled = false
	for _, beam in vfx.beams do
		local tween = TweenService:Create(
			beam,
			TweenInfo.new(
				Config.Combat.BeamVisualSeconds,
				Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out
			),
			{ Width0 = 0, Width1 = 0 }
		)
		table.insert(self._beamFadeTweens, tween)
		tween:Play()
	end
	task.delay(Config.Combat.BeamVisualSeconds, function()
		if self._beamVisualToken ~= visualToken then
			return
		end
		for _, beam in vfx.beams do
			beam.Enabled = false
		end
		vfx.streamParticles:Clear()
		vfx.mouthParticles:Clear()
		vfx.impactSparks:Clear()
		vfx.impactSmoke:Clear()
	end)
end

function CombatController:_destroyBeamVfx()
	self:_cancelBeamFadeTweens()
	local vfx = self._beamVfx
	self._beamVfx = nil
	if not vfx then
		return
	end
	vfx.originAttachment:Destroy()
	vfx.impactAttachment:Destroy()
end

function CombatController:_emitHumanShot(origin: Vector3, target: Vector3, hit: boolean)
	local delta = target - origin
	local length = delta.Magnitude
	if length < 0.1 then
		return
	end

	local tracer = Instance.new("Part")
	tracer.Name = "HumanBlasterTracer"
	tracer.Size = Vector3.new(0.18, 0.18, length)
	tracer.CFrame = CFrame.lookAt(origin + delta * 0.5, target)
	tracer.Color = if hit then Color3.fromRGB(255, 211, 84) else Color3.fromRGB(86, 190, 255)
	tracer.Material = Enum.Material.Neon
	tracer.Transparency = 0.05
	tracer.Anchored = true
	tracer.CanCollide = false
	tracer.CanTouch = false
	tracer.CanQuery = false
	tracer.CastShadow = false
	tracer.Parent = workspace

	TweenService:Create(
		tracer,
		TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1 }
	):Play()
	Debris:AddItem(tracer, 0.15)
	self:_emitImpactFeedback(target, tracer.Color, if hit then 0.8 else 0.35)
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
	styleTouchButton(beamButton, Color3.fromRGB(34, 133, 222), buttonSize)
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

function CombatController:_unbindActions()
	if not self._actionsBound then
		return
	end
	self._actionsBound = false
	self._predictedSmashSequence = nil
	self._smashAnimator:Reset()
	self:_destroyAimReticle()
	self:_resetChargeCooldownVisual()
	self:_resetBeamCooldownVisual()
	self._beamChannelToken += 1
	self._activeBeamSequence = nil
	self:_finishBeamVisual()
	ContextActionService:UnbindAction(ACTION_BASIC_ATTACK)
	ContextActionService:UnbindAction(ACTION_CHARGE)
	ContextActionService:UnbindAction(ACTION_BEAM)
	ContextActionService:UnbindAction(ACTION_HUMAN_FIRE)
	if self._touchLayoutConnection then
		self._touchLayoutConnection:Disconnect()
		self._touchLayoutConnection = nil
	end
	if self._touchLayoutPositionConnection then
		self._touchLayoutPositionConnection:Disconnect()
		self._touchLayoutPositionConnection = nil
	end
end

function CombatController:_bindActions()
	local role = PlayerRole.Get(player)
	if self._actionsBound or not role or role == PlayerRole.Spectator then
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
			if inputState == Enum.UserInputState.Begin then
				self:_requestHumanFire()
			end
			return Enum.ContextActionResult.Sink
		end, true, Enum.UserInputType.MouseButton1, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)
		ContextActionService:SetTitle(ACTION_HUMAN_FIRE, "FIRE")
		ContextActionService:SetDescription(ACTION_HUMAN_FIRE, "Fire at Brontide")
		task.defer(function()
			if not self._actionsBound or not PlayerRole.IsHuman(player) then
				return
			end
			self:_layoutRoleTouchButtons()
			local button = ContextActionService:GetButton(ACTION_HUMAN_FIRE)
			local buttonFrame = button and button.Parent
			if buttonFrame and buttonFrame:IsA("GuiObject") then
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
		if inputState == Enum.UserInputState.Begin then
			self:_requestBasicAttack()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.UserInputType.MouseButton1, Enum.KeyCode.E, Enum.KeyCode.ButtonR2)
	ContextActionService:SetTitle(ACTION_BASIC_ATTACK, "SMASH")
	ContextActionService:SetDescription(
		ACTION_BASIC_ATTACK,
		"Smash structures in front of Brontide"
	)
	ContextActionService:BindAction(ACTION_CHARGE, function(_actionName, inputState)
		if inputState == Enum.UserInputState.Begin then
			self:_requestCharge()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.Q, Enum.KeyCode.LeftShift, Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle(ACTION_CHARGE, "CHARGE")
	ContextActionService:SetDescription(
		ACTION_CHARGE,
		"Charge quickly in the direction Brontide faces"
	)
	ContextActionService:BindAction(ACTION_BEAM, function(_actionName, inputState)
		if inputState == Enum.UserInputState.Begin then
			self:_requestBeam()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.UserInputType.MouseButton2, Enum.KeyCode.R, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle(ACTION_BEAM, "BEAM")
	ContextActionService:SetDescription(ACTION_BEAM, "Fire Brontide's energy beam")
	task.defer(function()
		if not self._actionsBound then
			return
		end
		self:_layoutRoleTouchButtons()
		local button = ContextActionService:GetButton(ACTION_BASIC_ATTACK)
		local buttonFrame = button and button.Parent
		if buttonFrame and buttonFrame:IsA("GuiObject") then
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
				if result.abilityId == "charge" then
					self:_resetChargeCooldownVisual()
				elseif result.abilityId == "beam" then
					self._beamChannelToken += 1
					self._activeBeamSequence = nil
					self:_finishBeamVisual()
					self:_resetBeamCooldownVisual()
				end
				return
			end
			if result.abilityId == "basic" then
				local wasPredicted = result.sequence == self._predictedSmashSequence
				if wasPredicted then
					self._predictedSmashSequence = nil
				else
					self:_playConfirmedSmashAnimation()
				end
				if result.effectTarget then
					self:_emitSmashImpactFeedback(result.effectTarget, result.hitCount > 0)
				end
				if result.hitCount > 0 then
					self:_pulseCamera(5, 0.055, 0.2)
				end
			elseif result.abilityId == "charge" then
				self:_pulseCamera(8, 0.06, 0.28)
				self:_emitChargeFeedback()
			elseif result.abilityId == "chargeImpact" and result.effectTarget then
				self:_pulseCamera(5, 0.04, 0.2)
				self:_emitImpactFeedback(result.effectTarget, Color3.fromRGB(255, 147, 61), 5)
			elseif
				result.abilityId == "beamTick"
				and result.effectOrigin
				and result.effectTarget
			then
				self:_emitBeam(result.effectOrigin, result.effectTarget, result.hitCount > 0)
			elseif result.abilityId == "beamEnd" then
				self._beamChannelToken += 1
				self._activeBeamSequence = nil
				self:_finishBeamVisual()
			elseif
				result.abilityId == "humanFire"
				and result.effectOrigin
				and result.effectTarget
			then
				self:_emitHumanShot(result.effectOrigin, result.effectTarget, result.hitCount > 0)
			elseif result.hitCount > 0 then
				self:_pulseCamera(3, 0.08, 0.18)
			end
		end
	)
end

function CombatController:Destroy()
	self:_unbindActions()
	self:_destroyBeamVfx()
	self._smashAnimator:Destroy()
	self:_disconnectJumpLayoutConnections()
	if self._resultConnection then
		self._resultConnection:Disconnect()
		self._resultConnection = nil
	end
	if self._playerGuiDescendantAddedConnection then
		self._playerGuiDescendantAddedConnection:Disconnect()
		self._playerGuiDescendantAddedConnection = nil
	end
	if self._touchLayoutConnection then
		self._touchLayoutConnection:Disconnect()
		self._touchLayoutConnection = nil
	end
	if self._touchLayoutPositionConnection then
		self._touchLayoutPositionConnection:Disconnect()
		self._touchLayoutPositionConnection = nil
	end
	if self._roleConnection then
		self._roleConnection:Disconnect()
		self._roleConnection = nil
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
