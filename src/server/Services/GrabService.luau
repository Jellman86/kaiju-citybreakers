--!strict

-- A kaiju picks up a tank, a helicopter, a buggy or somebody on foot, holds it up for a
-- few seconds and throws it. CombatService hears the button and knows what a throw does
-- where it lands; everything between the two is here. The kaiju's device only names what
-- it wants: this looks it up, checks it, and moves it.
-- However a hold ends, it ends in `_letGo`, which puts everything back the way it was.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CarryRules = require(ReplicatedStorage.Shared.CarryRules)
local Config = require(ReplicatedStorage.Shared.Config)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRig = require(script.Parent.Parent.World.KaijuRig)
local Launch = require(script.Parent.Parent.World.Launch)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local SafeDescent = require(script.Parent.Parent.World.SafeDescent)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VehicleDrive = require(ReplicatedStorage.Shared.VehicleDrive)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)

type Thing = GrabTarget.Thing

type Hold = {
	kaiju: Model,
	root: BasePart,
	humanoid: Humanoid,
	-- Nobody, for the computer's.
	player: Player?,
	thing: Thing,
	-- What it had grown when it took this: one more and it has a new body.
	grown: any,
	-- Where the thing was standing, and how far its middle was off the ground.
	from: CFrame,
	clearance: number,
	takenAt: number,
	holdFor: number,
	hurt: number,
	struck: boolean,
	wriggles: number,
	wriggledAt: number,
	fist: BasePart,
	shield: ForceField?,
	-- Asked for before the arm was all the way up.
	isAsked: boolean,
	aimPoint: Vector3?,
	-- What the sights had hold of when it was asked to throw.
	lock: Model?,
	getAim: (() -> Vector3?)?,
	movedAt: number,
	stunnedAt: number,
}

-- A vehicle on its way through the air. Nobody is holding it any more.
type Flight = {
	kaiju: Model,
	player: Player?,
	thing: Thing,
	from: CFrame,
	origin: Vector3,
	velocity: Vector3,
	target: Vector3,
	seconds: number,
	startedAt: number,
	shield: ForceField?,
	movedAt: number,
	stunnedAt: number,
}

local ATTRIBUTE = GrabRules.Attribute
local VEHICLE = VehicleContract.Attribute
-- Every device draws what is held from the fist it sees; this only has to be near.
local MOVE_SECONDS = 0.1
-- Held still for a little longer than it takes to say so again.
local STUN_SECONDS = 0.8
local STUN_EVERY = 0.3
-- After being let go: long enough to be seen coming down before it drives off.
local SETTLE_SECONDS = 0.7
-- Above the hand, to the middle of what is in it.
local IN_HAND = 7
local AIM_AHEAD = 160
-- A vehicle comes down this far from the middle of the kaiju, past its feet.
local ASIDE = { 44, 58 }
local ASIDE_DEGREES = { -35, 0, 35, -75, 75, 120, -120, 180 }
-- As much higher or lower than the kaiju's feet as a street next to it may be.
local STEP_HEIGHT = 14
-- Lower than this and a helicopter was parked.
local PARKED_HEIGHT = 14
local BODY_ASIDE = 30
local BODY_DEGREES = { 0, 45, -45, 90, -90, 135, -135, 180 }
local BODY_ROOM = Vector3.new(5, 7, 5)
-- Nobody is kicked by the kaiju that has just had to let go of them.
local SHIELD_SECONDS = 2.5
-- Wrecks whatever it is done to.
local WRECK_DAMAGE = 1e6
-- It is wrecked this long before it would be inside what it hit.
local SHORT_SECONDS = 0.07
local FAR = Vector3.new(1, 0, 1)

local GrabService = {}
GrabService.__index = GrabService

function GrabService.new(
	wriggleRemote: RemoteEvent,
	roundService: any,
	combatService: any,
	enemyService: any
)
	local self = setmetatable({}, GrabService)
	self._wriggleRemote = wriggleRemote
	self._roundService = roundService
	self._combatService = combatService
	self._enemyService = enemyService
	self._holds = {} :: { [Model]: Hold }
	self._flights = {} :: { [Model]: Flight }
	self._connections = {} :: { RBXScriptConnection }
	return self
end

local function rootOf(character: Model): BasePart?
	local root = character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function vehicleIdOf(thing: Thing): string?
	local id = thing.model:GetAttribute(VEHICLE.Id)
	return if thing.kind ~= GrabRules.Kind.Commander and type(id) == "string" then id else nil
end

-- Not to be taken for this long. Never sooner than somebody was told already.
local function rest(instance: Instance?, seconds: number)
	if instance then
		local before = GrabRules.RestsUntil(instance:GetAttribute(ATTRIBUTE.RestsUntil)) or 0
		instance:SetAttribute(
			ATTRIBUTE.RestsUntil,
			math.max(before, workspace:GetServerTimeNow() + seconds)
		)
	end
end

-- Off the ground, from the middle.
local function heightOf(model: Model, at: Vector3): number
	local params = VehicleDrive.Params({ model })
	params.RespectCanCollide = true
	local below = workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -300, 0), params)
	return if below then math.max(0, at.Y - below.Position.Y) else math.huge
end

local function handOf(kaiju: Model, root: BasePart): CFrame
	return root.CFrame
		* CFrame.new(CarryRules.Hand * KaijuForm.Of(kaiju).scale + Vector3.new(0, IN_HAND, 0))
end

local function putShield(character: Model?): ForceField?
	if not character then
		return nil
	end
	local shield = Instance.new("ForceField")
	shield.Name = "GrabShield"
	shield.Visible = false
	shield.Parent = character
	return shield
end

-- Holding ------------------------------------------------------------------------------

function GrabService:IsHolding(kaiju: Model?): boolean
	return kaiju ~= nil and self._holds[kaiju] ~= nil
end

-- Takes what `id` names, or says why not. The caller has seen to the round, the hand
-- being free and its rest. Buildings are not for here (CombatService).
function GrabService:Take(
	player: Player?,
	kaiju: Model,
	thing: Thing,
	seconds: number,
	getAim: (() -> Vector3?)?
): string?
	local root, feet = GrabTarget.Root(kaiju)
	local humanoid = kaiju:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or self._holds[kaiju] then
		return "busy"
	elseif
		thing.kind == GrabRules.Kind.Building
		or not GrabRules.CanReach(feet, thing, KaijuForm.Of(kaiju).scale, CarryRules.ReachSlack)
	then
		return "too_far"
	end
	local now = workspace:GetServerTimeNow()
	local problem = GrabTarget.Problem(thing, kaiju, now)
	if problem then
		return problem
	end
	local model = thing.model
	local victim = thing.player
	local clock = os.clock()
	local hold: Hold = {
		kaiju = kaiju,
		root = root,
		humanoid = humanoid,
		player = player,
		thing = thing,
		grown = kaiju:GetAttribute(KaijuGrowth.Attribute),
		from = model:GetPivot(),
		clearance = heightOf(model, thing.position),
		takenAt = clock,
		holdFor = seconds,
		hurt = 0,
		struck = false,
		wriggles = 0,
		wriggledAt = -math.huge,
		fist = KaijuRig.AddGrabFist(kaiju, root, CarryRules.Hand * KaijuForm.Of(kaiju).scale),
		shield = putShield(if victim then victim.Character else nil),
		isAsked = false,
		aimPoint = nil,
		lock = nil,
		getAim = getAim,
		movedAt = -math.huge,
		stunnedAt = -math.huge,
	}
	self._holds[kaiju] = hold
	if thing.kind == GrabRules.Kind.Commander then
		local body = rootOf(model)
		if body then
			-- Theirs again when it is let go of; until then the server has it.
			body.Anchored = true
			body.AssemblyLinearVelocity = Vector3.zero
			body.AssemblyAngularVelocity = Vector3.zero
		end
	end
	model:SetAttribute(ATTRIBUTE.Wriggles, 0)
	model:SetAttribute(ATTRIBUTE.HeldFrom, thing.position)
	kaiju:SetAttribute(ATTRIBUTE.Holding, thing.kind)
	-- Last, because this is what every device waits for.
	model:SetAttribute(ATTRIBUTE.HeldBy, if player then player.UserId else KaijuLocator.AiUserId)
	self:_carry(hold, clock)
	self._combatService:Tell(player, {
		abilityId = "grabLift",
		hitCount = 0,
		effectOrigin = thing.position,
		effectSeconds = seconds,
		weapon = thing.kind,
	})
	return nil
end

-- Moves what is held along with the hand.
function GrabService:_carry(hold: Hold, clock: number)
	local id = vehicleIdOf(hold.thing)
	if id and clock - hold.stunnedAt >= STUN_EVERY then
		hold.stunnedAt = clock
		-- No driving, no shooting and no thinking until it is let go of.
		self._enemyService:Stun(id, STUN_SECONDS)
	end
	if clock - hold.movedAt < MOVE_SECONDS then
		return
	end
	hold.movedAt = clock
	local hand = handOf(hold.kaiju, hold.root)
	if id then
		hold.thing.model:PivotTo(hand * CFrame.Angles(0, math.rad(-70), 0))
		return
	end
	local body = rootOf(hold.thing.model)
	if body then
		body.Anchored = true
		body.CFrame = hand
	end
end

-- Whether whatever is held is still what was taken.
function GrabService:_isThere(hold: Hold): boolean
	local thing = hold.thing
	local victim = thing.player
	if not thing.model:IsDescendantOf(workspace) then
		return false
	elseif thing.kind == GrabRules.Kind.Commander then
		local humanoid = thing.model:FindFirstChildOfClass("Humanoid")
		return victim ~= nil
			and victim.Parent == Players
			and victim.Character == thing.model
			and PlayerRole.IsHuman(victim)
			and VehicleContract.IsOnFoot(victim)
			and humanoid ~= nil
			and humanoid.Health > 0
			and rootOf(thing.model) ~= nil
	end
	local health = thing.model:GetAttribute(VEHICLE.Health)
	local driver = thing.model:GetAttribute(VEHICLE.DriverUserId)
	return type(health) == "number"
		and health > 0
		and CollectionService:HasTag(thing.model, VehicleContract.Tag)
		-- Whoever was driving has gone, or somebody has climbed in.
		and (if type(driver) == "number" then driver else 0)
			== (if victim then victim.UserId else 0)
end

function GrabService:_isFit(hold: Hold): boolean
	return self._roundService:GetPhase() == "Active"
		and hold.kaiju:IsDescendantOf(workspace)
		and hold.root.Parent ~= nil
		and hold.humanoid.Health > 0
		and hold.kaiju:GetAttribute(KaijuGrowth.Attribute) == hold.grown
		and not WeakSpotContract.IsDown(hold.kaiju, workspace:GetServerTimeNow())
end

function GrabService:_stepHold(hold: Hold, clock: number)
	local heldFor = clock - hold.takenAt
	local ends = GrabRules.Ends({
		kaijuFit = self:_isFit(hold),
		thingFit = self:_isThere(hold),
		hurt = hold.hurt,
		struck = hold.struck,
		wriggles = hold.wriggles,
		heldFor = heldFor,
		holdFor = if hold.isAsked then CarryRules.LiftSeconds else hold.holdFor,
	})
	if ends == "Thrown" then
		self:_throw(hold)
	elseif ends then
		self:_letGo(hold, ends)
	else
		self:_carry(hold, clock)
	end
end

-- Letting go ---------------------------------------------------------------------------

-- Somewhere beside the kaiju that a vehicle can stand, or where it was taken from.
function GrabService:_clearGround(hold: Hold): CFrame
	local model = hold.thing.model
	local _, yaw = hold.from:ToOrientation()
	local turn = CFrame.Angles(0, yaw, 0)
	local _, feet = GrabTarget.Root(hold.kaiju)
	if hold.clearance > PARKED_HEIGHT or feet == Vector3.zero then
		return CFrame.new(hold.from.Position) * turn
	end
	local ignored = { model, hold.kaiju } :: { Instance }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignored, player.Character)
		end
	end
	local rays = VehicleDrive.Params(ignored)
	rays.RespectCanCollide = true
	local around = OverlapParams.new()
	around.FilterType = Enum.RaycastFilterType.Exclude
	around.FilterDescendantsInstances = ignored
	around.RespectCanCollide = true
	around.MaxParts = 1
	local size = model:GetExtentsSize()
	local room = Vector3.new(
		math.max(size.X, size.Z) * 0.8,
		math.max(2, size.Y - 3),
		math.max(size.X, size.Z) * 0.8
	)
	local scale = KaijuForm.Of(hold.kaiju).scale
	for _, distance in ASIDE do
		for _, degrees in ASIDE_DEGREES do
			local way = (hold.root.CFrame * CFrame.Angles(0, math.rad(degrees), 0)).LookVector * FAR
			if way.Magnitude < 0.01 then
				continue
			end
			local over = feet + way.Unit * distance * scale + Vector3.new(0, 40, 0)
			local ground = workspace:Raycast(over, Vector3.new(0, -40 - STEP_HEIGHT, 0), rays)
			if
				ground
				and ground.Normal.Y > 0.7
				and ground.Position.Y - feet.Y < STEP_HEIGHT
				-- Clear of the kerb and of a slope.
				and #workspace:GetPartBoundsInBox(
						CFrame.new(ground.Position + Vector3.new(0, 4 + room.Y / 2, 0)) * turn,
						room,
						around
					)
					== 0
			then
				return CFrame.new(ground.Position + Vector3.new(0, hold.clearance, 0)) * turn
			end
		end
	end
	return CFrame.new(hold.from.Position) * turn
end

function GrabService:_setDownVehicle(hold: Hold)
	local model = hold.thing.model
	local id = vehicleIdOf(hold.thing)
	if not id or not model:IsDescendantOf(workspace) then
		return
	end
	local frame = self:_clearGround(hold)
	if hold.thing.kind == GrabRules.Kind.Helicopter and hold.clearance > PARKED_HEIGHT then
		-- It was flying, so it flies on from the hand, a little way off.
		local hand = handOf(hold.kaiju, hold.root)
		local out = (hand.Position - hold.root.Position) * FAR
		local away = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
		local at = hand.Position + away * ASIDE[1] / 2
		local blocked = workspace:Raycast(
			hand.Position,
			at - hand.Position,
			VehicleDrive.Params({ model, hold.kaiju })
		)
		if not blocked then
			frame = CFrame.new(at) * frame.Rotation
		end
	end
	self:_place(id, model, frame)
end

-- Puts a vehicle somewhere, and tells its driver's device, which moves it from then on.
function GrabService:_place(id: string, model: Model, frame: CFrame)
	self._enemyService:Stun(id, SETTLE_SECONDS)
	model:PivotTo(frame)
	model:SetAttribute(VehicleDrive.ResetAttribute, frame)
end

-- Beside the kaiju and out of every wall, for a commander to come down from. In a street
-- its hand is often inside a building.
function GrabService:_clearAir(hold: Hold, from: Vector3): Vector3
	local ignored = { hold.thing.model, hold.kaiju } :: { Instance }
	local rays = VehicleDrive.Params(ignored)
	rays.RespectCanCollide = true
	rays.IgnoreWater = true
	local around = OverlapParams.new()
	around.FilterType = Enum.RaycastFilterType.Exclude
	around.FilterDescendantsInstances = ignored
	around.RespectCanCollide = true
	around.MaxParts = 1
	local middle = Vector3.new(hold.root.Position.X, from.Y, hold.root.Position.Z)
	local out = from - middle
	local reach = math.max(out.Magnitude, BODY_ASIDE * KaijuForm.Of(hold.kaiju).scale)
	local way = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
	for _, degrees in BODY_DEGREES do
		local arm = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(way) * reach
		if
			not workspace:Raycast(middle, arm, rays)
			and #workspace:GetPartBoundsInBox(CFrame.new(middle + arm), BODY_ROOM, around) == 0
		then
			return middle + arm
		end
	end
	return hold.from.Position
end

function GrabService:_setDownBody(hold: Hold, isThrown: boolean)
	local thing = hold.thing
	local body = rootOf(thing.model)
	local victim = thing.player
	if not body then
		return
	end
	if not isThrown and hold.root.Parent then
		-- Off to the side, or they would come down against its chest.
		body.CFrame = CFrame.new(self:_clearAir(hold, body.Position)) * body.CFrame.Rotation
	end
	body.Anchored = false
	body.AssemblyLinearVelocity = Vector3.zero
	body.AssemblyAngularVelocity = Vector3.zero
	if
		victim
		and victim.Parent == Players
		and victim.Character == thing.model
		and body:IsDescendantOf(workspace)
		and body:CanSetNetworkOwnership()
	then
		body:SetNetworkOwner(victim)
	end
	if not isThrown then
		SafeDescent.Begin(thing.model, false)
	end
end

-- The hand opens. Every hold ends here, whatever ended it: nothing it did to anybody is
-- left behind. `how` is one of GrabRules.Ends.
function GrabService:_letGo(hold: Hold, how: string)
	if self._holds[hold.kaiju] ~= hold then
		return
	end
	self._holds[hold.kaiju] = nil
	local model, victim = hold.thing.model, hold.thing.player
	local isThrown = how == "Thrown"
	hold.fist:Destroy()
	hold.kaiju:SetAttribute(ATTRIBUTE.Holding, nil)
	rest(model, GrabRules.RestSeconds)
	rest(victim, GrabRules.RestSeconds)
	if hold.thing.kind == GrabRules.Kind.Commander then
		self:_setDownBody(hold, isThrown)
	elseif not isThrown then
		self:_setDownVehicle(hold)
	end
	-- Each device takes it from the fist to wherever it is now.
	for _, name in { ATTRIBUTE.HeldBy, ATTRIBUTE.HeldFrom, ATTRIBUTE.Wriggles } do
		model:SetAttribute(name, nil)
	end
	local shield = hold.shield
	if shield and not isThrown then
		task.delay(SHIELD_SECONDS, shield.Destroy, shield)
	elseif shield and hold.thing.kind == GrabRules.Kind.Commander then
		shield:Destroy()
	end
	if not isThrown then
		self._combatService:Tell(hold.player, {
			abilityId = "grabDrop",
			hitCount = if victim then 1 else 0,
			effectOrigin = model:GetPivot().Position,
			weapon = how,
		})
	end
end

-- Throwing -----------------------------------------------------------------------------

function GrabService:_throw(hold: Hold)
	local thing = hold.thing
	local root = hold.root
	local ahead = root.CFrame.LookVector
	local aimPoint = hold.aimPoint
		or (if hold.getAim then hold.getAim() else nil)
		or root.Position + ahead * AIM_AHEAD
	local id = vehicleIdOf(thing)
	if not id then
		self:_letGo(hold, "Thrown")
		self:_fling(hold, aimPoint)
		return
	end
	local throw =
		self._combatService:PlanCarried(hold.kaiju, root, aimPoint, thing.model, hold.lock)
	local origin, velocity, target, seconds =
		throw.origin, throw.velocity, throw.target, throw.seconds
	self:_letGo(hold, "Thrown")
	local model = thing.model
	local flight: Flight = {
		kaiju = hold.kaiju,
		player = hold.player,
		thing = thing,
		from = hold.from,
		origin = origin,
		velocity = velocity,
		target = target,
		seconds = seconds,
		startedAt = os.clock(),
		shield = hold.shield,
		movedAt = -math.huge,
		stunnedAt = -math.huge,
	}
	self._flights[model] = flight
	model:SetAttribute(ATTRIBUTE.FlownVelocity, velocity)
	model:SetAttribute(ATTRIBUTE.FlownSeconds, seconds)
	model:SetAttribute(ATTRIBUTE.FlownAt, workspace:GetServerTimeNow())
	model:SetAttribute(ATTRIBUTE.FlownFrom, origin)
	self:_stepFlight(flight, os.clock())
	self._combatService:Tell(hold.player, {
		abilityId = "grabThrow",
		hitCount = 0,
		effectOrigin = origin,
		effectTarget = target,
		effectVelocity = velocity,
		effectSeconds = seconds,
		weapon = thing.kind,
	})
end

-- Somebody on foot goes the way everybody goes who is knocked out by a blow, only from
-- higher up and where the kaiju was looking.
function GrabService:_fling(hold: Hold, aimPoint: Vector3)
	local character = hold.thing.model
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local body = rootOf(character)
	if not humanoid or not body then
		return
	end
	local way = (aimPoint - body.Position) * FAR
	way = if way.Magnitude > 1 then way.Unit else hold.root.CFrame.LookVector
	self._combatService:Tell(hold.player, {
		abilityId = "grabThrow",
		hitCount = 1,
		effectOrigin = body.Position,
		weapon = hold.thing.kind,
	})
	Launch.Strike(
		character,
		humanoid,
		humanoid.MaxHealth + 1,
		body.Position - way * 10,
		"Throw",
		way
	)
	if humanoid.Health > 0 then
		-- Something else was looking after them.
		SafeDescent.Begin(character, false)
	end
end

function GrabService:_endFlight(flight: Flight)
	local model = flight.thing.model
	self._flights[model] = nil
	for _, name in
		{
			ATTRIBUTE.FlownFrom,
			ATTRIBUTE.FlownVelocity,
			ATTRIBUTE.FlownAt,
			ATTRIBUTE.FlownSeconds,
		}
	do
		model:SetAttribute(name, nil)
	end
	if flight.shield then
		-- Whoever is thrown clear has a shield of their own a moment later, and the bang
		-- comes before that.
		task.delay(1, flight.shield.Destroy, flight.shield)
	end
end

-- Where it stood before any of this, for a round that ended while it was in the air.
function GrabService:_callOff(flight: Flight)
	self:_endFlight(flight)
	local id = vehicleIdOf(flight.thing)
	if id and flight.thing.model:IsDescendantOf(workspace) then
		local _, yaw = flight.from:ToOrientation()
		self:_place(
			id,
			flight.thing.model,
			CFrame.new(flight.from.Position) * CFrame.Angles(0, yaw, 0)
		)
	end
end

function GrabService:_landFlight(flight: Flight, id: string)
	local model = flight.thing.model
	local short = GrabRules.Along(
		flight.origin,
		flight.velocity,
		Config.Combat.BoulderGravity,
		math.max(0, flight.seconds - SHORT_SECONDS)
	)
	model:PivotTo(CFrame.new(short) * model:GetPivot().Rotation)
	self:_endFlight(flight)
	-- The way every vehicle is wrecked, so that it is paid for, counted, drawn and
	-- replaced like any other, and whoever is in it is thrown clear.
	self._enemyService:Damage(id, WRECK_DAMAGE, flight.player)
	self._combatService:LandCarried(flight.player, flight.kaiju, flight.target, flight.thing.kind)
end

function GrabService:_stepFlight(flight: Flight, clock: number)
	local model = flight.thing.model
	local id = vehicleIdOf(flight.thing)
	local health = model:GetAttribute(VEHICLE.Health)
	if not id or not model:IsDescendantOf(workspace) or type(health) ~= "number" or health <= 0 then
		-- Somebody shot it down on the way.
		self:_endFlight(flight)
		return
	elseif self._roundService:GetPhase() ~= "Active" then
		self:_callOff(flight)
		return
	end
	local elapsed = clock - flight.startedAt
	if elapsed >= flight.seconds then
		self:_landFlight(flight, id)
		return
	end
	if clock - flight.stunnedAt >= STUN_EVERY then
		flight.stunnedAt = clock
		self._enemyService:Stun(id, STUN_SECONDS)
	end
	if clock - flight.movedAt >= MOVE_SECONDS then
		flight.movedAt = clock
		model:PivotTo(
			CFrame.new(
				GrabRules.Along(
					flight.origin,
					flight.velocity,
					Config.Combat.BoulderGravity,
					elapsed
				)
			) * model:GetPivot().Rotation
		)
	end
end

-- What others call ---------------------------------------------------------------------

-- The second press: thrown at once, or as soon as the arm is up. False if the hand is
-- empty.
function GrabService:Throw(kaiju: Model, aimPoint: Vector3?, lock: Model?): boolean
	local hold = self._holds[kaiju]
	if not hold then
		return false
	end
	if not hold.isAsked then
		hold.isAsked = true
		hold.aimPoint = aimPoint
		hold.lock = lock
		self:_stepHold(hold, os.clock())
	end
	return true
end

-- Let go of, whatever it is: the kaiju is floored, grows, or needs that hand.
function GrabService:LetGo(kaiju: Model?)
	local hold = if kaiju then self._holds[kaiju] else nil
	if hold then
		self:_letGo(hold, "Over")
	end
end

-- Somebody is leaving the round, or the game, whichever end of the arm they are on.
function GrabService:ReleasePlayer(player: Player)
	for _, hold in table.clone(self._holds) do
		if hold.thing.player == player or hold.player == player then
			self:_letGo(hold, "Over")
		end
	end
end

-- A player has hurt the kaiju, by hand or at the wheel.
function GrabService:NoteHurt(player: Player, damage: number)
	for _, hold in self._holds do
		if hold.thing.player ~= player then
			hold.hurt += math.max(0, damage)
		end
	end
end

-- A player has shot part of the kaiju: the fist, or a weak spot that still glows.
function GrabService:NoteStruck(player: Player, body: Instance?, isSpot: boolean, hit: Instance)
	local hold = if body and body:IsA("Model") then self._holds[body] else nil
	if
		hold
		and (isSpot or hit == hold.fist)
		-- Whoever is in there wriggles; it is the others who shoot them free.
		and hold.thing.player ~= player
		-- Shots that were on their way already do not count.
		and os.clock() - hold.takenAt > CarryRules.LiftSeconds
	then
		hold.struck = true
	end
end

function GrabService:_onWriggle(player: Player)
	for _, hold in self._holds do
		if hold.thing.player == player then
			local clock = os.clock()
			if clock - hold.wriggledAt >= GrabRules.WriggleGap then
				hold.wriggledAt = clock
				hold.wriggles += 1
				hold.thing.model:SetAttribute(ATTRIBUTE.Wriggles, hold.wriggles)
			end
			return
		end
	end
end

-- Everything back where it belongs: the round is over.
function GrabService:Clear()
	for _, hold in table.clone(self._holds) do
		self:_letGo(hold, "Over")
	end
	for _, flight in table.clone(self._flights) do
		self:_callOff(flight)
	end
end

function GrabService:Start()
	local function watch(player: Player)
		table.insert(
			self._connections,
			player.CharacterAdded:Connect(function()
				rest(player, GrabRules.NewSeconds)
			end)
		)
	end
	table.insert(self._connections, Players.PlayerAdded:Connect(watch))
	for _, player in Players:GetPlayers() do
		watch(player)
	end
	table.insert(
		self._connections,
		CollectionService:GetInstanceAddedSignal(VehicleContract.Tag):Connect(function(vehicle)
			rest(vehicle, GrabRules.NewSeconds)
		end)
	)
	table.insert(
		self._connections,
		self._wriggleRemote.OnServerEvent:Connect(function(player)
			self:_onWriggle(player)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self:ReleasePlayer(player)
		end)
	)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function()
			local clock = os.clock()
			-- Letting go takes them out of the list, so it is a copy that is walked through.
			if next(self._holds) then
				for _, hold in table.clone(self._holds) do
					self:_stepHold(hold, clock)
				end
			end
			if next(self._flights) then
				for _, flight in table.clone(self._flights) do
					self:_stepFlight(flight, clock)
				end
			end
		end)
	)
end

function GrabService:Stop()
	self:Clear()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
end

return GrabService
