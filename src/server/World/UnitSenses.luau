--!strict

-- The eyes, ears and radio of everything the computer drives. Each unit has a mind of
-- its own (PerceptionRules) and knows only what it saw, heard or was told. Rays are
-- cast one unit at a time, about three a second for each, and only when the kaiju is
-- where that unit could see it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.Shared.Config)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PerceptionRules = require(ReplicatedStorage.Shared.PerceptionRules)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)

local ATTRIBUTE = PerceptionRules.Attribute
local TUNING = Config.Perception

-- How far each of the kaiju's great attacks is heard.
local LOUD: { [string]: number } = table.freeze({
	Quake = TUNING.HearQuake,
	Charge = TUNING.HearCharge,
	Beam = TUNING.HearBeam,
})

export type Lookout = {
	model: Model,
	root: BasePart,
	-- From the middle of the model to its eyes.
	eye: Vector3,
	sight: number,
	halfAngle: number,
	radio: number,
	seed: number,
	mind: PerceptionRules.Mind,
	lookedAt: number,
	nextLookAt: number,
	-- Whether it has got to where it was going to look. Set by whoever moves it.
	hasArrived: boolean,
	-- Somebody is at the wheel, and sees for themselves.
	isDriven: boolean,
}

type Threat = { id: number, kind: string, origin: Vector3 }
type Noise = { position: Vector3, reach: number }
type Kaiju = {
	body: Model,
	position: Vector3,
	velocity: Vector3,
	motion: PerceptionRules.Motion,
	-- Treads softly (KaijuGrowth.Quiet): seen more slowly and heard less far.
	softness: number,
	-- Only a player has any use for the marks.
	isPlayer: boolean,
}

local UnitSenses = {}
UnitSenses.__index = UnitSenses

function UnitSenses.new()
	local self = setmetatable({}, UnitSenses)
	self._lookouts = {} :: { [string]: Lookout }
	self._noises = {} :: { Noise }
	self._kaiju = nil :: Kaiju?
	self._threatId = 0
	self._attackedAt = -math.huge
	self._random = Random.new()
	self._params = RaycastParams.new()
	self._params.FilterType = Enum.RaycastFilterType.Exclude
	self._params.IgnoreWater = false
	return self
end

local function setIfChanged(instance: Instance, name: string, value: any)
	if instance:GetAttribute(name) ~= value then
		instance:SetAttribute(name, value)
	end
end

function UnitSenses:_change(lookout: Lookout, mind: PerceptionRules.Mind)
	if mind.state ~= lookout.mind.state or mind.step ~= lookout.mind.step then
		lookout.hasArrived = false
	end
	lookout.mind = mind
	if self._kaiju and self._kaiju.isPlayer then
		setIfChanged(lookout.model, ATTRIBUTE.Awareness, PerceptionRules.Rounded(mind.awareness))
		setIfChanged(lookout.model, ATTRIBUTE.State, mind.state)
	end
end

function UnitSenses:Add(
	id: string,
	unit: {
		model: Model,
		root: BasePart,
		eye: Vector3,
		sight: number,
		halfAngle: number,
		radio: number,
		seed: number,
	},
	now: number
): Lookout
	local lookout: Lookout = {
		model = unit.model,
		root = unit.root,
		eye = unit.eye,
		sight = unit.sight,
		halfAngle = unit.halfAngle,
		radio = unit.radio,
		seed = unit.seed,
		mind = PerceptionRules.New(now),
		lookedAt = now,
		nextLookAt = now + self._random:NextNumber(0, TUNING.LookMaxSeconds),
		hasArrived = false,
		isDriven = false,
	}
	self._lookouts[id] = lookout
	return lookout
end

function UnitSenses:Remove(id: string)
	self._lookouts[id] = nil
end

function UnitSenses:Clear()
	table.clear(self._lookouts)
	table.clear(self._noises)
	self._kaiju = nil
	self._attackedAt = -math.huge
end

-- Somebody takes it over, or leaves it to its crew. Either way it starts afresh.
function UnitSenses:SetDriven(lookout: Lookout, isDriven: boolean, now: number)
	lookout.isDriven = isDriven
	self:_change(lookout, PerceptionRules.New(now))
	setIfChanged(lookout.model, ATTRIBUTE.Awareness, 0)
	setIfChanged(lookout.model, ATTRIBUTE.State, "Patrol")
end

-- Something loud. Everybody in earshot hears it on the next step.
function UnitSenses:Noise(position: Vector3, reach: number)
	for _, noise in self._noises do
		if (noise.position - position).Magnitude < TUNING.SameNoiseStuds then
			noise.reach = math.max(noise.reach, reach)
			return
		end
	end
	if #self._noises < TUNING.MostNoises then
		table.insert(self._noises, { position = position, reach = reach })
	end
end

local function findKaiju(): Kaiju?
	local body = KaijuLocator.Character()
	local root = if body then body:FindFirstChild("HumanoidRootPart") else nil
	local humanoid = if body then body:FindFirstChildOfClass("Humanoid") else nil
	if not body or not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	local velocity = root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)
	return {
		body = body,
		position = root.Position,
		velocity = velocity,
		motion = { speed = velocity.Magnitude, isAttacking = false },
		softness = (if KaijuGrowth.Has(body, KaijuGrowth.Quiet) then KaijuGrowth.QuietShare else 1)
			* (if RoundTwist.Is(RoundTwist.Night) then RoundTwist.NightSight else 1),
		isPlayer = Players:GetPlayerFromCharacter(body) ~= nil,
	}
end

-- Once a step, before anybody looks: where the kaiju really is, and what was heard.
function UnitSenses:Begin(threat: Threat?, now: number)
	if threat and threat.id ~= self._threatId then
		self._threatId = threat.id
		self:Noise(threat.origin, LOUD[threat.kind] or TUNING.HearCharge)
	end
	local kaiju = findKaiju()
	self._kaiju = kaiju
	if threat then
		self._attackedAt = now
	end
	for _, noise in self._noises do
		local reach = noise.reach
		-- Its pack makes a noise too, and may be doing it somewhere else.
		if kaiju and (kaiju.position - noise.position).Magnitude < TUNING.AttackingStuds then
			self._attackedAt = now
			reach *= kaiju.softness
		end
		for _, lookout in self._lookouts do
			if PerceptionRules.CanHear(lookout.root.Position, noise.position, reach) then
				self:Tell(lookout, noise.position, now)
			end
		end
	end
	table.clear(self._noises)
	if kaiju then
		kaiju.motion.isAttacking = now - self._attackedAt < TUNING.AttackingSeconds
	end
end

-- Whether there is a living kaiju to look for.
function UnitSenses:HasKaiju(): boolean
	return self._kaiju ~= nil
end

function UnitSenses:Tell(lookout: Lookout, place: Vector3, now: number)
	if lookout.isDriven then
		return
	end
	self:_change(lookout, PerceptionRules.Cue(lookout.mind, place, now, TUNING))
end

-- Hurt, by the kaiju if it is anywhere near. Its pack gives nothing away.
function UnitSenses:Hit(lookout: Lookout, now: number)
	local kaiju: Kaiju? = self._kaiju
	if lookout.isDriven then
		return
	elseif kaiju and (kaiju.position - lookout.root.Position).Magnitude <= TUNING.HitStuds then
		self:_change(lookout, PerceptionRules.Hit(lookout.mind, kaiju.position, now))
	end
end

function UnitSenses:_isClear(lookout: Lookout, eye: Vector3, kaiju: Kaiju): boolean
	self._params.FilterDescendantsInstances = { lookout.model }
	local hit = Workspace:Raycast(eye, kaiju.position - eye, self._params)
	return hit == nil or hit.Instance:IsDescendantOf(kaiju.body)
end

-- Looks, if it is this one's turn to.
function UnitSenses:Look(lookout: Lookout, now: number)
	if now < lookout.nextLookAt then
		return
	end
	lookout.nextLookAt = now + self._random:NextNumber(TUNING.LookMinSeconds, TUNING.LookMaxSeconds)
	-- After a stun it has not been watching all that time.
	local dt = math.min(now - lookout.lookedAt, TUNING.LookMaxSeconds * 2)
	lookout.lookedAt = now
	local kaiju: Kaiju? = self._kaiju
	local rate = 0
	if kaiju then
		local eye = lookout.root.Position + lookout.eye
		rate = PerceptionRules.Glimpse(
			eye,
			lookout.model:GetPivot().LookVector,
			kaiju.position,
			PerceptionRules.Eyes(lookout.mind, lookout.sight, lookout.halfAngle, TUNING),
			kaiju.motion,
			TUNING
		) * kaiju.softness
		if rate > 0 and not self:_isClear(lookout, eye, kaiju) then
			rate = 0
		end
	end
	local mind = PerceptionRules.Step(lookout.mind, {
		now = now,
		dt = dt,
		isVisible = rate > 0,
		rate = rate,
		position = if kaiju then kaiju.position else nil,
		velocity = if kaiju then kaiju.velocity else nil,
		hasArrived = lookout.hasArrived,
	}, TUNING)
	local place = mind.place
	if place and PerceptionRules.ShouldRadio(mind, now, TUNING) then
		mind = PerceptionRules.Radioed(mind, now, TUNING)
		for _, friend in self._lookouts do
			if
				friend ~= lookout
				and PerceptionRules.CanHear(
					friend.root.Position,
					lookout.root.Position,
					lookout.radio
				)
			then
				self:Tell(friend, place, now)
			end
		end
	end
	self:_change(lookout, mind)
end

-- How many are Alert, and how far on the next of them is.
function UnitSenses:Count(): (number, number)
	local alert, noticing = 0, 0
	for _, lookout in self._lookouts do
		if lookout.mind.state == "Alert" then
			alert += 1
		else
			noticing = math.max(noticing, lookout.mind.awareness)
		end
	end
	return alert, PerceptionRules.Rounded(noticing)
end

return UnitSenses
