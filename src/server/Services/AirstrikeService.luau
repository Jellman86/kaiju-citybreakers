--!strict

-- Bombers for a commander who can keep a laser pointer on the kaiju. The count, the
-- aim and the damage are all kept here: a client only says which way it is pointing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)

local MARK = AirstrikeRules.PlayerAttribute
local ATTRIBUTE = AirstrikeRules.Attribute
local STATE = AirstrikeRules.State
local STEP_SECONDS = 0.1
local FLAT = Vector3.new(1, 0, 1)
-- Half the width of a kaiju, and how much of it stands above or below its middle.
local KAIJU_REACH = 11
local KAIJU_HEIGHT = 34
-- Long enough for every client to see the planes off.
local FAREWELL_SECONDS = 9

type Strike = {
	record: Configuration,
	heading: Vector3,
	releaseAt: number,
	-- When the laser was last on the kaiju.
	heldAt: number,
	-- The kaiju as it was a moment ago, and how fast it has been going since.
	seen: Vector3,
	velocity: Vector3,
}
type Pointer = {
	phase: AirstrikeRules.Phase,
	progress: number,
	-- Clock times: when it last sent anything, and when that was on the kaiju.
	usedAt: number,
	onKaijuAt: number,
	readyAt: number,
	strike: Strike?,
}

local AirstrikeService = {}
AirstrikeService.__index = AirstrikeService

function AirstrikeService.new(
	roundService: any,
	enemyService: any,
	getKaijuDamageMultiplier: () -> number,
	onKaijuBombed: (player: Player, amount: number) -> (),
	onCalled: (player: Player) -> (),
	onKaijuThrown: (velocity: Vector3) -> ()
)
	local self = setmetatable({}, AirstrikeService)
	self._roundService = roundService
	self._enemyService = enemyService
	self._getKaijuDamageMultiplier = getKaijuDamageMultiplier
	self._onKaijuBombed = onKaijuBombed
	self._onCalled = onCalled
	self._onKaijuThrown = onKaijuThrown
	self._thrownAt = -math.huge
	self._pointers = {} :: { [Player]: Pointer }
	self._connections = {} :: { RBXScriptConnection }
	self._clock = 0
	self._serial = 0
	-- Bombs still in the air belong to the round they were dropped in.
	self._round = 0
	local folder = Instance.new("Folder")
	folder.Name = AirstrikeRules.FolderName
	folder.Parent = ReplicatedStorage
	self._folder = folder
	return self
end

local function living(character: Model?): (Humanoid?, BasePart?)
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		return humanoid, root
	end
	return nil, nil
end

function AirstrikeService:_pointer(player: Player): Pointer
	local pointer = self._pointers[player]
	if not pointer then
		pointer = {
			phase = "Ready" :: AirstrikeRules.Phase,
			progress = 0,
			usedAt = -math.huge,
			onKaijuAt = -math.huge,
			readyAt = -math.huge,
			strike = nil,
		}
		self._pointers[player] = pointer
	end
	return pointer
end

-- One moment of a commander holding the trigger. Whether they may hold a weapon at
-- all has been checked by whoever calls this.
function AirstrikeService:Paint(
	player: Player,
	character: Model,
	origin: Vector3,
	direction: Vector3,
	range: number
)
	local params = RaycastParams.new()
	params.CollisionGroup = PlayerRole.CollisionGroup.HumanWeaponQuery
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	local hit = workspace:Raycast(origin, direction * range, params)
	local kaiju = KaijuLocator.Character()
	local onKaiju = hit ~= nil
		and kaiju ~= nil
		and living(kaiju) ~= nil
		and hit.Instance:IsDescendantOf(kaiju)
	local pointer = self:_pointer(player)
	pointer.usedAt = os.clock()
	if onKaiju then
		pointer.onKaijuAt = pointer.usedAt
	end
	player:SetAttribute(MARK.Laser, if hit then hit.Position else origin + direction * range)
	player:SetAttribute(MARK.OnKaiju, onKaiju)
end

function AirstrikeService:_enter(
	player: Player,
	pointer: Pointer,
	phase: AirstrikeRules.Phase,
	seconds: number
)
	pointer.phase = phase
	pointer.progress = 0
	pointer.readyAt = os.clock() + seconds
	player:SetAttribute(MARK.Progress, 0)
	player:SetAttribute(MARK.Until, workspace:GetServerTimeNow() + seconds)
	player:SetAttribute(MARK.Phase, phase)
end

-- They come in over the commander's shoulder, so whoever called them sees it.
function AirstrikeService:_call(player: Player, pointer: Pointer, kaiju: BasePart, now: number)
	local _, root = living(player.Character)
	local away = if root then (kaiju.Position - root.Position) * FLAT else Vector3.zero
	local heading = if away.Magnitude > 1 then away.Unit else Vector3.zAxis
	self._serial += 1
	local record = Instance.new("Configuration")
	record.Name = `Strike{self._serial}`
	record:SetAttribute(ATTRIBUTE.State, STATE.Coming)
	record:SetAttribute(ATTRIBUTE.Point, kaiju.Position)
	record:SetAttribute(ATTRIBUTE.Heading, heading)
	record:SetAttribute(
		ATTRIBUTE.LandsAt,
		workspace:GetServerTimeNow() + AirstrikeRules.InboundSeconds + AirstrikeRules.FallSeconds
	)
	record.Parent = self._folder
	pointer.strike = {
		record = record,
		heading = heading,
		releaseAt = now + AirstrikeRules.InboundSeconds,
		heldAt = now,
		seen = kaiju.Position,
		velocity = Vector3.zero,
	}
	self:_enter(player, pointer, "Inbound", AirstrikeRules.InboundSeconds)
	self._onCalled(player)
end

function AirstrikeService:_close(player: Player, pointer: Pointer, state: string)
	local strike = pointer.strike
	pointer.strike = nil
	if strike then
		strike.record:SetAttribute(ATTRIBUTE.State, state)
		task.delay(FAREWELL_SECONDS, function()
			strike.record:Destroy()
		end)
	end
	self:_enter(
		player,
		pointer,
		"Waiting",
		if state == STATE.Dropped
			then AirstrikeRules.CooldownSeconds
			else AirstrikeRules.SpoiledCooldownSeconds
	)
end

function AirstrikeService:_burst(player: Player, position: Vector3, heading: Vector3)
	local kaiju = KaijuLocator.Character()
	local humanoid, root = living(kaiju)
	if humanoid and root then
		local offset = root.Position - position
		if
			(offset * FLAT).Magnitude <= AirstrikeRules.Radius + KAIJU_REACH
			and math.abs(offset.Y) <= AirstrikeRules.Radius + KAIJU_HEIGHT
		then
			local damage = AirstrikeRules.KaijuDamage * self._getKaijuDamageMultiplier()
			humanoid:TakeDamage(damage)
			self._onKaijuBombed(player, damage)
			local now = os.clock()
			if humanoid.Health > 0 and now - self._thrownAt > AirstrikeRules.ThrowRestSeconds then
				self._thrownAt = now
				self._onKaijuThrown(AirstrikeRules.Throw(offset, heading))
			end
		end
	end
	for _, target in self._enemyService:GetTargets() do
		if
			target.team ~= PlayerRole.Human
			and (target.rootPart.Position - position).Magnitude <= AirstrikeRules.Radius
		then
			self._enemyService:Damage(target.id, AirstrikeRules.UnitDamage, player)
		end
	end
end

-- Lets the bombs go. Where each will land is settled now and told to everybody, so
-- the kaiju has the length of the fall to get out from under them.
function AirstrikeService:_release(player: Player, strike: Strike, kaiju: BasePart)
	local middle = kaiju.Position + AirstrikeRules.Lead(strike.velocity)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { kaiju.Parent :: Instance }
	params.IgnoreWater = false
	local record = strike.record
	local round = self._round
	record:SetAttribute(ATTRIBUTE.Point, middle)
	for index = 1, AirstrikeRules.Bombs do
		local offset, delay = AirstrikeRules.Bomb(index, strike.heading)
		local above = middle + offset + Vector3.new(0, AirstrikeRules.Altitude, 0)
		local ground = workspace:Raycast(above, Vector3.new(0, -600, 0), params)
		local lands = if ground then ground.Position else middle + offset
		record:SetAttribute(`{ATTRIBUTE.BombPrefix}{index}`, lands)
		task.delay(AirstrikeRules.FallSeconds + delay, function()
			if self._round == round and self._roundService:GetPhase() == "Active" then
				self:_burst(player, lands, strike.heading)
			end
		end)
	end
end

function AirstrikeService:_step(player: Player, pointer: Pointer, now: number, dt: number)
	if pointer.phase == "Waiting" and now >= pointer.readyAt then
		self:_enter(player, pointer, "Ready", 0)
	end
	local lasing = now - pointer.usedAt < AirstrikeRules.LaserSeconds
	if not lasing and player:GetAttribute(MARK.Laser) ~= nil then
		player:SetAttribute(MARK.Laser, nil)
		player:SetAttribute(MARK.OnKaiju, nil)
	end
	local _, kaiju = living(KaijuLocator.Character())
	local _, commander = living(player.Character)
	local held = commander ~= nil
		and kaiju ~= nil
		and now - pointer.onKaijuAt < AirstrikeRules.LaserSeconds
		and WeaponContract.Equipped(player).kind == "Laser"
	if pointer.phase == "Ready" then
		local progress = AirstrikeRules.Progress(pointer.progress, held, dt)
		if progress ~= pointer.progress then
			pointer.progress = progress
			player:SetAttribute(MARK.Progress, progress)
		end
		if progress >= 1 and kaiju then
			self:_call(player, pointer, kaiju, now)
		end
		return
	end
	local strike = pointer.strike
	if not strike then
		return
	end
	if kaiju then
		-- The computer's kaiju is moved by hand, so its physics velocity is no use.
		strike.velocity = strike.velocity:Lerp((kaiju.Position - strike.seen) / dt, 0.4)
		strike.seen = kaiju.Position
	end
	if held and kaiju then
		strike.heldAt = now
		strike.record:SetAttribute(ATTRIBUTE.Point, kaiju.Position)
	end
	if not kaiju or not commander or now - strike.heldAt > AirstrikeRules.GraceSeconds then
		self:_close(player, pointer, STATE.Spoiled)
	elseif now >= strike.releaseAt then
		self:_release(player, strike, kaiju)
		self:_close(player, pointer, STATE.Dropped)
	end
end

function AirstrikeService:_forget(player: Player)
	self._pointers[player] = nil
	for _, name in MARK do
		player:SetAttribute(name, nil)
	end
end

function AirstrikeService:Clear()
	self._round += 1
	for player in table.clone(self._pointers) do
		self:_forget(player)
	end
	self._folder:ClearAllChildren()
end

function AirstrikeService:Start()
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			self._clock += dt
			if self._clock < STEP_SECONDS then
				return
			end
			local elapsed = self._clock
			self._clock = 0
			if next(self._pointers) == nil then
				return
			elseif self._roundService:GetPhase() ~= "Active" then
				self:Clear()
				return
			end
			local now = os.clock()
			for player, pointer in self._pointers do
				self:_step(player, pointer, now, elapsed)
			end
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			local pointer = self._pointers[player]
			if pointer and pointer.strike then
				pointer.strike.record:Destroy()
			end
			self._pointers[player] = nil
		end)
	)
end

function AirstrikeService:Stop()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:Clear()
end

return AirstrikeService
