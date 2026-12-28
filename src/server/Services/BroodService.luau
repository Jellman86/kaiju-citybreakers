--!strict

-- The kaiju's hatchlings. The server moves one plain part for each and decides
-- what it bites; clients draw the creature over it. They go for whatever is
-- nearest that belongs to a commander, and for the city's core when nothing is.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local CoverContract = require(ReplicatedStorage.Shared.CoverContract)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EarlyRaid = require(ReplicatedStorage.Shared.EarlyRaid)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuGrowth = require(ReplicatedStorage.Shared.KaijuGrowth)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local Launch = require(script.Parent.Parent.World.Launch)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RampageRules = require(ReplicatedStorage.Shared.RampageRules)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local RoadNavigator = require(script.Parent.Parent.World.RoadNavigator)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WildRules = require(ReplicatedStorage.Shared.WildRules)

local HORIZONTAL = Vector3.new(1, 0, 1)
local STEP_SECONDS = 1 / 12
local THINK_SECONDS = 0.6
-- Further than this it follows the roads; nearer, it runs straight at its target.
local ROAD_DISTANCE = 130
-- With a building between them it only cuts the last corner, for this long.
local HEMMED_DISTANCE, BY_ROAD_SECONDS = 36, 5
local WAYPOINT_REACHED = 14
local TURN_RATE = math.rad(420)
local SPACING = 7
local STEEPEST_STEP = 9
local BLOCKED_SECONDS = 4
-- A commander this far above it is out of reach, on a roof or in the air.
local OUT_OF_REACH = 14
-- How far above or below its parent's feet one may come up.
local SPOT_STEP = 30
local TRICK = BroodContract.Trick

type Prey = {
	kind: "Turret" | "Unit" | "Human" | "Core" | "Structure",
	id: string?,
	model: Model,
	part: BasePart,
	radius: number,
	isGunship: boolean?,
	-- Whether a commander is in it.
	isCrewed: boolean?,
}

type Hatchling = {
	id: string,
	mob: BroodContract.Mob,
	model: Model,
	root: Part,
	health: number,
	-- How hard this one bites, for the round it was called in.
	might: number,
	-- The giant (BroodContract.Alpha). It takes up nobody's place and never tires.
	isAlpha: boolean,
	caller: Player?,
	-- Whoever it has come for (Raid): it goes for them and what is beside them.
	raids: Player?,
	-- One of the few that somebody new meets first (BroodContract.Greeter).
	isGreeter: boolean,
	bornAt: number,
	nextThinkAt: number,
	nextBiteAt: number,
	nextBlinkAt: number,
	bites: number,
	prey: Prey?,
	route: { Vector3 },
	routeIndex: number,
	routeGoal: Vector3?,
	-- Over the last step, for whoever is aiming at it.
	velocity: Vector3,
	blockedSince: number?,
	-- Until when it keeps to the streets, however near its prey is.
	byRoadUntil: number,
	-- Its parent has roared, and until then it runs faster.
	hurriesUntil: number,
	side: number,
}

-- What each stud between a raider's prey and the commander it came for adds to how far off
-- that prey seems.
local RAID_PULL = 2

-- What flies and shoots. A scout drone does neither one's young any harm.
-- None of them is as fast as a jet.
local function isCatchable(vehicle: Instance): boolean
	return vehicle:GetAttribute(VehicleContract.Attribute.Archetype)
		~= VehicleContract.Archetype.Jet
end

local function isGunship(vehicle: Instance): boolean
	return vehicle:GetAttribute(UnitContract.VehicleAttribute.Unit) == UnitContract.Units.Gunship.id
end

local function paceOf(record: Hatchling, now: number): number
	return record.mob.speed * (if now < record.hurriesUntil then RoarRules.PackPace else 1)
end

local BroodService = {}
BroodService.__index = BroodService

function BroodService.new(
	roundService: any,
	enemyService: any,
	economyService: any,
	turretService: any,
	destructionService: any
)
	local self = setmetatable({}, BroodService)
	self._roundService = roundService
	self._enemyService = enemyService
	self._economyService = economyService
	self._turretService = turretService
	self._destructionService = destructionService
	self._brood = {} :: { [string]: Hatchling }
	-- Who hurt the kaiju, and until when its young hold it against them.
	self._revenge = {} :: { [Model]: number }
	-- When each commander was last tossed into the air by one of them.
	self._tossedAt = {} :: { [Player]: number }
	-- When each gun and vehicle may be stunned again.
	self._stunnableAt = {} :: { [Model]: number }
	self._sequence = 0
	self._lastCallAt = -math.huge
	self._folder = nil :: Folder?
	self._isStepping = false
	self._connection = nil :: RBXScriptConnection?
	self._accumulator = 0
	self._isBiting = false
	self._random = Random.new()
	self._getCores = function(): { Model }
		return {}
	end
	self._getStrength = function(): (number, number)
		return 1, 1
	end
	return self
end

-- The giant is not one of the pack that there is only so much room for.
function BroodService:GetAliveCount(): number
	local count = 0
	for _, record in self._brood do
		count += if record.isAlpha then 0 else 1
	end
	return count
end

function BroodService:_hasAlpha(): boolean
	for _, record in self._brood do
		if record.isAlpha then
			return true
		end
	end
	return false
end

function BroodService:_publishCount()
	local alive = self:GetAliveCount()
	local hasAlpha = self:_hasAlpha()
	for _, player in Players:GetPlayers() do
		local isKaiju = PlayerRole.IsKaiju(player)
		local shown = if isKaiju then alive else 0
		local alpha = if isKaiju and hasAlpha then true else nil
		if player:GetAttribute(BroodContract.PlayerAttribute.Alpha) ~= alpha then
			player:SetAttribute(BroodContract.PlayerAttribute.Alpha, alpha)
		end
		if player:GetAttribute(BroodContract.PlayerAttribute.Alive) ~= shown then
			player:SetAttribute(BroodContract.PlayerAttribute.Alive, shown)
		end
	end
end

local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Exclude
groundParams.IgnoreWater = false

local aheadParams = RaycastParams.new()
aheadParams.FilterType = Enum.RaycastFilterType.Exclude
aheadParams.IgnoreWater = true

-- What the rays of the pack go through: the pack and the kaiju. Set once for a whole step
-- and not for every ray in it.
function BroodService:_lookPast()
	local filter = {} :: { Instance }
	if self._folder then
		table.insert(filter, self._folder)
	end
	local kaiju = KaijuLocator.Character()
	if kaiju then
		table.insert(filter, kaiju)
	end
	groundParams.FilterDescendantsInstances = filter
	aheadParams.FilterDescendantsInstances = filter
end

function BroodService:_ground(position: Vector3): Vector3?
	if not self._isStepping then
		self:_lookPast()
	end
	local hit =
		Workspace:Raycast(position + Vector3.new(0, 16, 0), Vector3.new(0, -120, 0), groundParams)
	return if hit and hit.Material ~= Enum.Material.Water then hit.Position else nil
end

-- Calls a clutch up round the kaiju. Returns why not, or nil.
function BroodService:Call(player: Player?): string?
	local kaiju = KaijuLocator.Character()
	local root = kaiju and kaiju:FindFirstChild("HumanoidRootPart")
	if not kaiju or not root or not root:IsA("BasePart") then
		return "invalid_character"
	end
	local now = os.clock()
	if now - self._lastCallAt < BroodContract.CooldownSeconds - 0.25 then
		return "cooldown"
	end
	local leads = KaijuGrowth.Has(kaiju, KaijuGrowth.Leader) or RoundTwist.Gives(KaijuGrowth.Leader)
	local problem =
		BroodContract.Problem(self._economyService:GetBroodEnergy(), self:GetAliveCount(), leads)
	if problem then
		return problem
	end
	local kindId = KaijuRoster.Of(kaiju).id
	local pack = BroodContract.Pack(kindId, KaijuGrowth.Level(kaiju), leads)
	local room = RoundTwist.MostYoung() - self:GetAliveCount()
	local spots = self:_spotsRound(root, math.min(#pack, room))
	if #spots == 0 then
		return "no_room"
	end
	if not self._economyService:TrySpendBrood(BroodContract.Cost) then
		return "NEED MORE"
	end
	self._lastCallAt = now
	for index, spot in spots do
		self:_hatch(player, spot, kindId, pack[index], now)
	end
	self:_publishCount()
	return nil
end

-- A pack that costs nothing, from a wild place, one step further grown than its own
-- would be. Whatever is already about
-- does not stand in its way, up to a point.
function BroodService:Gift(player: Player?)
	local kaiju = KaijuLocator.Character()
	local root = kaiju and kaiju:FindFirstChild("HumanoidRootPart")
	if not kaiju or not root or not root:IsA("BasePart") then
		return
	end
	local kindId = KaijuRoster.Of(kaiju).id
	local pack = BroodContract.Pack(kindId, KaijuGrowth.Level(kaiju) + 1)
	local room = WildRules.GiftMaximumAlive - self:GetAliveCount()
	for index, spot in self:_spotsRound(root, #pack) do
		if index <= room then
			self:_hatch(player, spot, kindId, pack[index], os.clock())
		end
	end
	self:_publishCount()
end

-- A few that have come on ahead of their parent, which may be at the other end of the
-- island (EarlyRaid). Says how many found somewhere to come up, and whether there were as
-- many about as there may be already. A greeting is of the smallest there are.
function BroodService:Raid(
	places: { Vector3 },
	player: Player,
	isGreeting: boolean?
): (number, boolean)
	local kaiju = KaijuLocator.Character()
	if not kaiju then
		return 0, false
	end
	local kindId = KaijuRoster.Of(kaiju).id
	local pack = if isGreeting
		then { BroodContract.Greeter(kindId) }
		else BroodContract.Pack(kindId, KaijuGrowth.Level(kaiju))
	local hatched = 0
	for index, place in places do
		local ground = self:_ground(place)
		if self:GetAliveCount() >= EarlyRaid.MaximumAlive then
			self:_publishCount()
			return hatched, true
		elseif ground then
			local mob = pack[(self._sequence + index) % #pack + 1]
			local record = self:_hatch(nil, ground, kindId, mob, os.clock())
			record.raids = player
			record.isGreeter = isGreeting == true
			hatched += 1
		end
	end
	self:_publishCount()
	return hatched, false
end

-- One giant, for whoever was first to a treasure.
function BroodService:GiveAlpha(player: Player?)
	local kaiju = KaijuLocator.Character()
	local root = kaiju and kaiju:FindFirstChild("HumanoidRootPart")
	if not kaiju or not root or not root:IsA("BasePart") then
		return
	end
	local kindId = KaijuRoster.Of(kaiju).id
	local spot = self:_spotsRound(root, 3)[1]
	if spot then
		self:_hatch(player, spot, kindId, BroodContract.Alpha(kindId), os.clock(), true)
		self:_publishCount()
	end
end

-- Up to `count` places on the ground round the kaiju, clear of its feet however big it is.
function BroodService:_spotsRound(root: BasePart, count: number): { Vector3 }
	local spots = {} :: { Vector3 }
	local kaiju = root.Parent :: Model
	local humanoid = kaiju:FindFirstChildOfClass("Humanoid")
	local feet = root.Position.Y - root.Size.Y / 2 - (if humanoid then humanoid.HipHeight else 0)
	local scale = KaijuForm.Of(kaiju).scale
	for index = 1, count do
		local angle = (index - 0.5) / count * math.pi * 2
		for _, distance in { 22, 34, 14 } do
			local at = root.Position
				+ Vector3.new(math.cos(angle), 0, math.sin(angle)) * distance * scale
			local ground = self:_ground(at)
			-- Not on top of a tower the kaiju happens to be standing beside.
			if ground and math.abs(ground.Y - feet) < SPOT_STEP then
				table.insert(spots, ground)
				break
			end
		end
	end
	return spots
end

function BroodService:_hatch(
	player: Player?,
	position: Vector3,
	kindId: string,
	mob: BroodContract.Mob,
	now: number,
	isAlpha: boolean?
): Hatchling
	local folder = self._folder
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = BroodContract.FolderName
		folder.Parent = Workspace
		self._folder = folder
	end
	self._sequence += 1
	local id = `{BroodContract.IdPrefix}{self._sequence}`
	local toughness, might = self._getStrength()
	local health = math.round(mob.health * toughness)
	local model = Instance.new("Model")
	model.Name = mob.name
	local root = Instance.new("Part")
	root.Name = "Body"
	local growth = if isAlpha
		then BroodContract.AlphaGrowth
		else KaijuGrowth.Level(KaijuLocator.Character())
	local size = mob.size * (1 + BroodContract.SizePerGrowth * growth)
	root.Size = size
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanTouch = false
	root.CastShadow = false
	root.CollisionGroup = DestructibleContract.DamageHitboxCollisionGroup
	root.CFrame = CFrame.new(position + Vector3.new(0, size.Y / 2, 0))
		* CFrame.Angles(0, self._random:NextNumber(0, math.pi * 2), 0)
	root.Parent = model
	model.PrimaryPart = root
	model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	model:SetAttribute(EnemyContract.Attribute.Id, id)
	model:SetAttribute(EnemyContract.Attribute.Health, health)
	model:SetAttribute(EnemyContract.Attribute.MaxHealth, health)
	model:SetAttribute(BroodContract.MobAttribute, mob.id)
	model:SetAttribute(KaijuRoster.CharacterAttribute, kindId)
	model:SetAttribute(BroodContract.BiteAttribute, 0)
	model:SetAttribute(BroodContract.GrowthAttribute, growth)
	if isAlpha then
		model:SetAttribute(BroodContract.AlphaAttribute, true)
	end
	CollectionService:AddTag(model, BroodContract.Tag)
	model.Parent = folder
	local record: Hatchling = {
		id = id,
		mob = mob,
		model = model,
		root = root,
		health = health,
		might = might,
		isAlpha = isAlpha == true,
		caller = player,
		raids = nil,
		isGreeter = false,
		bornAt = now,
		-- They climb out of the ground before they run.
		nextThinkAt = now + 0.9 + self._random:NextNumber(0, 0.4),
		nextBiteAt = now + 1.4,
		nextBlinkAt = now + 2.5 + self._random:NextNumber(0, 2),
		bites = 0,
		prey = nil,
		route = {},
		routeIndex = 1,
		routeGoal = nil,
		velocity = Vector3.zero,
		blockedSince = nil,
		byRoadUntil = 0,
		hurriesUntil = 0,
		side = if self._sequence % 2 == 0 then 1 else -1,
	}
	self._brood[id] = record
	return record
end

function BroodService:_remove(record: Hatchling, how: "Defeated" | "Burst" | "Gone")
	if self._brood[record.id] ~= record then
		return
	end
	self._brood[record.id] = nil
	CollectionService:RemoveTag(record.model, BroodContract.Tag)
	record.model:SetAttribute(BroodContract.StateAttribute, how)
	record.root.CanQuery = false
	-- Long enough for clients to see why it went.
	task.delay(1, record.model.Destroy, record.model)
	self:_publishCount()
end

function BroodService:GetTargets(): { any }
	local targets = {}
	for _, record in self._brood do
		table.insert(targets, {
			id = record.id,
			team = PlayerRole.Kaiju,
			character = record.model,
			rootPart = record.root,
			userId = 0,
			isYoung = true,
			flies = record.mob.move == "Fly",
			velocity = record.velocity,
		})
	end
	return targets
end

function BroodService:Damage(id: string, amount: number, attacker: Player?): boolean
	local record = self._brood[id]
	if not record then
		return false
	end
	record.health -= amount
	record.model:SetAttribute(EnemyContract.Attribute.Health, math.max(0, record.health))
	if record.health <= 0 then
		self._economyService:AwardPoints(attacker, record.mob.points * RoundTwist.PackPointTimes())
		self:_remove(record, "Defeated")
		self:_scatterPieces(record)
	end
	return true
end

-- One that breaks up leaves three small ones where it was.
function BroodService:_scatterPieces(record: Hatchling)
	local pieces = record.mob.pieces
	if not pieces then
		return
	end
	local kindId = record.model:GetAttribute(KaijuRoster.CharacterAttribute)
	local room = WildRules.GiftMaximumAlive - self:GetAliveCount()
	for index = 1, math.min(TRICK.SplitCount, room) do
		local angle = index / TRICK.SplitCount * math.pi * 2 + self._random:NextNumber(0, 1)
		local at = record.root.Position + Vector3.new(math.cos(angle), 0, math.sin(angle)) * 7
		local ground = self:_ground(at)
		if ground then
			self:_hatch(record.caller, ground, kindId, BroodContract.GetMob(pieces), os.clock())
		end
	end
	self:_publishCount()
end

local function isStanding(structure: Instance): boolean
	return structure:GetAttribute(DestructibleContract.Attribute.State) ~= "Collapsed"
end

function BroodService:_isPreyAlive(prey: Prey): boolean
	if not prey.model:IsDescendantOf(Workspace) then
		return false
	end
	if prey.kind == "Turret" then
		return prey.model:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human
			and (tonumber(prey.model:GetAttribute(TurretContract.Attribute.Health)) or 0) > 0
	elseif prey.kind == "Unit" then
		return (tonumber(prey.model:GetAttribute(VehicleContract.Attribute.Health)) or 0) > 0
	elseif prey.kind == "Human" then
		local humanoid = prey.model:FindFirstChildOfClass("Humanoid")
		return humanoid ~= nil and humanoid.Health > 0
	end
	return isStanding(prey.model)
end

-- Something of the commanders' has just hurt the kaiju: its young go for it.
function BroodService:Provoke(model: Model?)
	if model and next(self._brood) ~= nil then
		self._revenge[model] = os.clock() + BroodContract.RevengeSeconds
	end
end

-- Every one of them near its parent runs faster for a moment.
function BroodService:Hurry(from: Vector3, reach: number, seconds: number)
	local till = os.clock() + seconds
	for _, record in self._brood do
		if RoarRules.IsInReach(from, record.root.Position, reach) then
			record.hurriesUntil = till
		end
	end
end

-- The nearest thing worth biting. Commanders and their guns count as nearer than
-- they are, so a clutch gives somebody something to do.
function BroodService:_choosePrey(record: Hatchling): Prey?
	local origin = record.root.Position
	local mob = record.mob
	local flies = mob.move == "Fly"
	local best: Prey? = nil
	local bestScore = math.huge
	local company = {} :: { [Model]: number }
	for _, other in self._brood do
		if other ~= record and other.prey then
			local model = other.prey.model
			company[model] = (company[model] or 0) + 1
		end
	end
	local now = os.clock()
	local caller = record.caller
	local order = if caller then caller:GetAttribute(BroodContract.OrderAttribute) else nil
	local hunts = order == BroodContract.Order.Commanders
	local raided = record.raids and record.raids.Character
	local centre = if raided then raided:GetPivot().Position else nil
	-- A greeter is there to be shot by somebody on foot, and leaves everything else alone
	-- for as long as there is somebody.
	local isMeeting = record.isGreeter
		and record.raids ~= nil
		and VehicleContract.IsOnFoot(record.raids)
	local function consider(prey: Prey, furthest: number)
		if isMeeting and prey.model ~= raided then
			return
		end
		local offset = (prey.part.Position - origin) * HORIZONTAL
		local distance = offset.Magnitude
		local hurtParent = now < (self._revenge[prey.model] or 0)
		if
			distance > (if hurtParent then BroodContract.SightRange * 2 else furthest)
			or not self:_isPreyAlive(prey)
		then
			return
		end
		if centre then
			distance += ((prey.part.Position - centre) * HORIZONTAL).Magnitude * RAID_PULL
		end
		local current = record.prey
		local score = BroodContract.PreyScore(
			distance,
			(
				mob.taste[if prey.isGunship then "Gunship" else prey.kind]
				or mob.taste[prey.kind]
				or 1
			) * BroodContract.Pull(order, prey.kind, prey.isCrewed),
			current ~= nil and current.model == prey.model,
			-- There is room for all of them round a core.
			if prey.kind == "Core" then 0 else company[prey.model] or 0,
			hurtParent
		)
		if score < bestScore then
			best, bestScore = prey, score
		end
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			character
			and root
			and root:IsA("BasePart")
			and PlayerRole.IsHuman(player)
			and VehicleContract.IsOnFoot(player)
			and (flies or math.abs(root.Position.Y - origin.Y) < OUT_OF_REACH)
		then
			consider(
				{ kind = "Human", model = character, part = root, radius = 2 },
				-- A raider never loses sight of them, or it would turn back at each corner.
				if hunts or player == record.raids
					then BroodContract.HuntRange
					else BroodContract.SightRange * 0.6
			)
		end
	end
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		local part = if turret:IsA("Model") then turret.PrimaryPart else nil
		local id = turret:GetAttribute(TurretContract.Attribute.Id)
		if part and type(id) == "string" then
			-- Guns on rooftops are the kaiju's business.
			if flies or math.abs(turret:GetPivot().Position.Y - origin.Y) < 30 then
				consider(
					{ kind = "Turret", id = id, model = turret, part = part, radius = 9 },
					BroodContract.SightRange
				)
			end
		end
	end
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		local part = if vehicle:IsA("Model") then vehicle.PrimaryPart else nil
		local id = vehicle:GetAttribute(VehicleContract.Attribute.Id)
		if
			part
			and type(id) == "string"
			and vehicle:GetAttribute(VehicleContract.Attribute.OwnerTeam) == PlayerRole.Human
			and isCatchable(vehicle)
			and (flies or math.abs(part.Position.Y - origin.Y) < OUT_OF_REACH)
		then
			local isCrewed = (
				tonumber(vehicle:GetAttribute(VehicleContract.Attribute.DriverUserId)) or 0
			) > 0
			consider({
				kind = "Unit",
				id = id,
				model = vehicle,
				part = part,
				radius = 8,
				isGunship = isGunship(vehicle),
				isCrewed = isCrewed,
			}, if hunts and isCrewed then BroodContract.HuntRange else BroodContract.SightRange)
		end
	end
	for _, core in self._getCores() do
		local hitbox = core:FindFirstChild("DamageHitbox", true)
		local part = if hitbox and hitbox:IsA("BasePart") then hitbox else core.PrimaryPart
		if part then
			consider({
				kind = "Core",
				model = core,
				part = part,
				radius = math.max(part.Size.X, part.Size.Z) / 2,
			}, math.huge)
		end
	end
	return best
end

-- The buildings that hold the cores still standing.
function BroodService:SetCoreProvider(getCores: () -> { Model })
	self._getCores = getCores
end

-- The kaiju has told its young what to go for. They look round again at once.
function BroodService:SetOrder(player: Player, order: any)
	if not BroodContract.IsOrder(order) or not PlayerRole.IsKaiju(player) then
		return
	end
	player:SetAttribute(BroodContract.OrderAttribute, order)
	for _, record in self._brood do
		record.prey = nil
		record.nextThinkAt = 0
	end
end

-- What this round makes of a pack: how tough it is, and how hard it bites.
function BroodService:SetStrengthProvider(getStrength: () -> (number, number))
	self._getStrength = getStrength
end

-- What a greeter may still take from a vehicle: somebody's first tank outlives the lesson.
local function spareOf(vehicle: Model): number
	local health = vehicle:GetAttribute(VehicleContract.Attribute.Health)
	local most = vehicle:GetAttribute(VehicleContract.Attribute.MaxHealth)
	if type(health) ~= "number" or type(most) ~= "number" then
		return math.huge
	end
	return math.max(0, health - most * BroodContract.GreeterSpares)
end

-- `share` is for whatever is only caught by the edge of it.
function BroodService:_hurt(record: Hatchling, prey: Prey, share: number?)
	local bite, might = record.mob.bite, record.might * (share or 1)
	if prey.kind == "Turret" and prey.id then
		self._turretService:Damage(prey.id, bite.turret * might)
		local stun = record.mob.stunSeconds
		if stun and record.bites % BroodContract.StunEveryBites == 1 then
			self:_stun(prey, stun)
		end
	elseif prey.kind == "Unit" and prey.id then
		local amount = (if prey.isGunship then bite.gunship or bite.unit else bite.unit) * might
		if record.isGreeter then
			amount = math.min(amount, spareOf(prey.model))
		end
		-- What bites it is all it learns: not where the kaiju is.
		self._enemyService:Damage(prey.id, amount, nil, record.root.Position)
	elseif prey.kind == "Human" then
		local humanoid = prey.model:FindFirstChildOfClass("Humanoid")
		local target = Players:GetPlayerFromCharacter(prey.model)
		local now = os.clock()
		if
			humanoid
			and target
			and record.mob.trick == "Toss"
			and now - (self._tossedAt[target] or -math.huge) > TRICK.TossEverySeconds
		then
			self._tossedAt[target] = now
			Launch.Strike(
				prey.model,
				humanoid,
				bite.human * might,
				record.root.Position,
				"Gust",
				record.root.CFrame.LookVector
			)
			self:_showTrick(record, prey.part.Position)
		elseif humanoid then
			local spares = if record.isGreeter
				then humanoid.MaxHealth * BroodContract.GreeterSpares
				else 0
			local amount = math.min(bite.human * might, humanoid.Health - spares)
			prey.model:SetAttribute(RampageRules.StruckAttribute, Workspace:GetServerTimeNow())
			if amount > 0 then
				humanoid:TakeDamage(amount)
			end
		end
	elseif not record.isGreeter then
		local caller = record.caller
		self._destructionService:Damage(
			if caller and PlayerRole.IsKaiju(caller) then caller else nil,
			prey.model,
			(if prey.kind == "Core" then bite.core else bite.structure) * might,
			{ attackType = "Smash", position = record.root.Position, by = "Pack" }
		)
	end
end

-- Tells clients where a trick has worked. The hair's breadth makes it news every time.
function BroodService:_showTrick(record: Hatchling, position: Vector3)
	record.model:SetAttribute(
		BroodContract.TrickAttribute,
		position + Vector3.new(0, record.bites % 7 * 0.01, 0)
	)
end

-- The commanders' guns and vehicles within `reach` of a place, nearest first.
function BroodService:_machinesNear(position: Vector3, reach: number, except: Model): { Prey }
	local found = {} :: { Prey }
	local distances = {} :: { [Prey]: number }
	local function consider(kind: "Turret" | "Unit", model: Instance, id: any)
		local part = if model:IsA("Model") then model.PrimaryPart else nil
		if not part or model == except or type(id) ~= "string" then
			return
		end
		local distance = (part.Position - position).Magnitude
		local prey: Prey = { kind = kind, id = id, model = model :: Model, part = part, radius = 8 }
		if distance <= reach and self:_isPreyAlive(prey) then
			distances[prey] = distance
			table.insert(found, prey)
		end
	end
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		consider("Turret", turret, turret:GetAttribute(TurretContract.Attribute.Id))
	end
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if
			vehicle:GetAttribute(VehicleContract.Attribute.OwnerTeam) == PlayerRole.Human
			and isCatchable(vehicle)
		then
			consider("Unit", vehicle, vehicle:GetAttribute(VehicleContract.Attribute.Id))
		end
	end
	table.sort(found, function(a, b)
		return distances[a] < distances[b]
	end)
	return found
end

function BroodService:_stun(prey: Prey, seconds: number)
	local now = os.clock()
	if now < (self._stunnableAt[prey.model] or 0) then
		return
	end
	self._stunnableAt[prey.model] = now + seconds + TRICK.StunRestSeconds
	if prey.kind == "Turret" and prey.id then
		self._turretService:Stun(prey.id, seconds)
	elseif prey.kind == "Unit" and prey.id then
		self._enemyService:Stun(prey.id, seconds)
	end
end

-- What a grown one does on top of its bite. Tossing and splitting happen elsewhere.
function BroodService:_trick(record: Hatchling, prey: Prey)
	local trick = record.mob.trick
	local at = prey.part.Position
	if trick == "Arc" then
		local onward = self:_machinesNear(at, TRICK.ArcReach, prey.model)[1]
		if onward and (prey.kind == "Turret" or prey.kind == "Unit") then
			self:_hurt(record, onward, TRICK.ArcShare)
			self:_showTrick(record, onward.part.Position)
		end
	elseif trick == "Stamp" and record.bites % TRICK.StampEveryBites == 0 then
		local feet = record.root.Position
		for _, near in self:_machinesNear(feet, TRICK.StampReach, prey.model) do
			self:_hurt(record, near, TRICK.StampShare)
		end
		self:_hurtBystanders(record, prey, TRICK.StampReach, TRICK.StampShare)
		self:_showTrick(record, feet)
	elseif trick == "Grip" and record.bites % TRICK.GripEveryBites == 0 then
		if prey.kind == "Turret" or prey.kind == "Unit" then
			self:_stun(prey, TRICK.GripSeconds)
			self:_showTrick(record, at)
		end
	elseif trick == "Ink" and record.bites % TRICK.InkEveryBites == 0 then
		if prey.kind == "Turret" then
			self:_stun(prey, TRICK.InkSeconds)
		end
		for _, near in self:_machinesNear(at, TRICK.InkReach, prey.model) do
			if near.kind == "Turret" then
				self:_stun(near, TRICK.InkSeconds)
			end
		end
		self:_showTrick(record, at)
	elseif trick == "Gaze" and record.bites % TRICK.GazeEveryBites == 0 then
		if prey.kind == "Turret" or prey.kind == "Unit" then
			self:_stun(prey, TRICK.GazeSeconds)
			self:_showTrick(record, at)
		end
	end
end

-- Now you see it. It is gone, and beside you, looking the way it was already looking.
function BroodService:_blink(record: Hatchling, prey: Prey, now: number)
	if record.mob.trick ~= "Blink" or now < record.nextBlinkAt then
		return
	end
	local from = record.root.Position
	local offset = (prey.part.Position - from) * HORIZONTAL
	local short = prey.radius + TRICK.BlinkShort
	if offset.Magnitude < TRICK.BlinkFrom or offset.Magnitude > TRICK.BlinkReach + short then
		return
	end
	record.nextBlinkAt = now + TRICK.BlinkEverySeconds * self._random:NextNumber(0.85, 1.3)
	local half = Vector3.new(0, record.root.Size.Y / 2, 0)
	local ground =
		self:_ground(prey.part.Position * HORIZONTAL - offset.Unit * short + from * Vector3.yAxis)
	-- Never on to a roof, off a cliff or into water.
	if not ground or math.abs(ground.Y - (from.Y - half.Y)) > OUT_OF_REACH then
		return
	end
	self:_showTrick(record, from)
	record.root.CFrame = CFrame.lookAlong(ground + half, offset.Unit)
	record.routeGoal = nil
	record.blockedSince = nil
	record.nextBiteAt = math.max(record.nextBiteAt, now + 0.55)
end

function BroodService:_bite(record: Hatchling, prey: Prey, now: number)
	if now < record.nextBiteAt then
		return
	end
	local mob = record.mob
	record.nextBiteAt = now + mob.biteSeconds * self._random:NextNumber(0.9, 1.15)
	record.bites += 1
	if mob.move == "Fly" then
		record.model:SetAttribute(BroodContract.ZapAttribute, prey.part.Position)
	end
	record.model:SetAttribute(BroodContract.BiteAttribute, record.bites)
	self._isBiting = true
	self:_hurt(record, prey)
	self:_trick(record, prey)
	local blast = mob.blastRadius
	if blast then
		self:_hurtBystanders(record, prey, blast, 1)
		self:_remove(record, "Burst")
	end
	self._isBiting = false
end

-- Whether what is breaking right now is the pack's doing, and not the kaiju's own.
function BroodService:IsBiting(): boolean
	return self._isBiting
end

-- Anybody on foot who stands too near it, other than what it went for.
function BroodService:_hurtBystanders(record: Hatchling, prey: Prey, reach: number, share: number)
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			character
			and character ~= prey.model
			and root
			and root:IsA("BasePart")
			and PlayerRole.IsHuman(player)
			and VehicleContract.IsOnFoot(player)
			and (root.Position - record.root.Position).Magnitude < reach
		then
			self:_hurt(
				record,
				{ kind = "Human", model = character, part = root, radius = 2 },
				share
			)
		end
	end
end

local function structureOf(part: Instance): Model?
	local candidate: Instance? = part
	while candidate and candidate ~= Workspace do
		if
			candidate:IsA("Model") and CollectionService:HasTag(candidate, DestructibleContract.Tag)
		then
			return candidate
		end
		candidate = candidate.Parent
	end
	return nil
end

-- Where to run next on the way to `goal`.
function BroodService:_waypoint(record: Hatchling, goal: Vector3): Vector3
	local position = record.root.Position
	-- Close to it, straight there, unless a building turned out to be in the way.
	local direct = if os.clock() < record.byRoadUntil then HEMMED_DISTANCE else ROAD_DISTANCE
	if ((goal - position) * HORIZONTAL).Magnitude < direct then
		record.routeGoal = nil
		return goal
	end
	local planned = record.routeGoal
	if not planned or (planned - goal).Magnitude > direct then
		record.route = RoadNavigator.Route(position, goal)
		record.routeIndex = 1
		record.routeGoal = goal
		-- The road may start behind it.
		while
			record.route[record.routeIndex + 1]
			and ((record.route[record.routeIndex + 1] - position) * HORIZONTAL).Magnitude
				< ((record.route[record.routeIndex] - position) * HORIZONTAL).Magnitude
		do
			record.routeIndex += 1
		end
	end
	local waypoint = record.route[record.routeIndex]
	while waypoint and ((waypoint - position) * HORIZONTAL).Magnitude < WAYPOINT_REACHED do
		record.routeIndex += 1
		waypoint = record.route[record.routeIndex]
	end
	return waypoint or goal
end

function BroodService:_move(record: Hatchling, toward: Vector3, dt: number, now: number)
	local root = record.root
	local position = root.Position
	local offset = (toward - position) * HORIZONTAL
	if offset.Magnitude < 0.5 then
		return
	end
	local direction = offset.Unit
	-- Keep out of each other's way.
	for _, other in self._brood do
		if other ~= record then
			local apart = (position - other.root.Position) * HORIZONTAL
			if apart.Magnitude < SPACING and apart.Magnitude > 0.05 then
				direction += apart.Unit * (1 - apart.Magnitude / SPACING) * 1.4
			end
		end
	end
	direction = if direction.Magnitude > 0.05 then direction.Unit else offset.Unit

	local size = record.root.Size
	local step = paceOf(record, now) * dt
	local ahead = Workspace:Raycast(position, direction * (step + size.Z / 2 + 2), aheadParams)
	if ahead and ahead.Normal.Y < 0.6 and not ahead.Instance:IsA("Terrain") then
		record.blockedSince = record.blockedSince or now
		local structure = structureOf(ahead.Instance)
		-- Banks and walls on the moon can be open on one side only: that of the street.
		if structure or CollectionService:HasTag(ahead.Instance, CoverContract.Tag) then
			record.byRoadUntil = now + BY_ROAD_SECONDS
		end
		if structure and isStanding(structure) and now - (record.blockedSince :: number) > 0.8 then
			-- A building in the way is as good as anything else to bite.
			self:_bite(record, {
				kind = "Structure",
				model = structure,
				part = root,
				radius = 0,
			}, now)
			if self._brood[record.id] ~= record then
				return
			end
		end
		-- Round it, the same way every time so it does not shuffle on the spot.
		if now - (record.blockedSince :: number) > BLOCKED_SECONDS then
			record.side = -record.side
			record.blockedSince = now
		end
		local along = ahead.Normal:Cross(Vector3.yAxis) * record.side
		direction = (along * HORIZONTAL).Magnitude > 0.05 and (along * HORIZONTAL).Unit or direction
		if Workspace:Raycast(position, direction * (step + size.Z / 2), aheadParams) then
			return
		end
	else
		record.blockedSince = nil
	end

	local look = root.CFrame.LookVector
	local from = math.atan2(-look.X, -look.Z)
	local difference = (math.atan2(-direction.X, -direction.Z) - from + math.pi) % (math.pi * 2)
		- math.pi
	local turn = math.clamp(difference, -TURN_RATE * dt, TURN_RATE * dt)
	local facing = CFrame.Angles(0, from + turn, 0)
	local following = position + direction * step
	local ground = self:_ground(following - Vector3.new(0, size.Y / 2, 0))
	if not ground or ground.Y - (position.Y - size.Y / 2) > STEEPEST_STEP then
		-- Water or a wall. Try the other way round.
		record.side = -record.side
		root.CFrame = CFrame.new(position) * facing
		return
	end
	root.CFrame = CFrame.new(ground + Vector3.new(0, size.Y / 2, 0)) * facing
end

-- Straight over everything, rising to stay above whatever it is after.
function BroodService:_fly(record: Hatchling, prey: Prey, dt: number, now: number)
	local mob, root = record.mob, record.root
	local position = root.Position
	local hover = mob.hover or 15
	local offset = (prey.part.Position - position) * HORIZONTAL
	-- Circles once it is close, so it is a moving target and never sits on a roof.
	local wanted = mob.reach * 0.55
	local direction = if offset.Magnitude > 0.1 then offset.Unit else root.CFrame.LookVector
	local aside = direction:Cross(Vector3.yAxis) * record.side
	local travel = if offset.Magnitude > wanted + 8
		then direction
		elseif offset.Magnitude < wanted - 8 then (aside - direction * 0.6).Unit
		else aside
	local speed = if travel ~= direction
		then mob.speed * 0.45
		elseif prey.isGunship then paceOf(record, now) * BroodContract.ChaseTimes
		else paceOf(record, now)
	local following = position + travel * speed * dt
	local ground = self:_ground(following + Vector3.new(0, 30, 0))
	local height = math.max(
		if ground then ground.Y + hover else position.Y - 40,
		prey.part.Position.Y + hover * 0.7
	)
	local climb = math.clamp(height - position.Y, -30 * dt, 34 * dt)
	root.CFrame = CFrame.lookAlong(following + Vector3.new(0, climb, 0), direction)
	if (prey.part.Position - root.Position).Magnitude <= mob.reach + prey.radius then
		self:_bite(record, prey, now)
	end
end

function BroodService:_step(dt: number, now: number)
	for model, till in self._revenge do
		if now > till then
			self._revenge[model] = nil
		end
	end
	self:_lookPast()
	self._isStepping = true
	for _, record in table.clone(self._brood) do
		if not record.isAlpha and now - record.bornAt > BroodContract.LifetimeSeconds then
			self:_remove(record, "Gone")
			continue
		end
		if now >= record.nextThinkAt then
			record.nextThinkAt = now + THINK_SECONDS * self._random:NextNumber(0.8, 1.3)
			record.prey = self:_choosePrey(record)
		end
		local before = record.root.Position
		self:_pursue(record, dt, now)
		record.velocity = (record.root.Position - before) / dt
	end
	self._isStepping = false
end

-- One step towards what it is after, or a bite if it is there.
function BroodService:_pursue(record: Hatchling, dt: number, now: number)
	local prey = record.prey
	if not prey or now - record.bornAt < 0.9 or not self:_isPreyAlive(prey) then
		return
	end
	if record.mob.move == "Fly" then
		self:_fly(record, prey, dt, now)
		return
	end
	local offset = (prey.part.Position - record.root.Position) * HORIZONTAL
	if offset.Magnitude <= prey.radius + record.mob.reach then
		record.blockedSince = nil
		if offset.Magnitude > 0.1 then
			record.root.CFrame =
				CFrame.lookAt(record.root.Position, record.root.Position + offset.Unit)
		end
		self:_bite(record, prey, now)
	else
		self:_blink(record, prey, now)
		self:_move(record, self:_waypoint(record, prey.part.Position), dt, now)
	end
end

function BroodService:ClearRound()
	for _, record in self._brood do
		record.model:Destroy()
	end
	table.clear(self._brood)
	table.clear(self._revenge)
	table.clear(self._tossedAt)
	table.clear(self._stunnableAt)
	self._lastCallAt = -math.huge
	-- Whoever is the kaiju next starts with a pack that goes for anything.
	for _, player in Players:GetPlayers() do
		player:SetAttribute(BroodContract.OrderAttribute, nil)
	end
	self:_publishCount()
end

function BroodService:Start()
	self._enemyService:RegisterTargetProvider("Brood", self)
	self._connection = RunService.Heartbeat:Connect(function(dt)
		if self._roundService:GetPhase() ~= "Active" or next(self._brood) == nil then
			self._accumulator = 0
			return
		end
		self._accumulator += dt
		if self._accumulator >= STEP_SECONDS then
			local step = math.min(self._accumulator, 0.25)
			self._accumulator = 0
			self:_step(step, os.clock())
		end
	end)
end

function BroodService:Stop()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	self._enemyService:UnregisterTargetProvider("Brood")
	self:ClearRound()
end

return BroodService
