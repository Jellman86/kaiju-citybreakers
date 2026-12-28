--!strict

-- Draws every building in WorldPlan locally. Each one is a silhouette, a banded
-- mid model or a full facade depending on distance, and swaps happen inside a
-- small per-frame budget. The server only ever sees collision boxes.

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local BuildingKit = require(script.Parent.Parent.World.BuildingKit)
local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CityState = require(ReplicatedStorage.Shared.World.CityState)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local QualityRules = require(ReplicatedStorage.Shared.QualityRules)
local Realm = require(script.Parent.Parent.World.Realm)
local RoarRules = require(ReplicatedStorage.Shared.RoarRules)
local RoarVisual = require(script.Parent.Parent.Effects.RoarVisual)
local KitPieces = require(ReplicatedStorage.Shared.World.KitPieces)
local ModularDestructibleContract = require(ReplicatedStorage.Shared.ModularDestructibleContract)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local SiegeOutline = require(script.Parent.Parent.Effects.SiegeOutline)
local TimberRules = require(ReplicatedStorage.Shared.TimberRules)
local TimberVisual = require(script.Parent.Parent.Effects.TimberVisual)
local SoundRules = require(ReplicatedStorage.Shared.SoundRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type BuildingPlan = WorldPlan.BuildingPlan
type Built = BuildingKit.Built

type Wound = { offset: CFrame, radius: number }

type Record = {
	plan: BuildingPlan,
	center: Vector3,
	reach: number,
	detail: number,
	wanted: number,
	distance: number,
	built: Built?,
	silhouette: Built?,
	rubble: Built?,
	collapsed: boolean,
	collapsing: boolean,
	health: number,
	wounds: { Wound },
	faded: boolean,
	queued: boolean,
	smoke: BasePart?,
	glow: number,
	-- Set on the core of a city that is not in this round.
	coreAsleep: boolean?,
	-- What the server has of it, while that is streamed in.
	instance: Instance?,
}

-- One that the server keeps in pieces of its own (ModularDestructionService).
type Tower = { frame: CFrame, half: Vector3, faded: boolean }

local CityVisualController = {}
CityVisualController.__index = CityVisualController

-- Nothing at all is drawn of a building on the other map.
local HIDDEN = -1
local NEAR_DISTANCE = 430
local MID_DISTANCE = 1050
local HYSTERESIS = 60
local BUILD_BUDGET_SECONDS = 0.0024
local SCAN_PER_FRAME = 150
local MAXIMUM_WOUNDS = 7
local FADE_TRANSPARENCY = 0.82
-- From the camera; as far as it ever is from the kaiju it follows.
local FADE_REACH = 310
local FADE_SECONDS = 0.04
-- A kaiju is wide enough to be half hidden by what is not in the way of its middle. What
-- is level with it or beyond stays solid, or it could not see what it is hitting.
local FADE_WIDTH, KAIJU_FADE_WIDTH, KAIJU_ELBOW_ROOM = 2, 9, 11
-- How often to see what is left of the tower that comes apart floor by floor.
local TOWER_SECONDS = 0.5
local FALLING_PIECES = 8
-- A quake can bring down two dozen buildings at once. Past these limits the rest
-- still fall, with less thrown off them.
local MAXIMUM_LOOSE_PIECES = 40
local MAXIMUM_DUSTY_FALLS = 6
local MAXIMUM_SMOKE_COLUMNS = 12
-- Beyond this a building that falls is only swapped for its rubble.
local FAR_FALL_DISTANCE = 2600
local REDUCED_SMOKE_COLUMNS = 4

-- Lit windows, from the bright start of a round to sunset. The steps are coarse
-- because each one touches every wall on the island.
local GLOW_START_CLOCK, GLOW_END_CLOCK = 16, 17.62
local GLOW_MINIMUM, GLOW_MAXIMUM, GLOW_STEP = 0.8, 2.6, 0.3

local GLASS = Color3.fromRGB(214, 236, 250)
local GREY_DUST = Color3.fromRGB(176, 168, 156)
-- One that went over lies there for a moment before the ground has it.
local LIE_SECONDS, SINK_SECONDS = 0.5, 1.3
-- From the middle of a station or a core to the kaiju that is breaking it, and how much
-- further it may step back before that is over.
local SIEGE_REACH, SIEGE_MARGIN = 150, 40
local SIEGE_SECONDS = 0.2

function CityVisualController.new(destructionStateRemote: RemoteEvent)
	local self = setmetatable({}, CityVisualController)
	self._remote = destructionStateRemote
	self._records = {} :: { Record }
	self._byId = {} :: { [string]: Record }
	self._queue = {} :: { Record }
	self._scanIndex = 1
	self._folder = nil :: Folder?
	self._connections = {} :: { RBXScriptConnection }
	self._structureConnections = {} :: { [Instance]: RBXScriptConnection }
	self._quality = if UserInputService.TouchEnabled
		then QualityRules.New(0.8, 0.95)
		else QualityRules.New(1, if GuiService:IsTenFootInterface() then 1 else 1.2)
	self._nearby = {} :: { Record }
	self._towers = {} :: { [Instance]: Tower }
	self._fadeClock = 0
	self._towersAt = 0
	-- The stations and the cores, and the one the player is at.
	self._prizes = {} :: { Record }
	self._siege = nil :: Record?
	self._siegeClock = 0
	self._ready = false
	self._glow = 0
	return self
end

function CityVisualController:GetQuality(): number
	return self._quality.quality
end

function CityVisualController:IsReady(): boolean
	return self._ready
end

local loosePieces = 0
local dustyFalls = 0

local function reducedEffects(): boolean
	return Players.LocalPlayer:GetAttribute("ReducedEffects") == true
end

-- Only the nearest damaged buildings smoke.
local function rationSmoke(smoking: { Record })
	table.sort(smoking, function(a, b)
		return a.distance < b.distance
	end)
	local limit = if reducedEffects() then REDUCED_SMOKE_COLUMNS else MAXIMUM_SMOKE_COLUMNS
	for index, record in smoking do
		local emitter = record.smoke and record.smoke:FindFirstChildOfClass("ParticleEmitter")
		if emitter then
			emitter.Enabled = index <= limit
		end
	end
end

-- Only what holds a building up is left to see. Ghostly walls, windows and floors are
-- drawn one through another, which costs more than all the rest of the city. A kaiju's
-- camera is up among the roofs, where that would be a grey box across the sky, so there
-- nothing is left of it.
local function setFade(built: Built, faded: boolean, isKaiju: boolean?)
	-- One modelled as a single piece has nothing holding it up to be left with.
	local isOnePiece = next(built.core) == nil
	for _, part in built.parts do
		part.LocalTransparencyModifier = if not faded
			then 0
			elseif
				(built.core[part] and not isKaiju) or (isOnePiece and part:IsA("MeshPart"))
			then FADE_TRANSPARENCY
			else 1
	end
end

-- All of a hole is in the wall it was made in: at a corner half of it would hang in the air.
local function onTheWall(offset: CFrame, size: Vector3, radius: number): CFrame
	local at, facing = offset.Position, offset.LookVector
	local function within(value: number, width: number): number
		local room = math.max(0, width / 2 - radius * 0.95)
		return math.clamp(value, -room, room)
	end
	return offset.Rotation
		+ if math.abs(facing.X) > math.abs(facing.Z)
			then Vector3.new(at.X, at.Y, within(at.Z, size.Z))
			else Vector3.new(within(at.X, size.X), at.Y, at.Z)
end

local function woundParts(record: Record, wound: Wound, parent: Instance): { BasePart }
	-- A blackened cavity ringed with broken wall and embers.
	local created = {} :: { BasePart }
	local frame = record.plan.cframe * wound.offset
	local random = Random.new(math.floor(wound.offset.X * 91 + wound.offset.Y * 37) % 100000 + 1)
	local radius = wound.radius
	local function add(size: Vector3, offset: CFrame, color: Color3, material: Enum.Material)
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Size = size
		part.CFrame = frame * offset
		part.Color = color
		part.Material = material
		part.Parent = parent
		table.insert(created, part)
	end
	for _ = 1, 3 do
		add(
			Vector3.new(
				radius * random:NextNumber(1, 1.5),
				radius * random:NextNumber(0.9, 1.3),
				1.4
			),
			CFrame.new(
				random:NextNumber(-0.25, 0.25) * radius,
				random:NextNumber(-0.25, 0.25) * radius,
				0
			) * CFrame.Angles(0, 0, random:NextNumber(0, 3.14)),
			Color3.fromRGB(33, 30, 31),
			Enum.Material.Slate
		)
	end
	for index = 1, 6 do
		local angle = index / 6 * math.pi * 2 + random:NextNumber(-0.3, 0.3)
		add(
			Vector3.new(radius * 0.4, radius * random:NextNumber(0.25, 0.5), 2.4),
			CFrame.new(math.cos(angle) * radius * 0.72, math.sin(angle) * radius * 0.68, -0.3)
				* CFrame.Angles(random:NextNumber(-0.4, 0.4), random:NextNumber(-0.4, 0.4), angle),
			Color3.fromRGB(126, 118, 110),
			Enum.Material.Concrete
		)
	end
	for _ = 1, 3 do
		add(
			Vector3.new(random:NextNumber(0.8, 2.2), random:NextNumber(0.5, 1.2), 0.6),
			CFrame.new(
				random:NextNumber(-0.4, 0.4) * radius,
				random:NextNumber(-0.45, 0.2) * radius,
				-0.9
			),
			Color3.fromRGB(255, 122, 40),
			Enum.Material.Neon
		)
	end
	return created
end

local function addSmoke(record: Record, parent: Instance): BasePart
	local size = record.plan.size
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = Vector3.new(size.X * 0.4, 1, size.Z * 0.4)
	part.CFrame = record.plan.cframe * CFrame.new(0, size.Y * 0.9, 0)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
	smoke.Color = ColorSequence.new(Color3.fromRGB(58, 54, 54))
	smoke.Rate = 6
	smoke.Lifetime = NumberRange.new(5, 8)
	smoke.Speed = NumberRange.new(12, 18)
	smoke.SpreadAngle = Vector2.new(9, 9)
	smoke.Acceleration = Vector3.new(4, 2, 0)
	smoke.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 7),
		NumberSequenceKeypoint.new(1, 30),
	})
	smoke.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-14, 14)
	smoke.Parent = part
	part.Parent = parent
	return part
end

-- Windows grow brighter as the sun drops. Buildings pick the new level up as the
-- scan reaches them.
function CityVisualController:_updateGlow()
	local t = math.clamp(
		(Lighting.ClockTime - GLOW_START_CLOCK) / (GLOW_END_CLOCK - GLOW_START_CLOCK),
		0,
		1
	)
	local glow = GLOW_MINIMUM
		+ math.round((GLOW_MAXIMUM - GLOW_MINIMUM) * t / GLOW_STEP) * GLOW_STEP
	if glow ~= self._glow then
		self._glow = glow
		KitPieces.SetGlow(glow)
	end
end

local function light(record: Record, glow: number)
	record.glow = glow
	for _, visual in { record.built or false, record.silhouette or false } do
		if visual then
			for _, part in visual.parts do
				KitPieces.Light(part)
			end
		end
	end
end

-- The core of a city that sits this round out does not glow: a kaiju would take
-- it for a target.
local function showCoreState(record: Record)
	if record.coreAsleep == nil then
		return
	end
	for _, visual in { record.built or false, record.silhouette or false } do
		if visual then
			for _, part in visual.parts do
				if record.coreAsleep and part.Material == Enum.Material.Neon then
					part:SetAttribute("Lit", part.Color)
					part.Material = Enum.Material.SmoothPlastic
					part.Color = Color3.fromRGB(58, 66, 78)
				elseif not record.coreAsleep then
					local lit = part:GetAttribute("Lit")
					if typeof(lit) == "Color3" then
						part:SetAttribute("Lit", nil)
						part.Material = Enum.Material.Neon
						part.Color = lit
					end
				end
			end
		end
	end
end

function CityVisualController:_clearBuilt(record: Record)
	if record.built then
		record.built.model:Destroy()
		record.built = nil
	end
	if record.rubble then
		record.rubble.model:Destroy()
		record.rubble = nil
	end
	record.smoke = nil
	record.faded = false
end

-- Structures under half health lean and smoke, so remaining strength is legible.
function CityVisualController:_applyWear(record: Record)
	local built = record.built
	if not built or record.collapsed or record.collapsing then
		return
	end
	local plan = record.plan
	local missing = 1 - math.clamp(record.health / plan.health, 0, 1)
	if missing >= 0.5 then
		if not record.smoke and record.detail >= 1 then
			record.smoke = addSmoke(record, built.model)
		end
	elseif record.smoke then
		record.smoke:Destroy()
		record.smoke = nil
	end
end

function CityVisualController:_applyDetail(record: Record)
	local folder = self._folder
	if not folder or record.collapsing then
		return
	end
	local detail = record.wanted
	record.detail = detail
	self:_clearBuilt(record)
	if detail == HIDDEN then
		if record.silhouette then
			record.silhouette.model:Destroy()
			record.silhouette = nil
		end
		return
	end

	if record.collapsed then
		if record.silhouette then
			record.silhouette.model.Parent = nil
		end
		local rubble = BuildingKit.BuildRubble(record.plan, detail == 0)
		rubble.model.Parent = folder
		record.rubble = rubble
		return
	end

	if detail == 0 then
		local silhouette = record.silhouette
		if not silhouette then
			silhouette = BuildingKit.BuildSilhouette(record.plan)
			record.silhouette = silhouette
		end
		silhouette.model.Parent = folder
		showCoreState(record)
		return
	end

	local built = BuildingKit.Build(record.plan, detail)
	for _, wound in record.wounds do
		for _, part in woundParts(record, wound, built.model) do
			table.insert(built.parts, part)
		end
	end
	built.model.Parent = folder
	record.built = built
	if record.silhouette then
		record.silhouette.model.Parent = nil
	end
	showCoreState(record)
	self:_applyWear(record)
end

function CityVisualController:_enqueue(record: Record)
	if not record.queued then
		record.queued = true
		table.insert(self._queue, record)
	end
end

function CityVisualController:_wantedDetail(record: Record, cameraPosition: Vector3): number
	local distance = math.max(0, (record.center - cameraPosition).Magnitude - record.reach)
	record.distance = distance
	if not Realm.Has(record.center) then
		return HIDDEN
	end
	local quality = self._quality.quality
	local near = NEAR_DISTANCE * quality
	local mid = MID_DISTANCE * quality
	local slack = if record.detail == 2 then HYSTERESIS else 0
	if distance < near + slack then
		return 2
	end
	slack = if record.detail >= 1 then HYSTERESIS else 0
	return if distance < mid + slack then 1 else 0
end

function CityVisualController:_scan(cameraPosition: Vector3)
	local records = self._records
	local total = #records
	if total == 0 then
		return
	end
	-- With nothing left to build, looking round at half the pace is soon enough.
	local share = if #self._queue > 0 or not self._ready
		then SCAN_PER_FRAME
		else SCAN_PER_FRAME // 2
	for _ = 1, math.min(share, total) do
		local record = records[self._scanIndex]
		self._scanIndex = self._scanIndex % total + 1
		if record.glow ~= self._glow then
			light(record, self._glow)
		end
		local wanted = self:_wantedDetail(record, cameraPosition)
		if wanted ~= record.detail then
			record.wanted = wanted
			self:_enqueue(record)
		end
		if self._scanIndex == 1 then
			self:_updateGlow()
			local nearby = {} :: { Record }
			local smoking = {} :: { Record }
			for _, candidate in records do
				if candidate.smoke then
					table.insert(smoking, candidate)
				end
				if candidate.distance < FADE_REACH then
					table.insert(nearby, candidate)
				elseif candidate.faded then
					-- Out of reach of the check that would have made it solid again.
					candidate.faded = false
					if candidate.built then
						setFade(candidate.built, false)
					end
				end
			end
			self._nearby = nearby
			rationSmoke(smoking)
			table.sort(self._queue, function(a, b)
				return a.distance > b.distance
			end)
		end
	end
end

function CityVisualController:_drain(budget: number)
	local startedAt = os.clock()
	local queue = self._queue
	while #queue > 0 do
		local record = table.remove(queue) :: Record
		record.queued = false
		if record.wanted ~= record.detail and not record.collapsing then
			self:_applyDetail(record)
		end
		if os.clock() - startedAt > budget then
			return
		end
	end
end

local function segmentHitsBox(a: Vector3, b: Vector3, frame: CFrame, half: Vector3): boolean
	local origin = frame:PointToObjectSpace(a)
	local direction = frame:VectorToObjectSpace(b - a)
	local enter, exit = 0, 1
	for axis = 1, 3 do
		local o = if axis == 1 then origin.X elseif axis == 2 then origin.Y else origin.Z
		local d = if axis == 1 then direction.X elseif axis == 2 then direction.Y else direction.Z
		local h = if axis == 1 then half.X elseif axis == 2 then half.Y else half.Z
		if math.abs(d) < 1e-5 then
			if math.abs(o) > h then
				return false
			end
		else
			local t1, t2 = (-h - o) / d, (h - o) / d
			if t1 > t2 then
				t1, t2 = t2, t1
			end
			enter, exit = math.max(enter, t1), math.min(exit, t2)
			if enter > exit then
				return false
			end
		end
	end
	return true
end

-- Buildings between the camera and the player's body turn ghostly instead of
-- shoving the camera around, which matters when the player is a giant.
-- A roar takes the glass out of a few windows of the nearest buildings: a glitter down the
-- wall that faces it, and no more. The buildings themselves are not touched.
function CityVisualController:_shatter(origin: Vector3)
	local struck = 0
	for _, record in self._nearby do
		if struck >= RoarRules.MostWindows then
			break
		end
		local plan = record.plan
		if
			record.collapsed
			or record.collapsing
			or not record.built
			or not RoarRules.IsInReach(origin, record.center, RoarRules.Reach)
		then
			continue
		end
		struck += 1
		local there = plan.cframe:PointToObjectSpace(origin)
		local half = plan.size / 2
		-- The side of the box that looks at it the most.
		local isAcross = math.abs(there.X) / half.X > math.abs(there.Z) / half.Z
		local out = if isAcross
			then Vector3.new(math.sign(there.X), 0, 0)
			else Vector3.new(0, 0, math.sign(there.Z))
		local at = out * (half + Vector3.one)
			+ Vector3.new(0, math.min(plan.size.Y * 0.6, math.max(there.Y, 14)), 0)
		DustPool.Burst(plan.cframe * CFrame.new(at), {
			count = if reducedEffects() then 6 else 16,
			size = 1.1,
			speed = 12,
			lifetime = 1.1,
			color = GLASS,
			area = Vector3.new(
				if isAcross then 1 else half.X * 1.5,
				10,
				if isAcross then half.Z * 1.5 else 1
			),
			opacity = 0.95,
			glow = 0.7,
			acceleration = Vector3.new(0, -46, 0),
		})
	end
	if struck > 0 then
		Sfx.Play("WindowsBreak", origin)
	end
end

function CityVisualController:_updateFading(cameraPosition: Vector3)
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local width, target = FADE_WIDTH, Vector3.zero
	local isKaiju = character ~= nil and character:GetAttribute("KaijuId") ~= nil
	if character and root and root:IsA("BasePart") then
		target = root.Position
		if isKaiju then
			local back = cameraPosition - target
			width = KAIJU_FADE_WIDTH
			target += back.Unit * math.min(
				back.Magnitude,
				KAIJU_ELBOW_ROOM * KaijuForm.Of(character).scale
			)
		end
	end
	local isThere = root ~= nil and root:IsA("BasePart")
	local middle = (cameraPosition + target) / 2
	-- Half the way to the player, and the corner of what is added round a building.
	local spare = (target - cameraPosition).Magnitude / 2 + 2 * width + 2
	for _, record in self._nearby do
		local built = record.built
		if built and not record.collapsed then
			local blocked = false
			-- Most of a city is nowhere near the line, which a ball round each will tell.
			local size = record.plan.size
			if isThere and (record.center - middle).Magnitude <= spare + size.Magnitude / 2 then
				blocked = segmentHitsBox(
					cameraPosition,
					target,
					record.plan.cframe * CFrame.new(0, size.Y / 2, 0),
					size / 2 + Vector3.new(width, 2, width)
				)
			end
			if blocked ~= record.faded then
				record.faded = blocked
				setFade(built, blocked, isKaiju)
			end
		end
	end
	self:_fadeTowers(cameraPosition, if root then target else nil, width, isKaiju)
end

-- The same for the tower that comes apart, which is not one of these buildings.
function CityVisualController:_fadeTowers(
	cameraPosition: Vector3,
	target: Vector3?,
	width: number,
	isKaiju: boolean
)
	local now = os.clock()
	local isTime = now - self._towersAt > TOWER_SECONDS
	if isTime then
		self._towersAt = now
		for model in self._towers do
			if not model:IsDescendantOf(workspace) then
				self._towers[model] = nil
			end
		end
		for _, model in CollectionService:GetTagged(ModularDestructibleContract.Tag) do
			if model:IsA("Model") and model:IsDescendantOf(workspace) then
				local frame, size = model:GetBoundingBox()
				local tower = self._towers[model]
					or { frame = frame, half = size / 2, faded = false }
				tower.frame, tower.half = frame, size / 2
				self._towers[model] = tower
			end
		end
	end
	for model, tower in self._towers do
		local isNear = (tower.frame.Position - cameraPosition).Magnitude < FADE_REACH
		local blocked = isNear
			and target ~= nil
			and segmentHitsBox(
				cameraPosition,
				target,
				tower.frame,
				tower.half + Vector3.new(width, 2, width)
			)
		-- Pieces can still be streaming in, so one that is faded is gone over again.
		if blocked ~= tower.faded or (blocked and isTime) then
			tower.faded = blocked
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then
					part.LocalTransparencyModifier = if not blocked
						then 0
						elseif part:IsA("MeshPart") and not isKaiju then FADE_TRANSPARENCY
						else 1
				end
			end
		end
	end
end

-- Over like a tree and into the ground behind the dust, from the same numbers that the
-- server goes by (TimberRules).
function CityVisualController:_topple(record: Record, built: Built, line: TimberRules.Line)
	local base = record.plan.cframe
	local isFar = record.built == nil
	local seconds = TimberRules.Seconds(line.height)
	if record.smoke then
		-- It would go on rising from where the roof was.
		record.smoke:Destroy()
		record.smoke = nil
	end
	local dusty = not isFar and dustyFalls < MAXIMUM_DUSTY_FALLS
	dustyFalls += 1
	CameraShake.AddAt(base.Position, 0.25, 420)
	if not isFar then
		Sfx.Play("TimberCreak", base.Position + Vector3.yAxis * 20)
		TimberVisual.Shadow(line, seconds, true)
	end
	DustPool.Burst(CFrame.new(line.foot + Vector3.new(0, 3, 0)), {
		count = if dusty then 18 else 7,
		size = 16,
		speed = 24,
		lifetime = 3.4,
		color = GREY_DUST,
		area = Vector3.new(line.half, 2, line.half),
	})
	task.spawn(function()
		local parts = built.parts
		local offsets = table.create(#parts) :: { CFrame }
		for index, part in parts do
			offsets[index] = part.CFrame
		end
		local frames = table.create(#parts) :: { CFrame }
		local function show(turn: CFrame)
			for index, offset in offsets do
				frames[index] = turn * offset
			end
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
		local elapsed = 0
		while elapsed < seconds do
			elapsed += RunService.Heartbeat:Wait()
			local t = math.min(elapsed / seconds, 1)
			-- It trembles before it goes.
			local shake = math.max(0, 0.45 - t) * math.sin(elapsed * 47) * 0.8
			show(CFrame.new(line.way * shake) * TimberRules.Turn(line, TimberRules.Tilt(t)))
		end
		dustyFalls -= 1
		local lying = TimberRules.Turn(line, TimberRules.Tilt(1))
		TimberVisual.Land(line, isFar, dusty)
		task.wait(LIE_SECONDS)
		local depth = line.thick + 14
		elapsed = 0
		while elapsed < SINK_SECONDS do
			elapsed += RunService.Heartbeat:Wait()
			local t = math.min(elapsed / SINK_SECONDS, 1)
			show(CFrame.new(0, -depth * t * t, 0) * lying)
		end
		self:_hasFallen(record, built, isFar)
	end)
end

function CityVisualController:_hasFallen(record: Record, built: Built, isFar: boolean)
	record.collapsing = false
	record.wanted = record.detail
	if isFar then
		-- It lies under the ground now, so the next round needs a new one.
		built.model:Destroy()
		record.silhouette = nil
	end
	self:_applyDetail(record)
end

-- `way` is the way it goes over, if it is one of those that do.
function CityVisualController:_collapse(record: Record, way: Vector3?)
	if record.collapsed then
		return
	end
	record.collapsed = true
	local plan = record.plan
	local size = plan.size
	local base = plan.cframe
	-- A far one goes down as the plain shape it is drawn as.
	local isFar = record.built == nil
	local built = record.built or record.silhouette
	if
		not built
		or not built.model.Parent
		or record.detail < 0
		or (isFar and record.distance > FAR_FALL_DISTANCE)
	then
		record.wanted = record.detail
		self:_applyDetail(record)
		return
	end

	record.collapsing = true
	if record.faded then
		record.faded = false
		setFade(built, false)
	end
	if way then
		local line = TimberRules.Line(base, size, way)
		if not reducedEffects() then
			self:_topple(record, built, line)
			return
		elseif not isFar then
			-- It goes straight down, and harms what is on the line all the same.
			TimberVisual.Shadow(line, TimberRules.Seconds(size.Y), false)
		end
	end
	local random = Random.new()
	local lean =
		CFrame.Angles(math.rad(random:NextNumber(-8, 8)), 0, math.rad(random:NextNumber(-8, 8)))
	local duration = 1.15 + size.Y / 130
	local footprint = Vector3.new(size.X * 1.1, 2, size.Z * 1.1)
	local dustSize = math.clamp(size.Y * 0.22, 12, 44)
	local reduced = reducedEffects()
	local dusty = not reduced and not isFar and dustyFalls < MAXIMUM_DUSTY_FALLS
	dustyFalls += 1
	task.delay(duration, function()
		dustyFalls -= 1
	end)

	CameraShake.AddAt(base.Position, 0.35 + size.Y / 320, 520)
	if not isFar then
		Sfx.Play(
			if size.Y > 34 then "Collapse" else "SmallCollapse",
			base.Position + Vector3.yAxis * 8,
			1,
			SoundRules.TowerSize(size.Y)
		)
	end
	DustPool.Burst(base * CFrame.new(0, 4, 0), {
		count = if dusty then 26 else 9,
		size = dustSize,
		speed = 34,
		lifetime = 4.5,
		color = GREY_DUST,
		area = footprint,
	})
	if dusty then
		DustPool.Burst(base * CFrame.new(0, size.Y * 0.55, 0), {
			count = 16,
			size = dustSize * 0.7,
			speed = 18,
			lifetime = 3,
			color = GREY_DUST,
			area = Vector3.new(size.X, size.Y * 0.4, size.Z),
		})
	end

	-- Shed some cladding outwards before the frame goes down.
	local shed = 0
	for index = #built.parts, 1, -1 do
		local part = built.parts[index]
		if reduced or isFar or shed >= FALLING_PIECES or loosePieces >= MAXIMUM_LOOSE_PIECES then
			break
		end
		if not built.core[part] and part.Size.Magnitude < 42 and random:NextNumber() < 0.4 then
			shed += 1
			loosePieces += 1
			table.remove(built.parts, index)
			part.Parent = self._folder
			part.Anchored = false
			part.AssemblyLinearVelocity = (part.Position - base.Position)
					* Vector3.new(1, 0, 1)
					* 0.9
				+ Vector3.new(0, random:NextNumber(10, 30), 0)
			part.AssemblyAngularVelocity = Vector3.new(
				random:NextNumber(-3, 3),
				random:NextNumber(-3, 3),
				random:NextNumber(-3, 3)
			)
			task.delay(2.6, function()
				loosePieces -= 1
				part:Destroy()
			end)
		end
	end

	task.spawn(function()
		local offsets = table.create(#built.parts) :: { CFrame }
		for index, part in built.parts do
			offsets[index] = base:ToObjectSpace(part.CFrame)
		end
		local elapsed = 0
		local puffed = false
		local frames = table.create(#built.parts) :: { CFrame }
		while elapsed < duration do
			local dt = RunService.Heartbeat:Wait()
			elapsed += dt
			local t = math.min(elapsed / duration, 1)
			local drop = (size.Y + 8) * t * t
			local shake = (1 - t) * 0.7
			local frame = base
				* CFrame.new(
					random:NextNumber(-shake, shake),
					-drop,
					random:NextNumber(-shake, shake)
				)
				* CFrame.new():Lerp(lean, t)
			for index, offset in offsets do
				frames[index] = frame * offset
			end
			workspace:BulkMoveTo(built.parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
			if t > 0.6 and not puffed then
				puffed = true
				DustPool.Burst(base * CFrame.new(0, 3, 0), {
					count = if dusty then 30 else 9,
					size = dustSize * 1.2,
					speed = 42,
					lifetime = 6,
					color = GREY_DUST,
					area = footprint,
				})
			end
		end
		self:_hasFallen(record, built, isFar)
	end)
end

function CityVisualController:_restore(record: Record)
	if not record.collapsed and #record.wounds == 0 and record.health == record.plan.health then
		return
	end
	record.collapsed = false
	record.health = record.plan.health
	table.clear(record.wounds)
	if not record.collapsing then
		record.wanted = record.detail
		record.detail = -1
		self:_enqueue(record)
	end
end

function CityVisualController:_onImpact(payload: any)
	if type(payload) ~= "table" or type(payload.structureId) ~= "string" then
		return
	end
	local record = self._byId[payload.structureId]
	if
		not record
		or typeof(payload.position) ~= "Vector3"
		or typeof(payload.normal) ~= "Vector3"
	then
		return
	end
	local position, normal = payload.position :: Vector3, payload.normal :: Vector3
	local radius = if payload.attackType == "Charge"
		then 15
		elseif payload.attackType == "Beam" then 8
		else 12
	radius = math.min(radius, record.plan.size.Y * 0.35)
	if record.distance < 700 then
		DustPool.Burst(
			CFrame.lookAt(position, position + normal) * CFrame.Angles(-math.pi / 2, 0, 0),
			{
				count = 9,
				size = radius * 0.8,
				speed = 22,
				lifetime = 1.8,
				color = if payload.attackType == "Beam"
					then Color3.fromRGB(214, 186, 240)
					else GREY_DUST,
				spread = 50,
				glow = if payload.attackType == "Beam" then 0.5 else 0,
			}
		)
	end
	CameraShake.AddAt(position, if payload.attackType == "Beam" then 0.1 else 0.28, 320)
	if record.collapsed or math.abs(normal.Y) > 0.6 then
		return
	end
	if #record.wounds >= MAXIMUM_WOUNDS then
		return
	end
	local surface = CFrame.lookAt(position, position + normal)
	local offset = record.plan.cframe:ToObjectSpace(surface)
	-- Something round has no corners, and drawing it in there would sink it into the wall.
	if record.plan.surface ~= "Cylinder" then
		offset = onTheWall(offset, record.plan.size, radius)
	end
	for _, existing in record.wounds do
		if (existing.offset.Position - offset.Position).Magnitude < radius * 0.6 then
			return
		end
	end
	local wound: Wound = { offset = offset, radius = radius }
	table.insert(record.wounds, wound)
	local built = record.built
	if built and record.detail == 2 and not record.collapsing then
		for _, part in woundParts(record, wound, built.model) do
			-- A hole does not show in a wall that is being seen through.
			part.LocalTransparencyModifier = if record.faded then 1 else 0
			table.insert(built.parts, part)
		end
	end
end

-- Before the first round no city is in play, and every core is left glowing.
-- Goes by the round and not by the buildings, which far off are not streamed in.
function CityVisualController:SetCitiesInPlay(inPlay: { [string]: boolean })
	local isRound = next(inPlay) ~= nil
	for _, city in WorldPlan.Get().cities do
		local record = nil
		for _, candidate in self._records do
			if
				string.sub(candidate.plan.kind, 1, 4) == "Core"
				and ((candidate.center - city.corePosition) * Vector3.new(1, 0, 1)).Magnitude
					< 40
			then
				record = candidate
				break
			end
		end
		local asleep = isRound and inPlay[city.cityId] ~= true
		if record and record.coreAsleep ~= asleep then
			record.coreAsleep = asleep
			showCoreState(record)
		end
	end
end

-- What the player's kaiju is near enough to break, and cannot see for its own body.
function CityVisualController:_updateSiege(folder: Folder)
	local player = Players.LocalPlayer
	local character = player.Character
	local level = player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionLevel)
	local before, after = self._siege, nil :: Record?
	local isWatching = player:GetAttribute(PanelState.CardsUp) == true
		or player:GetAttribute(PanelState.Scene) == true
	if
		character
		and PlayerRole.IsKaiju(player)
		and type(level) == "number"
		and level > 0
		and not isWatching
	then
		local at = character:GetPivot().Position
		local nearest = math.huge
		for _, record in self._prizes do
			local instance = record.instance
			if
				record.collapsed
				or record.collapsing
				or record.coreAsleep
				or not record.built
				or not instance
				or not instance.Parent
			then
				continue
			end
			-- Nothing gets through to a core before its station is down.
			local isCore = string.sub(record.plan.kind, 1, 4) == "Core"
			if isCore and CoreShield.Holds(instance:GetAttribute(CoreShield.PoweredAttribute)) then
				continue
			end
			local distance = ((record.center - at) * Vector3.new(1, 0, 1)).Magnitude
			local reach = SIEGE_REACH + (if record == before then SIEGE_MARGIN else 0)
			if distance < reach and distance < nearest then
				after, nearest = record, distance
			end
		end
	end
	self._siege = after
	local built = if after then after.built else nil
	SiegeOutline.Show(
		if built then built.model else nil,
		character,
		folder,
		if after then after.health / math.max(1, after.plan.health) else 1
	)
end

function CityVisualController:_watchStructure(instance: Instance)
	local id = instance:GetAttribute(CityState.BlueprintAttribute)
	local record = if type(id) == "string" then self._byId[id] else nil
	if not record or self._structureConnections[instance] then
		return
	end
	local function sync()
		local health = instance:GetAttribute(DestructibleContract.Attribute.CurrentHealth)
		if type(health) == "number" then
			if health < record.health and record == self._siege then
				SiegeOutline.Hit()
			end
			record.health = health
			if health >= record.plan.health and #record.wounds > 0 and not record.collapsed then
				self:_restore(record)
			else
				self:_applyWear(record)
			end
		end
	end
	record.instance = instance
	self._structureConnections[instance] = instance
		:GetAttributeChangedSignal(DestructibleContract.Attribute.CurrentHealth)
		:Connect(sync)
	sync()
end

function CityVisualController:_updateQuality(dt: number)
	-- Trade draw distance for frame rate instead of letting slow devices stutter.
	local state = self._quality
	local hadShadows = state.hasShadows
	QualityRules.Step(state, dt, self._ready and #self._queue < 20 and state.clock > 45)
	if state.hasShadows ~= hadShadows then
		Lighting.GlobalShadows = state.hasShadows
	end
end

function CityVisualController:Start()
	RoarVisual.OnRoar(function(origin)
		if self._folder then
			self:_shatter(origin)
		end
	end)
	CameraShake.Start()
	local folder = Instance.new("Folder")
	folder.Name = "LocalCityVisuals"
	folder.Parent = workspace
	self._folder = folder

	local plan = WorldPlan.Get()
	for _, building in plan.buildings do
		local record: Record = {
			plan = building,
			center = building.cframe.Position + Vector3.new(0, building.size.Y / 2, 0),
			reach = math.max(building.size.X, building.size.Z) / 2,
			detail = HIDDEN,
			wanted = HIDDEN,
			distance = math.huge,
			built = nil,
			silhouette = nil,
			rubble = nil,
			collapsed = false,
			collapsing = false,
			health = building.health,
			wounds = {},
			faded = false,
			queued = false,
			smoke = nil,
			glow = 0,
		}
		table.insert(self._records, record)
		self._byId[building.id] = record
		if string.sub(building.kind, 1, 4) == "Core" or building.kind == "PowerStation" then
			table.insert(self._prizes, record)
		end
	end

	task.spawn(function()
		local state = CityState.GetFolder()
		local function sync(name: string)
			local record = self._byId[name]
			if record then
				local fallen = state:GetAttribute(name)
				if fallen then
					self:_collapse(record, if typeof(fallen) == "Vector3" then fallen else nil)
				else
					self:_restore(record)
				end
			end
		end
		for name in state:GetAttributes() do
			sync(name)
		end
		table.insert(self._connections, state.AttributeChanged:Connect(sync))
	end)

	for _, instance in CollectionService:GetTagged(DestructibleContract.Tag) do
		self:_watchStructure(instance)
	end
	table.insert(
		self._connections,
		CollectionService:GetInstanceAddedSignal(DestructibleContract.Tag)
			:Connect(function(instance)
				self:_watchStructure(instance)
			end)
	)
	table.insert(
		self._connections,
		CollectionService:GetInstanceRemovedSignal(DestructibleContract.Tag)
			:Connect(function(instance)
				local connection = self._structureConnections[instance]
				if connection then
					connection:Disconnect()
					self._structureConnections[instance] = nil
				end
			end)
	)
	table.insert(
		self._connections,
		self._remote.OnClientEvent:Connect(function(payload)
			self:_onImpact(payload)
		end)
	)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			local camera = workspace.CurrentCamera
			if not camera then
				return
			end
			local position = camera.CFrame.Position
			self:_scan(position)
			-- Catch up quickly after a spawn or evacuation, then settle down.
			local backlog = #self._queue
			self:_drain(
				if backlog > 120 then 0.009 elseif backlog > 40 then 0.005 else BUILD_BUDGET_SECONDS
			)
			if not self._ready and self._scanIndex == 1 and backlog == 0 then
				self._ready = true
			end
			self._fadeClock += dt
			if self._fadeClock > FADE_SECONDS then
				self._fadeClock = 0
				self:_updateFading(position)
			end
			self._siegeClock += dt
			if self._siegeClock > SIEGE_SECONDS then
				self._siegeClock = 0
				self:_updateSiege(folder)
			end
			self:_updateQuality(dt)
		end)
	)
end

function CityVisualController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, connection in self._structureConnections do
		connection:Disconnect()
	end
	table.clear(self._structureConnections)
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
	table.clear(self._records)
	table.clear(self._byId)
	table.clear(self._queue)
end

return CityVisualController
