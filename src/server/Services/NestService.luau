--!strict

-- The sky nests (NestContract). A kaiju wakes one by standing on it, and razorwings hatch out
-- of it that guard that kaiju (RazorFlight). Commanders put it out by breaking its eggs.
-- Everything that is said about a nest is an attribute on its folder; clients draw the rest.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local NestContract = require(ReplicatedStorage.Shared.NestContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local RazorFlight = require(ReplicatedStorage.Shared.RazorFlight)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WildRules = require(ReplicatedStorage.Shared.WildRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)
local YoungModel = require(script.Parent.Parent.World.YoungModel)

local STEP_SECONDS = 1 / 15
local THINK_SECONDS = 0.45
-- As many bolts as it spits on one pass.
local BOLTS = 5
-- How far over the foot of its egg one hatches.
local HATCH_OVER = 7
-- With nobody to guard it goes round over its nest, this far up.
local NEST_TALL = 16
-- What a commander bumps into: the rim of roots, and the claws round it (SkyNest).
local RIM, RIM_PARTS, RIM_HEIGHT, RIM_THICK = 17.6, 14, 3.6, 5
local CLAW, CLAWS, CLAW_SIZE = 19.4, 7, Vector3.new(11, 3.4, 3.4)
local ATTRIBUTE = NestContract.Attribute
local STATE = NestContract.State

type Egg = { id: string, nest: Nest, index: number, model: Model, health: number }
type Nest = {
	plan: WorldPlan.Nest,
	news: Folder,
	state: NestContract.State,
	progress: number,
	eggs: number,
	-- Which egg the last one came out of, and how many there have been.
	from: number,
	hatched: number,
	-- When the next hatches, or the nest has got over it.
	nextAt: number,
}
type Prey = {
	kind: NestContract.Prey,
	id: string?,
	model: Model,
	part: BasePart,
	velocity: Vector3,
}
type Flyer = {
	id: string,
	nest: Nest,
	model: Model,
	root: Part,
	health: number,
	might: number,
	flight: RazorFlight.Flight,
	prey: Prey?,
	nextThinkAt: number,
	nextBiteAt: number,
	-- Bolts on this pass, and in all.
	bolts: number,
	bites: number,
}

export type Links = {
	roundService: any,
	enemyService: any,
	economyService: any,
	turretService: any,
	airbaseService: any,
	-- How tough what hatches is and how hard it bites, as for the rest of the young.
	getStrength: () -> (number, number),
	onWoken: () -> (),
	-- By whom, if it was a player.
	onBroken: (attacker: Player?) -> (),
}

local NestService = {}
NestService.__index = NestService

function NestService.new(links: Links)
	local folder = Instance.new("Folder")
	folder.Name = NestContract.FolderName
	folder.Parent = ReplicatedStorage
	return setmetatable({
		_links = links,
		_news = folder,
		_nests = {} :: { Nest },
		_eggs = {} :: { [string]: Egg },
		_flyers = {} :: { [string]: Flyer },
		_solids = nil :: Folder?,
		_folder = nil :: Folder?,
		_serial = 0,
		_clock = 0,
		_connection = nil :: RBXScriptConnection?,
	}, NestService)
end

local function set(nest: Nest, name: string, value: any)
	if nest.news:GetAttribute(name) ~= value then
		nest.news:SetAttribute(name, value)
	end
end

local function kaijuNow(): (Model?, BasePart?, number)
	local character = KaijuLocator.Character()
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if character and humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		-- As much of it is over its hips as under them, more or less.
		return character, root, humanoid.HipHeight + root.Size.Y
	end
	return nil, nil, 0
end

function NestService:_tell(nest: Nest, seconds: number?)
	set(nest, ATTRIBUTE.State, nest.state)
	set(nest, ATTRIBUTE.Eggs, nest.eggs)
	set(nest, ATTRIBUTE.Progress, math.floor(nest.progress * 100 + 0.5) / 100)
	if seconds then
		set(nest, ATTRIBUTE.Next, Workspace:GetServerTimeNow() + seconds)
	end
end

function NestService:_nextIn(nest: Nest, seconds: number)
	nest.nextAt = os.clock() + seconds
	self:_tell(nest, seconds)
end

-- The nests of the map called `mapId`, all asleep.
function NestService:Begin(mapId: string)
	self:ClearRound()
	if not PropPieces.Has("SkyNest") then
		-- Nothing to look at, so nothing to find out about either.
		return
	end
	for _, plan in WorldPlan.NestsOf(mapId) do
		local news = Instance.new("Folder")
		news.Name = plan.id
		local nest: Nest = {
			plan = plan,
			news = news,
			state = STATE.Asleep,
			progress = 0,
			eggs = NestContract.AllEggs,
			from = 0,
			hatched = 0,
			nextAt = math.huge,
		}
		self:_tell(nest)
		news:SetAttribute(ATTRIBUTE.Hatched, 0)
		news.Parent = self._news
		table.insert(self._nests, nest)
	end
end

-- Whose it is from now on.
function NestService:_claim(nest: Nest)
	local character = KaijuLocator.Character()
	set(nest, ATTRIBUTE.Kind, KaijuRoster.Of(character).id)
	set(nest, ATTRIBUTE.Growth, KaijuGrowth.Level(character))
end

function NestService:_young(
	mob: BroodContract.Mob,
	at: CFrame
): (string, Model, Part, number, number)
	self._serial += 1
	local id = `{BroodContract.IdPrefix}sky:{self._serial}`
	local toughness, might = self._links.getStrength()
	local health = math.round(mob.health * toughness)
	local character = KaijuLocator.Character()
	local model, root = YoungModel.New({
		id = id,
		mob = mob,
		kindId = KaijuRoster.Of(character).id,
		growth = KaijuGrowth.Level(character),
		health = health,
		at = at,
		parent = self._folder :: Folder,
	})
	return id, model, root, health, might
end

function NestService:_wake(nest: Nest)
	nest.state = STATE.Awake
	nest.progress = 1
	nest.eggs = NestContract.AllEggs
	self:_claim(nest)
	for index = 1, NestContract.EggCount do
		local at = CFrame.new(nest.plan.center + NestContract.EggAt(index))
		local id, model, _, health = self:_young(BroodContract.SkyEgg, at)
		self._eggs[id] = { id = id, nest = nest, index = index, model = model, health = health }
	end
	self:_nextIn(nest, NestContract.FirstSeconds)
	self._links.onWoken()
end

function NestService:_hatch(nest: Nest)
	repeat
		nest.from = nest.from % NestContract.EggCount + 1
	until NestContract.IsWhole(nest.eggs, nest.from)
	self:_claim(nest)
	local at = nest.plan.center + NestContract.EggAt(nest.from) + Vector3.new(0, HATCH_OVER, 0)
	local id, model, root, health, might = self:_young(BroodContract.Razorwing, CFrame.new(at))
	nest.hatched += 1
	local now = os.clock()
	self._flyers[id] = {
		id = id,
		nest = nest,
		model = model,
		root = root,
		health = health,
		might = might,
		flight = RazorFlight.New(at, if nest.hatched % 2 == 0 then 1 else -1),
		prey = nil,
		nextThinkAt = now + RazorFlight.RiseSeconds,
		nextBiteAt = now + RazorFlight.RiseSeconds,
		bolts = 0,
		bites = 0,
	}
	set(nest, ATTRIBUTE.HatchedFrom, nest.from)
	set(nest, ATTRIBUTE.Hatched, nest.hatched)
end

function NestService:_count(nest: Nest): (number, number)
	local own, all = 0, 0
	for _, flyer in self._flyers do
		all += 1
		own += if flyer.nest == nest then 1 else 0
	end
	return own, all
end

function NestService:_tend(nest: Nest, dt: number, now: number, kaiju: BasePart?)
	if nest.state == STATE.Asleep then
		local isThere = kaiju ~= nil
			and WildRules.IsInRing(nest.plan.center, kaiju.Position, NestContract.Radius)
		if not isThere and nest.progress == 0 then
			return
		end
		nest.progress = NestContract.Wake(nest.progress, isThere, dt)
		if nest.progress >= 1 then
			self:_wake(nest)
		else
			self:_tell(nest)
		end
	elseif now < nest.nextAt then
		return
	elseif nest.state == STATE.Broken then
		nest.state = STATE.Asleep
		nest.progress = 0
		nest.eggs = NestContract.AllEggs
		nest.nextAt = math.huge
		self:_tell(nest)
	elseif kaiju then
		local whole = NestContract.CountWhole(nest.eggs)
		if NestContract.MayHatch(whole, self:_count(nest)) then
			self:_hatch(nest)
		end
		self:_nextIn(nest, NestContract.HatchAfter(whole))
	end
end

-- Everything a razorwing could go for.
function NestService:_findPrey(): { Prey }
	local found = {} :: { Prey }
	for _, target in self._links.enemyService:GetTargets() do
		if target.team == PlayerRole.Human then
			table.insert(
				found,
				{
					kind = if target.flies then "Air" else "Unit",
					id = target.id,
					model = target.character,
					part = target.rootPart,
					velocity = target.velocity or Vector3.zero,
				} :: Prey
			)
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		if
			character
			and root
			and root:IsA("BasePart")
			and humanoid
			and humanoid.Health > 0
			and PlayerRole.IsHuman(player)
			and VehicleContract.IsOnFoot(player)
		then
			table.insert(
				found,
				{
					kind = "Human",
					id = nil,
					model = character,
					part = root,
					velocity = root.AssemblyLinearVelocity,
				} :: Prey
			)
		end
	end
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		local part = if turret:IsA("Model") then turret.PrimaryPart else nil
		local id = turret:GetAttribute(TurretContract.Attribute.Id)
		if
			part
			and type(id) == "string"
			and turret:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human
			and (tonumber(turret:GetAttribute(TurretContract.Attribute.Health)) or 0) > 0
		then
			table.insert(
				found,
				{
					kind = "Turret",
					id = id,
					model = turret :: Model,
					part = part,
					velocity = Vector3.zero,
				} :: Prey
			)
		end
	end
	return found
end

function NestService:_choose(flyer: Flyer, preys: { Prey }, home: Vector3): Prey?
	local best: Prey?, bestScore = nil, math.huge
	local at = flyer.flight.craft.position
	local current = flyer.prey
	for _, prey in preys do
		local position = prey.part.Position
		local isShared = false
		for _, other in self._flyers do
			if other ~= flyer and other.prey and other.prey.model == prey.model then
				isShared = true
			end
		end
		local score = NestContract.Score(
			prey.kind,
			(position - home).Magnitude,
			(position - at).Magnitude,
			current ~= nil and current.model == prey.model,
			isShared
		)
		if score and score < bestScore and self._links.airbaseService:CanSee(at, position) then
			best, bestScore = prey, score
		end
	end
	return best
end

function NestService:_spit(flyer: Flyer, prey: Prey, now: number)
	local bite, might = BroodContract.Razorwing.bite, flyer.might
	local from = flyer.flight.craft.position
	flyer.nextBiteAt = now + BroodContract.Razorwing.biteSeconds
	flyer.bolts += 1
	flyer.bites += 1
	flyer.model:SetAttribute(BroodContract.ZapAttribute, prey.part.Position)
	flyer.model:SetAttribute(BroodContract.BiteAttribute, flyer.bites)
	if prey.kind == "Human" then
		local humanoid = prey.model:FindFirstChildOfClass("Humanoid")
		if humanoid then
			prey.model:SetAttribute(RampageRules.StruckAttribute, Workspace:GetServerTimeNow())
			humanoid:TakeDamage(bite.human * might)
		end
	elseif prey.kind == "Turret" then
		self._links.turretService:Damage(prey.id, bite.turret * might)
	else
		local amount = if prey.kind == "Air" then bite.gunship or bite.unit else bite.unit
		self._links.enemyService:Damage(prey.id, amount * might, nil, from)
	end
	if flyer.bolts >= BOLTS then
		flyer.bolts = 0
		RazorFlight.PullAway(flyer.flight)
	end
end

function NestService:_fly(flyer: Flyer, world: RazorFlight.World, dt: number, now: number)
	local prey = flyer.prey
	local part = if prey and prey.part:IsDescendantOf(Workspace) then prey.part else nil
	world.target = if part then part.Position else nil
	world.velocity = if prey then prey.velocity else nil
	local flight = flyer.flight
	RazorFlight.Step(flight, world, dt)
	flyer.root.CFrame = RazorFlight.Frame(flight)
	if
		prey
		and part
		and now >= flyer.nextBiteAt
		and RazorFlight.CanStrike(flight, part.Position)
		and self._links.airbaseService:CanSee(flight.craft.position, part.Position)
	then
		self:_spit(flyer, prey, now)
	elseif flight.phase ~= "Attack" then
		flyer.bolts = 0
	end
end

function NestService:_step(dt: number, isActive: boolean)
	local now = os.clock()
	local _, kaiju, tall = kaijuNow()
	if isActive then
		for _, nest in self._nests do
			self:_tend(nest, dt, now, kaiju)
		end
	end
	if next(self._flyers) == nil then
		return
	end
	local preys: { Prey }? = nil
	local function floor(x: number, z: number): number
		return self._links.airbaseService:FloorAt(x, z)
	end
	for _, flyer in table.clone(self._flyers) do
		local home = if kaiju then kaiju.Position else flyer.nest.plan.center
		if not kaiju or not isActive then
			flyer.prey = nil
		elseif now >= flyer.nextThinkAt then
			flyer.nextThinkAt = now + THINK_SECONDS
			local all = preys or self:_findPrey()
			preys = all
			flyer.prey = self:_choose(flyer, all, home)
		end
		self:_fly(
			flyer,
			{ home = home, tall = if kaiju then tall else NEST_TALL, floor = floor },
			dt,
			now
		)
	end
end

-- For the computer's kaiju: the nearest that it could wake, and how far off that is.
function NestService:Nearest(from: Vector3): (WorldPlan.Nest?, number)
	local nearest: WorldPlan.Nest?, shortest = nil, math.huge
	for _, nest in self._nests do
		local away = ((nest.plan.center - from) * Vector3.new(1, 0, 1)).Magnitude
		if nest.state == STATE.Asleep and away < shortest then
			nearest, shortest = nest.plan, away
		end
	end
	return nearest, shortest
end

-- For EnemyService ---------------------------------------------------------------------

function NestService:GetTargets(): { any }
	local targets = {}
	for id, flyer in self._flyers do
		local craft = flyer.flight.craft
		table.insert(targets, {
			id = id,
			team = PlayerRole.Kaiju,
			character = flyer.model,
			rootPart = flyer.root,
			userId = 0,
			isYoung = true,
			flies = true,
			velocity = craft.forward * craft.shape.speed,
		})
	end
	for id, egg in self._eggs do
		table.insert(targets, {
			id = id,
			team = PlayerRole.Kaiju,
			character = egg.model,
			rootPart = egg.model.PrimaryPart,
			userId = 0,
			isYoung = true,
			flies = false,
			velocity = Vector3.zero,
		})
	end
	return targets
end

function NestService:_break(egg: Egg, attacker: Player?)
	self._eggs[egg.id] = nil
	YoungModel.Remove(egg.model, "Defeated")
	local nest = egg.nest
	nest.eggs = NestContract.Without(nest.eggs, egg.index)
	if nest.eggs > 0 then
		self:_tell(nest)
		return
	end
	nest.state = STATE.Broken
	nest.progress = 0
	self:_nextIn(nest, NestContract.RestSeconds)
	self._links.economyService:AwardPoints(attacker, NestContract.BreakPoints)
	self._links.onBroken(attacker)
end

function NestService:Damage(id: string, amount: number, attacker: Player?): boolean
	local young: any = self._flyers[id] or self._eggs[id]
	if not young or amount <= 0 or amount ~= amount then
		return false
	end
	young.health = math.max(0, young.health - amount)
	young.model:SetAttribute(EnemyContract.Attribute.Health, young.health)
	if young.health > 0 then
		return true
	end
	local isEgg = self._eggs[id] ~= nil
	local mob = if isEgg then BroodContract.SkyEgg else BroodContract.Razorwing
	self._links.economyService:AwardPoints(attacker, mob.points * RoundTwist.PackPointTimes())
	if isEgg then
		self:_break(young, attacker)
	else
		self._flyers[id] = nil
		YoungModel.Remove(young.model, "Defeated")
	end
	return true
end

function NestService:Stun(id: string, _seconds: number)
	local flyer = self._flyers[id]
	if flyer then
		RazorFlight.Tumble(flyer.flight)
	end
end

-- What a commander can bump into. A kaiju walks over it.
function NestService:_build()
	local solids = Instance.new("Folder")
	solids.Name = "NestSolids"
	local function solid(name: string, size: Vector3, frame: CFrame)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = frame
		part.Anchored = true
		part.CanTouch = false
		part.Transparency = 1
		part.Material = Enum.Material.Rock
		part.CastShadow = false
		part.CollisionGroup = PlayerRole.CollisionGroup.HumanScaleGeometry
		part.Parent = solids
	end
	local wide = 2 * RIM * math.tan(math.pi / RIM_PARTS) + 1
	for _, nest in WorldPlan.Nests do
		local middle = CFrame.new(nest.center)
		for index = 1, RIM_PARTS do
			solid(
				nest.id,
				Vector3.new(wide, RIM_HEIGHT, RIM_THICK),
				middle
					* CFrame.Angles(0, index / RIM_PARTS * math.pi * 2, 0)
					* CFrame.new(0, RIM_HEIGHT / 2 - 0.4, -RIM)
			)
		end
		for index = 1, CLAWS do
			-- As in the model: the first half a step round from straight ahead.
			local angle = (index - 0.5) / CLAWS * math.pi * 2
			solid(
				nest.id,
				CLAW_SIZE,
				middle
					* CFrame.Angles(0, -angle, 0)
					* CFrame.new(0, CLAW_SIZE.X / 2, -CLAW)
					* CFrame.Angles(0, 0, math.pi / 2)
			)
		end
	end
	solids.Parent = Workspace
	self._solids = solids
end

function NestService:ClearRound()
	table.clear(self._nests)
	table.clear(self._eggs)
	table.clear(self._flyers)
	self._news:ClearAllChildren()
	if self._folder then
		self._folder:ClearAllChildren()
	end
end

function NestService:Start()
	self:_build()
	local folder = Instance.new("Folder")
	folder.Name = "SkyBrood"
	folder.Parent = Workspace
	self._folder = folder
	self._links.enemyService:RegisterTargetProvider("SkyNests", self)
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock < STEP_SECONDS or #self._nests == 0 then
			return
		end
		local elapsed = math.min(self._clock, 0.2)
		self._clock = 0
		self:_step(elapsed, self._links.roundService:GetPhase() == "Active")
	end)
end

function NestService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self._links.enemyService:UnregisterTargetProvider("SkyNests")
	self:ClearRound()
	if self._solids then
		self._solids:Destroy()
		self._solids = nil
	end
	self._news:Destroy()
end

return NestService
