--!strict

-- A kaiju without a player. It comes ashore, wrecks a town on the way, works
-- its way through the city, turns on whatever is hurting it, and then goes for
-- the core. It has the same body, hitboxes and damage as a player's kaiju, but
-- walks slower, attacks less often and shows its hand before each blow.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuNavigator = require(script.Parent.Parent.World.KaijuNavigator)
local KaijuRig = require(script.Parent.Parent.World.KaijuRig)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type Structure = {
	id: string,
	model: Model,
	position: Vector3,
	radius: number,
	height: number,
}

type Goal = {
	kind: "Rampage" | "Core",
	position: Vector3,
	structure: Structure?,
	-- Set once nothing is left standing near this stop.
	exhausted: boolean?,
	deadline: number?,
	announce: boolean,
}

type Focus = {
	kind: "Building" | "Turret" | "Commander" | "Travel",
	position: Vector3,
	radius: number,
	aim: Vector3,
	structure: Structure?,
}

type Body = {
	model: Model,
	kind: KaijuRoster.Kind,
	humanoid: Humanoid,
	root: BasePart,
	idle: AnimationTrack?,
	walk: AnimationTrack?,
}

local WALK_ANIMATION = "rbxassetid://507777826"
local IDLE_ANIMATION = "rbxassetid://507766388"

local STRIKE_REACH = 40
-- Inside the first two rings, so a quake is never wasted on empty ground.
local QUAKE_REACH = 62
local ARRIVAL_RADIUS = 48
local TURN_RATE = math.rad(110)
local STUCK_SECONDS = 1.1
local STUCK_DISTANCE = 9
local HORIZONTAL = Vector3.new(1, 0, 1)

local settings = Config.AiKaiju

local AiKaijuService = {}
AiKaijuService.__index = AiKaijuService

local function flat(vector: Vector3): Vector3
	return vector * HORIZONTAL
end

local function isStanding(structure: Structure): boolean
	return structure.model.Parent ~= nil
		and structure.model:GetAttribute(DestructibleContract.Attribute.State) ~= "Collapsed"
end

function AiKaijuService.new(
	roundService: any,
	combatService: any,
	cityCoreService: any,
	onDefeated: () -> ()
)
	local self = setmetatable({}, AiKaijuService)
	self._roundService = roundService
	self._combatService = combatService
	self._cityCoreService = cityCoreService
	self._onDefeated = onDefeated
	self._navigator = KaijuNavigator.new()
	self._template = nil :: Model?
	self._body = nil :: Body?
	self._connections = {} :: { RBXScriptConnection }
	self._diedConnection = nil :: RBXScriptConnection?
	self._structures = {} :: { [string]: Structure }
	self._goals = {} :: { Goal }
	self._visitedTown = false
	self._path = {} :: { Vector3 }
	self._pathIndex = 1
	self._pathTarget = Vector3.zero
	self._pathAt = -math.huge
	self._thinkAccumulator = 0
	self._moveDirection = Vector3.zero
	self._facing = nil :: Vector3?
	self._busyUntil = 0
	self._beaming = false
	self._nextSmashAt = 0
	self._nextBeamAt = 0
	self._nextChargeAt = 0
	self._nextCommanderAt = 0
	self._lastHealth = 0
	self._grudge = nil :: Model?
	self._grudgeUntil = 0
	self._stuckPosition = Vector3.zero
	self._stuckAt = 0
	self._stuckCount = 0
	self._sidestepUntil = 0
	self._sidestep = Vector3.zero
	self._random = Random.new()
	self._generation = 0
	return self
end

function AiKaijuService:_createTemplate(): Model?
	if self._template then
		return self._template
	end
	for attempt = 1, 4 do
		local ok, result = pcall(function()
			return Players:CreateHumanoidModelFromDescriptionAsync(
				Instance.new("HumanoidDescription"),
				Enum.HumanoidRigType.R15
			)
		end)
		if ok and result then
			result.Name = "Kaiju"
			self._template = result
			return result
		end
		warn(`[AiKaijuService] Rig attempt {attempt} failed: {result}`)
		task.wait(attempt * 2)
	end
	return nil
end

-- A still, anchored kaiju for display. Yields while the rig loads.
function AiKaijuService:CreateStatue(kindId: string, scale: number): Model?
	local template = self:_createTemplate()
	if not template then
		return nil
	end
	local statue = template:Clone()
	statue.Name = "KaijuStatue"
	statue:ScaleTo(Config.StarterKaiju.PrototypeScale)
	local root = statue:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		statue:Destroy()
		return nil
	end
	root.Anchored = true
	statue:PivotTo(CFrame.new(0, 900, 0))
	statue.Parent = workspace
	KaijuRig.Dress(statue, kindId)
	-- Let the joints pull every piece into place, then freeze that pose. Scaling
	-- plain parts is exact; scaling live joints is not.
	task.wait(0.5)
	for _, descendant in statue:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		elseif descendant:IsA("Highlight") then
			descendant:Destroy()
		end
	end
	local humanoid = statue:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:Destroy()
	end
	for _, descendant in statue:GetDescendants() do
		if descendant:IsA("JointInstance") or descendant:IsA("Constraint") then
			descendant:Destroy()
		end
	end
	statue:ScaleTo(scale)
	return statue
end

local function loadTrack(
	humanoid: Humanoid,
	assetId: string,
	priority: Enum.AnimationPriority
): AnimationTrack?
	local animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = assetId
	local ok, track = pcall(function()
		return (animator :: Animator):LoadAnimation(animation)
	end)
	if not ok then
		return nil
	end
	track.Looped = true
	track.Priority = priority
	return track
end

-- Yields briefly the first time while the rig is prepared.
function AiKaijuService:Spawn(maxHealth: number, kind: KaijuRoster.Kind)
	self:Despawn()
	self._generation += 1
	local generation = self._generation
	local template = self:_createTemplate()
	if not template or generation ~= self._generation then
		return
	end
	local model = template:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		warn("[AiKaijuService] The kaiju rig is incomplete")
		model:Destroy()
		return
	end
	-- It has to be on the threat marker and the map from across the island.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model:SetAttribute(PlayerRole.Attribute, PlayerRole.Kaiju)
	model:SetAttribute(KaijuRoster.CharacterAttribute, kind.id)
	model.Name = kind.name
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
	humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	root.Anchored = true
	model.Parent = workspace
	model:ScaleTo(Config.StarterKaiju.PrototypeScale)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CollisionGroup = PlayerRole.CollisionGroup.Kaiju
		end
	end
	KaijuRig.Dress(model, kind.id)
	KaijuRig.AddContactHull(model, root)
	KaijuRig.PlaceAtSpawn(model, root, "KaijuSpawn")
	humanoid.MaxHealth = maxHealth
	humanoid.Health = maxHealth
	humanoid.WalkSpeed = settings.WalkSpeed * kind.speed
	humanoid.AutoRotate = false
	root.Anchored = false
	root:SetNetworkOwner(nil)
	CollectionService:AddTag(model, KaijuLocator.Tag)

	local body: Body = {
		model = model,
		kind = kind,
		humanoid = humanoid,
		root = root,
		idle = loadTrack(humanoid, IDLE_ANIMATION, Enum.AnimationPriority.Idle),
		walk = loadTrack(humanoid, WALK_ANIMATION, Enum.AnimationPriority.Movement),
	}
	if body.idle then
		body.idle:Play(0.3, 1, 0.35)
	end
	self._body = body
	self._diedConnection = humanoid.Died:Once(function()
		self._onDefeated()
		if body.walk then
			body.walk:Stop(0.4)
		end
		KaijuRig.Topple(model, root)
	end)

	table.clear(self._structures)
	for _, instance in CollectionService:GetTagged(DestructibleContract.Tag) do
		local id = instance:GetAttribute(DestructibleContract.Attribute.StructureId)
		if instance:IsA("Model") and type(id) == "string" then
			local plan = WorldPlan.Get().buildingById[id]
			local size = if plan then plan.size else instance:GetExtentsSize()
			self._structures[id] = {
				id = id,
				model = instance,
				position = if plan then plan.cframe.Position else instance:GetPivot().Position,
				radius = math.max(size.X, size.Z) * 0.5,
				height = size.Y,
			}
		end
	end

	local now = os.clock()
	table.clear(self._goals)
	table.clear(self._path)
	self._visitedTown = false
	self._pathAt = -math.huge
	self._moveDirection = Vector3.zero
	self._facing = nil
	self._beaming = false
	self._busyUntil = now + settings.LandfallPauseSeconds
	self._nextSmashAt = self._busyUntil
	self._nextBeamAt = self._busyUntil + 12
	self._nextChargeAt = self._busyUntil + 6
	self._nextCommanderAt = self._busyUntil
	self._lastHealth = maxHealth
	self._grudge = nil
	self._grudgeUntil = 0
	self._stuckPosition = root.Position
	self._stuckAt = now
	self._stuckCount = 0
	self._sidestepUntil = 0
end

function AiKaijuService:Despawn()
	self._generation += 1
	if self._diedConnection then
		self._diedConnection:Disconnect()
		self._diedConnection = nil
	end
	if self._body then
		self._body.model:Destroy()
		self._body = nil
	end
end

function AiKaijuService:_planCity(position: Vector3)
	-- Every city is about as far from the volcano, so the first one is drawn by
	-- lot; after that it carries on to whichever is closest.
	local firstCity = not self._visitedTown
	local nearest: any = nil
	local nearestDistance = math.huge
	local bestScore = math.huge
	for _, core in self._cityCoreService:GetSnapshots() do
		if core.position and core.state ~= "Destroyed" then
			local distance = flat(core.position - position).Magnitude
			local score = if firstCity then self._random:NextNumber() else distance
			if score < bestScore then
				nearest, nearestDistance, bestScore = core, distance, score
			end
		end
	end
	if not nearest then
		return
	end
	local corePosition: Vector3 = nearest.position

	-- One town on the way, if there is one that is not a long detour.
	if not self._visitedTown then
		self._visitedTown = true
		local bestTown: Vector3? = nil
		local bestTrip = nearestDistance * 1.4
		for _, town in WorldPlan.Get().towns do
			local trip = flat(town.center - position).Magnitude
				+ flat(corePosition - town.center).Magnitude
			if trip < bestTrip then
				bestTown, bestTrip = town.center, trip
			end
		end
		if bestTown then
			table.insert(
				self._goals,
				{
					kind = "Rampage",
					position = bestTown,
					structure = nil,
					deadline = nil,
					announce = true,
				} :: Goal
			)
			position = bestTown
		end
	end

	local city = WorldPlan.CityById(nearest.cityId)
	local radius = if city then city.radius else 300
	local approach = flat(position - corePosition)
	approach = if approach.Magnitude > 1 then approach.Unit else Vector3.zAxis
	for stop = 1, settings.RampageStops do
		local reach = radius * (0.78 - 0.5 * (stop - 1) / math.max(1, settings.RampageStops - 1))
		local swing = math.rad(self._random:NextNumber(-48, 48))
		table.insert(
			self._goals,
			{
				kind = "Rampage",
				position = corePosition
					+ CFrame.Angles(0, swing, 0):VectorToWorldSpace(approach) * reach,
				structure = nil,
				deadline = nil,
				announce = stop == 1,
			} :: Goal
		)
	end

	-- The core's model is whichever registered structure stands on its spot.
	local coreStructure: Structure? = nil
	local coreDistance = 60
	for _, structure in self._structures do
		local distance = flat(structure.position - corePosition).Magnitude
		if distance < coreDistance then
			coreStructure, coreDistance = structure, distance
		end
	end
	if coreStructure then
		table.insert(
			self._goals,
			{
				kind = "Core",
				position = corePosition,
				structure = coreStructure,
				deadline = nil,
				announce = true,
			} :: Goal
		)
	end
end

function AiKaijuService:_currentGoal(position: Vector3, now: number): Goal?
	while true do
		if #self._goals == 0 then
			self:_planCity(position)
			if #self._goals == 0 then
				return nil
			end
		end
		local goal: Goal = self._goals[1]
		local finished = if goal.kind == "Core"
			then not goal.structure or not isStanding(goal.structure)
			else goal.exhausted or (goal.deadline ~= nil and now > goal.deadline)
		if not finished then
			return goal
		end
		table.remove(self._goals, 1)
	end
end

function AiKaijuService:_isCore(id: string): boolean
	local structure = self._structures[id]
	return structure ~= nil and structure.model:GetAttribute("CoreId") ~= nil
end

function AiKaijuService:_rampageVictim(goal: Goal, position: Vector3): Structure?
	local current = goal.structure
	if current and isStanding(current) then
		return current
	end
	local best: Structure? = nil
	local bestScore = math.huge
	for id, structure in self._structures do
		local fromGoal = flat(structure.position - goal.position).Magnitude
		if fromGoal < 190 and isStanding(structure) and not self:_isCore(id) then
			local score = flat(structure.position - position).Magnitude + fromGoal * 0.4
			if score < bestScore then
				best, bestScore = structure, score
			end
		end
	end
	goal.exhausted = best == nil
	goal.structure = best
	return best
end

-- A gun or a vehicle that is still able to hurt it.
local function isHostile(model: Instance): boolean
	local health = model:GetAttribute(TurretContract.Attribute.Health)
		or model:GetAttribute(VehicleContract.Attribute.Health)
	return model:IsA("Model")
		and model:IsDescendantOf(workspace)
		and model:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human
		and (type(health) ~= "number" or health > 0)
end

function AiKaijuService:_updateGrudge(
	position: Vector3,
	health: number,
	canReachSky: boolean,
	now: number
)
	local hurt = health < self._lastHealth - 1
	self._lastHealth = health
	local grudge = self._grudge
	if grudge and (now > self._grudgeUntil or not isHostile(grudge)) then
		self._grudge = nil
		-- Let it get on with the city before it turns on the next gun.
		self._grudgeUntil = now + 5
		return
	end
	if grudge or not hurt or now < self._grudgeUntil then
		return
	end
	local best: Model? = nil
	local bestDistance = settings.TurretNoticeRange
	for _, tag in { TurretContract.Tag, VehicleContract.Tag } do
		for _, attacker in CollectionService:GetTagged(tag) do
			if attacker:IsA("Model") and isHostile(attacker) then
				local offset = attacker:GetPivot().Position - position
				-- Without a beam there is no point in chasing something in the air.
				if canReachSky or offset.Y < 30 then
					local distance = flat(offset).Magnitude
					if distance < bestDistance then
						best, bestDistance = attacker, distance
					end
				end
			end
		end
	end
	if best then
		self._grudge = best
		self._grudgeUntil = now + settings.GrudgeSeconds
	end
end

function AiKaijuService:_nearestCommander(position: Vector3): BasePart?
	local best: BasePart? = nil
	local bestDistance = settings.CommanderNoticeRange
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			PlayerRole.IsHuman(player)
			and character
			and humanoid
			and humanoid.Health > 0
			and root
			and root:IsA("BasePart")
			and not character:FindFirstChildOfClass("ForceField")
		then
			local offset = root.Position - position
			if flat(offset).Magnitude < bestDistance and math.abs(offset.Y) < 60 then
				best, bestDistance = root, flat(offset).Magnitude
			end
		end
	end
	return best
end

function AiKaijuService:_chooseFocus(body: Body, now: number): Focus?
	local position = body.root.Position
	if now >= self._nextCommanderAt then
		local commander = self:_nearestCommander(position)
		if commander then
			return {
				kind = "Commander",
				position = commander.Position,
				radius = 0,
				aim = commander.Position,
				structure = nil,
			}
		end
	end
	local grudge = self._grudge
	if grudge then
		local turretPosition = grudge:GetPivot().Position
		return {
			kind = "Turret",
			position = turretPosition,
			radius = 8,
			aim = turretPosition + Vector3.new(0, 6, 0),
			structure = nil,
		}
	end
	local goal = self:_currentGoal(position, now)
	if not goal then
		return nil
	end
	local distance = flat(goal.position - position).Magnitude
	if distance < 330 and goal.announce then
		goal.announce = false
		self._combatService:AiRoar(body.root)
	end
	if goal.kind == "Core" then
		local core = goal.structure :: Structure
		return {
			kind = "Building",
			position = core.position,
			radius = core.radius,
			aim = core.position + Vector3.new(0, math.min(core.height * 0.6, 60), 0),
			structure = core,
		}
	end
	if distance < 230 then
		goal.deadline = goal.deadline or (now + settings.RampageSeconds)
		local victim = self:_rampageVictim(goal, position)
		if victim then
			return {
				kind = "Building",
				position = victim.position,
				radius = victim.radius,
				aim = victim.position + Vector3.new(0, math.min(victim.height * 0.6, 60), 0),
				structure = victim,
			}
		end
	end
	return {
		kind = "Travel",
		position = goal.position,
		radius = 0,
		aim = goal.position,
		structure = nil,
	}
end

function AiKaijuService:_directionTo(position: Vector3, target: Vector3, now: number): Vector3
	local direct = flat(target - position)
	if direct.Magnitude < 110 then
		return if direct.Magnitude > 0.5 then direct.Unit else Vector3.zero
	end
	if
		#self._path == 0
		or flat(target - self._pathTarget).Magnitude > 50
		or now - self._pathAt > 12
	then
		self._path = self._navigator:FindPath(position, target, function(building)
			local structure = self._structures[building.id]
			return structure ~= nil and isStanding(structure)
		end)
		self._pathIndex = 1
		self._pathTarget = target
		self._pathAt = now
	end
	while
		self._pathIndex < #self._path
		and flat(self._path[self._pathIndex] - position).Magnitude < ARRIVAL_RADIUS
	do
		self._pathIndex += 1
	end
	-- Looking two cells ahead rounds the corners off the grid.
	local waypoint = self._path[math.min(self._pathIndex + 1, #self._path)]
	local offset = flat(waypoint - position)
	return if offset.Magnitude > 0.5 then offset.Unit else Vector3.zero
end

function AiKaijuService:_checkStuck(body: Body, now: number)
	local position = body.root.Position
	if flat(position - self._stuckPosition).Magnitude > STUCK_DISTANCE then
		self._stuckPosition = position
		self._stuckAt = now
		self._stuckCount = 0
		return
	end
	if now - self._stuckAt < STUCK_SECONDS then
		return
	end
	self._stuckAt = now
	self._stuckCount += 1
	table.clear(self._path)
	if self._stuckCount >= 9 then
		-- Nothing worked for ten seconds. Step over whatever this is.
		local direction = self._facing or body.root.CFrame.LookVector
		local ahead = position + flat(direction).Unit * 60
		body.root.CFrame = CFrame.new(ahead + Vector3.new(0, 26, 0)) * body.root.CFrame.Rotation
		self._stuckCount = 0
	elseif self._stuckCount % 3 == 0 then
		local side = if self._random:NextNumber() < 0.5 then 1 else -1
		self._sidestep = body.root.CFrame.RightVector * side
		self._sidestepUntil = now + 1.3
	elseif now >= self._nextSmashAt then
		-- Usually it is a building in the way, and that is not a problem.
		self:_smash(body, self._facing or body.root.CFrame.LookVector, now)
	end
end

function AiKaijuService:_smash(body: Body, direction: Vector3, now: number)
	self._nextSmashAt = now + settings.SmashIntervalSeconds * self._random:NextNumber(0.88, 1.18)
	self._busyUntil = now + 0.6
	local forward = flat(direction)
	if forward.Magnitude > 0.01 then
		self._combatService:AiSmash(body.model, body.root, forward.Unit)
	end
end

function AiKaijuService:_beam(body: Body, focus: Focus, now: number)
	self._nextBeamAt = now + settings.BeamCooldownSeconds
	self._beaming = true
	local generation = self._generation
	local startedAt = now
	local head = body.model:FindFirstChild("Head")
	task.spawn(function()
		self._combatService:AiBeam(body.model, body.root, function(): Vector3?
			if generation ~= self._generation then
				return nil
			end
			local mouth = if head and head:IsA("BasePart")
				then head.Position
				else body.root.Position
			-- The beam rakes across its target rather than drilling one point.
			local sweep = math.sin((os.clock() - startedAt) * 2.4) * 0.07
			local direction = (focus.aim - mouth).Unit
			return (CFrame.Angles(0, sweep, 0) * direction).Unit
		end, settings.BeamSeconds)
		if generation == self._generation then
			self._beaming = false
			self._nextSmashAt = os.clock() + 0.5
		end
	end)
end

function AiKaijuService:_think(body: Body, now: number)
	local position = body.root.Position
	self:_updateGrudge(position, body.humanoid.Health, body.kind.special == "Beam", now)
	if self._beaming or now < self._busyUntil then
		self._moveDirection = Vector3.zero
		self._stuckAt = now
		self._stuckPosition = position
		return
	end

	local focus = self:_chooseFocus(body, now)
	if not focus then
		self._moveDirection = Vector3.zero
		return
	end
	local offset = flat(focus.position - position)
	local gap = offset.Magnitude - focus.radius
	local towards = if offset.Magnitude > 0.5 then offset.Unit else body.root.CFrame.LookVector
	local aligned = flat(body.root.CFrame.LookVector):Dot(towards) > 0.8

	if
		body.kind.special == "Quake"
		and now >= self._nextBeamAt
		and focus.kind ~= "Travel"
		and gap <= QUAKE_REACH
	then
		self._nextBeamAt = now + settings.QuakeCooldownSeconds
		self._busyUntil = now + Config.Combat.QuakeWindupSeconds + 0.7
		self._nextSmashAt = self._busyUntil + 0.3
		self._moveDirection = Vector3.zero
		self._facing = towards
		self._combatService:AiQuake(body.model, body.root)
		return
	end
	if focus.kind ~= "Travel" and gap <= STRIKE_REACH then
		self._moveDirection = Vector3.zero
		self._facing = towards
		self._stuckAt = now
		self._stuckPosition = position
		if aligned and now >= self._nextSmashAt then
			if focus.kind == "Commander" then
				self._nextCommanderAt = now + settings.CommanderAttackCooldownSeconds
			end
			self:_smash(body, towards, now)
		end
		return
	end
	if
		aligned
		and body.kind.special == "Beam"
		and now >= self._nextBeamAt
		and focus.kind ~= "Travel"
		and focus.kind ~= "Commander"
		and gap > 55
		and gap < Config.Combat.BeamRange * 0.7
	then
		self._moveDirection = Vector3.zero
		self._facing = towards
		self:_beam(body, focus, now)
		return
	end
	if
		aligned
		and now >= self._nextChargeAt
		and focus.kind ~= "Commander"
		and gap > 70
		and gap < 210
	then
		self._nextChargeAt = now + settings.ChargeCooldownSeconds
		self._busyUntil = now + Config.Combat.ChargeDurationSeconds + 0.3
		self._combatService:AiCharge(body.model, body.root, towards)
		return
	end

	if now < self._sidestepUntil then
		self._moveDirection = self._sidestep
	else
		self._moveDirection = self:_directionTo(position, focus.position, now)
		self:_checkStuck(body, now)
	end
	if self._moveDirection.Magnitude > 0.1 then
		self._facing = self._moveDirection
	end
end

-- Runs every frame so turning and the walk cycle stay smooth between thoughts.
function AiKaijuService:_animate(body: Body, dt: number)
	body.humanoid:Move(self._moveDirection)
	local facing = self._facing
	if facing then
		local look = flat(body.root.CFrame.LookVector)
		if look.Magnitude > 0.01 then
			local angle =
				math.atan2(look.Unit:Cross(facing).Y, math.clamp(look.Unit:Dot(facing), -1, 1))
			local turn = math.clamp(angle, -TURN_RATE * dt, TURN_RATE * dt)
			if math.abs(turn) > 0.0005 then
				body.root.CFrame *= CFrame.Angles(0, turn, 0)
			end
		end
	end
	local walk = body.walk
	if walk then
		local speed = flat(body.root.AssemblyLinearVelocity).Magnitude
		if speed > 4 then
			if not walk.IsPlaying then
				walk:Play(0.3)
			end
			walk:AdjustSpeed(math.clamp(speed / settings.WalkSpeed, 0.4, 1.8) * 0.5)
		elseif walk.IsPlaying then
			walk:Stop(0.35)
		end
	end
end

function AiKaijuService:Start()
	task.spawn(function()
		self._navigator:Prepare()
		self:_createTemplate()
	end)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			local body = self._body
			if not body or body.humanoid.Health <= 0 or not body.model.Parent then
				return
			end
			if self._roundService:GetPhase() ~= "Active" then
				return
			end
			self:_animate(body, dt)
			self._thinkAccumulator += dt
			if self._thinkAccumulator >= settings.ThinkIntervalSeconds then
				self._thinkAccumulator = 0
				self:_think(body, os.clock())
			end
		end)
	)
end

function AiKaijuService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:Despawn()
	if self._template then
		self._template:Destroy()
		self._template = nil
	end
end

return AiKaijuService
