--!strict

-- The mines in the streets (MineRules): who may lay one, what sets it off and what that does.
-- A mine is only a place on the ground here. Nothing in the world has to touch anything, and
-- while there are none this does nothing at all.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LastBlow = require(script.Parent.Parent.World.LastBlow)
local MathValidation = require(ReplicatedStorage.Shared.MathValidation)
local MinePlacement = require(ReplicatedStorage.Shared.MinePlacement)
local MineRules = require(ReplicatedStorage.Shared.MineRules)
local MineShape = require(ReplicatedStorage.Shared.World.MineShape)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local LOOK_SECONDS = 0.1
local FLAT = Vector3.new(1, 0, 1)
local ATTRIBUTE = MineRules.Attribute
-- However many commanders there are.
local MOST_MINES = 40

type Mine = {
	model: Model,
	at: Vector3,
	owner: Player?,
	armedAt: number,
	-- When it goes off, once something has trodden on it.
	burstsAt: number?,
	-- Whether the computer's kaiju has noticed it, and for how long it has walked round it.
	isSeen: boolean,
	steeredFor: number,
}

type Callbacks = {
	trySpend: (player: Player, cost: number) -> boolean,
	getKaijuDamageMultiplier: () -> number,
	-- The kaiju was hurt by this much. Whoever's mine it was gets so many points.
	onHurt: (owner: Player?, damage: number, points: number) -> (),
	stagger: (seconds: number) -> (),
	getPack: () -> { any },
	loseYoung: (id: string) -> (),
}

local MineService = {}
MineService.__index = MineService

function MineService.new(remote: RemoteEvent, callbacks: Callbacks)
	return setmetatable({
		_remote = remote,
		_callbacks = callbacks,
		_mines = {} :: { Mine },
		_row = {} :: MineRules.Row,
		-- How much of its health mines have cost the kaiju this round, and how many of each
		-- player's have done so.
		_spent = 0,
		_paid = {} :: { [Player]: number },
		_folder = nil :: Folder?,
		_random = Random.new(),
		_clock = 0,
		_connections = {} :: { RBXScriptConnection },
	}, MineService)
end

function MineService:_remove(mine: Mine)
	local index = table.find(self._mines, mine)
	if index then
		table.remove(self._mines, index)
	end
	mine.model:Destroy()
end

function MineService:Clear()
	for _, mine in self._mines do
		mine.model:Destroy()
	end
	table.clear(self._mines)
	table.clear(self._row)
	table.clear(self._paid)
	self._spent = 0
end

function MineService:_lay(owner: Player?, at: Vector3)
	local folder = self._folder
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "Mines"
		folder.Parent = Workspace
		self._folder = folder
	end
	local model = MineShape.Build(WorldPlan.RegionAt(at.X) == WorldPlan.Deep)
	-- Turned any old way, so that a row of them does not look stamped.
	model:PivotTo(CFrame.new(at) * CFrame.Angles(0, self._random:NextNumber(0, math.pi), 0))
	model:SetAttribute(ATTRIBUTE.OwnerUserId, if owner then owner.UserId else 0)
	model:SetAttribute(ATTRIBUTE.ArmedAt, Workspace:GetServerTimeNow() + MineRules.ArmSeconds)
	model.Parent = folder
	CollectionService:AddTag(model, MineRules.Tag)
	table.insert(self._mines, {
		model = model,
		at = at,
		owner = owner,
		armedAt = os.clock() + MineRules.ArmSeconds,
		burstsAt = nil,
		isSeen = self._random:NextInteger(1, MineRules.SeenOneIn) == 1,
		steeredFor = 0,
	})
end

-- When a player has laid all they may, the one that has lain longest in a city they have left
-- behind. It makes way for a new one.
function MineService:_spare(player: Player): Mine?
	local own, oldest = 0, nil :: Mine?
	local cityId = player:GetAttribute("AssignedCityId")
	for _, mine in self._mines do
		if mine.owner == player then
			own += 1
			local city = WorldPlan.CityAt(mine.at)
			if not oldest and (not city or city.cityId ~= cityId) then
				oldest = mine
			end
		end
	end
	return if own >= MineRules.MostEach then oldest else nil
end

-- Asked for by a player who is on foot in an active round; TurretPlacementService has seen to
-- that, and to how often.
function MineService:Place(player: Player, requested: any)
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if
		not MathValidation.IsFiniteVector3(requested)
		or not character
		or not humanoid
		or humanoid.Health <= 0
	then
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	local hit = Workspace:Raycast(requested + Vector3.new(0, 14, 0), Vector3.new(0, -32, 0), params)
	if not hit or MinePlacement.Problem(player, character, hit) then
		return
	end
	local spare = self:_spare(player)
	if
		#self._mines - (if spare then 1 else 0) >= MOST_MINES
		or not self._callbacks.trySpend(player, MineRules.Cost)
	then
		return
	end
	if spare then
		self:_remove(spare)
	end
	self:_lay(player, hit.Position)
end

-- The computer's cities have a few of their own, in the middle of their streets.
function MineService:LayFor(cityIds: { string })
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	params.IgnoreWater = true
	for _, cityId in cityIds do
		local city = WorldPlan.CityById(cityId)
		if not city then
			continue
		end
		local places = {} :: { Vector3 }
		for _, street in WorldPlan.Get().streets do
			if street.cityId == cityId then
				table.insert(
					places,
					street.from:Lerp(street.to, self._random:NextNumber(0.25, 0.75))
				)
			end
		end
		self._random:Shuffle(places)
		local laid = {} :: { Vector3 }
		for _, place in places do
			local isApart = ((place - city.center) * FLAT).Magnitude > city.radius * 0.3
			for _, other in laid do
				isApart = isApart and ((place - other) * FLAT).Magnitude > city.radius * 0.4
			end
			if isApart then
				table.insert(laid, place)
				local ground =
					Workspace:Raycast(place + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), params)
				-- The road lies on top of the ground, and is where the plan says.
				local height = if ground then math.max(ground.Position.Y, place.Y) else place.Y
				self:_lay(nil, Vector3.new(place.X, height, place.Z))
				if #laid >= MineRules.ComputersEach then
					break
				end
			end
		end
	end
end

-- Gone, with a bang. `points` is what it has earned, if the kaiju was on it.
function MineService:_burst(mine: Mine, points: number?)
	self:_remove(mine)
	self._remote:FireAllClients({
		at = mine.at,
		hurt = points ~= nil,
		points = points,
		ownerUserId = if mine.owner then mine.owner.UserId else 0,
	})
end

-- Something has come down on the street, or shaken it: every mine that it reaches goes off
-- for nothing.
function MineService:Sweep(reaches: (at: Vector3) -> boolean)
	for index = #self._mines, 1, -1 do
		local mine = self._mines[index]
		if reaches(mine.at) then
			self:_burst(mine)
		end
	end
end

function MineService:_goesOff(mine: Mine, now: number, body: Model?, feet: Vector3?, scale: number)
	local humanoid = if body then body:FindFirstChildOfClass("Humanoid") else nil
	local isCaught = humanoid ~= nil
		and humanoid.Health > 0
		and feet ~= nil
		and body ~= nil
		and body:FindFirstChildOfClass("ForceField") == nil
		and MineRules.IsOn(mine.at, feet, scale, MineRules.BlastShare)
	local owner = mine.owner
	local paid = if owner then self._paid[owner] or 0 else 0
	local share = MineRules.Harm(self._spent)
	local points = MineRules.PointsFor(paid, share)
	self:_burst(mine, if isCaught then points else nil)
	if not isCaught or not humanoid then
		return
	end
	self._spent += share
	local damage = humanoid.MaxHealth
		* share
		* math.min(1, self._callbacks.getKaijuDamageMultiplier())
	if damage > 0 then
		damage = LastBlow.Strike(humanoid, damage, "Mine", owner)
	end
	self._callbacks.stagger(MineRules.StaggerFor(share))
	if owner and points > 0 then
		self._paid[owner] = paid + 1
	end
	if damage > 0 then
		self._callbacks.onHurt(owner, damage, points)
	end
	-- And whatever lies beside it, one after the other.
	for _, other in self._mines do
		if
			not other.burstsAt
			and now >= other.armedAt
			and ((other.at - mine.at) * FLAT).Magnitude <= MineRules.ChainRange
			and MineRules.MayGoOff(self._row, now)
		then
			self:_light(other, now, MineRules.ChainSeconds)
		end
	end
end

function MineService:_light(mine: Mine, now: number, seconds: number)
	table.insert(self._row, now)
	mine.burstsAt = now + seconds
	mine.model:SetAttribute(ATTRIBUTE.Fuse, true)
end

-- Its young run on ahead and find out the hard way.
function MineService:_isTroddenByYoung(mine: Mine, pack: { any }): boolean
	for _, young in pack do
		local root = young.rootPart
		if
			root
			and not young.flies
			and math.abs(root.Position.Y - mine.at.Y) < 14
			and ((root.Position - mine.at) * FLAT).Magnitude <= MineRules.YoungReach
		then
			self._callbacks.loseYoung(young.id)
			return true
		end
	end
	return false
end

local function feetOf(body: Model): Vector3?
	local root = body:FindFirstChild("HumanoidRootPart")
	local humanoid = body:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return root.Position - Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight, 0)
end

function MineService:_look(now: number)
	local body = KaijuLocator.Character()
	local feet = if body then feetOf(body) else nil
	local scale = KaijuForm.Of(body).scale
	-- While it evolves nothing can hurt it, and it would be a waste of a mine.
	local isOpen = body ~= nil and body:FindFirstChildOfClass("ForceField") == nil
	local pack = self._callbacks.getPack()
	for _, mine in table.clone(self._mines) do
		if not table.find(self._mines, mine) then
			continue
		elseif mine.burstsAt then
			if now >= mine.burstsAt then
				self:_goesOff(mine, now, body, feet, scale)
			end
		elseif now < mine.armedAt then
			continue
		elseif self:_isTroddenByYoung(mine, pack) then
			self:_burst(mine)
		elseif
			isOpen
			and feet
			and MineRules.IsOn(mine.at, feet, scale)
			and MineRules.MayGoOff(self._row, now)
		then
			self:_light(mine, now, MineRules.FuseSeconds)
		end
	end
end

-- The way the computer's kaiju walks, bent round the mines it has noticed. It thinks every
-- `seconds`.
function MineService:Steer(feet: Vector3, way: Vector3, scale: number, seconds: number): Vector3
	if #self._mines == 0 then
		return way
	end
	local seen, places = {} :: { Mine }, {} :: { Vector3 }
	for _, mine in self._mines do
		if mine.isSeen and mine.steeredFor < MineRules.SteerSeconds then
			table.insert(seen, mine)
			table.insert(places, mine.at)
		end
	end
	local turned, round = MineRules.Steer(feet, way, places, scale)
	if round then
		seen[round].steeredFor += seconds
	end
	return turned
end

-- Theirs go with them, whether they leave the round or the game. What they have been paid
-- for stays, or going through the lobby would make their mines worth more again.
function MineService:ReleasePlayer(player: Player)
	for index = #self._mines, 1, -1 do
		if self._mines[index].owner == player then
			self:_remove(self._mines[index])
		end
	end
end

function MineService:Start()
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			if #self._mines == 0 then
				return
			end
			self._clock += dt
			if self._clock >= LOOK_SECONDS then
				self._clock = 0
				self:_look(os.clock())
			end
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self:ReleasePlayer(player)
			self._paid[player] = nil
		end)
	)
end

function MineService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:Clear()
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

-- For trying it in Studio: one, live at once, this far ahead of a player's body.
function MineService:Try(player: Player)
	local body = player.Character
	local feet = if body then feetOf(body) else nil
	if body and feet then
		self:_lay(
			if PlayerRole.IsHuman(player) then player else nil,
			feet + body:GetPivot().LookVector * FLAT * 70
		)
	end
end

return MineService
