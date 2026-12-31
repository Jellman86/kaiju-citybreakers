--!strict

-- Bombers, an attack submarine or a warship for a commander who can keep a laser pointer
-- on the kaiju. The count, the aim and the damage are all kept here: a client only says
-- which way it is pointing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LastBlow = require(script.Parent.Parent.World.LastBlow)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local MARK = AirstrikeRules.PlayerAttribute
local ATTRIBUTE = AirstrikeRules.Attribute
local STATE = AirstrikeRules.State
local STEP_SECONDS = 0.1
local FLAT = Vector3.new(1, 0, 1)
-- Half the width of a kaiju, and how much of it stands above or below its middle.
local KAIJU_REACH = 18
local KAIJU_HEIGHT = 55
-- From the last thing it fired, or from when it turned away: long enough for every client
-- to see it off.
local FAREWELL_SECONDS = 7
-- Where a shot is looked for on its way down starts this far over the kaiju.
local SHOT_HEIGHT = 150
-- A ship keeps this much sea under it, along the whole of the way it comes and goes.
local KEEL_ROOM = 48
local PATH = { -520, -390, -260, -130, 0, 130, 260, 390 }
local DOME_ROOM = 90
-- How far from the middle of what is coming down a fist still meets it.
local FIST_REACH = 26

type Strike = {
	record: Configuration,
	kind: AirstrikeRules.Kind,
	heading: Vector3,
	releaseAt: number,
	-- When the laser was last on the kaiju.
	heldAt: number,
	-- How many of its shots the kaiju has knocked away.
	batted: number,
}
-- One that everybody can see coming: where it lands is settled, and it has not yet.
type Shot = {
	player: Player,
	strike: Strike,
	index: number,
	lands: Vector3,
	landsAt: number,
	-- The way to where it comes from, along the ground.
	from: Vector3?,
}
export type Feat = "Batted" | "Sunk"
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
	-- Whether it is taken off its feet, or only pushed.
	onKaijuThrown: (velocity: Vector3, isHard: boolean) -> (),
	-- Something of the size of a torpedo has gone off here.
	onBlast: (position: Vector3) -> (),
	-- The kaiju has knocked shots away, or sunk what fired them.
	onBatted: (feat: Feat) -> (),
	-- The computer's kaiju may have a go at what is coming from there.
	onIncoming: (from: Vector3) -> ()
)
	local self = setmetatable({}, AirstrikeService)
	self._roundService = roundService
	self._enemyService = enemyService
	self._getKaijuDamageMultiplier = getKaijuDamageMultiplier
	self._onKaijuBombed = onKaijuBombed
	self._onCalled = onCalled
	self._onKaijuThrown = onKaijuThrown
	self._onBlast = onBlast
	self._onBatted = onBatted
	self._onIncoming = onIncoming
	self._shots = {} :: { Shot }
	self._random = Random.new()
	self._thrownAt = -math.huge
	self._pointers = {} :: { [Player]: Pointer }
	self._connections = {} :: { RBXScriptConnection }
	self._clock = 0
	self._serial = 0
	-- What is still in the air belongs to the round it was fired in.
	self._round = 0
	-- The kaiju as it was a moment ago, and how fast it has been going since. The
	-- computer's is moved by hand, so its physics velocity is no use.
	self._seen = nil :: Vector3?
	self._velocity = Vector3.zero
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

-- Where a ship can stop with open sea under it and no city's glass in its way.
local function berth(
	kind: AirstrikeRules.Kind,
	kaiju: Vector3,
	heading: Vector3
): AirstrikeRules.Berth?
	local berths = AirstrikeRules.Berths(kind, kaiju, heading)
	local cities = WorldPlan.CitiesOf(WorldPlan.RegionAt(kaiju.X).id)
	local function rises(at: AirstrikeRules.Berth): number
		local lowest = -math.huge
		for _, along in PATH do
			local place = at.place + at.course * along
			lowest = math.max(lowest, WorldPlan.BaseHeight(place.X, place.Z) + KEEL_ROOM - place.Y)
			for _, city in cities do
				local dome = WorldPlan.DomeOf(city)
				if ((place - dome.center) * FLAT).Magnitude < dome.radius + DOME_ROOM then
					lowest = math.max(lowest, dome.center.Y + dome.height + DOME_ROOM - place.Y)
				end
			end
		end
		return lowest
	end
	local best, least = nil :: AirstrikeRules.Berth?, math.huge
	for _, at in berths do
		local lift = rises(at)
		if lift <= 0 then
			return at
		elseif lift < least then
			best, least = at, lift
		end
	end
	-- Hemmed in on every side: over the lowest of what is in the way.
	return if best
		then { place = best.place + Vector3.new(0, least, 0), course = best.course }
		else nil
end

-- They come in over the commander's shoulder, or pull up beyond the kaiju, so whoever
-- called them sees it.
function AirstrikeService:_call(player: Player, pointer: Pointer, kaiju: BasePart, now: number)
	local _, root = living(player.Character)
	local away = if root then (kaiju.Position - root.Position) * FLAT else Vector3.zero
	local heading = if away.Magnitude > 1 then away.Unit else Vector3.zAxis
	local kind = AirstrikeRules.KindIn(WorldPlan.RegionAt(kaiju.Position.X).id)
	self._serial += 1
	local record = Instance.new("Configuration")
	record.Name = `Strike{self._serial}`
	record:SetAttribute(ATTRIBUTE.Kind, kind)
	local stop = berth(kind, kaiju.Position, heading)
	if stop then
		record:SetAttribute(ATTRIBUTE.Station, stop.place)
		record:SetAttribute(ATTRIBUTE.Course, stop.course)
	end
	record:SetAttribute(ATTRIBUTE.State, STATE.Coming)
	record:SetAttribute(ATTRIBUTE.Point, kaiju.Position)
	record:SetAttribute(ATTRIBUTE.Heading, heading)
	record:SetAttribute(
		ATTRIBUTE.LandsAt,
		workspace:GetServerTimeNow()
			+ AirstrikeRules.InboundSeconds
			+ AirstrikeRules.Volley[kind].flight
	)
	record.Parent = self._folder
	pointer.strike = {
		record = record,
		kind = kind,
		heading = heading,
		releaseAt = now + AirstrikeRules.InboundSeconds,
		heldAt = now,
		batted = 0,
	}
	self:_enter(player, pointer, "Inbound", AirstrikeRules.InboundSeconds)
	self._onCalled(player)
end

function AirstrikeService:_close(player: Player, pointer: Pointer, state: string)
	local strike = pointer.strike
	pointer.strike = nil
	if strike then
		strike.record:SetAttribute(ATTRIBUTE.State, state)
		local busy = if state == STATE.Dropped then AirstrikeRules.Lasts(strike.kind) else 0
		task.delay(busy + FAREWELL_SECONDS, function()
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

function AirstrikeService:_burst(shot: Shot)
	local player, position, heading = shot.player, shot.lands, shot.strike.heading
	local kind = shot.strike.kind
	local volley = AirstrikeRules.Volley[kind]
	local kaiju = KaijuLocator.Character()
	local humanoid, root = living(kaiju)
	if humanoid and root then
		local offset = root.Position - position
		if
			(offset * FLAT).Magnitude <= volley.radius + KAIJU_REACH
			and math.abs(offset.Y) <= volley.radius + KAIJU_HEIGHT
		then
			local damage = LastBlow.Strike(
				humanoid,
				AirstrikeRules.KaijuDamage(kind, humanoid.MaxHealth)
					* self._getKaijuDamageMultiplier(),
				"Strike",
				player
			)
			self._onKaijuBombed(player, damage)
			local now = os.clock()
			local share, isHard = AirstrikeRules.ThrowShare(kind, shot.index)
			local isRested = now - self._thrownAt > AirstrikeRules.ThrowRestSeconds
			if humanoid.Health > 0 and (isRested or not isHard) then
				if isHard then
					self._thrownAt = now
				end
				self._onKaijuThrown(AirstrikeRules.Throw(offset, heading, share), isHard)
			end
		end
	end
	if kind == "Submarine" then
		self._onBlast(position)
	end
	for _, target in self._enemyService:GetTargets() do
		if
			target.team ~= PlayerRole.Human
			and (target.rootPart.Position - position).Magnitude <= volley.radius
		then
			self._enemyService:Damage(target.id, volley.unitDamage, player)
		end
	end
end

-- The kaiju has hit out, at `center` and this far round it. Whatever was about to land there
-- goes off in the air, and a torpedo goes back to the submarine it came from. With `facing`
-- it was one fist, that way. Returns how many that were.
function AirstrikeService:Swat(center: Vector3, radius: number, facing: Vector3?): number
	local now = os.clock()
	local before = #self._shots
	for index = before, 1, -1 do
		local shot = self._shots[index]
		local strike = shot.strike
		if
			not AirstrikeRules.CanBat(strike.kind, shot.landsAt - now, facing, shot.from)
			or ((shot.lands - center) * FLAT).Magnitude
				> radius + (if facing then FIST_REACH else 0) + AirstrikeRules.Volley[strike.kind].radius
		then
			continue
		end
		table.remove(self._shots, index)
		strike.record:SetAttribute(
			`{ATTRIBUTE.BatPrefix}{shot.index}`,
			workspace:GetServerTimeNow()
		)
		if strike.kind == "Submarine" then
			self:_return(shot)
		end
	end
	local count = before - #self._shots
	if count > 0 then
		self._onBatted("Batted")
	end
	return count
end

-- It is on its way back. The second of them is the end of the submarine.
function AirstrikeService:_return(shot: Shot)
	local strike, player, round = shot.strike, shot.player, self._round
	strike.batted += 1
	if strike.batted ~= AirstrikeRules.Bat.Sinks then
		return
	end
	task.delay(AirstrikeRules.Bat.BackSeconds, function()
		if self._round ~= round then
			return
		end
		self._onBatted("Sunk")
		local pointer = self._pointers[player]
		if pointer and pointer.phase == "Waiting" then
			local more = AirstrikeRules.SunkCooldownSeconds - AirstrikeRules.CooldownSeconds
			pointer.readyAt += more
			player:SetAttribute(
				MARK.Until,
				workspace:GetServerTimeNow() + pointer.readyAt - os.clock()
			)
		end
	end)
end

-- Settles where one shot comes down, tells everybody, and has it land there.
function AirstrikeService:_settle(player: Player, strike: Strike, index: number, offset: Vector3)
	local _, kaiju = living(KaijuLocator.Character())
	if not kaiju or not kaiju.Parent then
		return
	end
	local volley = AirstrikeRules.Volley[strike.kind]
	local middle = kaiju.Position + AirstrikeRules.Lead(strike.kind, self._velocity) + offset
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { kaiju.Parent }
	params.IgnoreWater = false
	local above = middle + Vector3.new(0, SHOT_HEIGHT, 0)
	local ground = workspace:Raycast(above, Vector3.new(0, -600, 0), params)
	local lands = if ground then ground.Position else middle
	strike.record:SetAttribute(`{ATTRIBUTE.ShotPrefix}{index}`, lands)
	local station = strike.record:GetAttribute(ATTRIBUTE.Station)
	local way = if typeof(station) == "Vector3" then (station - lands) * FLAT else Vector3.zero
	local shot: Shot = {
		player = player,
		strike = strike,
		index = index,
		lands = lands,
		landsAt = os.clock() + volley.warning,
		from = if way.Magnitude > 1 then way.Unit else nil,
	}
	table.insert(self._shots, shot)
	task.delay(volley.warning, function()
		-- Not there any more: the kaiju has knocked it away, or the round is over.
		local at = table.find(self._shots, shot)
		if at then
			table.remove(self._shots, at)
			if self._roundService:GetPhase() == "Active" then
				self:_burst(shot)
			end
		end
	end)
	local bat = AirstrikeRules.Bat
	if strike.kind == "Submarine" and self._random:NextNumber() < bat.AiShare then
		task.delay(volley.warning - bat.AiSeconds, function()
			if table.find(self._shots, shot) then
				self._onIncoming(if typeof(station) == "Vector3" then station else lands)
			end
		end)
	end
end

-- Opens fire. Each shot follows the kaiju until its warning runs out, so that there is
-- always the same time to get out from under it.
function AirstrikeService:_release(player: Player, strike: Strike, kaiju: BasePart)
	strike.record:SetAttribute(ATTRIBUTE.Point, kaiju.Position)
	local volley = AirstrikeRules.Volley[strike.kind]
	local round = self._round
	for index = 1, volley.shots do
		local offset, leaves = AirstrikeRules.Shot(strike.kind, index, strike.heading)
		task.delay(leaves + volley.flight - volley.warning, function()
			if self._round == round and self._roundService:GetPhase() == "Active" then
				self:_settle(player, strike, index, offset)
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

function AirstrikeService:_watch(dt: number)
	local _, kaiju = living(KaijuLocator.Character())
	local before = self._seen
	self._seen = if kaiju then kaiju.Position else nil
	self._velocity = if kaiju and before
		then self._velocity:Lerp((kaiju.Position - before) / dt, 0.4)
		else Vector3.zero
end

function AirstrikeService:_forget(player: Player)
	self._pointers[player] = nil
	for _, name in MARK do
		player:SetAttribute(name, nil)
	end
end

function AirstrikeService:Clear()
	self._round += 1
	table.clear(self._shots)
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
			self:_watch(elapsed)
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
