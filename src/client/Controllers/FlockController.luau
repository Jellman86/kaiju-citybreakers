--!strict

-- Birds. A kaiju walking past sends flocks bursting out of the trees, and gulls wheel
-- over the harbour. Every player's own device flies them; the server knows nothing
-- about them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local InView = require(script.Parent.Parent.InView)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Realm = require(script.Parent.Parent.World.Realm)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local RoarVisual = require(script.Parent.Parent.Effects.RoarVisual)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type Bird = {
	body: MeshPart,
	left: MeshPart,
	right: MeshPart,
	-- From the pivot of each to its middle, which never changes.
	bodyBack: CFrame,
	leftBack: CFrame,
	rightBack: CFrame,
	-- Its place in the flock, and how its wings are timed.
	place: Vector3,
	phase: number,
	beat: number,
	last: Vector3,
}
type Flock = {
	birds: { Bird },
	position: Vector3,
	velocity: Vector3,
	turn: number,
	age: number,
	life: number,
	-- Gulls circle here for good; a startled flock has no home.
	home: Vector3?,
	radius: number,
	pace: number,
	-- Time gone by since it last moved.
	wait: number,
}

local FlockController = {}
FlockController.__index = FlockController

local STARTLE_REACH = 95
local STARTLE_CLOCK = 0.2
-- One tree in this many has birds in it.
local NESTING = 0.3
local MOST_STARTLED = 54
local FLOCK = NumberRange.new(5, 9)
local SEEN_FROM = 900
local GULLS = 6
local GULL_RANGE = 700
-- Birds further off than this are specks, and move less often.
local FAR_BIRDS = 350
local FAR_SECONDS = 0.06
-- Wide enough for a flock that has opened out.
local FLOCK_REACH = 34
local PARKED = CFrame.new(0, -4000, 0)
local FEATHERS = {
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(150, 132, 118),
	Color3.fromRGB(96, 100, 116),
	Color3.fromRGB(236, 206, 150),
}
local GULL = Color3.fromRGB(255, 255, 255)

function FlockController.new(cityDecorController: any)
	local self = setmetatable({}, FlockController)
	self._decor = cityDecorController
	self._folder = nil :: Folder?
	self._flocks = {} :: { Flock }
	self._spare = {} :: { Bird }
	self._startled = {} :: { [BasePart]: boolean }
	self._count = 0
	self._parts = {} :: { BasePart }
	self._frames = {} :: { CFrame }
	self._clock = 0
	self._random = Random.new()
	self._gullSpots = {} :: { Vector3 }
	self._gulls = {} :: { [number]: Flock }
	self._connection = nil :: RBXScriptConnection?
	return self
end

function FlockController:_bird(color: Color3): Bird
	local bird = table.remove(self._spare) :: Bird?
	if not bird then
		local function piece(name: string): MeshPart
			local part = PropPieces.Place(name, PARKED, self._folder)
			part.CastShadow = false
			return part
		end
		local body, left, right = piece("Bird"), piece("BirdWingLeft"), piece("BirdWingRight")
		bird = {
			body = body,
			left = left,
			right = right,
			bodyBack = body.PivotOffset:Inverse(),
			leftBack = left.PivotOffset:Inverse(),
			rightBack = right.PivotOffset:Inverse(),
			place = Vector3.zero,
			phase = 0,
			beat = 0,
			last = Vector3.zero,
		}
	end
	local made = bird :: Bird
	for _, part in { made.body, made.left, made.right } do
		local sheet = part:FindFirstChildOfClass("SurfaceAppearance")
		if sheet then
			sheet.Color = color
		end
	end
	self._count += 1
	return made
end

function FlockController:_release(flock: Flock)
	for _, bird in flock.birds do
		bird.body.CFrame, bird.left.CFrame, bird.right.CFrame = PARKED, PARKED, PARKED
		table.insert(self._spare, bird)
	end
	self._count -= #flock.birds
end

function FlockController:_gather(
	position: Vector3,
	velocity: Vector3,
	count: number,
	spread: number,
	color: Color3
): Flock
	local random = self._random
	local birds = {} :: { Bird }
	for _ = 1, count do
		local bird = self:_bird(color)
		bird.place = random:NextUnitVector() * Vector3.new(spread, spread * 0.45, spread)
		bird.phase = random:NextNumber(0, 6.28)
		bird.beat = random:NextNumber(15, 20)
		bird.last = position
		table.insert(birds, bird)
	end
	local flock: Flock = {
		birds = birds,
		position = position,
		velocity = velocity,
		turn = random:NextNumber(-0.35, 0.35),
		age = 0,
		life = random:NextNumber(11, 15),
		home = nil,
		radius = 0,
		pace = 1,
		wait = 0,
	}
	table.insert(self._flocks, flock)
	return flock
end

-- Sends up the birds of the trees a kaiju has just come near.
function FlockController:_startle(cameraPosition: Vector3)
	for tree in self._startled do
		if not tree.Parent then
			self._startled[tree] = nil
		end
	end
	if Realm.Get() ~= WorldPlan.Island then
		return
	end
	local character = KaijuLocator.Character()
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) then
		return
	end
	local giant = root.Position
	if (giant - cameraPosition).Magnitude > SEEN_FROM then
		return
	end
	self:_flush(giant, STARTLE_REACH, false)
end

-- A roar sends up birds from trees that are already empty as well: they had come back.
function FlockController:_flush(giant: Vector3, reach: number, isRoar: boolean)
	local random = self._random
	self._decor:VisitTrees(giant, reach, function(tree: BasePart)
		if (self._startled[tree] and not isRoar) or self._count >= MOST_STARTLED then
			return
		end
		self._startled[tree] = true
		if random:NextNumber() > NESTING then
			return
		end
		local from = tree.Position + Vector3.new(0, tree.Size.Y * 0.3, 0)
		local away = (from - giant) * Vector3.new(1, 0, 1)
		away = if away.Magnitude > 1 then away.Unit else Vector3.xAxis
		local heading = CFrame.Angles(0, random:NextNumber(-0.7, 0.7), 0):VectorToWorldSpace(away)
		Sfx.Play("Wings", from)
		self:_gather(
			from,
			heading * random:NextNumber(26, 34) + Vector3.new(0, 24, 0),
			random:NextInteger(FLOCK.Min, FLOCK.Max),
			11,
			FEATHERS[random:NextInteger(1, #FEATHERS)]
		)
	end)
end

function FlockController:_updateGulls(cameraPosition: Vector3)
	for index, spot in self._gullSpots do
		local near = (spot - cameraPosition).Magnitude < GULL_RANGE
		local flock = self._gulls[index]
		if near and not flock then
			flock = self:_gather(spot, Vector3.xAxis, GULLS, 26, GULL)
			flock.home = spot
			flock.radius = 60 + index * 9
			flock.pace = if index % 2 == 0 then 0.3 else -0.26
			-- They glide more than they flap.
			for _, bird in flock.birds do
				bird.beat = self._random:NextNumber(4, 6)
			end
			self._gulls[index] = flock
		elseif flock and not near then
			self._gulls[index] = nil
			local at = table.find(self._flocks, flock)
			if at then
				table.remove(self._flocks, at)
			end
			self:_release(flock)
		end
	end
end

local function advance(flock: Flock, dt: number)
	flock.age += dt
	local home = flock.home
	if home then
		local angle = flock.age * flock.pace
		flock.position = home
			+ Vector3.new(
				math.cos(angle) * flock.radius,
				math.sin(flock.age * 0.31) * 9,
				math.sin(angle) * flock.radius
			)
		return
	end
	-- Up steeply at first, then levelling off and wheeling round.
	local level = flock.velocity * Vector3.new(1, 0, 1)
	local climb = math.max(flock.velocity.Y - 9 * dt, 5)
	level = CFrame.Angles(0, flock.turn * dt, 0):VectorToWorldSpace(level)
	flock.velocity = level * (1 + 0.05 * dt) + Vector3.new(0, climb, 0)
	flock.position += flock.velocity * dt
end

function FlockController:_step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	self._clock += dt
	if self._clock > STARTLE_CLOCK then
		self._clock = 0
		self:_startle(camera.CFrame.Position)
		self:_updateGulls(camera.CFrame.Position)
	end
	if #self._flocks == 0 then
		return
	end
	local eye, view = camera.CFrame.Position, InView.Of(camera)
	local parts, frames = self._parts, self._frames
	table.clear(parts)
	table.clear(frames)
	for index = #self._flocks, 1, -1 do
		local flock = self._flocks[index]
		flock.wait += dt
		local offset = flock.position - eye
		if
			flock.wait < FAR_SECONDS
			and (offset.Magnitude > FAR_BIRDS or not InView.Sees(view, offset, FLOCK_REACH))
		then
			continue
		end
		local elapsed = flock.wait
		flock.wait = 0
		advance(flock, elapsed)
		if not flock.home and flock.age > flock.life then
			table.remove(self._flocks, index)
			self:_release(flock)
			continue
		end
		-- They leave the tree together and spread out as they climb.
		local open = if flock.home then 1 else 1 - math.exp(-flock.age * 1.3)
		for _, bird in flock.birds do
			local sway = flock.age * 0.9 + bird.phase
			local at = flock.position
				+ bird.place * open
				+ Vector3.new(math.sin(sway) * 2, math.sin(sway * 1.7) * 1.4, math.cos(sway) * 2)
			local moved = at - bird.last
			bird.last = at
			local facing = if moved.Magnitude > 0.01
				then moved.Unit
				else bird.body.CFrame.LookVector
			local frame = CFrame.lookAt(at, at + facing)
			bird.phase += elapsed * bird.beat
			local lift = math.sin(bird.phase) * (if flock.home then 0.3 else 0.85)
			table.insert(parts, bird.body)
			table.insert(frames, frame * bird.bodyBack)
			table.insert(parts, bird.left)
			table.insert(frames, frame * CFrame.Angles(0, 0, -lift) * bird.leftBack)
			table.insert(parts, bird.right)
			table.insert(frames, frame * CFrame.Angles(0, 0, lift) * bird.rightBack)
		end
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function FlockController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "LocalBirds"
	folder.Parent = workspace
	self._folder = folder
	local harbour = WorldPlan.CityById("AzureHarbour")
	if harbour then
		for index, offset in
			{
				Vector3.new(420, 74, -250),
				Vector3.new(500, 92, 130),
				Vector3.new(300, 80, -560),
			}
		do
			self._gullSpots[index] = Vector3.new(harbour.center.X, 0, harbour.center.Z) + offset
		end
	end
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self:_step(math.min(dt, 0.1))
	end)
	RoarVisual.OnRoar(function(origin)
		local camera = workspace.CurrentCamera
		if
			self._folder
			and Realm.Get() == WorldPlan.Island
			and camera
			and (origin - camera.CFrame.Position).Magnitude < SEEN_FROM
		then
			self:_flush(origin, RoarRules.BirdReach, true)
		end
	end)
end

function FlockController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return FlockController
