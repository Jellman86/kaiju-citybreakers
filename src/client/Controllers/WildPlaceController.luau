--!strict

-- Shows the wild places: which one is awake, the ring to stand in and how full it is,
-- the light over it that can be seen from across the map, and what became of it.
-- Everything it knows is on one folder of attributes (WildRules).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local GuideRules = require(ReplicatedStorage.Shared.GuideRules)
local Look = require(script.Parent.Parent.Look)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local WildAnimals = require(script.Parent.Parent.World.WildAnimals)
local WildRules = require(ReplicatedStorage.Shared.WildRules)
local WildScene = require(script.Parent.Parent.World.WildScene)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local player = Players.LocalPlayer
local ATTRIBUTE = WildRules.Attribute

local GREEN = Look.Color.Wild
-- The same green, once Neon has made it lighter.
local GLOW = Color3.fromRGB(38, 206, 84)
local KAIJU = Color3.fromRGB(255, 96, 30)
local BLUE = Color3.fromRGB(24, 130, 255)
local RED = Color3.fromRGB(255, 72, 60)
local SEGMENTS = 40
local BEAM_HEIGHT = 700
local BEAM_WIDTH = 20
local DRAW_SECONDS = 1 / 15
-- Closer than this the ring says it.
local MARKER_FROM = 130
local RING_SEEN = 900

local WildPlaceController = {}
WildPlaceController.__index = WildPlaceController

function WildPlaceController.new(intelController: any)
	return setmetatable({
		_intel = intelController,
		_state = nil :: Instance?,
		_place = nil :: WorldPlan.WildPlace?,
		_folder = nil :: Folder?,
		_segments = {} :: { Part },
		_beam = nil :: Part?,
		_motes = nil :: ParticleEmitter?,
		_moteHolder = nil :: Part?,
		_drawClock = 0,
		_radius = 0,
		_laidFor = nil :: string?,
		_connections = {} :: { RBXScriptConnection },
	}, WildPlaceController)
end

local function effectPart(name: string, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Transparency = 1
	part.Parent = parent
	return part
end

function WildPlaceController:_build()
	local folder = Instance.new("Folder")
	folder.Name = "WildPlaceMarks"
	folder.Parent = Workspace
	self._folder = folder
	for _ = 1, SEGMENTS do
		table.insert(self._segments, effectPart("WildSegment", folder))
	end
	local beam = effectPart("WildBeam", folder)
	beam.Shape = Enum.PartType.Cylinder
	beam.Size = Vector3.new(BEAM_HEIGHT, BEAM_WIDTH, BEAM_WIDTH)
	self._beam = beam
	local holder = effectPart("WildMotes", folder)
	holder.Size = Vector3.new(170, 4, 170)
	local motes = Instance.new("ParticleEmitter")
	motes.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	motes.LightEmission = 1
	motes.LightInfluence = 0
	motes.Lifetime = NumberRange.new(3, 6)
	motes.Speed = NumberRange.new(3, 9)
	motes.SpreadAngle = Vector2.new(24, 24)
	motes.Drag = 0.2
	motes.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.2, 1.5),
		NumberSequenceKeypoint.new(1, 0),
	})
	motes.EmissionDirection = Enum.NormalId.Top
	motes.Rate = 0
	motes.Parent = holder
	self._moteHolder, self._motes = holder, motes
end

-- Which ring counts for whoever is looking.
local function ringRadius(): number
	return if PlayerRole.IsHuman(player) then WildRules.CommanderRadius else WildRules.KaijuRadius
end

-- The ring lies on the ground, which is level there but for a ripple.
function WildPlaceController:_layRing(place: WorldPlan.WildPlace, radius: number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { Workspace.Terrain }
	local length = 2 * math.pi * radius / SEGMENTS * 0.72
	local found = 0
	for index, segment in self._segments do
		local angle = (index - 0.5) / SEGMENTS * math.pi * 2
		local out = Vector3.new(math.sin(angle), 0, -math.cos(angle))
		local spot = place.center + out * radius
		local hit = Workspace:Raycast(spot + Vector3.new(0, 30, 0), Vector3.new(0, -60, 0), params)
		found += if hit then 1 else 0
		local position = Vector3.new(spot.X, (if hit then hit.Position.Y else spot.Y) + 0.5, spot.Z)
		segment.Size = Vector3.new(length, 0.7, 2.4)
		segment.CFrame = CFrame.lookAlong(position, out)
	end
	-- Laid again until the ground has streamed in.
	self._laidFor = if found == SEGMENTS then `{place.id}{radius}` else nil
end

local function shareOf(state: Instance, name: string): number
	local value = state:GetAttribute(name)
	return if type(value) == "number" then math.clamp(value, 0, 1) else 0
end

function WildPlaceController:_draw(eye: Vector3)
	local place: WorldPlan.WildPlace? = self._place
	local state = self._state :: Instance
	local beam = self._beam :: Part
	local motes = self._motes :: ParticleEmitter
	if not place then
		return
	end
	local distance = (place.center - eye).Magnitude
	local radius = ringRadius()
	if self._laidFor ~= `{place.id}{radius}` and distance < RING_SEEN then
		self:_layRing(place, radius)
	end
	local kaiju, commanders = shareOf(state, ATTRIBUTE.Kaiju), shareOf(state, ATTRIBUTE.Commanders)
	local pulse = 0.5 + 0.5 * math.sin(os.clock() * 3)
	local contested = state:GetAttribute(ATTRIBUTE.Contested) == true
	-- Whoever is further on has the ring.
	local share = math.max(kaiju, commanders)
	local taken = if kaiju >= commanders then KAIJU elseif contested then RED else BLUE
	for index, segment in self._segments do
		local isTaken = index <= share * SEGMENTS
		segment.Color = if isTaken then taken else GLOW
		segment.Transparency = if distance > RING_SEEN
			then 1
			elseif isTaken then 0
			else 0.12 + 0.3 * pulse
	end
	beam.Transparency = (if distance < 160 then 0.9 else 0.64) + 0.08 * pulse
	beam.Color = GLOW
	local calm = player:GetAttribute("ReducedEffects") == true
	motes.Rate = if distance > RING_SEEN then 0 else (if calm then 8 else 26 + 90 * share)
	if
		distance > MARKER_FROM
		and PlayerRole.Get(player) ~= nil
		and player:GetAttribute("RoundActive") == true
		-- One thing at a time for a commander who has just arrived. It is on the map.
		and player:GetAttribute(GuideRules.StepAttribute) ~= "factory"
	then
		MarkerLayer.Show("Wild", {
			world = place.center + Vector3.new(0, 44, 0),
			text = string.upper(place.name),
			color = GREEN,
			icon = "Star",
			priority = MarkerLayer.Priority.Supplies,
			distance = distance,
		})
	else
		MarkerLayer.Hide("Wild")
	end
end

function WildPlaceController:_hide()
	MarkerLayer.Hide("Wild")
	for _, segment in self._segments do
		segment.Transparency = 1
	end
	(self._beam :: Part).Transparency = 1
	(self._motes :: ParticleEmitter).Rate = 0
end

function WildPlaceController:_wakeUp(isNews: boolean)
	local state = self._state :: Instance
	local id = state:GetAttribute(ATTRIBUTE.Awake)
	local place = if type(id) == "string" and id ~= "" then WorldPlan.WildPlace(id) else nil
	self._place = place
	WildScene.SetAwake(if place then place.id else nil)
	if not place then
		self:_hide()
		return
	end
	self._laidFor = nil
	(self._beam :: Part).CFrame = CFrame.new(place.center + Vector3.new(0, BEAM_HEIGHT / 2 - 10, 0))
		* CFrame.Angles(0, 0, math.pi / 2);
	(self._moteHolder :: Part).Position = place.center + Vector3.new(0, 2, 0)
	local tone = WildScene.Tone(place.id);
	(self._motes :: ParticleEmitter).Color =
		ColorSequence.new(tone:Lerp(Color3.new(1, 1, 1), 0.4), tone)
	if isNews then
		self._intel:WildPlace("Awake", place.name)
	end
end

function WildPlaceController:_settled()
	local state = self._state :: Instance
	local id, side = state:GetAttribute(ATTRIBUTE.LastPlace), state:GetAttribute(ATTRIBUTE.LastSide)
	local place = if type(id) == "string" then WorldPlan.WildPlace(id) else nil
	if not place or side == "Nobody" then
		return
	end
	local color = if side == "Kaiju" then KAIJU else BLUE
	self._intel:WildPlace(side, place.name)
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - place.center).Magnitude < RING_SEEN then
		local middle = place.center + Vector3.new(0, 3, 0)
		CombatVisuals.Shockring(middle, WildRules.KaijuRadius + 20, color)
		CombatVisuals.Sparks(middle, WildScene.Tone(place.id), 60, 70)
		Sfx.Play(if side == "Kaiju" then "Evolve" else "Capture", middle)
	end
end

function WildPlaceController:Start()
	self:_build()
	task.spawn(function()
		local state = ReplicatedStorage:WaitForChild(WildRules.FolderName)
		self._state = state
		self:_wakeUp(false)
		table.insert(
			self._connections,
			state:GetAttributeChangedSignal(ATTRIBUTE.Awake):Connect(function()
				self:_wakeUp(true)
			end)
		)
		table.insert(
			self._connections,
			state:GetAttributeChangedSignal(ATTRIBUTE.LastCount):Connect(function()
				self:_settled()
			end)
		)
		table.insert(
			self._connections,
			RunService.Heartbeat:Connect(function(dt)
				local camera = Workspace.CurrentCamera
				if not camera then
					return
				end
				local eye = camera.CFrame.Position
				local place = self._place :: WorldPlan.WildPlace?
				WildAnimals.Step(eye, if place then place.id else nil, math.min(dt, 0.1))
				self._drawClock += dt
				if self._drawClock >= DRAW_SECONDS then
					self._drawClock = 0
					self:_draw(eye)
				end
			end)
		)
	end)
end

function WildPlaceController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	WildAnimals.Clear()
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
	table.clear(self._segments)
end

return WildPlaceController
