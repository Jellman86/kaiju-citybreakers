--!strict

-- A commander sent flying by the kaiju. The server decides who and how hard. Here
-- our own body is thrown if we are still in the fight, everybody's flight gets a
-- streak, a whistle and a thump, and a flight that ended our turn is measured.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local BodyThrow = require(ReplicatedStorage.Shared.BodyThrow)
local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local FlightBook = require(ReplicatedStorage.Shared.FlightBook)
local Look = require(script.Parent.Parent.Look)
local HudScale = require(script.Parent.Parent.HudScale)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type Flight = {
	character: Model,
	middle: BasePart,
	trail: Trail,
	held: { Instance },
	startedAt: number,
	speed: number,
	thumpedAt: number,
}

local player = Players.LocalPlayer

local STREAK_SPEED = 45
-- Losing this much speed between two looks is hitting something.
local THUMP_LOSS = 26
local THUMP_GAP = 0.22
local THUMP_RANGE = 700
-- How long somebody can still be getting out of a seat when the throw arrives.
local SEAT_SECONDS = 0.6
-- Lying this far above where they were hit, on something built, is lying on a roof.
local ROOF_HEIGHT = 20
-- How long somebody who is back on their feet can read how far they went.
local READ_SECONDS = 3.5
local BOARD_HEIGHT = 32
local NEW_BEST = FlightBook.NewBest
local DUST = Color3.fromRGB(196, 188, 174)

local LaunchController = {}

local flights = {} :: { [Model]: Flight }
local gui: ScreenGui? = nil
local distanceLabel: TextLabel? = nil
local landingLabel: TextLabel? = nil
-- What there is to beat, small, under how far it was.
local boardLabel: TextLabel? = nil
local shownDistance = -1
-- Our own flight, for the counter: where it began, and when it came to rest.
-- One that was thrown clear of a crash plays on, so theirs is higher up, out of the way of
-- what they build with, and goes again by itself.
local measuring: {
	character: Model,
	from: Vector3,
	furthest: number,
	ended: boolean,
	isCleared: boolean,
	hidesAt: number,
	-- The longest flight on the server as this one began.
	bestBefore: number,
}? =
	nil
local result: string? = nil
local best = 0

local function land(flight: Flight)
	flights[flight.character] = nil
	for _, held in flight.held do
		held:Destroy()
	end
end

local function follow(character: Model)
	local middle = BodyThrow.Middle(character)
	if not middle then
		return
	end
	local known = flights[character]
	if known then
		land(known)
	end
	local function corner(height: number): Attachment
		local attachment = Instance.new("Attachment")
		attachment.Name = "FlightStreak"
		attachment.Position = Vector3.new(0, height, 0)
		attachment.Parent = middle
		return attachment
	end
	local top, bottom = corner(1), corner(-1)
	local trail = Instance.new("Trail")
	trail.Name = "FlightTrail"
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	trail.Transparency = NumberSequence.new(0.45, 1)
	trail.WidthScale = NumberSequence.new(1, 0.2)
	trail.LightEmission = 0.4
	trail.LightInfluence = 0.5
	trail.Lifetime = 0.45
	trail.FaceCamera = true
	trail.Parent = middle
	flights[character] = {
		character = character,
		middle = middle,
		trail = trail,
		held = { top, bottom, trail },
		startedAt = os.clock(),
		speed = 0,
		thumpedAt = 0,
	}
	Sfx.Play("Flung", middle.Position)
end

local function thump(flight: Flight, loss: number)
	flight.thumpedAt = os.clock()
	local at = flight.middle.Position
	local camera = workspace.CurrentCamera
	if not camera or (camera.CFrame.Position - at).Magnitude > THUMP_RANGE then
		return
	end
	local force = math.clamp(loss / 110, 0.25, 1)
	Sfx.Play("BodyThump", at, force)
	DustPool.Burst(CFrame.new(at - Vector3.new(0, 1.5, 0)), {
		count = math.floor(5 + 9 * force),
		size = 2.5 + 4 * force,
		speed = 8 + 14 * force,
		lifetime = 0.9,
		color = DUST,
		spread = 85,
		opacity = 0.55,
	})
	if flight.character == player.Character then
		CameraShake.Add(0.2 + 0.3 * force)
	end
end

-- Cleared away in a puff, so that nobody is left lying in the street.
local function vanish(character: Model)
	local middle = BodyThrow.Middle(character)
	if middle then
		DustPool.Burst(CFrame.new(middle.Position - Vector3.new(0, 1, 0)), {
			count = 14,
			size = 5,
			speed = 9,
			lifetime = 1,
			color = Color3.fromRGB(238, 242, 248),
			spread = 80,
			opacity = 0.8,
			acceleration = Vector3.new(0, 7, 0),
		})
		Sfx.Play("Wings", middle.Position, 0.5)
	end
	local function hide(thing: Instance)
		if thing:IsA("BasePart") or thing:IsA("Decal") then
			thing.Transparency = 1
		elseif
			thing:IsA("ParticleEmitter")
			or thing:IsA("Trail")
			or thing:IsA("Beam")
			or thing:IsA("Light")
			or thing:IsA("BillboardGui")
		then
			(thing :: any).Enabled = false
		end
	end
	for _, thing in character:GetDescendants() do
		hide(thing)
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

-- Our own body, still in the fight: over we go, and up again when told.
local function tumble(character: Model, velocity: Vector3)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then
		return
	end
	local startedAt = os.clock()
	while humanoid.SeatPart and os.clock() - startedAt < SEAT_SECONDS do
		task.wait()
	end
	if
		humanoid.SeatPart
		or humanoid.Health <= 0
		or character:GetAttribute(LaunchRules.TumbleAttribute) ~= velocity
	then
		return
	end
	humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	CameraShake.Add(0.45, "Flung")
	BodyThrow.Send(character, velocity)
end

local function stand(character: Model)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if
		humanoid
		and humanoid.Health > 0
		and humanoid:GetState() == Enum.HumanoidStateType.Physics
	then
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end
end

-- Where the two lines are: at the foot of the screen, or over the middle of it.
local function place()
	local label, landing, board = distanceLabel, landingLabel, boardLabel
	if not label or not landing or not board then
		return
	end
	local isHigh = measuring ~= nil and measuring.isCleared
	local size = HudScale.Get(0.6)
	-- With room for the small one under it.
	local foot = -10 - BOARD_HEIGHT * size
	label.Position = if isHigh then UDim2.fromScale(0.5, 0.4) else UDim2.new(0.5, 0, 1, foot)
	-- On top of the other one, however big that is on this screen.
	landing.Position = if isHigh
		then UDim2.new(0.5, 0, 0.4, 44 * size)
		else UDim2.new(0.5, 0, 1, foot - 72 * size)
	-- Under both of them, or in the place of the one that has nothing to say.
	board.Position = if isHigh
		then UDim2.new(0.5, 0, 0.4, ((if landing.Text == "" then 0 else 44) + BOARD_HEIGHT) * size)
		else UDim2.new(0.5, 0, 1, -10)
end

local function begin(character: Model, from: Vector3, isCleared: boolean)
	local known = FlightBook.Get()
	measuring = {
		character = character,
		from = from,
		furthest = 0,
		ended = false,
		isCleared = isCleared,
		hidesAt = math.huge,
		bestBefore = known and known.metres or 0,
	}
	result = nil
	shownDistance = -1
	if boardLabel then
		boardLabel.Text = ""
	end
	place()
	if landingLabel then
		landingLabel.Text = if isCleared then "RAMMED IT!" else ""
		if isCleared then
			Look.Pop(landingLabel, 1.6)
		end
	end
end

local function watchCharacter(owner: Player, character: Model)
	local function tumbled()
		local velocity = character:GetAttribute(LaunchRules.TumbleAttribute)
		if typeof(velocity) == "Vector3" then
			follow(character)
			if owner == player then
				local from = character:GetAttribute(LaunchRules.ClearedAttribute)
				if typeof(from) == "Vector3" then
					begin(character, from, true)
				elseif measuring and measuring.isCleared then
					measuring, result = nil, nil
				end
				tumble(character, velocity)
			end
		elseif owner == player then
			local flight = flights[character]
			if flight and measuring and measuring.isCleared then
				-- What they walk from here on is no part of it.
				land(flight)
			end
			stand(character)
		end
	end
	local function flung()
		local from = character:GetAttribute(LaunchRules.FlungAttribute)
		if typeof(from) ~= "Vector3" then
			-- They have got hold of its back, and are not flying any more (FlightController).
			local flight = flights[character]
			if flight then
				land(flight)
			end
			if owner == player then
				measuring, result = nil, nil
			end
			return
		end
		follow(character)
		if owner == player then
			CameraShake.Add(0.8, "Flung")
			begin(character, from, false)
		end
	end
	character:GetAttributeChangedSignal(LaunchRules.TumbleAttribute):Connect(tumbled)
	character:GetAttributeChangedSignal(LaunchRules.FlungAttribute):Connect(flung)
	character:GetAttributeChangedSignal(LaunchRules.GoneAttribute):Connect(function()
		vanish(character)
	end)
	if character:GetAttribute(LaunchRules.GoneAttribute) then
		vanish(character)
	end
end

local function watchPlayer(owner: Player)
	owner.CharacterAdded:Connect(function(character)
		watchCharacter(owner, character)
	end)
	if owner.Character then
		watchCharacter(owner, owner.Character)
	end
end

local function buildCounter()
	local screen = Instance.new("ScreenGui")
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.Name = "FlightHud"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 19
	screen.Enabled = false
	screen.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local label = UiKit.Label(
		screen,
		UDim2.new(0.5, 0, 1, -24),
		UDim2.fromOffset(720, 74),
		62,
		Look.Color.Yellow,
		Look.Face.Shout
	)
	label.Name = "Distance"
	label.AnchorPoint = Vector2.new(0.5, 1)
	Look.Outline(label, 6)
	HudScale.Attach(label, 0.6)
	local landing = UiKit.Label(
		screen,
		UDim2.new(0.5, 0, 1, -92),
		UDim2.fromOffset(720, 46),
		36,
		Look.Color.White,
		Look.Face.Shout
	)
	landing.Name = "Landing"
	landing.AnchorPoint = Vector2.new(0.5, 1)
	Look.Outline(landing, 5)
	HudScale.Attach(landing, 0.6)
	local board = UiKit.Label(
		screen,
		UDim2.new(0.5, 0, 1, -10),
		UDim2.fromOffset(720, BOARD_HEIGHT),
		25,
		Look.Color.White,
		Look.Face.Shout
	)
	board.Name = "ServerBest"
	board.AnchorPoint = Vector2.new(0.5, 1)
	Look.Outline(board, 4)
	HudScale.Attach(board, 0.6)
	landingLabel = landing
	distanceLabel = label
	boardLabel = board
	HudScale.Bind(landing, place)
	screen.Parent = player:WaitForChild("PlayerGui")
	gui = screen
end

-- Somewhere funny to come down, or nil.
local function landedOn(character: Model, at: Vector3, from: Vector3): string?
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { workspace.Terrain }
	-- From above, as a body goes under. All of The Deep is under water.
	local sea = workspace:Raycast(at + Vector3.new(0, 40, 0), Vector3.new(0, -44, 0), params)
	if
		sea
		and sea.Material == Enum.Material.Water
		and WorldPlan.RegionAt(at.X) ~= WorldPlan.Deep
	then
		return "SPLASH!"
	end
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.RespectCanCollide = true
	local under = workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -8, 0), params)
	local model = under and under.Instance:FindFirstAncestorOfClass("Model")
	while model do
		if CollectionService:HasTag(model, VehicleContract.Tag) then
			local archetype = model:GetAttribute(VehicleContract.Attribute.Archetype)
			return if VehicleContract.Flies(archetype) then "YOU LANDED ON A GUNSHIP!" else nil
		end
		model = model:FindFirstAncestorOfClass("Model")
	end
	return if under
			and under.Instance ~= workspace.Terrain
			and at.Y - from.Y > ROOF_HEIGHT
		then "ROOFTOP LANDING!"
		else nil
end

-- Counts up while we fly, then says what it came to. Afterwards the card that says
-- when we are back takes its place, and repeats it.
local function measure()
	local screen, label = gui, distanceLabel
	if not screen or not label then
		return
	end
	local own = measuring
	if not own or player.Character ~= own.character or os.clock() > own.hidesAt then
		measuring = nil
		result = nil
		screen.Enabled = false
		return
	end
	local middle = BodyThrow.Middle(own.character)
	if middle and not own.ended then
		own.furthest = math.max(own.furthest, LaunchRules.Distance(own.from, middle.Position))
		if own.furthest ~= shownDistance then
			shownDistance = own.furthest
			label.Text = `{own.furthest}m`
		end
	end
	local gone = own.character:GetAttribute(LaunchRules.GoneAttribute) == true
	if not own.ended and (gone or flights[own.character] == nil) then
		own.ended = true
		if own.isCleared then
			own.hidesAt = os.clock() + READ_SECONDS
		end
		local record = best > 0 and own.furthest > best
		best = math.max(best, own.furthest)
		local words = if record
			then `YOU FLEW {own.furthest}m. YOUR BEST YET!`
			else `YOU FLEW {own.furthest}m!`
		label.Text = words
		result = words
		local funny = if middle then landedOn(own.character, middle.Position, own.from) else nil
		if funny and landingLabel then
			landingLabel.Text = funny
			Look.Pop(landingLabel, 1.3)
		elseif own.isCleared and landingLabel then
			landingLabel.Text = ""
		end
		place()
	end
	-- The server may be a moment later than this device to say that it is a new one.
	local board = boardLabel
	if own.ended and board then
		local words =
			FlightBook.Words(FlightBook.Get(), own.bestBefore, player.UserId, own.furthest)
		if board.Text ~= words then
			board.Text = words
			board.TextColor3 = if words == NEW_BEST then Look.Color.Yellow else Look.Color.White
			if words == NEW_BEST then
				Look.Pop(board, 1.5)
			end
		end
	end
	screen.Enabled = own.furthest > 0 and not gone
end

-- What our last flight came to in words and in metres, once it is over.
function LaunchController.Result(): (string?, number)
	return result, if measuring then measuring.furthest else 0
end

-- And what there is to beat, or that they have.
function LaunchController.Board(): string
	return if result and boardLabel then boardLabel.Text else ""
end

local function look()
	local now = os.clock()
	for character, flight in flights do
		if not flight.middle:IsDescendantOf(workspace) then
			land(flight)
			continue
		end
		local speed = flight.middle.AssemblyLinearVelocity.Magnitude
		local elapsed = now - flight.startedAt
		if flight.speed - speed > THUMP_LOSS and now - flight.thumpedAt > THUMP_GAP then
			thump(flight, flight.speed - speed)
		end
		flight.speed = speed
		flight.trail.Enabled = speed > STREAK_SPEED
		if
			elapsed > LaunchRules.Longest(LaunchRules.LongestFlight, workspace.Gravity)
			or (elapsed > LaunchRules.ShortestTumble and speed < LaunchRules.RestingSpeed)
		then
			land(flights[character])
		end
	end
	measure()
end

function LaunchController.Start()
	buildCounter()
	for _, owner in Players:GetPlayers() do
		watchPlayer(owner)
	end
	Players.PlayerAdded:Connect(watchPlayer)
	RunService.Heartbeat:Connect(look)
end

return table.freeze(LaunchController)
