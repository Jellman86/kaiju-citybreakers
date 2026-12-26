--!strict

-- Draws what a laser pointer does: the red line itself, the meter that fills while
-- it is held on the kaiju, and the bombers that come. Everything is worked out from
-- attributes the server sets, so all of it happens at the same moment for everybody.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local HeldWeapon = require(script.Parent.Parent.Effects.HeldWeapon)
local Bar = require(script.Parent.Parent.Bar)
local HudScale = require(script.Parent.Parent.HudScale)
local Look = require(script.Parent.Parent.Look)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local PropPieces = require(ReplicatedStorage.Shared.World.PropPieces)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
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
-- How long a row of bombs can be heard falling.
local WHISTLE_SECONDS = 1.4

type Laser = {
	from: Attachment,
	to: Attachment,
	core: Beam,
	haze: Beam,
	dot: BasePart,
	glow: PointLight,
	point: Vector3,
}
type Plane = { model: Model, body: MeshPart, lit: MeshPart }
type Bomb = { part: BasePart, ring: BasePart, start: Vector3, lands: Vector3, at: number }
type Flight = {
	record: Instance,
	planes: { Plane },
	bombs: { Bomb },
	dropped: boolean,
	point: Vector3,
	sound: Sfx.LoopHandle?,
}

local player = Players.LocalPlayer

local AirstrikeController = {}
AirstrikeController.__index = AirstrikeController

function AirstrikeController.new(aimController: any, combatController: any)
	return setmetatable({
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

-- The bombers ---------------------------------------------------------------

local function vaporTrail(body: MeshPart)
	for _, side in { -1, 1 } do
		local inner = Instance.new("Attachment")
		inner.Position = Vector3.new(side * body.Size.X * 0.4, 0, 0)
		local outer = Instance.new("Attachment")
		outer.Position = inner.Position + Vector3.new(side * 1.6, 0, 0)
		inner.Parent = body
		outer.Parent = body
		local trail = Instance.new("Trail")
		trail.Attachment0 = inner
		trail.Attachment1 = outer
		trail.Lifetime = 1.3
		trail.FaceCamera = true
		trail.LightInfluence = 0.6
		trail.Color = ColorSequence.new(rgb(240, 246, 252))
		trail.Transparency = NumberSequence.new(0.35, 1)
		trail.Parent = body
	end
end

function AirstrikeController:_add(record: Instance)
	local folder = self._folder
	local point = record:GetAttribute(ATTRIBUTE.Point)
	if not folder or self._flights[record] or typeof(point) ~= "Vector3" then
		return
	end
	local flight: Flight = {
		record = record,
		planes = {},
		bombs = {},
		dropped = false,
		point = point,
		sound = Sfx.Loop("Bombers", point),
	}
	for index = 1, AirstrikeRules.Planes do
		local model = Instance.new("Model")
		model.Name = `Bomber{index}`
		-- Under water they are great metal rays. On the moon they leave no trail: there
		-- is no air for one to hang in.
		local isMoon = WorldPlan.IsMoon(point.X)
		local kind = if WorldPlan.IsDeep(point.X)
			then "SeaManta"
			elseif isMoon then "MoonBomber"
			else "Bomber"
		local body, lit = PropPieces.PlaceLit(kind, CFrame.new(point), model, RED)
		if not isMoon then
			vaporTrail(body)
		end
		model.Parent = folder
		flight.planes[index] = { model = model, body = body, lit = lit }
	end
	self._flights[record] = flight
end

function AirstrikeController:_remove(record: Instance)
	local flight = self._flights[record]
	if not flight then
		return
	end
	self._flights[record] = nil
	for _, plane in flight.planes do
		plane.model:Destroy()
	end
	for _, bomb in flight.bombs do
		bomb.part:Destroy()
		bomb.ring:Destroy()
	end
	if flight.sound then
		flight.sound:Stop()
	end
end

function AirstrikeController:_dropBombs(flight: Flight, heading: Vector3, landsAt: number)
	flight.dropped = true
	for index = 1, AirstrikeRules.Bombs do
		local lands = flight.record:GetAttribute(`{ATTRIBUTE.BombPrefix}{index}`)
		if typeof(lands) ~= "Vector3" then
			continue
		end
		local _, delay = AirstrikeRules.Bomb(index, heading)
		local plane = (index - 1) % AirstrikeRules.Planes + 1
		local part = PropPieces.Place("Bomb", CFrame.new(lands), self._folder, 1.5)
		local ring = scenery(
			"BombMark",
			Vector3.new(0.4, AirstrikeRules.Radius * 2, AirstrikeRules.Radius * 2),
			RED
		)
		ring.Shape = Enum.PartType.Cylinder
		ring.Transparency = 0.8
		ring.CFrame = CFrame.new(lands + Vector3.new(0, 0.4, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		ring.Parent = self._folder
		-- One whistle for each row of bombs, over as the row lands.
		if index % AirstrikeRules.Planes == 1 then
			local wait = landsAt + delay - WHISTLE_SECONDS - workspace:GetServerTimeNow()
			task.delay(math.max(0, wait), Sfx.Play, "BombFall", lands)
		end
		table.insert(flight.bombs, {
			part = part,
			ring = ring,
			start = AirstrikeRules.Plane(
				plane,
				flight.point,
				heading,
				delay - AirstrikeRules.FallSeconds
			),
			lands = lands,
			at = landsAt + delay,
		})
	end
end

local function flyBomb(bomb: Bomb, now: number)
	local u = math.clamp(1 - (bomb.at - now) / AirstrikeRules.FallSeconds, 0, 1)
	-- It keeps the speed of the plane along the ground and falls faster and faster.
	local across = bomb.lands - bomb.start
	local position = bomb.start + Vector3.new(across.X * u, across.Y * u * u, across.Z * u)
	local along = Vector3.new(across.X, across.Y * 2 * u - 1, across.Z)
	bomb.part:PivotTo(CFrame.lookAlong(position, along))
	bomb.part.LocalTransparencyModifier = if u <= 0 then 1 else 0
	bomb.ring.Transparency = 0.86 - 0.34 * u
end

function AirstrikeController:_updateFlights(now: number, dt: number)
	for record, flight in self._flights do
		local point = record:GetAttribute(ATTRIBUTE.Point)
		local heading = record:GetAttribute(ATTRIBUTE.Heading)
		local landsAt = record:GetAttribute(ATTRIBUTE.LandsAt)
		if
			typeof(point) ~= "Vector3"
			or typeof(heading) ~= "Vector3"
			or type(landsAt) ~= "number"
		then
			continue
		end
		local state = record:GetAttribute(ATTRIBUTE.State)
		local seconds = now - landsAt
		flight.point = flight.point:Lerp(point, math.min(1, dt * 5))
		-- The bombs come from where the planes were, so settle that first.
		if state == STATE.Dropped and not flight.dropped then
			self:_dropBombs(flight, heading, landsAt)
		end
		-- Sent away, they pull up and bank off to one side.
		local turned = if state == STATE.Spoiled
			then math.clamp(seconds + AirstrikeRules.FallSeconds + 1, 0, 6)
			else math.clamp(seconds - 1.5, 0, 6)
		for index, plane in flight.planes do
			local place = AirstrikeRules.Plane(index, flight.point, heading, seconds)
				+ Vector3.new(0, turned * turned * 9, 0)
				+ heading:Cross(Vector3.yAxis) * turned * turned * 14
			local sway = math.sin(now * 1.7 + index * 2) * 0.03
			local frame = CFrame.lookAlong(place, heading)
				* CFrame.Angles(math.min(turned * 0.09, 0.4), 0, sway - math.min(turned * 0.2, 0.7))
			plane.body:PivotTo(frame)
			plane.lit:PivotTo(frame)
			if index == 2 and flight.sound then
				flight.sound:MoveTo(place)
			end
		end
		for index = #flight.bombs, 1, -1 do
			local bomb = flight.bombs[index]
			if now >= bomb.at then
				table.remove(flight.bombs, index)
				bomb.part:Destroy()
				bomb.ring:Destroy()
				CombatVisuals.Explosion(
					bomb.lands + Vector3.new(0, 5, 0),
					AirstrikeRules.Radius * 1.5
				)
			else
				flyBomb(bomb, now)
			end
		end
	end
end

-- The meter -----------------------------------------------------------------

function AirstrikeController:_say(message: string)
	self._message = message
	self._messageUntil = os.clock() + MESSAGE_SECONDS
end

-- What a commander with the pointer in hand sees: a line of text, how full the
-- meter is, and its colour. Nothing at all while there is nothing to say.
function AirstrikeController:_commanderReading(now: number): (string?, number, Color3)
	local phase = player:GetAttribute(MARK.Phase) or "Ready"
	local ends = player:GetAttribute(MARK.Until)
	local left = if type(ends) == "number" then math.max(0, ends - now) else 0
	local before = self._phase
	if phase ~= before then
		self._phase = phase
		self._ticks = 0
		if phase == "Inbound" then
			Sfx.Play("Capture")
		elseif before == "Inbound" and phase == "Waiting" then
			local spoiled = left < AirstrikeRules.CooldownSeconds / 2
			self:_say(if spoiled then "LASER SLIPPED. BOMBERS GONE" else "BOMBS AWAY!")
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
		return if onKaiju
			then `BOMBERS IN {math.ceil(left)}s. HOLD IT THERE`
			else "BACK ON THE KAIJU!",
			1 - left / AirstrikeRules.InboundSeconds,
			if onKaiju then HOT else RED
	elseif phase == "Waiting" then
		return `NEXT BOMBERS IN {math.ceil(left)}s`, 0, RED
	end
	local progress = player:GetAttribute(MARK.Progress)
	local full = if type(progress) == "number" then progress else 0
	local ticks = math.floor(full * 4)
	if ticks > self._ticks then
		Sfx.Play("Click")
	end
	self._ticks = ticks
	return if onKaiju
		then "CALLING BOMBERS"
		elseif pointing then "POINT IT AT THE KAIJU"
		else "HOLD TO POINT THE LASER",
		full,
		RED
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
	for _, flight in self._flights do
		if #flight.bombs > 0 then
			return "BOMBS! KEEP MOVING", 0, RED
		end
	end
	if soonest < math.huge then
		if os.clock() - self._warnedAt > AirstrikeRules.InboundSeconds + 1 then
			self._warnedAt = os.clock()
			Sfx.Play("Alarm")
		end
		return `BOMBERS IN {math.ceil(soonest)}s. HIDE FROM THE LASER`,
			1 - soonest / AirstrikeRules.InboundSeconds,
			HOT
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
			self:_updateLasers(now, dt)
			self:_updateFlights(now, dt)
			self:_updateMeter(now)
		end)
	)
end

return AirstrikeController
