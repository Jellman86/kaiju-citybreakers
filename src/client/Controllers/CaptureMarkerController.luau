--!strict

-- Rings and beacons on, and labels pointing at, what a commander can take: the guns, the
-- factory and the airbase, whose label is AirbaseController's.
-- Everything is worked out again from the world several times a second, so a new
-- round, a new city or a gun that streams in late can never leave a marker out.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AirbaseContract = require(ReplicatedStorage.Shared.AirbaseContract)
local Config = require(ReplicatedStorage.Shared.Config)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local FactoryContract = require(ReplicatedStorage.Shared.FactoryContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local FirstRoundStage = require(script.Parent.Parent.FirstRoundStage)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local player = Players.LocalPlayer

local MARKERS = 4
local SEGMENTS = 24
local VISIBLE_RANGE = 460
-- An airbase lies outside its city and there is only one, so it can be seen from all of it.
local AIRBASE_RANGE = 1500
local REFRESH_SECONDS = 0.1
local DRAW_SECONDS = 1 / 15
local HIDDEN = -2
local BEACON_HEIGHT = 90
local BEACON_WIDTH = 1.6
local FLAT = Vector3.new(1, 0, 1)
-- Labels for the nearest few. Closer than this the panel at the bottom of the
-- screen says it instead.
local LABELS = 2
local LABEL_FROM = 44

local AMBER = Color3.fromRGB(255, 184, 48)
local BLUE = Color3.fromRGB(64, 190, 255)
local RED = Color3.fromRGB(255, 86, 66)

type Site = {
	model: Instance,
	centre: Vector3,
	radius: number,
	progress: number,
	title: string,
	color: Color3,
	icon: string,
	ring: boolean,
	-- Somebody else has a label for it.
	isNamed: boolean?,
	distance: number,
}

type Marker = {
	site: Site?,
	model: Instance?,
	segments: { Part },
	beacon: Part,
	-- How many pieces of the ring are drawn as taken, or -1 to draw them all again.
	filled: number,
}

local CaptureMarkerController = {}
CaptureMarkerController.__index = CaptureMarkerController

local function effectPart(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Parent = parent
	return part
end

local function createMarker(folder: Folder): Marker
	local segments = {}
	for _ = 1, SEGMENTS do
		table.insert(segments, effectPart("CaptureSegment", folder))
	end
	local beacon = effectPart("CaptureBeacon", folder)
	beacon.Shape = Enum.PartType.Cylinder
	beacon.Size = Vector3.new(BEACON_HEIGHT, BEACON_WIDTH, BEACON_WIDTH)
	beacon.Transparency = 0.72
	return {
		site = nil,
		model = nil,
		segments = segments,
		beacon = beacon,
		filled = -1,
	}
end

function CaptureMarkerController.new()
	local self = setmetatable({}, CaptureMarkerController)
	self._markers = {} :: { Marker }
	self._folder = nil :: Folder?
	self._connection = nil :: RBXScriptConnection?
	self._sinceRefresh = 0
	self._sinceDrawn = 0
	return self
end

local function numberOf(model: Instance, name: string, fallback: number): number
	local value = model:GetAttribute(name)
	return if type(value) == "number" and value == value then value else fallback
end

local function centreOf(model: Model): Vector3
	local zone = model:FindFirstChild(FactoryContract.Authoring.CaptureZoneName, true)
	return if zone and zone:IsA("BasePart") then zone.Position else model:GetPivot().Position
end

local function gunSite(model: Model, from: Vector3, cityId: any): Site?
	local attribute = TurretContract.Attribute
	if
		model:GetAttribute("HomeCityId") ~= cityId
		or model:GetAttribute(attribute.OwnerTeam) == PlayerRole.Human
		or numberOf(model, attribute.Health, 1) <= 0
	then
		return nil
	end
	local centre = centreOf(model)
	local distance = (centre - from).Magnitude
	if distance > VISIBLE_RANGE then
		return nil
	end
	local taking = model:GetAttribute(attribute.CaptureState) == TurretContract.State.Capturing
	local progress = if taking
		then math.clamp(numberOf(model, attribute.CaptureProgress, 0), 0, 1)
		else 0
	return {
		model = model,
		centre = centre,
		radius = numberOf(model, attribute.CaptureRadius, 32),
		progress = progress,
		title = string.upper(
			TurretContract.Label(
				model:GetAttribute(attribute.Archetype),
				model:GetAttribute(attribute.Tier)
			)
		),
		color = if taking then BLUE else AMBER,
		icon = tostring(model:GetAttribute(attribute.Archetype)),
		ring = true,
		distance = distance,
	}
end

local function factorySite(model: Model, from: Vector3, isHuman: boolean, cityId: any): Site?
	local attribute = FactoryContract.Attribute
	local state = model:GetAttribute(attribute.State)
	if state == FactoryContract.State.Destroyed then
		return nil
	end
	local centre = centreOf(model)
	local distance = (centre - from).Magnitude
	if distance > VISIBLE_RANGE then
		return nil
	end
	local owned = model:GetAttribute(attribute.OwnerTeam) == FactoryContract.Team.Human
	if not isHuman then
		-- Nothing a kaiju does in a city gets through before it has evolved once, so until
		-- then this would send it the wrong way.
		local isYoung =
			CoreShield.IsYoung(player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionLevel))
		return if owned and not isYoung
			then {
				model = model,
				centre = centre,
				radius = 0,
				progress = 0,
				title = "SMASH THE FACTORY",
				color = RED,
				icon = "Factory",
				ring = false,
				distance = distance,
			}
			else nil
	end
	if owned or model:GetAttribute("HomeCityId") ~= cityId then
		return nil
	end
	local progress = math.clamp(numberOf(model, attribute.CaptureProgress, 0), 0, 1)
	local taking = state == FactoryContract.State.Capturing
	return {
		model = model,
		centre = centre,
		radius = numberOf(model, attribute.CaptureRadius, Config.Factories.DefaultCaptureRadius),
		progress = progress,
		title = "FACTORY",
		color = if taking then BLUE else AMBER,
		icon = "Factory",
		ring = true,
		distance = distance,
	}
end

local function airbaseSite(from: Vector3, cityId: any): Site?
	local folder = ReplicatedStorage:FindFirstChild(AirbaseContract.FolderName)
	local base = if type(cityId) == "string" then WorldPlan.AirbaseOf(cityId) else nil
	local record = if folder and base then folder:FindFirstChild(base.cityId) else nil
	if not base or not record or record:GetAttribute(AirbaseContract.Attribute.Open) == true then
		return nil
	end
	local distance = (base.gate - from).Magnitude
	if distance > AIRBASE_RANGE then
		return nil
	end
	local progress = numberOf(record, AirbaseContract.Attribute.Progress, 0)
	return {
		model = record,
		centre = base.gate,
		radius = AirbaseContract.Radius,
		progress = progress,
		title = "AIRBASE",
		color = if progress > 0 then BLUE else AMBER,
		icon = "Strike",
		ring = true,
		isNamed = true,
		distance = distance,
	}
end

function CaptureMarkerController:_findSites(): { Site }
	local sites = {} :: { Site }
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not root
		or not root:IsA("BasePart")
		or player:GetAttribute("RoundActive") ~= true
		or player:GetAttribute("PlacingGun") == true
	then
		return sites
	end
	local isHuman = PlayerRole.IsHuman(player)
	if not isHuman and PlayerRole.Get(player) ~= PlayerRole.Kaiju then
		return sites
	end
	local cityId = player:GetAttribute("AssignedCityId")
	for _, factory in CollectionService:GetTagged(FactoryContract.Tag) do
		if factory:IsA("Model") and factory:IsDescendantOf(workspace) then
			local site = factorySite(factory, root.Position, isHuman, cityId)
			if site then
				table.insert(sites, site)
			end
		end
	end
	if isHuman then
		local airbase = airbaseSite(root.Position, cityId)
		if airbase then
			table.insert(sites, airbase)
		end
		for _, gun in CollectionService:GetTagged(TurretContract.Tag) do
			if gun:IsA("Model") and gun:IsDescendantOf(workspace) then
				local site = gunSite(gun, root.Position, cityId)
				if site then
					table.insert(sites, site)
				end
			end
		end
	end
	table.sort(sites, function(a, b)
		return a.distance < b.distance
	end)
	return sites
end

-- Lays the ring on whatever ground is under each piece of it.
local function layRing(marker: Marker, site: Site)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { site.model, player.Character :: Instance }
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local ground = workspace:Raycast(
		site.centre + Vector3.new(site.radius * 0.9, 12, 0),
		Vector3.new(0, -40, 0),
		params
	)
	local base = if ground then ground.Position.Y else site.centre.Y
	local length = 2 * math.pi * site.radius / SEGMENTS * 0.74
	for index, segment in marker.segments do
		if not site.ring then
			segment.Parent = nil
			continue
		end
		local angle = (index - 0.5) / SEGMENTS * 2 * math.pi
		local out = Vector3.new(math.sin(angle), 0, -math.cos(angle))
		local spot = site.centre + out * site.radius
		local under =
			workspace:Raycast(Vector3.new(spot.X, base + 9, spot.Z), Vector3.new(0, -18, 0), params)
		local y = if under and math.abs(under.Position.Y - base) < 7 then under.Position.Y else base
		local position = Vector3.new(spot.X, y + 0.35, spot.Z)
		segment.Size = Vector3.new(length, 0.5, 1.7)
		segment.CFrame = CFrame.lookAt(position, position + out)
		segment.Parent = marker.beacon.Parent
	end
	marker.beacon.CFrame = CFrame.new(site.centre + Vector3.new(0, BEACON_HEIGHT / 2 + 14, 0))
		* CFrame.Angles(0, 0, math.pi / 2)
end

local function hide(marker: Marker)
	if not marker.site and marker.filled == HIDDEN then
		return
	end
	marker.site = nil
	marker.model = nil
	marker.filled = HIDDEN
	marker.beacon.Transparency = 1
	for _, segment in marker.segments do
		segment.Transparency = 1
	end
end

function CaptureMarkerController:_refresh()
	local sites = self:_findSites()
	local wanted = {} :: { [Instance]: Site }
	for index = 1, math.min(#sites, #self._markers) do
		wanted[sites[index].model] = sites[index]
	end
	local free = {} :: { Marker }
	for _, marker in self._markers do
		local site = if marker.model then wanted[marker.model] else nil
		if site then
			marker.site = site
			wanted[site.model] = nil
		else
			table.insert(free, marker)
		end
	end
	for _, marker in free do
		local model, site = next(wanted)
		if model and site then
			wanted[model] = nil
			marker.model = model
			marker.site = site
			layRing(marker, site)
			marker.filled = -1
		else
			hide(marker)
		end
	end
	for _, marker in self._markers do
		if marker.site then
			marker.beacon.Color = marker.site.color
		end
	end
	local labelled = 0
	-- Somebody new has a factory to take first, and the card marks that.
	local most = if FirstRoundStage.Shows("Sites") then LABELS else 0
	for _, site in sites do
		if labelled < most and site.distance > LABEL_FROM and not site.isNamed then
			labelled += 1
			MarkerLayer.Show(`Site{labelled}`, {
				world = site.centre + Vector3.new(0, 26, 0),
				text = if site.progress > 0
					then `{site.title} {math.floor(site.progress * 100)}%`
					else site.title,
				color = site.color,
				icon = site.icon,
				priority = MarkerLayer.Priority.Site,
				distance = site.distance,
			})
		end
	end
	for index = labelled + 1, LABELS do
		MarkerLayer.Hide(`Site{index}`)
	end
end

function CaptureMarkerController:_animate()
	local pulse = 0.5 + 0.5 * math.sin(os.clock() * 4)
	local camera = workspace.CurrentCamera
	for _, marker in self._markers do
		local site = marker.site
		if not site then
			continue
		end
		-- From close by it would be a wall of light across the screen.
		local near = if camera
			then ((site.centre - camera.CFrame.Position) * FLAT).Magnitude
			else VISIBLE_RANGE
		marker.beacon.Transparency = 1 - (0.38 - 0.18 * pulse) * math.clamp((near - 25) / 75, 0, 1)
		if site.ring then
			local filled = math.floor(site.progress * SEGMENTS)
			local isNew = filled ~= marker.filled
			marker.filled = filled
			for index, segment in marker.segments do
				local taken = index <= filled
				if isNew then
					segment.Color = if taken then BLUE else AMBER
				end
				-- Only what is still to be taken goes on beating.
				if isNew or not taken then
					segment.Transparency = if taken then 0 else 0.12 + 0.35 * pulse
				end
			end
		end
	end
end

function CaptureMarkerController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "CaptureMarkers"
	folder.Parent = workspace
	self._folder = folder
	for _ = 1, MARKERS do
		local marker = createMarker(folder)
		hide(marker)
		table.insert(self._markers, marker)
	end
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._sinceRefresh += dt
		if self._sinceRefresh >= REFRESH_SECONDS then
			self._sinceRefresh = 0
			self:_refresh()
		end
		self._sinceDrawn += dt
		if self._sinceDrawn >= DRAW_SECONDS then
			self._sinceDrawn = 0
			self:_animate()
		end
	end)
end

function CaptureMarkerController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
	table.clear(self._markers)
end

return CaptureMarkerController
