--!strict

-- Draws what a laser pointer does: the red line itself, the meter that fills while
-- it is held on the kaiju, and what comes: bombers, a submarine or a warship. Everything is
-- worked out from attributes the server sets, so all of it happens at the same moment for
-- everybody.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local HeldWeapon = require(script.Parent.Parent.Effects.HeldWeapon)
local Bar = require(script.Parent.Parent.Bar)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local Config = require(ReplicatedStorage.Shared.Config)
local HudScale = require(script.Parent.Parent.HudScale)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local Look = require(script.Parent.Parent.Look)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local StrikeCraft = require(script.Parent.Parent.Effects.StrikeCraft)
local StrikeShots = require(script.Parent.Parent.Effects.StrikeShots)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local MARK = AirstrikeRules.PlayerAttribute
local ATTRIBUTE = AirstrikeRules.Attribute
local STATE = AirstrikeRules.State
local rgb = Color3.fromRGB
local RED = rgb(255, 64, 92)
local HOT = rgb(255, 214, 96)
local TEXT = Look.Color.White
local MESSAGE_SECONDS = 2.2
local LOOK_SECONDS = 1
local TORPEDO_MARKER = "Torpedo"
-- A fist is on its way for this long before it lands. Pressed any later than that, with a
-- little for the trip to the server, it comes too late.
local FIST_SECONDS = Config.Combat.SmashWindupSeconds + Config.Combat.SmashStrikeSeconds
local LAG_SECONDS = 0.06
-- What each has to say for itself. {1} is a number of seconds.
type Words = {
	calling: string,
	coming: string,
	next: string,
	fired: string,
	gone: string,
	hide: string,
	dodge: string,
}
local WORDS: { [AirstrikeRules.Kind]: Words } = {
	Bombers = {
		calling = "CALLING BOMBERS",
		coming = "BOMBERS IN {1}s. HOLD IT THERE",
		next = "NEXT BOMBERS IN {1}s",
		fired = "BOMBS AWAY!",
		gone = "LASER SLIPPED. BOMBERS GONE",
		hide = "BOMBERS IN {1}s. HIDE FROM THE LASER",
		dodge = "BOMBS! RUN, OR JUMP AND SMASH",
	},
	Submarine = {
		calling = "CALLING A SUBMARINE",
		coming = "SUBMARINE IN {1}s. HOLD IT THERE",
		next = "NEXT SUBMARINE IN {1}s",
		fired = "TORPEDOES AWAY!",
		gone = "LASER SLIPPED. SUBMARINE GONE",
		hide = "SUBMARINE IN {1}s. HIDE FROM THE LASER",
		dodge = "TORPEDOES! TURN AND FACE THEM",
	},
	Warship = {
		calling = "CALLING A WARSHIP",
		coming = "WARSHIP IN {1}s. HOLD IT THERE",
		next = "NEXT WARSHIP IN {1}s",
		fired = "WARSHIP FIRING!",
		gone = "LASER SLIPPED. WARSHIP GONE",
		hide = "WARSHIP IN {1}s. HIDE FROM THE LASER",
		dodge = "CANNONS! KEEP DODGING",
	},
}

type Laser = {
	from: Attachment,
	to: Attachment,
	core: Beam,
	haze: Beam,
	dot: BasePart,
	glow: PointLight,
	point: Vector3,
}
type Flight = {
	record: Instance,
	kind: AirstrikeRules.Kind,
	craft: StrikeCraft.Craft,
	shots: { [number]: StrikeShots.Shot },
	-- How many have been let go, and how many of those the kaiju has knocked away.
	fired: number,
	batted: number,
	-- By their number: which of them that has been said of.
	isBatted: { [number]: boolean },
	turnedAway: boolean,
	heading: Vector3,
	releaseAt: number,
	point: Vector3,
	sound: Sfx.LoopHandle?,
}

local player = Players.LocalPlayer

local AirstrikeController = {}
AirstrikeController.__index = AirstrikeController

function AirstrikeController.new(
	aimController: any,
	combatController: any,
	cityDecorController: any
)
	return setmetatable({
		_cityDecorController = cityDecorController,
		_aimController = aimController,
		_combatController = combatController,
		_lasers = {} :: { [Player]: Laser },
		_flights = {} :: { [Instance]: Flight },
		_folder = nil :: Folder?,
		_gui = nil :: ScreenGui?,
		_panel = nil :: Frame?,
		_label = nil :: TextLabel?,
		_bar = nil :: Bar.Bar?,
		_phase = "Ready",
		_ticks = 0,
		_message = "",
		_messageUntil = 0,
		_warnedAt = -math.huge,
		_lookedAt = -math.huge,
		_connections = {} :: { RBXScriptConnection },
	}, AirstrikeController)
end

local function scenery(name: string, size: Vector3, color: Color3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Size = size
	return part
end

-- The laser -----------------------------------------------------------------

local function ray(parent: Instance, from: Attachment, to: Attachment, width: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0 = from
	beam.Attachment1 = to
	beam.Width0 = width
	beam.Width1 = width
	beam.FaceCamera = true
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Segments = 1
	beam.Parent = parent
	return beam
end

function AirstrikeController:_createLaser(): Laser
	local dot = scenery("LaserDot", Vector3.one * 1.4, RED)
	dot.Shape = Enum.PartType.Ball
	local from = Instance.new("Attachment")
	from.Parent = dot
	local to = Instance.new("Attachment")
	to.Parent = dot
	local core = ray(dot, from, to, 0.16)
	local haze = ray(dot, from, to, 0.9)
	haze.Width0 = 0.3
	haze.Transparency = NumberSequence.new(0.72)
	local glow = Instance.new("PointLight")
	glow.Range = 14
	glow.Brightness = 3
	glow.Parent = dot
	dot.Parent = self._folder
	return {
		from = from,
		to = to,
		core = core,
		haze = haze,
		dot = dot,
		glow = glow,
		point = Vector3.zero,
	}
end

function AirstrikeController:_dropLaser(owner: Player)
	local laser = self._lasers[owner]
	if laser then
		self._lasers[owner] = nil
		laser.dot:Destroy()
	end
end

function AirstrikeController:_updateLasers(now: number, dt: number)
	for _, owner in Players:GetPlayers() do
		local sent = owner:GetAttribute(MARK.Laser)
		local mine = owner == player
		local character = owner.Character
		local head = character and character:FindFirstChild("Head")
		-- Your own follows your sights at once; other people's come from the server.
		local point: Vector3? = if mine
			then if self._combatController:IsPointing()
				then self._aimController:GetAimPoint()
				else nil
			elseif typeof(sent) == "Vector3" then sent
			else nil
		if not point or not head or not head:IsA("BasePart") then
			self:_dropLaser(owner)
			continue
		end
		local laser = self._lasers[owner]
		if not laser then
			laser = self:_createLaser()
			laser.point = point
			self._lasers[owner] = laser
		end
		laser.point = if mine then point else laser.point:Lerp(point, math.min(1, dt * 12))
		local start = HeldWeapon.Muzzle(owner, head.Position)
		if not mine then
			HeldWeapon.Fire(owner, laser.point - start)
		end
		local locked = owner:GetAttribute(MARK.OnKaiju) == true
		local called = owner:GetAttribute(MARK.Phase) == "Inbound"
		local color = if locked and called then HOT else RED
		local pulse = if locked then 1 + math.sin(now * 26) * 0.22 else 1
		laser.dot.CFrame = CFrame.new(laser.point)
		laser.dot.Size = Vector3.one * (if locked then 2.6 else 1.4) * pulse
		laser.dot.Color = color
		laser.glow.Color = color
		laser.from.WorldPosition = start
		laser.to.WorldPosition = laser.point
		laser.core.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.45))
		laser.haze.Color = ColorSequence.new(color)
		laser.haze.Width1 = 0.9 * pulse
	end
end

-- What comes -----------------------------------------------------------------

-- What is called where this player is.
local function kindHere(): AirstrikeRules.Kind
	local character = player.Character
	local x = if character then character:GetPivot().X else 0
	return AirstrikeRules.KindIn(WorldPlan.RegionAt(x).id)
end

-- As soon as anybody has a pointer in hand, what it calls is got ready.
function AirstrikeController:_prepare()
	local now = os.clock()
	if now - self._lookedAt < LOOK_SECONDS then
		return
	end
	self._lookedAt = now
	for _, owner in Players:GetPlayers() do
		if PlayerRole.IsHuman(owner) and WeaponContract.Equipped(owner).kind == "Laser" then
			StrikeCraft.Warm(kindHere())
			return
		end
	end
end

function AirstrikeController:_add(record: Instance)
	local folder = self._folder
	local point = record:GetAttribute(ATTRIBUTE.Point)
	local heading = record:GetAttribute(ATTRIBUTE.Heading)
	local landsAt = record:GetAttribute(ATTRIBUTE.LandsAt)
	if
		not folder
		or self._flights[record]
		or typeof(point) ~= "Vector3"
		or typeof(heading) ~= "Vector3"
		or type(landsAt) ~= "number"
	then
		return
	end
	local kind = (record:GetAttribute(ATTRIBUTE.Kind) or "Bombers") :: AirstrikeRules.Kind
	local station = record:GetAttribute(ATTRIBUTE.Station) :: Vector3?
	local course = record:GetAttribute(ATTRIBUTE.Course) :: Vector3?
	local flight: Flight = {
		record = record,
		kind = kind,
		craft = StrikeCraft.New(kind, folder, point, heading, station, course),
		shots = {},
		fired = 0,
		batted = 0,
		isBatted = {},
		turnedAway = false,
		heading = heading,
		releaseAt = landsAt - AirstrikeRules.Volley[kind].flight,
		point = point,
		sound = Sfx.Loop(kind, station or point),
	}
	self._flights[record] = flight
end

function AirstrikeController:_remove(record: Instance)
	local flight = self._flights[record]
	if not flight then
		return
	end
	self._flights[record] = nil
	flight.craft.Destroy()
	for _, shot in flight.shots do
		StrikeShots.Remove(shot)
	end
	if flight.sound then
		flight.sound:Stop()
	end
end

function AirstrikeController:_updateShots(flight: Flight, now: number, dt: number)
	local folder, kind = self._folder, flight.kind
	local volley = AirstrikeRules.Volley[kind]
	-- One whose spot is settled as it leaves waits for the server to say where that is.
	while flight.fired < volley.shots do
		local index = flight.fired + 1
		local _, leaves = AirstrikeRules.Shot(kind, index, flight.heading)
		local lands = flight.record:GetAttribute(`{ATTRIBUTE.ShotPrefix}{index}`)
		if
			now < flight.releaseAt + leaves
			or (typeof(lands) ~= "Vector3" and volley.warning >= volley.flight)
		then
			break
		end
		flight.fired = index
		flight.shots[index] = StrikeShots.New(
			kind,
			folder,
			flight.craft.Muzzle(index),
			flight.releaseAt + leaves,
			flight.point
		)
		flight.craft.Fired(index)
	end
	for index = 1, volley.shots do
		if
			not flight.isBatted[index]
			and flight.record:GetAttribute(`{ATTRIBUTE.BatPrefix}{index}`)
		then
			flight.isBatted[index] = true
			self:_bat(flight, index)
		end
	end
	for index, shot in flight.shots do
		if not shot.lands then
			local lands = flight.record:GetAttribute(`{ATTRIBUTE.ShotPrefix}{index}`)
			if typeof(lands) == "Vector3" then
				StrikeShots.Settle(shot, lands, now)
				if kind == "Bombers" and index % AirstrikeRules.Planes == 1 then
					StrikeShots.Whistle(shot, lands)
				end
			end
		end
		if StrikeShots.Step(shot, now, dt, flight.point) then
			flight.shots[index] = nil
			StrikeShots.Remove(shot)
			if shot.back then
				flight.craft.Struck(shot.back.isLast)
			elseif kind == "Submarine" and shot.lands then
				self._cityDecorController:Shove(shot.lands, "Torpedo")
			end
		end
	end
end

-- The kaiju has hit that one. Its own screen says so louder (RampageController). One that was
-- hit at the last moment may have gone off here before the word came: the submarine feels it
-- all the same.
function AirstrikeController:_bat(flight: Flight, index: number)
	flight.batted += 1
	local isLast = flight.batted == AirstrikeRules.Bat.Sinks
	local shot = flight.shots[index]
	if not shot then
		if flight.kind == "Submarine" then
			task.delay(AirstrikeRules.Bat.BackSeconds, function()
				if self._flights[flight.record] == flight then
					flight.craft.Struck(isLast)
				end
			end)
		end
	elseif StrikeShots.Bat(shot, flight.craft.Middle, isLast) then
		flight.shots[index] = nil
		StrikeShots.Remove(shot)
	end
	if PlayerRole.IsHuman(player) and flight.batted == 1 then
		self:_say(
			if flight.kind == "Submarine"
				then "IT KNOCKED THE TORPEDO BACK!"
				else "IT BLEW THE BOMBS AWAY!"
		)
	end
end

-- The next torpedo that is still on its way to the kaiju, and how long it has to go.
function AirstrikeController:_nextTorpedo(now: number): (StrikeShots.Shot?, number)
	local soonest: StrikeShots.Shot?, least = nil, math.huge
	for _, flight in self._flights do
		for _, shot in flight.shots do
			local left = shot.landsAt - now
			if shot.torpedo and not shot.back and left < least then
				soonest, least = shot, left
			end
		end
	end
	return soonest, least
end

-- Whoever plays the kaiju has to see where it comes from to hit it.
function AirstrikeController:_markTorpedo(now: number)
	local shot, _ = self:_nextTorpedo(now)
	if not shot or not shot.torpedo or not PlayerRole.IsKaiju(player) then
		MarkerLayer.Hide(TORPEDO_MARKER)
		return
	end
	MarkerLayer.Show(TORPEDO_MARKER, {
		world = shot.torpedo.position,
		text = "TORPEDO",
		color = RED,
		priority = MarkerLayer.Priority.Kaiju,
		icon = "Rocket",
		big = true,
	})
end

function AirstrikeController:_updateFlights(now: number, dt: number)
	if next(self._flights) == nil then
		return
	end
	local kaiju = KaijuLocator.Character()
	local root = if kaiju then kaiju:FindFirstChild("HumanoidRootPart") else nil
	for record, flight in self._flights do
		local point = record:GetAttribute(ATTRIBUTE.Point)
		local state = record:GetAttribute(ATTRIBUTE.State)
		local seconds = now - flight.releaseAt
		-- Missiles and guns stay on the kaiju after the laser has done its work.
		local goal = if state == STATE.Dropped
				and flight.kind ~= "Bombers"
				and root
			then (root :: BasePart).Position
			else point
		if typeof(goal) == "Vector3" then
			flight.point = flight.point:Lerp(goal, math.min(1, dt * 5))
		end
		if state == STATE.Spoiled and not flight.turnedAway then
			flight.turnedAway = true
			flight.craft.TurnAway(seconds)
		end
		flight.craft.Step(seconds, flight.point, dt)
		if flight.sound then
			flight.sound:MoveTo(flight.craft.Middle())
		end
		if state == STATE.Dropped then
			self:_updateShots(flight, now, dt)
		end
	end
end

-- The meter -----------------------------------------------------------------

function AirstrikeController:_say(message: string)
	self._message = message
	self._messageUntil = os.clock() + MESSAGE_SECONDS
end

local function here(): Words
	return WORDS[kindHere()]
end

local function counted(words: string, seconds: number): string
	return (string.gsub(words, "{1}", tostring(math.ceil(seconds))))
end

-- What a commander with the pointer in hand sees: a line of text, how full the
-- meter is, and its colour. Nothing at all while there is nothing to say.
function AirstrikeController:_commanderReading(now: number): (string?, number, Color3)
	local phase = player:GetAttribute(MARK.Phase) or "Ready"
	local ends = player:GetAttribute(MARK.Until)
	local left = if type(ends) == "number" then math.max(0, ends - now) else 0
	local before = self._phase
	local words = here()
	if phase ~= before then
		self._phase = phase
		self._ticks = 0
		if phase == "Inbound" then
			Sfx.Play("Capture")
		elseif before == "Inbound" and phase == "Waiting" then
			local spoiled = left < AirstrikeRules.CooldownSeconds / 2
			self:_say(if spoiled then words.gone else words.fired)
		end
	end
	if os.clock() < self._messageUntil then
		return self._message, 0, HOT
	end
	local inHand = WeaponContract.Equipped(player).kind == "Laser"
		and VehicleContract.IsOnFoot(player)
	if not inHand and phase ~= "Inbound" then
		return nil, 0, RED
	end
	local pointing = self._combatController:IsPointing()
	local onKaiju = pointing and player:GetAttribute(MARK.OnKaiju) == true
	if phase == "Inbound" then
		return if onKaiju then counted(words.coming, left) else "BACK ON THE KAIJU!",
			1 - left / AirstrikeRules.InboundSeconds,
			if onKaiju then HOT else RED
	elseif phase == "Waiting" then
		return counted(words.next, left), 0, RED
	end
	local progress = player:GetAttribute(MARK.Progress)
	local full = if type(progress) == "number" then progress else 0
	local ticks = math.floor(full * 4)
	if ticks > self._ticks then
		Sfx.Play("Click")
	end
	self._ticks = ticks
	return if onKaiju
		then words.calling
		elseif pointing then "POINT IT AT THE KAIJU"
		else "HOLD TO POINT THE LASER",
		full,
		RED
end

-- Somebody is on its back, and how long it has before their bomb is set or goes off.
local function ridden(now: number): (string?, number)
	local kaiju = player.Character
	local blowsAt = kaiju and kaiju:GetAttribute(ClimbRules.Attribute.BlowsAt)
	local setsAt = kaiju and kaiju:GetAttribute(ClimbRules.Attribute.SetsAt)
	if type(blowsAt) == "number" then
		return "BOMB ON YOUR BACK!", math.max(0, blowsAt - now) / ClimbRules.FuseSeconds
	elseif type(setsAt) == "number" and setsAt > now then
		return counted("SHAKE THEM OFF! BOMB IN {1}", setsAt - now),
			(setsAt - now) / ClimbRules.SetSeconds
	end
	return nil, 0
end

-- The kaiju is told as well: it can hide, run, or go for whoever is pointing.
function AirstrikeController:_kaijuReading(now: number): (string?, number, Color3)
	local lit, soonest = false, math.huge
	for _, other in Players:GetPlayers() do
		if other:GetAttribute(MARK.Phase) == "Inbound" then
			local ends = other:GetAttribute(MARK.Until)
			if type(ends) == "number" then
				soonest = math.min(soonest, math.max(0, ends - now))
			end
		elseif other:GetAttribute(MARK.OnKaiju) == true then
			local progress = other:GetAttribute(MARK.Progress)
			lit = lit or (type(progress) == "number" and progress > 0)
		end
	end
	local torpedo, left = self:_nextTorpedo(now)
	if torpedo then
		local late = FIST_SECONDS + LAG_SECONDS
		local early = AirstrikeRules.Bat.Seconds + FIST_SECONDS - LAG_SECONDS
		if left <= early and left >= late then
			return "SMASH IT BACK NOW!", 1 - (left - late) / (early - late), HOT
		end
		return WORDS.Submarine.dodge, 0, RED
	end
	local words, full = ridden(now)
	if words then
		return words, full, RED
	end
	for _, flight in self._flights do
		if flight.kind ~= "Submarine" and next(flight.shots) ~= nil then
			return WORDS[flight.kind].dodge, 0, RED
		end
	end
	if soonest < math.huge then
		if os.clock() - self._warnedAt > AirstrikeRules.InboundSeconds + 1 then
			self._warnedAt = os.clock()
			Sfx.Play("Danger")
		end
		return counted(here().hide, soonest), 1 - soonest / AirstrikeRules.InboundSeconds, HOT
	end
	return if lit then "A LASER IS ON YOU" else nil, 0, RED
end

function AirstrikeController:_updateMeter(now: number)
	local gui, panel = self._gui :: ScreenGui, self._panel :: Frame
	local message: string? = nil
	local full, color = 0, RED
	if player:GetAttribute("RoundActive") == true and not PanelState.IsOpen() then
		if PlayerRole.IsHuman(player) then
			message, full, color = self:_commanderReading(now)
		elseif PlayerRole.IsKaiju(player) then
			message, full, color = self:_kaijuReading(now)
		end
	end
	gui.Enabled = message ~= nil
	if not message then
		return
	end
	local label, bar = self._label :: TextLabel, self._bar :: Bar.Bar
	local sights = self._aimController:GetAimViewportPoint()
	local gap = if HudScale.IsCompact() then 40 else 58
	panel.Position = UDim2.fromOffset(sights.X, sights.Y + gap)
	label.Text = message
	label.TextColor3 = if color == HOT then HOT else TEXT
	bar.Set(full, color, true)
	bar.frame.Visible = full > 0
end

function AirstrikeController:_buildMeter()
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "AirstrikeHud"
	-- The same origin as the sights it hangs under.
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 14
	gui.Enabled = false
	local panel = Instance.new("Frame")
	panel.Name = "StrikeMeter"
	panel.AnchorPoint = Vector2.new(0.5, 0)
	panel.AutomaticSize = Enum.AutomaticSize.XY
	panel.BackgroundTransparency = 1
	panel.Parent = gui
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 6)
	padding.PaddingBottom = UDim.new(0, 7)
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = panel
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 5)
	list.Parent = panel
	local label = Instance.new("TextLabel")
	label.Name = "Message"
	label.AutomaticSize = Enum.AutomaticSize.X
	label.Size = UDim2.fromOffset(0, 22)
	label.BackgroundTransparency = 1
	label.FontFace = Look.Face.Plate
	label.TextSize = 20
	Look.Outline(label, 2.5)
	label.Parent = panel
	local bar = Bar.New(panel, UDim2.new(), UDim2.fromOffset(190, 8))
	bar.frame.LayoutOrder = 2
	HudScale.Attach(panel, 0.8)
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui, self._panel, self._label = gui, panel, label
	self._bar = bar
end

function AirstrikeController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "LocalAirstrikes"
	folder.Parent = workspace
	self._folder = folder
	self:_buildMeter()
	task.spawn(function()
		local records = ReplicatedStorage:WaitForChild(AirstrikeRules.FolderName)
		for _, record in records:GetChildren() do
			self:_add(record)
		end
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
	end)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(owner)
			self:_dropLaser(owner)
		end)
	)
	table.insert(
		self._connections,
		RunService.RenderStepped:Connect(function(dt)
			local now = workspace:GetServerTimeNow()
			self:_prepare()
			self:_updateLasers(now, dt)
			self:_updateFlights(now, dt)
			self:_markTorpedo(now)
			self:_updateMeter(now)
		end)
	)
end

return AirstrikeController
