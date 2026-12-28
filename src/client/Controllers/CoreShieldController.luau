--!strict

-- The shield over each core, and the stream of power that feeds it from the city's
-- power station. A dome lights up when it turns a blow away and bursts when it gives
-- out. Until the kaiju evolves the station has one of its own, in another colour. The
-- server decides what gets through; this only shows it.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local CityRuin = require(ReplicatedStorage.Shared.CityRuin)
local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local BLUE = Color3.fromRGB(64, 198, 255)
-- Wide enough for a kaiju to see it is standing at the edge of something, and tall
-- enough to close over the core.
type Look = { width: number, sunk: number, color: Color3 }
local CORE: Look = table.freeze({ width = 236, sunk = 62, color = BLUE })
local STATION: Look = table.freeze({ width = 168, sunk = 58, color = Color3.fromRGB(255, 166, 48) })
local RESTING = 0.35
local STRUCK = -1.2
local STRUCK_SECONDS = 0.45
local BURST_SECONDS = 0.7
-- A kaiju this near when the shield is hit is the one hitting it. Its longest beam
-- reaches a little less than this.
local OWN_BLOW = 660
-- Between two looks for a building that has not been streamed in.
local LOOK_SECONDS = 1
-- The ball of light on a station, above its foot.
local SOURCE_HEIGHT = 64
-- How far the stream of power bows upwards, as a share of its length, and the lumps of
-- light that run along it: which way they go is which building feeds the other.
local BOW = 0.42
local PULSES = 5
local PULSE_SECONDS = 1.5
local PULSE_SIZE = 9
local STREAM_SEEN = 1700
-- How often it looks at the shields. One that has just been hit fades in every frame.
local UPDATE_SECONDS = 0.05

-- How far the bolts fly when a station blows, and from how far off that is shown.
local BLAST_REACH = 95
local BLAST_SEEN = 1400
-- The same for one that only cracks, and how high up it does.
local CRACK_REACH = 60
local CRACK_SEEN = 900
local CRACK_HEIGHT = 46
-- A shield giving out: loud this close to it, and felt this far off.
local SHIELD_NEAR = 900
local SHIELD_FELT = 700

type Dome = {
	part: Part,
	structureId: string,
	structure: Model?,
	lookedAt: number,
	hits: number,
	struckAt: number,
	-- How clear it was last drawn.
	clear: number,
}

type Stream = {
	holder: Part,
	beams: { Beam },
	pulses: { Part },
	from: Vector3,
	lift: Vector3,
	to: Vector3,
	isNear: boolean,
	-- The share of its health the station has left.
	health: number,
	-- As it is drawn now.
	isLit: boolean?,
	isRunning: boolean?,
}

local player = Players.LocalPlayer

local CoreShieldController = {}
CoreShieldController.__index = CoreShieldController

function CoreShieldController.new(roundController: any, intelController: any)
	return setmetatable({
		_roundController = roundController,
		_intelController = intelController,
		_domes = {} :: { [string]: Dome },
		_streams = {} :: { [string]: Stream },
		-- How far each station and core had cracked when last looked at (CityRuin.StageOf).
		_cracks = {} :: { [string]: number },
		_connection = nil :: RBXScriptConnection?,
	}, CoreShieldController)
end

local function lightPart(name: string, shape: Enum.PartType, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	part.Color = BLUE
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function centreOf(structureId: string, look: Look): Vector3?
	local plan = WorldPlan.Get().buildingById[structureId]
	return if plan
		then plan.cframe.Position + Vector3.new(0, look.width / 2 - look.sunk, 0)
		else nil
end

local function structureOf(structureId: string): Model?
	for _, tagged in CollectionService:GetTagged(DestructibleContract.Tag) do
		if
			tagged:IsA("Model")
			and tagged:GetAttribute(DestructibleContract.Attribute.StructureId) == structureId
		then
			return tagged
		end
	end
	return nil
end

local function hitsOn(structure: Model?): number
	local hits = if structure then structure:GetAttribute(CoreShield.HitsAttribute) else nil
	return if type(hits) == "number" then hits else 0
end

local function burst(part: Part)
	if player:GetAttribute("ReducedEffects") == true then
		part:Destroy()
		return
	end
	local info = TweenInfo.new(BURST_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(part, info, { Size = part.Size * 1.35, Transparency = 1 }):Play()
	task.delay(BURST_SECONDS, part.Destroy, part)
end

-- Along the bow from the station to the top of the dome.
local function alongStream(stream: Stream, share: number): Vector3
	local a = stream.from:Lerp(stream.from + stream.lift, share)
	local b = (stream.from + stream.lift):Lerp(stream.to + stream.lift, share)
	local c = (stream.to + stream.lift):Lerp(stream.to, share)
	return a:Lerp(b, share):Lerp(b:Lerp(c, share), share)
end

local function buildStream(cityId: string, coreId: string): Stream?
	local plans = WorldPlan.Get().buildingById
	local station, middle = plans[WorldPlan.PowerStationId(cityId)], centreOf(coreId, CORE)
	if not station or not middle then
		return nil
	end
	local from = station.cframe.Position + Vector3.new(0, SOURCE_HEIGHT, 0)
	local to = middle + Vector3.new(0, CORE.width / 2, 0)
	local lift = Vector3.new(0, (to - from).Magnitude * BOW, 0)
	local holder = lightPart("ShieldPower", Enum.PartType.Block, Vector3.one)
	holder.Transparency = 1
	holder.CFrame = CFrame.new(from)
	local ends = {} :: { Attachment }
	-- A beam leaves its first end by that end's X axis and comes into the second by its
	-- own, so one points up and the other down.
	for index, turn in { math.pi / 2, -math.pi / 2 } do
		local attachment = Instance.new("Attachment")
		attachment.CFrame = CFrame.new(if index == 1 then Vector3.zero else to - from)
			* CFrame.Angles(0, 0, turn)
		attachment.Parent = holder
		ends[index] = attachment
	end
	local beams = {} :: { Beam }
	for index, look in { { 15, 0.72, 0.5 }, { 4.5, 0.15, 1 } } do
		local beam = Instance.new("Beam")
		beam.Attachment0, beam.Attachment1 = ends[1], ends[2]
		beam.CurveSize0, beam.CurveSize1 = lift.Y, lift.Y
		beam.Width0, beam.Width1 = look[1], look[1]
		beam.Transparency = NumberSequence.new(look[2])
		beam.LightEmission = look[3]
		beam.LightInfluence = 0
		beam.Brightness = 2
		beam.Color =
			ColorSequence.new(if index == 1 then BLUE else BLUE:Lerp(Color3.new(1, 1, 1), 0.6))
		beam.FaceCamera = true
		beam.Segments = 24
		beam.Parent = holder
		beams[index] = beam
	end
	local pulses = {} :: { Part }
	for index = 1, PULSES do
		local pulse = lightPart("Pulse", Enum.PartType.Ball, Vector3.one * PULSE_SIZE)
		pulse.Material = Enum.Material.Neon
		pulse.Color = BLUE:Lerp(Color3.new(1, 1, 1), 0.5)
		pulse.Parent = holder
		pulses[index] = pulse
	end
	holder.Parent = Workspace
	return {
		holder = holder,
		beams = beams,
		pulses = pulses,
		from = from,
		lift = lift,
		to = to,
		isNear = true,
		health = 1,
		isLit = nil,
		isRunning = nil,
	}
end

local function runStream(stream: Stream, camera: Camera?, still: boolean, now: number)
	if camera and (camera.CFrame.Position - stream.from).Magnitude > STREAM_SEEN then
		-- Its light can be seen from anywhere, but not what runs along it.
		if stream.isNear then
			stream.isNear, stream.isRunning = false, false
			for _, pulse in stream.pulses do
				pulse.Transparency = 1
			end
		end
		return
	end
	stream.isNear = true
	-- It stutters as the station is broken up.
	local health = stream.health
	local steady = still or math.noise(now * 9, health * 7) * 1.6 + health > 0.1
	if stream.isLit ~= steady then
		stream.isLit = steady
		for _, beam in stream.beams do
			beam.Enabled = steady
		end
	end
	local isRunning = steady and not still
	if stream.isRunning ~= isRunning then
		stream.isRunning = isRunning
		for _, pulse in stream.pulses do
			pulse.Transparency = if isRunning then 0.1 else 1
		end
	end
	if not isRunning then
		return
	end
	for index, pulse in stream.pulses do
		local share = (now / PULSE_SECONDS + index / PULSES) % 1
		pulse.CFrame = CFrame.new(alongStream(stream, share))
	end
end

-- The dome over one building, made if need be.
function CoreShieldController:_dome(key: string, structureId: string, look: Look): Dome?
	local dome: Dome? = self._domes[key]
	if not dome then
		local centre = centreOf(structureId, look)
		if not centre then
			return nil
		end
		local part = lightPart("CoreShield", Enum.PartType.Ball, Vector3.one * look.width)
		part.Color = look.color
		part.Position = centre
		part.Material = Enum.Material.ForceField
		part.Transparency = RESTING
		part.Parent = Workspace
		local structure = structureOf(structureId)
		dome = {
			part = part,
			structureId = structureId,
			structure = structure,
			lookedAt = os.clock(),
			hits = hitsOn(structure),
			struckAt = -math.huge,
			clear = RESTING,
		}
		self._domes[key] = dome
	end
	return dome
end

-- Whether a blow has just landed on it, and that was this player's own.
local function isStruck(dome: Dome): boolean
	if
		(not dome.structure or not dome.structure.Parent)
		and os.clock() - dome.lookedAt > LOOK_SECONDS
	then
		-- It may not have been streamed in when the round began.
		dome.lookedAt = os.clock()
		dome.structure = structureOf(dome.structureId)
		dome.hits = hitsOn(dome.structure)
	end
	local hits = hitsOn(dome.structure)
	local isHit = hits > dome.hits
	dome.hits = hits
	if not isHit then
		return false
	end
	dome.struckAt = os.clock()
	Sfx.Play("ShieldHit", dome.part.Position)
	local character = player.Character
	return character ~= nil
		and PlayerRole.IsKaiju(player)
		and (character:GetPivot().Position - dome.part.Position).Magnitude < OWN_BLOW
end

-- Shows a dome, lit up while it is being hit. True for a blow of this player's own.
local function glow(dome: Dome): boolean
	local isOwn = isStruck(dome)
	local struck = 1 - math.clamp((os.clock() - dome.struckAt) / STRUCK_SECONDS, 0, 1)
	local clear = RESTING + (STRUCK - RESTING) * struck
	if dome.clear ~= clear then
		dome.clear = clear
		dome.part.Transparency = clear
	end
	return isOwn
end

-- Shows it when a station or a core has cracked further. The first look only takes note.
function CoreShieldController:_crack(key: string, structureId: string, health: number, most: number)
	local before: number? = self._cracks[key]
	local stage = CityRuin.StageOf(health / math.max(1, most))
	self._cracks[key] = math.max(before or 0, stage)
	local plan = WorldPlan.Get().buildingById[structureId]
	local camera = Workspace.CurrentCamera
	if not before or stage <= before or health <= 0 or not plan or not camera then
		return
	end
	local at = plan.cframe.Position + Vector3.new(0, CRACK_HEIGHT, 0)
	if (camera.CFrame.Position - at).Magnitude < CRACK_SEEN then
		CombatVisuals.PowerBlast(at, CRACK_REACH, BLUE)
		CameraShake.AddAt(at, 0.6, SHIELD_FELT, "Shield")
	end
end

function CoreShieldController:_update()
	local snapshot = self._roundController:GetSnapshot()
	local isActive = snapshot ~= nil and snapshot.phase == "Active"
	if not isActive then
		table.clear(self._cracks)
	end
	local wanted = {} :: { [string]: boolean }
	for _, core in if isActive then snapshot.coreSnapshots or {} else {} do
		local definition = CityCoreContract.GetDefinition(core.cityId)
		if not definition or core.state == "Destroyed" then
			continue
		end
		local coreId = definition.fallbackStructureId
		local isLocked = core.power ~= nil and core.power.locked == true
		if not GameMode.IsRuin() then
			self:_crack(core.cityId, coreId, core.health, core.maxHealth)
			if core.power then
				self:_crack(
					`{core.cityId}:cracks`,
					WorldPlan.PowerStationId(core.cityId),
					core.power.health,
					core.power.maxHealth
				)
			end
		end
		local dome = if core.power then self:_dome(core.cityId, coreId, CORE) else nil
		if dome then
			wanted[core.cityId] = true
			if glow(dome) then
				self._intelController:ShieldHeld(isLocked)
			end
		end
		local stationKey = `{core.cityId}:station`
		local stationDome = if isLocked
			then self:_dome(stationKey, WorldPlan.PowerStationId(core.cityId), STATION)
			else nil
		if stationDome then
			wanted[stationKey] = true
			if glow(stationDome) then
				self._intelController:ShieldHeld(true)
			end
		end
		-- In Total Destruction there is no shield for it to hold up, only a kaiju that is too young.
		if core.power and not GameMode.IsRuin() then
			local stream = self._streams[core.cityId] or buildStream(core.cityId, coreId)
			if stream then
				self._streams[core.cityId] = stream
				wanted[core.cityId] = true
				stream.health = core.power.health / math.max(1, core.power.maxHealth)
			end
		end
	end
	for cityId, stream in self._streams do
		if not wanted[cityId] then
			stream.holder:Destroy()
			self._streams[cityId] = nil
			local camera = Workspace.CurrentCamera
			if
				isActive
				and camera
				and (camera.CFrame.Position - stream.from).Magnitude < BLAST_SEEN
			then
				CombatVisuals.PowerBlast(stream.from, BLAST_REACH, BLUE)
			end
		end
	end
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	-- The nearest that has just gone.
	local gaveOut: Vector3? = nil
	for key, dome in self._domes do
		if not wanted[key] then
			self._domes[key] = nil
			if isActive then
				local at = dome.part.Position
				gaveOut = if gaveOut and (gaveOut - eye).Magnitude < (at - eye).Magnitude
					then gaveOut
					else at
				burst(dome.part)
			else
				dome.part:Destroy()
			end
		end
	end
	if gaveOut and not PlayerRole.IsSpectator(player) then
		-- Everybody has to know, but it is the loudest for whoever is there.
		local isNear = (gaveOut - eye).Magnitude < SHIELD_NEAR
		Sfx.Play("ShieldDown", nil, if isNear then 1.15 else 0.7)
		CameraShake.AddAt(gaveOut, 0.8, SHIELD_FELT, "Shield")
	end
end

function CoreShieldController:Start()
	local clock = 0
	self._connection = RunService.Heartbeat:Connect(function(dt)
		clock += dt
		local isFading = false
		local struck = os.clock() - STRUCK_SECONDS - UPDATE_SECONDS * 2
		for _, dome in self._domes do
			isFading = isFading or dome.struckAt > struck
		end
		if isFading or clock >= UPDATE_SECONDS then
			clock = 0
			self:_update()
		end
		if next(self._streams) then
			local camera = Workspace.CurrentCamera
			local still = player:GetAttribute("ReducedEffects") == true
			local now = Workspace:GetServerTimeNow()
			for _, stream in self._streams do
				runStream(stream, camera, still, now)
			end
		end
	end)
end

function CoreShieldController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	for _, dome in self._domes do
		dome.part:Destroy()
	end
	for _, stream in self._streams do
		stream.holder:Destroy()
	end
	table.clear(self._domes)
	table.clear(self._streams)
end

return CoreShieldController
