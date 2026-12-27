--!strict

-- Commanders who make fun of the kaiju (TauntRules): who is at it, when it is over, who got
-- away with it, and that the computer's kaiju hears of it. It does nothing at all while
-- nobody is. Clients only ask; the pose is drawn by each of them from the attribute.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuSight = require(script.Parent.Parent.World.KaijuSight)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TauntRules = require(ReplicatedStorage.Shared.TauntRules)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local LOOK_SECONDS = 0.1
local FLAT = Vector3.new(1, 0, 1)

type Show = {
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	from: Vector3,
	health: number,
	beganAt: number,
	hasCounted: boolean,
}
-- One for each player who has ever done it, until they leave.
type Joker = {
	show: Show?,
	last: string?,
	restsUntil: number,
	dare: TauntRules.Dare,
	-- The body that has to live through it.
	daredAs: Model?,
}

local TauntService = {}
TauntService.__index = TauntService

function TauntService.new(roundService: any, economyService: any, aiKaijuService: any)
	return setmetatable({
		_roundService = roundService,
		_economyService = economyService,
		_aiKaijuService = aiKaijuService,
		_jokers = {} :: { [Player]: Joker },
		_random = Random.new(),
		_isWatching = false,
		_connections = {} :: { RBXScriptConnection },
	}, TauntService)
end

-- Their body, if it stands on its own feet and nothing has hold of it.
local function freeBody(player: Player): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		character
		and humanoid
		and humanoid.Health > 0
		and root
		and root:IsA("BasePart")
		and PlayerRole.IsHuman(player)
		and VehicleContract.IsOnFoot(player)
		and not ClimbRules.IsOn(character)
		and not GrabTarget.IsTaken(character)
		and not LaunchRules.IsFlying(character)
	then
		return character, humanoid, root
	end
	return nil, nil, nil
end

function TauntService:_jokerOf(player: Player): Joker
	local joker: Joker? = self._jokers[player]
	if not joker then
		local made: Joker = {
			show = nil,
			last = nil,
			restsUntil = 0,
			dare = TauntRules.NewDare(),
			daredAs = nil,
		}
		self._jokers[player] = made
		return made
	end
	return joker
end

-- Anything they ask for is checked here; there is nothing in the request to believe.
function TauntService:Request(player: Player, wanted: string?)
	if self._roundService:GetPhase() ~= "Active" then
		return
	end
	local now = os.clock()
	local joker = self:_jokerOf(player)
	local character, humanoid, root = freeBody(player)
	if
		joker.show
		or now < joker.restsUntil
		or not character
		or not humanoid
		or not root
		or root.AssemblyLinearVelocity.Magnitude > TauntRules.StandSpeed
	then
		return
	end
	local kind = wanted or TauntRules.Next(joker.last, self._random:NextNumber())
	joker.last = kind
	joker.restsUntil = now + TauntRules.RestSeconds
	joker.show = {
		character = character,
		humanoid = humanoid,
		root = root,
		from = root.Position,
		health = humanoid.Health,
		beganAt = now,
		hasCounted = false,
	}
	character:SetAttribute(TauntRules.Attribute, kind)
	self:_watch()
end

-- They have something better to do: a shot, or whatever else they asked for.
function TauntService:End(player: Player)
	local joker = self._jokers[player]
	local show = joker and joker.show
	if joker and show then
		joker.show = nil
		show.character:SetAttribute(TauntRules.Attribute, nil)
	end
end

-- Where the kaiju can see it, whoever plays it.
function TauntService:_count(player: Player, joker: Joker, show: Show, now: number)
	local kaiju = KaijuLocator.Character()
	local humanoid = kaiju and kaiju:FindFirstChildOfClass("Humanoid")
	local root = kaiju and kaiju:FindFirstChild("HumanoidRootPart")
	local at = show.root.Position
	if
		not kaiju
		or not humanoid
		or humanoid.Health <= 0
		or not root
		or not root:IsA("BasePart")
		or ((root.Position - at) * FLAT).Magnitude > TauntRules.Reach
		or not KaijuSight.Sees(kaiju, root, show.character, at)
	then
		return
	end
	if TauntRules.Begin(joker.dare, now) then
		joker.daredAs = show.character
	end
	self._aiKaijuService:Tease(player)
end

function TauntService:_step(player: Player, joker: Joker, now: number): boolean
	local show = joker.show
	if show then
		local character = freeBody(player)
		local isFree = character == show.character
		if
			TauntRules.IsOver({
				elapsed = now - show.beganAt,
				moved = (show.root.Position - show.from).Magnitude,
				wasHurt = show.humanoid.Health < show.health - 0.01,
				isFree = isFree,
			})
		then
			self:End(player)
		else
			-- They may be healing meanwhile.
			show.health = show.humanoid.Health
			if not show.hasCounted and now - show.beganAt >= TauntRules.CountsAfter then
				show.hasCounted = true
				self:_count(player, joker, show, now)
			end
		end
	end
	if joker.dare.since then
		local body = joker.daredAs
		local humanoid = body and body:FindFirstChildOfClass("Humanoid")
		local isAlive = body ~= nil
			and player.Character == body
			and humanoid ~= nil
			and humanoid.Health > 0
			and not body:GetAttribute(LaunchRules.FlungAttribute)
		if TauntRules.Settle(joker.dare, now, isAlive) then
			self._economyService:AwardPoints(player, TauntRules.Points)
			self._roundService:RecordFeat(player, "Cheeky")
			player:SetAttribute(TauntRules.CheekyAttribute, workspace:GetServerTimeNow())
		end
	end
	return joker.show ~= nil or joker.dare.since ~= nil
end

-- Looks after everybody who is at it, until nobody is.
function TauntService:_watch()
	if self._isWatching then
		return
	end
	self._isWatching = true
	task.spawn(function()
		local isBusy = true
		while isBusy do
			task.wait(LOOK_SECONDS)
			if self._roundService:GetPhase() ~= "Active" then
				self:Clear()
			end
			isBusy = false
			local now = os.clock()
			for player, joker in self._jokers do
				if self:_step(player, joker, now) then
					isBusy = true
				end
			end
		end
		self._isWatching = false
	end)
end

-- For the start of a round, and its end.
function TauntService:Clear()
	for player, joker in self._jokers do
		self:End(player)
		joker.restsUntil = 0
		joker.dare = TauntRules.NewDare()
		joker.daredAs = nil
		player:SetAttribute(TauntRules.CheekyAttribute, nil)
	end
end

function TauntService:_try(how: any)
	for _, player in Players:GetPlayers() do
		if PlayerRole.IsHuman(player) then
			self:_jokerOf(player).restsUntil = 0
			self:Request(player, if TauntRules.IsKind(how) then how else nil)
		end
	end
end

function TauntService:Start()
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self._jokers[player] = nil
		end)
	)
	if RunService:IsStudio() then
		table.insert(
			self._connections,
			ServerStorage:GetAttributeChangedSignal(TauntRules.TryAttribute):Connect(function()
				local how = ServerStorage:GetAttribute(TauntRules.TryAttribute)
				if how then
					ServerStorage:SetAttribute(TauntRules.TryAttribute, nil)
					self:_try(how)
				end
			end)
		)
	end
end

function TauntService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:Clear()
end

return TauntService
