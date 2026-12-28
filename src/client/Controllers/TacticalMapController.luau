--!strict

-- Minimap, full-screen tactical map and the on-screen objective marker. The land and the
-- streets are a picture drawn from the same plan (tools/landform/map.py); the houses are
-- drawn here, because they turn dark as they fall.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local Bar = require(script.Parent.Parent.Bar)
local CityCommander = require(script.Parent.Parent.CityCommander)
local HudScale = require(script.Parent.Parent.HudScale)
local Look = require(script.Parent.Parent.Look)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local AirbaseContract = require(ReplicatedStorage.Shared.AirbaseContract)
local CityState = require(ReplicatedStorage.Shared.World.CityState)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local KaijuIntel = require(ReplicatedStorage.Shared.KaijuIntel)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local NestContract = require(ReplicatedStorage.Shared.NestContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local SupplyContract = require(ReplicatedStorage.Shared.SupplyContract)
local TreasureRules = require(ReplicatedStorage.Shared.TreasureRules)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local WildRules = require(ReplicatedStorage.Shared.WildRules)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)
local PanelState = require(script.Parent.Parent.PanelState)
local Sfx = require(script.Parent.Parent.Effects.Sfx)

local TacticalMapController = {}
TacticalMapController.__index = TacticalMapController

local rgb = Color3.fromRGB
local player = Players.LocalPlayer

-- What is drawn: the map the round is on, and how far it reaches from its middle.
local REACH = { island = 4110, deep = 3040, moon = 2400 } :: { [string]: number }
local region: WorldPlan.Region = WorldPlan.Island
local reachOut = REACH.island
local MINIMAP_SIZE = 148
local MARKER_INTERVAL = 0.1
local OBJECTIVE_SECONDS = 0.1
local objectiveClock = 0
-- How wide the big map has to be for its pins to be as big as they are written.
local FULL_WIDTH = 480
local LEGEND_ROW = 22
-- The names on it, and on a phone, where only the cities, whoever is about and what there is to
-- do have one: with every name on it none could be read.
local NAME_SIZE, SMALL_NAME_SIZE = 15, 11
local SMALL_SCALE = 0.8

local C, Face = Look.Color, Look.Face
local COLOR_RUIN = rgb(74, 40, 36)

-- Drawn again whenever the land, a road or a city moves, or one of the reaches above.
local PICTURES = table.freeze({
	island = "rbxassetid://134168277145582",
	deep = "rbxassetid://127597794623523",
	moon = "rbxassetid://91644030481555",
}) :: { [string]: string }
-- What a marker is when it is not a picture.
local ARROW, DOT = "Arrow", "Dot"
local UNIT_ICONS: { [string]: string } =
	table.freeze({ Scout = "Look", Tank = "Tank", SiegeTank = "Tank", Gunship = "Gunship" })

local function unitIcon(id: string): string
	return if id == "Gunship" and region == WorldPlan.Deep
		then "Submarine"
		else UNIT_ICONS[id] or "Tank"
end

local STYLE_COLORS: { [string]: Color3 } = {
	Downtown = rgb(176, 188, 204),
	Harbour = rgb(236, 226, 204),
	Industrial = rgb(196, 150, 118),
	Fortress = rgb(158, 164, 156),
	Town = rgb(214, 196, 172),
	Reef = rgb(170, 238, 232),
	Foundry = rgb(232, 176, 104),
	Outpost = rgb(216, 226, 220),
	MoonGarden = rgb(255, 178, 226),
	MoonPort = rgb(255, 214, 140),
	MoonMine = rgb(255, 158, 110),
	MoonStation = rgb(164, 216, 255),
	MoonCamp = rgb(214, 214, 224),
}

type Marker = {
	symbol: string,
	image: ImageLabel,
	icon: ImageLabel?,
	label: TextLabel?,
	-- As it was last drawn, and in which turn. A map with one marker touched is laid out and
	-- painted again as a whole, so nothing is written that is there already.
	turn: number,
	size: number,
	color: Color3?,
	position: Vector3?,
	rotation: number,
}
type Surface = {
	canvas: Frame,
	turn: number,
	markers: { [string]: Marker },
	scale: number,
	buildings: { [string]: Frame },
}
type CoreRow = { frame: Frame, name: TextLabel, bar: Bar.Bar, detail: TextLabel }

local function text(parent: Instance, content: string, size: number, color: Color3): TextLabel
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.FontFace = Face.Strong
	label.TextSize = size
	label.TextColor3 = color
	label.Text = content
	label.Parent = parent
	return label
end

-- A picture on a dot of its colour, a bare dot, or an arrow for whoever faces a way.
local function symbolImage(parent: Instance, symbol: string, size: number): ImageLabel
	local image = Look.Shape(parent, if symbol == ARROW then "Chevron" else "Disc")
	image.Size = UDim2.fromOffset(size, size)
	if symbol ~= ARROW and symbol ~= DOT then
		local icon = Look.Icon(image, symbol, size, C.Ink)
		icon.AnchorPoint = Vector2.new(0.5, 0.5)
		icon.Position = UDim2.fromScale(0.5, 0.5)
		icon.Size = UDim2.fromScale(0.66, 0.66)
	end
	return image
end

local function toMap(x: number, z: number): (number, number)
	return (x - region.originX + reachOut) / (reachOut * 2), (z + reachOut) / (reachOut * 2)
end

local function mapPosition(position: Vector3): UDim2
	local u, v = toMap(position.X, position.Z)
	return UDim2.fromScale(math.clamp(u, 0.01, 0.99), math.clamp(v, 0.01, 0.99))
end

local function yawDegrees(frame: CFrame): number
	local look = frame.LookVector
	return math.deg(math.atan2(look.X, -look.Z))
end

local function piece(
	parent: Instance,
	position: UDim2,
	size: UDim2,
	color: Color3,
	z: number
): Frame
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = position
	frame.Size = size
	frame.BackgroundColor3 = color
	frame.BorderSizePixel = 0
	frame.ZIndex = z
	frame.Parent = parent
	return frame
end

-- Stops when the map has been thrown away to draw the other one.
local function drawSurface(canvas: Frame, detailed: boolean): { [string]: Frame }
	local picture = Instance.new("ImageLabel")
	picture.Name = "Land"
	picture.Size = UDim2.fromScale(1, 1)
	picture.BackgroundTransparency = 1
	picture.Image = PICTURES[region.id]
	picture.ZIndex = 2
	picture.Parent = canvas
	local buildings = {} :: { [string]: Frame }
	if not detailed then
		return buildings
	end
	for index, building in WorldPlan.Get().buildings do
		if
			WorldPlan.RegionAt(building.cframe.Position.X) ~= region
			-- Nobody has to defend one, and it would say where the kaiju has been.
			or WorldPlan.IsOutpost(building.cityId)
		then
			continue
		end
		local color = STYLE_COLORS[building.style] or STYLE_COLORS.Town
		local span = reachOut * 2
		local block = piece(
			canvas,
			mapPosition(building.cframe.Position),
			UDim2.fromScale(building.size.X / span, building.size.Z / span),
			color:Lerp(rgb(255, 255, 255), math.clamp(building.size.Y / 420, 0, 0.5)),
			4
		)
		block.Rotation = yawDegrees(building.cframe)
		buildings[building.id] = block
		if index % 90 == 0 then
			task.wait()
			if not canvas.Parent then
				return buildings
			end
		end
	end
	return buildings
end

function TacticalMapController.new(roundController: any)
	local self = setmetatable({}, TacticalMapController)
	self._roundController = roundController
	self._gui = nil :: ScreenGui?
	self._minimap = nil :: Surface?
	self._minimapButton = nil :: TextButton?
	self._fullMap = nil :: Surface?
	self._mirror = nil :: Surface?
	self._mirrorSeen = nil :: (() -> boolean)?
	self._nameLegend = nil :: (() -> ())?
	self._fullPanel = nil :: Frame?
	self._closeButton = nil :: TextButton?
	self._coreColumn = nil :: Frame?
	self._coreRows = {} :: { CoreRow }
	self._pad = nil :: any
	self._open = false
	self._clock = 0
	self._connections = {} :: { RBXScriptConnection }
	return self
end

local function newCanvas(parent: Instance): Frame
	local canvas = Instance.new("Frame")
	canvas.Name = "Canvas"
	canvas.Size = UDim2.fromScale(1, 1)
	canvas.BackgroundColor3 = rgb(38, 92, 128)
	canvas.BorderSizePixel = 0
	canvas.ClipsDescendants = true
	canvas.Parent = parent
	return canvas
end

function TacticalMapController:_surface(parent: Frame): Surface
	return { canvas = newCanvas(parent), turn = 0, markers = {}, scale = 1, buildings = {} }
end

-- What each marker stands for, two to a row: only what this side can find on its map.
local function buildLegend(parent: Instance): (Frame, () -> ())
	local legend = Instance.new("Frame")
	legend.Name = "Legend"
	legend.BackgroundTransparency = 1
	legend.Parent = parent
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, 0, 0, LEGEND_ROW)
	grid.CellPadding = UDim2.new()
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = legend
	type Entry = { cell: Frame, picture: ImageLabel, label: TextLabel, commanders: boolean }
	local entries = {} :: { Entry }
	local function entry(symbol: string, color: Color3, words: string, commanders: boolean?): Entry
		local cell = Instance.new("Frame")
		cell.BackgroundTransparency = 1
		cell.LayoutOrder = #entries
		cell.Parent = legend
		local picture = symbolImage(cell, symbol, 20)
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.new(0, 11, 0.5, 0)
		picture.ImageColor3 = color
		local label = text(cell, words, 15, C.Bone)
		label.Position = UDim2.fromOffset(28, 0)
		label.Size = UDim2.new(1, -30, 1, 0)
		label.TextXAlignment = Enum.TextXAlignment.Left
		-- Some of these are twice as long in another language.
		label.TextScaled = true
		local most = Instance.new("UITextSizeConstraint")
		most.MaxTextSize = 15
		most.Parent = label
		local made =
			{ cell = cell, picture = picture, label = label, commanders = commanders == true }
		table.insert(entries, made)
		return made
	end
	entry("Core", C.White, "City")
	local power = entry("Power", C.Yellow, "Power station")
	entry("Strike", C.Yellow, "Airbase")
	local nest = entry("Nest", C.Yellow, "Sky nest")
	entry("Trophy", C.Treasure, "Treasure")
	entry(DOT, C.Blue, "Gun")
	entry(ARROW, C.Blue, "Player")
	entry("Factory", C.Yellow, "Factory", true)
	entry("Drop", C.Yellow, "Supplies", true)
	entry("Tank", C.Blue, "Tank", true)
	entry("Look", C.Blue, "Scout", true)
	local ship = entry("Gunship", C.Blue, "Gunship", true)
	return legend,
		function()
			Look.SetIcon(ship.picture:FindFirstChild("Icon"), unitIcon("Gunship"))
			ship.label.Text = if region == WorldPlan.Deep then "Sub" else "Gunship"
			local isKaiju = PlayerRole.IsKaiju(player)
			-- To a commander it is what the kaiju has woken.
			nest.picture.ImageColor3 = if isKaiju then C.Yellow else C.Red
			local shown = 0
			for _, each in entries do
				local fits = not (each.commanders and isKaiju)
					and not (each == power and GameMode.IsRuin())
				each.cell.Visible = fits
				shown += if fits then 1 else 0
			end
			legend.Size = UDim2.new(1, 0, 0, math.ceil(shown / 2) * LEGEND_ROW)
		end
end

-- Draws everything again when a round is on the other map.
function TacticalMapController:_changeMap()
	local wanted = WorldPlan.Island
	for _, each in WorldPlan.Regions do
		if each.id == MapRoster.InPlay().id then
			wanted = each
		end
	end
	if wanted == region then
		return
	end
	region = wanted
	if self._nameLegend then
		self._nameLegend()
	end
	reachOut = REACH[wanted.id]
	for _, surface in { self._minimap or false, self._fullMap or false, self._mirror or false } do
		if not surface then
			continue
		end
		local parent = surface.canvas.Parent :: Instance
		surface.canvas:Destroy()
		surface.canvas = newCanvas(parent)
		surface.markers = {}
		surface.buildings = {}
		local canvas = surface.canvas
		task.spawn(function()
			local buildings = drawSurface(canvas, surface == self._fullMap)
			-- It may have changed again meanwhile.
			if surface.canvas == canvas then
				surface.buildings = buildings
			end
		end)
	end
end

local function setMarker(
	surface: Surface,
	key: string,
	symbol: string,
	color: Color3,
	size: number,
	position: Vector3,
	rotation: number?,
	caption: string?
)
	-- Every map stands in the same world. The guns of another one are far off this one.
	if WorldPlan.RegionAt(position.X) ~= region then
		return
	end
	-- On a phone the big map is a third as wide as on a television.
	size = math.round(size * surface.scale)
	local marker = surface.markers[key]
	if marker and marker.symbol ~= symbol then
		marker.image:Destroy()
		if marker.label then
			marker.label:Destroy()
		end
		marker = nil
	end
	if not marker then
		local image = symbolImage(surface.canvas, symbol, size)
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.ZIndex = 8
		local captionLabel: TextLabel? = nil
		if caption then
			local created = text(
				surface.canvas,
				caption,
				if surface.scale < SMALL_SCALE then SMALL_NAME_SIZE else NAME_SIZE,
				C.White
			)
			created.AnchorPoint = Vector2.new(0.5, 0)
			created.Size = UDim2.fromOffset(150, 16)
			created.ZIndex = 9
			Look.Outline(created, 2)
			captionLabel = created
		end
		local icon = image:FindFirstChild("Icon")
		marker = {
			symbol = symbol,
			image = image,
			icon = if icon and icon:IsA("ImageLabel") then icon else nil,
			label = captionLabel,
			turn = 0,
			size = size,
			color = nil,
			position = nil,
			rotation = 0,
		}
		surface.markers[key] = marker
	end
	marker.turn = surface.turn
	local image = marker.image
	if marker.size ~= size then
		marker.size = size
		image.Size = UDim2.fromOffset(size, size)
	end
	if marker.color ~= color then
		marker.color = color
		image.ImageColor3 = color
		if marker.icon then
			marker.icon.ImageColor3 = Look.On(color)
		end
	end
	if marker.position ~= position then
		marker.position = position
		image.Position = mapPosition(position)
	end
	local turned = rotation or 0
	if marker.rotation ~= turned then
		marker.rotation = turned
		image.Rotation = turned
	end
	local label = marker.label
	if label and caption then
		label.Text = caption
		label.Visible = caption ~= ""
		-- A city by the edge would have its name cut off, and a player is often in a city.
		local isAbove = string.sub(key, 1, 7) == "player_"
		local canvas = surface.canvas.AbsoluteSize
		local half = label.TextBounds.X / 2 + 5
		local x = image.Position.X.Scale * canvas.X
		local y = image.Position.Y.Scale * canvas.Y + size * 0.5
		label.Position = UDim2.fromOffset(
			math.clamp(x, half, math.max(half, canvas.X - half)),
			if isAbove or y + 18 > canvas.Y then y - size - 16 else y
		)
	end
end

-- Units and built guns come and go all evening, and each has its own marker.
local function forgetStale(surface: Surface)
	for key, marker in surface.markers do
		if marker.turn ~= surface.turn then
			marker.image:Destroy()
			if marker.label then
				marker.label:Destroy()
			end
			surface.markers[key] = nil
		end
	end
end

function TacticalMapController:_drawMarkers(surface: Surface, large: boolean)
	if large then
		surface.scale = math.clamp(surface.canvas.AbsoluteSize.X / FULL_WIDTH, 0.62, 1)
	end
	-- Whether there is room for the names of places as well.
	local named = large and surface.scale >= SMALL_SCALE
	-- Whatever is not drawn again in this turn is thrown away after it (forgetStale).
	surface.turn += 1
	local snapshot = self._roundController:GetSnapshot()
	if snapshot and snapshot.phase == "Active" then
		for _, core in snapshot.coreSnapshots or {} do
			if core.power and not GameMode.IsRuin() then
				setMarker(
					surface,
					`power_{core.cityId}`,
					"Power",
					C.Yellow,
					if large then 30 else 18,
					core.power.position
				)
			end
			if core.position then
				local destroyed = core.state == "Destroyed"
				setMarker(
					surface,
					`core_{core.cityId}`,
					if destroyed then "Boom" else "Core",
					if destroyed
						then C.Red
						elseif core.health < core.maxHealth then C.Yellow
						else C.White,
					if large then 36 else 21,
					core.position,
					nil,
					if large then string.upper(core.displayName) else nil
				)
			end
		end
	end
	local wilds = ReplicatedStorage:FindFirstChild(WildRules.FolderName)
	local awake = if wilds then wilds:GetAttribute(WildRules.Attribute.Awake) else nil
	local wild = if type(awake) == "string" then WorldPlan.WildPlace(awake) else nil
	if wild then
		setMarker(
			surface,
			`wild_{wild.id}`,
			"Star",
			C.Green,
			if large then 34 else 21,
			wild.center,
			nil,
			if named then string.upper(wild.name) else nil
		)
	end
	local treasures = ReplicatedStorage:FindFirstChild(TreasureRules.FolderName)
	for _, state in if treasures then treasures:GetChildren() else {} do
		local place = WorldPlan.WildPlace(state.Name)
		if place and state:GetAttribute(TreasureRules.Attribute.Open) == true then
			setMarker(
				surface,
				`treasure_{place.id}`,
				"Trophy",
				C.Treasure,
				if large then 34 else 20,
				place.center,
				nil,
				if named then string.upper(place.name) else nil
			)
		end
	end
	-- Where the fighters come from, for as long as the hangar stands, and the kaiju's answer to
	-- them. Yellow, with its name on the big map, for whoever has something to do there: a
	-- commander at the base of their own city until it is theirs, a kaiju at one that planes come
	-- from, and at a nest that sleeps. A commander's own keeps its name after that: it is where
	-- they get into a jet.
	local playsKaiju, playsHuman = PlayerRole.IsKaiju(player), PlayerRole.IsHuman(player)
	local ownCity = player:GetAttribute("AssignedCityId")
	local airbases = ReplicatedStorage:FindFirstChild(AirbaseContract.FolderName)
	for _, record in if airbases then airbases:GetChildren() else {} do
		local base = WorldPlan.AirbaseOf(record.Name)
		local isOpen = record:GetAttribute(AirbaseContract.Attribute.Open) == true
		local isOwn = playsHuman and record.Name == ownCity
		local isGoal = if playsHuman then isOwn and not isOpen else playsKaiju and isOpen
		if base and (large or isOwn) then
			setMarker(
				surface,
				`airbase_{record.Name}`,
				"Strike",
				if isGoal then C.Yellow elseif isOpen then C.Blue else C.Steel,
				if not large then 18 elseif isGoal or isOwn then 32 else 26,
				base.center,
				nil,
				if not large then nil elseif isGoal or isOwn then "AIRBASE" else ""
			)
		end
	end
	local nests = ReplicatedStorage:FindFirstChild(NestContract.FolderName)
	for _, record in if nests then nests:GetChildren() else {} do
		local nest = WorldPlan.Nest(record.Name)
		local state = record:GetAttribute(NestContract.Attribute.State)
		local isAwake = state == NestContract.State.Awake
		local isGoal = playsKaiju and state == NestContract.State.Asleep
		if nest and (large or isGoal or isAwake) then
			setMarker(
				surface,
				`nest_{record.Name}`,
				"Nest",
				if isGoal then C.Yellow elseif isAwake then C.Red else C.Steel,
				if not large then 18 elseif isGoal or isAwake then 32 else 26,
				nest.center,
				nil,
				if not large then nil elseif isGoal or isAwake then "SKY NEST" else ""
			)
		end
	end
	if large then
		for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
			local id = turret:GetAttribute(TurretContract.Attribute.Id)
			if turret:IsA("Model") and type(id) == "string" then
				local owner = turret:GetAttribute(TurretContract.Attribute.OwnerTeam)
				setMarker(
					surface,
					`turret_{id}`,
					DOT,
					if owner == PlayerRole.Kaiju
						then C.Red
						elseif owner == PlayerRole.Human then C.Blue
						else C.Steel,
					13,
					turret:GetPivot().Position
				)
			end
		end
	end
	if PlayerRole.IsHuman(player) then
		local supplies = ReplicatedStorage:FindFirstChild(SupplyContract.FolderName)
		for index, record in if supplies then supplies:GetChildren() else {} do
			local position = record:GetAttribute(SupplyContract.Attribute.Position)
			if
				typeof(position) == "Vector3"
				and record:GetAttribute(SupplyContract.Attribute.State)
					== SupplyContract.State.Open
			then
				setMarker(
					surface,
					`supply_{index}`,
					"Drop",
					C.Yellow,
					if large then 26 else 16,
					position
				)
			end
		end
	end
	for _, other in Players:GetPlayers() do
		local root = other.Character and other.Character:FindFirstChild("HumanoidRootPart")
		local role = PlayerRole.Get(other)
		local isKaiju = role == PlayerRole.Kaiju
		if
			root
			and root:IsA("BasePart")
			and role
			and role ~= PlayerRole.Spectator
			-- To the commanders the kaiju is only as visible as their lookouts make it.
			and not (isKaiju and PlayerRole.IsHuman(player))
		then
			local mine = other == player
			setMarker(
				surface,
				`player_{other.UserId}`,
				if isKaiju then "Kaiju" else ARROW,
				if mine then C.White elseif isKaiju then C.Red else C.Blue,
				if isKaiju then (if large then 38 else 24) else (if large then 26 else 19),
				root.Position,
				if isKaiju then nil else yawDegrees(root.CFrame),
				if large then (if mine then "YOU" else other.DisplayName) else nil
			)
		end
	end
	if PlayerRole.IsHuman(player) then
		self:_drawIntel(surface, large)
		return
	end
	local _, aiHumanoid, aiRoot = KaijuLocator.Ai()
	if aiHumanoid and aiRoot and aiHumanoid.Health > 0 then
		setMarker(
			surface,
			"kaiju_ai",
			"Kaiju",
			C.Red,
			if large then 38 else 24,
			aiRoot.Position,
			nil,
			if large then KaijuRoster.Of(KaijuLocator.Character()).name else nil
		)
	end
end

-- The kaiju's last known place, and the units in the field.
function TacticalMapController:_drawIntel(surface: Surface, large: boolean)
	local folder = KaijuIntel.Folder()
	local units = if folder then folder:FindFirstChild(KaijuIntel.UnitsName) else nil
	for key, entry in if units then units:GetAttributes() else {} do
		local unitId, owner, x, z = string.match(tostring(entry), "^(%a+)|(%d+)|(-?%d+)|(-?%d+)$")
		if unitId and x and z then
			setMarker(
				surface,
				`unit_{key}`,
				unitIcon(unitId),
				if tonumber(owner) == player.UserId then C.White else C.Blue,
				if large then 26 else 15,
				Vector3.new(tonumber(x) or 0, 0, tonumber(z) or 0)
			)
		end
	end
	local shops = ReplicatedStorage:FindFirstChild(UnitContract.ShopsName)
	local cityId = player:GetAttribute("AssignedCityId")
	local shop = if shops and type(cityId) == "string" then shops:FindFirstChild(cityId) else nil
	local place = if shop then shop:GetAttribute(UnitContract.ShopAttribute.Position) else nil
	if shop and typeof(place) == "Vector3" then
		local lost = shop:GetAttribute(UnitContract.ShopAttribute.Destroyed) == true
		setMarker(
			surface,
			"factory",
			if lost then "Boom" else "Factory",
			if lost then C.Red else C.Yellow,
			if large then 32 else 18,
			place
		)
	end
	local report = KaijuIntel.Read()
	if report then
		local ago = math.round(workspace:GetServerTimeNow() - report.seenAt)
		setMarker(
			surface,
			"kaiju_intel",
			"Kaiju",
			if report.spotted then C.Red else C.Yellow,
			if large then 38 else 24,
			report.position,
			nil,
			if not large then nil elseif report.spotted then "KAIJU" else `LAST SEEN {ago}s AGO`
		)
	end
end

function TacticalMapController:_updateCoreRows()
	local column = self._coreColumn
	local snapshot = self._roundController:GetSnapshot()
	if not column then
		return
	end
	local cores = if snapshot and snapshot.phase == "Active"
		then snapshot.coreSnapshots or {}
		else {}
	-- A phone has no room for four full rows above the button.
	local height = if HudScale.IsCompact() then 44 else 62
	for index, core in cores do
		local row = self._coreRows[index]
		if not row then
			local frame = Instance.new("Frame")
			frame.BackgroundTransparency = 1
			frame.Parent = column
			local name = text(frame, "", 18, C.White)
			name.FontFace = Face.Plate
			name.Position = UDim2.fromOffset(0, 2)
			name.Size = UDim2.new(1, -4, 0, 20)
			name.TextXAlignment = Enum.TextXAlignment.Left
			name.TextTruncate = Enum.TextTruncate.AtEnd
			local bar = Bar.New(frame, UDim2.fromOffset(2, 26), UDim2.new(1, -8, 0, 9))
			local detail = text(frame, "", 14, C.Ash)
			detail.Position = UDim2.fromOffset(0, 39)
			detail.Size = UDim2.new(1, -4, 0, 18)
			detail.TextXAlignment = Enum.TextXAlignment.Left
			detail.TextTruncate = Enum.TextTruncate.AtEnd
			row = { frame = frame, name = name, bar = bar, detail = detail }
			self._coreRows[index] = row
		end
		local fraction = if core.maxHealth > 0
			then math.clamp(core.health / core.maxHealth, 0, 1)
			else 0
		local destroyed = core.state == "Destroyed"
		row.frame.Visible = true
		row.frame.Size = UDim2.new(1, 0, 0, height)
		row.frame.Position = UDim2.fromOffset(0, 34 + (index - 1) * (height + 8))
		row.detail.Visible = height >= 60
		row.name.Text = string.upper(core.displayName)
		row.bar.Set(if destroyed then 0 else fraction, Bar.HealthColor(fraction))
		local owner = CityCommander.Of(core.cityId)
		row.detail.Text = if destroyed
			then "City lost"
			elseif owner then `Defended by {owner.DisplayName}`
			else "Defended by the computer"
	end
	for index = #cores + 1, #self._coreRows do
		self._coreRows[index].frame.Visible = false
	end
end

function TacticalMapController:_setOpen(open: boolean)
	local panel = self._fullPanel
	if not panel or self._open == open then
		return
	end
	self._open = open
	Sfx.Play("Click")
	PanelState.Set(PanelState.Attribute.Map, open)
	panel.Visible = open
	if open and self._nameLegend then
		self._nameLegend()
	end
	local close = self._closeButton :: TextButton
	local device = Buttons.Device()
	close.Text = if device == "Touch"
		then "CLOSE"
		else `CLOSE ({Buttons.Name(
			if device == "Gamepad" then Enum.KeyCode.ButtonB else Enum.KeyCode.N
		)})`
	if open and device == "Gamepad" then
		GuiService.SelectedObject = close
	elseif GuiService.SelectedObject == close then
		GuiService.SelectedObject = nil
	end
	if open and not self._fullMap then
		local holder = panel:FindFirstChild("Holder") :: Frame
		local surface = self:_surface(holder)
		self._fullMap = surface
		task.spawn(function()
			local canvas = surface.canvas
			local buildings = drawSurface(canvas, true)
			if surface.canvas == canvas then
				surface.buildings = buildings
				self:_paintRuins()
			end
		end)
	elseif open then
		self:_paintRuins()
	end
end

function TacticalMapController:_paintRuins()
	local surface = self._fullMap
	if not surface then
		return
	end
	local ruins = CityState.GetFolder():GetAttributes()
	local plan = WorldPlan.Get()
	for id, block in surface.buildings do
		local ruined = ruins[id] ~= nil
		if ruined then
			block.BackgroundColor3 = COLOR_RUIN
		elseif block.BackgroundColor3 == COLOR_RUIN then
			block.BackgroundColor3 = STYLE_COLORS[plan.buildingById[id].style] or STYLE_COLORS.Town
		end
	end
end

-- Nothing in a city feels a kaiju that has yet to evolve, so it is sent to a town. The
-- goal card does that (GuideController), and this does while the card is switched off.
local function nearestTown(from: Vector3): (Vector3?, string, number, number, string)
	local best: Vector3? = nil
	local bestDistance = math.huge
	local name = ""
	if player:GetAttribute("GuideOff") == true then
		for _, town in WorldPlan.Get().towns do
			local distance = ((town.center - from) * Vector3.new(1, 0, 1)).Magnitude
			if distance < bestDistance then
				best, bestDistance, name = town.center, distance, string.upper(town.displayName)
			end
		end
	end
	return best, name, bestDistance, 44, "City"
end

-- Where to go next, what it is called, how far it is, how high up its sign goes and the
-- picture on it.
function TacticalMapController:_objectiveTarget(): (Vector3?, string, number, number, string)
	local snapshot = self._roundController:GetSnapshot()
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if
		not snapshot
		or snapshot.phase ~= "Active"
		or not root
		or not root:IsA("BasePart")
		or PlayerRole.IsSpectator(player)
	then
		return nil, "", 0, 0, "Core"
	end
	local isKaiju = PlayerRole.IsKaiju(player)
	if
		isKaiju
		and CoreShield.IsYoung(player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionLevel))
	then
		return nearestTown(root.Position)
	end
	local best: Vector3? = nil
	local bestDistance = math.huge
	local name = ""
	local height = 0
	for _, core in snapshot.coreSnapshots or {} do
		if core.position and core.state ~= "Destroyed" then
			-- The city they are in now, whoever had it first.
			local isMine = PlayerRole.IsHuman(player)
				and core.cityId == player:GetAttribute("AssignedCityId")
			if isKaiju or isMine then
				-- The power station first, because nothing gets through until it is down.
				local isRuin = GameMode.IsRuin()
				local power = if isRuin then nil else core.power
				local position = if power then power.position else core.position
				local distance = (position - root.Position).Magnitude
				if distance < bestDistance then
					best, bestDistance = position, distance
					height = if power then 50 else 90
					name = if power
						then (if isMine then "YOUR POWER STATION" else "POWER STATION")
						elseif isMine then (if isRuin then "YOUR CITY" else "YOUR CORE")
						else string.upper(core.displayName)
				end
			end
		end
	end
	return best, name, bestDistance, height, "Core"
end

-- The same map again somewhere else, such as on the lobby's big screen. It is only
-- kept up to date while somebody can see it.
function TacticalMapController:Mirror(parent: Frame, isSeen: () -> boolean)
	local surface = self:_surface(parent)
	self._mirror = surface
	self._mirrorSeen = isSeen
	task.spawn(drawSurface, surface.canvas, false)
end

function TacticalMapController:_updateObjective()
	local target, name, distance, height, icon = self:_objectiveTarget()
	if not target or distance < 170 then
		MarkerLayer.Hide("Core")
		return
	end
	MarkerLayer.Show("Core", {
		world = target + Vector3.new(0, height, 0),
		text = name,
		-- The kaiju's goal card says to follow the blue marker.
		color = if PlayerRole.IsKaiju(player) then Look.Color.Blue else Look.Color.White,
		icon = icon,
		priority = MarkerLayer.Priority.Core,
		distance = distance,
	})
end

function TacticalMapController:_build(gui: ScreenGui)
	local button = Instance.new("TextButton")
	button.Name = "Minimap"
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -10, 0, 60)
	button.Size = UDim2.fromOffset(MINIMAP_SIZE, MINIMAP_SIZE)
	button.Text = ""
	button.Parent = gui
	Look.Dress(button, "Dark")
	HudScale.Attach(button, 0.6)
	MarkerLayer.KeepClear(button)
	ActionPad.KeepClear(button)
	local inner = Instance.new("Frame")
	inner.Position = UDim2.fromOffset(9, 8)
	inner.Size = UDim2.new(1, -18, 1, -18)
	inner.BackgroundTransparency = 1
	inner.Parent = button
	local minimap = self:_surface(inner)
	self._minimap = minimap
	self._minimapButton = button
	button.Activated:Connect(function()
		self:_setOpen(not self._open)
	end)

	local hint = text(button, "N  MAP", 14, C.White)
	Look.Outline(hint, 2)
	hint.AnchorPoint = Vector2.new(1, 1)
	hint.Position = UDim2.new(1, -13, 1, -12)
	hint.Size = UDim2.fromOffset(90, 16)
	hint.TextXAlignment = Enum.TextXAlignment.Right
	hint.ZIndex = 9
	local function syncHint()
		local preferred = InputKind.Get()
		hint.Text = if preferred == Enum.PreferredInput.Touch
			then "TAP"
			elseif preferred == Enum.PreferredInput.Gamepad then Buttons.Name(
				Enum.KeyCode.DPadUp
			)
			else "N  MAP"
	end
	syncHint()
	table.insert(self._connections, InputKind.Changed:Connect(syncHint))

	local panel = Instance.new("Frame")
	panel.Name = "TacticalMap"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.53)
	panel.Size = UDim2.fromScale(0.94, 0.84)
	panel.Active = true
	panel.Visible = false
	panel.ZIndex = 20
	panel.Parent = gui
	Look.Dress(panel, "Dark")
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1.34
	aspect.Parent = panel

	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.Position = UDim2.fromOffset(20, 18)
	holder.Size = UDim2.new(1, -40, 1, -40)
	holder.SizeConstraint = Enum.SizeConstraint.RelativeYY
	holder.BackgroundTransparency = 1
	holder.Parent = panel

	local side = Instance.new("Frame")
	side.Name = "Side"
	side.AnchorPoint = Vector2.new(1, 0)
	side.Position = UDim2.new(1, -20, 0, 16)
	side.BackgroundTransparency = 1
	side.Parent = panel
	local heading = text(side, "CITIES", 24, C.Yellow)
	heading.FontFace = Face.Plate
	heading.Size = UDim2.new(1, 0, 0, 28)
	heading.TextXAlignment = Enum.TextXAlignment.Left
	self._coreColumn = side

	local legend, nameLegend = buildLegend(side)
	nameLegend()
	self._nameLegend = nameLegend
	legend.AnchorPoint = Vector2.new(0, 1)
	legend.Position = UDim2.new(0, 0, 1, -62)

	local close = Instance.new("TextButton")
	close.AnchorPoint = Vector2.new(0, 1)
	close.Position = UDim2.fromScale(0, 1)
	close.Size = UDim2.new(1, 0, 0, 52)
	close.FontFace = Face.Plate
	close.TextSize = 20
	close.TextColor3 = C.Ink
	close.Text = "CLOSE"
	close.Parent = side
	Look.Dress(close, "Button", C.Yellow)
	close.Activated:Connect(function()
		self:_setOpen(false)
	end)
	self._closeButton = close
	self._fullPanel = panel

	-- The map is square; the column beside it needs a readable width whatever the
	-- screen, so the panel's shape follows from the two.
	local sideScale = Instance.new("UIScale")
	sideScale.Parent = side
	local function layoutPanel()
		local height = math.max(gui.AbsoluteSize.Y * panel.Size.Y.Scale, 1)
		local column = math.clamp(height * 0.34, 176, 260)
		local scale = HudScale.Get(0.82)
		aspect.AspectRatio = (height + column) / height
		sideScale.Scale = scale
		side.Size = UDim2.new(0, (column - 24) / scale, 1 / scale, -36 / scale)
		legend.Visible = not HudScale.IsCompact()
	end
	HudScale.Bind(panel, layoutPanel)
	table.insert(
		self._connections,
		gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutPanel)
	)

	task.spawn(drawSurface, minimap.canvas, false)
end

function TacticalMapController:Start()
	player:SetAttribute("MapOpen", false)
	local gui = Instance.new("ScreenGui")
	gui.Name = "TacticalMapHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 8
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	self:_changeMap()
	self:_build(gui)
	table.insert(
		self._connections,
		MapRoster.InPlayChanged():Connect(function()
			self:_changeMap()
		end)
	)

	local pad = ActionPad.Open("Map", ActionPad.Priority.Menu, {
		{
			id = "map",
			label = "MAP",
			keys = { Enum.KeyCode.N },
			pad = { Enum.KeyCode.DPadUp },
			always = true,
			pressed = function()
				-- Any press ends the opening shot, and does nothing else.
				if self._open or not PanelState.JustClosed() then
					self:_setOpen(not self._open)
				end
			end,
		},
	})
	self._pad = pad
	-- The D-pad moves between the buttons of the other panels.
	local others = {
		PanelState.Attribute.Menu,
		PanelState.Attribute.Shop,
		PanelState.Attribute.Tutorial,
		PanelState.Attribute.Play,
		PanelState.Attribute.Opening,
		PanelState.Held,
		"NeedsEvacuation",
	}
	for _, attribute in others do
		table.insert(
			self._connections,
			player:GetAttributeChangedSignal(attribute):Connect(function()
				local free = true
				for _, other in others do
					free = free and player:GetAttribute(other) ~= true
				end
				pad:SetEnabled("map", free)
			end)
		)
	end
	table.insert(
		self._connections,
		UserInputService.InputBegan:Connect(function(input)
			if self._open and input.KeyCode == Enum.KeyCode.ButtonB then
				self:_setOpen(false)
			end
		end)
	)
	table.insert(
		self._connections,
		RunService.RenderStepped:Connect(function(dt)
			-- A core stays where it is; only how far off it is changes.
			objectiveClock += dt
			if objectiveClock >= OBJECTIVE_SECONDS then
				objectiveClock = 0
				self:_updateObjective()
			end
			self._clock += dt
			if self._clock < MARKER_INTERVAL then
				return
			end
			self._clock = 0
			local snapshot = self._roundController:GetSnapshot()
			local isOver = snapshot ~= nil and snapshot.phase == "Results"
			local small = self._minimapButton
			if small then
				-- Nobody has any use for a battle that is over, and on a phone it lay on
				-- top of one of the buttons of the results.
				small.Visible = not isOver
			end
			if
				self._open
				and (
					isOver
					or player:GetAttribute("NeedsEvacuation") == true
					or player:GetAttribute(PanelState.Held) == true
				)
			then
				-- Something needs the screen, or the buttons, more than the map does.
				self:_setOpen(false)
			end
			if self._open and self._fullMap then
				self:_drawMarkers(self._fullMap, true)
				forgetStale(self._fullMap)
				self:_updateCoreRows()
			elseif self._minimap and small and small.Visible then
				self:_drawMarkers(self._minimap, false)
				forgetStale(self._minimap)
			end
			if self._mirror and self._mirrorSeen and self._mirrorSeen() then
				self:_drawMarkers(self._mirror, true)
				forgetStale(self._mirror)
			end
		end)
	)
end

function TacticalMapController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
	self._minimap = nil
	self._minimapButton = nil
	self._fullMap = nil
	self._mirror = nil
	player:SetAttribute("MapOpen", false)
end

return TacticalMapController
