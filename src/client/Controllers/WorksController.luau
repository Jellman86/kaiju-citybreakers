--!strict

-- Shows a factory at work. Near one, its line is drawn (WorksScene) and the board over its
-- door says what is being built and how much longer that takes. Whoever has paid for a
-- vehicle to drive is told to stay close, wherever they look. Over every factory that stands
-- there is a sign, and a commander's own has a marker until they have been there.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local CityState = require(ReplicatedStorage.Shared.World.CityState)
local ControlMode = require(script.Parent.Parent.ControlMode)
local BuildingSign = require(script.Parent.Parent.World.BuildingSign)
local FirstRoundStage = require(script.Parent.Parent.FirstRoundStage)
local GuideRules = require(ReplicatedStorage.Shared.GuideRules)
local HudScale = require(script.Parent.Parent.HudScale)
local InView = require(script.Parent.Parent.InView)
local Look = require(script.Parent.Parent.Look)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Rumble = require(script.Parent.Parent.Effects.Rumble)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local Realm = require(script.Parent.Parent.World.Realm)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local WorksRules = require(ReplicatedStorage.Shared.WorksRules)
local WorksScene = require(script.Parent.Parent.World.WorksScene)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local C, Face = Look.Color, Look.Face
local MADE = WorksRules.Attribute
local LOOK_SECONDS = 0.25
local SEEN, HYSTERESIS = 330, 40
-- The belt and the arms are not drawn this far off, unless something is on them.
local BOARD_SEEN = 210
-- The real one takes a moment to get here after it has left the hall.
local LINGER_SECONDS = 0.35
local HALL = Vector3.new(74, 32, 34)
-- Holds the hall and what has just come out of it. Out of the picture it is drawn every
-- so many frames.
local HALL_REACH = 130
local UNSEEN_EVERY = 3
local TANK_AT, AIR_AT = CFrame.new(0, 2, -30), CFrame.new(30, 70, -10)
local BOARD_AT = CFrame.new(0, 28.4, -19.6)
-- Whoever has been this near their factory knows where it is, and further off than the second
-- they are somewhere else altogether.
local KNOWN, FAR = 75, 900
local MARKER_HEIGHT = 74
-- What the card says when it sends them there itself, with a marker of its own.
local CARD_MARKS: { [string]: boolean } =
	table.freeze({ factory = true, depot = true, buyTank = true, army = true, upgrade = true })

type Board = {
	part: Part,
	what: TextLabel,
	detail: TextLabel,
	fill: Frame,
	track: Frame,
}
type Works = {
	city: WorldPlan.CityPlan,
	frame: CFrame,
	wide: number,
	id: string,
	scene: WorksScene.Scene?,
	board: Board?,
	sign: Model?,
	job: WorksScene.Job?,
	ends: number,
	-- Time gone by since it was last drawn, and whose turn it is.
	wait: number,
	turn: number,
}

local player = Players.LocalPlayer

local WorksController = {}
WorksController.__index = WorksController

function WorksController.new()
	return setmetatable({
		_works = {} :: { Works },
		_folder = nil :: Folder?,
		_plate = nil :: Frame?,
		_plateWhat = nil :: TextLabel?,
		_plateLeft = nil :: TextLabel?,
		-- When the one this player is waiting for is due, by the server's clock.
		_dueAt = nil :: number?,
		-- Whether they have been at their factory in this round.
		_knowsWay = false,
		_clock = LOOK_SECONDS,
		_connections = {} :: { RBXScriptConnection },
	}, WorksController)
end

local function shopOf(cityId: string): Instance?
	local shops = ReplicatedStorage:FindFirstChild(UnitContract.ShopsName)
	return if shops then shops:FindFirstChild(cityId) else nil
end

local function read(shop: Instance, name: string): number
	local value = shop:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

local function unitName(unitId: string): string
	local unit = UnitContract.Get(unitId)
	return string.upper(if unit then UnitContract.Label(unit, MapRoster.InPlay().id) else unitId)
end

local function makeBoard(works: Works, parent: Instance): Board
	local part = Instance.new("Part")
	part.Name = "WorksBoard"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Metal
	part.Color = Color3.fromRGB(24, 22, 22)
	part.Size = Vector3.new(30, 6.4, 0.6)
	part.CFrame = works.frame * BOARD_AT
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 24
	gui.LightInfluence = 0
	gui.MaxDistance = BOARD_SEEN
	gui.Parent = part
	local function words(name: string, y: number, height: number, color: Color3): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0.04, y)
		label.Size = UDim2.fromScale(0.92, height)
		label.FontFace = Face.Plate
		label.TextColor3 = color
		label.TextScaled = true
		label.Parent = gui
		return label
	end
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.BorderSizePixel = 0
	track.BackgroundColor3 = Color3.fromRGB(58, 54, 50)
	track.Position = UDim2.fromScale(0.04, 0.86)
	track.Size = UDim2.fromScale(0.92, 0.08)
	track.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.BackgroundColor3 = C.Yellow
	fill.Size = UDim2.fromScale(0, 1)
	fill.Parent = track
	part.Parent = parent
	return {
		part = part,
		what = words("What", 0.05, 0.5, C.Yellow),
		detail = words("Detail", 0.55, 0.28, C.Bone),
		fill = fill,
		track = track,
	}
end

local function putAway(works: Works)
	if works.scene then
		WorksScene.Destroy(works.scene)
		works.scene = nil
	end
	if works.board then
		works.board.part:Destroy()
		works.board = nil
	end
end

function WorksController:_enter(region: WorldPlan.Region)
	for _, works in self._works do
		putAway(works)
		if works.sign then
			works.sign:Destroy()
		end
	end
	table.clear(self._works)
	local plan = WorldPlan.Get()
	for index, city in WorldPlan.CitiesOf(region.id) do
		local building = plan.buildingById[`factory_{city.cityId}`]
		if building then
			table.insert(self._works, {
				city = city,
				frame = building.cframe,
				wide = building.size.X / HALL.X,
				id = building.id,
				scene = nil,
				board = nil,
				sign = BuildingSign.Build(
					BuildingSign.Factory,
					building.cframe,
					building.size.X / HALL.X,
					self._folder :: Folder
				),
				job = nil,
				ends = 0,
				wait = 0,
				turn = index,
			})
		end
	end
end

-- What is on the line there, by the shop's own word.
local function jobOf(works: Works, shop: Instance): WorksScene.Job?
	local unitId = shop:GetAttribute(MADE.Making)
	local unit = UnitContract.Get(unitId)
	local bodies = ReplicatedStorage:FindFirstChild(WorksRules.BodiesName)
	local body = if bodies and unit
		then bodies:FindFirstChild(`{MapRoster.InPlay().id}_{unit.id}`)
		else nil
	if not unit or not body or not body:IsA("Model") then
		return nil
	end
	local from = read(shop, MADE.From)
	local flies = unit.archetype == "Helicopter"
	return {
		from = from,
		seconds = read(shop, MADE.By) - from,
		body = body,
		flies = flies,
		to = works.city.factory * (if flies then AIR_AT else TANK_AT),
	}
end

function WorksController:_sort()
	local camera = workspace.CurrentCamera
	local ruins = CityState.GetFolder()
	for _, works in self._works do
		if works.sign then
			works.sign.Parent = if ruins:GetAttribute(works.id) then nil else self._folder
		end
	end
	if not camera or not PropPieces.Has("WorksBelt") then
		return
	end
	for _, works in self._works do
		local distance = (camera.CFrame.Position - works.frame.Position).Magnitude
		local limit = if works.scene then SEEN + HYSTERESIS else SEEN
		local wanted = distance < limit and not ruins:GetAttribute(works.id)
		if wanted and not works.scene then
			local rich = player:GetAttribute("ReducedEffects") ~= true
			works.scene = WorksScene.New(works.frame, works.wide, self._folder :: Folder, rich)
			works.board = makeBoard(works, self._folder :: Folder)
		elseif not wanted and works.scene then
			putAway(works)
		end
	end
end

local function writeBoard(works: Works, shop: Instance, now: number)
	local board = works.board
	if not board then
		return
	end
	local making = shop:GetAttribute(MADE.Making)
	local isBusy = type(making) == "string" and making ~= ""
	board.track.Visible = isBusy
	if not isBusy then
		board.what.Text = "FACTORY"
		board.detail.Text = "READY TO BUILD"
		return
	end
	local from, by = read(shop, MADE.From), read(shop, MADE.By)
	local waiting = read(shop, MADE.Waiting)
	board.what.Text = unitName(making :: string)
	board.detail.Text = if waiting > 0 then `BUILDING, {waiting} MORE TO COME` else "BUILDING NOW"
	board.fill.Size = UDim2.fromScale(math.clamp((now - from) / math.max(by - from, 0.1), 0, 1), 1)
end

-- Says so when the one they were waiting for is done, with another behind it or not.
function WorksController:_waitFor(due: number?, now: number)
	local before = self._dueAt
	self._dueAt = due
	if
		before
		and before ~= due
		-- Not if it was called off half way.
		and now >= before - LOOK_SECONDS * 2
		and player:GetAttribute("RoundActive") == true
	then
		Sfx.Play("UnitReady")
		Rumble.Play("Good")
	end
end

-- For whoever is waiting to get into one.
function WorksController:_writePlate(now: number)
	local plate = self._plate :: Frame
	local cityId = player:GetAttribute("AssignedCityId")
	local shop = if type(cityId) == "string" then shopOf(cityId) else nil
	local making = if shop then shop:GetAttribute(MADE.Making) else nil
	if
		not shop
		or type(making) ~= "string"
		or shop:GetAttribute(MADE.Rider) ~= player.UserId
		or player:GetAttribute("RoundActive") ~= true
	then
		plate.Visible = false
		self:_waitFor(nil, now)
		return
	end
	self:_waitFor(read(shop, MADE.By), now)
	local left = math.max(0, math.ceil(read(shop, MADE.By) - now));
	(self._plateWhat :: TextLabel).Text = `YOUR {unitName(making)} IS BEING BUILT`
	(self._plateLeft :: TextLabel).Text = tostring(left)
	plate.Visible = true
end

-- The way to their own factory, until they have been there once in the round.
function WorksController:_mark()
	local isActive = player:GetAttribute("RoundActive") == true
	self._knowsWay = self._knowsWay and isActive
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local cityId = player:GetAttribute("AssignedCityId")
	local mine: Works? = nil
	for _, works in self._works do
		if works.city.cityId == cityId then
			mine = works
		end
	end
	if
		not isActive
		or self._knowsWay
		or not mine
		or not mine.sign
		or not mine.sign.Parent
		or not root
		or not root:IsA("BasePart")
		or not PlayerRole.IsHuman(player)
		or ControlMode.IsInJet()
		or CARD_MARKS[player:GetAttribute(GuideRules.StepAttribute) or ""]
		or not FirstRoundStage.Shows("Sites")
	then
		MarkerLayer.Hide("Factory")
		return
	end
	local place = mine.frame.Position
	local distance = ((place - root.Position) * Vector3.new(1, 0, 1)).Magnitude
	self._knowsWay = distance < KNOWN
	if self._knowsWay or distance > FAR then
		MarkerLayer.Hide("Factory")
		return
	end
	MarkerLayer.Show("Factory", {
		world = place + Vector3.new(0, MARKER_HEIGHT, 0),
		text = "FACTORY",
		color = C.Yellow,
		icon = "Factory",
		priority = MarkerLayer.Priority.Site,
		distance = distance,
	})
end

function WorksController:_step(dt: number)
	self._clock += dt
	local now = workspace:GetServerTimeNow()
	if self._clock >= LOOK_SECONDS then
		self._clock = 0
		self:_sort()
		for _, works in self._works do
			local shop = if works.board then shopOf(works.city.cityId) else nil
			if shop then
				writeBoard(works, shop, now)
			end
		end
		self:_writePlate(now)
		self:_mark()
	end
	local camera = workspace.CurrentCamera
	local view = if camera then InView.Of(camera) else nil
	for _, works in self._works do
		local scene = works.scene
		if not scene then
			works.job = nil
			continue
		end
		-- The line goes by the server's clock, so it is where it should be when seen again.
		works.wait += dt
		works.turn += 1
		if
			view
			and works.turn % UNSEEN_EVERY ~= 0
			and not InView.Sees(view, works.frame.Position - view.eye, HALL_REACH)
		then
			continue
		end
		local shop = shopOf(works.city.cityId)
		local job = if shop then jobOf(works, shop) else nil
		if job then
			works.job = job
			works.ends = job.from + job.seconds + LINGER_SECONDS
		elseif works.job and (now > works.ends or now < works.ends - LINGER_SECONDS - 0.3) then
			-- Out and gone, or called off half way.
			works.job = nil
		end
		WorksScene.Step(scene, works.wait, works.job)
		works.wait = 0
	end
end

function WorksController:_buildPlate()
	local gui = Instance.new("ScreenGui")
	gui.Name = "WorksHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.Parent = player:WaitForChild("PlayerGui")
	local plate = Instance.new("Frame")
	plate.Name = "BeingBuilt"
	plate.AnchorPoint = Vector2.new(0.5, 0)
	plate.Position = UDim2.fromScale(0.5, 0.24)
	plate.Size = UDim2.fromOffset(380, 58)
	plate.Visible = false
	plate.Parent = gui
	Look.Dress(plate, "Plate", C.Soot)
	HudScale.Attach(plate, 0.75)
	MarkerLayer.KeepClear(plate)
	local function words(name: string, x: number, y: number, size: UDim2, text: number): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(x, y)
		label.Size = size
		label.FontFace = Face.Plate
		label.TextSize = text
		label.TextColor3 = C.Bone
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.ZIndex = 2
		label.Parent = plate
		return label
	end
	local cog = Look.Icon(plate, "Cog", 34, C.Yellow)
	cog.AnchorPoint = Vector2.new(0, 0.5)
	cog.Position = UDim2.new(0, 12, 0.5, -2)
	cog.ZIndex = 2
	self._plateWhat = words("What", 56, 7, UDim2.new(1, -116, 0, 24), 19)
	local stay = words("Stay", 56, 30, UDim2.new(1, -116, 0, 18), 14)
	stay.FontFace = Face.Strong
	stay.TextColor3 = C.Ash
	stay.Text = "Stay by the factory. You get in when it is done."
	local left = words("Left", 0, 0, UDim2.new(1, -16, 1, -4), 34)
	left.TextXAlignment = Enum.TextXAlignment.Right
	left.TextColor3 = C.Yellow
	self._plateLeft = left
	self._plate = plate
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			if plate.Visible then
				cog.Rotation = (cog.Rotation + dt * 90) % 360
			end
		end)
	)
end

function WorksController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "LocalWorks"
	folder.Parent = workspace
	self._folder = folder
	self:_buildPlate()
	table.insert(
		self._connections,
		Realm.Observe(function(region)
			self:_enter(region)
		end)
	)
	table.insert(
		self._connections,
		RunService.PreRender:Connect(function(dt)
			self:_step(dt)
		end)
	)
end

function WorksController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, works in self._works do
		putAway(works)
	end
	MarkerLayer.Hide("Factory")
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return WorksController
