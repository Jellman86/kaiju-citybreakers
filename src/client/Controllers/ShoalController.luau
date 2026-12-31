--!strict

-- Fish. Shoals, turtles, rays and jellyfish live round wherever the camera is in The
-- Deep, scatter when a kaiju comes near, and two whales go round the whole map high
-- above. Every player's own device swims them; the server knows nothing about them.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local DeepWater = require(script.Parent.Parent.World.DeepWater)
local InView = require(script.Parent.Parent.InView)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Realm = require(script.Parent.Parent.World.Realm)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type Swimmer = {
	parts: { MeshPart },
	-- From the pivot of each to its middle, which never changes.
	backs: { CFrame },
	place: Vector3,
	phase: number,
	last: Vector3,
	facing: Vector3,
}
type Species = {
	id: string,
	pieces: { string },
	count: NumberRange,
	-- How far apart they keep, how fast they go, and how high over the sea bed.
	spread: number,
	speed: number,
	height: NumberRange,
	scale: NumberRange,
	-- Strokes a second, and how far the body or the wings swing.
	beat: number,
	swing: number,
	tints: { Color3 },
	weight: number,
}
type Shoal = {
	species: Species,
	swimmers: { Swimmer },
	position: Vector3,
	-- The flooded city they are swimming in, if they are.
	cityId: string?,
	heading: number,
	turn: number,
	turnAt: number,
	fright: number,
	flee: Vector3,
	-- Time gone by since they last moved.
	wait: number,
}
type Whale = { body: MeshPart, tail: MeshPart, bodyBack: CFrame, tailBack: CFrame }

local rgb = Color3.fromRGB
local WHITE = rgb(255, 255, 255)
local SPECIES: { Species } = {
	{
		id = "Reef",
		pieces = { "ReefFish" },
		count = NumberRange.new(7, 11),
		spread = 13,
		speed = 11,
		height = NumberRange.new(9, 40),
		scale = NumberRange.new(0.7, 1.2),
		beat = 9,
		swing = 0.3,
		tints = { WHITE, rgb(255, 190, 120), rgb(150, 190, 255), rgb(255, 150, 170) },
		weight = 5,
	},
	{
		id = "Dart",
		pieces = { "DartFish" },
		count = NumberRange.new(11, 16),
		spread = 16,
		speed = 21,
		height = NumberRange.new(24, 90),
		scale = NumberRange.new(0.7, 1),
		beat = 14,
		swing = 0.24,
		tints = { WHITE, rgb(170, 220, 255) },
		weight = 4,
	},
	{
		id = "Turtle",
		pieces = { "Turtle" },
		count = NumberRange.new(1, 2),
		spread = 26,
		speed = 7,
		height = NumberRange.new(14, 46),
		scale = NumberRange.new(0.8, 1.3),
		beat = 2,
		swing = 0.12,
		tints = { WHITE },
		weight = 2,
	},
	{
		id = "Ray",
		pieces = { "Ray", "RayWingLeft", "RayWingRight" },
		count = NumberRange.new(2, 3),
		spread = 26,
		speed = 14,
		height = NumberRange.new(20, 80),
		scale = NumberRange.new(1, 1.7),
		beat = 2.4,
		swing = 0.5,
		tints = { WHITE },
		weight = 2,
	},
	{
		id = "Jelly",
		pieces = { "Jelly_Glow" },
		count = NumberRange.new(4, 7),
		spread = 26,
		speed = 1.6,
		height = NumberRange.new(26, 90),
		scale = NumberRange.new(0.8, 1.7),
		beat = 1.6,
		swing = 0,
		tints = { rgb(255, 150, 214), rgb(140, 210, 255), rgb(196, 160, 255) },
		weight = 2,
	},
}
local SHOALS = 8
local NEAREST, FURTHEST, FORGOTTEN = 130, 420, 620
local FRIGHT_REACH = 130
local FRIGHT_SECONDS = 4
local CHECK_SECONDS = 0.35
local HIDDEN_AT = CFrame.new(0, -4000, 0)
local WHALE_PATH = 1500
local WHALE_HEIGHT = 330
local WHALE_SCALE = 2.4
local WHALE_LAP_SECONDS = 460
local FLAT = Vector3.new(1, 0, 1)
-- A shoal that is out of the picture swims every so many frames.
local UNSEEN_EVERY = 3
-- How far the fish stray from the middle of a shoal, for each stud they keep apart.
local STRAY = 2.4

local ShoalController = {}
ShoalController.__index = ShoalController

function ShoalController.new()
	return setmetatable({
		_folder = nil :: Folder?,
		_shoals = {} :: { Shoal },
		_spare = {} :: { [string]: { Swimmer } },
		_whales = {} :: { Whale },
		_turn = 0,
		_parts = {} :: { BasePart },
		_frames = {} :: { CFrame },
		_random = Random.new(),
		_clock = 0,
		_songAt = 0,
		_connections = {} :: { RBXScriptConnection },
	}, ShoalController)
end

function ShoalController:_swimmer(species: Species): Swimmer
	local spare = self._spare[species.id]
	local swimmer = if spare then table.remove(spare) :: Swimmer? else nil
	if swimmer then
		return swimmer
	end
	local random = self._random
	local scale = random:NextNumber(species.scale.Min, species.scale.Max)
	local parts, backs = {} :: { MeshPart }, {} :: { CFrame }
	for _, piece in species.pieces do
		local part = PropPieces.Place(piece, HIDDEN_AT, self._folder, scale)
		part.CastShadow = false
		if species.id == "Jelly" then
			part.Transparency = 0.3
		end
		table.insert(parts, part)
		table.insert(backs, part.PivotOffset:Inverse())
	end
	return {
		parts = parts,
		backs = backs,
		place = Vector3.zero,
		phase = 0,
		last = Vector3.zero,
		facing = Vector3.zAxis,
	}
end

function ShoalController:_release(shoal: Shoal)
	local id = shoal.species.id
	self._spare[id] = self._spare[id] or {}
	for _, swimmer in shoal.swimmers do
		for _, part in swimmer.parts do
			part.CFrame = HIDDEN_AT
		end
		table.insert(self._spare[id], swimmer)
	end
end

-- In a flooded city they swim above the houses.
local OVER_ROOFS = 100
local UNDER_GLASS = 40

-- How high above the sea bed they have to stay here, and which dome that is under.
-- Nil where there is no water to swim in.
local function waterAt(position: Vector3): (number?, string?)
	local cityId, isFull = DeepWater.DomeAt(position, 0)
	if cityId then
		return if isFull then OVER_ROOFS else nil, cityId
	end
	-- Right by the glass is too near for anything as wide as a shoal.
	return if DeepWater.DomeAt(position, UNDER_GLASS) then nil else 0, nil
end

function ShoalController:_gather(eye: Vector3)
	local random = self._random
	local angle = random:NextNumber(0, math.pi * 2)
	local away = random:NextNumber(NEAREST, FURTHEST)
	local x, z = eye.X + math.cos(angle) * away, eye.Z + math.sin(angle) * away
	local over, cityId = waterAt(Vector3.new(x, 0, z))
	if not over or WorldPlan.CoastDistance(x, z) < 160 then
		return
	end
	local total = 0
	for _, species in SPECIES do
		total += species.weight
	end
	local roll = random:NextNumber(0, total)
	local species = SPECIES[1]
	for _, candidate in SPECIES do
		species = candidate
		roll -= candidate.weight
		if roll <= 0 then
			break
		end
	end
	local height = random:NextNumber(species.height.Min, species.height.Max)
	local position = Vector3.new(x, WorldPlan.BaseHeight(x, z) + over + height, z)
	local tint = species.tints[random:NextInteger(1, #species.tints)]
	local swimmers = {} :: { Swimmer }
	for index = 1, random:NextInteger(species.count.Min, species.count.Max) do
		local swimmer = self:_swimmer(species)
		swimmer.place = if index == 1
			then Vector3.zero
			else random:NextUnitVector() * Vector3.new(1, 0.5, 1) * random:NextNumber(
				species.spread * 0.35,
				species.spread
			)
		swimmer.phase = random:NextNumber(0, 6.28)
		swimmer.last = position + swimmer.place
		for _, part in swimmer.parts do
			local sheet = part:FindFirstChildOfClass("SurfaceAppearance")
			if sheet then
				sheet.Color = tint
			else
				part.Color = tint
			end
		end
		table.insert(swimmers, swimmer)
	end
	table.insert(self._shoals, {
		species = species,
		swimmers = swimmers,
		position = position,
		cityId = cityId,
		heading = random:NextNumber(0, math.pi * 2),
		turn = 0,
		turnAt = 0,
		fright = 0,
		flee = Vector3.zAxis,
		wait = 0,
	})
end

function ShoalController:_check(eye: Vector3)
	for index = #self._shoals, 1, -1 do
		local shoal = self._shoals[index]
		if (shoal.position - eye).Magnitude > FORGOTTEN then
			table.remove(self._shoals, index)
			self:_release(shoal)
		end
	end
	if #self._shoals < SHOALS then
		self:_gather(eye)
	end
	local character = KaijuLocator.Character()
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not (root and root:IsA("BasePart")) then
		return
	end
	for _, shoal in self._shoals do
		local offset = shoal.position - root.Position
		if shoal.fright <= 0 and offset.Magnitude < FRIGHT_REACH and shoal.species.speed > 3 then
			local flat = offset * FLAT
			shoal.fright = FRIGHT_SECONDS
			shoal.flee = if flat.Magnitude > 1 then flat.Unit else Vector3.xAxis
			shoal.heading = math.atan2(shoal.flee.Z, shoal.flee.X)
		end
	end
end

function ShoalController:_swim(shoal: Shoal, dt: number, parts: { BasePart }, frames: { CFrame })
	local species = shoal.species
	local now = os.clock()
	if now > shoal.turnAt then
		shoal.turnAt = now + self._random:NextNumber(3, 7)
		shoal.turn = self._random:NextNumber(-0.3, 0.3)
	end
	shoal.fright = math.max(0, shoal.fright - dt)
	local scared = math.clamp(shoal.fright / FRIGHT_SECONDS, 0, 1)
	shoal.heading += shoal.turn * dt * (1 - scared)
	local ahead = Vector3.new(math.cos(shoal.heading), 0, math.sin(shoal.heading))
	local moved = shoal.position + ahead * species.speed * (1 + scared * 4) * dt
	-- They keep over the sea bed, and on their own side of the glass.
	local over, cityId = waterAt(moved)
	if not over or cityId ~= shoal.cityId then
		shoal.heading += math.pi * 0.5 * dt * 4
	else
		local ground = WorldPlan.BaseHeight(moved.X, moved.Z)
		local floor = ground + over + species.height.Min
		local lift = if moved.Y < floor then (floor - moved.Y) * math.min(1, dt * 2) else 0
		shoal.position = moved + Vector3.new(0, lift + scared * 9 * dt, 0)
	end
	local loose = 1 + scared * 1.1
	for _, swimmer in shoal.swimmers do
		swimmer.phase += dt * species.beat * (1 + scared * 1.4)
		local sway = now * 0.55 + swimmer.place.X * 0.4
		local at = shoal.position
			+ swimmer.place * loose
			+ Vector3.new(
				math.sin(sway) * species.spread * 0.22,
				math.sin(sway * 1.6) * 2,
				math.cos(sway * 0.8) * species.spread * 0.22
			)
		local step = at - swimmer.last
		swimmer.last = at
		if species.id == "Jelly" then
			local bob = math.sin(swimmer.phase) * 1.3
			table.insert(parts, swimmer.parts[1])
			table.insert(frames, CFrame.new(at + Vector3.new(0, bob, 0)))
			continue
		end
		if step.Magnitude > 0.004 then
			swimmer.facing = swimmer.facing:Lerp(step.Unit, math.min(1, dt * 5))
		end
		local frame = CFrame.lookAt(at, at + swimmer.facing)
		local stroke = math.sin(swimmer.phase) * species.swing
		if #swimmer.parts == 3 then
			for index, part in swimmer.parts do
				local swing = if index == 1 then 0 elseif index == 2 then -stroke else stroke
				table.insert(parts, part)
				table.insert(frames, frame * CFrame.Angles(0, 0, swing) * swimmer.backs[index])
			end
		else
			table.insert(parts, swimmer.parts[1])
			table.insert(frames, frame * CFrame.Angles(0, stroke, 0) * swimmer.backs[1])
		end
	end
end

-- Placed by the server's clock, so everybody sees the same whale in the same place.
function ShoalController:_whaleStep(parts: { BasePart }, frames: { CFrame }, eye: Vector3)
	local now = workspace:GetServerTimeNow() % (WHALE_LAP_SECONDS * 100)
	for index, whale in self._whales do
		local angle = (now / WHALE_LAP_SECONDS + index / #self._whales) * math.pi * 2
		local stroke = math.sin(now * 0.9 + index * 2)
		local at = Vector3.new(
			WorldPlan.Deep.originX + math.cos(angle) * WHALE_PATH,
			WHALE_HEIGHT + math.sin(angle * 5) * 40 + stroke * 2,
			math.sin(angle) * WHALE_PATH
		)
		local ahead = Vector3.new(-math.sin(angle), math.cos(angle * 5) * 0.12, math.cos(angle))
		local frame = CFrame.lookAt(at, at + ahead) * CFrame.Angles(stroke * 0.04, 0, 0)
		table.insert(parts, whale.body)
		table.insert(frames, frame * whale.bodyBack)
		table.insert(parts, whale.tail)
		table.insert(
			frames,
			frame
				* CFrame.new(0, 0, 19 * WHALE_SCALE)
				* CFrame.Angles(math.sin(now * 0.9 + index * 2 - 0.9) * 0.3, 0, 0)
				* whale.tailBack
		)
		if os.clock() > self._songAt and (at - eye).Magnitude < 1300 then
			self._songAt = os.clock() + self._random:NextNumber(35, 70)
			Sfx.Play("WhaleSong", at)
		end
	end
end

function ShoalController:_step(dt: number)
	local camera = workspace.CurrentCamera
	if not camera or not Realm.IsDeep() then
		return
	end
	local eye = camera.CFrame.Position
	self._clock += dt
	if self._clock > CHECK_SECONDS then
		self._clock = 0
		self:_check(eye)
	end
	local parts, frames = self._parts, self._frames
	table.clear(parts)
	table.clear(frames)
	self._turn += 1
	local view = InView.Of(camera)
	for index, shoal in self._shoals do
		shoal.wait += dt
		if
			(self._turn + index) % UNSEEN_EVERY ~= 0
			and not InView.Sees(view, shoal.position - eye, shoal.species.spread * STRAY + 12)
		then
			continue
		end
		self:_swim(shoal, shoal.wait, parts, frames)
		shoal.wait = 0
	end
	self:_whaleStep(parts, frames, eye)
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function ShoalController:_enter(region: WorldPlan.Region)
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
	table.clear(self._shoals)
	table.clear(self._spare)
	table.clear(self._whales)
	if region ~= WorldPlan.Deep then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "LocalShoals"
	folder.Parent = workspace
	self._folder = folder
	self._songAt = os.clock() + 12
	for index = 1, 2 do
		local body = PropPieces.Place("Whale", HIDDEN_AT, folder, WHALE_SCALE)
		local tail = PropPieces.Place("WhaleTail", HIDDEN_AT, folder, WHALE_SCALE)
		body.CastShadow, tail.CastShadow = false, false
		self._whales[index] = {
			body = body,
			tail = tail,
			bodyBack = body.PivotOffset:Inverse(),
			tailBack = tail.PivotOffset:Inverse(),
		}
	end
end

function ShoalController:Start()
	table.insert(
		self._connections,
		Realm.Observe(function(region)
			self:_enter(region)
		end)
	)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			self:_step(math.min(dt, 0.1))
		end)
	)
end

function ShoalController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return ShoalController
