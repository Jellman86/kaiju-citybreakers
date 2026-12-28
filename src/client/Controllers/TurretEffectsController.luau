--!strict

local Players = game:GetService("Players")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ControlMode = require(script.Parent.Parent.ControlMode)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local GunShape = require(ReplicatedStorage.Shared.World.GunShape)
local InView = require(script.Parent.Parent.InView)
local MissileVisual = require(script.Parent.Parent.Effects.MissileVisual)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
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
	width: number,
	-- As drawn: it flies most of its way at one length. 0 while it is not in the world.
	length: number,
	-- A flak shell, which goes off at the end of it.
	bursts: boolean,
	-- Strikes sparks off whatever it hits.
	sparks: boolean,
}

-- The rest of the bullets in a burst the server counts as one shot.
type VolleyEntry = {
	aim: AimEntry?,
	effect: string,
	ownerTeam: string,
	origin: Vector3,
	target: Vector3,
	left: number,
	nextAt: number,
	gap: number,
	-- The gunship it comes from, for a burst from under its nose.
	ship: BasePart?,
}

type FlashEntry = { part: Part, light: PointLight, lit: boolean, expiresAt: number }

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
	kind: string,
	muzzle: BasePart,
	rigRoot: BasePart,
	-- The part that tips, which the barrels are measured from.
	gun: BasePart,
	yawMotor: Motor6D,
	pitchMotor: Motor6D,
	currentYaw: number,
	currentPitch: number,
	direction: Vector3,
	restDirection: Vector3,
	shots: number,
	recoil: number,
	-- What it is now. Found again whenever parts of it arrive.
	stale: boolean,
	profile: TurretDefinitions.Profile,
	shape: GunShape.Shape,
	spinners: { Motor6D },
	sliders: { Motor6D },
	drums: { Motor6D },
	hatches: { Motor6D },
	spin: number,
	spinRate: number,
	drum: number,
	drumAt: number,
	open: number,
	-- The kick its slides were last drawn with.
	slid: number,
	-- Its motors have only just been found, and are where they were built.
	fresh: boolean,
	-- Pointing where it should with nothing on it moving. It is left alone until the server
	-- says something about it, or it fires.
	asleep: boolean,
	connections: { RBXScriptConnection },
	-- Where it stands, how long since it was last drawn, and which frames are its own.
	at: Vector3,
	wait: number,
	turn: number,
}

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local MAXIMUM_TRACERS = 56
local MAXIMUM_PROJECTILES = 64
local MAXIMUM_LOCKS = 12
local MAXIMUM_FLASHES = 22
local STUN_SPARK_SECONDS = 0.16
-- How far a stunned gun hangs its head.
local STUN_DROOP = math.rad(-16)
local FAR_AIM_DISTANCE = 700
local FAR_AIM_FRAMES = 6
-- One that is not in the picture. Nearer than this its shadow may be.
local UNSEEN_AIM_DISTANCE = 70
local UNSEEN_AIM_FRAMES = 3
local GUN_REACH = 30
-- So near to where it should be, nobody sees it stop: in radians, and in studs.
local SETTLED = 0.0015
local SETTLED_KICK = 0.004

local TRACER_SPEED = 950
-- How big a cannon's shell is drawn, by tier. The last fires long, thin ones.
local SHELL_SIZES = { Vector3.one * 3, Vector3.one * 4.6, Vector3.new(1.9, 1.9, 9) }
-- Turns a second, with the trigger held.
local SPIN_RATES = { 4.5, 5, 5.5 }
local SPIN_UP = 3.2
local SPIN_DOWN = 1.1
-- How far a big gun's kick tips it up, for each stud its barrel goes back.
local NOD = math.rad(0.6)
-- A drum with six chambers.
local DRUM_STEP = math.rad(60)
local HATCH_ANGLE = math.rad(-105)
-- How far off a minigun's bullets stray, for each stud they go.
local STRAY = 0.013
-- Nobody can make out single bullets from further than this.
local VOLLEY_DISTANCE = 700
local TRACER_LENGTH = 15
-- Bullets that hit nothing are drawn this far.
local TRACER_REACH = 700
-- A gunship's gun: a burst of thick, hot rounds, as its pilot sees them from right behind,
-- where a single thin one is a dot against the sky.
local CHAIN_ROUNDS = 4
-- A jet's guns are told of round by round, and this many are drawn for each.
local JET_ROUNDS = 2
local CHAIN_GAP = 0.05
local CHAIN_WIDTH = 1.15
local CHAIN_COLOR = Color3.fromRGB(255, 206, 64)
local LOOK_SECONDS = 0.5
local FLASH_SECONDS = 0.055
-- Hits on the ground and on the kaiju kick up a little dust, but not every shot
-- of every minigun at once.
local HIT_PUFF_SPACING = 0.07

local FLASH_COLOR = Color3.fromRGB(255, 214, 130)

local TEAM_COLORS = table.freeze({
	Human = Color3.fromRGB(65, 190, 255),
	Kaiju = Color3.fromRGB(255, 102, 55),
})

local EFFECTS = table.freeze({
	Bullet = true,
	Minigun = true,
	Flak = true,
	Chain = true,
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
	light.Range = 14
	light.Brightness = 1.1
	light.Shadows = false
	light.Parent = part
	return { part = part, light = light, lit = false, expiresAt = 0 }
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
	if length < 0.1 or length > 900 then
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
	self._volleys = {} :: { VolleyEntry }
	self._nextFlash = 1
	self._nextPuffAt = 0
	self._nextSparkAt = 0
	self._nextLookAt = 0
	self._frameCount = 0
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
			width = 1,
			length = 0,
			bursts = false,
			sparks = false,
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
	local kind = instance:GetAttribute(TurretContract.Attribute.Archetype)
	local tier = instance:GetAttribute(TurretContract.Attribute.Tier)
	local profile = TurretDefinitions.Get(kind, tier)
	local shape = GunShape.Get(kind, tier)
	local rig = instance:FindFirstChild(TurretContract.Rig.ModelName)
	local rigRoot = rig and rig:FindFirstChild(TurretContract.Rig.RootName)
	local yawMotor = rig and rig:FindFirstChild(TurretContract.Rig.YawMotorName, true)
	local pitchMotor = rig and rig:FindFirstChild(TurretContract.Rig.PitchMotorName, true)
	local muzzle = instance:FindFirstChild(TurretContract.Rig.MuzzleName)
	if
		not (profile and shape)
		or not (rigRoot and rigRoot:IsA("BasePart"))
		or not (yawMotor and yawMotor:IsA("Motor6D"))
		or not (pitchMotor and pitchMotor:IsA("Motor6D"))
		or not (muzzle and muzzle:IsA("BasePart"))
		or not pitchMotor.Part1
	then
		return
	end
	local turretId = instance:GetAttribute(TurretContract.Attribute.Id)
	local restDirection = rigRoot.CFrame.LookVector
	local entry: AimEntry
	entry = {
		model = instance,
		turretId = if type(turretId) == "string" then turretId else nil,
		kind = kind,
		muzzle = muzzle,
		rigRoot = rigRoot,
		gun = pitchMotor.Part1 :: BasePart,
		yawMotor = yawMotor,
		pitchMotor = pitchMotor,
		currentYaw = 0,
		currentPitch = 0,
		direction = restDirection,
		restDirection = restDirection,
		shots = 0,
		recoil = 0,
		stale = true,
		profile = profile,
		shape = shape,
		spinners = {},
		sliders = {},
		drums = {},
		hatches = {},
		spin = 0,
		spinRate = 0,
		drum = 0,
		drumAt = 0,
		open = 0,
		slid = 0,
		fresh = true,
		asleep = false,
		at = rigRoot.Position,
		wait = 0,
		turn = self._frameCount + math.random(FAR_AIM_FRAMES),
		connections = {
			instance.DescendantAdded:Connect(function(descendant)
				if descendant:IsA("Motor6D") then
					entry.stale = true
					entry.asleep = false
				end
			end),
			instance.AttributeChanged:Connect(function(name)
				if name == TurretContract.Attribute.Tier then
					entry.stale = true
				end
				entry.asleep = false
			end),
		},
	}
	self._aimByModel[instance] = entry
	if entry.turretId then
		self._aimByTurretId[entry.turretId] = entry
	end
end

function TurretEffectsController:_unregisterAim(instance: Instance)
	if instance:IsA("Model") then
		local entry = self._aimByModel[instance]
		if entry then
			for _, connection in entry.connections do
				connection:Disconnect()
			end
			if entry.turretId then
				self._aimByTurretId[entry.turretId] = nil
			end
		end
		self._aimByModel[instance] = nil
	end
end

-- What it has become, and the motors that move it.
local function refresh(entry: AimEntry)
	entry.stale = false
	entry.fresh = true
	local tier = entry.model:GetAttribute(TurretContract.Attribute.Tier)
	entry.profile = TurretDefinitions.Get(entry.kind, tier) or entry.profile
	entry.shape = GunShape.Get(entry.kind, tier) or entry.shape
	entry.spinners, entry.sliders, entry.drums, entry.hatches = {}, {}, {}, {}
	local lists: { [string]: { Motor6D } } = {
		SpinMotor = entry.spinners,
		SlideMotor = entry.sliders,
		DrumMotor = entry.drums,
		HatchMotor = entry.hatches,
	}
	for _, descendant in entry.model:GetDescendants() do
		local list = if descendant:IsA("Motor6D") then lists[descendant.Name] else nil
		if list then
			table.insert(list, descendant :: Motor6D)
		end
	end
end

-- Where a barrel ends. Shots leave them in turn.
local function tipOf(entry: AimEntry, shot: number): Vector3
	local tips = entry.shape.tips
	local carrier = if entry.shape.fixed then entry.muzzle else entry.gun
	return carrier.CFrame:PointToWorldSpace(tips[shot % #tips + 1])
end

function TurretEffectsController:_aimOf(turretId: any): AimEntry?
	local entry = if type(turretId) == "string" then self._aimByTurretId[turretId] else nil
	return if entry and entry.model:IsDescendantOf(workspace) then entry else nil
end

function TurretEffectsController:_visualOrigin(turretId: any, fallback: Vector3): Vector3
	local entry = self:_aimOf(turretId)
	return if entry then tipOf(entry, entry.shots) else fallback
end

-- The colour of an upgraded gun's shots.
local function tintOf(entry: AimEntry?): Color3?
	local stats = if entry then EconomyContract.TurretTiers[entry.profile.Tier] else nil
	return if stats then stats.crestColor else nil
end

-- The flash and the kick, for whichever barrel is next. Returns its tip.
function TurretEffectsController:_fireFrom(entry: AimEntry?, fallback: Vector3): Vector3
	if not entry then
		return fallback
	end
	local tip = tipOf(entry, entry.shots)
	entry.shots += 1
	entry.recoil = entry.shape.kick
	entry.asleep = false
	entry.drum += DRUM_STEP

	-- A missile pushed out of its cell by gas makes steam, not fire.
	if entry.shape.fixed then
		return tip
	end

	local size = entry.shape.flash * (0.85 + math.random() * 0.3)
	self:_flash(tip, entry.direction, size, tintOf(entry) or FLASH_COLOR)
	return tip
end

-- What a launch leaves behind it: steam out of a cell, or smoke driven out of a barrel,
-- and dust off the ground under the biggest guns.
local function muzzleSmoke(aim: AimEntry?, tip: Vector3, velocity: Vector3, cold: boolean)
	local heavy = if aim and aim.profile.Effect == "CannonShell" then aim.profile.Tier else 0
	local out = if velocity.Magnitude > 0.1 then velocity.Unit else Vector3.yAxis
	-- Bursts go the way the frame's top points.
	local side = if math.abs(out.Y) > 0.99 then Vector3.xAxis else Vector3.yAxis
	DustPool.Burst(CFrame.lookAt(tip, tip + out, side) * CFrame.Angles(-math.pi / 2, 0, 0), {
		count = if cold then 9 elseif heavy > 0 then 8 else 6,
		size = if cold then 6 elseif heavy == 2 then 9 else 6,
		speed = if cold then 30 elseif heavy > 0 then 44 else 12,
		lifetime = if heavy > 0 then 0.8 else 1,
		color = if cold then Color3.fromRGB(236, 238, 242) else Color3.fromRGB(176, 172, 168),
		area = Vector3.one * 2,
		spread = if heavy > 0 then 20 else 50,
		opacity = 0.55,
	})
	if aim and heavy == 2 then
		DustPool.Burst(aim.rigRoot.CFrame * CFrame.new(0, 1 - GunShape.PivotHeight, 0), {
			count = 12,
			size = 7,
			speed = 26,
			lifetime = 1,
			color = Color3.fromRGB(196, 186, 172),
			area = Vector3.new(16, 1, 16),
			spread = 88,
			opacity = 0.45,
		})
	end
end

-- The parts that move by themselves: barrels that turn, slide back or feed, and lids.
-- Says whether any of them still does.
local function renderParts(entry: AimEntry, dt: number): boolean
	local ready = entry.model:GetAttribute(TurretContract.Attribute.Ready) == true
	local isMoving, isFresh = false, entry.fresh
	entry.fresh = false
	if #entry.spinners > 0 then
		local full = (SPIN_RATES[entry.profile.Tier] or SPIN_RATES[1]) * math.pi * 2
		local wanted = if ready then full else 0
		local rate = 1 - math.exp(-(if ready then SPIN_UP else SPIN_DOWN) * dt)
		entry.spinRate += (wanted - entry.spinRate) * rate
		if entry.spinRate > 0.05 then
			entry.spin = (entry.spin + entry.spinRate * dt) % (math.pi * 2)
			-- Side by side, they turn towards each other.
			local one, other = CFrame.Angles(0, 0, entry.spin), CFrame.Angles(0, 0, -entry.spin)
			for index, motor in entry.spinners do
				motor.Transform = if index % 2 == 0 then other else one
			end
		end
		isMoving = ready or entry.spinRate > 0.05
	end
	if #entry.sliders > 0 and (isFresh or entry.slid ~= entry.recoil) then
		entry.slid = entry.recoil
		local slide = CFrame.new(0, 0, entry.recoil)
		for _, motor in entry.sliders do
			motor.Transform = slide
		end
	end
	if #entry.drums > 0 then
		local at = stepAngle(entry.drumAt, entry.drum, 1 - math.exp(-16 * dt))
		if math.abs(at - entry.drumAt) > SETTLED then
			isMoving = true
			local turned = CFrame.Angles(0, 0, at)
			for _, motor in entry.drums do
				motor.Transform = turned
			end
		end
		entry.drumAt = at
	end
	if #entry.hatches > 0 then
		local change = ((if ready then 1 else 0) - entry.open) * (1 - math.exp(-7 * dt))
		entry.open += change
		if isFresh or math.abs(change) > SETTLED / 10 then
			isMoving = true
			local tipped = CFrame.Angles(0, 0, HATCH_ANGLE * entry.open)
			for _, motor in entry.hatches do
				motor.Transform = tipped
			end
		end
	end
	return isMoving
end

function TurretEffectsController:_renderAim(entry: AimEntry, dt: number)
	if not entry.model:IsDescendantOf(workspace) then
		self:_unregisterAim(entry.model)
		return
	end
	if entry.stale then
		refresh(entry)
	end
	dt = math.min(dt, 0.1)
	-- A barrel slams back at once and is pushed home again more slowly.
	entry.recoil = if #entry.sliders > 0
		then math.max(0, entry.recoil - (entry.recoil * 3 + 3) * dt)
		else entry.recoil * math.exp(-13 * dt)
	if entry.recoil < SETTLED_KICK then
		entry.recoil = 0
	end
	local isMoving = renderParts(entry, dt) or entry.recoil > 0
	if entry.shape.fixed then
		entry.currentYaw, entry.currentPitch = 0, 0
		entry.direction = entry.restDirection
		entry.yawMotor.Transform = CFrame.identity
		entry.pitchMotor.Transform = CFrame.identity
		entry.asleep = not isMoving
		return
	end

	local targetPosition = entry.model:GetAttribute(TurretContract.Attribute.AimTargetPosition)
	local aimActive = entry.model:GetAttribute(TurretContract.Attribute.AimActive) == true
	local desired = entry.restDirection
	if aimActive and isFiniteVector3(targetPosition) then
		local source = entry.muzzle.Position
		local offset = targetPosition - source
		if offset.Magnitude >= 0.1 then
			desired = offset.Unit
			if entry.profile.Effect == "CannonShell" then
				-- Its barrel points up the curve the shell will take.
				desired =
					ShellArc.Launch(source, targetPosition, entry.profile.ProjectileSpeed).Unit
			end
		end
	end
	local stunnedUntil = entry.model:GetAttribute(TurretContract.Attribute.StunnedUntil)
	if type(stunnedUntil) == "number" and stunnedUntil > workspace:GetServerTimeNow() then
		local flat = horizontalUnit(entry.direction, entry.restDirection)
		desired = (flat + Vector3.yAxis * math.tan(STUN_DROOP)).Unit
		-- Nothing says when that is over.
		isMoving = true
	end
	local alpha = 1 - math.exp(-8 * dt)
	local blended = entry.direction:Lerp(desired, alpha)
	if blended.Magnitude >= 0.001 then
		entry.direction = blended.Unit
	end

	local localDirection = entry.rigRoot.CFrame:VectorToObjectSpace(entry.direction)
	local horizontalMagnitude = Vector2.new(localDirection.X, localDirection.Z).Magnitude
	local desiredYaw = math.atan2(-localDirection.X, -localDirection.Z)
	local desiredPitch = math.clamp(
		math.atan2(localDirection.Y, math.max(0.001, horizontalMagnitude)),
		math.rad(TurretContract.Rig.MinimumPitchDegrees),
		math.rad(TurretContract.Rig.MaximumPitchDegrees)
	)
	entry.currentYaw = stepAngle(entry.currentYaw, desiredYaw, alpha)
	entry.currentPitch += (desiredPitch - entry.currentPitch) * alpha
	entry.asleep = not isMoving
		and (entry.direction - desired).Magnitude < SETTLED
		and math.abs(math.sin((desiredYaw - entry.currentYaw) / 2)) < SETTLED
		and math.abs(desiredPitch - entry.currentPitch) < SETTLED
	entry.yawMotor.Transform = CFrame.Angles(0, entry.currentYaw, 0)
	-- A barrel that slides takes the kick itself.
	local slides = #entry.sliders > 0
	entry.pitchMotor.Transform = CFrame.Angles(
		entry.currentPitch + (if slides then entry.recoil * NOD else 0),
		0,
		0
	) * CFrame.new(0, 0, if slides then entry.recoil * 0.12 else entry.recoil)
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

-- Where a gunship is on this screen, which for its own pilot is ahead of the server.
local ships = {} :: { [string]: BasePart }
local function shipPart(id: any): BasePart?
	if type(id) ~= "string" then
		return nil
	end
	local known = ships[id]
	if known and known:IsDescendantOf(workspace) then
		return known
	end
	ships[id] = nil :: any
	for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
		if model:GetAttribute(VehicleContract.Attribute.Id) == id and model:IsA("Model") then
			local root = model.PrimaryPart
			if root then
				ships[id] = root
			end
			return root
		end
	end
	return nil
end

function TurretEffectsController:_flash(
	tip: Vector3,
	direction: Vector3,
	size: number,
	color: Color3
)
	local flash = self._flashes[self._nextFlash]
	self._nextFlash = self._nextFlash % #self._flashes + 1
	flash.part.Color = color
	flash.part.Size = Vector3.new(size, size, size * 1.9)
	flash.light.Color = color
	flash.light.Range = 8 + size * 1.6
	flash.part.CFrame = CFrame.lookAt(tip, tip + direction) * CFrame.new(0, 0, -size * 0.7)
	flash.part.Transparency = 0.3
	flash.part.Parent = workspace
	flash.lit = true
	flash.expiresAt = os.clock() + FLASH_SECONDS
end

-- One barrel each side of the nose, turn about.
function TurretEffectsController:_chainMuzzle(volley: VolleyEntry): Vector3
	local ship = volley.ship
	if not ship then
		return volley.origin
	end
	local size = ship.Size
	local side = if volley.left % 2 == 0 then 1 else -1
	local tip = ship.CFrame:PointToWorldSpace(
		Vector3.new(side * math.min(2.4, size.X * 0.4), -size.Y * 0.35, -size.Z * 0.5)
	)
	self:_flash(tip, (volley.target - tip).Unit, 3.4, CHAIN_COLOR)
	return tip
end

-- What this player fires from a jet is drawn at once: by the time the server's word of it is
-- here, the jet has flown past where it was fired.
function TurretEffectsController:ShowOwnShot(vehicleId: string, target: Vector3)
	local ship = shipPart(vehicleId)
	if ship then
		self:_showHitscan({
			effect = "Chain",
			ownerTeam = PlayerRole.Human,
			vehicleId = vehicleId,
			origin = ship.Position,
			target = target,
			rounds = 1,
			isOwn = true,
		})
	end
end

function TurretEffectsController:_showHitscan(payload: any)
	local isOwnJet = ControlMode.IsInJet()
		and payload.vehicleId
			== Players.LocalPlayer:GetAttribute(VehicleContract.PlayerAttribute)
	if isOwnJet and payload.isOwn ~= true then
		return
	end
	local origin = payload.origin
	local target = payload.target
	local effect = payload.effect
	local ownerTeam = payload.ownerTeam
	if
		not isFiniteVector3(origin)
		or not isFiniteVector3(target)
		or (effect ~= "Bullet" and effect ~= "Minigun" and effect ~= "Flak" and effect ~= "Chain")
		or not isValidTeam(ownerTeam)
	then
		return
	end
	self:_cancelLock(payload.turretId)
	local aim = self:_aimOf(payload.turretId)
	local heavy = effect == "Minigun" and aim ~= nil and aim.profile.Tier > 1
	Sfx.Play(
		if heavy then "MinigunHeavy" elseif effect == "Chain" then "Minigun" else effect,
		origin
	)
	local camera = workspace.CurrentCamera
	local isNear = camera ~= nil and (camera.CFrame.Position - origin).Magnitude < VOLLEY_DISTANCE
	local chain = effect == "Chain"
	local rounds = if not isNear then 1 elseif aim then aim.profile.Rounds else 1
	if chain and isNear then
		rounds = if payload.rounds == 1 then JET_ROUNDS else CHAIN_ROUNDS
	end
	local volley: VolleyEntry = {
		aim = aim,
		effect = effect,
		ownerTeam = ownerTeam,
		origin = origin,
		target = target,
		left = rounds,
		nextAt = 0,
		gap = if chain
			then CHAIN_GAP
			elseif aim then aim.profile.FireIntervalSeconds / rounds
			else 0,
		ship = if chain then shipPart(payload.vehicleId) else nil,
	}
	self:_fireBullet(volley)
	if rounds > 1 then
		volley.left -= 1
		volley.nextAt = os.clock() + volley.gap
		table.insert(self._volleys, volley)
	end
end

function TurretEffectsController:_fireBullet(volley: VolleyEntry)
	local effect = volley.effect
	local chain = effect == "Chain"
	local origin = if chain
		then self:_chainMuzzle(volley)
		else self:_fireFrom(volley.aim, volley.origin)
	local offset = volley.target - origin
	if offset.Magnitude < 1 then
		return
	end
	offset = offset.Unit * math.min(offset.Magnitude, TRACER_REACH)
	if effect == "Minigun" or effect == "Flak" or chain then
		local stray = offset.Magnitude * (if effect == "Flak" then STRAY * 2 else STRAY)
		offset += Vector3.new(math.random() * 2 - 1, math.random() * 2 - 1, math.random() * 2 - 1) * stray
	end
	local entry = self._tracers[self._nextTracer]
	self._nextTracer = self._nextTracer % #self._tracers + 1
	entry.origin = origin
	entry.direction = offset.Unit
	entry.distance = offset.Magnitude
	entry.startedAt = os.clock()
	entry.active = true
	entry.bursts = effect == "Flak"
	entry.part.Color = tintOf(volley.aim)
		or if chain
			then CHAIN_COLOR
			elseif effect == "Minigun" then Color3.fromRGB(255, 226, 120)
			else TEAM_COLORS[volley.ownerTeam]
	entry.sparks = chain
	local width = if chain
		then CHAIN_WIDTH
		elseif effect == "Minigun" then 0.45
		elseif effect == "Flak" then 1.1
		else 0.7
	entry.width = width
	-- Drawn anew, as this may be one that was still on its way.
	entry.length = 0
	entry.part.Transparency = 0.05
end

function TurretEffectsController:_renderVolleys(now: number)
	for index = #self._volleys, 1, -1 do
		local volley = self._volleys[index]
		while volley.left > 0 and now >= volley.nextAt do
			volley.left -= 1
			volley.nextAt += volley.gap
			self:_fireBullet(volley)
		end
		if volley.left <= 0 then
			table.remove(self._volleys, index)
		end
	end
end

-- A flak shell going off: a flash and a ball of black smoke that hangs about.
local function flakBurst(position: Vector3)
	Sfx.Play("FlakBurst", position)
	CombatVisuals.Flash(position, Color3.fromRGB(255, 196, 110), 7)
	DustPool.Burst(CFrame.new(position), {
		count = 5,
		size = 6,
		speed = 8,
		lifetime = 0.9,
		color = Color3.fromRGB(62, 60, 64),
		area = Vector3.one * 3,
		spread = 180,
		opacity = 0.7,
	})
end

function TurretEffectsController:_renderTracer(entry: TracerEntry, now: number)
	local front = (now - entry.startedAt) * TRACER_SPEED
	local back = math.max(0, front - TRACER_LENGTH)
	if back >= entry.distance then
		entry.active = false
		entry.length = 0
		entry.part.Parent = nil
		if entry.bursts then
			flakBurst(entry.origin + entry.direction * entry.distance)
		elseif now >= self._nextPuffAt then
			self._nextPuffAt = now + HIT_PUFF_SPACING
			if entry.sparks then
				CombatVisuals.Sparks(
					entry.origin + entry.direction * entry.distance,
					CHAIN_COLOR,
					7,
					26
				)
			end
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
	entry.part.CFrame = CFrame.lookAt(centre, centre + entry.direction)
	if math.abs(length - entry.length) > 0.01 then
		local isNew = entry.length == 0
		entry.length = length
		entry.part.Size = Vector3.new(entry.width, entry.width, length)
		if isNew then
			entry.part.Parent = workspace
		end
	end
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
	local aim = self:_aimOf(payload.turretId)
	local tier = if aim then aim.profile.Tier else 1
	Sfx.Play(
		if effect == "Rocket"
			then if payload.cold == true then "SiloPop" else "Rocket"
			elseif tier == 3 then "AutoCannon"
			elseif tier == 2 then "HeavyCannon"
			else "Cannon",
		origin
	)
	local entry = self._projectiles[self._nextProjectile]
	self._nextProjectile = self._nextProjectile % #self._projectiles + 1
	self:_deactivateProjectile(entry)
	entry.generation += 1
	entry.activeId = projectileId
	if aim and aim.shape.fixed then
		-- Out of whichever cell the server sent it from.
		local nearest = math.huge
		for index in aim.shape.tips do
			local gap = (tipOf(aim, index - 1) - origin).Magnitude
			if gap < nearest then
				nearest, aim.shots = gap, index - 1
			end
		end
	end
	local tip = self:_fireFrom(aim, origin)
	-- A shell is already where the server has it: at the end of the barrel.
	origin = if effect == "Rocket" then tip else origin
	if effect == "CannonShell" and payload.turretId == nil then
		-- A tank's: no gun of ours to flash.
		CombatVisuals.Flash(origin, FLASH_COLOR, 7)
	end
	muzzleSmoke(aim, tip, velocity, payload.cold == true)
	-- Felt by whoever is at the gun, and barely by anyone else.
	CameraShake.AddAt(origin, if effect == "Rocket" then 0.12 else 0.22, 70)
	entry.origin = origin
	entry.velocity = velocity
	entry.startedAt = os.clock()
	entry.expiresAt = entry.startedAt + lifetime + 0.35
	self._projectileById[projectileId] = entry
	if effect == "Rocket" then
		entry.missile =
			MissileVisual.Launch(origin, velocity, TEAM_COLORS[ownerTeam], payload.cold == true)
		return
	end
	entry.part.Shape = if tier == 3 then Enum.PartType.Block else Enum.PartType.Ball
	entry.part.Size = SHELL_SIZES[tier]
	entry.part.Color = tintOf(aim) or Color3.fromRGB(255, 195, 76)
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
	if now >= self._nextLookAt then
		-- One that has just been built is announced before all of it has arrived.
		self._nextLookAt = now + LOOK_SECONDS
		for _, instance in CollectionService:GetTagged(TurretContract.Tag) do
			self:_registerAim(instance)
		end
	end
	-- One across the map is still seen to turn, but not every frame.
	local camera = workspace.CurrentCamera
	local view = if camera then InView.Of(camera) else nil
	self._frameCount += 1
	for _, entry in self._aimByModel do
		if entry.asleep then
			entry.wait = 0
			continue
		end
		entry.wait += dt
		local every = 1
		if view then
			local offset = entry.at - view.eye
			local distance = offset.Magnitude
			every = if distance > FAR_AIM_DISTANCE
				then FAR_AIM_FRAMES
				elseif
					distance > UNSEEN_AIM_DISTANCE and not InView.Sees(view, offset, GUN_REACH)
				then UNSEEN_AIM_FRAMES
				else 1
		end
		if (self._frameCount + entry.turn) % every == 0 then
			self:_renderAim(entry, entry.wait)
			entry.wait = 0
		end
	end
	self:_renderVolleys(now)
	for _, entry in self._tracers do
		if entry.active then
			self:_renderTracer(entry, now)
		end
	end
	for _, flash in self._flashes do
		if flash.lit and now >= flash.expiresAt then
			flash.lit = false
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
	table.insert(
		self._connections,
		CollectionService:GetInstanceRemovedSignal(VehicleContract.Tag):Connect(function(vehicle)
			local id = vehicle:GetAttribute(VehicleContract.Attribute.Id)
			if type(id) == "string" then
				ships[id] = nil
			end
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
		for _, connection in entry.connections do
			connection:Disconnect()
		end
		entry.yawMotor.Transform = CFrame.identity
		entry.pitchMotor.Transform = CFrame.identity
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
