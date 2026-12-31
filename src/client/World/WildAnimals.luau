--!strict

-- The animals of the wild places: deer in the wood and by the lake, fish that jump out
-- of it, and in The Deep whatever swims round the coral, the wrecks and the anemones.
-- They live on each player's own device and only while somebody is near enough to see.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local DustPool = require(script.Parent.Parent.Effects.DustPool)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local WildLayout = require(ReplicatedStorage.Shared.World.WildLayout)
local WildScene = require(script.Parent.WildScene)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local rgb = Color3.fromRGB
local SEEN = 700
local FORGOTTEN = 800
local FLAT = Vector3.new(1, 0, 1)
local WHITE = rgb(255, 255, 255)
local WATER = rgb(206, 240, 250)
local HORN = rgb(206, 190, 158)

-- Deer.
local LEGS = {
	{ Vector3.new(0.6, 4.3, -1.6), 0 },
	{ Vector3.new(-0.6, 4.3, -1.6), 1 },
	{ Vector3.new(0.6, 4.3, 2.2), 1 },
	{ Vector3.new(-0.6, 4.3, 2.2), 0 },
} :: { { any } }
local STROLL, RUN = 6, 27
local SHY_OF_KAIJU, SHY_OF_PEOPLE = 40, 18
local LOOK_SECONDS = 0.25

type Deer = {
	body: BasePart,
	antlers: BasePart,
	legs: { BasePart },
	position: Vector3,
	heading: number,
	goal: Vector3?,
	waitUntil: number,
	runUntil: number,
	phase: number,
	pace: number,
}
type Swimmer = {
	parts: { BasePart },
	-- They go round this, so far out and so high.
	center: Vector3,
	radius: number,
	height: number,
	speed: number,
	phase: number,
	beat: number,
	isJelly: boolean,
}
type Leaper = { part: BasePart, from: Vector3, to: Vector3, startedAt: number, wet: boolean }
type Life = {
	place: WorldPlan.WildPlace,
	folder: Folder,
	deer: { Deer },
	swimmers: { Swimmer },
	leapers: { Leaper },
	random: Random,
	lookAt: number,
	isLit: boolean,
}
type School = {
	pieces: { string },
	count: number,
	radius: NumberRange,
	height: NumberRange,
	speed: number,
	scale: number,
	beat: number,
	tints: { Color3 },
	-- Ahead of the middle, towards the landmark.
	ahead: number,
}

local DEER: { [string]: number } = { WhisperingWood = 7, MirrorLake = 3 }
local SCHOOLS: { [string]: { School } } = {
	MirrorLake = {
		{
			pieces = { "DartFish" },
			-- Their backs just break the water, which nobody can see far into.
			count = 10,
			radius = NumberRange.new(24, 62),
			height = NumberRange.new(-5.7, -5.2),
			speed = 9,
			scale = 0.8,
			beat = 9,
			tints = { rgb(255, 196, 120), WHITE, rgb(255, 150, 110) },
			ahead = 112,
		},
	},
	CoralGardens = {
		{
			pieces = { "ReefFish" },
			count = 22,
			radius = NumberRange.new(16, 78),
			height = NumberRange.new(9, 34),
			speed = 9,
			scale = 1.1,
			beat = 9,
			tints = { WHITE, rgb(255, 190, 120), rgb(150, 190, 255), rgb(255, 150, 170) },
			ahead = 40,
		},
		{
			pieces = { "Turtle" },
			count = 2,
			radius = NumberRange.new(50, 84),
			height = NumberRange.new(20, 40),
			speed = 6,
			scale = 1.3,
			beat = 2,
			tints = { WHITE },
			ahead = 0,
		},
	},
	SunkenFleet = {
		{
			pieces = { "DartFish" },
			count = 20,
			radius = NumberRange.new(30, 96),
			height = NumberRange.new(20, 46),
			speed = 15,
			scale = 1,
			beat = 12,
			tints = { WHITE, rgb(170, 220, 255) },
			ahead = 50,
		},
		{
			pieces = { "Ray", "RayWingLeft", "RayWingRight" },
			count = 2,
			radius = NumberRange.new(60, 100),
			height = NumberRange.new(38, 60),
			speed = 12,
			scale = 1.5,
			beat = 2.4,
			tints = { WHITE },
			ahead = 0,
		},
	},
	JellyGarden = {
		{
			pieces = { "Jelly_Glow" },
			count = 16,
			radius = NumberRange.new(14, 110),
			height = NumberRange.new(16, 74),
			speed = 1.6,
			scale = 1.6,
			beat = 1.6,
			tints = { rgb(255, 150, 214), rgb(140, 210, 255), rgb(196, 160, 255) },
			ahead = 20,
		},
	},
}

local WildAnimals = {}

local live = nil :: Life?
local groundParams = RaycastParams.new()
groundParams.FilterType = Enum.RaycastFilterType.Include
groundParams.FilterDescendantsInstances = { workspace.Terrain }

local function spot(life: Life, reach: number): Vector3
	local random = life.random
	local angle = random:NextNumber(0, math.pi * 2)
	local away = math.sqrt(random:NextNumber(0.04, 1)) * reach
	return life.place.center + Vector3.new(math.cos(angle), 0, math.sin(angle)) * away
end

local function addDeer(life: Life)
	local scale = life.random:NextNumber(0.95, 1.35)
	local body = PropPieces.Place("Deer", CFrame.identity, life.folder, scale)
	local antlers = PropPieces.Place("Deer_Glow", CFrame.identity, life.folder, scale)
	local legs = {} :: { BasePart }
	for _ = 1, #LEGS do
		table.insert(legs, PropPieces.Place("DeerLeg", CFrame.identity, life.folder, scale))
	end
	table.insert(life.deer, {
		body = body,
		antlers = antlers,
		legs = legs,
		position = spot(life, life.place.flat * 0.9),
		heading = life.random:NextNumber(0, math.pi * 2),
		goal = nil,
		waitUntil = 0,
		runUntil = 0,
		phase = life.random:NextNumber(0, 6),
		pace = 0,
	})
end

local function addSchool(life: Life, school: School)
	local random = life.random
	local center = (WildLayout.Frame(life.place) * CFrame.new(0, 0, -school.ahead)).Position
	for index = 1, school.count do
		local parts = {} :: { BasePart }
		local tint = school.tints[index % #school.tints + 1]
		for _, piece in school.pieces do
			local part = PropPieces.Place(
				piece,
				CFrame.identity,
				life.folder,
				school.scale * random:NextNumber(0.8, 1.2)
			)
			part.CastShadow = false
			local sheet = part:FindFirstChildOfClass("SurfaceAppearance")
			if sheet then
				sheet.Color = tint
			else
				part.Color = tint
				part.Transparency = 0.3
			end
			table.insert(parts, part)
		end
		local radius = random:NextNumber(school.radius.Min, school.radius.Max)
		-- Neighbours swim together, some one way round and some the other.
		local way = if index % 5 < 3 then 1 else -1
		table.insert(life.swimmers, {
			parts = parts,
			center = center,
			radius = radius,
			height = random:NextNumber(school.height.Min, school.height.Max),
			speed = way * school.speed * random:NextNumber(0.85, 1.15) / radius,
			phase = (index % 4) * 1.5 + random:NextNumber(0, 0.7),
			beat = school.beat,
			isJelly = school.pieces[1] == "Jelly_Glow",
		})
	end
end

local LEAPERS = 3

local function begin(place: WorldPlan.WildPlace): Life
	local folder = Instance.new("Folder")
	folder.Name = "WildAnimals"
	local life: Life = {
		place = place,
		folder = folder,
		deer = {},
		swimmers = {},
		leapers = {},
		random = Random.new(),
		lookAt = 0,
		isLit = false,
	}
	for _ = 1, DEER[place.id] or 0 do
		addDeer(life)
	end
	for _, school in SCHOOLS[place.id] or {} do
		addSchool(life, school)
	end
	if place.id == "MirrorLake" then
		for index = 1, LEAPERS do
			local part = PropPieces.Place("DartFish", CFrame.new(0, -60, 0), folder, 1.7)
			table.insert(life.leapers, {
				part = part,
				from = Vector3.zero,
				to = Vector3.zero,
				startedAt = os.clock() + index * 1.3,
				wet = true,
			})
		end
	end
	for _, deer in life.deer do
		deer.antlers.Material = Enum.Material.SmoothPlastic
		deer.antlers.Color = HORN
	end
	folder.Parent = workspace
	return life
end

-- Whatever a deer would rather not stand next to.
local function frights(center: Vector3, reach: number): { { position: Vector3, reach: number } }
	local found = {}
	local function consider(character: Model?, shy: number)
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if
			root
			and root:IsA("BasePart")
			and ((root.Position - center) * FLAT).Magnitude < reach
		then
			table.insert(found, { position = root.Position, reach = shy })
		end
	end
	local kaiju = KaijuLocator.Character()
	consider(kaiju, SHY_OF_KAIJU)
	for _, player in game:GetService("Players"):GetPlayers() do
		if player.Character ~= kaiju then
			consider(player.Character, SHY_OF_PEOPLE)
		end
	end
	return found
end

local function lookRound(life: Life, now: number)
	local place = life.place
	local reach = place.flat * 0.92
	local near = frights(place.center, place.flat + 80)
	for _, deer in life.deer do
		for _, fright in near do
			local offset = (deer.position - fright.position) * FLAT
			if offset.Magnitude < fright.reach and offset.Magnitude > 0.1 then
				-- Aside and away, but never out of the wood.
				local goal = deer.position + offset.Unit * 44
				local out = (goal - place.center) * FLAT
				if out.Magnitude > reach then
					local across = offset.Unit:Cross(Vector3.yAxis)
					goal = deer.position + across * 40 - out.Unit * 22
				end
				deer.goal = goal
				deer.runUntil = now + 2
				deer.waitUntil = 0
			end
		end
		if not deer.goal and now > deer.waitUntil then
			deer.goal = spot(life, reach)
		end
		local hit = workspace:Raycast(
			deer.position + Vector3.new(0, 30, 0),
			Vector3.new(0, -60, 0),
			groundParams
		)
		if hit then
			deer.position = Vector3.new(deer.position.X, hit.Position.Y, deer.position.Z)
		end
	end
end

local function stepDeer(
	life: Life,
	deer: Deer,
	dt: number,
	now: number,
	parts: { BasePart },
	frames: { CFrame }
)
	local running = now < deer.runUntil
	local wanted = 0
	local goal = deer.goal
	if goal then
		local offset = (goal - deer.position) * FLAT
		if offset.Magnitude < 3 then
			deer.goal = nil
			deer.waitUntil = now + life.random:NextNumber(2, 9)
		else
			wanted = if running then RUN else STROLL
			local aim = math.atan2(-offset.X, -offset.Z)
			local turn = (aim - deer.heading + math.pi) % (math.pi * 2) - math.pi
			deer.heading += turn * math.min(1, dt * (if running then 7 else 2.4))
		end
	end
	deer.pace += (wanted - deer.pace) * math.min(1, dt * 5)
	local facing = CFrame.Angles(0, deer.heading, 0)
	deer.position += facing.LookVector * deer.pace * dt
	deer.phase += dt * (1.5 + deer.pace * 0.75)
	local scale = deer.body.Size.Y / (deer.body :: any).MeshSize.Y
	local swing = math.rad(math.min(deer.pace * 3.2, 42))
	local bound = math.abs(math.sin(deer.phase)) * deer.pace * 0.05
	local frame = CFrame.new(deer.position + Vector3.new(0, bound, 0))
		* facing
		* CFrame.Angles(math.sin(deer.phase * 2) * math.min(deer.pace, 20) * 0.004, 0, 0)
	table.insert(parts, deer.body)
	table.insert(frames, frame * deer.body.PivotOffset:Inverse())
	table.insert(parts, deer.antlers)
	table.insert(frames, frame * deer.antlers.PivotOffset:Inverse())
	for index, leg in deer.legs do
		local at = LEGS[index]
		table.insert(parts, leg)
		table.insert(
			frames,
			frame
				* CFrame.new(at[1] * scale)
				* CFrame.Angles(math.sin(deer.phase + at[2] * math.pi) * swing, 0, 0)
				* leg.PivotOffset:Inverse()
		)
	end
end

local function stepSwimmer(
	swimmer: Swimmer,
	dt: number,
	now: number,
	parts: { BasePart },
	frames: { CFrame }
)
	swimmer.phase += swimmer.speed * dt
	local angle = swimmer.phase
	local sway = math.sin(now * 0.7 + swimmer.radius)
	local radius = swimmer.radius + sway * 4
	local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
	local at = swimmer.center + out * radius + Vector3.new(0, swimmer.height + sway * 1.2, 0)
	local stroke = math.sin(now * swimmer.beat + swimmer.radius)
	if swimmer.isJelly then
		table.insert(parts, swimmer.parts[1])
		table.insert(frames, CFrame.new(at + Vector3.new(0, stroke * 1.4, 0)))
		return
	end
	local ahead = Vector3.new(-out.Z, 0, out.X) * math.sign(swimmer.speed)
	local frame = CFrame.lookAlong(at, ahead)
	if #swimmer.parts == 3 then
		for index, swing in { 0, -stroke * 0.5, stroke * 0.5 } do
			local part = swimmer.parts[index]
			table.insert(parts, part)
			table.insert(frames, frame * CFrame.Angles(0, 0, swing) * part.PivotOffset:Inverse())
		end
		return
	end
	local part = swimmer.parts[1]
	table.insert(parts, part)
	table.insert(frames, frame * CFrame.Angles(0, stroke * 0.26, 0) * part.PivotOffset:Inverse())
end

local LEAP_SECONDS = 1.1
local LEAP_HEIGHT = 9

local function splash(position: Vector3)
	DustPool.Burst(CFrame.new(position), {
		count = 7,
		size = 2.2,
		speed = 9,
		lifetime = 0.6,
		color = WATER,
		area = Vector3.new(2, 0.4, 2),
		spread = 50,
		opacity = 0.7,
	})
end

-- Now and then a fish jumps out of the lake.
local function stepLeaper(
	life: Life,
	leaper: Leaper,
	now: number,
	parts: { BasePart },
	frames: { CFrame }
)
	local share = (now - leaper.startedAt) / LEAP_SECONDS
	if share >= 1 then
		if not leaper.wet then
			leaper.wet = true
			splash(leaper.to)
			-- Out of sight until the next time.
			leaper.startedAt = now + life.random:NextNumber(2, 6)
			table.insert(parts, leaper.part)
			table.insert(frames, CFrame.new(leaper.to - Vector3.new(0, 60, 0)))
			return
		end
		local lake = (WildLayout.Frame(life.place) * CFrame.new(0, 0, -112)).Position
		local angle = life.random:NextNumber(0, math.pi * 2)
		local away = life.random:NextNumber(46, 66)
		local at = lake + Vector3.new(math.cos(angle), 0, math.sin(angle)) * away
		leaper.from = Vector3.new(at.X, 0, at.Z)
		leaper.to = leaper.from + Vector3.new(-math.sin(angle), 0, math.cos(angle)) * 16
		leaper.startedAt = now
		leaper.wet = false
		splash(leaper.from)
		return
	elseif share < 0 or leaper.wet then
		return
	end
	local rise = 4 * share * (1 - share) * LEAP_HEIGHT
	local at = leaper.from:Lerp(leaper.to, share) + Vector3.new(0, rise, 0)
	local climb = 4 * (1 - 2 * share) * LEAP_HEIGHT
	local along = leaper.to - leaper.from + Vector3.new(0, climb, 0)
	table.insert(parts, leaper.part)
	table.insert(frames, CFrame.lookAlong(at, along) * leaper.part.PivotOffset:Inverse())
end

-- `awake` is the id of the place that is awake.
function WildAnimals.Step(eye: Vector3, awake: string?, dt: number)
	local now = os.clock()
	local life = live
	if life and (life.place.center - eye).Magnitude > FORGOTTEN then
		life.folder:Destroy()
		live, life = nil, nil
	end
	if not life then
		for _, place in WorldPlan.WildPlaces do
			if not place.prize and (place.center - eye).Magnitude < SEEN then
				life = begin(place)
				live = life
				break
			end
		end
		if not life then
			return
		end
	end
	local isAwake = awake == life.place.id
	if isAwake ~= life.isLit then
		life.isLit = isAwake
		for _, deer in life.deer do
			deer.antlers.Material = if isAwake
				then Enum.Material.Neon
				else Enum.Material.SmoothPlastic
			deer.antlers.Color = if isAwake then WildScene.Tone(life.place.id) else HORN
		end
	end
	if now > life.lookAt then
		life.lookAt = now + LOOK_SECONDS
		lookRound(life, now)
	end
	local parts, frames = {} :: { BasePart }, {} :: { CFrame }
	for _, deer in life.deer do
		stepDeer(life, deer, dt, now, parts, frames)
	end
	for _, swimmer in life.swimmers do
		stepSwimmer(swimmer, dt, now, parts, frames)
	end
	for _, leaper in life.leapers do
		stepLeaper(life, leaper, now, parts, frames)
	end
	if #parts > 0 then
		workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function WildAnimals.Clear()
	if live then
		live.folder:Destroy()
		live = nil
	end
end

return table.freeze(WildAnimals)
