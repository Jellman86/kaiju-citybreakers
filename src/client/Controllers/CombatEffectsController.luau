--!strict

-- Draws other players' attacks. The attacker predicts their own; everyone else
-- learns about it here, so a commander sees the beam that is coming for them.
local Players = game:GetService("Players")

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local BeamVisual = require(script.Parent.Parent.Effects.BeamVisual)
local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CarryVisual = require(script.Parent.Parent.Effects.CarryVisual)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local GrabVisual = require(script.Parent.Parent.Effects.GrabVisual)
local HeldWeapon = require(script.Parent.Parent.Effects.HeldWeapon)
local KaijuFall = require(script.Parent.Parent.Effects.KaijuFall)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuPoser = require(script.Parent.Parent.Effects.KaijuPoser)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LiftVisual = require(script.Parent.Parent.Effects.LiftVisual)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local RoarVisual = require(script.Parent.Parent.Effects.RoarVisual)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local StarVisual = require(script.Parent.Parent.Effects.StarVisual)
local VolleyRules = require(ReplicatedStorage.Shared.VolleyRules)
local WhirlpoolVisual = require(script.Parent.Parent.Effects.WhirlpoolVisual)

local CombatEffectsController = {}
CombatEffectsController.__index = CombatEffectsController

type Attacker = { beam: any, poser: any, beamToken: number }

-- The server ticks the beam five times a second; silence this long means it ended.
local BEAM_TIMEOUT = 0.8

function CombatEffectsController.new(effectRemote: RemoteEvent, cityDecorController: any)
	local self = setmetatable({}, CombatEffectsController)
	self._remote = effectRemote
	self._cityDecorController = cityDecorController
	self._attackers = {} :: { [number]: Attacker }
	self._connections = {} :: { RBXScriptConnection }
	return self
end

function CombatEffectsController:_attacker(userId: number): Attacker
	local existing = self._attackers[userId]
	if existing then
		return existing
	end
	local created: Attacker = { beam = BeamVisual.new(), poser = KaijuPoser.new(), beamToken = 0 }
	self._attackers[userId] = created
	return created
end

-- For anything else that wants a kaiju to move: the same poser that draws its attacks, so
-- that a blow takes over from it and the two never pull at one body.
function CombatEffectsController:PoserOf(character: Model): any
	local driver = Players:GetPlayerFromCharacter(character)
	return self:_attacker(if driver then driver.UserId else KaijuLocator.AiUserId).poser
end

function CombatEffectsController:_handle(payload: any)
	if type(payload) ~= "table" or type(payload.userId) ~= "number" then
		return
	end
	local character: Model? = nil
	if payload.userId == KaijuLocator.AiUserId then
		character = (KaijuLocator.Ai())
	else
		local source = Players:GetPlayerByUserId(payload.userId)
		if not source or source == Players.LocalPlayer then
			return
		end
		character = source.Character
	end
	local origin: Vector3? = payload.origin
	local target: Vector3? = payload.target
	local hit = payload.hit == true
	local kind = payload.abilityId

	if kind == "humanFire" and origin and target then
		local shooter = Players:GetPlayerByUserId(payload.userId)
		local from: Vector3 = origin
		if shooter then
			HeldWeapon.Fire(shooter, target - origin)
			from = HeldWeapon.Muzzle(shooter, origin)
		end
		CombatVisuals.CommanderShot(payload.weapon, from, target, hit, payload.chain)
	elseif kind == "basic" and target then
		local function land()
			CombatVisuals.SmashImpact(character, target, hit, payload.weapon)
			CameraShake.AddAt(target, if payload.weapon == "Finish" then 0.7 else 0.35, 260)
		end
		if character then
			Sfx.Play("SmashSwing", character:GetPivot().Position)
			self:_attacker(payload.userId).poser
				:Play(character, KaijuPoser.Blow(payload.weapon), land)
		else
			land()
		end
	elseif kind == "slam" and target then
		CombatVisuals.Slam(character, target)
		if character then
			local poser = self:_attacker(payload.userId).poser
			poser:Play(character, "Slam")
			poser:Release()
		end
	elseif kind == "ram" and origin and target then
		CombatVisuals.Ram(character, origin, target)
	elseif kind == "charge" then
		CombatVisuals.Charge(character)
		if character then
			self:_attacker(payload.userId).poser
				:Play(character, "Charge", nil, 1 / KaijuGrowth.ChargeTimes(character))
		end
	elseif kind == "quake" and character then
		local shaker: Model = character
		local center = CombatVisuals.QuakeWindup(shaker)
		self:_attacker(payload.userId).poser:Play(shaker, "Quake", function()
			CombatVisuals.Quake(shaker, center)
		end)
	elseif kind == "shove" and origin and type(payload.weapon) == "string" then
		CombatVisuals.Shove(character, origin, payload.weapon)
		self._cityDecorController:Shove(origin, payload.weapon)
	elseif kind == "leap" and character and target then
		local seconds = payload.seconds or 3
		CombatVisuals.DangerRing(target, MoonRules.Landing.splash, seconds)
		self:_attacker(payload.userId).poser:Play(character, "Meteor")
		CombatVisuals.MeteorTrail(character, seconds + 1)
		-- It may be pulled down on the way, and then nothing else says it has landed.
		task.delay(seconds + 0.4, function()
			local poser = self:_attacker(payload.userId).poser
			if character:GetAttribute("ClientPose") == "Meteor" then
				poser:Release()
			end
		end)
	elseif kind == "leapLand" and target then
		CombatVisuals.MeteorLand(character, target)
		self:_attacker(payload.userId).poser:Release()
	elseif kind == "blast" and target then
		CombatVisuals.Explosion(target + Vector3.new(0, 8, 0), KaijuGrowth.Blast.splash * 0.7)
	elseif kind == "secondWind" and character then
		CombatVisuals.SecondWind(character)
		self:_attacker(payload.userId).poser:Play(character, "Roar")
	elseif kind == "chargeImpact" and target then
		CombatVisuals.ChargeImpact(character, target)
	elseif kind == "beamStart" and character then
		local attacker = self:_attacker(payload.userId)
		attacker.poser:Play(character, "Beam")
		attacker.beam:Charge(character, payload.seconds or Config.Combat.BeamWindupSeconds)
	elseif kind == "clap" and character then
		local clapper: Model = character
		self:_attacker(payload.userId).poser:Play(clapper, "Clap", function()
			CombatVisuals.Clap(clapper)
		end)
	elseif kind == "lift" and character and origin then
		LiftVisual.Play(character, origin)
		self._cityDecorController:Levitate(origin)
		self:_attacker(payload.userId).poser:Play(character, "Lift")
	elseif kind == "whirlpool" and character and target then
		WhirlpoolVisual.Play(character, target)
		self:_attacker(payload.userId).poser:Play(character, "Whirl")
	elseif kind == "barrageLift" and character and payload.weapon == "Stars" then
		StarVisual.Gather(character, payload.seconds or VolleyRules.Stars.shots)
		self:_attacker(payload.userId).poser:Play(character, "Stars")
	elseif kind == "barrageLift" and character then
		CombatVisuals.BarrageLift(character, payload.seconds or Config.Combat.BarrageRocks)
		self:_attacker(payload.userId).poser:Play(character, "Raise")
	elseif kind == "barrageEnd" and character then
		CombatVisuals.BarrageDrop(character)
		StarVisual.Drop(character)
		self:_attacker(payload.userId).poser:Release()
	elseif kind == "pulse" and origin and target then
		CombatVisuals.Pulse(character, origin, target)
	elseif
		kind == "boulder"
		and origin
		and target
		and payload.velocity
		and payload.weapon == "Stars"
	then
		StarVisual.Shoot(
			character,
			origin,
			payload.velocity,
			target,
			payload.seconds or 1,
			payload.lock,
			payload.lead
		)
	elseif kind == "boulder" and origin and target and payload.velocity then
		if character then
			local root = character.PrimaryPart
			local left = root ~= nil and root.CFrame:PointToObjectSpace(origin).X < 0
			self:_attacker(payload.userId).poser
				:Play(character, if left then "TossLeft" else "TossRight")
		end
		CombatVisuals.Boulder(
			character,
			origin,
			payload.velocity,
			target,
			payload.seconds or 1,
			payload.lock,
			payload.lead
		)
	elseif kind == "carLift" and character and origin and type(payload.weapon) == "string" then
		-- The street looks a little different on every device: if that car is not
		-- here, one comes up from where it was said to be.
		local isCar = payload.weapon ~= GrabRules.Rubble and payload.weapon ~= GrabRules.Kind.Heart
		local from = (if isCar then self._cityDecorController:TakeCar(origin, 24) else nil)
			or CFrame.new(origin)
		CarryVisual.Lift(character, payload.weapon, from)
		self:_attacker(payload.userId).poser:Play(character, "Grab")
	elseif
		kind == "carThrow"
		and origin
		and target
		and payload.velocity
		and type(payload.weapon) == "string"
	then
		if character then
			self:_attacker(payload.userId).poser:Play(character, "Hurl")
		end
		CarryVisual.Throw(
			character,
			payload.weapon,
			origin,
			payload.velocity,
			target,
			payload.seconds or 1,
			payload.lock,
			payload.lead
		)
	elseif kind == "carDrop" and character then
		CarryVisual.Drop(character)
		self:_attacker(payload.userId).poser:Release()
	elseif kind == "grabWarn" and character and origin and target then
		-- The computer's reaches for that spot in a moment. Whoever it wants has a ring
		-- of their own (KaijuIntelController).
		local calledOut = Players.LocalPlayer:GetAttribute(KaijuLocator.CalledOutAttribute)
		if type(calledOut) ~= "number" or calledOut < workspace:GetServerTimeNow() then
			CombatVisuals.DangerRing(target, GrabRules.AiMissBy, payload.seconds or 1)
		end
		Sfx.Roar(KaijuRoster.Of(character).id, origin)
		self:_attacker(payload.userId).poser:Play(character, "Roar")
	elseif kind == "grabLift" and character and origin then
		-- What is in the hand is drawn by whoever draws it anyway (GrabVisual).
		GrabVisual.Take(origin)
		self:_attacker(payload.userId).poser:Play(character, "Grab")
	elseif kind == "grabThrow" and character and origin then
		Sfx.Play("Hurl", origin)
		self:_attacker(payload.userId).poser:Play(character, "Hurl")
	elseif kind == "grabDrop" and character then
		self:_attacker(payload.userId).poser:Release()
	elseif kind == "grabHit" and target then
		GrabVisual.Land(character, target)
	elseif kind == "thrown" and character then
		local poser = self:_attacker(payload.userId).poser
		poser:Play(character, "Thrown")
		task.delay(payload.seconds or 1, poser.Release, poser)
	elseif kind == "fall" and character then
		KaijuFall.Play(self:_attacker(payload.userId).poser, character)
	elseif kind == RoarRules.Ability and character and origin then
		RoarVisual.Play(
			self:_attacker(payload.userId).poser,
			character,
			origin,
			payload.weapon == RoarRules.Victory
		)
	elseif (kind == "roar" or kind == "brood") and origin then
		Sfx.Roar(KaijuRoster.Of(character).id, origin)
		CameraShake.AddAt(origin, 0.3, 500)
		-- With something in its hand it only opens its mouth.
		if
			character
			and not CarryVisual.IsHolding(character)
			and character:GetAttribute(GrabRules.Attribute.Holding) == nil
		then
			self:_attacker(payload.userId).poser:Play(character, "Roar")
		end
	elseif kind == "beamTick" and origin and target then
		local attacker = self:_attacker(payload.userId)
		attacker.beam:Track(character, target, hit)
		attacker.beamToken += 1
		local token = attacker.beamToken
		task.delay(BEAM_TIMEOUT, function()
			if attacker.beamToken == token then
				attacker.beam:Finish()
				attacker.poser:Release()
			end
		end)
	elseif kind == "beamEnd" then
		local attacker = self:_attacker(payload.userId)
		attacker.beamToken += 1
		attacker.beam:Finish()
		attacker.poser:Release()
	end
end

function CombatEffectsController:Start()
	table.insert(
		self._connections,
		self._remote.OnClientEvent:Connect(function(payload)
			self:_handle(payload)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			local attacker = self._attackers[player.UserId]
			if attacker then
				self._attackers[player.UserId] = nil
				attacker.beamToken += 1
				attacker.beam:Destroy()
				attacker.poser:Destroy()
			end
		end)
	)
end

function CombatEffectsController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, attacker in self._attackers do
		attacker.beam:Destroy()
		attacker.poser:Destroy()
	end
	table.clear(self._attackers)
end

return CombatEffectsController
