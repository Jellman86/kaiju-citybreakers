--!strict

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local MissileVisual = require(script.Parent.Parent.Effects.MissileVisual)
local ShellArc = require(ReplicatedStorage.Shared.ShellArc)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TurretDefinitions = require(ReplicatedStorage.Shared.TurretDefinitions)

-- A bright bolt that travels from the barrel to where the shot landed.
type TracerEntry = {
	part: Part,
	origin: Vector3,
	direction: Vector3,
	distance: number,
	startedAt: number,
	active: boolean,
}

type FlashEntry = { part: Part, light: PointLight, expiresAt: number }

type ProjectileEntry = {
	part: Part,
	trail: Trail,
	-- Set while this one is a missile, which steers instead of flying straight.
	missile: MissileVisual.Missile?,
	generation: number,
	activeId: string?,
	origin: Vector3,
	velocity: Vector3,
	startedAt: number,
	expiresAt: number,
}

type LockEntry = {
	part: Part,
	activeTurretId: string?,
	targetUserId: number,
	origin: Vector3,
	targetPosition: Vector3,
	expiresAt: number,
}

type AimEntry = {
	model: Model,
	turretId: string?,
	origin: BasePart,
	visualMuzzle: BasePart?,
	rigRoot: BasePart?,
	yawMotor: Motor6D?,
	pitchMotor: Motor6D?,
	currentYaw: number,
	currentPitch: number,
	turntable: BasePart?,
	turntableLocal: CFrame?,
	barrels: { BasePart },
	muzzle: BasePart?,
	direction: Vector3,
	restDirection: Vector3,
	shots: number,
	recoil: number,
}

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local MAXIMUM_TRACERS = 24
local MAXIMUM_PROJECTILES = 44
local MAXIMUM_LOCKS = 12
local MAXIMUM_FLASHES = 14
local STUN_SPARK_SECONDS = 0.16
-- How far a stunned gun hangs its head.
local STUN_DROOP = math.rad(-16)

local TRACER_SPEED = 950
local SHELL_SIZE = 3
local TRACER_LENGTH = 15
local FLASH_SECONDS = 0.055
-- Hits on the ground and on the kaiju kick up a little dust, but not every shot
-- of every minigun at once.
local HIT_PUFF_SPACING = 0.07

-- Where each barrel ends, measured on the models from the muzzle marker. Shots
-- leave them in turn.
local BARREL_TIPS: { [string]: { Vector3 } } = {
	MachineGun = {
		Vector3.new(-6.9, 3.8, -3.2),
		Vector3.new(6.9, 1.7, -3.2),
		Vector3.new(-6.9, 1.7, -3.2),
		Vector3.new(6.9, 3.8, -3.2),
	},
	Minigun = { Vector3.new(-11.5, 4.8, 1.5), Vector3.new(11.5, 4.8, 1.5) },
	Cannon = { Vector3.new(0, 0.8, -9.9) },
	Rocket = {
		Vector3.new(-5.8, 3.4, 3),
		Vector3.new(5.8, 3.4, 3),
		Vector3.new(-10.4, 3.4, 3),
		Vector3.new(10.4, 3.4, 3),
		Vector3.new(-5.8, -1, 3),
		Vector3.new(5.8, -1, 3),
		Vector3.new(-10.4, -1, 3),
		Vector3.new(10.4, -1, 3),
	},
}

-- How far the gun kicks back, how big its flash is.
local KICK: { [string]: number } = { Bullet = 0.7, Minigun = 0.3, CannonShell = 3.4, Rocket = 1.6 }
local FLASH_SIZE: { [string]: number } =
	{ Bullet = 2.6, Minigun = 2.2, CannonShell = 6.5, Rocket = 4.5 }

local FLASH_COLOR = Color3.fromRGB(255, 214, 130)

local TEAM_COLORS = table.freeze({
	Human = Color3.fromRGB(65, 190, 255),
	Kaiju = Color3.fromRGB(255, 102, 55),
})

local EFFECTS = table.freeze({
	Bullet = true,
	Minigun = true,
	CannonShell = true,
	Rocket = true,
})

local TurretEffectsController = {}
TurretEffectsController.__index = TurretEffectsController

local function preparePart(part: Part)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Transparency = 1
end

local function createTracer(): Part
	local part = Instance.new("Part")
	part.Name = "TurretTracer"
	part.Material = Enum.Material.Neon
	preparePart(part)
	return part
end

local function createFlash(): FlashEntry
	local part = Instance.new("Part")
	part.Name = "TurretFlash"
	part.Material = Enum.Material.Neon
	part.Color = Color3.fromRGB(255, 214, 130)
	preparePart(part)
	local round = Instance.new("SpecialMesh")
	round.MeshType = Enum.MeshType.Sphere
	round.Parent = part
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 190, 110)
	light.Range = 26
	light.Brightness = 3
	light.Shadows = false
	light.Parent = part
	return { part = part, light = light, expiresAt = 0 }
end

local function createProjectile(): ProjectileEntry
	local part = Instance.new("Part")
	part.Name = "TurretProjectile"
	part.Material = Enum.Material.Neon
	preparePart(part)
	local rear = Instance.new("Attachment")
	rear.Name = "TrailRear"
	rear.Position = Vector3.new(0, 0, 1.4)
	rear.Parent = part
	local front = Instance.new("Attachment")
	front.Name = "TrailFront"
	front.Position = Vector3.new(0, 0, -1.4)
	front.Parent = part
	local trail = Instance.new("Trail")
	trail.Name = "ProjectileTrail"
	trail.Attachment0 = rear
	trail.Attachment1 = front
	trail.FaceCamera = true
	trail.Enabled = false
	trail.Parent = part
	return {
		part = part,
		trail = trail,
		missile = nil,
		generation = 0,
		activeId = nil,
		origin = Vector3.zero,
		velocity = Vector3.zero,
		startedAt = 0,
		expiresAt = 0,
	}
end

local function createLock(): LockEntry
	local part = Instance.new("Part")
	part.Name = "TurretLockCue"
	part.Material = Enum.Material.Neon
	preparePart(part)
	return {
		part = part,
		activeTurretId = nil,
		targetUserId = 0,
		origin = Vector3.zero,
		targetPosition = Vector3.zero,
		expiresAt = 0,
	}
end

local function isFiniteVector3(value: any): boolean
	return typeof(value) == "Vector3"
		and value.X == value.X
		and value.Y == value.Y
		and value.Z == value.Z
end

local function isValidTeam(value: any): boolean
	return value == "Human" or value == "Kaiju"
end

local function setLine(part: Part, origin: Vector3, target: Vector3, width: number)
	local direction = target - origin
	local length = direction.Magnitude
	if length < 0.1 or length > 700 then
		part.Parent = nil
		return
	end
	part.Size = Vector3.new(width, width, length)
	part.CFrame = CFrame.lookAt(origin:Lerp(target, 0.5), target)
	part.Parent = workspace
end

function TurretEffectsController.new(effectRemote: RemoteEvent)
	local self = setmetatable({}, TurretEffectsController)
	self._effectRemote = effectRemote
	self._tracers = {} :: { TracerEntry }
	self._projectiles = {} :: { ProjectileEntry }
	self._locks = {} :: { LockEntry }
	self._projectileById = {} :: { [string]: ProjectileEntry }
	self._lockByTurretId = {} :: { [string]: LockEntry }
	self._aimByModel = {} :: { [Model]: AimEntry }
	self._aimByTurretId = {} :: { [string]: AimEntry }
	self._connections = {} :: { RBXScriptConnection }
	self._flashes = {} :: { FlashEntry }
	self._nextFlash = 1
	self._nextPuffAt = 0
	self._nextSparkAt = 0
	self._nextTracer = 1
	self._nextProjectile = 1
	self._nextLock = 1
	self._remoteConnection = nil :: RBXScriptConnection?
	self._renderConnection = nil :: RBXScriptConnection?
	for _ = 1, MAXIMUM_TRACERS do
		table.insert(self._tracers, {
			part = createTracer(),
			origin = Vector3.zero,
			direction = Vector3.zAxis,
			distance = 0,
			startedAt = 0,
			active = false,
		})
	end
	for _ = 1, MAXIMUM_FLASHES do
		table.insert(self._flashes, createFlash())
	end
	for _ = 1, MAXIMUM_PROJECTILES do
		table.insert(self._projectiles, createProjectile())
	end
	for _ = 1, MAXIMUM_LOCKS do
		table.insert(self._locks, createLock())
	end
	return self
end

local function horizontalUnit(direction: Vector3, fallback: Vector3): Vector3
	local horizontal = Vector3.new(direction.X, 0, direction.Z)
	if horizontal.Magnitude < 0.001 then
		horizontal = Vector3.new(fallback.X, 0, fallback.Z)
	end
	if horizontal.Magnitude < 0.001 then
		return Vector3.new(0, 0, -1)
	end
	return horizontal.Unit
end

local function stepAngle(current: number, target: number, alpha: number): number
	local difference = math.atan2(math.sin(target - current), math.cos(target - current))
	return current + difference * alpha
end

function TurretEffectsController:_registerAim(instance: Instance)
	if not instance:IsA("Model") or self._aimByModel[instance] then
		return
	end
	local assembly = instance:FindFirstChild(TurretContract.Aim.AssemblyName)
	if not assembly then
		return
	end
	local origin = assembly:FindFirstChild(TurretContract.Aim.OriginName)
	if not origin or not origin:IsA("BasePart") then
		return
	end
	local barrels = {} :: { BasePart }
	for _, descendant in assembly:GetDescendants() do
		if
			descendant:IsA("BasePart")
			and string.sub(descendant.Name, 1, #TurretContract.Aim.BarrelPrefix)
				== TurretContract.Aim.BarrelPrefix
		then
			table.insert(barrels, descendant)
		end
	end
	if #barrels == 0 then
		return
	end
	local turntable = assembly:FindFirstChild(TurretContract.Aim.TurntableName)
	local muzzle = assembly:FindFirstChild(TurretContract.Aim.MuzzleName)
	local rig = instance:FindFirstChild(TurretContract.Rig.ModelName)
	local rigRoot = if rig then rig:FindFirstChild(TurretContract.Rig.RootName) else nil
	local yawMotor = if rig then rig:FindFirstChild(TurretContract.Rig.YawMotorName, true) else nil
	local pitchMotor = if rig
		then rig:FindFirstChild(TurretContract.Rig.PitchMotorName, true)
		else nil
	local visualMuzzle = if rig
		then rig:FindFirstChild(TurretContract.Rig.VisualMuzzleName, true)
		else nil
	local validRigRoot = if rigRoot and rigRoot:IsA("BasePart") then rigRoot else nil
	local validYawMotor = if yawMotor and yawMotor:IsA("Motor6D") then yawMotor else nil
	local validPitchMotor = if pitchMotor and pitchMotor:IsA("Motor6D") then pitchMotor else nil
	local validVisualMuzzle = if visualMuzzle and visualMuzzle:IsA("BasePart")
		then visualMuzzle
		else nil
	local turretId = instance:GetAttribute(TurretContract.Attribute.Id)
	turretId = if type(turretId) == "string" then turretId else nil
	local restDirection = if validRigRoot
		then validRigRoot.CFrame.LookVector
		else origin.CFrame.LookVector
	local entry = {
		model = instance,
		turretId = turretId,
		origin = origin,
		visualMuzzle = validVisualMuzzle,
		rigRoot = validRigRoot,
		yawMotor = validYawMotor,
		pitchMotor = validPitchMotor,
		currentYaw = 0,
		currentPitch = 0,
		turntable = if turntable and turntable:IsA("BasePart") then turntable else nil,
		turntableLocal = if turntable and turntable:IsA("BasePart")
			then origin.CFrame:ToObjectSpace(turntable.CFrame)
			else nil,
		barrels = barrels,
		muzzle = if muzzle and muzzle:IsA("BasePart") then muzzle else nil,
		direction = restDirection,
		restDirection = restDirection,
		shots = 0,
		recoil = 0,
	}
	self._aimByModel[instance] = entry
	if turretId then
		self._aimByTurretId[turretId] = entry
	end
end

function TurretEffectsController:_unregisterAim(instance: Instance)
	if instance:IsA("Model") then
		local entry = self._aimByModel[instance]
		if entry and entry.turretId then
			self._aimByTurretId[entry.turretId] = nil
		end
		self._aimByModel[instance] = nil
	end
end

function TurretEffectsController:_visualOrigin(turretId: any, fallback: Vector3): Vector3
	if type(turretId) ~= "string" then
		return fallback
	end
	local entry = self._aimByTurretId[turretId]
	if entry and entry.visualMuzzle and entry.visualMuzzle:IsDescendantOf(workspace) then
		return entry.visualMuzzle.Position
	end
	return fallback
end

-- How big, and what colour, an upgraded gun's shots are.
function TurretEffectsController:_tierOf(turretId: any): (number, Color3?)
	local entry: AimEntry? = if type(turretId) == "string"
		then self._aimByTurretId[turretId]
		else nil
	local tier = if entry then entry.model:GetAttribute(TurretContract.Attribute.Tier) else nil
	local stats = EconomyContract.TurretTiers[if type(tier) == "number" then tier else 1]
		or EconomyContract.TurretTiers[1]
	return stats.sizeMultiplier, stats.crestColor
end

-- A launcher at its top tier stands its cells on end and fires at the sky.
local function isUpright(entry: AimEntry): boolean
	local model = entry.model
	local tier = model:GetAttribute(TurretContract.Attribute.Tier)
	return model:GetAttribute(TurretContract.Attribute.Archetype) == "Rocket"
		and type(tier) == "number"
		and tier >= EconomyContract.UprightLauncherTier
		and model:GetAttribute(TurretContract.Attribute.CaptureState)
			~= TurretContract.State.Destroyed
end

-- The flash and the kick, for whichever barrel is next. Returns its tip.
function TurretEffectsController:_fireFrom(
	turretId: any,
	effect: string,
	fallback: Vector3
): Vector3
	local entry: AimEntry? = if type(turretId) == "string"
		then self._aimByTurretId[turretId]
		else nil
	local muzzle = if entry then entry.visualMuzzle else nil
	if not entry or not muzzle or not muzzle:IsDescendantOf(workspace) then
		return fallback
	end
	entry.shots += 1
	entry.recoil = KICK[effect] or 0
	local archetype = entry.model:GetAttribute(TurretContract.Attribute.Archetype)
	local tips = BARREL_TIPS[archetype]
	local tip = if tips
		then muzzle.CFrame:PointToWorldSpace(tips[(entry.shots - 1) % #tips + 1])
		else muzzle.Position

	local flash = self._flashes[self._nextFlash]
	self._nextFlash = self._nextFlash % #self._flashes + 1
	local grown, tint = self:_tierOf(turretId)
	local size = (FLASH_SIZE[effect] or 2) * grown * (0.85 + math.random() * 0.3)
	flash.part.Color = tint or FLASH_COLOR
	flash.part.Size = Vector3.new(size, size, size * 1.9)
	local out = if isUpright(entry) then Vector3.yAxis else entry.direction
	flash.part.CFrame = CFrame.lookAt(tip, tip + out) * CFrame.new(0, 0, -size * 0.7)
	flash.part.Transparency = 0.12
	flash.part.Parent = workspace
	flash.expiresAt = os.clock() + FLASH_SECONDS
	return tip
end

function TurretEffectsController:_renderAim(entry: AimEntry, dt: number)
	if not entry.model:IsDescendantOf(workspace) then
		self:_unregisterAim(entry.model)
		return
	end
	local targetPosition = entry.model:GetAttribute(TurretContract.Attribute.AimTargetPosition)
	local aimActive = entry.model:GetAttribute(TurretContract.Attribute.AimActive) == true
	local desired = entry.restDirection
	if aimActive and isFiniteVector3(targetPosition) then
		local sourcePosition = if entry.rigRoot
			then entry.rigRoot.Position
			else entry.origin.Position
		local offset = targetPosition - sourcePosition
		if offset.Magnitude >= 0.1 then
			desired = offset.Unit
			if entry.model:GetAttribute(TurretContract.Attribute.Archetype) == "Cannon" then
				-- Its barrel points up the curve the shell will take.
				local cannon = TurretDefinitions.Get("Cannon")
				desired = ShellArc.Launch(
					sourcePosition,
					targetPosition,
					(cannon :: any).ProjectileSpeed
				).Unit
			end
		end
	end
	local stunnedUntil = entry.model:GetAttribute(TurretContract.Attribute.StunnedUntil)
	if type(stunnedUntil) == "number" and stunnedUntil > workspace:GetServerTimeNow() then
		local flat = horizontalUnit(entry.direction, entry.restDirection)
		desired = (flat + Vector3.yAxis * math.tan(STUN_DROOP)).Unit
	end
	local alpha = 1 - math.exp(-8 * math.min(dt, 0.1))
	local blended = entry.direction:Lerp(desired, alpha)
	if blended.Magnitude >= 0.001 then
		entry.direction = blended.Unit
	end

	if entry.rigRoot and entry.yawMotor and entry.pitchMotor then
		local localDirection = entry.rigRoot.CFrame:VectorToObjectSpace(entry.direction)
		local horizontalMagnitude = Vector2.new(localDirection.X, localDirection.Z).Magnitude
		local desiredYaw = math.atan2(-localDirection.X, -localDirection.Z)
		local desiredPitch = math.atan2(localDirection.Y, math.max(0.001, horizontalMagnitude))
		desiredPitch = math.clamp(
			desiredPitch,
			math.rad(TurretContract.Rig.MinimumPitchDegrees),
			math.rad(TurretContract.Rig.MaximumPitchDegrees)
		)
		if isUpright(entry) then
			-- It still turns to face its target.
			desiredPitch = math.rad(TurretContract.Rig.UprightPitchDegrees)
		end
		entry.currentYaw = stepAngle(entry.currentYaw, desiredYaw, alpha)
		entry.currentPitch += (desiredPitch - entry.currentPitch) * alpha
		entry.yawMotor.Transform = CFrame.Angles(0, entry.currentYaw, 0)
		entry.recoil *= math.exp(-13 * math.min(dt, 0.1))
		entry.pitchMotor.Transform = CFrame.Angles(entry.currentPitch, 0, 0)
			* CFrame.new(0, 0, entry.recoil)
		return
	end

	local yawDirection = horizontalUnit(entry.direction, entry.restDirection)
	local yawFrame = CFrame.lookAt(entry.origin.Position, entry.origin.Position + yawDirection)
	if entry.turntable and entry.turntableLocal then
		entry.turntable.CFrame = yawFrame * entry.turntableLocal
	end
	local maximumLength = 0
	for _, barrel in entry.barrels do
		local offsetX = barrel:GetAttribute(TurretContract.Aim.OffsetXAttribute)
		local offsetY = barrel:GetAttribute(TurretContract.Aim.OffsetYAttribute)
		local length = barrel:GetAttribute(TurretContract.Aim.LengthAttribute)
		offsetX = if type(offsetX) == "number" then offsetX else 0
		offsetY = if type(offsetY) == "number" then offsetY else 0
		length = if type(length) == "number" and length > 0 then length else barrel.Size.Z
		maximumLength = math.max(maximumLength, length)
		local barrelStart = entry.origin.Position
			+ yawFrame.RightVector * offsetX
			+ Vector3.yAxis * offsetY
		local centre = barrelStart + entry.direction * (length * 0.5)
		barrel.CFrame = CFrame.lookAt(centre, centre + entry.direction)
	end
	if entry.muzzle then
		entry.muzzle.CFrame = CFrame.lookAt(
			entry.origin.Position + entry.direction * maximumLength,
			entry.origin.Position + entry.direction * (maximumLength + 1)
		)
	end
end

function TurretEffectsController:_cancelLock(turretId: any)
	if type(turretId) ~= "string" then
		return
	end
	local entry = self._lockByTurretId[turretId]
	if not entry then
		return
	end
	entry.part.Parent = nil
	entry.activeTurretId = nil
	self._lockByTurretId[turretId] = nil
end

function TurretEffectsController:_showLock(payload: any)
	local turretId = payload.turretId
	local effect = payload.effect
	local ownerTeam = payload.ownerTeam
	local origin = payload.origin
	local targetUserId = payload.targetUserId
	local targetPosition = payload.targetPosition
	local lockSeconds = payload.lockSeconds
	if
		type(turretId) ~= "string"
		or not EFFECTS[effect]
		or not isValidTeam(ownerTeam)
		or not isFiniteVector3(origin)
		or type(targetUserId) ~= "number"
		or not isFiniteVector3(targetPosition)
		or type(lockSeconds) ~= "number"
		or lockSeconds < 0.1
		or lockSeconds > 3
	then
		return
	end
	self:_cancelLock(turretId)
	local entry = self._locks[self._nextLock]
	self._nextLock = self._nextLock % #self._locks + 1
	if entry.activeTurretId then
		self._lockByTurretId[entry.activeTurretId] = nil
	end
	entry.activeTurretId = turretId
	entry.targetUserId = targetUserId
	entry.origin = origin
	entry.targetPosition = targetPosition
	entry.expiresAt = os.clock() + lockSeconds + 0.4
	entry.part.Color = if effect == "Rocket"
		then Color3.fromRGB(255, 70, 42)
		else TEAM_COLORS[ownerTeam]
	entry.part.Transparency = 0.62
	self._lockByTurretId[turretId] = entry
end

function TurretEffectsController:_showHitscan(payload: any)
	local origin = payload.origin
	local target = payload.target
	local effect = payload.effect
	local ownerTeam = payload.ownerTeam
	if
		not isFiniteVector3(origin)
		or not isFiniteVector3(target)
		or (effect ~= "Bullet" and effect ~= "Minigun")
		or not isValidTeam(ownerTeam)
	then
		return
	end
	self:_cancelLock(payload.turretId)
	Sfx.Play("Bullet", origin)
	origin = self:_fireFrom(payload.turretId, effect, origin)
	local offset = target - origin
	if offset.Magnitude < 1 or offset.Magnitude > 700 then
		return
	end
	local entry = self._tracers[self._nextTracer]
	self._nextTracer = self._nextTracer % #self._tracers + 1
	entry.origin = origin
	entry.direction = offset.Unit
	entry.distance = offset.Magnitude
	entry.startedAt = os.clock()
	entry.active = true
	local grown, tint = self:_tierOf(payload.turretId)
	entry.part.Color = tint
		or if effect == "Minigun" then Color3.fromRGB(255, 226, 120) else TEAM_COLORS[ownerTeam]
	local width = (if effect == "Minigun" then 0.42 else 0.6) * grown
	entry.part.Size = Vector3.new(width, width, 1)
	entry.part.Transparency = 0.05
end

function TurretEffectsController:_renderTracer(entry: TracerEntry, now: number)
	local front = (now - entry.startedAt) * TRACER_SPEED
	local back = math.max(0, front - TRACER_LENGTH)
	if back >= entry.distance then
		entry.active = false
		entry.part.Parent = nil
		if now >= self._nextPuffAt then
			self._nextPuffAt = now + HIT_PUFF_SPACING
			DustPool.Burst(CFrame.new(entry.origin + entry.direction * entry.distance), {
				count = 2,
				size = 3.2,
				speed = 9,
				lifetime = 0.45,
				color = Color3.fromRGB(196, 188, 176),
				spread = 60,
				opacity = 0.55,
			})
		end
		return
	end
	front = math.min(math.max(front, 2), entry.distance)
	local length = math.max(0.5, front - back)
	local centre = entry.origin + entry.direction * (back + length / 2)
	entry.part.Size = Vector3.new(entry.part.Size.X, entry.part.Size.Y, length)
	entry.part.CFrame = CFrame.lookAt(centre, centre + entry.direction)
	entry.part.Parent = workspace
end

function TurretEffectsController:_deactivateProjectile(entry: ProjectileEntry)
	if entry.activeId then
		self._projectileById[entry.activeId] = nil
	end
	entry.activeId = nil
	if entry.missile then
		MissileVisual.Release(entry.missile)
		entry.missile = nil
	end
	entry.trail.Enabled = false
	entry.part.Parent = nil
end

function TurretEffectsController:_launchProjectile(payload: any)
	local projectileId = payload.projectileId
	local effect = payload.effect
	local ownerTeam = payload.ownerTeam
	local origin = payload.origin
	local velocity = payload.velocity
	local lifetime = payload.lifetime
	if
		type(projectileId) ~= "string"
		or (effect ~= "CannonShell" and effect ~= "Rocket")
		or not isValidTeam(ownerTeam)
		or not isFiniteVector3(origin)
		or not isFiniteVector3(velocity)
		or velocity.Magnitude > 460
		or type(lifetime) ~= "number"
		or lifetime <= 0
		or lifetime > 10
	then
		return
	end
	self:_cancelLock(payload.turretId)
	Sfx.Play(if effect == "Rocket" then "Rocket" else "Cannon", origin)
	local entry = self._projectiles[self._nextProjectile]
	self._nextProjectile = self._nextProjectile % #self._projectiles + 1
	self:_deactivateProjectile(entry)
	entry.generation += 1
	entry.activeId = projectileId
	origin = self:_fireFrom(payload.turretId, effect, origin)
	if effect == "CannonShell" and payload.turretId == nil then
		-- A tank's: no gun of ours to flash.
		CombatVisuals.Flash(origin, FLASH_COLOR, 7)
	end
	DustPool.Burst(CFrame.new(origin), {
		count = if effect == "Rocket" then 6 else 5,
		size = if effect == "Rocket" then 6 else 5,
		speed = 10,
		lifetime = 0.9,
		color = Color3.fromRGB(176, 172, 168),
		area = Vector3.one * 2,
		spread = 70,
		opacity = 0.5,
	})
	-- Felt by whoever is at the gun, and barely by anyone else.
	CameraShake.AddAt(origin, if effect == "Rocket" then 0.12 else 0.22, 70)
	entry.origin = origin
	entry.velocity = velocity
	entry.startedAt = os.clock()
	entry.expiresAt = entry.startedAt + lifetime + 0.35
	self._projectileById[projectileId] = entry
	if effect == "Rocket" then
		entry.missile = MissileVisual.Launch(origin, velocity, TEAM_COLORS[ownerTeam])
		return
	end
	entry.part.Shape = Enum.PartType.Ball
	local grown, tint = self:_tierOf(payload.turretId)
	entry.part.Size = Vector3.one * SHELL_SIZE * grown
	entry.part.Color = tint or Color3.fromRGB(255, 195, 76)
	entry.part.Transparency = 0.02
	entry.trail.Color = ColorSequence.new(entry.part.Color, TEAM_COLORS[ownerTeam])
	-- Long enough to show the curve it is on.
	entry.trail.Lifetime = 0.55
	entry.trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.55),
		NumberSequenceKeypoint.new(1, 0),
	})
	entry.trail.Enabled = true
	entry.part.CFrame = CFrame.lookAt(origin, origin + velocity)
	entry.part.Parent = workspace
end

function TurretEffectsController:_showImpact(payload: any)
	local projectileId = payload.projectileId
	local effect = payload.effect
	local position = payload.position
	local radius = payload.radius
	if
		type(projectileId) ~= "string"
		or (effect ~= "CannonShell" and effect ~= "Rocket")
		or not isFiniteVector3(position)
		or type(radius) ~= "number"
		or radius < 0
		or radius > 40
	then
		return
	end
	local projectile = self._projectileById[projectileId]
	if projectile then
		self:_deactivateProjectile(projectile)
	end
	CombatVisuals.Explosion(position, math.max(radius, 8))
	if effect == "CannonShell" then
		-- How far it reached, so everybody learns to stay clear.
		CombatVisuals.Shockring(position, radius, Color3.fromRGB(255, 196, 110))
	end
end

function TurretEffectsController:_expireProjectile(payload: any)
	local projectileId = payload.projectileId
	if type(projectileId) ~= "string" then
		return
	end
	local entry = self._projectileById[projectileId]
	if entry then
		self:_deactivateProjectile(entry)
	end
end

-- Where the server has the missiles that are in the air.
function TurretEffectsController:_steerMissiles(missiles: any)
	if type(missiles) ~= "table" then
		return
	end
	for _, update in missiles do
		local entry = if type(update) == "table" then self._projectileById[update.id] else nil
		if
			entry
			and entry.missile
			and isFiniteVector3(update.position)
			and isFiniteVector3(update.velocity)
		then
			MissileVisual.Steer(entry.missile, update.position, update.velocity)
		end
	end
end

-- Out of fuel, or knocked out of the air: a pop and a puff instead of a blast.
function TurretEffectsController:_fizzle(payload: any)
	local position = payload.position
	if isFiniteVector3(position) then
		CombatVisuals.Flash(position, Color3.fromRGB(255, 190, 110), 5)
		DustPool.Burst(CFrame.new(position), {
			count = 5,
			size = 5,
			speed = 9,
			lifetime = 1.1,
			color = Color3.fromRGB(110, 106, 104),
			area = Vector3.one * 2,
			spread = 180,
			opacity = 0.6,
		})
		Sfx.Play("Explosion", position, 0.4)
	end
	self:_expireProjectile(payload)
end

function TurretEffectsController:_handle(payload: any)
	if type(payload) ~= "table" then
		return
	end
	if payload.phase == "Lock" then
		self:_showLock(payload)
	elseif payload.phase == "CancelLock" then
		self:_cancelLock(payload.turretId)
	elseif payload.phase == "Hitscan" then
		self:_showHitscan(payload)
	elseif payload.phase == "Launch" then
		self:_launchProjectile(payload)
	elseif payload.phase == "Impact" then
		self:_showImpact(payload)
	elseif payload.phase == "Steer" then
		self:_steerMissiles(payload.missiles)
	elseif payload.phase == "Fizzle" then
		self:_fizzle(payload)
	elseif payload.phase == "Expire" then
		self:_expireProjectile(payload)
	end
end

-- Sparks over anything a kaiju has knocked senseless.
function TurretEffectsController:_sparkStunned(now: number)
	if now < self._nextSparkAt then
		return
	end
	self._nextSparkAt = now + STUN_SPARK_SECONDS
	local serverNow = workspace:GetServerTimeNow()
	for _, tag in { TurretContract.Tag, VehicleContract.Tag } do
		for _, model in CollectionService:GetTagged(tag) do
			local until_ = model:GetAttribute(VehicleContract.Attribute.StunnedUntil)
			if type(until_) == "number" and until_ > serverNow and model:IsA("Model") then
				local offset = Vector3.new(math.random() * 10 - 5, 7, math.random() * 10 - 5)
				DustPool.Burst(CFrame.new(model:GetPivot().Position + offset), {
					count = 2,
					size = 1.6,
					speed = 14,
					lifetime = 0.35,
					color = Color3.fromRGB(150, 226, 255),
					area = Vector3.one,
					spread = 180,
					glow = 1,
					opacity = 0.95,
				})
			end
		end
	end
end

function TurretEffectsController:_render(now: number, dt: number)
	self:_sparkStunned(now)
	for _, entry in self._aimByModel do
		self:_renderAim(entry, dt)
	end
	for _, entry in self._tracers do
		if entry.active then
			self:_renderTracer(entry, now)
		end
	end
	for _, flash in self._flashes do
		if flash.part.Parent and now >= flash.expiresAt then
			flash.part.Parent = nil
		end
	end
	for _, entry in self._projectiles do
		if entry.activeId then
			if now >= entry.expiresAt then
				self:_deactivateProjectile(entry)
			elseif entry.missile then
				MissileVisual.Step(entry.missile, dt)
			else
				local flown = now - entry.startedAt
				local position = ShellArc.At(entry.origin, entry.velocity, flown)
				local heading = entry.velocity + ShellArc.Gravity * flown
				entry.part.CFrame = CFrame.lookAt(position, position + heading)
			end
		end
	end
	for _, entry in self._locks do
		if entry.activeTurretId then
			if now >= entry.expiresAt then
				self:_cancelLock(entry.activeTurretId)
			else
				local player = Players:GetPlayerByUserId(entry.targetUserId)
				local character = if player then player.Character else nil
				local rootPart = if character
					then character:FindFirstChild("HumanoidRootPart")
					else nil
				if rootPart and rootPart:IsA("BasePart") then
					local origin = self:_visualOrigin(entry.activeTurretId, entry.origin)
					setLine(entry.part, origin, rootPart.Position, 0.1)
				elseif entry.targetUserId == 0 then
					local origin = self:_visualOrigin(entry.activeTurretId, entry.origin)
					setLine(entry.part, origin, entry.targetPosition, 0.1)
				else
					entry.part.Parent = nil
				end
			end
		end
	end
end

function TurretEffectsController:Start()
	for _, instance in CollectionService:GetTagged(TurretContract.Tag) do
		self:_registerAim(instance)
	end
	table.insert(
		self._connections,
		CollectionService:GetInstanceAddedSignal(TurretContract.Tag):Connect(function(instance)
			self:_registerAim(instance)
		end)
	)
	table.insert(
		self._connections,
		CollectionService:GetInstanceRemovedSignal(TurretContract.Tag):Connect(function(instance)
			self:_unregisterAim(instance)
		end)
	)
	self._remoteConnection = self._effectRemote.OnClientEvent:Connect(function(payload)
		self:_handle(payload)
	end)
	self._renderConnection = RunService.RenderStepped:Connect(function(dt)
		self:_render(os.clock(), dt)
	end)
end

function TurretEffectsController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._remoteConnection then
		self._remoteConnection:Disconnect()
		self._remoteConnection = nil
	end
	if self._renderConnection then
		self._renderConnection:Disconnect()
		self._renderConnection = nil
	end
	for _, entry in self._aimByModel do
		if entry.yawMotor then
			entry.yawMotor.Transform = CFrame.identity
		end
		if entry.pitchMotor then
			entry.pitchMotor.Transform = CFrame.identity
		end
	end
	table.clear(self._aimByModel)
	for _, entry in self._tracers do
		entry.part:Destroy()
	end
	for _, entry in self._projectiles do
		entry.part:Destroy()
	end
	for _, entry in self._locks do
		entry.part:Destroy()
	end
	for _, flash in self._flashes do
		flash.part:Destroy()
	end
	table.clear(self._flashes)
	table.clear(self._tracers)
	table.clear(self._projectiles)
	table.clear(self._locks)
	table.clear(self._projectileById)
	table.clear(self._lockByTurretId)
	table.clear(self._aimByModel)
	table.clear(self._aimByTurretId)
end

return TurretEffectsController
