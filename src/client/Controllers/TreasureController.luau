--!strict

-- Shows what waits for whoever gets there first (TreasureRules): a carved stone turning in
-- the air, a ring to stand in, a thin gold light that can be seen from across the map, and
-- what became of it. Everything it knows is on one folder of attributes.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local EvolveScene = require(script.Parent.Parent.Effects.EvolveScene)
local FirstRoundStage = require(script.Parent.Parent.FirstRoundStage)
local GroundRing = require(script.Parent.Parent.World.GroundRing)
local GuideRules = require(ReplicatedStorage.Shared.GuideRules)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local Look = require(script.Parent.Parent.Look)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Rumble = require(script.Parent.Parent.Effects.Rumble)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local SkyShaft = require(script.Parent.Parent.World.SkyShaft)
local TreasureCard = require(script.Parent.Parent.TreasureCard)
local TreasureRules = require(ReplicatedStorage.Shared.TreasureRules)
local TreasureWords = require(ReplicatedStorage.Shared.TreasureWords)
local WildScene = require(script.Parent.Parent.World.WildScene)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local player = Players.LocalPlayer
local ATTRIBUTE = TreasureRules.Attribute

local GOLD = Look.Color.Treasure
-- Deeper than it looks: Neon washes a pale colour out to white.
local GLOW = Color3.fromRGB(255, 150, 14)
local KAIJU = Color3.fromRGB(255, 96, 30)
local BLUE = Color3.fromRGB(24, 130, 255)
local RED = Color3.fromRGB(255, 72, 60)
local BEAM_HEIGHT, BEAM_FOOT, BEAM_TOP = 620, 26, 64
local DRAW_SECONDS = 1 / 15
local RING_SEEN, STONE_SEEN = 900, 700
-- The stone hangs at about the height of a kaiju's knee, and a little higher for one.
local STONE_HEIGHT = 7
-- Closer than the first the ring says it; further than the second there are nearer things.
local MARKER_FROM, MARKER_TO = 120, 1900
-- Into the round, before it is said that they are there: the first seconds are spoken for.
local SAY_AFTER = 26

type Site = {
	place: WorldPlan.WildPlace,
	state: Instance,
	folder: Folder,
	ring: GroundRing.Ring,
	beam: SkyShaft.Shaft,
	stone: { body: BasePart, lit: BasePart }?,
	open: boolean,
}

local TreasureController = {}
TreasureController.__index = TreasureController

function TreasureController.new(intelController: any)
	return setmetatable({
		_intel = intelController,
		_folder = nil :: Folder?,
		_sites = {} :: { Site },
		_announcing = false,
		_drawClock = 0,
		_connections = {} :: { RBXScriptConnection },
	}, TreasureController)
end

local function shareOf(state: Instance, name: string): number
	local value = state:GetAttribute(name)
	return if type(value) == "number" then math.clamp(value, 0, 1) else 0
end

local function dropStone(site: Site)
	local stone = site.stone
	if stone then
		stone.body:Destroy()
		stone.lit:Destroy()
		site.stone = nil
	end
end

local function hide(site: Site)
	MarkerLayer.Hide(`Treasure{site.place.id}`)
	site.ring.Hide()
	site.beam.Hide()
	dropStone(site)
end

function TreasureController:_addSite(state: Instance)
	local place = WorldPlan.WildPlace(state.Name)
	if not place then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = place.id
	folder.Parent = self._folder
	local beam = SkyShaft.new("TreasureBeam", folder, GLOW, BEAM_HEIGHT, BEAM_FOOT, BEAM_TOP)
	beam.Place(place.center)
	local site: Site = {
		place = place,
		state = state,
		folder = folder,
		ring = GroundRing.new("TreasureSegment", folder),
		beam = beam,
		stone = nil,
		open = state:GetAttribute(ATTRIBUTE.Open) == true,
	}
	table.insert(self._sites, site)
	WildScene.SetShining(place.id, site.open)
	table.insert(
		self._connections,
		state:GetAttributeChangedSignal(ATTRIBUTE.Open):Connect(function()
			local open = state:GetAttribute(ATTRIBUTE.Open) == true
			site.open = open
			WildScene.SetShining(place.id, open)
			if open then
				self:_announce()
			else
				hide(site)
				self:_taken(site)
			end
		end)
	)
end

function TreasureController:_isAnyOpen(): boolean
	for _, site in self._sites do
		if site.open then
			return true
		end
	end
	return false
end

-- Both open at once, and are spoken of once.
function TreasureController:_announce()
	if self._announcing then
		return
	end
	self._announcing = true
	task.delay(SAY_AFTER, function()
		self._announcing = false
		if self:_isAnyOpen() then
			self._intel:TreasureNear()
		end
	end)
end

-- Who has it, and what they got.
function TreasureController:_taken(site: Site)
	local side = site.state:GetAttribute(ATTRIBUTE.TakenBy)
	if side ~= "Kaiju" and side ~= "Commander" then
		return
	end
	local place = site.place
	local prize = TreasureWords.For(place.id, side)
	local color = if side == "Kaiju" then KAIJU else BLUE
	local camera = Workspace.CurrentCamera
	if camera and (camera.CFrame.Position - place.center).Magnitude < RING_SEEN then
		local middle = place.center + Vector3.new(0, 4, 0)
		CombatVisuals.Shockring(middle, TreasureRules.KaijuRadius + 20, color)
		CombatVisuals.Sparks(middle, GLOW, 70, 80)
		CombatVisuals.Flash(middle + Vector3.new(0, 6, 0), GOLD, 14)
		Sfx.Play(if side == "Kaiju" then "Evolve" else "Treasure", middle)
	end
	if side == "Kaiju" then
		local kaiju = KaijuLocator.Character()
		if PlayerRole.IsKaiju(player) and kaiju and kaiju == player.Character then
			EvolveScene.Play(kaiju, prize.name, prize.does, prize.icon, GOLD)
		else
			self._intel:TreasureTaken("Kaiju", place.name, prize.name)
		end
		return
	end
	local userId = site.state:GetAttribute(ATTRIBUTE.TakenByUser)
	if userId == player.UserId then
		TreasureCard.Show(prize.name, prize.does, prize.icon, GOLD)
		Rumble.Play("Good")
	else
		local owner = if type(userId) == "number" then Players:GetPlayerByUserId(userId) else nil
		self._intel:TreasureTaken(
			"Commander",
			place.name,
			prize.name,
			if owner then owner.DisplayName else nil
		)
	end
end

-- For whoever is being sent to one, that one alone, however far it is; and in a first round one
-- at a time.
local function hasMarker(site: Site, distance: number, nearest: Site?): boolean
	local named = player:GetAttribute(GuideRules.TreasureAttribute)
	if named ~= nil then
		return site.place.id == named
	elseif FirstRoundStage.Get() == "Treasure" and site ~= nearest then
		return false
	end
	return distance < MARKER_TO and FirstRoundStage.Shows("Treasure")
end

function TreasureController:_draw(site: Site, eye: Vector3, nearest: Site?)
	local place, state = site.place, site.state
	local distance = (place.center - eye).Magnitude
	local isHuman = PlayerRole.IsHuman(player)
	local pulse = 0.5 + 0.5 * math.sin(os.clock() * 2.4)
	if distance < RING_SEEN then
		site.ring.Lay(
			place.center,
			if isHuman then TreasureRules.CommanderRadius else TreasureRules.KaijuRadius
		)
		local kaiju, commanders =
			shareOf(state, ATTRIBUTE.Kaiju), shareOf(state, ATTRIBUTE.Commanders)
		local contested = state:GetAttribute(ATTRIBUTE.Contested) == true
		site.ring.Paint(
			math.max(kaiju, commanders),
			if kaiju >= commanders then KAIJU elseif contested then RED else BLUE,
			GLOW,
			0.1 + 0.3 * pulse
		)
	else
		site.ring.Hide()
	end
	site.beam.Show((if distance < 160 then 0.34 else 0.62) - 0.1 * pulse)
	if distance < STONE_SEEN then
		if not site.stone then
			local body, lit = PropPieces.PlaceLit(
				"RelicStone",
				CFrame.new(place.center + Vector3.new(0, STONE_HEIGHT, 0)),
				site.folder,
				GLOW
			)
			lit.Material = Enum.Material.Neon
			site.stone = { body = body, lit = lit }
		end
	else
		dropStone(site)
	end
	if
		distance > MARKER_FROM
		and hasMarker(site, distance, nearest)
		and PlayerRole.Get(player) ~= nil
		and not PlayerRole.IsSpectator(player)
		and player:GetAttribute("RoundActive") == true
		-- One thing at a time for a commander who has just arrived. It is on the map.
		and player:GetAttribute(GuideRules.StepAttribute) ~= "factory"
	then
		MarkerLayer.Show(`Treasure{place.id}`, {
			world = place.center + Vector3.new(0, 34, 0),
			text = string.upper(place.name),
			color = GOLD,
			icon = "Trophy",
			priority = MarkerLayer.Priority.Supplies,
			distance = distance,
		})
	else
		MarkerLayer.Hide(`Treasure{place.id}`)
	end
end

-- The stone turns every frame, or it would be seen to jerk.
local function turn(site: Site, now: number)
	local stone = site.stone
	if stone then
		local at = CFrame.new(
			site.place.center + Vector3.new(0, STONE_HEIGHT + math.sin(now * 1.5) * 0.9, 0)
		) * CFrame.Angles(0, now * 0.9, 0)
		stone.body:PivotTo(at)
		stone.lit:PivotTo(at)
	end
end

function TreasureController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "TreasureMarks"
	folder.Parent = Workspace
	self._folder = folder
	task.spawn(function()
		local states = ReplicatedStorage:WaitForChild(TreasureRules.FolderName)
		for _, state in states:GetChildren() do
			self:_addSite(state)
		end
		table.insert(
			self._connections,
			states.ChildAdded:Connect(function(state)
				self:_addSite(state)
			end)
		)
		table.insert(
			self._connections,
			RunService.Heartbeat:Connect(function(dt)
				local camera = Workspace.CurrentCamera
				if not camera then
					return
				end
				self._drawClock += dt
				local isTime = self._drawClock >= DRAW_SECONDS
				if isTime then
					self._drawClock = 0
				end
				local now = os.clock()
				local eye = camera.CFrame.Position
				local nearest: Site?, shortest = nil, math.huge
				for _, site in if isTime then self._sites else {} do
					local distance = (site.place.center - eye).Magnitude
					if site.open and distance < shortest then
						nearest, shortest = site, distance
					end
				end
				for _, site in self._sites do
					if site.open then
						if isTime then
							self:_draw(site, eye, nearest)
						end
						turn(site, now)
					end
				end
			end)
		)
	end)
end

function TreasureController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, site in self._sites do
		hide(site)
	end
	table.clear(self._sites)
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return TreasureController
