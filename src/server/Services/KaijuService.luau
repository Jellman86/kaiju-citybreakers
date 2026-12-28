--!strict

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local HelmetModel = require(script.Parent.Parent.World.HelmetModel)
local JetpackModel = require(script.Parent.Parent.World.JetpackModel)
local KaijuRig = require(script.Parent.Parent.World.KaijuRig)
local KaijuRest = require(ReplicatedStorage.Shared.KaijuRest)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local KaijuSprint = require(ReplicatedStorage.Shared.KaijuSprint)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RetreatRules = require(ReplicatedStorage.Shared.RetreatRules)
local PlayerReadiness = require(script.Parent.PlayerReadiness)
local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)
local SafeSpawn = require(script.Parent.Parent.World.SafeSpawn)
local ShuffleBag = require(ReplicatedStorage.Shared.ShuffleBag)
local StreamHold = require(script.Parent.Parent.World.StreamHold)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local LOAD_WAIT_SECONDS = 6

type ControlGrantedCallback = (player: Player) -> ()
type Role = PlayerRole.Value
type LobbySpawnProvider = () -> BasePart?

local KaijuService = {}
KaijuService.__index = KaijuService

function KaijuService.new(
	onControlGranted: ControlGrantedCallback,
	getLobbySpawn: LobbySpawnProvider?,
	onKaijuDefeated: (() -> ())?,
	onKaijuDisconnected: (() -> ())?,
	onDefenderRemoved: ((player: Player) -> ())?
)
	local self = setmetatable({}, KaijuService)

	self._onControlGranted = onControlGranted
	self._getLobbySpawn = getLobbySpawn
	self._onKaijuDefeated = onKaijuDefeated
	self._onKaijuDisconnected = onKaijuDisconnected
	self._onDefenderRemoved = onDefenderRemoved
	self._connections = {} :: { RBXScriptConnection }
	self._characterConnections = {} :: { [Model]: { RBXScriptConnection } }
	self._playerConnections = {} :: { [Player]: { RBXScriptConnection } }
	self._loadingPlayers = {} :: { [Player]: boolean }
	self._reloadPlayers = {} :: { [Player]: boolean }
	self._drawnUserId = nil :: number?
	self._roles = {} :: { [Player]: Role }
	self._kaijuOptOut = {} :: { [Player]: boolean }
	-- Who asked to change places with the one other player there is (SWAP SIDES).
	self._swaps = {} :: { [Player]: boolean }
	self._shuffleBag = ShuffleBag.new()
	self._kaijuPlayer = nil :: Player?
	self._roundActive = false
	-- How often each commander has been taken down this round.
	self._timesDown = {} :: { [number]: number }
	-- When each of them was last put back into the fight.
	self._backAt = {} :: { [number]: number }
	self._onCommanderDown = nil :: ((player: Player, character: Model, backFor: number) -> ())?
	-- When each of them who left while they were down would have been back.
	self._owedUntil = {} :: { [number]: number }
	-- The round has been won or lost; only its last moments are left.
	self._isDecided = false
	self._activeCityCount = 1
	self._healthScale = 1
	self._roundKind = nil :: KaijuRoster.Kind?
	self._speedMultiplier = 1
	-- On top of what it has evolved, while it is on a rampage (RampageService).
	self._rampageSpeed = 1
	self._slowedUntil = 0
	self._sprint = KaijuSprint.New()
	-- The button for it is down.
	self._wantsSprint = false
	self._nextStrideCheckAt = 0
	self._staggeredUntil = 0
	self._steadyUntil = 0
	self._flooredAt = -math.huge
	-- Which kaiju the computer brings next; it takes turns.
	self._aiKindIndex = Random.new():NextInteger(1, #KaijuRoster.Order)
	self._map = MapRoster.Default
	-- How many games in a row each player asked for and had no room in.
	self._satOut = {} :: { [Player]: number }
	self._pending = {} :: { Player }
	self._takeReturnCity = nil :: ((player: Player) -> string)?
	self._getStartPlace = nil :: ((cityId: any) -> CFrame?)?
	self._stopped = false

	return self
end

local function ensureCollisionGroup(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

function KaijuService:_configureCollisionGroups()
	local groups = PlayerRole.CollisionGroup
	ensureCollisionGroup(groups.Kaiju)
	ensureCollisionGroup(groups.Human)
	ensureCollisionGroup(groups.KaijuContact)
	ensureCollisionGroup(groups.KaijuDamageQuery)
	ensureCollisionGroup(groups.HumanWeaponQuery)
	ensureCollisionGroup(groups.HumanScaleGeometry)
	ensureCollisionGroup("ModularChunk")

	PhysicsService:CollisionGroupSetCollidable(groups.Kaiju, groups.Human, false)
	PhysicsService:CollisionGroupSetCollidable(groups.Kaiju, groups.Kaiju, false)
	PhysicsService:CollisionGroupSetCollidable(groups.Human, groups.Human, false)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuContact, groups.Human, true)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuContact, groups.Kaiju, false)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuContact, groups.KaijuContact, false)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuContact, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(
		groups.KaijuContact,
		groups.HumanScaleGeometry,
		false
	)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuDamageQuery, groups.Human, true)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuDamageQuery, groups.Kaiju, false)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuDamageQuery, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(groups.HumanWeaponQuery, groups.Kaiju, true)
	PhysicsService:CollisionGroupSetCollidable(groups.HumanWeaponQuery, groups.Human, true)
	PhysicsService:CollisionGroupSetCollidable(groups.HumanWeaponQuery, "Default", true)
	PhysicsService:CollisionGroupSetCollidable(
		groups.HumanWeaponQuery,
		DestructibleContract.DamageHitboxCollisionGroup,
		true
	)
	PhysicsService:CollisionGroupSetCollidable(groups.HumanWeaponQuery, "ModularChunk", true)
	PhysicsService:CollisionGroupSetCollidable(groups.Kaiju, "ModularChunk", true)
	PhysicsService:CollisionGroupSetCollidable(groups.Human, "ModularChunk", true)
	PhysicsService:CollisionGroupSetCollidable(groups.Kaiju, groups.HumanScaleGeometry, false)
	PhysicsService:CollisionGroupSetCollidable(groups.Human, groups.HumanScaleGeometry, true)

	for _, tagged in CollectionService:GetTagged(PlayerRole.HumanScaleGeometryTag) do
		if tagged:IsA("BasePart") then
			tagged.CollisionGroup = groups.HumanScaleGeometry
		end
	end
end

function KaijuService:_cleanupCharacterConnections(character: Model)
	local connections = self._characterConnections[character]
	if not connections then
		return
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	self._characterConnections[character] = nil
end

function KaijuService:_assignCharacterCollisionGroup(character: Model, role: Role)
	self:_cleanupCharacterConnections(character)
	local collisionGroup = if role == PlayerRole.Kaiju
		then PlayerRole.CollisionGroup.Kaiju
		else PlayerRole.CollisionGroup.Human

	local function assign(instance: Instance)
		if instance:IsA("BasePart") then
			instance.CollisionGroup = collisionGroup
		end
	end
	for _, descendant in character:GetDescendants() do
		assign(descendant)
	end

	local connections = {} :: { RBXScriptConnection }
	table.insert(connections, character.DescendantAdded:Connect(assign))
	table.insert(
		connections,
		character.Destroying:Once(function()
			self:_cleanupCharacterConnections(character)
		end)
	)
	self._characterConnections[character] = connections
end

function KaijuService:_setRole(player: Player, role: Role)
	self._roles[player] = role
	player:SetAttribute(PlayerRole.Attribute, role)
	if role == PlayerRole.Kaiju then
		self._kaijuPlayer = player
	elseif self._kaijuPlayer == player then
		self._kaijuPlayer = nil
	end
end

function KaijuService:SetKaijuOptOut(player: Player, optOut: boolean)
	self._kaijuOptOut[player] = optOut
	player:SetAttribute("KaijuOptOut", optOut)
end

-- Whether they asked for their side by changing places. It counts for one round, and for
-- one other player: two of them who would both rather defend are then drawn for, where the
-- computer would otherwise take the kaiju from both.
function KaijuService:SetSwap(player: Player, swaps: boolean)
	self._swaps[player] = if swaps then true else nil
end

function KaijuService:IsSwapping(player: Player): boolean
	return self._swaps[player] == true
end

-- Takes effect from the next time a round starts, never in the middle of one.
function KaijuService:SetKaijuChoice(player: Player, kindId: string): boolean
	local kind = KaijuRoster.Find(kindId)
	if not kind or player:GetAttribute(KaijuRoster.ChoiceAttribute) == kind.id then
		return false
	end
	player:SetAttribute(KaijuRoster.ChoiceAttribute, kind.id)
	return true
end

-- The kaiju for this round, or the one the coming round will bring.
function KaijuService:GetRoundKind(): KaijuRoster.Kind
	if self._roundKind then
		return self._roundKind
	end
	local kaijuPlayer = self._kaijuPlayer
	if kaijuPlayer then
		return MapRoster.KaijuOn(self._map, kaijuPlayer:GetAttribute(KaijuRoster.ChoiceAttribute))
	end
	local kinds = MapRoster.KaijuOf(self._map)
	return kinds[(self._aiKindIndex - 1) % #kinds + 1]
end

-- Where the coming round is played, which decides which kaiju it can bring.
function KaijuService:SetMap(map: MapRoster.Map)
	self._map = map
end

function KaijuService:AssignRolesForRound(
	activeCityCount: number
): (Player?, { Player }, { Player }, { string })
	self._activeCityCount = math.max(1, activeCityCount)
	local players = PlayerReadiness.GetReady()
	-- Whoever had no room last time goes first.
	local place = {} :: { [Player]: number }
	for index, player in players do
		place[player] = index - 100 * (self._satOut[player] or 0)
	end
	table.sort(players, function(a, b)
		return place[a] < place[b]
	end)
	local candidates = {} :: { ShuffleBag.Candidate }
	local diceCandidates = {} :: { string }
	local isSwap, wouldDefend = false, 0
	for _, player in players do
		isSwap = isSwap or self._swaps[player] == true
		wouldDefend += if self._kaijuOptOut[player] == true then 1 else 0
	end
	-- One pressed SWAP SIDES and the other PLAY AGAIN, so both asked to defend.
	local mustDraw = isSwap and #players == 2 and wouldDefend == 2
	for _, player in players do
		local optOut = self._kaijuOptOut[player] == true and not mustDraw
		table.insert(candidates, {
			id = player.UserId,
			optOut = optOut,
		})
		if not optOut then
			table.insert(diceCandidates, player.DisplayName)
		end
	end

	-- When everybody would rather defend, nobody is drawn and the computer
	-- plays the kaiju. That is also how one person can defend a city alone.
	local everyoneOptedOut = #candidates > 0
	for _, candidate in candidates do
		everyoneOptedOut = everyoneOptedOut and candidate.optOut
	end
	if self._drawnUserId then
		-- The last draw was redone before its round began, so nobody used a turn.
		if Players:GetPlayerByUserId(self._drawnUserId) then
			self._shuffleBag:Return(self._drawnUserId)
		end
		self._drawnUserId = nil
	end
	local pickedUserId = if everyoneOptedOut then nil else self._shuffleBag:Draw(candidates)
	self._drawnUserId = pickedUserId
	local kaijuPlayer: Player? = nil
	local defenders = {} :: { Player }
	local spectators = {} :: { Player }

	-- Anyone still loading, or happy in the lobby, watches.
	for _, player in Players:GetPlayers() do
		if not PlayerReadiness.IsReady(player) then
			self:_setRole(player, PlayerRole.Spectator)
			table.insert(spectators, player)
		end
	end
	for _, player in players do
		if pickedUserId and player.UserId == pickedUserId and not kaijuPlayer then
			kaijuPlayer = player
			self:_setRole(player, PlayerRole.Kaiju)
		elseif #defenders < Config.Round.MaxDefenders then
			table.insert(defenders, player)
			self:_setRole(player, PlayerRole.Human)
		else
			table.insert(spectators, player)
			self:_setRole(player, PlayerRole.Spectator)
		end
	end
	self._pending = spectators

	return kaijuPlayer, defenders, spectators, diceCandidates
end

-- Whether there is room for one more commander in the round being played.
function KaijuService:CanJoinRound(player: Player): boolean
	if not self._roundActive or self._roles[player] ~= PlayerRole.Spectator then
		return false
	end
	local commanders = 0
	for _, role in self._roles do
		if role == PlayerRole.Human then
			commanders += 1
		end
	end
	return commanders < Config.Round.MaxDefenders
end

-- Puts somebody who was watching into the round. Their city is already theirs.
function KaijuService:JoinRound(player: Player)
	self:_setRole(player, PlayerRole.Human)
	local wait = (self._owedUntil[player.UserId] or 0) - workspace:GetServerTimeNow()
	if wait <= 0 then
		task.spawn(function()
			self:_loadCharacter(player)
		end)
		return
	end
	-- They left while they were down. Going through the lobby does not shorten that.
	player:SetAttribute(RespawnRules.Attribute, self._owedUntil[player.UserId])
	local body = player.Character
	if body then
		player.Character = nil
		body:Destroy()
	end
	task.delay(wait, function()
		if
			self._roundActive
			and self._roles[player] == PlayerRole.Human
			and not player.Character
		then
			self:_loadCharacter(player)
		end
	end)
end

function KaijuService:_rememberWait(player: Player)
	local back = player:GetAttribute(RespawnRules.Attribute)
	self._owedUntil[player.UserId] = if type(back) == "number" then back else nil
end

function KaijuService:SetReturnCityProvider(provider: (player: Player) -> string)
	self._takeReturnCity = provider
end

-- Takes somebody out of the battle and back to the lobby. Whoever is left plays on;
-- without its kaiju the round is over. Returns the part they had.
function KaijuService:LeaveRound(player: Player): Role?
	local role = self._roles[player]
	if not self._roundActive or (role ~= PlayerRole.Kaiju and role ~= PlayerRole.Human) then
		return nil
	end
	self:_setRole(player, PlayerRole.Spectator)
	self:_rememberWait(player)
	player:SetAttribute(RespawnRules.Attribute, nil)
	player:SetAttribute(RespawnRules.CityAttribute, nil)
	player:SetAttribute(KaijuRoster.ActiveAttribute, nil)
	task.spawn(function()
		self:_loadCharacter(player)
	end)
	return role
end

-- Applies to the kaiju that the coming round brings.
function KaijuService:SetHealthScale(scale: number)
	self._healthScale = scale
end

function KaijuService:SetActiveCityCount(count: number)
	self._activeCityCount = math.max(1, count)
end

-- From here on nobody is sent away to wait: the results are on their screen.
function KaijuService:MarkDecided()
	self._isDecided = true
end

function KaijuService:SetRoundActive(active: boolean)
	self._roundActive = active
	self._isDecided = false
	table.clear(self._timesDown)
	table.clear(self._owedUntil)
	if active then
		self._drawnUserId = nil
		table.clear(self._swaps)
		local before = self._satOut
		self._satOut = {}
		for _, player in self._pending do
			if PlayerReadiness.IsReady(player) then
				self._satOut[player] = (before[player] or 0) + 1
			end
		end
		self._speedMultiplier = 1
		self._rampageSpeed = 1
		self._sprint, self._wantsSprint = KaijuSprint.New(), false
		self._staggeredUntil = 0
		self._steadyUntil = 0
		self._flooredAt = -math.huge
		self._roundKind = self:GetRoundKind()
	else
		if self._roundKind and not self._kaijuPlayer then
			self._aiKindIndex += 1
		end
		self._roundKind = nil
	end
	if self._kaijuPlayer then
		self._kaijuPlayer:SetAttribute(
			KaijuRoster.ActiveAttribute,
			if self._roundKind then self._roundKind.id else nil
		)
	end
	-- Everyone is loaded side by side, so one slow connection does not hold up
	-- the rest for longer than the limit below.
	local waiting = 0
	for _, player in Players:GetPlayers() do
		if not active then
			self:_setRole(player, PlayerRole.Spectator)
		end
		waiting += 1
		task.spawn(function()
			self:_loadCharacter(player)
			waiting -= 1
		end)
	end
	local deadline = os.clock() + LOAD_WAIT_SECONDS
	while waiting > 0 and os.clock() < deadline do
		task.wait()
	end
end

-- The living body of whoever is the kaiju this round, player or computer.
function KaijuService:_kaijuHumanoid(): Humanoid?
	local kaijuPlayer = self._kaijuPlayer
	if kaijuPlayer then
		local character = kaijuPlayer.Character
		return if character then character:FindFirstChildOfClass("Humanoid") else nil
	end
	local _, humanoid = KaijuLocator.Ai()
	return humanoid
end

function KaijuService:HealKaiju(fraction: number, bonusMaxHealth: number?)
	local humanoid = if self._roundActive then self:_kaijuHumanoid() else nil
	if humanoid and humanoid.Health > 0 then
		if bonusMaxHealth and bonusMaxHealth > 0 then
			humanoid.MaxHealth += bonusMaxHealth
		end
		local amount = humanoid.MaxHealth * math.clamp(fraction, 0, 1)
		-- The computer's, back from a beating, does not get all of it back (RetreatRules).
		local body = humanoid.Parent
		local ceiling = body and body:GetAttribute(RetreatRules.CeilingAttribute)
		local most = humanoid.MaxHealth * (if type(ceiling) == "number" then ceiling else 1)
		humanoid.Health = math.max(humanoid.Health, math.min(most, humanoid.Health + amount))
	end
end

-- Nothing hurts a player's kaiju while it watches itself evolve (EvolveScene).
function KaijuService:Shelter()
	local player = self:GetKaijuPlayer()
	local character = if player then player.Character else nil
	if not character then
		return
	end
	local shelter = Instance.new("ForceField")
	shelter.Name = "EvolveShelter"
	shelter.Visible = false
	shelter.Parent = character
	Debris:AddItem(shelter, EconomyContract.EvolveShelterSeconds)
end

-- Told of every commander who goes down while the round is still open, and how many
-- seconds they had been back for.
function KaijuService:SetCommanderDownCallback(onCommanderDown: (
	player: Player,
	character: Model,
	backFor: number
) -> ())
	self._onCommanderDown = onCommanderDown
end

function KaijuService:SetKaijuSpeedMultiplier(multiplier: number)
	if self._roundActive then
		self._speedMultiplier = math.clamp(multiplier, 0.5, 2)
		self:_applySpeed()
	end
end

-- A broken weak spot, or a bomb, nearly stops the kaiju for a moment.
function KaijuService:Stagger(seconds: number?)
	self._staggeredUntil =
		math.max(self._staggeredUntil, os.clock() + (seconds or WeakSpotContract.StaggerSeconds))
	self:_applySpeed()
end

-- Whether something may take the controls out of its player's hands for this long now, or has
-- to leave it at the damage because something else has only just done so. Nobody plays the
-- computer's kaiju, so that takes everything.
function KaijuService:TryStop(seconds: number): boolean
	local now = os.clock()
	if not self._kaijuPlayer then
		return true
	elseif now < self._steadyUntil then
		return false
	end
	self._steadyUntil = now + seconds + WeakSpotContract.SteadySeconds
	return true
end

-- Whether a blow that does not stop it may still shove it: not while it is down, nor while it
-- has only just been. Asking does not start the clock.
function KaijuService:CanBePushed(body: Model): boolean
	if WeakSpotContract.IsDown(body, workspace:GetServerTimeNow()) then
		return false
	end
	return not self._kaijuPlayer or os.clock() >= self._steadyUntil
end

-- Takes its feet from under it, if it is on them and has not just been down.
function KaijuService:TryFloor(body: Model, backwards: boolean): boolean
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	local now = os.clock()
	if
		not humanoid
		or humanoid.Health <= 0
		or not WeakSpotContract.Floors(
			now - self._flooredAt,
			humanoid.FloorMaterial ~= Enum.Material.Air
		)
		or not self:TryStop(WeakSpotContract.FallSeconds)
	then
		return false
	end
	self._flooredAt = now
	body:SetAttribute(WeakSpotContract.FellBackAttribute, backwards)
	body:SetAttribute(
		WeakSpotContract.DownUntilAttribute,
		workspace:GetServerTimeNow() + WeakSpotContract.FallSeconds
	)
	self:_applySpeed()
	return true
end

-- Fire from gunships makes it wade. Several at once are no worse than one.
function KaijuService:Slow()
	self._slowedUntil = os.clock() + UnitContract.GunshipSlowSeconds
end

function KaijuService:SetRampageSpeed(multiplier: number)
	self._rampageSpeed = multiplier
	self:_applySpeed()
end

-- Its player has pressed the button to run, or let go of it. Whether it does run, and for how
-- long, is for KaijuSprint to say.
function KaijuService:SetSprint(player: Player, wants: boolean)
	if player == self._kaijuPlayer then
		self._wantsSprint = wants
	end
end

function KaijuService:_stepSprint(dt: number)
	local player = self._kaijuPlayer
	local character = if player then player.Character else nil
	local humanoid = if self._roundActive then self:_kaijuHumanoid() else nil
	if not character or not humanoid then
		return
	end
	local root = humanoid.RootPart
	local speed = if root then (root.AssemblyLinearVelocity * Vector3.new(1, 0, 1)).Magnitude else 0
	local before = self._sprint.running
	local running = KaijuSprint.Step(
		self._sprint,
		self._wantsSprint,
		speed > KaijuSprint.Moving and humanoid.Health > 0,
		dt,
		root ~= nil and WorldPlan.IsClearOfCities(root.Position, KaijuRest.Margin)
	)
	if running ~= before then
		character:SetAttribute(KaijuSprint.Attribute, running or nil)
		self:_applySpeed()
	end
end

-- Walking speed depends on where the kaiju is: it strides out in the open.
function KaijuService:_applySpeed()
	local humanoid = if self._roundActive then self:_kaijuHumanoid() else nil
	local root = if humanoid then humanoid.RootPart else nil
	if not humanoid or not root or humanoid.Health <= 0 then
		return
	end
	local base = if self._kaijuPlayer
		then Config.StarterKaiju.WalkSpeed
		else Config.AiKaiju.WalkSpeed
	local stride = if WorldPlan.IsOpenCountry(root.Position, Config.KaijuStride.SettlementMargin)
		then Config.KaijuStride.OpenCountryMultiplier
		else 1
	local stagger = if os.clock() - self._flooredAt < WeakSpotContract.FallSeconds
		then 0
		elseif os.clock() < self._staggeredUntil then WeakSpotContract.StaggerSpeed
		else 1
	local slow = if os.clock() < self._slowedUntil then UnitContract.GunshipSlow else 1
	-- The computer kaiju runs at units that are hurting it, and both kinds run at
	-- the same speed: a slow one would never reach a tank that is backing away.
	-- Open country is already a run, so the two do not add up.
	local pace = tonumber(humanoid:GetAttribute(KaijuLocator.PaceAttribute)) or 1
	local walk = self:GetRoundKind().speed
	local gait = math.max(walk * stride, if pace > 1 then math.max(walk, 1) * pace else 0)
	local sprint = if self._sprint.running then KaijuSprint.Boost else 1
	local speed = base * gait * self._speedMultiplier * self._rampageSpeed * stagger * slow * sprint
	if math.abs(humanoid.WalkSpeed - speed) > 0.1 then
		humanoid.WalkSpeed = speed
	end
	-- Its own device holds it back during an attack, and has to know what to go back to.
	if humanoid:GetAttribute(KaijuSprint.PaceAttribute) ~= speed then
		humanoid:SetAttribute(KaijuSprint.PaceAttribute, speed)
	end
end

function KaijuService:GetKaijuHealth(): (number?, number?)
	local humanoid = self:_kaijuHumanoid()
	if humanoid then
		return humanoid.Health, humanoid.MaxHealth
	end
	return nil, nil
end

-- What this round's kaiju starts with; more cities mean more guns against it.
function KaijuService:GetStartingKaijuHealth(): number
	local base = Config.Round.KaijuHealthBase
		+ math.max(0, self._activeCityCount - 1) * Config.Round.KaijuHealthPerExtraCity
	return math.round(base * self:GetRoundKind().health * self._healthScale)
end

function KaijuService:GetKaijuPlayer(): Player?
	return self._kaijuPlayer
end

function KaijuService:_assignInitialRole(player: Player): Role
	if not self._roundActive then
		self:_setRole(player, PlayerRole.Spectator)
		return PlayerRole.Spectator
	end
	if not Config.MixedScale.Enabled then
		self:_setRole(player, PlayerRole.Kaiju)
		return PlayerRole.Kaiju
	end
	-- Mid-round joiners spawn safely in the Command Overlook until the next
	-- shuffle-bag roll so they never disrupt an active city assignment.
	self:_setRole(player, PlayerRole.Spectator)
	return PlayerRole.Spectator
end

function KaijuService:_promoteHumanIfNeeded()
	-- Active-round Kaiju disconnects end the round cleanly via RoundService
	-- rather than pulling a human defender out of their city.
end

function KaijuService:_configureCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local rootPart = character:WaitForChild("HumanoidRootPart", 10)
	if
		not humanoid
		or not humanoid:IsA("Humanoid")
		or not rootPart
		or not rootPart:IsA("BasePart")
	then
		warn(`[KaijuService] Character for {player.Name} is incomplete`)
		return
	end
	-- They may have left, or been given another body, while this one loaded.
	if player.Parent ~= Players or player.Character ~= character then
		return
	end

	local role = self._roles[player] or self:_assignInitialRole(player)
	if
		role == PlayerRole.Human
		and self._roundActive
		and (self._owedUntil[player.UserId] or 0) > workspace:GetServerTimeNow() + 0.1
	then
		-- The body for the lobby, which had not finished loading when they came back.
		player.Character = nil
		character:Destroy()
		return
	end
	character:SetAttribute(PlayerRole.Attribute, role)
	self:_assignCharacterCollisionGroup(character, role)
	local passiveHealthScript = character:FindFirstChild("Health")
	if passiveHealthScript and passiveHealthScript:IsA("BaseScript") then
		passiveHealthScript.Enabled = false
	end

	if role == PlayerRole.Kaiju and self._roundActive then
		-- It has to be on the threat marker and the map from across the island.
		character.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
		local kind = self:GetRoundKind()
		KaijuRig.Size(character, kind.id, 0)
		character:SetAttribute(KaijuRoster.CharacterAttribute, kind.id)
		KaijuRig.Dress(character, kind.id)
		KaijuRig.AddContactHull(character, rootPart)
		if not KaijuRig.PlaceAtSpawn(character, rootPart, "KaijuSpawn") then
			return
		end
		humanoid.MaxHealth = self:GetStartingKaijuHealth()
		humanoid.BreakJointsOnDeath = false
		humanoid.WalkSpeed = Config.StarterKaiju.WalkSpeed * kind.speed
		-- Roblox's own jump does not lift a character this size. The kaiju has one of
		-- ours, and with none here its dead button is gone from touch screens as well.
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
		humanoid.CameraOffset =
			Vector3.new(0, Config.StarterKaiju.CameraFocusHeight + kind.cameraRise, 0)
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Subject
		humanoid.NameDisplayDistance = 0
		humanoid.HealthDisplayDistance = Config.Combat.HumanFireRange
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
		player.CameraMinZoomDistance = Config.StarterKaiju.CameraMinZoom
		player.CameraMaxZoomDistance = Config.StarterKaiju.CameraMaxZoom
	elseif role == PlayerRole.Human and self._roundActive then
		character:SetAttribute(KaijuRoster.CharacterAttribute, nil)
		-- Each commander deploys in their own city, or in one they are off to help.
		local cityId = if self._takeReturnCity
			then self._takeReturnCity(player)
			else player:GetAttribute("AssignedCityId")
		local world = workspace:FindFirstChild(Config.Prototype.WorldName)
		local citySpawn = `HumanSpawn_{cityId}`
		if
			not KaijuRig.PlaceAtSpawn(
				character,
				rootPart,
				if world and world:FindFirstChild(citySpawn) then citySpawn else "HumanSpawn",
				self:_startPlace(cityId)
			)
		then
			return
		end
		self._backAt[player.UserId] = os.clock()
		humanoid.MaxHealth = Config.Human.MaxHealth
		humanoid.WalkSpeed = Config.Human.WalkSpeed
		humanoid.CameraOffset = Vector3.new(0, Config.Human.CameraFocusHeight, 0)
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		humanoid.NameDisplayDistance = 80
		humanoid.HealthDisplayDistance = 100
		JetpackModel.Wear(character)
		HelmetModel.Wear(character)
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
		player.CameraMinZoomDistance = Config.Human.CameraMinZoom
		player.CameraMaxZoomDistance = Config.Human.CameraMaxZoom
		local ff = Instance.new("ForceField")
		ff.Name = "SpawnProtection"
		ff.Visible = false
		ff.Parent = character
		task.delay(Config.Round.SpawnProtectionSeconds, function()
			if ff.Parent then
				ff:Destroy()
			end
		end)
	else
		-- Spectator / Command Overlook staging avatar.
		character:SetAttribute(KaijuRoster.CharacterAttribute, nil)
		local lobbySpawn = if self._getLobbySpawn then self._getLobbySpawn() else nil
		if lobbySpawn then
			local targetPos = lobbySpawn.Position + Vector3.new(0, 4, 0)
			rootPart.CFrame = CFrame.lookAt(targetPos, targetPos + lobbySpawn.CFrame.LookVector)
			rootPart.AssemblyLinearVelocity = Vector3.zero
			rootPart.AssemblyAngularVelocity = Vector3.zero
		else
			KaijuRig.PlaceAtSpawn(character, rootPart, "HumanSpawn")
		end
		humanoid.MaxHealth = Config.Human.MaxHealth
		humanoid.WalkSpeed = Config.Human.WalkSpeed
		humanoid.CameraOffset = Vector3.new(0, Config.Human.CameraFocusHeight, 0)
		player.CameraMinZoomDistance = Config.Human.CameraMinZoom
		player.CameraMaxZoomDistance = Config.Human.CameraMaxZoom
	end
	humanoid.Health = humanoid.MaxHealth
	player:SetAttribute(RespawnRules.Attribute, nil)
	StreamHold.Begin(player, character, rootPart)

	local charConns = self._characterConnections[character]
	if not charConns then
		charConns = {}
		self._characterConnections[character] = charConns
	end
	table.insert(
		charConns,
		humanoid.Died:Once(function()
			if self._roles[player] == PlayerRole.Kaiju and self._roundActive then
				if self._onKaijuDefeated then
					self._onKaijuDefeated()
				end
				KaijuRig.Topple(character, rootPart)
				return
			end
			local delaySeconds = 2
			if
				self._roundActive
				and not self._isDecided
				and self._roles[player] == PlayerRole.Human
			then
				local times = (self._timesDown[player.UserId] or 0) + 1
				self._timesDown[player.UserId] = times
				if self._onCommanderDown then
					self._onCommanderDown(
						player,
						character,
						os.clock() - (self._backAt[player.UserId] or -math.huge)
					)
				end
				local commanders = 0
				for _, held in self._roles do
					commanders += if held == PlayerRole.Human then 1 else 0
				end
				delaySeconds = RespawnRules.Wait(times, commanders)
				player:SetAttribute(
					RespawnRules.Attribute,
					workspace:GetServerTimeNow() + delaySeconds
				)
			end
			task.delay(delaySeconds, function()
				-- A new round may have given them another body in the meantime.
				local current = player.Character
				if
					not self._stopped
					and player.Parent == Players
					and (current == nil or current == character)
				then
					self:_loadCharacter(player)
				end
			end)
		end)
	)

	self._onControlGranted(player)
end

-- Told where in a city a commander is put down as a round starts, if that is not its hub.
function KaijuService:SetStartPlaceProvider(provider: (cityId: any) -> CFrame?)
	self._getStartPlace = provider
end

function KaijuService:_startPlace(cityId: any): CFrame?
	local away = if type(cityId) == "string" then SafeSpawn.Find(cityId) else nil
	if away or not self._getStartPlace then
		return away
	end
	return self._getStartPlace(cityId)
end

function KaijuService:_loadCharacter(player: Player)
	if self._stopped or player.Parent ~= Players then
		return
	end
	if self._loadingPlayers[player] then
		-- Their role may have changed since that load began, so go again after it.
		self._reloadPlayers[player] = true
		return
	end

	self._loadingPlayers[player] = true
	local succeeded, message
	repeat
		self._reloadPlayers[player] = nil
		succeeded, message = pcall(function()
			player:LoadCharacterAsync()
		end)
	until not self._reloadPlayers[player] or self._stopped or player.Parent ~= Players
	self._loadingPlayers[player] = nil
	self._reloadPlayers[player] = nil

	if not succeeded and not self._stopped and player.Parent == Players then
		warn(`[KaijuService] Failed to load {player.Name}: {message}`)
	end
end

function KaijuService:_watchPlayer(player: Player)
	self:_assignInitialRole(player)
	local pConns = {} :: { RBXScriptConnection }
	self._playerConnections[player] = pConns
	table.insert(
		pConns,
		player.CharacterAppearanceLoaded:Connect(function(character)
			-- Only once it wears the kaiju: on the command deck they are still themselves.
			if character:GetAttribute(KaijuRoster.CharacterAttribute) then
				KaijuRig.HideAvatar(character)
			end
		end)
	)
	table.insert(
		pConns,
		player.CharacterRemoving:Connect(function(character)
			self:_cleanupCharacterConnections(character)
		end)
	)

	table.insert(
		pConns,
		player.CharacterAdded:Connect(function(character)
			task.defer(function()
				self:_configureCharacter(player, character)
			end)
		end)
	)

	if player.Character then
		task.defer(function()
			self:_configureCharacter(player, player.Character :: Model)
		end)
	else
		task.defer(function()
			self:_loadCharacter(player)
		end)
	end
end

function KaijuService:Start()
	self._stopped = false
	self:_configureCollisionGroups()
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			local now = os.clock()
			self:_stepSprint(dt)
			if Config.World.LivingIsland and now >= self._nextStrideCheckAt then
				self._nextStrideCheckAt = now + 0.25
				self:_applySpeed()
			end
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerAdded:Connect(function(player)
			self:_watchPlayer(player)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			local previousRole = self._roles[player]
			local pConns = self._playerConnections[player]
			if pConns then
				for _, conn in pConns do
					conn:Disconnect()
				end
				self._playerConnections[player] = nil
			end
			if player.Character then
				self:_cleanupCharacterConnections(player.Character)
			end
			self._loadingPlayers[player] = nil
			self:_rememberWait(player)
			self._reloadPlayers[player] = nil
			self._roles[player] = nil
			self._kaijuOptOut[player] = nil
			self._swaps[player] = nil
			self._satOut[player] = nil
			self._shuffleBag:Remove(player.UserId)
			if self._kaijuPlayer == player then
				self._kaijuPlayer = nil
				if self._roundActive and self._onKaijuDisconnected then
					self._onKaijuDisconnected()
				end
			elseif previousRole == PlayerRole.Human and self._roundActive then
				if self._onDefenderRemoved then
					self._onDefenderRemoved(player)
				end
			end
		end)
	)

	for _, player in Players:GetPlayers() do
		self:_watchPlayer(player)
	end
end

function KaijuService:Stop()
	self._stopped = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, pConns in self._playerConnections do
		for _, conn in pConns do
			conn:Disconnect()
		end
	end
	table.clear(self._playerConnections)
	for character in self._characterConnections do
		self:_cleanupCharacterConnections(character)
	end
	table.clear(self._loadingPlayers)
	table.clear(self._roles)
	table.clear(self._kaijuOptOut)
	self._kaijuPlayer = nil
	self._roundActive = false
end

return KaijuService
