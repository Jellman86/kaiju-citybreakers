--!strict

-- Minimap, full-screen tactical map and the on-screen objective marker. The map
-- is drawn from WorldPlan with plain frames, so it always matches the island,
-- needs no uploaded image and costs nothing to redraw.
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
local HudScale = require(script.Parent.Parent.HudScale)
local Look = require(script.Parent.Parent.Look)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local CityState = require(ReplicatedStorage.Shared.World.CityState)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local KaijuIntel = require(ReplicatedStorage.Shared.KaijuIntel)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local SupplyContract = require(ReplicatedStorage.Shared.SupplyContract)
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

local C, Face = Look.Color, Look.Face
local COLOR_RUIN = rgb(74, 40, 36)

local GROUND_COLORS: { [string]: Color3 } = {
	Sand = rgb(214, 190, 138),
	Grass = rgb(96, 142, 78),
	Wood = rgb(72, 118, 66),
	Rock = rgb(112, 106, 100),
	Peak = rgb(210, 214, 220),
	Lava = rgb(206, 82, 40),
	Volcano = rgb(62, 56, 62),
	Quarry = rgb(176, 142, 98),
	QuarryFloor = rgb(206, 194, 168),
	Cliff = rgb(26, 42, 58),
	SeaBed = rgb(112, 164, 172),
	Weed = rgb(62, 130, 118),
	Shelf = rgb(60, 98, 126),
	Rift = rgb(24, 34, 54),
	RiftWall = rgb(56, 72, 92),
	Moon = rgb(156, 160, 172),
	MoonDark = rgb(112, 116, 132),
	MoonRim = rgb(196, 200, 210),
	MoonFloor = rgb(84, 88, 106),
}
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

type Marker = { symbol: string, image: ImageLabel, label: TextLabel? }
type Surface = {
	canvas: Frame,
	markers: { [string]: Marker },
	scale: number,
	buildings: { [string]: Frame },
}
type CoreRow = { frame: Frame, name: TextLabel, bar: Bar.Bar, detail: TextLabel }

local function corner(parent: Instance, radius: number)
	local instance = Instance.new("UICorner")
	instance.CornerRadius = UDim.new(0, radius)
	instance.Parent = parent
end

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

local function seaBedAt(x: number, z: number): string
	if WorldPlan.CoastDistance(x, z) < 40 then
		return "Cliff"
	end
	local rift = WorldPlan.Lairs.Rift
	local reach = WorldPlan.LairReach(rift, x, z)
	if reach < rift.floorRadius then
		return "Rift"
	elseif reach < rift.rimRadius + 110 and WorldPlan.LairWall(rift, x, z) > 0.5 then
		return "RiftWall"
	elseif WorldPlan.BaseHeight(x, z) > 78 then
		return "Shelf"
	end
	return if math.noise(x * 0.0042, z * 0.0042, 12.6) > 0.12 then "Weed" else "SeaBed"
end

local function moonAt(x: number, z: number): string
	local lair = WorldPlan.Lairs.GreatCrater
	local reach = WorldPlan.LairReach(lair, x, z)
	if reach < lair.floorRadius then
		return "MoonFloor"
	elseif reach < lair.rimRadius + 110 and WorldPlan.LairWall(lair, x, z) > 0.5 then
		return "MoonRim"
	end
	return if WorldPlan.DarkSea(x, z) > 0.5 then "MoonDark" else "Moon"
end

local function groundAt(x: number, z: number): string?
	if WorldPlan.IsDeep(x) then
		return seaBedAt(x, z)
	elseif WorldPlan.IsMoon(x) then
		return moonAt(x, z)
	end
	local coast = WorldPlan.CoastDistance(x, z)
	if coast < 0 or WorldPlan.RiverDistance(x, z) < WorldPlan.RiverHalfWidth then
		return nil
	end
	local lairs = WorldPlan.Lairs
	for _, lair in lairs do
		local reach = WorldPlan.LairReach(lair, x, z)
		if reach < lair.floorRadius then
			return if lair == lairs.Quarry then "QuarryFloor" else "Lava"
		elseif reach < lair.rimRadius + 110 and WorldPlan.LairWall(lair, x, z) > 0.5 then
			return if lair == lairs.Quarry then "Quarry" else "Volcano"
		end
	end
	local height = WorldPlan.BaseHeight(x, z)
	if height > 340 and WorldPlan.IsSnowy(x, z) then
		return "Peak"
	elseif height > 105 then
		return "Rock"
	elseif coast < 55 then
		return "Sand"
	end
	return if WorldPlan.Woods(x, z) > 0.02 then "Wood" else "Grass"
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

-- Scan-lines: neighbouring cells of the same ground merge into one frame.
-- Stops when the map has been thrown away to draw the other one.
local function drawGround(canvas: Frame, rows: number)
	local step = reachOut * 2 / rows
	local west = region.originX - reachOut
	for row = 0, rows - 1 do
		local z = -reachOut + (row + 0.5) * step
		local runKind: string? = nil
		local runStart = 0
		for column = 0, rows do
			local kind = if column < rows then groundAt(west + (column + 0.5) * step, z) else nil
			if kind ~= runKind then
				if runKind then
					local width = column - runStart
					piece(
						canvas,
						UDim2.fromScale((runStart + width / 2) / rows, (row + 0.5) / rows),
						UDim2.new(width / rows, 1, 1 / rows, 1),
						GROUND_COLORS[runKind],
						2
					)
				end
				runKind = kind
				runStart = column
			end
		end
		if row % 8 == 7 then
			task.wait()
			if not canvas.Parent then
				return
			end
		end
	end
end

local function drawLine(canvas: Frame, a: Vector3, b: Vector3, width: number, color: Color3)
	local delta = b - a
	local length = Vector3.new(delta.X, 0, delta.Z).Magnitude
	local line = piece(
		canvas,
		mapPosition((a + b) / 2),
		UDim2.new(length / (reachOut * 2), 1, 0, width),
		color,
		3
	)
	line.Rotation = math.deg(math.atan2(delta.Z, delta.X))
end

local function drawSurface(canvas: Frame, detailed: boolean): { [string]: Frame }
	local plan = WorldPlan.Get()
	drawGround(canvas, if detailed then 92 else 46)
	if not canvas.Parent then
		return {}
	end
	local function isShown(position: Vector3): boolean
		return WorldPlan.RegionAt(position.X) == region
	end
	for _, highway in plan.highways do
		local from = highway.points[1]
		if not isShown(from.position) then
			continue
		end
		for index = 2, #highway.points do
			local point = highway.points[index]
			if
				index == #highway.points
				or (point.position - from.position).Magnitude > (if detailed then 90 else 170)
			then
				drawLine(
					canvas,
					from.position,
					point.position,
					if detailed then 3 else 1,
					rgb(70, 74, 82)
				)
				from = point
			end
		end
	end
	local buildings = {} :: { [string]: Frame }
	if detailed then
		for _, street in plan.streets do
			if not isShown(street.from) then
				continue
			end
			drawLine(
				canvas,
				street.from,
				street.to,
				if street.avenue then 3 else 1,
				rgb(70, 74, 82)
			)
		end
		for index, building in plan.buildings do
			if not isShown(building.cframe.Position) then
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
	else
		for _, group in { plan.cities, plan.towns } do
			for _, city in group do
				if city.region ~= region.id then
					continue
				end
				local size = city.radius * 1.6 / (reachOut * 2)
				local blob = piece(
					canvas,
					mapPosition(city.center),
					UDim2.fromScale(size, size),
					STYLE_COLORS[city.style] or STYLE_COLORS.Town,
					3
				)
				blob.BackgroundTransparency = 0.15
				corner(blob, 100)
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
	return { canvas = newCanvas(parent), markers = {}, scale = 1, buildings = {} }
end

-- What each marker stands for, three to a row.
local function buildLegend(parent: Instance): (Frame, () -> ())
	local legend = Instance.new("Frame")
	legend.Name = "Legend"
	legend.BackgroundTransparency = 1
	legend.Parent = parent
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, 0, 0, 22)
	grid.CellPadding = UDim2.new()
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = legend
	local function entry(symbol: string, color: Color3, words: string): (ImageLabel, TextLabel)
		local cell = Instance.new("Frame")
		cell.BackgroundTransparency = 1
		cell.LayoutOrder = #legend:GetChildren()
		cell.Parent = legend
		local picture = symbolImage(cell, symbol, 20)
		picture.AnchorPoint = Vector2.new(0.5, 0.5)
		picture.Position = UDim2.new(0, 11, 0.5, 0)
		picture.ImageColor3 = color
		local label = text(cell, words, 15, C.Bone)
		label.Position = UDim2.fromOffset(28, 0)
		label.Size = UDim2.new(1, -28, 1, 0)
		label.TextXAlignment = Enum.TextXAlignment.Left
		return picture, label
	end
	entry("Core", C.White, "City")
	entry("Factory", C.Yellow, "Factory")
	entry(DOT, C.Blue, "Gun")
	entry(ARROW, C.Blue, "Player")
	entry("Tank", C.Blue, "Tank")
	entry("Look", C.Blue, "Scout")
	local picture, label = entry("Gunship", C.Blue, "Gunship")
	return legend,
		function()
			Look.SetIcon(picture:FindFirstChild("Icon"), unitIcon("Gunship"))
			label.Text = if region == WorldPlan.Deep then "Sub" else "Gunship"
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
			local created = text(surface.canvas, caption, 15, C.White)
			created.AnchorPoint = Vector2.new(0.5, 0)
			created.Size = UDim2.fromOffset(150, 16)
			created.ZIndex = 9
			Look.Outline(created, 2)
			captionLabel = created
		end
		marker = { symbol = symbol, image = image, label = captionLabel }
		surface.markers[key] = marker
	end
	local image = marker.image
	image.ImageColor3 = color
	image.Position = mapPosition(position)
	image.Rotation = rotation or 0
	image.Visible = true
	local icon = image:FindFirstChild("Icon")
	if icon and icon:IsA("ImageLabel") then
		icon.ImageColor3 = Look.On(color)
	end
	if marker.label and caption then
		marker.label.Text = caption
		marker.label.Position = image.Position + UDim2.fromOffset(0, size * 0.5)
		marker.label.Visible = true
	end
end

-- Units and built guns come and go all evening, and each has its own marker.
local function forgetStale(surface: Surface)
	for key, marker in surface.markers do
		if not marker.image.Visible then
			marker.image:Destroy()
			if marker.label then
				marker.label:Destroy()
			end
			surface.markers[key] = nil
		end
	end
end

function TacticalMapController:_drawMarkers(surface: Surface, large: boolean)
	for _, marker in surface.markers do
		marker.image.Visible = false
		if marker.label then
			marker.label.Visible = false
		end
	end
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
			if large then string.upper(wild.name) else nil
		)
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
		local owner = Players:GetPlayerByUserId(core.ownerUserId)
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
	legend.Size = UDim2.new(1, 0, 0, 90)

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
				self:_setOpen(not self._open)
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
			self:_updateObjective()
			self._clock += dt
			if self._clock < MARKER_INTERVAL then
				return
			end
			self._clock = 0
			local snapshot = self._roundController:GetSnapshot()
			local isOver = snapshot ~= nil and snapshot.phase == "Results"
			local small = self._minimapButton
			if small then
				-- Nobody back in the lobby has any use for the battle that is over.
				small.Visible = not (isOver and LobbyContract.IsInLobby(player))
			end
			if self._open and (player:GetAttribute("NeedsEvacuation") == true or isOver) then
				-- Something needs the screen more than the map does.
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
