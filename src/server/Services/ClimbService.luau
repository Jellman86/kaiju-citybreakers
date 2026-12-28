--!strict

-- Commanders hanging on to a kaiju's back (ClimbRules). The server says who gets hold of
-- it, keeps their body there, and lets go of it again; every device draws them on the back
-- it can see (ClimbController). However it ends, it ends in `_letGo`.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BodyThrow = require(ReplicatedStorage.Shared.BodyThrow)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local FlightRules = require(ReplicatedStorage.Shared.FlightRules)
local Flights = require(script.Parent.Parent.World.Flights)
local FreeBody = require(script.Parent.Parent.World.FreeBody)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local Launch = require(script.Parent.Parent.World.Launch)
local LastBlow = require(script.Parent.Parent.World.LastBlow)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local SafeDescent = require(script.Parent.Parent.World.SafeDescent)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VehicleDrive = require(ReplicatedStorage.Shared.VehicleDrive)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)

type Ride = {
	player: Player,
	character: Model,
	humanoid: Humanoid,
	root: BasePart,
	kaiju: Model,
	spot: BasePart,
	hold: number,
	since: number,
	movedAt: number,
	shaken: boolean,
	letGo: boolean,
	-- They have stuck their bomb to it.
	hasSet: boolean,
}
type Bomb = { kaiju: Model, player: Player, blowsAt: number }
export type Callbacks = {
	getKaijuDamageMultiplier: () -> number,
	stagger: (seconds: number) -> (),
	-- A bomb has gone off on its back.
	onBomb: (player: Player, damage: number) -> (),
	-- It has thrown somebody off before they had set theirs.
	onShaken: () -> (),
}

local ATTRIBUTE = ClimbRules.Attribute
-- Every device draws it for itself; this only has to be near.
local MOVE_SECONDS = 0.1
local LOOK_SECONDS = 0.5
-- Out from its back before they are let go of, or they would come down inside it. In a
-- street there is often a wall that near, so this goes round it, or less far.
local CLEAR = { 9, 5 }
local CLEAR_DEGREES = { 0, 40, -40, 80, -80 }
local BODY_ROOM = Vector3.new(3, 5, 3)

local ClimbService = {}
ClimbService.__index = ClimbService

function ClimbService.new(
	remote: RemoteEvent,
	roundService: any,
	combatService: any,
	callbacks: Callbacks
)
	return setmetatable({
		_callbacks = callbacks,
		_bomb = nil :: Bomb?,
		_remote = remote,
		_roundService = roundService,
		_combatService = combatService,
		_rides = {} :: { [Player]: Ride },
		-- When the kaiju was last paid for getting rid of each of them.
		_paidAt = {} :: { [Player]: number },
		_prompt = nil :: ProximityPrompt?,
		-- The back of the kaiju there is now.
		_kaiju = nil :: Model?,
		_spot = nil :: BasePart?,
		_lookedAt = -math.huge,
		-- When the computer's kaiju has had enough, and whether it has said so.
		_shakesAt = math.huge,
		_hasWarned = false,
		_random = Random.new(),
		_connections = {} :: { RBXScriptConnection },
	}, ClimbService)
end

local function backOf(kaiju: Model): BasePart?
	for _, part in kaiju:GetDescendants() do
		if
			part:IsA("BasePart")
			and part:GetAttribute(WeakSpotContract.Attribute.Id) == ClimbRules.SpotId
		then
			return part
		end
	end
	return nil
end

local function putShield(character: Model)
	local shield = Instance.new("ForceField")
	shield.Name = "ClimbShield"
	shield.Visible = false
	shield.Parent = character
	task.delay(ClimbRules.ShieldSeconds, shield.Destroy, shield)
end

-- The body of somebody who could get hold of something now, or nil.
local function freeBody(player: Player, mayFly: boolean?): (Model?, Humanoid?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not character
		or not humanoid
		or not root
		or not root:IsA("BasePart")
		or humanoid.Health <= 0
		or humanoid.SeatPart
		or not PlayerRole.IsHuman(player)
		or not VehicleContract.IsOnFoot(player)
		or not FreeBody.Is(character, root, mayFly)
	then
		return nil, nil, nil
	end
	return character, humanoid, root
end

-- Where they come off: behind the kaiju, and never inside or beyond a wall.
local function clearAir(ride: Ride): Vector3
	local from, out = ride.root.Position, ride.spot.CFrame.ZVector * Vector3.new(1, 0, 1)
	if not ride.spot.Parent or out.Magnitude < 0.01 then
		return from
	end
	local ignored = { ride.kaiju } :: { Instance }
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignored, player.Character)
		end
	end
	local rays = VehicleDrive.Params(ignored)
	rays.RespectCanCollide = true
	rays.IgnoreWater = true
	local around = OverlapParams.new()
	around.FilterType = Enum.RaycastFilterType.Exclude
	around.FilterDescendantsInstances = ignored
	around.RespectCanCollide = true
	around.MaxParts = 1
	-- From the glow, since the place they hang may be in the wall itself.
	local spot = ride.spot.Position
	for _, distance in CLEAR do
		for _, degrees in CLEAR_DEGREES do
			local way = CFrame.Angles(0, math.rad(degrees), 0):VectorToWorldSpace(out.Unit)
			local at = from + way * distance
			if
				not workspace:Raycast(spot, at - spot, rays)
				and #workspace:GetPartBoundsInBox(CFrame.new(at), BODY_ROOM, around) == 0
			then
				return at
			end
		end
	end
	return from
end

function ClimbService:_freeHold(): number?
	local taken = {} :: { [number]: boolean }
	for _, ride in self._rides do
		taken[ride.hold] = true
	end
	for hold = 1, ClimbRules.Holds do
		if not taken[hold] then
			return hold
		end
	end
	return nil
end

function ClimbService:_count(kaiju: Model)
	local count, setsIn = 0, math.huge
	for _, ride in self._rides do
		if ride.kaiju == kaiju then
			count += 1
			if not ride.hasSet then
				setsIn = math.min(setsIn, ride.since + ClimbRules.SetSeconds - os.clock())
			end
		end
	end
	kaiju:SetAttribute(ATTRIBUTE.Riders, if count > 0 then count else nil)
	kaiju:SetAttribute(
		ATTRIBUTE.SetsAt,
		if setsIn < math.huge and not self._bomb then workspace:GetServerTimeNow() + setsIn else nil
	)
end

function ClimbService:_setBomb(ride: Ride, clock: number)
	ride.hasSet = true
	self._bomb = {
		kaiju = ride.kaiju,
		player = ride.player,
		blowsAt = clock + ClimbRules.FuseSeconds,
	}
	ride.kaiju:SetAttribute(
		ATTRIBUTE.BlowsAt,
		workspace:GetServerTimeNow() + ClimbRules.FuseSeconds
	)
	self:_count(ride.kaiju)
end

-- Off it goes, or it is thrown away with the kaiju or the round it belonged to.
function ClimbService:_stepBomb(clock: number)
	local bomb = self._bomb :: Bomb?
	if not bomb then
		return
	end
	local kaiju = bomb.kaiju
	local humanoid = kaiju:FindFirstChildOfClass("Humanoid")
	local isFit = self._roundService:GetPhase() == "Active"
		and kaiju:IsDescendantOf(workspace)
		and humanoid ~= nil
		and humanoid.Health > 0
	if isFit and clock < bomb.blowsAt then
		return
	end
	self._bomb = nil
	kaiju:SetAttribute(ATTRIBUTE.BlowsAt, nil)
	if not isFit or not humanoid then
		return
	end
	kaiju:SetAttribute(ATTRIBUTE.Blew, workspace:GetServerTimeNow())
	for _, ride in table.clone(self._rides) do
		if ride.kaiju == kaiju then
			self:_letGo(ride, "Shaken")
		end
	end
	local damage = LastBlow.Strike(
		humanoid,
		humanoid.MaxHealth
			* ClimbRules.BombShare
			* math.min(1, self._callbacks.getKaijuDamageMultiplier()),
		"Bomb",
		bomb.player
	)
	if humanoid.Health > 0 then
		self._callbacks.stagger(ClimbRules.BombStagger)
	end
	if bomb.player.Parent == Players then
		self._callbacks.onBomb(bomb.player, damage)
	end
end

function ClimbService:_back(): (Model?, BasePart?)
	local kaiju = KaijuLocator.Character()
	local spot = self._spot :: BasePart?
	if kaiju ~= self._kaiju or not spot or not spot:IsDescendantOf(workspace) then
		self._kaiju = kaiju
		spot = if kaiju then backOf(kaiju) else nil
		self._spot = spot
	end
	return kaiju, spot
end

-- Whether they could hang on to it, were they there.
function ClimbService:_mayHold(player: Player): boolean
	local kaiju = KaijuLocator.Character()
	local humanoid = kaiju and kaiju:FindFirstChildOfClass("Humanoid")
	local restsUntil = player:GetAttribute(ATTRIBUTE.RestsUntil)
	return self._rides[player] == nil
		and self:_freeHold() ~= nil
		and self._roundService:GetPhase() == "Active"
		and PlayerRole.IsHuman(player)
		and humanoid ~= nil
		and humanoid.Health > 0
		and not (type(restsUntil) == "number" and workspace:GetServerTimeNow() < restsUntil)
end

-- Everything that `_grab` asks for: their body and a place to hold on, or nil. `more` is how
-- much further away they may be than somebody who reaches for the prompt.
function ClimbService:_canGrab(
	player: Player,
	kaiju: Model,
	spot: BasePart,
	more: number,
	mayFly: boolean
): (Model?, Humanoid?, BasePart?, number?)
	local character, humanoid, root = freeBody(player, mayFly)
	local hold = self:_freeHold()
	if
		not hold
		or not character
		or not humanoid
		or not root
		or not self:_mayHold(player)
		or KaijuLocator.Character() ~= kaiju
		or (root.Position - spot.Position).Magnitude
			> ClimbRules.Reach + ClimbRules.ReachSlack + spot.Size.Magnitude / 2 + more
	then
		return nil, nil, nil, nil
	end
	return character, humanoid, root, hold
end

-- Out of the air and on to its back. The caller has seen to it that they are near enough.
function ClimbService:_catch(character: Model): boolean
	local player = Players:GetPlayerFromCharacter(character)
	local kaiju, spot = self:_back()
	local more = FlightRules.GraceSeconds * LaunchRules.MaximumSpeed
	-- Before their flight ends, because that cannot be undone and tells them they are saved.
	if
		not player
		or not kaiju
		or not spot
		or self:_canGrab(player, kaiju, spot, more, true) ~= character
	then
		return false
	end
	Launch.Steady(character)
	self:_grab(player, kaiju, spot, more)
	local isOn = self._rides[player] ~= nil
	if not isOn then
		-- Should it fail all the same, they can at least walk.
		Launch.HandBack(character)
	end
	return isOn
end

-- A press while they are flying. Whoever was as good as knocked out is moved by the server,
-- which knows when they are near. Anybody else is where their own device says.
function ClimbService:GrabFlying(player: Player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 or Flights.Press(character) then
		return
	end
	local middle = BodyThrow.Middle(character)
	local _, spot = self:_back()
	if
		character:GetAttribute(LaunchRules.TumbleAttribute) ~= nil
		-- Whoever has just rammed it is on their way across the city, and starts beside it.
		and character:GetAttribute(LaunchRules.ClearedAttribute) == nil
		and middle
		and spot
		and FlightRules.IsNear(middle.Position, spot.Position, ClimbRules.ReachSlack)
	then
		self:_catch(character)
	end
end

function ClimbService:_grab(player: Player, kaiju: Model, spot: BasePart, more: number?)
	local now = workspace:GetServerTimeNow()
	local character, humanoid, root, hold = self:_canGrab(player, kaiju, spot, more or 0, false)
	if not character or not humanoid or not root or not hold then
		return
	end
	local isFirst = next(self._rides) == nil
	root.Anchored = true
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	local owner = Players:GetPlayerFromCharacter(kaiju)
	local ride: Ride = {
		player = player,
		character = character,
		humanoid = humanoid,
		root = root,
		kaiju = kaiju,
		spot = spot,
		hold = hold,
		since = os.clock(),
		movedAt = -math.huge,
		shaken = false,
		letGo = false,
		hasSet = false,
	}
	self._rides[player] = ride
	character:SetAttribute(ATTRIBUTE.Hold, hold)
	character:SetAttribute(ATTRIBUTE.Since, now)
	-- Last, because this is what every device waits for.
	character:SetAttribute(ATTRIBUTE.On, if owner then owner.UserId else KaijuLocator.AiUserId)
	self:_count(kaiju)
	if isFirst and not owner then
		self._shakesAt = os.clock()
			+ self._random:NextNumber(ClimbRules.AiPatience.Min, ClimbRules.AiPatience.Max)
		self._hasWarned = false
	end
end

function ClimbService:_letGo(ride: Ride, how: ClimbRules.End)
	local player, character, root = ride.player, ride.character, ride.root
	if self._rides[player] ~= ride then
		return
	end
	self._rides[player] = nil
	for _, name in { ATTRIBUTE.On, ATTRIBUTE.Since, ATTRIBUTE.Hold } do
		character:SetAttribute(name, nil)
	end
	if ride.kaiju.Parent then
		self:_count(ride.kaiju)
	end
	player:SetAttribute(
		ATTRIBUTE.RestsUntil,
		workspace:GetServerTimeNow()
			+ (if ride.hasSet then ClimbRules.BombRestSeconds else ClimbRules.RestSeconds)
	)
	self._roundService:RecordFeat(player, "Ridden", os.clock() - ride.since)
	if not root:IsDescendantOf(workspace) then
		return
	end
	local out = if ride.spot.Parent then ride.spot.CFrame.ZVector else Vector3.zero
	root.CFrame = CFrame.new(clearAir(ride)) * root.CFrame.Rotation
	root.Anchored = false
	root.AssemblyLinearVelocity = Vector3.zero
	root.AssemblyAngularVelocity = Vector3.zero
	if
		player.Parent == Players
		and player.Character == character
		and root:CanSetNetworkOwnership()
	then
		root:SetNetworkOwner(player)
	end
	if ride.humanoid.Health <= 0 then
		return
	elseif how == "Shaken" then
		Launch.Strike(
			character,
			ride.humanoid,
			-- It is a ride and not an end: they are meant to get up and tell of it.
			math.min(ClimbRules.ShakeDamage, math.max(0, ride.humanoid.Health - 1)),
			ride.kaiju:GetPivot().Position,
			"Buck",
			out
		)
	else
		SafeDescent.Begin(character, false)
	end
	putShield(character)
end

function ClimbService:_isFit(ride: Ride): boolean
	local kaijuHumanoid = ride.kaiju:FindFirstChildOfClass("Humanoid")
	return self._roundService:GetPhase() == "Active"
		and ride.spot:IsDescendantOf(workspace)
		and kaijuHumanoid ~= nil
		and kaijuHumanoid.Health > 0
		and ride.player.Parent == Players
		and ride.player.Character == ride.character
		and ride.root:IsDescendantOf(workspace)
		and ride.humanoid.Health > 0
		and PlayerRole.IsHuman(ride.player)
		and VehicleContract.IsOnFoot(ride.player)
end

function ClimbService:_step(clock: number)
	for _, ride in table.clone(self._rides) do
		local ends = ClimbRules.Ends({
			fit = self:_isFit(ride),
			heldFor = clock - ride.since,
			shaken = ride.shaken,
			letGo = ride.letGo,
		})
		if ends then
			self:_letGo(ride, ends)
			continue
		elseif not ride.hasSet and ClimbRules.HasSet(clock - ride.since, self._bomb ~= nil) then
			self:_setBomb(ride, clock)
		end
		if clock - ride.movedAt >= MOVE_SECONDS then
			ride.movedAt = clock
			ride.root.CFrame = CFrame.new(
				(ride.spot.CFrame * ClimbRules.Place(ride.hold, ride.spot.Size)).Position
			) * ride.root.CFrame.Rotation
		end
	end
end

-- Nobody's thumb is on the computer's kaiju, so this decides when it has had enough.
function ClimbService:_stepAi(clock: number)
	if self._shakesAt == math.huge then
		return
	end
	local model, _, root = KaijuLocator.Ai()
	if not model or not root or next(self._rides) == nil then
		self._shakesAt = math.huge
	elseif WeakSpotContract.IsDown(model, workspace:GetServerTimeNow()) then
		-- On its hands and knees it cannot do anything about it.
		self._shakesAt = math.max(self._shakesAt, clock + ClimbRules.AiWarnSeconds)
	elseif not self._hasWarned and clock >= self._shakesAt - ClimbRules.AiWarnSeconds then
		self._hasWarned = true
		self._combatService:AiRoar(root)
	elseif clock >= self._shakesAt then
		self._shakesAt = math.huge
		self._combatService:AiShakeOff(model)
	end
end

-- The way up, on whichever body the kaiju has now.
function ClimbService:_offer()
	local kaiju, spot = self:_back()
	local prompt = self._prompt :: ProximityPrompt?
	if prompt and kaiju and prompt:IsDescendantOf(kaiju) then
		return
	elseif prompt then
		prompt:Destroy()
		self._prompt = nil
	end
	if not kaiju or not spot then
		return
	end
	local made = Instance.new("ProximityPrompt")
	made.Name = ClimbRules.PromptName
	made.ActionText = "Grab hold"
	made.ObjectText = "The kaiju's back"
	made.KeyboardKeyCode = Enum.KeyCode.E
	made.GamepadKeyCode = Enum.KeyCode.ButtonX
	made.HoldDuration = 0
	made.MaxActivationDistance = ClimbRules.Reach
	made.RequiresLineOfSight = false
	made.Style = Enum.ProximityPromptStyle.Custom
	made.Parent = spot
	made.Triggered:Connect(function(player)
		self:_grab(player, kaiju, spot)
	end)
	self._prompt = made
end

-- Something shook its whole body. Whoever is on it goes flying.
function ClimbService:Shake(kaiju: Model)
	local now = os.clock()
	local isInTime = false
	for _, ride in self._rides do
		local heldFor = now - ride.since
		if ride.kaiju == kaiju and not ride.shaken and heldFor >= ClimbRules.SettleSeconds then
			ride.shaken = true
			local paidAt = self._paidAt[ride.player] or -math.huge
			if not ride.hasSet and ClimbRules.IsWorthPaying(heldFor, now - paidAt) then
				self._paidAt[ride.player] = now
				isInTime = true
			end
		end
	end
	if isInTime then
		self._callbacks.onShaken()
	end
end

-- Somebody is leaving the round or the game, or is taken to another city.
function ClimbService:ReleasePlayer(player: Player)
	local ride = self._rides[player]
	if ride then
		self:_letGo(ride, "Over")
	end
	if player.Character then
		Launch.Cancel(player.Character)
	end
end

function ClimbService:_releaseAll()
	for _, ride in table.clone(self._rides) do
		self:_letGo(ride, "Over")
	end
	self._shakesAt = math.huge
end

-- The kaiju evolves. Nobody stays on it, but a bomb that is set stays set: it waits until
-- there is nothing to shelter the kaiju from it any more.
function ClimbService:LetGrow(shelterSeconds: number)
	self:_releaseAll()
	local bomb = self._bomb :: Bomb?
	if bomb then
		bomb.blowsAt = math.max(bomb.blowsAt, os.clock() + shelterSeconds + 0.3)
		bomb.kaiju:SetAttribute(
			ATTRIBUTE.BlowsAt,
			workspace:GetServerTimeNow() + bomb.blowsAt - os.clock()
		)
	end
end

function ClimbService:Clear()
	self:_releaseAll()
	table.clear(self._paidAt)
	local bomb = self._bomb :: Bomb?
	if bomb then
		self._bomb = nil
		bomb.kaiju:SetAttribute(ATTRIBUTE.BlowsAt, nil)
	end
end

function ClimbService:Start()
	Flights.SetClimb({
		back = function()
			return self:_back()
		end,
		mayHold = function(player)
			return self:_mayHold(player)
		end,
		catch = function(character)
			return self:_catch(character)
		end,
	})
	table.insert(
		self._connections,
		self._remote.OnServerEvent:Connect(function(player)
			local ride = self._rides[player]
			-- Kept, a press that was meant for the jetpack would drop them a moment later.
			if ride and ClimbRules.CanLetGo(os.clock() - ride.since) then
				ride.letGo = true
			end
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			self:ReleasePlayer(player)
			self._paidAt[player] = nil
		end)
	)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function()
			local clock = os.clock()
			if clock - self._lookedAt >= LOOK_SECONDS then
				self._lookedAt = clock
				self:_offer()
			end
			if next(self._rides) then
				self:_step(clock)
				self:_stepAi(clock)
			end
			self:_stepBomb(clock)
		end)
	)
end

function ClimbService:Stop()
	self:Clear()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
end

return ClimbService
