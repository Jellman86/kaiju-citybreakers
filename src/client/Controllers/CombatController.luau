--!strict

-- Turns a player's attack buttons into requests, and shows the attack at once
-- instead of waiting for the server to agree. The server decides what was hit.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ActionLook = require(script.Parent.Parent.ActionLook)
local ActionPad = require(script.Parent.Parent.ActionPad)
local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local BeamAim = require(ReplicatedStorage.Shared.BeamAim)
local BeamVisual = require(script.Parent.Parent.Effects.BeamVisual)
local BlowRules = require(ReplicatedStorage.Shared.BlowRules)
local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local CarryVisual = require(script.Parent.Parent.Effects.CarryVisual)
local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local Config = require(ReplicatedStorage.Shared.Config)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local ControlMode = require(script.Parent.Parent.ControlMode)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local ChallengeRules = require(ReplicatedStorage.Shared.ChallengeRules)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local FirstRoundStage = require(script.Parent.Parent.FirstRoundStage)
local GrabVisual = require(script.Parent.Parent.Effects.GrabVisual)
local HeartRules = require(ReplicatedStorage.Shared.HeartRules)
local HeartVisual = require(script.Parent.Parent.Effects.HeartVisual)
local HeldWeapon = require(script.Parent.Parent.Effects.HeldWeapon)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuFall = require(script.Parent.Parent.Effects.KaijuFall)
local KaijuPoser = require(script.Parent.Parent.Effects.KaijuPoser)
local InputKind = require(script.Parent.Parent.InputKind)
local InteractController = require(script.Parent.InteractController)
local KaijuRest = require(ReplicatedStorage.Shared.KaijuRest)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local KaijuSprint = require(ReplicatedStorage.Shared.KaijuSprint)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local Leap = require(ReplicatedStorage.Shared.Leap)
local LeapRules = require(ReplicatedStorage.Shared.LeapRules)
local LiftRules = require(ReplicatedStorage.Shared.LiftRules)
local LiftVisual = require(script.Parent.Parent.Effects.LiftVisual)
local LockRules = require(ReplicatedStorage.Shared.LockRules)
local LockTarget = require(ReplicatedStorage.Shared.LockTarget)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local MissileFlight = require(ReplicatedStorage.Shared.MissileFlight)
local PanelState = require(script.Parent.Parent.PanelState)
local Sights = require(script.Parent.Parent.Sights)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local RoarVisual = require(script.Parent.Parent.Effects.RoarVisual)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local SprintRules = require(ReplicatedStorage.Shared.SprintRules)
local TauntRules = require(ReplicatedStorage.Shared.TauntRules)
local TauntVisual = require(script.Parent.Parent.Effects.TauntVisual)
local StarVisual = require(script.Parent.Parent.Effects.StarVisual)
local Types = require(ReplicatedStorage.Shared.Types)
local VolleyRules = require(ReplicatedStorage.Shared.VolleyRules)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)
local Whirlpool = require(ReplicatedStorage.Shared.Whirlpool)
local WhirlpoolVisual = require(script.Parent.Parent.Effects.WhirlpoolVisual)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type AbilityResult = Types.AbilityResult
export type Ability = {
	id: string,
	label: string,
	wait: number,
	length: number,
	-- Why it cannot be used, other than still recovering.
	problem: string?,
	-- And how far it is from being usable again, if that is not a matter of time.
	share: number?,
	-- Its picture, where that depends on what is in front of it.
	icon: string?,
}
-- What the hand would close on: a parked car, which only this device can see, or
-- something the server knows as well.
type Catch = { kind: GrabRules.Kind, car: BasePart?, thing: GrabTarget.Thing? }

local KEY = Enum.KeyCode
-- Slow enough to leave the server room for the shots fired meanwhile.
local GUIDE_SECONDS = 0.2
local CAR_LOOK_SECONDS = 0.12
-- How often the button jumps while a heart is there to be had.
local NUDGE_SECONDS = 0.9
-- How long a press for it counts that came in the middle of a blow.
local HEART_ASK_SECONDS = 0.8
-- How often the words and the counts on the buttons are gone over.
local PAD_SECONDS = 1 / 15
-- The sights take hold of things a moment before there is anything to fire at them.
local EARLY_SECONDS = 0.8
local combat = Config.Combat
local player = Players.LocalPlayer

local CombatController = {}
CombatController.__index = CombatController

local function activeKind(): KaijuRoster.Kind
	return KaijuRoster.Get(player:GetAttribute(KaijuRoster.ActiveAttribute))
end

local function number(attribute: string): number
	local value = player:GetAttribute(attribute)
	return if type(value) == "number" then value else 0
end

-- How long this player's own charge lasts.
local function chargeSeconds(): number
	return combat.ChargeDurationSeconds * KaijuGrowth.ChargeTimes(player.Character)
end

local function cooldownOf(id: string): number
	local kind = activeKind()
	if id == "smash" then
		return combat.BasicAttackCooldownSeconds
	elseif id == "slam" then
		return BlowRules.Slam.CooldownSeconds
	elseif id == "charge" then
		return combat.ChargeCooldownSeconds
	elseif id == "special" then
		return VolleyRules.Cooldown(kind.special)
	elseif id == "leap" then
		return MoonRules.LeapCooldown
	elseif id == "power" then
		return if kind.power == "Quake"
			then combat.QuakeCooldownSeconds
			elseif kind.power == "Whirlpool" then combat.WhirlpoolCooldownSeconds
			elseif kind.power == "Lift" then combat.LiftCooldownSeconds
			else combat.ClapCooldownSeconds
	elseif id == "roar" then
		return RoarRules.CooldownSeconds
	end
	return BroodContract.CooldownSeconds
end

-- What the server calls it, and the slot it takes up here.
local SLOTS: { [string]: string } = {
	basic = "smash",
	slam = "slam",
	charge = "charge",
	beam = "special",
	barrage = "special",
	leap = "leap",
	quake = "power",
	power = "power",
	brood = "brood",
	carGrab = "car",
	grab = "car",
	[RoarRules.Ability] = "roar",
}

function CombatController.new(
	abilityRequestRemote: RemoteEvent,
	abilityResultRemote: RemoteEvent,
	aimController: any,
	cityDecorController: any,
	lockController: any
)
	local self = setmetatable({}, CombatController)
	self._cityDecorController = cityDecorController
	self._abilityRequestRemote = abilityRequestRemote
	self._abilityResultRemote = abilityResultRemote
	self._aimController = aimController
	self._lockController = lockController
	self._sequence = 0
	self._usedAt = {} :: { [string]: number }
	self._plantedUntil = -math.huge
	self._beamSequence = nil :: number?
	self._beamDirection = nil :: Vector3?
	self._beamFiresAt = 0
	self._beamRumble = 0
	self._beamSentAt = 0
	-- What is in its hand, what it could pick up, and what marks that. How long the hand
	-- rests depends on what was in it.
	self._carriedAt = nil :: number?
	self._carSequence = 0
	self._carWait = CarryRules.CooldownSeconds
	self._catch = nil :: Catch?
	self._shownCatch = nil :: string?
	self._carMark = nil :: Highlight?
	self._padClock = 0
	-- The pad that was drawn last: a new one is drawn at once.
	self._padDrawn = nil :: any
	self._carClock = 0
	self._nudgedAt = 0
	self._heartAskedAt = -math.huge
	self._guideUntil = -math.huge
	self._guidedAt = 0
	self._isBraced = false
	self._sprint = KaijuSprint.New()
	self._sprintInput = SprintRules.New()
	self._sprintHeld = false
	self._wantsSprint = false
	self._predictedSmash = nil :: number?
	-- The roar it has drawn already, before the server has said anything about it.
	self._predictedRoar = nil :: number?
	-- A commander's taunt: until when it waits for them to stand, and since when they do.
	self._tauntWishUntil = 0
	self._stillSince = nil :: number?
	-- Which fist is next, and whether it is on its way down with both.
	self._chain = BlowRules.New()
	self._isSlamming = false
	self._poser = KaijuPoser.new()
	-- What was asked for in the air and needs both feet on the ground.
	self._whenDown = nil :: (() -> ())?
	-- In the middle of a long leap, and coming down from one fists first.
	self._isLeaping, self._isStomping = false, false
	self._leap = Leap.new(function()
		self:_touchDown()
	end)
	self._pad = nil :: any
	self._reticle = nil :: ScreenGui?
	self._reticleConnection = nil :: RBXScriptConnection?
	self._hitMarker = nil :: Frame?
	self._hitTween = nil :: Tween?
	self._connections = {} :: { RBXScriptConnection }
	self._beamVisual = BeamVisual.new(function()
		CameraShake.Add(0.05)
	end)
	return self
end

function CombatController:_nextSequence(): number
	self._sequence += 1
	return self._sequence
end

function CombatController:_cooldown(id: string): number
	if id ~= "car" then
		local isBig = id == "special" or id == "power" or id == "leap"
		return cooldownOf(id) * (if isBig then LastStandRules.Wait() else 1)
	end
	local isStrong = KaijuGrowth.Has(player.Character, KaijuGrowth.Arm)
	return self._carWait * (if isStrong then KaijuGrowth.StrongArm.wait else 1)
end

-- It has beaten a commander or reached a small goal: the server has made both big attacks
-- ready again.
function CombatController:_recharge()
	local now = os.clock()
	for _, id in { "special", "power", "leap" } do
		local last = self._usedAt[id]
		if last then
			self._usedAt[id] = RampageRules.Recharged(last, self:_cooldown(id), now)
		end
	end
end

function CombatController:_remaining(id: string): number
	return math.max(0, self:_cooldown(id) - (os.clock() - (self._usedAt[id] or -math.huge)))
end

-- Marks an attack as used. False while it is recovering, or while the body is
-- busy with a blow that has not landed yet.
function CombatController:_use(id: string): boolean
	if
		not PlayerRole.IsKaiju(player)
		or self:_remaining(id) > 0
		or os.clock() < self._plantedUntil
		-- The beam takes all of it: no blow until the last of it has gone out.
		or self._beamSequence ~= nil
	then
		return false
	end
	self._usedAt[id] = os.clock()
	if id ~= "car" and id ~= "brood" and id ~= "roar" then
		-- Everything else takes that hand.
		self:_letGo()
	end
	return true
end

-- The sights: a dot with a ring for a kaiju, a cross for a commander, and four
-- ticks that snap in when a shot lands.
function CombatController:_createReticle()
	if self._reticle then
		return
	end
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "CombatAimHud"
	-- Same origin as the camera viewport, so an aim point needs no conversion.
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 15
	local reticle = Instance.new("Frame")
	reticle.Name = "AimReticle"
	reticle.AnchorPoint = Vector2.new(0.5, 0.5)
	reticle.Size = UDim2.fromOffset(44, 44)
	reticle.BackgroundTransparency = 1
	reticle.Parent = gui

	local function bar(parent: Instance, size: UDim2, position: UDim2, color: Color3): Frame
		local line = Instance.new("Frame")
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Size = size
		line.Position = position
		line.BackgroundColor3 = color
		line.BorderSizePixel = 0
		local edge = Instance.new("UIStroke")
		edge.Color = Color3.fromRGB(8, 14, 24)
		edge.Transparency = 0.45
		edge.Parent = line
		line.Parent = parent
		return line
	end
	local pale = Color3.fromRGB(236, 250, 255)
	local dot = bar(reticle, UDim2.fromOffset(5, 5), UDim2.fromScale(0.5, 0.5), pale)
	local dotCorner = Instance.new("UICorner")
	dotCorner.CornerRadius = UDim.new(1, 0)
	dotCorner.Parent = dot
	if PlayerRole.IsKaiju(player) then
		local ring = Instance.new("Frame")
		ring.AnchorPoint = Vector2.new(0.5, 0.5)
		ring.Position = UDim2.fromScale(0.5, 0.5)
		ring.Size = UDim2.fromOffset(38, 38)
		ring.BackgroundTransparency = 1
		local ringCorner = Instance.new("UICorner")
		ringCorner.CornerRadius = UDim.new(1, 0)
		ringCorner.Parent = ring
		local ringStroke = Instance.new("UIStroke")
		ringStroke.Color = activeKind().accent:Lerp(Color3.new(1, 1, 1), 0.45)
		ringStroke.Thickness = 2.5
		ringStroke.Transparency = 0.15
		ringStroke.Parent = ring
		ring.Parent = reticle
	else
		for _, side in
			{ Vector2.new(0, -1), Vector2.new(0, 1), Vector2.new(-1, 0), Vector2.new(1, 0) }
		do
			bar(
				reticle,
				if side.X == 0 then UDim2.fromOffset(2, 8) else UDim2.fromOffset(8, 2),
				UDim2.new(0.5, side.X * 13, 0.5, side.Y * 13),
				pale
			)
		end
	end
	local marker = Instance.new("Frame")
	marker.Name = "HitMarker"
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Position = UDim2.fromScale(0.5, 0.5)
	marker.Size = UDim2.fromScale(1, 1)
	marker.BackgroundTransparency = 1
	marker.Visible = false
	for _, corner in
		{ Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(-1, 1), Vector2.new(1, 1) }
	do
		local tick = bar(
			marker,
			UDim2.fromOffset(3, 13),
			UDim2.fromScale(0.5 + corner.X * 0.36, 0.5 + corner.Y * 0.36),
			Color3.fromRGB(255, 214, 96)
		)
		tick.Rotation = corner.X * corner.Y * -45
	end
	marker.Parent = reticle
	gui.Parent = player:WaitForChild("PlayerGui")
	self._reticle = gui
	self._hitMarker = marker
	local at: Vector2? = nil
	self._reticleConnection = RunService.RenderStepped:Connect(function(dt)
		local isShown = player:GetAttribute("RoundActive") == true
			and not PanelState.IsOpen()
			and not PanelState.IsDown()
			and player:GetAttribute(PanelState.Scene) ~= true
			-- A jet has sights of its own.
			and not ControlMode.IsInJet()
		gui.Enabled = isShown
		if isShown then
			local point = self._aimController:GetAimViewportPoint()
			if point ~= at then
				at = point
				reticle.Position = UDim2.fromOffset(point.X, point.Y)
			end
		end
		self:_step(dt)
	end)
end

function CombatController:_destroyReticle()
	if self._reticleConnection then
		self._reticleConnection:Disconnect()
		self._reticleConnection = nil
	end
	if self._reticle then
		self._reticle:Destroy()
		self._reticle = nil
		self._hitMarker = nil
	end
end

-- The small snap that says "that hit".
function CombatController:_markHit()
	local marker = self._hitMarker
	if not marker then
		return
	end
	if self._hitTween then
		self._hitTween:Cancel()
	end
	marker.Visible = true
	marker.Size = UDim2.fromScale(1.5, 1.5)
	local tween = TweenService:Create(
		marker,
		TweenInfo.new(0.12, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
		{ Size = UDim2.fromScale(0.95, 0.95) }
	)
	self._hitTween = tween
	tween:Play()
	task.delay(0.24, function()
		if self._hitTween == tween then
			marker.Visible = false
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

	-- From wherever the view is now, so one pulse can take over from another.
	local rest = if PlayerRole.IsKaiju(player)
		then Config.StarterKaiju.CameraFieldOfView
		else Config.Human.CameraFieldOfView
	local outward = TweenService:Create(camera, TweenInfo.new(kickSeconds, Enum.EasingStyle.Quad), {
		FieldOfView = rest + fieldOfViewKick,
	})
	local inward = TweenService:Create(
		camera,
		TweenInfo.new(settleSeconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{
			FieldOfView = rest,
		}
	)
	outward:Play()
	outward.Completed:Once(function(state)
		if state == Enum.PlaybackState.Completed then
			inward:Play()
		end
	end)
end

-- Commander ---------------------------------------------------------------

function CombatController:_fire()
	if not PlayerRole.IsHuman(player) or ControlMode.Get() ~= "OnFoot" then
		return
	end
	local weapon = WeaponContract.Equipped(player)
	local now = os.clock()
	if now - (self._usedAt.fire or -math.huge) < weapon.cooldown then
		return
	end
	self._usedAt.fire = now
	self._aimController:FaceFor(1.4)
	TauntVisual.Cut(player.Character)
	HeldWeapon.Fire(player)
	self._abilityRequestRemote:FireServer({
		abilityId = "humanFire",
		sequence = self:_nextSequence(),
		aimDirection = self._aimController:GetAimDirection(),
		aimPoint = self._aimController:GetAimPoint(),
	})
	if weapon.kind == "Rocket" then
		self._guideUntil = now + MissileFlight.LifeSeconds
		self._guidedAt = now
	end
	if weapon.id ~= WeaponContract.Default and weapon.kind ~= "Laser" then
		self:_pulseCamera(-3, 0.03, 0.16)
		CameraShake.Add(0.22, "Shot")
	end
end

-- A rocket in the air goes where the sights are, wherever they move to.
function CombatController:_guideRocket()
	local now = os.clock()
	if now >= self._guideUntil or now - self._guidedAt < GUIDE_SECONDS then
		return
	end
	self._guidedAt = now
	self._abilityRequestRemote:FireServer({
		abilityId = "guide",
		sequence = self:_nextSequence(),
		aimPoint = self._aimController:GetAimPoint(),
	})
end

-- Seconds until the weapon in hand can fire again, and how long that takes.
function CombatController:GetWeaponWait(): (number, number)
	local weapon = WeaponContract.Equipped(player)
	if weapon.kind == "Laser" then
		local ends = player:GetAttribute(AirstrikeRules.PlayerAttribute.Until)
		local waiting = player:GetAttribute(AirstrikeRules.PlayerAttribute.Phase) == "Waiting"
		return if waiting and type(ends) == "number"
			then math.max(0, ends - workspace:GetServerTimeNow())
			else 0,
			AirstrikeRules.CooldownSeconds
	end
	return math.max(0, weapon.cooldown - (os.clock() - (self._usedAt.fire or -math.huge))),
		weapon.cooldown
end

-- A commander with the trigger down, whatever they hold.
function CombatController:IsFiring(): boolean
	return self._pad ~= nil and PlayerRole.IsHuman(player) and self._pad:IsDown("fire")
end

-- Whether this player is holding the trigger of the laser pointer.
function CombatController:IsPointing(): boolean
	local pad = self._pad
	return pad ~= nil
		and PlayerRole.IsHuman(player)
		and ControlMode.Get() == "OnFoot"
		and WeaponContract.Equipped(player).kind == "Laser"
		and pad:IsDown("fire")
end

function CombatController:_nextWeapon()
	local weapon = WeaponContract.Next(player)
	if weapon ~= WeaponContract.Equipped(player) then
		Sfx.Play("Click")
		self._abilityRequestRemote:FireServer({
			abilityId = "weapon",
			sequence = self:_nextSequence(),
			weapon = weapon.id,
		})
	end
end

-- On the kaiju's back or in the air there is something better to do than to make faces.
local function isOffTheGround(): boolean
	return ClimbRules.IsOn(player.Character) or LaunchRules.IsFlying(player.Character)
end

-- Whether they stand on their own two feet and do nothing with them.
local function isStill(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return humanoid ~= nil
		and humanoid.Health > 0
		and not isOffTheGround()
		and humanoid.MoveDirection.Magnitude < 0.1
		and root ~= nil
		and root:IsA("BasePart")
		and root.AssemblyLinearVelocity.Magnitude < TauntRules.StandSpeed
end

-- Makes fun of the kaiju as soon as they stand still. The server picks what they do, and
-- everybody sees it at the same time (TauntVisual).
function CombatController:_taunt(pad: ActionPad.Pad)
	local now = os.clock()
	local still = isStill()
	self._stillSince = if still then self._stillSince or now else nil
	local since = self._stillSince
	local isRested = now - (self._usedAt.taunt or -math.huge) >= TauntRules.RestSeconds
	if still and isRested and now < self._tauntWishUntil then
		self._tauntWishUntil = 0
		self._usedAt.taunt = now
		self._abilityRequestRemote:FireServer({
			abilityId = TauntRules.Ability,
			sequence = self:_nextSequence(),
		})
		isRested = false
	end
	-- A thumb has enough to do: there it is only a button while nothing else is going on.
	pad:SetEnabled(
		"taunt",
		FirstRoundStage.HasButton("taunt")
			and not isOffTheGround()
			and (
				InputKind.Get() ~= Enum.PreferredInput.Touch
				or (
					isRested
					and since ~= nil
					and now - since >= TauntRules.StillSeconds
					and not pad:IsDown("fire")
					and not InteractController.IsPrompting()
				)
			)
	)
end

-- Kaiju -------------------------------------------------------------------

-- A blow in the middle of its own jump brings it down on whatever is below. False when it
-- cannot, and then it is an ordinary one.
function CombatController:_slam(): boolean
	local character = player.Character
	if not character or not self._leap:CanDive() or not self:_use("slam") then
		return false
	end
	self._leap:Dive()
	self._isSlamming = true
	-- The end of a long leap is a blow already, wherever it comes down.
	self._isStomping = self._isLeaping
	self._predictedSmash = nil
	self._poser:Play(character, "Slam")
	Sfx.Play("Charge", character:GetPivot().Position)
	return true
end

function CombatController:_smash()
	if self._isSlamming or self:_slam() or not self:_use("smash") then
		return
	end
	local sequence = self:_nextSequence()
	local character = player.Character
	local chain, blow = BlowRules.Next(self._chain, os.clock())
	self._chain = chain
	if blow == "Finish" then
		self._usedAt.smash = os.clock() + BlowRules.Finish.RestSeconds
	end
	self._predictedSmash = sequence
	self._aimController:FaceFor(0.75)
	local function land()
		if self._predictedSmash == sequence and PlayerRole.IsKaiju(player) then
			self._abilityRequestRemote:FireServer({
				abilityId = "basic",
				sequence = sequence,
				aimDirection = self._aimController:GetAimDirection(),
			})
		end
	end
	if character then
		-- The arm is heard at once. What it hits is for the server to say.
		Sfx.Play("SmashSwing", character:GetPivot().Position)
		self._poser:Play(character, KaijuPoser.Blow(blow), land)
	else
		land()
	end
end

function CombatController:_charge()
	if not self:_use("charge") then
		return
	end
	self._aimController:FaceFor(combat.ChargeDurationSeconds)
	self._abilityRequestRemote:FireServer({
		abilityId = "charge",
		sequence = self:_nextSequence(),
		aimDirection = self._aimController:GetAimDirection(),
	})
	if player.Character then
		self._poser:Play(
			player.Character,
			"Charge",
			nil,
			1 / KaijuGrowth.ChargeTimes(player.Character)
		)
	end
end

function CombatController:_jump()
	local character = player.Character
	if not character or not PlayerRole.IsKaiju(player) then
		return
	end
	local charging = self:_remaining("charge") > combat.ChargeCooldownSeconds - chargeSeconds()
	local busy = charging or self._beamSequence ~= nil or os.clock() < self._plantedUntil
	if activeKind().leaps and not busy and self:_meteor() then
		return
	end
	local times = if KaijuGrowth.Has(character, KaijuGrowth.Meteor)
		then KaijuGrowth.JumpTimes
		else 1
	if self._leap:Begin(character, busy, times) then
		self._isLeaping = false
		if not self:_isCarrying() then
			self._poser:Play(character, "Leap")
		end
	end
end

function CombatController:_touchDown()
	local character = player.Character
	local pose = character and character:GetAttribute("ClientPose")
	if pose == "Leap" or pose == "Meteor" or pose == "Thrown" or pose == "Slam" then
		self._poser:Release()
	end
	if self._isSlamming then
		self._isSlamming = false
		self._usedAt.smash = os.clock()
		self:_plant(0.32)
		if not self._isStomping then
			self._abilityRequestRemote:FireServer({
				abilityId = "slam",
				sequence = self:_nextSequence(),
			})
		end
	end
	self._isLeaping, self._isStomping = false, false
	local waiting = self._whenDown
	self._whenDown = nil
	if waiting then
		waiting()
	end
end

-- Bombs have blown this player's kaiju off its feet, and its body is moved from here.
function CombatController:_watchThrows(character: Model)
	-- Its own leap, or the cable that ends it.
	character:GetAttributeChangedSignal(MoonRules.LeapAttribute):Connect(function()
		local velocity = character:GetAttribute(MoonRules.LeapAttribute)
		if typeof(velocity) == "Vector3" and PlayerRole.IsKaiju(player) then
			self._plantedUntil = -math.huge
			self:_unbrace()
			self._isLeaping = true
			self._leap:Throw(character, velocity, true)
			CameraShake.Add(0.5)
		end
	end)
	character:GetAttributeChangedSignal(LeapRules.ThrownAttribute):Connect(function()
		local velocity = character:GetAttribute(LeapRules.ThrownAttribute)
		if typeof(velocity) == "Vector3" and PlayerRole.IsKaiju(player) then
			self:_endBeam()
			self._isSlamming, self._isLeaping = false, false
			self._leap:Throw(character, velocity)
			CameraShake.Add(0.8, "Floored")
			if not self:_isCarrying() then
				self._poser:Play(character, "Thrown")
			end
		end
	end)
end

-- Whatever moves this player's own kaiju, for anything else that wants it to.
function CombatController:GetPoser(): any
	return self._poser
end

-- Somebody has broken a weak spot and put this player's kaiju on the ground. Nothing
-- works until it is up again.
function CombatController:_watchFalls(character: Model)
	character:GetAttributeChangedSignal(WeakSpotContract.DownUntilAttribute):Connect(function()
		local seconds = (tonumber(character:GetAttribute(WeakSpotContract.DownUntilAttribute)) or 0)
			- workspace:GetServerTimeNow()
		if seconds > 0.2 and PlayerRole.IsKaiju(player) then
			self:_endBeam()
			self:_letGo()
			self._whenDown = nil
			self._predictedSmash = nil
			self._isSlamming = false
			self:_plant(seconds)
			KaijuFall.Play(self._poser, character)
		end
	end)
end

-- True if it is in the air, and will do this as soon as it is down.
function CombatController:_waitsForGround(attack: () -> ()): boolean
	if self._leap:IsUp() then
		self._whenDown = attack
		return true
	end
	return false
end

-- What the server has it walk at.
local function paceOf(humanoid: Humanoid): number
	return tonumber(humanoid:GetAttribute(KaijuSprint.PaceAttribute)) or humanoid.WalkSpeed
end

-- Slows the kaiju to a share of its walk while it is busy, then lets it go.
function CombatController:_brace(share: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		self._isBraced = true
		humanoid.WalkSpeed = paceOf(humanoid) * share
	end
end

function CombatController:_unbrace()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid and self._isBraced then
		-- It may have evolved, or run out of breath, since.
		humanoid.WalkSpeed = paceOf(humanoid)
	end
	self._isBraced = false
end

-- For as long as the button is down, or until the stick is let go of: a press on a controller
-- or a touch screen need not be held.
function CombatController:_stepSprint(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local stick = if humanoid then humanoid.MoveDirection.Magnitude else 0
	local wants = SprintRules.Step(self._sprintInput, {
		stick = stick,
		held = self._sprintHeld,
		touch = false,
		busy = PanelState.TakesInput(),
		dt = dt,
	})
	local root = if humanoid then humanoid.RootPart else nil
	KaijuSprint.Step(
		self._sprint,
		wants,
		stick > 0.2,
		dt,
		root ~= nil and WorldPlan.IsClearOfCities(root.Position, KaijuRest.Margin)
	)
	if wants and self._sprint.left <= 0 then
		-- Spent: it takes another press.
		self._sprintInput = SprintRules.New()
		self._sprintHeld, wants = false, false
	end
	if wants ~= self._wantsSprint then
		self._wantsSprint = wants
		self._abilityRequestRemote:FireServer({ abilityId = "sprint", on = wants })
	end
end

-- How much breath is left for a run, and whether it is running.
function CombatController:GetSprint(): (number, boolean)
	return self._sprint.left, self._sprint.running
end

-- The kaiju stands still until its blow lands, so it goes off where it was aimed.
function CombatController:_plant(seconds: number)
	local plantedUntil = os.clock() + seconds
	self._plantedUntil = plantedUntil
	self:_brace(0)
	task.delay(seconds + 0.1, function()
		if self._plantedUntil == plantedUntil then
			self:_unbrace()
		end
	end)
end

function CombatController:_special()
	if self:_waitsForGround(function()
		self:_special()
	end) then
		return
	end
	local volley = VolleyRules.Of(activeKind().special)
	if volley then
		self:_barrage(volley)
	else
		self:_beam()
	end
end

local function isCabled(): boolean
	local character = player.Character
	return character ~= nil and MoonRules.IsTethered(character, workspace:GetServerTimeNow())
end

-- Off to wherever the sights are. The server says when it goes, and how fast. False while
-- it still rests from the last one, and then it is an ordinary jump.
function CombatController:_meteor(): boolean
	local character = player.Character
	if not character or self._leap:IsUp() or isCabled() or not self:_use("leap") then
		return false
	end
	self:_plant(MoonRules.LeapWindup)
	self._aimController:FaceFor(MoonRules.LeapWindup)
	self._abilityRequestRemote:FireServer({
		abilityId = "leap",
		sequence = self:_nextSequence(),
		aimPoint = self._aimController:GetAimPoint(),
	})
	self._poser:Play(character, "Meteor")
	Sfx.Play("QuakeWindup", character:GetPivot().Position)
	return true
end

function CombatController:_quake()
	local character = player.Character
	if not character or not self:_use("power") then
		return
	end
	self._abilityRequestRemote:FireServer({ abilityId = "quake", sequence = self:_nextSequence() })
	local center = CombatVisuals.QuakeWindup(character)
	self:_plant(combat.QuakeWindupSeconds)
	self._poser:Play(character, "Quake", function()
		CombatVisuals.Quake(character, center)
		self:_pulseCamera(9, 0.06, 0.4)
	end)
end

local beamParams = RaycastParams.new()
beamParams.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
beamParams.FilterType = Enum.RaycastFilterType.Exclude
beamParams.IgnoreWater = true
local landParams = RaycastParams.new()
landParams.FilterType = Enum.RaycastFilterType.Include
landParams.FilterDescendantsInstances = { workspace.Terrain }
landParams.IgnoreWater = false

-- Where the beam lands this frame. It chases the sights at the same steady rate
-- as on the server, so it can be drawn every frame without waiting to be told.
function CombatController:_traceBeam(dt: number, mouth: Vector3): (Vector3, Vector3?, boolean)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return mouth + Vector3.zAxis, nil, false
	end
	local at, isLocked = self._lockController:AimPoint()
	local offset = at - mouth
	local wanted = BeamAim.Within(
		root.CFrame,
		if offset.Magnitude > 1 then offset.Unit else root.CFrame.LookVector
	)
	local lock = if isLocked then self._lockController:List()[1] else nil
	local direction = BeamAim.Swing(
		self._beamDirection or wanted,
		wanted,
		dt,
		if lock then LockTarget.BeamChase(lock) else nil
	)
	self._beamDirection = direction
	local unlocked = player:GetAttribute(EconomyContract.PlayerAttribute.UnlockedEvolutions)
	local far = type(unlocked) == "string" and string.find(unlocked, "siege_overbeam", 1, true)
	local reach = direction * combat.BeamRange * (if far then combat.OverbeamRangeScale else 1)
	beamParams.FilterDescendantsInstances = { character }
	local solid = workspace:Raycast(mouth, reach, beamParams)
	local land = workspace:Raycast(mouth, reach, landParams)
	local hit = if solid and land
		then (if solid.Distance < land.Distance then solid else land)
		else solid or land
	if hit then
		return hit.Position, hit.Normal, true
	end
	return mouth + reach, nil, false
end

function CombatController:_beam()
	local character = player.Character
	if not character or not self:_use("special") then
		return
	end
	local sequence = self:_nextSequence()
	self._abilityRequestRemote:FireServer({
		abilityId = "beam",
		sequence = sequence,
		aimPoint = self._aimController:GetAimPoint(),
		locks = self._lockController:List(),
	})
	self._beamSequence = sequence
	self._beamDirection = nil
	self._beamFiresAt = os.clock() + combat.BeamWindupSeconds
	self._beamRumble = if KaijuGrowth.Has(character, KaijuGrowth.Power) then 0.42 else 0.3
	self._aimController:SetBraced(true)
	self:_brace(combat.BeamWalkScale)
	self._poser:Play(character, "Beam")
	-- Drawn in while it gathers, then thrown out as it lets go.
	self:_pulseCamera(-5, combat.BeamWindupSeconds * 0.9, 0.3)
	self._beamVisual:Charge(character, combat.BeamWindupSeconds, function(dt, mouth)
		return self:_traceBeam(dt, mouth)
	end)
	task.delay(combat.BeamWindupSeconds, function()
		if self._beamSequence == sequence then
			self:_pulseCamera(11, 0.05, 0.6)
			CameraShake.Add(0.7)
			self:_recoil(character, 26)
		end
	end)
	task.delay(combat.BeamWindupSeconds + combat.BeamDurationSeconds + 0.4, function()
		-- In case the server's word that it is over never arrives.
		if self._beamSequence == sequence then
			self:_endBeam()
		end
	end)
end

-- Rocks or stars, one after another, each thrown at wherever the sights are by then. It
-- holds the arms like the beam does, and is aimed the same way.
function CombatController:_barrage(volley: VolleyRules.Volley)
	local character = player.Character
	if not character or not self:_use("special") then
		return
	end
	local sequence = self:_nextSequence()
	self._abilityRequestRemote:FireServer({
		abilityId = "barrage",
		sequence = sequence,
		aimPoint = self._aimController:GetAimPoint(),
		locks = self._lockController:List(),
	})
	local shots = VolleyRules.Count(volley, KaijuGrowth.Has(character, KaijuGrowth.Power))
	self._beamSequence = sequence
	self._beamFiresAt = os.clock() + volley.windup
	self._beamRumble = 0.12
	self._aimController:SetBraced(true)
	self:_brace(combat.BeamWalkScale)
	self:_pulseCamera(-4, volley.windup * 0.9, 0.3)
	if volley.weapon == "Stars" then
		self._poser:Play(character, "Stars")
		StarVisual.Gather(character, shots)
	else
		self._poser:Play(character, "Raise")
		CombatVisuals.BarrageLift(character, shots)
	end
	task.delay(VolleyRules.Seconds(volley, shots) + 0.6, function()
		-- In case the server's word that it is over never arrives.
		if self._beamSequence == sequence then
			self:_endBeam()
		end
	end)
end

-- A shove backwards, felt through the feet.
function CombatController:_recoil(character: Model, speed: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local back = root.CFrame.LookVector * Vector3.new(-1, 0, -1)
		root:ApplyImpulse(back * speed * root.AssemblyMass)
	end
end

function CombatController:_endBeam()
	if not self._beamSequence then
		return
	end
	self._beamSequence = nil
	self._beamDirection = nil
	self._aimController:SetBraced(false)
	self:_unbrace()
	self._beamVisual:Finish()
	if player.Character then
		CombatVisuals.BarrageDrop(player.Character)
		StarVisual.Drop(player.Character)
	end
	self._poser:Release()
	CameraShake.Sustain(0)
end

function CombatController:_power()
	if self:_waitsForGround(function()
		self:_power()
	end) then
		return
	end
	local power = activeKind().power
	if power == "Quake" then
		self:_quake()
	elseif power == "Whirlpool" then
		self:_whirlpool()
	elseif power == "Lift" then
		self:_lift()
	else
		self:_clap()
	end
end

function CombatController:_whirlpool()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") or not self:_use("power") then
		return
	end
	local aimPoint = self._aimController:GetAimPoint()
	self._abilityRequestRemote:FireServer({
		abilityId = "power",
		sequence = self:_nextSequence(),
		aimPoint = aimPoint,
	})
	self:_plant(combat.WhirlpoolWindupSeconds)
	WhirlpoolVisual.Play(character, Whirlpool.Center(root.Position, aimPoint))
	self._poser:Play(character, "Whirl", function()
		self:_pulseCamera(8, 0.08, 0.6)
	end)
end

-- It has to stand where it is and hold everything up until it lets go.
function CombatController:_lift()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") or not self:_use("power") then
		return
	end
	self._abilityRequestRemote:FireServer({ abilityId = "power", sequence = self:_nextSequence() })
	self:_plant(LiftRules.Whole)
	LiftVisual.Play(character, root.Position)
	self._cityDecorController:Levitate(root.Position)
	self._poser:Play(character, "Lift", function()
		self:_pulseCamera(12, 0.05, 0.5)
	end)
end

function CombatController:_clap()
	local character = player.Character
	if not character or not self:_use("power") then
		return
	end
	self._abilityRequestRemote:FireServer({ abilityId = "power", sequence = self:_nextSequence() })
	self:_plant(combat.ClapWindupSeconds)
	self._poser:Play(character, "Clap", function()
		CombatVisuals.Clap(character)
		self:_pulseCamera(10, 0.05, 0.45)
	end)
end

-- Whether each call brings twice as many.
local function leadsPack(): boolean
	return KaijuGrowth.Has(player.Character, KaijuGrowth.Leader)
		or RoundTwist.Gives(KaijuGrowth.Leader)
end

function CombatController:_callBrood()
	local problem = BroodContract.Problem(
		number(BroodContract.PlayerAttribute.Energy),
		number(BroodContract.PlayerAttribute.Alive),
		leadsPack()
	)
	if problem or not self:_use("brood") then
		return
	end
	self._abilityRequestRemote:FireServer({ abilityId = "brood", sequence = self:_nextSequence() })
	if player.Character then
		if not self:_isCarrying() then
			self._poser:Play(player.Character, "Roar")
		end
		local root = player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			Sfx.Roar(KaijuRoster.Of(player.Character).id, root.Position)
		end
	end
end

-- It can do this and walk, whatever it has in its hand.
function CombatController:_roar()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not character
		or not root
		or not root:IsA("BasePart")
		or WeakSpotContract.IsDown(character, workspace:GetServerTimeNow())
		or not self:_use("roar")
	then
		return
	end
	local sequence = self:_nextSequence()
	self._predictedRoar = sequence
	self._abilityRequestRemote:FireServer({ abilityId = RoarRules.Ability, sequence = sequence })
	RoarVisual.Play(self._poser, character, root.Position, false)
end

-- Picking up and throwing ------------------------------------------------------

function CombatController:_feet(): Vector3?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return root.Position - Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight, 0)
end

function CombatController:_isCarrying(): boolean
	return self._carriedAt ~= nil
end

function CombatController:_letGo()
	if self._carriedAt then
		self._carriedAt = nil
		self._poser:Release()
		if player.Character then
			CarryVisual.Drop(player.Character)
		end
	end
end

-- The best thing in reach: somebody or something real before a car that is no nearer,
-- and a lump out of the building in front when there is nothing else.
function CombatController:_findCatch(character: Model, feet: Vector3, look: Vector3): Catch?
	local thing, score = GrabTarget.Best(character, look, workspace:GetServerTimeNow())
	local car: BasePart? = self._cityDecorController:FindCar(feet, look)
	local carScore = if car then CarryRules.Score(feet, look, car.Position) else nil
	if car and carScore and carScore < score then
		return { kind = GrabRules.Kind.Car, car = car }
	elseif thing then
		return { kind = thing.kind, thing = thing }
	end
	local building = GrabTarget.Building(character, look)
	return if building then { kind = building.kind, thing = building } else nil
end

-- Looks for something to pick up, and marks it so the player can see which. A building
-- is right in front and is said by the button.
function CombatController:_lookForCar()
	local feet = self:_feet()
	local camera = workspace.CurrentCamera
	local character = player.Character
	local catch: Catch? = nil
	if feet and camera and character and not self._carriedAt and self._beamSequence == nil then
		-- That chance will not wait for the hand to have rested, and nothing beats it.
		local heart = GrabTarget.Heart(character)
		if heart then
			catch = { kind = heart.kind, thing = heart }
		elseif self:_remaining("car") <= 0 then
			catch = self:_findCatch(character, feet, camera.CFrame.LookVector)
		end
	end
	self._catch = catch
	if catch then
		-- What the button goes on saying while the hand rests.
		self._shownCatch = catch.kind
	elseif self._shownCatch == GrabRules.Kind.Heart and not HeartVisual.IsHolding(character) then
		self._shownCatch = nil
	end
	if catch and catch.kind == GrabRules.Kind.Heart then
		if os.clock() - self._nudgedAt > NUDGE_SECONDS then
			self._nudgedAt = os.clock()
			if self._pad then
				self._pad:Nudge("car")
			end
			Sfx.Play("Heartbeat", (catch.thing :: GrabTarget.Thing).position)
		end
	end
	-- The guide only teaches cars.
	player:SetAttribute(
		CarryRules.NearAttribute,
		(catch ~= nil and catch.car ~= nil) or self._carriedAt ~= nil
	)
	local car: Instance? = nil
	if catch and catch.kind ~= GrabRules.Kind.Building and catch.kind ~= GrabRules.Kind.Heart then
		car = catch.car or (if catch.thing then catch.thing.model else nil)
	end
	local mark = self._carMark
	if car and not mark then
		mark = Instance.new("Highlight")
		mark.Name = "CarInReach"
		mark.FillTransparency = 0.82
		mark.OutlineTransparency = 0.05
		mark.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		mark.Parent = player:WaitForChild("PlayerGui")
		self._carMark = mark
	end
	if mark then
		mark.Enabled = car ~= nil
		if car then
			mark.Adornee = car
			mark.FillColor = Color3.fromRGB(255, 209, 74)
			mark.OutlineColor = Color3.fromRGB(255, 209, 74)
		end
	end
end

function CombatController:_forgetCar()
	player:SetAttribute(CarryRules.NearAttribute, nil)
	self._carriedAt = nil
	self._catch = nil
	self._shownCatch = nil
	if self._carMark then
		self._carMark:Destroy()
		self._carMark = nil
	end
end

function CombatController:_car()
	if self._carriedAt then
		self:_throwCar()
		return
	end
	if self._leap:IsUp() then
		return
	end
	local character = player.Character
	local catch: Catch? = self._catch
	if not character or not catch then
		return
	end
	local thing = catch.thing
	if thing and self:_seesHeart() and os.clock() < self._plantedUntil then
		-- Whoever is beating on a core is nearly always in the middle of a blow.
		self._heartAskedAt = os.clock()
		return
	end
	if thing then
		self:_grab(character, thing)
		return
	end
	local car = catch.car
	if not car or not car.Parent or not self:_use("car") then
		return
	end
	self._carWait = CarryRules.CooldownSeconds
	local kind, frame = car.Name, car.CFrame
	local sequence = self:_nextSequence()
	self._predictedSmash = nil
	self._carSequence = sequence
	self._carriedAt = os.clock()
	self._cityDecorController:TakeCar(frame.Position, 2)
	self._abilityRequestRemote:FireServer({
		abilityId = "carGrab",
		sequence = sequence,
		car = frame.Position,
		kind = kind,
	})
	self:_plant(CarryRules.LiftSeconds * 0.8)
	CarryVisual.Lift(character, kind, frame)
	self._poser:Play(character, "Grab")
	CameraShake.Add(0.08, "Grab")
	self:_lookForCar()
end

-- Something the server knows about. It is only told which, and decides.
function CombatController:_grab(character: Model, thing: GrabTarget.Thing)
	local isHeart = thing.kind == GrabRules.Kind.Heart
	if isHeart then
		self._usedAt.car = nil
	end
	if not thing.model.Parent or not self:_use("car") then
		return
	end
	self._carWait = GrabRules.Cooldown(thing.kind, thing.crewed)
	local sequence = self:_nextSequence()
	self._predictedSmash = nil
	self._carSequence = sequence
	self._carriedAt = os.clock()
	self._abilityRequestRemote:FireServer({
		abilityId = "grab",
		sequence = sequence,
		id = thing.id,
	})
	self:_plant(CarryRules.LiftSeconds * 0.8)
	if thing.kind == GrabRules.Kind.Building then
		CarryVisual.Lift(character, GrabRules.Rubble, CFrame.new(thing.position))
	elseif isHeart then
		CarryVisual.Lift(character, GrabRules.Kind.Heart, CFrame.new(thing.position))
		self:_pulseCamera(9, 0.05, 0.4)
	else
		-- It leaves the ground when the server says so (GrabVisual).
		GrabVisual.Take(thing.position)
	end
	self._poser:Play(character, "Grab")
	CameraShake.Add(0.08, "Grab")
	self:_lookForCar()
end

-- The hand has opened by itself, because its time was up.
function CombatController:_threwByItself()
	if not self._carriedAt then
		return
	end
	self._carriedAt = nil
	self._usedAt.smash = os.clock()
	if player.Character then
		self._poser:Play(player.Character, "Hurl")
	end
end

function CombatController:_throwCar()
	local character = player.Character
	-- Not before it is all the way up.
	if
		not character
		or not self._carriedAt
		or os.clock() - self._carriedAt < CarryRules.LiftSeconds
	then
		return
	end
	self._carriedAt = nil
	-- Keeping the button down does not turn the throw into a punch.
	self._usedAt.smash = os.clock()
	self._aimController:FaceFor(0.7)
	self._abilityRequestRemote:FireServer({
		abilityId = "carThrow",
		sequence = self:_nextSequence(),
		aimPoint = self._aimController:GetAimPoint(),
		locks = self._lockController:List(),
	})
	self._poser:Play(character, "Hurl")
	self:_pulseCamera(7, 0.07, 0.35)
	CameraShake.Add(0.2, "Throw")
end

-- The name and the picture of what the button would take, or has in its hand.
function CombatController:_catchLook(): ActionLook.Catch
	return ActionLook.Catch(self._shownCatch, MapRoster.InPlay().id)
end

function CombatController:_seesHeart(): boolean
	local catch: Catch? = self._catch
	return catch ~= nil and catch.kind == GrabRules.Kind.Heart
end

-- Every attack this kaiju has, for whoever draws them.
function CombatController:GetAbilities(): { Ability }
	local kind = activeKind()
	local held = self:_catchLook()
	local list = {} :: { Ability }
	local entries = {
		{ "smash", "SMASH" },
		{ "charge", "CHARGE" },
		{ "special", kind.specialLabel },
		{ "power", kind.powerLabel },
		{ "brood", kind.broodLabel },
		{ "car", if self:_isCarrying() then "THROW" else held.label },
	}
	if kind.leaps then
		-- Its jump. In between it is an ordinary one.
		table.insert(entries, { "leap", "LEAP" })
	end
	for _, entry in entries do
		local id = entry[1]
		table.insert(list, {
			id = id,
			label = entry[2],
			-- A smash is always nearly ready; counting it down only flickers.
			wait = if id == "smash"
					or (id == "car" and (self:_isCarrying() or self:_seesHeart()))
				then 0
				else self:_remaining(id),
			length = self:_cooldown(id),
			icon = if id == "car" then held.icon else nil,
			problem = if id == "brood"
				then BroodContract.Problem(
					number(BroodContract.PlayerAttribute.Energy),
					number(BroodContract.PlayerAttribute.Alive),
					leadsPack()
				)
				elseif id == "car" and not self:_isCarrying() and not self._catch then "NONE NEAR"
				elseif id == "leap" and isCabled() then "CABLED"
				else nil,
			share = if id == "brood"
				then BroodContract.Share(number(BroodContract.PlayerAttribute.Energy))
				else nil,
		})
	end
	return list
end

-- What the sights should be taking hold of things for: whatever is in its hand, or a
-- special that is as good as ready.
function CombatController:_lockWeapon(): LockRules.Weapon?
	if not self._pad or not PlayerRole.IsKaiju(player) then
		return nil
	elseif self:_isCarrying() then
		return "Throw"
	end
	if not self._beamSequence and self:_remaining("special") > EARLY_SECONDS then
		return nil
	end
	local volley = VolleyRules.Of(activeKind().special)
	return if volley then volley.weapon else "Beam"
end

function CombatController:_step(dt: number)
	self._lockController:Watch(self:_lockWeapon(), self._beamSequence ~= nil)
	local pad = self._pad
	if not pad then
		return
	end
	if PlayerRole.IsHuman(player) then
		if pad:IsDown("fire") then
			self:_fire()
		end
		self:_guideRocket()
		self:_taunt(pad)
		local wait = self:GetWeaponWait()
		pad:SetWait("fire", if wait > 0.5 then wait else 0)
		return
	end
	self:_stepSprint(dt)
	pad:SetLevel("sprint", (self:GetSprint()))
	if os.clock() - self._heartAskedAt < HEART_ASK_SECONDS and os.clock() >= self._plantedUntil then
		self._heartAskedAt = -math.huge
		if self:_seesHeart() and not self:_isCarrying() then
			self:_car()
		end
	end
	if pad:IsDown("smash") and not self:_isCarrying() then
		self:_smash()
	end
	if
		self._carriedAt
		and os.clock() - self._carriedAt >= (if ReplicatedStorage:GetAttribute(
				HeartRules.LastAttribute
			) == true
			then HeartRules.LastOwnSeconds
			else HeartRules.OwnSeconds)
		and HeartVisual.IsHolding(player.Character)
	then
		-- The server would throw it straight ahead a moment later.
		self:_throwCar()
	end
	self._carClock += dt
	if self._carClock >= CAR_LOOK_SECONDS then
		self._carClock = 0
		self:_lookForCar()
	end
	self._padClock += dt
	if self._padClock >= PAD_SECONDS or self._padDrawn ~= pad then
		self._padClock, self._padDrawn = 0, pad
		self:_drawPad(pad)
	end
	local sequence = self._beamSequence
	if sequence then
		local now = os.clock()
		if now >= self._beamFiresAt then
			CameraShake.Sustain(self._beamRumble)
		end
		if now - self._beamSentAt >= combat.BeamAimUpdateIntervalSeconds then
			self._beamSentAt = now
			self._abilityRequestRemote:FireServer({
				abilityId = "beamAim",
				sequence = sequence,
				aimPoint = self._aimController:GetAimPoint(),
				locks = self._lockController:List(),
			})
		end
	end
end

-- What the buttons say, and how long until each of them can be used.
function CombatController:_drawPad(pad: ActionPad.Pad)
	-- A touch button counts down. Anywhere else its name goes until it can be used again.
	local untilRoar = self:_remaining("roar")
	pad:SetWait("roar", untilRoar)
	pad:SetEnabled(
		"roar",
		FirstRoundStage.HasButton("roar")
			and (untilRoar <= 0 or InputKind.Get() == Enum.PreferredInput.Touch)
	)
	pad:SetEnabled("brood", FirstRoundStage.HasButton("brood"))
	local held = self:_catchLook()
	pad:SetLabel("car", if self:_isCarrying() then "THROW" else held.label)
	pad:SetIcon("car", held.icon)
	pad:SetEnabled("car", self:_isCarrying() or self._catch ~= nil or self:_remaining("car") > 0)
	for _, ability in self:GetAbilities() do
		if ability.id == "leap" then
			pad:SetLabel(
				"jump",
				if ability.wait <= 0 and not ability.problem then "LEAP" else "JUMP"
			)
		elseif ability.id ~= "smash" then
			pad:SetWait(ability.id, ability.wait)
		end
		if ability.id == "brood" then
			pad:SetLabel("brood", if ability.problem then `PACK\n{ability.problem}` else "PACK")
		end
	end
end

function CombatController:_bind()
	local role = PlayerRole.Get(player)
	if
		self._pad
		or not role
		or role == PlayerRole.Spectator
		or player:GetAttribute("RoundActive") ~= true
	then
		return
	end
	self:_createReticle()
	local color = ActionPad.Color
	if role == PlayerRole.Human then
		if ControlMode.Get() ~= "OnFoot" then
			return
		end
		self._pad = ActionPad.Open("Commander", ActionPad.Priority.OnFoot, {
			{
				id = "fire",
				label = "FIRE",
				keys = { KEY.MouseLeftButton, KEY.F },
				pad = { KEY.ButtonR2 },
				color = color.Fire,
				pressed = function()
					self:_fire()
				end,
			},
			{
				id = "aim",
				label = "AIM",
				keys = { KEY.MouseRightButton },
				pad = { KEY.ButtonL2 },
				pressed = function()
					Sights.Set(true)
				end,
				released = function()
					Sights.Set(false)
				end,
			},
			{
				id = "weapon",
				label = "SWAP",
				keys = { KEY.Q },
				pad = { KEY.ButtonR1 },
				color = color.Move,
				pressed = function()
					self:_nextWeapon()
				end,
			},
			{
				id = "taunt",
				label = "TAUNT",
				keys = { KEY.T },
				pad = { KEY.DPadLeft },
				color = color.Help,
				aside = true,
				pressed = function()
					self._tauntWishUntil = os.clock() + TauntRules.WishSeconds
				end,
			},
		})
		self:_syncWeapon()
		return
	end
	local kind = activeKind()
	self._pad = ActionPad.Open("Kaiju", ActionPad.Priority.OnFoot, {
		{
			id = "smash",
			label = "SMASH",
			keys = { KEY.MouseLeftButton, KEY.E },
			pad = { KEY.ButtonR2 },
			color = color.Fire,
			quiet = true,
			pressed = function()
				if self:_isCarrying() then
					self:_throwCar()
				else
					self:_smash()
				end
			end,
		},
		{
			id = "jump",
			label = "JUMP",
			keys = { KEY.Space },
			pad = { KEY.ButtonA },
			color = color.Exit,
			pressed = function()
				self:_jump()
			end,
		},
		{
			id = "charge",
			label = "CHARGE",
			keys = { KEY.Q },
			pad = { KEY.ButtonL2, KEY.ButtonB },
			color = color.Help,
			quiet = true,
			pressed = function()
				self:_charge()
			end,
		},
		{
			id = "sprint",
			label = "SPRINT",
			keys = { KEY.LeftShift },
			pad = { KEY.ButtonL3 },
			color = color.Move,
			pressed = function()
				if InputKind.Get() == Enum.PreferredInput.KeyboardAndMouse then
					self._sprintHeld = true
				else
					SprintRules.Press(self._sprintInput)
				end
			end,
			released = function()
				self._sprintHeld = false
			end,
		},
		{
			id = "special",
			label = kind.specialLabel,
			keys = { KEY.R, KEY.MouseRightButton },
			pad = { KEY.ButtonX },
			color = color.Power,
			quiet = true,
			pressed = function()
				self:_special()
			end,
		},
		{
			id = "power",
			label = kind.powerLabel,
			keys = { KEY.F },
			pad = { KEY.ButtonR1 },
			color = color.Move,
			quiet = true,
			pressed = function()
				self:_power()
			end,
		},
		{
			id = "roar",
			label = "ROAR",
			keys = { KEY.C },
			pad = { KEY.DPadLeft },
			color = color.Fire,
			aside = true,
			pressed = function()
				self:_roar()
			end,
		},
		{
			id = "brood",
			label = "PACK",
			keys = { KEY.G },
			pad = { KEY.ButtonL1 },
			color = Color3.fromRGB(120, 160, 52),
			quiet = true,
			pressed = function()
				self:_callBrood()
			end,
		},
		{
			id = "car",
			label = "GRAB CAR",
			keys = { KEY.T },
			pad = { KEY.ButtonY },
			color = Color3.fromRGB(214, 160, 32),
			quiet = true,
			pressed = function()
				self:_car()
			end,
		},
	})
end

-- The touch button carries the name of the weapon a tap would change to.
function CombatController:_syncWeapon()
	local pad = self._pad
	if pad and PlayerRole.IsHuman(player) then
		local following = WeaponContract.Next(player)
		pad:SetEnabled("weapon", following ~= WeaponContract.Equipped(player))
		pad:SetLabel("weapon", following.short)
		pad:SetIcon("weapon", ActionLook.Weapon(following.id))
		pad:SetLabel(
			"fire",
			if WeaponContract.Equipped(player).kind == "Laser" then "POINT" else "FIRE"
		)
	end
end

function CombatController:_unbind()
	self._predictedSmash = nil
	self._predictedRoar = nil
	self._tauntWishUntil = 0
	self._stillSince = nil
	self._whenDown = nil
	self._isSlamming = false
	self._leap:Reset()
	self:_endBeam()
	local character = player.Character
	local hasHeart = HeartVisual.IsHolding(character)
	-- If it has won, it holds the heart up until the server says that everybody has gone. If
	-- it has lost, the server says so at once (carDrop), to this screen and all the others.
	local isTriumph = hasHeart
		and PlayerRole.IsKaiju(player)
		and player:GetAttribute("RoundActive") ~= true
	if character and not isTriumph and (self._carriedAt or hasHeart) then
		CarryVisual.Drop(character)
	end
	self:_forgetCar()
	if not isTriumph then
		self._poser:Reset()
	end
	self:_destroyReticle()
	Sights.Set(false)
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
end

function CombatController:_rebind()
	self:_unbind()
	self:_bind()
end

function CombatController:_refused(result: AbilityResult)
	if result.abilityId == "basic" and result.sequence == self._predictedSmash then
		self._predictedSmash = nil
	end
	-- Nothing happened, so it can be tried again as soon as it looks ready.
	local slot = SLOTS[result.abilityId]
	if slot and result.reason ~= "cooldown" then
		self._usedAt[slot] = nil
	end
	if
		(result.abilityId == "carGrab" or result.abilityId == "grab")
		and result.sequence == self._carSequence
	then
		self._carriedAt = nil
		self._plantedUntil = -math.huge
		self:_unbrace()
		self._poser:Reset()
		if player.Character then
			CarryVisual.Cancel(player.Character)
		end
	elseif result.abilityId == "carThrow" then
		self:_letGo()
		if player.Character then
			CarryVisual.Drop(player.Character)
		end
	elseif result.abilityId == "beam" or result.abilityId == "barrage" then
		self:_endBeam()
	elseif
		result.abilityId == "quake"
		or result.abilityId == "power"
		or result.abilityId == "leap"
	then
		self._plantedUntil = -math.huge
		self:_unbrace()
		self._poser:Reset()
	end
end

function CombatController:_landed(result: AbilityResult)
	local id = result.abilityId
	local hit = result.hitCount > 0
	local target = result.effectTarget
	if hit and id ~= "charge" then
		self:_markHit()
	end
	if id == "leap" and target and player.Character then
		local seconds = result.effectSeconds or 3
		CombatVisuals.DangerRing(target, MoonRules.Landing.splash, seconds)
		CombatVisuals.MeteorTrail(player.Character, seconds + 1)
	elseif id == "leapLand" and target then
		CombatVisuals.MeteorLand(player.Character, target)
	elseif id == "shove" and result.effectOrigin and result.weapon then
		CombatVisuals.Shove(player.Character, result.effectOrigin, result.weapon)
		self._cityDecorController:Shove(result.effectOrigin, result.weapon)
	elseif id == RoarRules.Ability and player.Character then
		local isVictory = result.weapon == RoarRules.Victory
		if result.sequence ~= self._predictedRoar then
			local origin = result.effectOrigin or player.Character:GetPivot().Position
			RoarVisual.Play(self._poser, player.Character, origin, isVictory)
		elseif isVictory then
			RoarVisual.Crown(self._poser, player.Character)
		end
		self._predictedRoar = nil
	elseif id == "blast" and target then
		CombatVisuals.Explosion(target + Vector3.new(0, 8, 0), KaijuGrowth.Blast.splash * 0.7)
	elseif id == "secondWind" and player.Character then
		CombatVisuals.SecondWind(player.Character)
		self._poser:Play(player.Character, "Roar")
		self:_pulseCamera(12, 0.05, 0.7)
	elseif id == "basic" then
		if result.sequence == self._predictedSmash then
			self._predictedSmash = nil
		elseif player.Character then
			self._poser:Play(player.Character, KaijuPoser.Blow(result.weapon))
		end
		if target then
			CombatVisuals.SmashImpact(player.Character, target, hit, result.weapon)
		end
		if result.weapon == "Finish" then
			self:_pulseCamera(11, 0.05, 0.34)
			CameraShake.Add(if hit then 0.75 else 0.4, if hit then "Finish" else nil)
		elseif hit then
			self:_pulseCamera(5, 0.055, 0.2)
			CameraShake.Add(0.32, "Smash")
		end
	elseif id == "slam" and target then
		self:_pulseCamera(14, 0.05, 0.42)
		CameraShake.Add(0.85, "Slam")
		CombatVisuals.Slam(player.Character, target)
	elseif id == "ram" and target and result.effectOrigin then
		self:_pulseCamera(5, 0.04, 0.2)
		CameraShake.Add(0.4)
		CombatVisuals.Ram(player.Character, result.effectOrigin, target)
	elseif id == "charge" then
		self:_pulseCamera(8, 0.06, 0.28)
		CombatVisuals.Charge(player.Character)
	elseif id == "chargeImpact" and target then
		self:_pulseCamera(5, 0.04, 0.2)
		CameraShake.Add(0.3)
		CombatVisuals.ChargeImpact(player.Character, target)
	elseif id == "beamEnd" or id == "barrageEnd" then
		self:_endBeam()
	elseif id == "pulse" and target and result.effectOrigin then
		CombatVisuals.Pulse(player.Character, result.effectOrigin, target)
	elseif
		id == "boulder"
		and target
		and result.effectOrigin
		and result.effectVelocity
		and result.weapon == "Stars"
	then
		CameraShake.Add(0.08)
		StarVisual.Shoot(
			player.Character,
			result.effectOrigin,
			result.effectVelocity,
			target,
			result.effectSeconds or 1,
			result.effectLock,
			result.effectLead
		)
	elseif id == "boulder" and target and result.effectOrigin and result.effectVelocity then
		local character = player.Character
		local root = character and character.PrimaryPart
		if character and root and self._beamSequence then
			local left = root.CFrame:PointToObjectSpace(result.effectOrigin).X < 0
			self._poser:Play(character, if left then "TossLeft" else "TossRight")
			CameraShake.Add(0.16)
		end
		CombatVisuals.Boulder(
			player.Character,
			result.effectOrigin,
			result.effectVelocity,
			target,
			result.effectSeconds or 1,
			result.effectLock,
			result.effectLead
		)
	elseif id == "grabThrow" and result.effectOrigin then
		self:_threwByItself()
		Sfx.Play("Hurl", result.effectOrigin)
	elseif id == "grabDrop" then
		if self._carriedAt then
			self:_letGo()
		end
	elseif id == "grabHit" and target then
		GrabVisual.Land(player.Character, target)
	elseif id == "carDrop" then
		self._carriedAt = nil
		self._poser:Release()
		if player.Character then
			CarryVisual.Drop(player.Character)
		end
	elseif
		id == "carThrow"
		and target
		and result.effectOrigin
		and result.effectVelocity
		and result.weapon
	then
		self:_threwByItself()
		CarryVisual.Throw(
			player.Character,
			result.weapon,
			result.effectOrigin,
			result.effectVelocity,
			target,
			result.effectSeconds or 1,
			result.effectLock,
			result.effectLead
		)
	elseif id == "humanFire" and result.effectOrigin and target then
		CombatVisuals.CommanderShot(
			result.weapon,
			HeldWeapon.Muzzle(player, result.effectOrigin),
			target,
			hit,
			result.effectChain
		)
	end
end

function CombatController:Start()
	for _, attribute in { PlayerRole.Attribute, "RoundActive", KaijuRoster.ActiveAttribute } do
		table.insert(
			self._connections,
			player:GetAttributeChangedSignal(attribute):Connect(function()
				self:_rebind()
			end)
		)
	end
	for _, connection in
		ControlMode.OnChanged(function()
			self:_rebind()
		end)
	do
		table.insert(self._connections, connection)
	end
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal(RampageRules.ReadyAttribute):Connect(function()
			self:_recharge()
		end)
	)
	table.insert(
		self._connections,
		ReplicatedStorage:GetAttributeChangedSignal(LastStandRules.Attribute.At):Connect(function()
			if LastStandRules.IsOn() then
				self:_recharge()
			end
		end)
	)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal(ChallengeRules.Attribute.Ended):Connect(function()
			local result = player:GetAttribute(ChallengeRules.Attribute.Result)
			if result == "Energy" or result == "Heal" then
				self:_recharge()
			end
		end)
	)
	table.insert(
		self._connections,
		player.AttributeChanged:Connect(function(attribute)
			if
				attribute == WeaponContract.EquippedAttribute
				or string.sub(attribute, 1, #WeaponContract.OwnedPrefix)
					== WeaponContract.OwnedPrefix
			then
				self:_syncWeapon()
			end
		end)
	)
	table.insert(
		self._connections,
		player.CharacterAdded:Connect(function(character)
			self:_watchThrows(character)
			self:_watchFalls(character)
			self._isBraced = false
			self._sprint, self._sprintInput = KaijuSprint.New(), SprintRules.New()
			self._sprintHeld, self._wantsSprint = false, false
			self._carriedAt = nil
			self._whenDown = nil
			self._isSlamming = false
			self._leap:Reset()
			self:_endBeam()
		end)
	)
	table.insert(
		self._connections,
		self._abilityResultRemote.OnClientEvent:Connect(function(result: AbilityResult)
			if result.accepted then
				self:_landed(result)
			else
				self:_refused(result)
			end
		end)
	)
	if player.Character then
		self:_watchThrows(player.Character)
		self:_watchFalls(player.Character)
	end
	self:_rebind()
end

function CombatController:Destroy()
	self:_unbind()
	self._beamVisual:Destroy()
	self._poser:Destroy()
	self._leap:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
end

return CombatController
