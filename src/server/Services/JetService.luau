--!strict

-- The jets that commanders buy at an open airbase and fly themselves (JetContract). One takes
-- off by itself, as the city's own do (AirWing); then its pilot's device flies it (JetFlight)
-- and says where it went, and here is decided whether that can be true, what it hits and what
-- hits it. Whoever jumps out leaves it to find its own way home. Whoever flies into something
-- is thrown clear of it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AirKit = require(script.Parent.Parent.World.AirKit)
local AirWing = require(ReplicatedStorage.Shared.AirWing)
local Config = require(ReplicatedStorage.Shared.Config)
local FactoryConsole = require(script.Parent.Parent.World.FactoryConsole)
local FreeBody = require(script.Parent.Parent.World.FreeBody)
local JetContract = require(ReplicatedStorage.Shared.JetContract)
local JetFlight = require(ReplicatedStorage.Shared.JetFlight)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local MissileFlight = require(ReplicatedStorage.Shared.MissileFlight)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RamRules = require(ReplicatedStorage.Shared.RamRules)
local SafeDescent = require(script.Parent.Parent.World.SafeDescent)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VehicleDrive = require(ReplicatedStorage.Shared.VehicleDrive)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local ATTRIBUTE = VehicleContract.Attribute
local ACTION = VehicleContract.ControlAction
local STEP_SECONDS = 1 / 20
local GATE_SECONDS = 0.4
-- The pilot's hands are off it for this long after take-off begins.
local CLIMB_SECONDS = 0.9
-- Nothing heard from its pilot for this long: nobody is flying it.
local SILENT_SECONDS = 4
local RESET_SECONDS = 0.25
-- How far off its nose the gun may point: the sights lead what they are on.
local GUN_DEGREES = 9
-- A crash this soon after the kaiju hurt it is the kaiju's doing.
local BLAME_SECONDS = 4
-- From the middle of a kaiju to its chest.
local CHEST = Vector3.new(0, 12, 0)
local RACK = Vector3.new(7, -2, -4)
-- Where whoever flies it sits.
local SEAT = Vector3.new(0, 0.6, -9)
local WORDS: { [string]: { act: string, name: string, sign: string } } = {
	island = { act = "Fly jet", name = "Fighter jet", sign = "FLY A JET" },
	deep = { act = "Drive dart", name = "Attack dart", sign = "DRIVE A DART" },
	moon = { act = "Fly starfighter", name = "Starfighter", sign = "FLY A STARFIGHTER" },
}

local MISSILE = {
	Id = "PilotMissile",
	Effect = "Rocket",
	AttackKind = "Projectile",
	FireIntervalSeconds = 0,
	TargetLockSeconds = 0,
	Range = JetContract.Missile.far,
	HumanDamage = 0,
	KaijuDamage = JetContract.Missile.kaijuDamage,
	UnitDamage = JetContract.Missile.unitDamage,
	ProjectileSpeed = JetContract.Missile.speed,
	ProjectileLifetimeSeconds = MissileFlight.LifeSeconds,
	ImpactRadius = JetContract.Missile.splash,
}

-- Launch: up and away by itself. Flown: its pilot has it. Home: nobody is in it any more.
type Phase = "Launch" | "Flown" | "Home"
type Jet = {
	id: string,
	cityId: string,
	model: Model,
	root: BasePart,
	seat: VehicleSeat,
	pilot: Player?,
	phase: Phase,
	since: number,
	boughtAt: number,
	-- What flies it while its pilot does not.
	craft: AirWing.Craft,
	base: CFrame,
	velocity: Vector3,
	health: number,
	hurtAt: number,
	knocks: number,
	knockedAt: number,
	allowance: JetContract.Allowance,
	sequence: number,
	heardAt: number,
	resetAt: number,
	shotAt: number,
	missileAt: number,
	salvos: number,
	shots: number,
}
type Gate = { stand: FactoryConsole.Stand, restsUntil: number, note: string }
type Links = {
	roundService: any,
	enemyService: any,
	turretService: any,
	factoryService: any,
	economyService: any,
	airbaseService: any,
	floodService: any,
	-- The kaiju brought one down.
	onDestroyed: (model: Model) -> (),
	-- Somebody is out of theirs, whatever became of it.
	onFlown: (pilot: Player, seconds: number) -> (),
}

local JetService = {}
JetService.__index = JetService

function JetService.new(remote: RemoteEvent, links: Links)
	return setmetatable({
		_remote = remote,
		_links = links,
		_jets = {} :: { [string]: Jet },
		-- By city.
		_gates = {} :: { [string]: Gate },
		_serial = 0,
		_clock = 0,
		_gateClock = 0,
		_folder = nil :: Folder?,
		_connections = {} :: { RBXScriptConnection },
	}, JetService)
end

local function isBusy(player: Player): boolean
	return not VehicleContract.IsOnFoot(player)
end

local function humanoidOf(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return character, humanoid, if root and root:IsA("BasePart") then root else nil
end

local function kaijuNow(): (Model?, BasePart?)
	local character = KaijuLocator.Character()
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return character, root
	end
	return nil, nil
end

-- Buying one ---------------------------------------------------------------------------

function JetService:_countOut(cityId: string): number
	local count = 0
	for _, jet in self._jets do
		if jet.cityId == cityId and jet.pilot then
			count += 1
		end
	end
	return count
end

function JetService:_gateOf(stand: any): Gate
	local known = self._gates[stand.cityId]
	if known then
		return known
	end
	local words = WORDS[stand.mapId] or WORDS.island
	local built = FactoryConsole.Stand(self._folder :: Folder, stand.stand, {
		name = `JetStand_{stand.cityId}`,
		title = words.sign,
		glow = FactoryConsole.Yellow,
		prompt = JetContract.PromptName,
		object = words.name,
		action = `{words.act} ({JetContract.Cost})`,
		reach = JetContract.Reach,
		hasNote = true,
	})
	CollectionService:AddTag(built.model, JetContract.StandTag)
	local gate: Gate = { stand = built, restsUntil = 0, note = "" }
	built.prompt.Triggered:Connect(function(player)
		self:TryBuy(player, stand.cityId)
	end)
	self._gates[stand.cityId] = gate
	return gate
end

function JetService:_syncGates()
	local now = os.clock()
	local standing = {} :: { [string]: boolean }
	for _, stand in self._links.airbaseService:GetStands() do
		local gate = self:_gateOf(stand)
		standing[stand.cityId] = true
		local problem = JetContract.Problem(
			stand.isOpen,
			now >= gate.restsUntil,
			self:_countOut(stand.cityId),
			math.huge
		)
		local note = if not stand.isOpen
			then "STAND IN THE BIG RING FIRST"
			elseif problem then "NEXT ONE SOON"
			else `{JetContract.Cost} POINTS`
		if gate.note ~= note then
			gate.note = note
			for _, label in gate.stand.notes do
				label.Text = note
			end
			gate.stand.prompt.Enabled = problem == nil
			gate.stand.ring.Transparency = if problem then 1 else FactoryConsole.RingClear
		end
	end
	for cityId, gate in self._gates do
		if not standing[cityId] then
			-- The hangar has been smashed, and nothing will fly from here again.
			gate.stand.model:Destroy()
			self._gates[cityId] = nil
		end
	end
end

function JetService:_standOf(cityId: string): any
	for _, stand in self._links.airbaseService:GetStands() do
		if stand.cityId == cityId then
			return stand
		end
	end
	return nil
end

function JetService:TryBuy(player: Player, cityId: string): boolean
	local stand, gate = self:_standOf(cityId), self._gates[cityId]
	local character, humanoid, root = humanoidOf(player)
	if
		self._links.roundService:GetPhase() ~= "Active"
		or not stand
		or not gate
		or not PlayerRole.IsHuman(player)
		or isBusy(player)
		or not character
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not FreeBody.Is(character, root)
		or (root.Position - gate.stand.place).Magnitude > JetContract.Reach + 6
	then
		return false
	end
	local economy = self._links.economyService
	local problem = JetContract.Problem(
		stand.isOpen,
		os.clock() >= gate.restsUntil,
		self:_countOut(cityId),
		economy:GetPoints(player)
	)
	if problem or not economy:TrySpend(player, JetContract.Cost) then
		return false
	end
	self:_launch(player, stand)
	return true
end

function JetService:_launch(player: Player, stand: any)
	local now = os.clock()
	self._serial += 1
	local id = `jet:{stand.cityId}:{self._serial}`
	local berth = self._links.airbaseService:TakeStand(stand.cityId, id)
	local craft = AirWing.New(stand.mapId, berth, stand.frame)
	local model, root = AirKit.Build(craft.shape.kind)
	model.Name = `PilotJet_{self._serial}`
	local seat = Instance.new("VehicleSeat")
	seat.Name = VehicleContract.Authoring.DriverSeatName
	seat.Size = Vector3.new(3, 1, 3)
	seat.CFrame = CFrame.new(SEAT)
	seat.Transparency = 1
	seat.Anchored = true
	seat.CanCollide = false
	seat.CanTouch = false
	seat.CanQuery = false
	seat.CastShadow = false
	seat.HeadsUpDisplay = false
	seat.Parent = model
	AirKit.Put(model, AirWing.Frame(craft))
	model:SetAttribute(UnitContract.VehicleAttribute.Owner, player.UserId)
	model:SetAttribute(ATTRIBUTE.Id, id)
	model:SetAttribute(ATTRIBUTE.FactoryId, `airbase:{stand.cityId}`)
	model:SetAttribute(ATTRIBUTE.OwnerTeam, PlayerRole.Human)
	model:SetAttribute(ATTRIBUTE.Archetype, VehicleContract.Archetype.Jet)
	model:SetAttribute(ATTRIBUTE.State, VehicleContract.State.Advancing)
	model:SetAttribute(ATTRIBUTE.Health, JetContract.Health)
	model:SetAttribute(ATTRIBUTE.MaxHealth, JetContract.Health)
	model:SetAttribute(ATTRIBUTE.AttackSequence, 0)
	model:SetAttribute(ATTRIBUTE.DriverUserId, player.UserId)
	model:SetAttribute(JetContract.KnockAttribute, 0)
	model:SetAttribute(JetContract.SalvoAttribute, 0)
	model.Parent = self._folder
	CollectionService:AddTag(model, VehicleContract.Tag)
	local jet: Jet = {
		id = id,
		cityId = stand.cityId,
		model = model,
		root = root,
		seat = seat,
		pilot = player,
		phase = "Launch",
		since = now,
		boughtAt = now,
		craft = craft,
		base = stand.frame,
		velocity = Vector3.zero,
		health = JetContract.Health,
		hurtAt = -math.huge,
		knocks = 0,
		knockedAt = -math.huge,
		allowance = JetContract.Allow(now),
		sequence = 0,
		heardAt = now,
		resetAt = -math.huge,
		shotAt = -math.huge,
		missileAt = -math.huge,
		salvos = 0,
		shots = 0,
	}
	self._jets[id] = jet
	player:SetAttribute(VehicleContract.PlayerKindAttribute, JetContract.Kind)
	player:SetAttribute(VehicleContract.PlayerAttribute, id)
	local _, humanoid, body = humanoidOf(player)
	if humanoid and body then
		body.CFrame = seat.CFrame + Vector3.new(0, 2, 0)
		seat:Sit(humanoid)
	end
end

-- Out of it ----------------------------------------------------------------------------

-- Whoever is in it is not, from now on. What becomes of either is for the caller to say.
function JetService:_empty(jet: Jet): Model?
	local pilot = jet.pilot
	jet.pilot = nil
	jet.model:SetAttribute(ATTRIBUTE.DriverUserId, 0)
	if not pilot then
		return nil
	end
	self._links.airbaseService:GiveBackStand(jet.cityId, jet.id, jet.health <= 0)
	self._links.onFlown(pilot, os.clock() - jet.boughtAt)
	if pilot:GetAttribute(VehicleContract.PlayerAttribute) == jet.id then
		pilot:SetAttribute(VehicleContract.PlayerAttribute, "")
		pilot:SetAttribute(VehicleContract.PlayerKindAttribute, "")
	end
	local character, humanoid = humanoidOf(pilot)
	local isSeated = humanoid ~= nil and humanoid.SeatPart == jet.seat
	-- Until the weld is gone, moving them moves nothing: they hang on to what stands there.
	local weld = jet.seat:FindFirstChild("SeatWeld")
	if weld then
		weld:Destroy()
	end
	if humanoid and isSeated then
		humanoid.Sit = false
	end
	jet.seat.Disabled = true
	return character
end

-- Whoever was in one that was at `from` comes down under a parachute, up and behind it: clear
-- of its tail, and somewhere it has just flown through itself.
function JetService:_drop(character: Model, from: CFrame, blownOut: boolean)
	local airbases = self._links.airbaseService
	local at = from.Position
	local place = at - from.LookVector * 16 + Vector3.new(0, 12, 0)
	if airbases:Meets(at, place) or self._links.floodService:IsGlassBetween(at, place) then
		place = at
	end
	local kept = WorldPlan.KeepInside(place)
	if (kept - place).Magnitude > 1 then
		-- Out over the edge: at the nearest place on the map, and on top of what stands there.
		place = Vector3.new(kept.X, math.max(kept.Y, airbases:FloorAt(kept.X, kept.Z) + 12), kept.Z)
	end
	task.defer(function()
		local root = character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") and character.Parent then
			root.CFrame = CFrame.new(place)
			root.AssemblyLinearVelocity = Vector3.zero
			SafeDescent.Begin(character, blownOut)
		end
	end)
end

-- The jet goes home. Whoever was in it is dropped behind it, unless they are on their way
-- somewhere else.
function JetService:_leave(jet: Jet, isTaken: boolean?)
	local character = self:_empty(jet)
	if jet.phase == "Flown" then
		jet.craft = AirWing.Adopt(
			WorldPlan.RegionAt(jet.base.Position.X).id,
			jet.craft.berth,
			jet.base,
			jet.model:GetPivot()
		)
	end
	jet.phase = "Home"
	jet.since = os.clock()
	jet.model:SetAttribute(ATTRIBUTE.State, VehicleContract.State.Advancing)
	if character and not isTaken then
		self:_drop(character, jet.model:GetPivot(), false)
	end
end

function JetService:_remove(jet: Jet)
	self:_empty(jet)
	self._jets[jet.id] = nil
	jet.model:Destroy()
end

-- `clear` is where it last was with nothing in its way: what it flew into is no place to be.
function JetService:_wreck(jet: Jet, clear: CFrame)
	local now = os.clock()
	self._jets[jet.id] = nil
	local gate = self._gates[jet.cityId]
	if gate then
		gate.restsUntil = now + JetContract.RestSeconds
	end
	jet.health = 0
	jet.model:SetAttribute(ATTRIBUTE.Health, 0)
	local pilot = jet.pilot
	local character = if pilot then pilot.Character else nil
	if character then
		-- What brought it down goes on to whoever is standing there, and must not have them too.
		SafeDescent.Shield(character)
	end
	self:_empty(jet)
	if character then
		self:_drop(character, clear, true)
	end
	if now - jet.hurtAt < BLAME_SECONDS then
		self._links.onDestroyed(jet.model)
	end
	jet.model:SetAttribute(ATTRIBUTE.State, VehicleContract.State.Defeated)
	CollectionService:RemoveTag(jet.model, VehicleContract.Tag)
	-- Clients bring it down and blow it up; see VehicleCrash.
	for _, part in jet.model:GetChildren() do
		if part:IsA("BasePart") then
			part.CanQuery = false
		end
	end
	task.delay(VehicleContract.WreckSeconds, jet.model.Destroy, jet.model)
end

function JetService:IsFlying(player: Player): boolean
	for _, jet in self._jets do
		if jet.pilot == player then
			return true
		end
	end
	return false
end

-- They are wanted somewhere else, and whoever asks for them takes them there.
function JetService:ReleasePlayer(player: Player)
	for _, jet in self._jets do
		if jet.pilot == player then
			self:_leave(jet, true)
		end
	end
end

-- What its pilot's device says -----------------------------------------------------------

function JetService:_putBack(jet: Jet, now: number)
	if now - jet.resetAt > RESET_SECONDS then
		jet.resetAt = now
		-- Changes even when it is sent back to the same place twice.
		jet.model:SetAttribute(
			VehicleDrive.ResetAttribute,
			jet.model:GetPivot() + Vector3.new(0, (now % 1) * 0.01, 0)
		)
	end
end

-- Whether it has flown into the kaiju's body. With a run-up that is RamService's to deal with.
local function isInKaiju(jet: Jet, at: Vector3): boolean
	local character, root = kaijuNow()
	if not character or not root or jet.model:GetAttribute(RamRules.Attribute.Ready) == true then
		return false
	end
	local offset = at - root.Position
	local radius = JetContract.Touch * KaijuForm.Of(character).scale
	return Vector3.new(offset.X, 0, offset.Z).Magnitude < radius and math.abs(offset.Y) < radius * 2
end

function JetService:_hear(jet: Jet, pose: any, now: number)
	if not MathValidation.IsFiniteCFrame(pose) then
		return
	end
	local claimed = pose :: CFrame
	local before = jet.model:GetPivot()
	local from, to = before.Position, claimed.Position
	local since = math.max(now - jet.heardAt, 1 / 60)
	jet.heardAt = now
	local kept = WorldPlan.KeepInside(to)
	if
		not JetContract.CanBe(jet.allowance, from, to, now)
		or to.Y > JetContract.Ceilings[WorldPlan.RegionAt(to.X).id] + 90
		or (kept - to).Magnitude > JetContract.Outside
	then
		self:_putBack(jet, now)
		return
	end
	local hit = self._links.airbaseService:Meets(from, to)
	if hit or self._links.floodService:IsGlassBetween(from, to) or isInKaiju(jet, to) then
		AirKit.Put(jet.model, claimed - claimed.Position + (hit or to))
		self:_wreck(jet, before)
		return
	end
	-- Two messages that come together say nothing about how fast it is.
	local way = (to - from) / since
	jet.velocity = if way.Magnitude > JetFlight.Top then way.Unit * JetFlight.Top else way
	AirKit.Put(jet.model, CFrame.lookAlong(to, claimed.LookVector, claimed.UpVector))
end

function JetService:_fire(jet: Jet, player: Player, wanted: any, now: number)
	local gun = JetContract.Gun
	if now - jet.shotAt < gun.seconds * 0.8 then
		return
	end
	local direction = MathValidation.NormalizeFiniteDirection(wanted)
	local frame = jet.model:GetPivot()
	if
		not direction
		or frame.LookVector:Dot(direction) < math.cos(math.rad(GUN_DEGREES))
		or not player.Character
	then
		direction = frame.LookVector
	end
	jet.shotAt = now
	jet.shots += 1
	local side = if jet.shots % 2 == 0 then 1 else -1
	local fired = self._links.factoryService:FireBullet({
		id = `{jet.id}:{jet.shots}`,
		sourceId = jet.id,
		source = jet.model,
		pilot = player,
		origin = frame * (gun.muzzle * Vector3.new(side, 1, 1)),
		velocity = (direction :: Vector3) * (gun.speed + jet.velocity.Magnitude),
		life = gun.life,
		damage = gun.damage,
		kaijuShare = gun.kaijuShare,
	})
	if fired then
		jet.model:SetAttribute(ATTRIBUTE.AttackKind, VehicleContract.Attack.HelicopterBullet)
		jet.model:SetAttribute(ATTRIBUTE.AttackSequence, jet.shots)
	end
end

-- Where something it may shoot at is now. The kaiju goes by no id.
function JetService:_follow(target: any): (() -> Vector3?)?
	if target == PlayerRole.Kaiju then
		return function(): Vector3?
			local _, root = kaijuNow()
			return if root then root.Position + CHEST else nil
		end
	elseif type(target) ~= "string" or #target > 128 then
		return nil
	end
	for _, other in self._links.enemyService:GetTargets() do
		if other.id == target and other.team ~= PlayerRole.Human then
			local root = other.rootPart :: BasePart
			return function(): Vector3?
				return if root:IsDescendantOf(workspace) then root.Position else nil
			end
		end
	end
	return nil
end

function JetService:_fireMissiles(jet: Jet, player: Player, target: any, now: number)
	local missile = JetContract.Missile
	if now - jet.missileAt < missile.seconds * 0.95 then
		return
	end
	local follow = self:_follow(target)
	local goal = if follow then follow() else nil
	local frame = jet.model:GetPivot()
	if
		not follow
		or not goal
		or not JetContract.Aim(frame, goal, missile.slack)
		or not self._links.airbaseService:CanSee(frame.Position, goal)
	then
		return
	end
	jet.missileAt = now
	jet.salvos += 1
	jet.model:SetAttribute(JetContract.SalvoAttribute, jet.salvos)
	for _, side in { -1, 1 } do
		jet.shots += 1
		self._links.turretService:LaunchMissile({
			id = `{jet.id}:missile:{jet.shots}`,
			source = jet.model,
			origin = frame * (RACK * Vector3.new(side, 1, 1)),
			direction = (frame.LookVector + frame.RightVector * side * 0.07).Unit,
			goal = goal,
			follow = follow,
			profile = MISSILE,
			ownerTeam = PlayerRole.Human,
			ownerUserId = player.UserId,
			pilot = player,
			speed = jet.velocity.Magnitude + 40,
			topSpeed = missile.speed,
		})
	end
end

function JetService:_onControl(player: Player, payload: any)
	if type(payload) ~= "table" or type(payload.vehicleId) ~= "string" then
		return
	end
	local jet = self._jets[payload.vehicleId]
	local sequence = payload.sequence
	if
		not jet
		or jet.pilot ~= player
		or jet.phase ~= "Flown"
		or self._links.roundService:GetPhase() ~= "Active"
		or not MathValidation.IsFiniteNumber(sequence)
		or sequence % 1 ~= 0
		or sequence <= jet.sequence
		or sequence > jet.sequence + 256
	then
		return
	end
	local now = os.clock()
	local action = payload.action
	jet.sequence = sequence
	if action == ACTION.Exit then
		self:_leave(jet)
	elseif action == ACTION.Input then
		if now - jet.heardAt >= Config.Factories.VehicleControlMinimumIntervalSeconds then
			self:_hear(jet, payload.pose, now)
		end
	elseif action == ACTION.Fire then
		self:_fire(jet, player, payload.aimDirection, now)
	elseif action == ACTION.Missile then
		self:_fireMissiles(jet, player, payload.target, now)
	end
end

-- Every so often -------------------------------------------------------------------------

function JetService:_isManned(jet: Jet): boolean
	local pilot = jet.pilot
	if not pilot or pilot.Parent ~= Players or not PlayerRole.IsHuman(pilot) then
		return false
	end
	local _, humanoid = humanoidOf(pilot)
	return humanoid ~= nil
		and humanoid.Health > 0
		-- It takes a moment to sit down.
		and (
			jet.seat.Occupant == humanoid or (jet.phase == "Launch" and os.clock() - jet.since < 1)
		)
end

function JetService:_fly(jet: Jet, dt: number, now: number)
	if jet.pilot and not self:_isManned(jet) then
		self:_leave(jet)
	end
	if jet.phase == "Flown" then
		if now - jet.heardAt > SILENT_SECONDS then
			self:_leave(jet)
		end
		return
	end
	local craft = jet.craft
	AirWing.Step(craft, {
		base = jet.base,
		target = nil,
		floor = function(x, z)
			return self._links.airbaseService:FloorAt(x, z, craft.position)
		end,
		outlet = nil,
	}, dt)
	if craft.phase == "Inside" then
		self:_remove(jet)
		return
	end
	jet.velocity = craft.forward * craft.shape.speed
	AirKit.Put(jet.model, AirWing.Frame(craft))
	if jet.phase == "Launch" and (craft.phase ~= "Launch" and craft.age >= CLIMB_SECONDS) then
		if jet.pilot then
			jet.phase = "Flown"
			jet.heardAt = now
			jet.allowance = JetContract.Allow(now)
			jet.model:SetAttribute(ATTRIBUTE.State, VehicleContract.State.PlayerControlled)
		else
			self:_leave(jet)
		end
	end
end

function JetService:_step(dt: number)
	local now = os.clock()
	self._gateClock += dt
	if self._gateClock >= GATE_SECONDS then
		self._gateClock = 0
		self:_syncGates()
	end
	for _, jet in table.clone(self._jets) do
		self:_fly(jet, dt, now)
	end
end

-- For EnemyService -----------------------------------------------------------------------

function JetService:GetTargets(): { any }
	local targets = {}
	for id, jet in self._jets do
		table.insert(targets, {
			id = id,
			team = PlayerRole.Human,
			character = jet.model,
			rootPart = jet.root,
			userId = 0,
			flies = true,
			velocity = jet.velocity,
		})
	end
	return targets
end

function JetService:Damage(id: string, amount: number): boolean
	local jet = self._jets[id]
	if not jet or amount <= 0 or amount ~= amount then
		return false
	end
	jet.hurtAt = os.clock()
	jet.health = math.max(0, jet.health - amount)
	jet.model:SetAttribute(ATTRIBUTE.Health, jet.health)
	if jet.health <= 0 then
		self:_wreck(jet, jet.model:GetPivot())
	end
	return true
end

-- Nothing stops one in the air. It is thrown about.
function JetService:Stun(id: string, _seconds: number)
	local jet = self._jets[id]
	if not jet then
		return
	elseif jet.phase == "Flown" then
		local now = os.clock()
		jet.hurtAt = now
		if now - jet.knockedAt < JetFlight.KnockSeconds then
			-- Some things shove several times a second. Once round is enough to be going on with.
			return
		end
		jet.knockedAt = now
		jet.knocks += 1
		jet.model:SetAttribute(JetContract.KnockAttribute, jet.knocks)
	else
		AirWing.Tumble(jet.craft)
	end
end

function JetService:ClearRound()
	for _, jet in table.clone(self._jets) do
		self:_remove(jet)
	end
	for _, gate in self._gates do
		gate.stand.model:Destroy()
	end
	table.clear(self._gates)
end

function JetService:Start()
	local folder = Instance.new("Folder")
	folder.Name = "PilotJets"
	folder.Parent = workspace
	self._folder = folder
	self._links.enemyService:RegisterTargetProvider("PilotJets", self)
	table.insert(
		self._connections,
		self._remote.OnServerEvent:Connect(function(player, payload)
			self:_onControl(player, payload)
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
		RunService.Heartbeat:Connect(function(dt)
			self._clock += dt
			if self._clock < STEP_SECONDS then
				return
			end
			local elapsed = math.min(self._clock, 0.2)
			self._clock = 0
			if self._links.roundService:GetPhase() == "Active" then
				self:_step(elapsed)
			elseif next(self._jets) then
				-- It is over. Nobody is thrown out of anything behind the closing pictures.
				for _, jet in self._jets do
					if jet.pilot then
						self:_leave(jet)
					end
				end
				for _, jet in table.clone(self._jets) do
					self:_fly(jet, elapsed, os.clock())
				end
			end
		end)
	)
end

function JetService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:ClearRound()
end

return JetService
