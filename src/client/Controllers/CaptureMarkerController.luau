--!strict

-- Rings, beacons and labels on the guns and the factory a commander can take.
-- Everything is worked out again from the world several times a second, so a new
-- round, a new city or a gun that streams in late can never leave a marker out.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage.Shared.Config)
local FactoryContract = require(ReplicatedStorage.Shared.FactoryContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

local player = Players.LocalPlayer

local MARKERS = 4
local SEGMENTS = 24
local VISIBLE_RANGE = 460
local REFRESH_SECONDS = 0.1
local DRAW_SECONDS = 1 / 15
local BEACON_HEIGHT = 90
local BEACON_WIDTH = 1.6

local AMBER = Color3.fromRGB(255, 184, 48)
local BLUE = Color3.fromRGB(64, 190, 255)
local RED = Color3.fromRGB(255, 86, 66)

local GUN_NAMES: { [string]: string } = {
	MachineGun = "MACHINE GUN",
	Minigun = "MINIGUN",
	Cannon = "CANNON",
	Rocket = "ROCKETS",
}

type Site = {
	model: Model,
	centre: Vector3,
	radius: number,
	progress: number,
	title: string,
	action: string,
	color: Color3,
	ring: boolean,
	distance: number,
}

type Marker = {
	site: Site?,
	model: Model?,
	segments: { Part },
	beacon: Part,
	anchor: Part,
	billboard: BillboardGui,
	title: TextLabel,
	action: TextLabel,
	track: Frame,
	fill: Frame,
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

local function createMarker(index: number, folder: Folder, gui: Instance): Marker
	local segments = {}
	for _ = 1, SEGMENTS do
		table.insert(segments, effectPart("CaptureSegment", folder))
	end
	local beacon = effectPart("CaptureBeacon", folder)
	beacon.Shape = Enum.PartType.Cylinder
	beacon.Size = Vector3.new(BEACON_HEIGHT, BEACON_WIDTH, BEACON_WIDTH)
	beacon.Transparency = 0.72
	local anchor = effectPart("CaptureLabelAnchor", folder)
	anchor.Size = Vector3.one
	anchor.Transparency = 1

	local billboard = Instance.new("BillboardGui")
	billboard.Name = `CaptureLabel{index}`
	billboard.Adornee = anchor
	billboard.AlwaysOnTop = true
	billboard.LightInfluence = 0
	billboard.ResetOnSpawn = false
	billboard.Size = UDim2.fromOffset(196, 58)
	billboard.Enabled = false
	billboard.Parent = gui
	local card = Instance.new("Frame")
	card.Size = UDim2.fromScale(1, 1)
	card.BackgroundColor3 = Color3.fromRGB(12, 17, 26)
	card.BackgroundTransparency = 0.16
	card.BorderSizePixel = 0
	card.Parent = billboard
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = card
	local function line(name: string, y: number, height: number, size: number): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromOffset(8, y)
		label.Size = UDim2.new(1, -16, 0, height)
		label.Font = Enum.Font.GothamBold
		label.TextSize = size
		label.TextColor3 = Color3.fromRGB(244, 248, 255)
		label.Parent = card
		return label
	end
	local title = line("Title", 6, 18, 15)
	local action = line("Action", 25, 14, 11)
	local track = Instance.new("Frame")
	track.Position = UDim2.new(0, 12, 1, -13)
	track.Size = UDim2.new(1, -24, 0, 6)
	track.BackgroundColor3 = Color3.fromRGB(42, 52, 68)
	track.BorderSizePixel = 0
	track.Parent = card
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.Parent = track
	for _, bar in { track, fill } do
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = bar
	end
	return {
		site = nil,
		model = nil,
		segments = segments,
		beacon = beacon,
		anchor = anchor,
		billboard = billboard,
		title = title,
		action = action,
		track = track,
		fill = fill,
	}
end

function CaptureMarkerController.new()
	local self = setmetatable({}, CaptureMarkerController)
	self._markers = {} :: { Marker }
	self._folder = nil :: Folder?
	self._gui = nil :: ScreenGui?
	self._connection = nil :: RBXScriptConnection?
	self._sinceRefresh = 0
	self._sinceDrawn = 0
	return self
end

local function numberOf(model: Model, name: string, fallback: number): number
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
		title = GUN_NAMES[tostring(model:GetAttribute(attribute.Archetype))] or "GUN",
		action = if taking then `CAPTURING  {math.floor(progress * 100)}%` else "STAND IN THE RING",
		color = if taking then BLUE else AMBER,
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
		return if owned
			then {
				model = model,
				centre = centre,
				radius = 0,
				progress = 0,
				title = "FACTORY",
				action = "SMASH IT TO STOP THEIR TANKS",
				color = RED,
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
		action = if taking then `CAPTURING  {math.floor(progress * 100)}%` else "STAND IN THE RING",
		color = if taking then BLUE else AMBER,
		ring = true,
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
	marker.anchor.CFrame = CFrame.new(site.centre + Vector3.new(0, 24, 0))
end

local function hide(marker: Marker)
	marker.site = nil
	marker.model = nil
	marker.billboard.Enabled = false
	marker.beacon.Transparency = 1
	for _, segment in marker.segments do
		segment.Transparency = 1
	end
end

function CaptureMarkerController:_refresh()
	local sites = self:_findSites()
	local wanted = {} :: { [Model]: Site }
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
		else
			hide(marker)
		end
	end
	for _, marker in self._markers do
		local site = marker.site
		if site then
			marker.title.Text = site.title
			marker.title.TextColor3 = site.color
			marker.action.Text = if site.distance > site.radius + 60
				then `{site.action}  •  {math.floor(site.distance / 10) * 10}`
				else site.action
			marker.fill.BackgroundColor3 = site.color
			marker.fill.Size = UDim2.fromScale(site.progress, 1)
			marker.track.Visible = site.ring
			marker.billboard.Enabled = true
			marker.beacon.Color = site.color
		end
	end
end

function CaptureMarkerController:_animate()
	local pulse = 0.5 + 0.5 * math.sin(os.clock() * 4)
	for _, marker in self._markers do
		local site = marker.site
		if not site then
			continue
		end
		marker.beacon.Transparency = 0.62 + 0.18 * pulse
		if site.ring then
			local filled = site.progress * SEGMENTS
			for index, segment in marker.segments do
				local taken = index <= filled
				segment.Color = if taken then BLUE else AMBER
				segment.Transparency = if taken then 0 else 0.12 + 0.35 * pulse
			end
		end
	end
end

function CaptureMarkerController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "CaptureMarkers"
	folder.Parent = workspace
	self._folder = folder
	local gui = Instance.new("ScreenGui")
	gui.Name = "CaptureMarkerHud"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	for index = 1, MARKERS do
		local marker = createMarker(index, folder, gui)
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
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
	table.clear(self._markers)
end

return CaptureMarkerController
