--!strict

-- Every city has an airbase of its own, and sends its aircraft up at a kaiju that comes too
-- near, once a commander has taken it (AirbaseContract). They can be shot and swatted out of
-- the air, and whoever wants rid of them for good smashes the hangar they come from. How they
-- fly is in AirWing; where the bases are is in WorldPlan.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AirKit = require(script.Parent.Parent.World.AirKit)
local AirWing = require(ReplicatedStorage.Shared.AirWing)
local AirbaseContract = require(ReplicatedStorage.Shared.AirbaseContract)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MissileFlight = require(ReplicatedStorage.Shared.MissileFlight)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local ATTRIBUTE = VehicleContract.Attribute
local STEP_SECONDS = 1 / 20
local LOOK_SECONDS = 0.5
local FLAT = Vector3.new(1, 0, 1)
-- Roofs are looked for from this high up.
local SKY, DROP = 700, 900
-- Where the missiles hang, seen from its middle.
local RACK = Vector3.new(7, -2, -4)
-- Out past the hole in a dome before it turns round.
local OUTLET = Vector3.new(0, 150, 0)
local OUTLET_ROOM = 330
local ABOVE_ALL = Vector3.new(0, 10000, 0)
local NONE_GONE = {} :: { number }
-- The second of the two keeps the kaiju's flying young off them, from as far off as this. The
-- first only turns on one that is right beside it.
local RIVAL_REACH = { 170, 620 }
-- A commander's jet this near the kaiju is one of the pair, too.
local MATE_REACH = 900
-- From the middle of a kaiju to its chest.
local CHEST = Vector3.new(0, 12, 0)

local MISSILE = {
	Id = "JetMissile",
	Effect = "Rocket",
	AttackKind = "Projectile",
	FireIntervalSeconds = 0,
	TargetLockSeconds = 0,
	Range = AirWing.FireFar,
	HumanDamage = 0,
	KaijuDamage = AirWing.MissileDamage,
	UnitDamage = Config.Factories.GunshipMissileUnitDamage,
	ProjectileSpeed = MissileFlight.TopSpeed,
	ProjectileLifetimeSeconds = MissileFlight.LifeSeconds,
	ImpactRadius = Config.Factories.GunshipMissileSplash,
}

type Flyer = {
	id: string,
	model: Model,
	root: BasePart,
	craft: AirWing.Craft,
	health: number,
	missiles: number,
	-- What it has gone after instead of the kaiju, for as long as that is there.
	rival: Rival?,
}
type Rival = { id: string, part: BasePart }
type Base = {
	city: WorldPlan.CityPlan,
	base: WorldPlan.Airbase,
	hangar: Model?,
	-- Whether anything flies from it, and how far a commander is with taking it.
	isOpen: boolean,
	progress: number,
	-- What everyone may know about it.
	news: Configuration,
	-- One place for each of its aircraft, and when that one may go next.
	flyers: { [number]: Flyer },
	-- The ones that stand there until they are sent up. Nothing but something to look at.
	parked: { [number]: Model },
	readyAt: { number },
	-- The places whose aircraft a commander is flying, by the id of the jet. A city has no more
	-- up at a time than it has places, whoever flies them.
	lent: { [number]: string },
	lastUpAt: number,
	isWanted: boolean,
}
type Links = {
	roundService: any,
	enemyService: any,
	turretService: any,
	cityCoreService: any,
	floodService: any,
	onDestroyed: (model: Model) -> (),
	-- A commander has taken one.
	onTaken: (player: Player) -> (),
}

local AirbaseService = {}
AirbaseService.__index = AirbaseService

function AirbaseService.new(links: Links)
	return setmetatable({
		_links = links,
		_bases = {} :: { Base },
		_byId = {} :: { [string]: { base: Base, berth: number, flyer: Flyer } },
		-- The kaiju's young that fly, and the jets with a commander in them, as of the last look.
		_rivals = {} :: { Rival },
		_piloted = {} :: { BasePart },
		_mapId = "",
		_serial = 0,
		_clock = 0,
		_lookClock = 0,
		_params = nil :: RaycastParams?,
		_folder = nil :: Folder?,
		_news = Instance.new("Folder"),
		_connection = nil :: RBXScriptConnection?,
	}, AirbaseService)
end

local function kaijuNow(): BasePart?
	local character = KaijuLocator.Character()
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	return if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then root else nil
end

local function isStanding(structure: Model?): boolean
	return structure ~= nil
		and structure:IsDescendantOf(workspace)
		and structure:GetAttribute(DestructibleContract.Attribute.State) ~= "Collapsed"
end

-- Whether a commander's city is this one.
local function isCommanded(cityId: string): boolean
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) and player:GetAttribute("AssignedCityId") == cityId then
			return true
		end
	end
	return false
end

-- The bases of the map that is in play, found afresh for each round.
function AirbaseService:_open()
	self._mapId = MapRoster.InPlay().id
	table.clear(self._bases)
	local world = workspace:FindFirstChild(Config.Prototype.WorldName)
	local cities = if world then world:FindFirstChild("Cities") else nil
	if not cities then
		return
	end
	local own = AirWing.Shapes[self._mapId]
	if not own or not AirKit.Has(own.kind) then
		return
	end
	for _, city in WorldPlan.CitiesOf(self._mapId) do
		local base = WorldPlan.AirbaseOf(city.cityId)
		local hangar = if base then cities:FindFirstChild(base.hangar) else nil
		if base and hangar and hangar:IsA("Model") then
			local news = Instance.new("Configuration")
			news.Name = city.cityId
			table.insert(self._bases, {
				city = city,
				base = base,
				hangar = hangar,
				isOpen = false,
				progress = 0,
				news = news,
				flyers = {},
				parked = {},
				readyAt = table.create(AirWing.Craft, 0),
				lent = {},
				lastUpAt = -math.huge,
				isWanted = false,
			})
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain, world :: Instance }
	params.IgnoreWater = true
	self._params = params
end

-- Its aircraft may go up from now on, and its guns are the commanders' own.
function AirbaseService:_openBase(base: Base)
	if base.isOpen then
		return
	end
	base.isOpen = true
	base.progress = 1
	self._links.turretService:ManAirbaseGuns(base.city.cityId)
	self:_tell(base)
end

-- A commander of the city stands in the ring in front of the hangar, on their own feet.
function AirbaseService:_takeStep(base: Base, dt: number)
	if base.isOpen or not isStanding(base.hangar) then
		return
	end
	local captors = {} :: { Player }
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			PlayerRole.IsHuman(player)
			and VehicleContract.IsOnFoot(player)
			and player:GetAttribute("AssignedCityId") == base.city.cityId
			and humanoid
			and humanoid.Health > 0
			and root
			and root:IsA("BasePart")
			and AirbaseContract.IsInRing(root.Position - base.base.gate)
		then
			table.insert(captors, player)
		end
	end
	local before = base.progress
	base.progress = AirbaseContract.Take(before, #captors > 0, dt)
	if base.progress >= 1 then
		self:_openBase(base)
		for _, player in captors do
			self._links.onTaken(player)
		end
	elseif base.progress ~= before then
		base.news:SetAttribute(AirbaseContract.Attribute.Progress, base.progress)
	end
end

-- The top of whatever stands here: ground, a roof, or the glass over a city, for something that
-- flies at `from`. Without that it is a city's own, which never goes in under the glass.
function AirbaseService:_floor(x: number, z: number, from: Vector3?): number
	local hit = workspace:Raycast(
		Vector3.new(x, SKY, z),
		Vector3.new(0, -DROP, 0),
		self._params :: RaycastParams
	)
	local top = if hit then hit.Position.Y else 0
	for _, base in self._bases do
		if base.base.region == WorldPlan.Island.id then
			break
		end
		local dome = WorldPlan.DomeOf(base.city)
		local roof = FloodRules.RoofAt(dome, from or dome.center + ABOVE_ALL, x, z, NONE_GONE)
		top = math.max(top, roof or -math.huge)
	end
	return top
end

-- The airbase of the city that makes the last stand, while it lasts. One that was the only
-- city keeps its usual pace (LastStandRules.Guns).
local function isLast(base: Base): boolean
	return LastStandRules.IsAt(base.city.cityId) and not LastStandRules.IsOnlyCity()
end

local function turned(base: Base, seconds: number): number
	return seconds * (if isLast(base) then LastStandRules.AirTimes else 1)
end

-- Which cities want their aircraft up. A kaiju that has not evolved is no danger to a city
-- yet, and one that has gone off to rest is left to it.
function AirbaseService:_look(kaiju: BasePart?)
	local cityCoreService = self._links.cityCoreService
	local stands = {} :: { [string]: boolean }
	for _, core in cityCoreService:GetSnapshots() do
		stands[core.cityId] = core.state ~= "Destroyed"
	end
	local isYoung = cityCoreService:IsKaijuYoung()
	for _, base in self._bases do
		local isWanted = false
		-- Nobody has to come and take what belongs to a city without a commander, or with one
		-- who left, and in the last stand nobody waits for orders.
		if stands[base.city.cityId] and (isLast(base) or not isCommanded(base.city.cityId)) then
			self:_openBase(base)
		end
		if
			kaiju
			and base.isOpen
			and not isYoung
			and stands[base.city.cityId]
			and isStanding(base.hangar)
		then
			local at = kaiju.Position
			local toCity = ((at - base.city.center) * FLAT).Magnitude - base.city.radius * 1.1
			local toBase = ((at - base.base.center) * FLAT).Magnitude
			isWanted = AirWing.IsNear(toCity, toBase)
				or (isLast(base) and toCity <= LastStandRules.AirReach)
		end
		if isLast(base) then
			-- Those that were on the ground when the last stand began hurry as well.
			local latest = os.clock() + turned(base, AirWing.ReplaceSeconds)
			for berth, readyAt in base.readyAt do
				base.readyAt[berth] = math.min(readyAt, latest)
			end
		end
		base.isWanted = isWanted
		self:_tell(base)
		for berth = 1, AirWing.Craft do
			if not isStanding(base.hangar) then
				self:_clearStand(base, berth)
			elseif not base.flyers[berth] and os.clock() >= base.readyAt[berth] then
				self:_park(base, berth)
			end
		end
	end
end

-- Everyone may know which hangars stand, whose they are, and how many of each city's aircraft
-- are up.
function AirbaseService:_tell(base: Base)
	local flying = 0
	for _ in base.flyers do
		flying += 1
	end
	local attribute, news = AirbaseContract.Attribute, base.news
	news:SetAttribute(attribute.Flying, flying)
	news:SetAttribute(attribute.Open, base.isOpen)
	news:SetAttribute(attribute.Progress, base.progress)
	news.Parent = if isStanding(base.hangar) then self._news else nil
end

function AirbaseService:_clearStand(base: Base, berth: number)
	local parked = base.parked[berth]
	if parked then
		base.parked[berth] = nil
		parked:Destroy()
	end
end

function AirbaseService:_park(base: Base, berth: number)
	if base.parked[berth] or base.lent[berth] or not isStanding(base.hangar) then
		return
	end
	local craft = AirWing.New(self._mapId, berth, base.base.frame)
	local model = AirKit.Build(craft.shape.kind)
	model.Name = "Parked"
	model:PivotTo(AirWing.Frame(craft))
	for _, part in model:GetChildren() do
		if part:IsA("BasePart") then
			part.CanQuery = false
		end
	end
	model.Parent = self._folder
	base.parked[berth] = model
end

function AirbaseService:_send(base: Base, berth: number, now: number)
	self:_clearStand(base, berth)
	local craft = AirWing.New(self._mapId, berth, base.base.frame)
	local model, root = AirKit.Build(craft.shape.kind)
	self._serial += 1
	local id = `{base.base.hangar}:{self._serial}`
	model.Name = `Jet_{self._serial}`
	AirKit.Put(model, AirWing.Frame(craft))
	model:SetAttribute(ATTRIBUTE.Id, id)
	model:SetAttribute(ATTRIBUTE.FactoryId, base.base.hangar)
	model:SetAttribute(ATTRIBUTE.OwnerTeam, PlayerRole.Human)
	model:SetAttribute(ATTRIBUTE.Archetype, VehicleContract.Archetype.Jet)
	model:SetAttribute(ATTRIBUTE.State, VehicleContract.State.Advancing)
	model:SetAttribute(ATTRIBUTE.Health, AirWing.Health)
	model:SetAttribute(ATTRIBUTE.MaxHealth, AirWing.Health)
	model:SetAttribute(ATTRIBUTE.DriverUserId, 0)
	model.Parent = self._folder
	CollectionService:AddTag(model, VehicleContract.Tag)
	local flyer: Flyer = {
		id = id,
		model = model,
		root = root,
		craft = craft,
		health = AirWing.Health,
		missiles = 0,
		rival = nil,
	}
	base.flyers[berth] = flyer
	base.lastUpAt = now
	self._byId[id] = { base = base, berth = berth, flyer = flyer }
end

-- Nothing solid and no glass between them.
function AirbaseService:_canSee(from: Vector3, to: Vector3): boolean
	if self._links.floodService:IsGlassBetween(from, to) then
		return false
	end
	local way = to - from
	local hit = workspace:Raycast(from, way, self._params :: RaycastParams)
	return hit == nil or (hit.Position - to).Magnitude < 24
end

function AirbaseService:_fire(flyer: Flyer)
	local craft = flyer.craft
	craft.hasFired = true
	flyer.model:SetAttribute(ATTRIBUTE.State, VehicleContract.State.Engaging)
	local frame = AirWing.Frame(craft)
	local rival = flyer.rival
	local function follow(): Vector3?
		if rival then
			return if rival.part:IsDescendantOf(workspace) then rival.part.Position else nil
		end
		local kaiju = kaijuNow()
		return if kaiju then kaiju.Position + CHEST else nil
	end
	local goal = follow()
	if not goal then
		return
	end
	for _, side in { -1, 1 } do
		flyer.missiles += 1
		local from = frame * (RACK * Vector3.new(side, 1, 1))
		self._links.turretService:LaunchMissile({
			id = `{flyer.id}:{flyer.missiles}`,
			source = flyer.model,
			origin = from,
			direction = (craft.forward + frame.RightVector * side * 0.08).Unit,
			goal = goal,
			follow = follow,
			profile = MISSILE,
			ownerTeam = PlayerRole.Human,
			ownerUserId = 0,
			speed = MissileFlight.TopSpeed,
		})
	end
end

-- What flies for the kaiju and is near enough to one of ours to be worth turning on. It
-- sticks with the one it has.
function AirbaseService:_rivalOf(flyer: Flyer, berth: number): Rival?
	local craft = flyer.craft
	local now = flyer.rival
	if now and now.part:IsDescendantOf(workspace) then
		return now
	elseif craft.phase ~= "Attack" and craft.phase ~= "Climb" then
		return nil
	end
	local best, reach = nil :: Rival?, RIVAL_REACH[berth] or RIVAL_REACH[1]
	for _, rival in self._rivals do
		if rival.part:IsDescendantOf(workspace) then
			local distance = (rival.part.Position - craft.position).Magnitude
			if distance < reach then
				best, reach = rival, distance
			end
		end
	end
	return best
end

function AirbaseService:_lookAround()
	table.clear(self._rivals)
	table.clear(self._piloted)
	if not next(self._byId) then
		return
	end
	for _, target in self._links.enemyService:GetTargets() do
		if not target.flies then
			continue
		elseif target.isYoung and target.team ~= PlayerRole.Human then
			table.insert(self._rivals, { id = target.id, part = target.rootPart })
		elseif
			target.team == PlayerRole.Human
			and target.character:GetAttribute(ATTRIBUTE.Archetype) == VehicleContract.Archetype.Jet
			and (target.character:GetAttribute(ATTRIBUTE.DriverUserId) or 0) ~= 0
		then
			table.insert(self._piloted, target.rootPart)
		end
	end
end

-- Where the other one is that comes at the kaiju with it: of the city's own, or a commander's.
function AirbaseService:_mateOf(base: Base, berth: number, kaiju: Vector3): Vector3?
	local other = base.flyers[3 - berth]
	if other and not other.rival then
		return other.craft.position
	end
	for _, part in self._piloted do
		if part:IsDescendantOf(workspace) and (part.Position - kaiju).Magnitude < MATE_REACH then
			return part.Position
		end
	end
	return nil
end

function AirbaseService:_fly(
	base: Base,
	berth: number,
	flyer: Flyer,
	world: AirWing.World,
	dt: number
)
	local craft = flyer.craft
	AirWing.Step(craft, world, dt)
	if craft.phase == "Inside" then
		base.flyers[berth] = nil
		base.readyAt[berth] = os.clock() + turned(base, AirWing.TurnaroundSeconds)
		self._byId[flyer.id] = nil
		flyer.model:Destroy()
		self:_park(base, berth)
		return
	end
	AirKit.Put(flyer.model, AirWing.Frame(craft))
	local target = world.target
	if target and AirWing.IsLinedUp(craft, target) and self:_canSee(craft.position, target) then
		self:_fire(flyer)
	end
end

function AirbaseService:_step(dt: number, kaiju: BasePart?)
	local now = os.clock()
	self._lookClock += dt
	if self._lookClock >= LOOK_SECONDS then
		self._lookClock = 0
		self:_look(kaiju)
		self:_lookAround()
	end
	local outlet = nil :: Vector3?
	if kaiju and next(self._byId) then
		local city, out = self._links.floodService:HoleBy(kaiju.Position)
		if city and out then
			outlet = city.center + out * (WorldPlan.DomeRadius + OUTLET_ROOM) + OUTLET
		end
	end
	for _, base in self._bases do
		self:_takeStep(base, dt)
		if base.isWanted and now - base.lastUpAt >= AirWing.GapSeconds then
			for berth = 1, AirWing.Craft do
				if
					not base.flyers[berth]
					and not base.lent[berth]
					and now >= base.readyAt[berth]
				then
					self:_send(base, berth, now)
					break
				end
			end
		end
		if next(base.flyers) then
			local at = if kaiju and base.isWanted then kaiju.Position else nil
			local function floor(x: number, z: number): number
				return self:_floor(x, z)
			end
			for berth, flyer in table.clone(base.flyers) do
				-- With a commander up in its place it breaks off and goes home.
				local prey = if base.lent[berth] then nil else at
				local rival = if prey then self:_rivalOf(flyer, berth) else nil
				flyer.rival = rival
				self:_fly(base, berth, flyer, {
					base = base.base.frame,
					target = if rival then rival.part.Position else prey,
					floor = floor,
					outlet = if rival then nil else outlet,
					mate = if prey and not rival then self:_mateOf(base, berth, prey) else nil,
					isFlying = rival ~= nil,
				}, dt)
			end
		end
	end
end

-- For JetService ------------------------------------------------------------------------

-- Every base whose hangar stands: where it is, and whether anything flies from it.
function AirbaseService:GetStands(): { any }
	local stands = {}
	for _, base in self._bases do
		if isStanding(base.hangar) then
			table.insert(stands, {
				cityId = base.city.cityId,
				mapId = self._mapId,
				frame = base.base.frame,
				stand = base.base.stand,
				isOpen = base.isOpen,
			})
		end
	end
	return stands
end

local function baseOf(bases: { Base }, cityId: string): Base?
	for _, base in bases do
		if base.city.cityId == cityId then
			return base
		end
	end
	return nil
end

-- Somebody takes one of the parked ones out, or, with none there, the place of one that is up.
-- Says which place it is. It is theirs until GiveBackStand.
function AirbaseService:TakeStand(cityId: string, jetId: string): number
	local base = baseOf(self._bases, cityId)
	if not base then
		return 1
	end
	local best, most = 1, -1
	for berth = 1, AirWing.Craft do
		local score = if base.lent[berth]
			then 0
			elseif base.parked[berth] then 3
			elseif base.flyers[berth] then 1
			else 2
		if score > most then
			best, most = berth, score
		end
	end
	self:_clearStand(base, best)
	base.lent[best] = jetId
	return best
end

-- They are out of it. The next one stands there after a while, and a longer one if it was lost.
function AirbaseService:GiveBackStand(cityId: string, jetId: string, isLost: boolean)
	local base = baseOf(self._bases, cityId)
	if not base then
		return
	end
	for berth, holder in base.lent do
		if holder == jetId then
			base.lent[berth] = nil
			local wait = if isLost then AirWing.ReplaceSeconds else AirWing.TurnaroundSeconds
			base.readyAt[berth] = math.max(base.readyAt[berth], os.clock() + turned(base, wait))
			return
		end
	end
end

-- The top of whatever stands in a place, for something that flies at `from`.
function AirbaseService:FloorAt(x: number, z: number, from: Vector3?): number
	return self:_floor(x, z, from)
end

function AirbaseService:CanSee(from: Vector3, to: Vector3): boolean
	return self:_canSee(from, to)
end

-- Where something that flies from one place to another hits the ground, a house or the sea.
function AirbaseService:Meets(from: Vector3, to: Vector3): Vector3?
	local params = self._params
	if not params then
		return nil
	end
	local hit = workspace:Raycast(from, to - from, params)
	if hit then
		return hit.Position
	elseif self._mapId == WorldPlan.Island.id and to.Y < WorldPlan.SeaLevel then
		return Vector3.new(to.X, WorldPlan.SeaLevel, to.Z)
	end
	return nil
end

-- For EnemyService ---------------------------------------------------------------------

function AirbaseService:GetTargets(): { any }
	local targets = {}
	for id, up in self._byId do
		local craft = up.flyer.craft
		table.insert(targets, {
			id = id,
			team = PlayerRole.Human,
			character = up.flyer.model,
			rootPart = up.flyer.root,
			userId = 0,
			flies = true,
			velocity = craft.forward * craft.shape.speed,
		})
	end
	return targets
end

function AirbaseService:Damage(id: string, amount: number): boolean
	local up = self._byId[id]
	if not up or amount <= 0 or amount ~= amount then
		return false
	end
	local flyer = up.flyer
	flyer.health = math.max(0, flyer.health - amount)
	flyer.model:SetAttribute(ATTRIBUTE.Health, flyer.health)
	if flyer.health > 0 then
		return true
	end
	self._byId[id] = nil
	up.base.flyers[up.berth] = nil
	up.base.readyAt[up.berth] = os.clock() + turned(up.base, AirWing.ReplaceSeconds)
	self._links.onDestroyed(flyer.model)
	flyer.model:SetAttribute(ATTRIBUTE.State, VehicleContract.State.Defeated)
	CollectionService:RemoveTag(flyer.model, VehicleContract.Tag)
	-- Clients bring it down and blow it up; see VehicleCrash.
	for _, part in flyer.model:GetChildren() do
		if part:IsA("BasePart") then
			part.CanQuery = false
		end
	end
	task.delay(VehicleContract.WreckSeconds, flyer.model.Destroy, flyer.model)
	return true
end

-- Nothing stops one in the air. It is thrown about, and breaks off.
function AirbaseService:Stun(id: string, _seconds: number)
	local up = self._byId[id]
	if up then
		AirWing.Tumble(up.flyer.craft)
	end
end

function AirbaseService:ClearRound()
	table.clear(self._bases)
	table.clear(self._byId)
	self._mapId = ""
	if self._folder then
		self._folder:ClearAllChildren()
	end
	self._news:ClearAllChildren()
end

function AirbaseService:Start()
	local folder = Instance.new("Folder")
	folder.Name = "Airborne"
	folder.Parent = workspace
	self._folder = folder
	self._news.Name = AirbaseContract.FolderName
	self._news.Parent = ReplicatedStorage
	self._links.enemyService:RegisterTargetProvider("AirWing", self)
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock < STEP_SECONDS then
			return
		end
		local elapsed = math.min(self._clock, 0.2)
		self._clock = 0
		local isActive = self._links.roundService:GetPhase() == "Active"
		if isActive and self._mapId == "" then
			self:_open()
		end
		-- Whoever is still up when it is over flies home, behind the closing pictures.
		if isActive or next(self._byId) then
			self:_step(elapsed, if isActive then kaijuNow() else nil)
		end
	end)
end

function AirbaseService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self:ClearRound()
end

return AirbaseService
