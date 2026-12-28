--!strict

-- Draws what PlaceMoods says about one special place: its lamps, the light that slants into
-- it, what drifts through the air, and the one thing that is only seen there. Built when
-- somebody comes near and taken down again when they have gone.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local PlaceMoods = require(script.Parent.PlaceMoods)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local SkyShaft = require(script.Parent.SkyShaft)
local WildLayout = require(ReplicatedStorage.Shared.World.WildLayout)
local WildScene = require(script.Parent.WildScene)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type Mood = PlaceMoods.Mood
type Lamp = { spec: PlaceMoods.Lamp, light: PointLight, ball: BasePart?, caught: number }
type Shaft = { spec: PlaceMoods.Shaft, beam: Beam }
type Wisp = {
	ball: BasePart,
	light: PointLight?,
	seed: number,
	pushed: Vector3,
}
type Stone = { parts: { BasePart }, angle: number, radius: number, height: number, spin: number }
type Watcher = { eyes: { BasePart }, at: Vector3, closesAt: number, opensAt: number }
type Gaze = {
	from: Attachment,
	to: Attachment,
	beam: Beam,
	light: SpotLight,
	looksAt: Vector3,
	strength: number,
}

local PlaceMoodScene = {}
PlaceMoodScene.__index = PlaceMoodScene

local SPARKLE = "rbxassetid://101964117264922"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local BUBBLE = "rbxassetid://97802141678799"
-- Lamps change this often. What moves does so every frame.
local LAMP_SECONDS = 1 / 14
local KINDLE_SECONDS = 0.9
-- A wisp keeps this far away from whoever is after it.
local WISP_SHY, WISP_FLEES = 17, 22
local WISP_LIGHTS = 4
local WATCHER_SHY = 36
local ARC_SECONDS = NumberRange.new(2.5, 7)
-- How far the look of the old robot, or the lamp of a wreck, gets round in a second.
local GAZE_TURN = 1.6
local SWEEP_SECONDS = 19

local FADE_IN_OUT = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.2, 0.15),
	NumberSequenceKeypoint.new(0.5, 0.65),
	NumberSequenceKeypoint.new(0.75, 0.15),
	NumberSequenceKeypoint.new(1, 1),
})
local HAZE = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.35, 0.82),
	NumberSequenceKeypoint.new(0.7, 0.84),
	NumberSequenceKeypoint.new(1, 1),
})

local function unseen(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one
	part.Parent = parent
	return part
end

local function ball(name: string, size: number, color: Color3, parent: Instance): Part
	local part = unseen(name, parent)
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.one * size
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = 0
	return part
end

local function dark(color: Color3, level: number): Color3
	return Color3.new(color.R * level, color.G * level, color.B * level)
end

-- The same number every time for the same two.
local function pick(index: number, salt: number): number
	local value = math.sin(index * 127.1 + salt * 311.7) * 43758.5453
	return value - math.floor(value)
end

local function emitter(spec: PlaceMoods.Motes, parent: Instance)
	local motes = Instance.new("ParticleEmitter")
	motes.Color = ColorSequence.new(spec.color)
	motes.Rate = spec.rate
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.EmissionDirection = Enum.NormalId.Top
	if spec.kind == "Fireflies" then
		motes.Texture = SPARKLE
		motes.Size = NumberSequence.new(1.1)
		motes.Lifetime = NumberRange.new(4, 7)
		motes.Speed = NumberRange.new(0.6, 2.4)
		motes.SpreadAngle = Vector2.new(180, 180)
		motes.Transparency = FADE_IN_OUT
	elseif spec.kind == "Glitter" then
		motes.Texture = SPARKLE
		motes.Size = NumberSequence.new(0.9, 0.5)
		motes.Lifetime = NumberRange.new(5, 9)
		motes.Speed = NumberRange.new(0.2, 0.9)
		motes.SpreadAngle = Vector2.new(180, 180)
		motes.Rotation = NumberRange.new(0, 360)
		motes.RotSpeed = NumberRange.new(-40, 40)
		motes.Transparency = FADE_IN_OUT
	elseif spec.kind == "Spores" then
		motes.Texture = SPARKLE
		motes.Size = NumberSequence.new(0.7, 1.4)
		motes.Lifetime = NumberRange.new(6, 10)
		motes.Speed = NumberRange.new(3, 7)
		motes.SpreadAngle = Vector2.new(14, 14)
		motes.Transparency = FADE_IN_OUT
	elseif spec.kind == "Embers" then
		motes.Texture = SPARKLE
		motes.Size = NumberSequence.new(0.8, 0.2)
		motes.Lifetime = NumberRange.new(1.6, 3.4)
		motes.Speed = NumberRange.new(6, 12)
		motes.SpreadAngle = Vector2.new(24, 24)
		motes.Acceleration = Vector3.new(2, 1, 0)
		motes.Transparency = NumberSequence.new(0.1, 1)
		-- The flames themselves come out of the same place.
		local fire = motes:Clone()
		fire.Texture = FIRE
		fire.Rate = 14
		fire.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 3.4),
			NumberSequenceKeypoint.new(0.3, 4.4),
			NumberSequenceKeypoint.new(1, 0.6),
		})
		fire.Lifetime = NumberRange.new(0.5, 0.9)
		fire.Speed = NumberRange.new(5, 8)
		fire.SpreadAngle = Vector2.new(8, 8)
		fire.Acceleration = Vector3.zero
		fire.Color = ColorSequence.new(spec.color:Lerp(Color3.new(1, 0.9, 0.5), 0.35), spec.color)
		fire.Transparency = NumberSequence.new(0.35, 1)
		fire.Parent = parent
	elseif spec.kind == "Bubbles" then
		motes.Texture = BUBBLE
		motes.LightEmission = 0.3
		motes.LightInfluence = 0.3
		motes.Size = NumberSequence.new(0.7, 2.2)
		motes.Lifetime = NumberRange.new(5, 8)
		motes.Speed = NumberRange.new(10, 17)
		motes.SpreadAngle = Vector2.new(7, 7)
		motes.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.1, 0.25),
			NumberSequenceKeypoint.new(0.8, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		})
	else
		local isSmoke = spec.kind == "Smoke"
		motes.Texture = SMOKE
		motes.LightEmission = if isSmoke then 0 else 0.25
		motes.LightInfluence = if isSmoke then 0.8 else 0.3
		motes.Size = if isSmoke then NumberSequence.new(9, 34) else NumberSequence.new(34, 48)
		motes.Lifetime = if isSmoke then NumberRange.new(9, 12) else NumberRange.new(10, 14)
		motes.Speed = if isSmoke then NumberRange.new(9, 13) else NumberRange.new(0.3, 1)
		motes.SpreadAngle = if isSmoke then Vector2.new(6, 6) else Vector2.new(80, 80)
		motes.Acceleration = if isSmoke then Vector3.new(0.7, 0, 0.3) else Vector3.zero
		motes.Rotation = NumberRange.new(0, 360)
		motes.RotSpeed = NumberRange.new(-7, 7)
		motes.Transparency = if isSmoke
			then NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.12, 0.62),
				NumberSequenceKeypoint.new(1, 1),
			})
			else HAZE
	end
	motes.Parent = parent
end

local function socket(position: Vector3, holder: Part): Attachment
	local attachment = Instance.new("Attachment")
	attachment.Position = position
	attachment.Parent = holder
	return attachment
end

local function shaftBeam(
	from: Attachment,
	to: Attachment,
	wide: number,
	wideEnd: number,
	color: Color3,
	holder: Part
): Beam
	local beam = SkyShaft.Beam(from, to, color)
	beam.Width0 = wide
	beam.Width1 = wideEnd
	beam.Brightness = SkyShaft.Brightness(holder.Position.X)
	beam.Parent = holder
	return beam
end

-- `isPlain` leaves out everything that is only pretty (the ReducedEffects setting).
function PlaceMoodScene.new(
	place: WorldPlan.WildPlace,
	mood: Mood,
	parent: Instance,
	isPlain: boolean
)
	local folder = Instance.new("Folder")
	folder.Name = `Mood{place.id}`
	local frame = WildLayout.Frame(place)
	local holder = unseen("MoodAnchor", folder)
	holder.CFrame = frame
	local self = setmetatable({
		_id = place.id,
		_mood = mood,
		_flat = place.flat,
		_folder = folder,
		_frame = frame,
		_isPlain = isPlain,
		_lampClock = 1,
		_random = Random.new(),
		_lamps = {} :: { Lamp },
		_shafts = {} :: { Shaft },
		_wisps = {} :: { Wisp },
		_stones = {} :: { Stone },
		_watchers = {} :: { Watcher },
		_gaze = nil :: Gaze?,
		_runner = nil :: { ball: BasePart, light: PointLight }?,
		_nextArc = 0,
	}, PlaceMoodScene)

	for _, spec in mood.lamps do
		local light = Instance.new("PointLight")
		light.Color = spec.color
		light.Range = spec.range
		light.Brightness = 0
		light.Parent = socket(spec.at, holder)
		local shown: Part? = nil
		if spec.ball then
			local made = ball("LampBall", spec.ball, spec.color, folder)
			made.CFrame = frame * CFrame.new(spec.at)
			shown = made
		end
		table.insert(self._lamps, {
			spec = spec,
			light = light,
			ball = shown,
			caught = if spec.near then 0 else 1,
		})
	end
	if not isPlain then
		for _, spec in mood.shafts do
			table.insert(self._shafts, {
				spec = spec,
				beam = shaftBeam(
					socket(spec.from, holder),
					socket(spec.to, holder),
					spec.wide,
					spec.wideEnd,
					spec.color,
					holder
				),
			})
		end
		for _, spec in mood.motes do
			local box = unseen("Motes", folder)
			box.Size = spec.area
			box.CFrame = frame * CFrame.new(spec.at)
			emitter(spec, box)
		end
	end
	self:_makeWisps()
	self:_makeStones()
	self:_makeGaze(holder)
	self:_makeWatchers()
	local runner = mood.runner
	if runner then
		local shown = ball("Runner", 2.6, runner.color, folder)
		local light = Instance.new("PointLight")
		light.Color = runner.color
		light.Range = 46
		light.Brightness = 3.4
		light.Parent = shown
		self:_trail(shown, runner.color, 0.9)
		self._runner = { ball = shown, light = light }
	end
	folder.Parent = parent
	return self
end

function PlaceMoodScene:_trail(part: BasePart, color: Color3, seconds: number)
	if self._isPlain then
		return
	end
	local over, under = Instance.new("Attachment"), Instance.new("Attachment")
	over.Position = Vector3.new(0, part.Size.Y * 0.42, 0)
	under.Position = Vector3.new(0, -part.Size.Y * 0.42, 0)
	over.Parent = part
	under.Parent = part
	local trail = Instance.new("Trail")
	trail.Attachment0 = over
	trail.Attachment1 = under
	trail.Color = ColorSequence.new(color)
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Lifetime = seconds
	trail.Transparency = NumberSequence.new(0.45, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.FaceCamera = true
	trail.Parent = part
end

-- The glow round a lantern, which moves along with it.
function PlaceMoodScene:_halo(part: BasePart, color: Color3)
	if self._isPlain then
		return
	end
	local halo = Instance.new("ParticleEmitter")
	halo.Texture = SPARKLE
	halo.Color = ColorSequence.new(color)
	halo.LightEmission = 1
	halo.LightInfluence = 0
	halo.LockedToPart = true
	halo.Rate = 2
	halo.Lifetime = NumberRange.new(1.4)
	halo.Speed = NumberRange.new(0)
	halo.Size = NumberSequence.new(part.Size.Y * 4.2)
	halo.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.5, 0.5),
		NumberSequenceKeypoint.new(1, 1),
	})
	halo.Parent = part
end

function PlaceMoodScene:_makeWisps()
	local spec = (self._mood :: Mood).wisps
	if not spec then
		return
	end
	for index = 1, if self._isPlain then math.ceil(spec.count / 2) else spec.count do
		local shown = ball("Wisp", spec.size, spec.color, self._folder)
		local light: PointLight? = nil
		if index <= WISP_LIGHTS then
			local made = Instance.new("PointLight")
			made.Color = spec.color
			made.Range = 22
			made.Brightness = 1.8
			made.Parent = shown
			light = made
		end
		if spec.rises then
			self:_halo(shown, spec.color)
		else
			self:_trail(shown, spec.color, 1.3)
		end
		table.insert(
			self._wisps,
			{ ball = shown, light = light, seed = index * 7.31, pushed = Vector3.zero }
		)
	end
end

function PlaceMoodScene:_makeStones()
	local spec = (self._mood :: Mood).orbit
	if not spec then
		return
	end
	local tone = WildScene.Tone(self._id)
	for index = 1, spec.count do
		local scale = spec.scale * (0.55 + pick(index, 3) * 0.9)
		local parts: { BasePart }
		if spec.lit then
			local body, lit = PropPieces.PlaceLit(spec.prop, self._frame, self._folder, tone, scale)
			lit.Material = Enum.Material.Neon
			parts = { body, lit }
		else
			parts = { PropPieces.Place(spec.prop, self._frame, self._folder, scale) }
		end
		for _, part in parts do
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
		end
		table.insert(self._stones, {
			parts = parts,
			angle = (index + pick(index, 5) * 0.6) / spec.count * math.pi * 2,
			radius = spec.radius * (0.72 + pick(index, 6) * 0.5),
			height = (pick(index, 7) - 0.5) * 2 * spec.height,
			spin = (pick(index, 8) - 0.5) * 0.7,
		})
	end
end

function PlaceMoodScene:_makeGaze(holder: Part)
	local mood = self._mood :: Mood
	local at = if mood.eye then mood.eye.at elseif mood.search then mood.search.at else nil
	local color = if mood.eye
		then mood.eye.color
		elseif mood.search then mood.search.color
		else Color3.new(1, 1, 1)
	if not at then
		return
	end
	local from, to = socket(at, holder), socket(Vector3.new(0, 0, 0), holder)
	local light = Instance.new("SpotLight")
	light.Color = color
	light.Range = 60
	light.Angle = 30
	light.Brightness = 5
	light.Face = Enum.NormalId.Front
	light.Parent = from
	self._gaze = {
		from = from,
		to = to,
		beam = shaftBeam(from, to, 5, 30, color, holder),
		light = light,
		looksAt = Vector3.new(0, 0, at.Z * 0.4),
		strength = 0,
	}
end

function PlaceMoodScene:_makeWatchers()
	local spec = (self._mood :: Mood).watchers
	if not spec then
		return
	end
	for index = 1, spec.count do
		local eyes = {}
		for side = 1, 2 do
			eyes[side] = ball("Watcher", 0.8, spec.color, self._folder)
			eyes[side].Transparency = 1
		end
		table.insert(
			self._watchers,
			{ eyes = eyes, at = Vector3.zero, closesAt = 0, opensAt = index * 0.7 }
		)
	end
end

local function wispSpot(spec: PlaceMoods.Wisps, seed: number, now: number): (Vector3, number)
	if spec.rises then
		-- Up off the water, swaying, and out like a candle at the top.
		local seconds = 24 + pick(seed, 2) * 14
		local turn = now / seconds + pick(seed, 4)
		local round, share = math.floor(turn), turn % 1
		local angle = pick(seed + round, 5) * math.pi * 2
		local away = math.sqrt(pick(seed + round, 6)) * spec.reach
		local sway = math.sin(now * 0.5 + seed) * 4
		local spot = Vector3.new(
			math.cos(angle) * away + sway,
			share * share * spec.height + math.sin(now * 0.9 + seed) * 0.6,
			math.sin(angle) * away + math.cos(now * 0.37 + seed) * 4
		)
		local fade = math.clamp(share / 0.06, 0, 1) * math.clamp((1 - share) / 0.2, 0, 1)
		return spec.middle + spot, fade
	end
	local pace = now * 0.055
	return spec.middle + Vector3.new(
		math.noise(pace, seed, 1.7) * 2 * spec.reach,
		spec.height * (0.7 + math.noise(pace * 2.4, seed, 5.3)),
		math.noise(pace, seed, 9.1) * 2 * spec.reach
	),
		1
end

function PlaceMoodScene:_stepWisps(now: number, dt: number, visitor: Vector3?)
	local spec = (self._mood :: Mood).wisps
	if not spec then
		return
	end
	for _, wisp in self._wisps :: { Wisp } do
		local spot, level = wispSpot(spec, wisp.seed, now)
		local wanted = Vector3.zero
		if visitor and not spec.rises then
			local off = (spot + wisp.pushed - visitor) * Vector3.new(1, 0, 1)
			if off.Magnitude < WISP_SHY then
				local way = if off.Magnitude > 0.5 then off.Unit else Vector3.xAxis
				wanted = way * WISP_FLEES + Vector3.new(0, 5, 0)
			end
		end
		wisp.pushed = wisp.pushed:Lerp(
			wanted,
			1 - math.exp(-dt * (if wanted.Magnitude > 0 then 2.4 else 0.35))
		)
		wisp.ball.CFrame = (self._frame :: CFrame) * CFrame.new(spot + wisp.pushed)
		wisp.ball.Transparency = 1 - level
		if wisp.light then
			wisp.light.Brightness = 1.8 * level
		end
	end
end

function PlaceMoodScene:_stepStones(now: number)
	local spec = (self._mood :: Mood).orbit
	if not spec then
		return
	end
	for index, stone in self._stones :: { Stone } do
		local angle = stone.angle + now * spec.speed / 60 * math.pi * 2
		local bob = math.sin(now * 0.4 + index * 1.7) * 3
		local at = (self._frame :: CFrame)
			* CFrame.new(
				spec.middle
					+ Vector3.new(
						math.cos(angle) * stone.radius,
						stone.height + bob,
						math.sin(angle) * stone.radius * 0.72
					)
			)
			* CFrame.Angles(now * stone.spin * 0.6 + index, now * stone.spin + index * 2, 0)
		for _, part in stone.parts do
			part:PivotTo(at)
		end
	end
end

function PlaceMoodScene:_stepGaze(now: number, dt: number, visitor: Vector3?)
	local gaze = self._gaze :: Gaze?
	local mood = self._mood :: Mood
	if not gaze then
		return
	end
	local from = gaze.from.Position
	local goal: Vector3
	local strength = 0.5
	if mood.eye then
		-- Asleep, it stares at the ground before its feet.
		local isAwake = visitor ~= nil
			and (visitor * Vector3.new(1, 0, 1)).Magnitude < self._flat :: number
		goal = if isAwake then visitor :: Vector3 else Vector3.new(0, 0, from.Z + 54)
		strength = if isAwake then 0.55 else 0.22
	else
		local reach = if mood.search then mood.search.reach else 100
		local angle = math.sin(now / SWEEP_SECONDS * math.pi * 2) * 1.15
		goal = Vector3.new(from.X, 4, from.Z)
			+ Vector3.new(math.sin(angle), 0, math.cos(angle)) * reach
	end
	gaze.looksAt = gaze.looksAt:Lerp(goal, 1 - math.exp(-dt * GAZE_TURN))
	gaze.to.Position = gaze.looksAt
	gaze.from.CFrame = CFrame.lookAt(from, gaze.looksAt)
	if gaze.strength ~= strength then
		gaze.strength = strength
		gaze.beam.Transparency = NumberSequence.new(1 - strength, 1 - strength * 0.12)
	end
end

function PlaceMoodScene:_stepWatchers(now: number, eye: Vector3, visitor: Vector3?)
	local spec = (self._mood :: Mood).watchers
	if not spec then
		return
	end
	local random = self._random :: Random
	for _, watcher in self._watchers :: { Watcher } do
		local isOpen = watcher.closesAt > now
		if isOpen and visitor and (visitor - watcher.at).Magnitude < WATCHER_SHY then
			watcher.closesAt = now
			watcher.opensAt = now + random:NextNumber(2, 5)
			isOpen = false
		elseif not isOpen and now >= watcher.opensAt then
			local angle = random:NextNumber(0, math.pi * 2)
			local away = random:NextNumber(spec.near, spec.far)
			watcher.at =
				Vector3.new(math.cos(angle) * away, random:NextNumber(2, 8), math.sin(angle) * away)
			watcher.closesAt = now + random:NextNumber(4, 9)
			watcher.opensAt = watcher.closesAt + random:NextNumber(1, 5)
			isOpen = not visitor or (visitor - watcher.at).Magnitude > WATCHER_SHY
		end
		-- It blinks, as anything does.
		local isShut = not isOpen or (now * 0.41 + watcher.opensAt) % 1 < 0.05
		if not isShut then
			local at = (self._frame :: CFrame):PointToWorldSpace(watcher.at)
			local look = CFrame.lookAt(at, eye)
			for side, part in watcher.eyes do
				part.CFrame = look * CFrame.new(if side == 1 then -0.95 else 0.95, 0, 0)
			end
		end
		for _, part in watcher.eyes do
			part.Transparency = if isShut then 1 else 0
		end
	end
end

function PlaceMoodScene:_stepLamps(now: number, dt: number, visitor: Vector3?)
	for _, lamp in self._lamps :: { Lamp } do
		local spec = lamp.spec
		if spec.near then
			local isNear = visitor ~= nil and (visitor - spec.at).Magnitude < spec.near
			lamp.caught =
				math.clamp(lamp.caught + (if isNear then dt / KINDLE_SECONDS else -dt / 6), 0, 1)
		end
		local level = PlaceMoods.BeatAt(spec.beat, now, spec.phase or 0) * lamp.caught
		lamp.light.Brightness = spec.brightness * level
		if lamp.ball then
			lamp.ball.Color = dark(spec.color, 0.15 + 0.85 * level)
		end
	end
	for _, shaft in self._shafts :: { Shaft } do
		local spec = shaft.spec
		local seen = spec.strength * PlaceMoods.BeatAt(spec.beat, now, spec.phase or 0)
		-- A thin one is a ray, as bright at one end as at the other.
		shaft.beam.Transparency =
			NumberSequence.new(1 - seen, if spec.wideEnd <= 3 then 1 - seen else 1)
	end
	local mood = self._mood :: Mood
	WildScene.Shimmer(self._id, function(out, round)
		return PlaceMoods.BeatAt(mood.glow, now, 0, if mood.glow == "Chase" then round else out)
	end)
end

function PlaceMoodScene:_stepArcs(now: number)
	local arcs = (self._mood :: Mood).arcs
	if not arcs or self._isPlain or now < self._nextArc then
		return
	end
	local random = self._random :: Random
	self._nextArc = now + random:NextNumber(ARC_SECONDS.Min, ARC_SECONDS.Max)
	local first = random:NextInteger(1, #arcs.spots)
	local second = first % #arcs.spots + 1
	local frame = self._frame :: CFrame
	CombatVisuals.Arc(
		frame:PointToWorldSpace(arcs.spots[first]),
		frame:PointToWorldSpace(arcs.spots[second]),
		arcs.color,
		1.1
	)
end

-- `eye` is the camera and `body` whoever is playing, both where they are in the world.
function PlaceMoodScene:Step(dt: number, eye: Vector3, body: Vector3?)
	local now = os.clock()
	local visitor = if body then (self._frame :: CFrame):PointToObjectSpace(body) else nil
	self._lampClock += dt
	if self._lampClock >= LAMP_SECONDS then
		self:_stepLamps(now, self._lampClock, visitor)
		self._lampClock = 0
		self:_stepWatchers(now, eye, visitor)
		self:_stepArcs(now)
	end
	self:_stepWisps(now, dt, visitor)
	self:_stepStones(now)
	self:_stepGaze(now, dt, visitor)
	local runner, spec = self._runner, (self._mood :: Mood).runner
	if runner and spec then
		-- With the stones, which light up as it passes them.
		local angle = now / spec.seconds * math.pi * 2
		runner.ball.CFrame = (self._frame :: CFrame)
			* CFrame.Angles(0, -angle, 0)
			* CFrame.new(0, spec.height + math.sin(now * 2.1) * 1.4, -spec.radius)
	end
end

function PlaceMoodScene:Destroy()
	self._folder:Destroy()
end

return PlaceMoodScene
