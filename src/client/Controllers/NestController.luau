--!strict

-- Shows the sky nests (NestContract): the bowl and its eggs, the light that comes up in them as
-- a kaiju wakes one, each hatching, and what is left when commanders have been there. The
-- server says all of it in attributes. What hatches is drawn by HatchlingController.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local FirstRoundStage = require(script.Parent.Parent.FirstRoundStage)
local GroundRing = require(script.Parent.Parent.World.GroundRing)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local Look = require(script.Parent.Parent.Look)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local NestContract = require(ReplicatedStorage.Shared.NestContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local SkyShaft = require(script.Parent.Parent.World.SkyShaft)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local player = Players.LocalPlayer
local ATTRIBUTE, STATE = NestContract.Attribute, NestContract.State

local EMBER = Color3.fromRGB(66, 44, 38)
local ASH = Color3.fromRGB(26, 22, 22)
local SHELL = Color3.fromRGB(196, 170, 150)
local BLUE = Color3.fromRGB(24, 130, 255)
local BEAM_HEIGHT, BEAM_FOOT, BEAM_TOP = 460, 22, 54
local DRAW_SECONDS = 1 / 15
-- Eggs move and the light beats up to here. Further off nobody could tell.
local LIVELY = 620
local RING_SEEN = 900
-- How far off a kaiju is told of one that sleeps, and commanders of one that is awake.
local KAIJU_REACH, COMMANDER_REACH = 1300, 1500
-- Closer than this the thing itself says it.
local MARKER_FROM = 90
-- An egg that something has hatched out of is this small, and full grown again after this long.
local HATCHED, GROW_SECONDS = 0.42, 9
local BEAT_SECONDS = 1.25
local SHAKE_SECONDS = 0.7

type Piece = { part: MeshPart, size: Vector3, pivot: CFrame }
type Egg = {
	index: number,
	foot: CFrame,
	shell: Folder,
	pieces: { Piece },
	lit: MeshPart,
	left: Folder,
	isWhole: boolean,
	grown: number,
	drawn: number,
	shookAt: number,
}
type Scene = {
	plan: WorldPlan.Nest,
	record: Instance,
	folder: Folder,
	lit: MeshPart,
	light: PointLight,
	eggs: { Egg },
	accent: Color3,
	state: string,
	hatched: number,
	nextShake: number,
	beam: SkyShaft.Shaft,
	connections: { RBXScriptConnection },
}

local NestController = {}
NestController.__index = NestController

function NestController.new(intelController: any)
	return setmetatable({
		_intel = intelController,
		_scenes = {} :: { [Instance]: Scene },
		_folder = nil :: Folder?,
		_ring = nil :: GroundRing.Ring?,
		_connections = {} :: { RBXScriptConnection },
		_clock = 0,
	}, NestController)
end

local function numberOf(record: Instance, name: string): number
	local value = record:GetAttribute(name)
	return if type(value) == "number" then value else 0
end

-- The colour of whoever it belongs to, or of the kaiju that is about to have it.
local function accentOf(record: Instance): Color3
	local kind = record:GetAttribute(ATTRIBUTE.Kind)
	if type(kind) == "string" and record:GetAttribute(ATTRIBUTE.State) ~= STATE.Asleep then
		local growth = numberOf(record, ATTRIBUTE.Growth)
		return if growth > 0
			then KaijuForm.Get(kind, growth).accent
			else KaijuRoster.Get(kind).accent
	end
	local kaiju = KaijuLocator.Character()
	return if KaijuForm.Level(kaiju) > 0
		then KaijuForm.Of(kaiju).accent
		else KaijuRoster.Of(kaiju).accent
end

local function group(name: string, parent: Instance): Folder
	local folder = Instance.new("Folder")
	folder.Name = name
	folder.Parent = parent
	return folder
end

local function quiet(part: MeshPart)
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
	part.Anchored = true
end

local function buildEgg(plan: WorldPlan.Nest, index: number, folder: Folder): Egg
	-- Each lies its own way, and leans out a little.
	local at = NestContract.EggAt(index)
	local foot = CFrame.new(plan.center)
		* CFrame.lookAt(at, at * 2 - Vector3.new(0, at.Y, 0))
		* CFrame.Angles(math.rad(-7), index * 1.9, 0)
	local shell, left = group("Egg", folder), group("Shell", folder)
	local body, lit = PropPieces.PlaceLit("SkyEgg", foot, shell, EMBER)
	local pieces = {}
	for _, part in { body, lit } do
		quiet(part)
		table.insert(pieces, { part = part, size = part.Size, pivot = part.PivotOffset })
	end
	for _, part in { PropPieces.PlaceLit("SkyEggBroken", foot, left, ASH) } do
		quiet(part)
	end
	left.Parent = nil
	return {
		index = index,
		foot = foot,
		shell = shell,
		pieces = pieces,
		lit = lit,
		left = left,
		isWhole = true,
		grown = 1,
		drawn = 1,
		shookAt = -math.huge,
	}
end

function NestController:_add(record: Instance)
	local plan = WorldPlan.Nest(record.Name)
	if not plan or self._scenes[record] or not PropPieces.Has("SkyNest") then
		return
	end
	local folder = group(plan.id, self._folder :: Folder)
	local bowl, lit = PropPieces.PlaceLit("SkyNest", CFrame.new(plan.center), folder, EMBER)
	quiet(bowl)
	quiet(lit)
	local holder = GroundRing.Part("NestLight", folder)
	holder.Size = Vector3.one
	holder.Position = plan.center + Vector3.new(0, 9, 0)
	local light = Instance.new("PointLight")
	light.Range = 46
	light.Brightness = 0
	light.Parent = holder
	local eggs = {}
	for index = 1, NestContract.EggCount do
		table.insert(eggs, buildEgg(plan, index, folder))
	end
	local accent = accentOf(record)
	local beam = SkyShaft.new("NestBeam", folder, accent, BEAM_HEIGHT, BEAM_FOOT, BEAM_TOP)
	beam.Place(plan.center)
	beam.Hide()
	local scene: Scene = {
		plan = plan,
		record = record,
		folder = folder,
		lit = lit,
		light = light,
		eggs = eggs,
		accent = accent,
		state = tostring(record:GetAttribute(ATTRIBUTE.State)),
		hatched = numberOf(record, ATTRIBUTE.Hatched),
		nextShake = 0,
		beam = beam,
		connections = {},
	}
	self._scenes[record] = scene
	self:_showEggs(scene, false)
	local function on(name: string, act: () -> ())
		table.insert(
			scene.connections,
			record:GetAttributeChangedSignal(name):Connect(function()
				-- What was said along with it has to be there as well.
				task.defer(function()
					if self._scenes[record] then
						act()
					end
				end)
			end)
		)
	end
	on(ATTRIBUTE.State, function()
		self:_turn(scene)
	end)
	on(ATTRIBUTE.Eggs, function()
		self:_showEggs(scene, true)
	end)
	on(ATTRIBUTE.Hatched, function()
		self:_hatch(scene)
	end)
end

function NestController:_remove(record: Instance)
	local scene = self._scenes[record]
	if not scene then
		return
	end
	self._scenes[record] = nil
	for _, connection in scene.connections do
		connection:Disconnect()
	end
	for _, egg in scene.eggs do
		egg.left:Destroy()
		egg.shell:Destroy()
	end
	scene.folder:Destroy()
end

local function distanceTo(scene: Scene): number
	local camera = Workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - scene.plan.center).Magnitude else math.huge
end

local function shards(at: Vector3, color: Color3, count: number, speed: number)
	DustPool.Burst(CFrame.new(at), {
		count = count,
		size = 2.6,
		speed = speed,
		lifetime = 0.9,
		color = SHELL,
		area = Vector3.new(4, 4, 4),
		spread = 180,
		opacity = 0.9,
		acceleration = Vector3.new(0, -60, 0),
	})
	CombatVisuals.Sparks(at, color, count, speed)
end

-- Which of the eggs are whole.
function NestController:_showEggs(scene: Scene, isNews: boolean)
	local eggs = numberOf(scene.record, ATTRIBUTE.Eggs)
	for _, egg in scene.eggs do
		local isWhole = NestContract.IsWhole(eggs, egg.index)
		if isWhole == egg.isWhole then
			continue
		end
		egg.isWhole = isWhole
		egg.shell.Parent = if isWhole then scene.folder else nil
		egg.left.Parent = if isWhole then nil else scene.folder
		if isWhole then
			-- A new one, that has yet to grow.
			egg.grown = if isNews then 0.12 else 1
		elseif isNews and distanceTo(scene) < RING_SEEN then
			local at = egg.foot.Position + Vector3.new(0, 4, 0)
			CombatVisuals.Flash(at, scene.accent, 12)
			shards(at, scene.accent, 16, 34)
			Sfx.Play("EggBreak", at)
			CameraShake.AddAt(at, 0.22, 140)
		end
	end
end

-- It has woken up, or it is done for.
function NestController:_turn(scene: Scene)
	local state = tostring(scene.record:GetAttribute(ATTRIBUTE.State))
	if state == scene.state then
		return
	end
	scene.state = state
	scene.accent = accentOf(scene.record)
	local middle = scene.plan.center + Vector3.new(0, 4, 0)
	if state == STATE.Awake then
		CombatVisuals.Shockring(middle, NestContract.Radius + 24, scene.accent)
		CombatVisuals.Sparks(middle, scene.accent, 50, 64)
		CombatVisuals.Flash(middle, scene.accent, 30)
		CameraShake.AddAt(middle, 0.5, 360)
		Sfx.Play("NestWake", middle)
		for _, egg in scene.eggs do
			egg.shookAt = os.clock()
		end
		self._intel:SkyNest("Woken")
	elseif state == STATE.Broken then
		CombatVisuals.Shockring(middle, 34, scene.accent)
		CameraShake.AddAt(middle, 0.4, 260)
		self._intel:SkyNest("Broken")
	end
end

function NestController:_hatch(scene: Scene)
	local hatched = numberOf(scene.record, ATTRIBUTE.Hatched)
	local isNews = hatched > scene.hatched
	scene.hatched = hatched
	scene.accent = accentOf(scene.record)
	local egg = scene.eggs[numberOf(scene.record, ATTRIBUTE.HatchedFrom)]
	if not isNews or not egg then
		return
	end
	egg.grown = HATCHED
	if distanceTo(scene) > RING_SEEN then
		return
	end
	local at = egg.foot.Position + Vector3.new(0, 6, 0)
	CombatVisuals.Flash(at, scene.accent, 15)
	shards(at, scene.accent, 14, 44)
	CombatVisuals.Shockring(at - Vector3.new(0, 4, 0), 20, scene.accent)
	Sfx.Play("EggHatch", at)
	CameraShake.AddAt(at, 0.2, 150)
end

-- `beat` is how bright it is just now, from 0 to 1.
local function drawEgg(egg: Egg, glow: Color3, now: number, dt: number)
	if not egg.isWhole then
		return
	end
	egg.lit.Color = glow
	local shake = (now - egg.shookAt) / SHAKE_SECONDS
	local isStill = shake >= 1
	if egg.grown < 1 then
		egg.grown = math.min(1, egg.grown + dt / GROW_SECONDS)
	elseif isStill and egg.drawn == 1 then
		return
	end
	local size = egg.grown
	egg.drawn = if isStill then size else -1
	local rock = if isStill then 0 else math.sin(shake * 21) * (1 - shake) * math.rad(7)
	local frame = egg.foot * CFrame.Angles(rock, 0, rock * 0.6)
	for _, piece in egg.pieces do
		piece.part.Size = piece.size * size
		piece.part.PivotOffset = piece.pivot.Rotation + piece.pivot.Position * size
		piece.part:PivotTo(frame)
	end
end

function NestController:_draw(scene: Scene, now: number, dt: number)
	local distance = distanceTo(scene)
	local state = scene.state
	local isAwake = state == STATE.Awake
	if isAwake then
		scene.beam.Show((if distance < 160 then 0.2 else 0.42) + 0.06 * math.sin(now * 2))
	elseif state == STATE.Asleep and PlayerRole.IsKaiju(player) then
		-- There to be woken: fainter, and gone for whoever stands in it.
		scene.beam.Show(0.26 * math.clamp((distance - 90) / 160, 0, 1))
	else
		scene.beam.Hide()
	end
	if distance > LIVELY then
		return
	end
	local progress = math.clamp(numberOf(scene.record, ATTRIBUTE.Progress), 0, 1)
	-- Two beats and a rest, as a heart has it. Asleep there is hardly any.
	local turn = now % BEAT_SECONDS / BEAT_SECONDS
	local beat =
		math.max(math.exp(-((turn - 0.1) / 0.07) ^ 2), 0.7 * math.exp(-((turn - 0.34) / 0.08) ^ 2))
	local strength: number
	if isAwake then
		strength = 0.62 + 0.38 * beat
	elseif state == STATE.Asleep then
		if progress > 0 then
			scene.accent = accentOf(scene.record)
		end
		strength = progress * 0.85 + (0.05 + 0.1 * progress) * beat
	else
		strength = 0
	end
	local rest = if state == STATE.Broken then ASH else EMBER
	local glow = rest:Lerp(scene.accent, strength)
	scene.lit.Color = glow
	scene.light.Color = scene.accent
	scene.light.Brightness = strength * 2.6
	if now >= scene.nextShake then
		scene.nextShake = now + (if isAwake then 1.1 else 5) * (0.6 + math.random())
		local egg = scene.eggs[math.random(#scene.eggs)]
		if isAwake or progress > 0 then
			egg.shookAt = now
		end
	end
	for _, egg in scene.eggs do
		drawEgg(egg, glow, now, dt)
	end
end

-- The ring a kaiju has to stand in, and a label for whichever side has something to do there.
function NestController:_mark(from: Vector3)
	local isKaiju = PlayerRole.IsKaiju(player)
	local isCommander = PlayerRole.IsHuman(player)
	local wanted = if isKaiju then STATE.Asleep else STATE.Awake
	local nearest: Scene?, shortest = nil, if isKaiju then KAIJU_REACH else COMMANDER_REACH
	if
		(isKaiju or isCommander)
		and player:GetAttribute("RoundActive") == true
		and not LastStandRules.IsOn()
	then
		for _, scene in self._scenes do
			local away = ((scene.plan.center - from) * Vector3.new(1, 0, 1)).Magnitude
			if scene.state == wanted and away < shortest then
				nearest, shortest = scene, away
			end
		end
	end
	local ring = self._ring :: GroundRing.Ring
	if nearest and isKaiju and shortest < RING_SEEN then
		local progress = math.clamp(numberOf(nearest.record, ATTRIBUTE.Progress), 0, 1)
		local pulse = 0.5 + 0.5 * math.sin(os.clock() * 3)
		ring.Lay(nearest.plan.center, NestContract.Radius)
		ring.Paint(progress, BLUE, nearest.accent, 0.14 + 0.3 * pulse)
	else
		ring.Hide()
	end
	if nearest and shortest > MARKER_FROM and FirstRoundStage.Shows("Wild") then
		MarkerLayer.Show("SkyNest", {
			world = nearest.plan.center + Vector3.new(0, 30, 0),
			-- What it is worth, not only what it is.
			text = if isKaiju then "NEST: HATCH FLYERS" else "BREAK THE NEST",
			color = if isKaiju then Look.Color.Wild else Look.Color.Red,
			icon = "Nest",
			priority = MarkerLayer.Priority.Site,
			distance = shortest,
		})
	else
		MarkerLayer.Hide("SkyNest")
	end
end

function NestController:Start()
	local folder = group("SkyNestScenes", Workspace)
	self._folder = folder
	self._ring = GroundRing.new("NestSegment", folder)
	task.spawn(function()
		local records = ReplicatedStorage:WaitForChild(NestContract.FolderName)
		table.insert(
			self._connections,
			records.ChildAdded:Connect(function(record)
				self:_add(record)
			end)
		)
		table.insert(
			self._connections,
			records.ChildRemoved:Connect(function(record)
				self:_remove(record)
			end)
		)
		for _, record in records:GetChildren() do
			self:_add(record)
		end
		table.insert(
			self._connections,
			RunService.Heartbeat:Connect(function(dt)
				self._clock += dt
				local camera = Workspace.CurrentCamera
				if self._clock < DRAW_SECONDS or not camera then
					return
				end
				local elapsed = self._clock
				self._clock = 0
				local now = os.clock()
				for _, scene in self._scenes do
					self:_draw(scene, now, elapsed)
				end
				local character = player.Character
				self:_mark(
					if character then character:GetPivot().Position else camera.CFrame.Position
				)
			end)
		)
	end)
end

function NestController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for record in table.clone(self._scenes) do
		self:_remove(record)
	end
	MarkerLayer.Hide("SkyNest")
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return NestController
