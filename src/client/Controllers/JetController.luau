--!strict

-- Flying a jet (JetContract). It flies here, on its pilot's own device, by JetFlight, and the
-- server is told where it went; the server flies the take-off, and whatever is hurt is hurt
-- there. This reads the stick, hangs the view behind the tail, finds what the missiles can take
-- hold of, and says what JetHud has to show.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local ActionPad = require(script.Parent.Parent.ActionPad)
local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local Config = require(ReplicatedStorage.Shared.Config)
local ControlMode = require(script.Parent.Parent.ControlMode)
local DeepWater = require(script.Parent.Parent.World.DeepWater)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local FloodRules = require(ReplicatedStorage.Shared.FloodRules)
local InputKind = require(script.Parent.Parent.InputKind)
local JetContract = require(ReplicatedStorage.Shared.JetContract)
local JetFlight = require(ReplicatedStorage.Shared.JetFlight)
local JetHud = require(script.Parent.Parent.JetHud)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PanelState = require(script.Parent.Parent.PanelState)
local PilotedVehicle = require(script.Parent.Parent.PilotedVehicle)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WalkControls = require(script.Parent.Parent.WalkControls)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local KEY = Enum.KeyCode
local ACTION = VehicleContract.ControlAction
local ATTRIBUTE = VehicleContract.Attribute
local VIEW_STEP, HUD_STEP = "JetView", "JetSights"
local player = Players.LocalPlayer

-- A stick is gentle round its middle, where aiming is done.
local DEAD_ZONE, CURVE = 0.13, 1.5
-- How far the mouse pushes the stick for each point it moves, and how fast that comes back.
local MOUSE_PUSH, MOUSE_BACK = 1 / 170, 2.6
-- With no buttons for the rudder, some of it comes with the stick: a small push then turns
-- the nose without leaning over.
local OWN_RUDDER = 0.55
-- Getting out by accident costs a whole jet, so the button has to be held.
local OUT_SECONDS = 0.5
-- How far the view is behind and above it, going slowly and flat out, and how it opens up.
local BEHIND, FURTHER, ABOVE = 45, 13, 12.5
local WIDE, WIDER = 70, 15
-- How much of its lean the view takes over, and with effects turned down.
local LEAN, CALM_LEAN = 0.86, 0.56
local FOLLOW = 7.5
-- What the nose points at is this far off.
local NOSE_REACH = 520
-- The gun helps this much: for a thumb, and for a mouse, in degrees.
local THUMB_ASSIST, MOUSE_ASSIST = 4.2, 2
local LOOK_SECONDS = 0.1
-- The server has said by now whether a pair of missiles went.
local ANSWER_SECONDS = 1.2
-- From the middle of a kaiju to its chest, as JetService has it.
local CHEST = Vector3.new(0, 12, 0)
local KAIJU_REACH, YOUNG_REACH = 30, 9
local SKY, DROP = 700, 1000
local WARN_SECONDS = 0.55
-- Turning this far while leaning over is having learned to turn.
local LEARNED_TURN, LEARNED_LEAN = math.rad(110), math.rad(32)

type Goal = {
	-- What the server calls it (JetService:_follow).
	target: string,
	at: () -> Vector3?,
	reach: number,
}

local JetController = {}
JetController.__index = JetController

-- `giveBack` hands the view back to CameraController, and `showShot` draws one round at once
-- (TurretEffectsController), which the server's word of it would do too late.
function JetController.new(
	remote: RemoteEvent,
	giveBack: () -> (),
	showShot: (vehicleId: string, target: Vector3) -> ()
)
	return setmetatable({
		_remote = remote,
		_giveBack = giveBack,
		_showShot = showShot,
		_model = nil :: Model?,
		_id = "",
		_state = nil :: JetFlight.State?,
		_pad = nil :: any,
		_hud = nil :: JetHud.Hud?,
		_connections = {} :: { RBXScriptConnection },
		_sequence = 0,
		_sendClock = 0,
		_shotAt = -math.huge,
		_missileAt = -math.huge,
		-- What the count of its salvos was when the last was asked for, until it is answered.
		_salvos = nil :: number?,
		_outSince = nil :: number?,
		_knocks = 0,
		_mouse = Vector2.zero,
		_rotation = nil :: CFrame?,
		_pace = 0,
		-- While somebody else flies it: where it was, and how fast that makes it.
		_seenAt = nil :: Vector3?,
		_seenPace = JetFlight.Cruise,
		_params = nil :: RaycastParams?,
		_goal = nil :: Goal?,
		_goalAt = nil :: Vector3?,
		_goalWay = Vector3.zero,
		_lock = JetContract.NoLock(),
		_isLocked = false,
		_lookClock = 0,
		_warned = "",
		_warnClock = 0,
		_turned = 0,
		_heading = nil :: number?,
	}, JetController)
end

local function findJet(id: string): Model?
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if vehicle:IsA("Model") and vehicle:GetAttribute(ATTRIBUTE.Id) == id then
			return vehicle
		end
	end
	return nil
end

local function isCalm(): boolean
	return player:GetAttribute("ReducedEffects") == true
end

-- The stick ---------------------------------------------------------------------------

local function eased(value: Vector2): Vector2
	local size = value.Magnitude
	if size < DEAD_ZONE then
		return Vector2.zero
	end
	return value / size * math.min(1, (size - DEAD_ZONE) / (0.96 - DEAD_ZONE)) ^ CURVE
end

-- The mouse pushes a stick that springs back, so a flick is a short turn and a long pull a
-- long one.
function JetController:_pushMouse(dt: number)
	local isMouse = InputKind.Get() == Enum.PreferredInput.KeyboardAndMouse
	if not isMouse or GuiService.MenuIsOpen or PanelState.TakesInput() then
		self._mouse = Vector2.zero
		return
	end
	local pushed = self._mouse + UserInputService:GetMouseDelta() * MOUSE_PUSH
	self._mouse = (if pushed.Magnitude > 1 then pushed.Unit else pushed)
		* math.exp(-dt * MOUSE_BACK)
end

function JetController:_read(dt: number): JetFlight.Input
	self:_pushMouse(dt)
	local pad = self._pad
	if not pad then
		return { pitch = 0, roll = 0, yaw = 0, throttle = 0 }
	end
	local isGamepad = InputKind.Get() == Enum.PreferredInput.Gamepad
	local pushed: Vector2? = if isGamepad then pad:Value("drive") else WalkControls.Stick()
	local stick = if pushed and not PanelState.TakesInput() then eased(pushed) else Vector2.zero
	-- Back is up, as in a real one.
	local pitch = if player:GetAttribute(JetContract.FlipAttribute) == true
		then stick.Y
		else -stick.Y
	local function down(id: string): number
		return if pad:IsDown(id) then 1 else 0
	end
	-- A mouse looks where it is pushed, here as on foot.
	local roll = math.clamp(stick.X + self._mouse.X, -1, 1)
	return {
		pitch = math.clamp(pitch - self._mouse.Y, -1, 1),
		roll = roll,
		yaw = down("right") - down("left") + (if isGamepad then 0 else roll * OWN_RUDDER),
		throttle = down("boost") - down("brake"),
	}
end

-- What is under it --------------------------------------------------------------------

-- The top of whatever stands here: ground, a roof, the sea, or the glass over a city.
function JetController:_floor(x: number, z: number, from: Vector3): number
	local params = self._params
	local hit = if params
		then Workspace:Raycast(Vector3.new(x, SKY, z), Vector3.new(0, -DROP, 0), params)
		else nil
	local region = WorldPlan.RegionAt(x)
	-- What has not arrived on this device yet is still in the way.
	local top = if hit then hit.Position.Y else WorldPlan.BaseHeight(x, z)
	if not WorldPlan.HasDomes(region) then
		return math.max(top, WorldPlan.SeaLevel)
	end
	for _, city in WorldPlan.CitiesOf(region.id) do
		-- Under it, and where the kaiju has been through it, it is in nobody's way.
		local gone = DeepWater.BrokenGlass(city.cityId)
		top = math.max(top, FloodRules.RoofAt(WorldPlan.DomeOf(city), from, x, z, gone) or top)
	end
	return top
end

-- In and out --------------------------------------------------------------------------

function JetController:_openPad()
	local color = ActionPad.Color
	self._pad = ActionPad.Open(
		"Jet",
		ActionPad.Priority.Seat,
		{
			{
				id = "fire",
				label = "GUN",
				keys = { KEY.MouseLeftButton, KEY.F },
				pad = { KEY.ButtonA },
				color = color.Fire,
			},
			{
				id = "missile",
				label = "MISSILES",
				keys = { KEY.MouseRightButton, KEY.R },
				pad = { KEY.ButtonX },
				color = color.Power,
				pressed = function()
					self:_fireMissiles()
				end,
			},
			{
				id = "boost",
				label = "BOOST",
				keys = { KEY.LeftShift },
				pad = { KEY.ButtonR2 },
				color = color.Move,
			},
			{
				id = "brake",
				label = "BRAKE",
				keys = { KEY.LeftControl, KEY.C },
				pad = { KEY.ButtonL2 },
				color = color.Move,
			},
			{ id = "left", label = "NOSE LEFT", keys = { KEY.Z }, pad = { KEY.ButtonL1 } },
			{ id = "right", label = "NOSE RIGHT", keys = { KEY.X }, pad = { KEY.ButtonR1 } },
			{
				id = "exit",
				label = "HOLD: JUMP OUT",
				keys = { KEY.E },
				pad = { KEY.ButtonB },
				color = color.Exit,
				pressed = function()
					self._outSince = os.clock()
				end,
				released = function()
					self._outSince = nil
				end,
			},
			{ id = "drive", label = "FLY", kind = "Stick", pad = { KEY.Thumbstick1 } },
		} :: { ActionPad.Action }
	)
end

function JetController:_begin(model: Model, id: string)
	self._model = model
	self._id = id
	self._state = nil
	self._sequence = 0
	self._sendClock = 0
	self._shotAt = -math.huge
	self._missileAt = -math.huge
	self._salvos = nil
	self._outSince = nil
	self._mouse = Vector2.zero
	self._rotation = nil
	self._pace = 0
	self._seenAt = nil
	self._seenPace = JetFlight.Cruise
	self._goal = nil
	self._lock = JetContract.NoLock()
	self._isLocked = false
	self._warned = ""
	self._knocks = tonumber(model:GetAttribute(JetContract.KnockAttribute)) or 0
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = {
		Workspace.Terrain,
		Workspace:FindFirstChild(Config.Prototype.WorldName) :: Instance,
	}
	params.IgnoreWater = true
	self._params = params
	self:_openPad()
	self._hud = JetHud.New()
	RunService:BindToRenderStep(VIEW_STEP, Enum.RenderPriority.Camera.Value + 2, function(dt)
		self:_follow(dt)
	end)
	RunService:BindToRenderStep(HUD_STEP, Enum.RenderPriority.Camera.Value + 6, function(dt)
		self:_draw(dt)
	end)
end

function JetController:_end()
	if not self._model then
		return
	end
	RunService:UnbindFromRenderStep(VIEW_STEP)
	RunService:UnbindFromRenderStep(HUD_STEP)
	if self._state then
		PilotedVehicle.End()
	end
	self._model = nil
	self._state = nil
	self._id = ""
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
	if self._hud then
		self._hud.Destroy()
		self._hud = nil
	end
	self._giveBack()
end

-- It has taken off, and is this player's from here on.
function JetController:_takeOver(model: Model)
	local frame = model:GetPivot()
	local state = JetFlight.Begin(frame, math.clamp(self._seenPace, 96, JetFlight.Cruise))
	self._state = state
	local world: JetFlight.World = {
		floor = function(x, z)
			return self:_floor(x, z, state.frame.Position)
		end,
		ceiling = JetContract.Ceilings[WorldPlan.RegionAt(frame.Position.X).id],
		keep = WorldPlan.KeepInside,
	}
	PilotedVehicle.BeginFlight(model, {
		Step = function(dt)
			JetFlight.Step(state, self:_read(dt), world, dt)
			return state.frame
		end,
		Frame = function()
			return state.frame
		end,
		Pace = function()
			return math.clamp(state.speed / JetFlight.Top, 0, 1)
		end,
		PutAt = function(place)
			state.frame = place
		end,
	})
end

function JetController:_refresh()
	local id = player:GetAttribute(VehicleContract.PlayerAttribute)
	if
		not ControlMode.IsInJet()
		or type(id) ~= "string"
		or not PlayerRole.IsHuman(player)
		or player:GetAttribute("RoundActive") ~= true
	then
		self:_end()
		return
	end
	local model = self._model
	if self._id == id and model and model.Parent then
		return
	end
	self:_end()
	model = findJet(id)
	if model and model.PrimaryPart then
		self:_begin(model, id)
	end
end

-- Told to the server ------------------------------------------------------------------

function JetController:_send(action: string, more: { [string]: any }?)
	local state = self._state
	if not state then
		return
	end
	self._sequence += 1
	local payload: { [string]: any } = more or {}
	payload.action = action
	payload.vehicleId = self._id
	payload.sequence = self._sequence
	payload.pose = state.frame
	self._remote:FireServer(payload)
end

-- Where the gun points: along the nose, or at what it would hit with a little help.
function JetController:_gunWay(state: JetFlight.State): Vector3
	local look = state.frame.LookVector
	local lead = self:_leadPoint(state)
	if not lead then
		return look
	end
	local way = (lead - state.frame.Position).Unit
	local assist = if InputKind.Get() == Enum.PreferredInput.KeyboardAndMouse
		then MOUSE_ASSIST
		else THUMB_ASSIST
	return if look:Dot(way) > math.cos(math.rad(assist)) then way else look
end

function JetController:_leadPoint(state: JetFlight.State): Vector3?
	local goal = self._goalAt
	return if self._goal and goal
		then JetContract.Lead(state.frame.Position, state.speed, goal, self._goalWay)
		else nil
end

function JetController:_fire(state: JetFlight.State, now: number)
	local gun = JetContract.Gun
	if now - self._shotAt < gun.seconds then
		return
	end
	self._shotAt = now
	local way = self:_gunWay(state)
	self:_send(ACTION.Fire, { aimDirection = way })
	self._showShot(self._id, state.frame.Position + way * (gun.speed + state.speed) * gun.life)
end

function JetController:_salvoCount(): number
	local model = self._model
	return tonumber(if model then model:GetAttribute(JetContract.SalvoAttribute) else nil) or 0
end

-- The server saw it otherwise and nothing went: then there is nothing to wait for.
function JetController:_checkSalvo()
	local before = self._salvos
	if not before then
		return
	elseif self:_salvoCount() ~= before then
		self._salvos = nil
	elseif os.clock() - self._missileAt > ANSWER_SECONDS then
		self._salvos = nil
		self._missileAt = -math.huge
	end
end

function JetController:_missileWait(): number
	return math.max(0, JetContract.Missile.seconds - (os.clock() - self._missileAt))
end

function JetController:_fireMissiles()
	local goal = self._goal
	if not self._state or self:_missileWait() > 0 then
		return
	elseif not goal or not self._isLocked then
		Sfx.Play("Click")
		return
	end
	self._missileAt = os.clock()
	self._salvos = self:_salvoCount()
	self:_send(ACTION.Missile, { target = goal.target })
	if player:GetAttribute(JetContract.LessonAttribute) ~= nil then
		player:SetAttribute(JetContract.LessonAttribute, "Fight")
	end
end

-- Whoever has come round while leaning over knows how it is done.
function JetController:_learn(state: JetFlight.State)
	if player:GetAttribute(JetContract.LessonAttribute) ~= nil then
		return
	end
	local look = state.frame.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local before = self._heading
	self._heading = heading
	if before and math.abs(JetFlight.Bank(state.frame)) > LEARNED_LEAN and not state.isLeaving then
		self._turned += math.abs((heading - before + math.pi) % (math.pi * 2) - math.pi)
		if self._turned > LEARNED_TURN then
			player:SetAttribute(JetContract.LessonAttribute, "Lock")
		end
	end
end

-- What there is to shoot at -----------------------------------------------------------

local function goals(): { Goal }
	local found = {} :: { Goal }
	local kaiju = KaijuLocator.Character()
	local humanoid = if kaiju then kaiju:FindFirstChildOfClass("Humanoid") else nil
	local root = if kaiju then kaiju:FindFirstChild("HumanoidRootPart") else nil
	if humanoid and humanoid.Health > 0 and root and root:IsA("BasePart") then
		table.insert(found, {
			target = PlayerRole.Kaiju,
			at = function()
				return if root.Parent then root.Position + CHEST else nil
			end,
			reach = KAIJU_REACH,
		})
	end
	for _, young in CollectionService:GetTagged(BroodContract.Tag) do
		local id = young:GetAttribute(EnemyContract.Attribute.Id)
		local health = young:GetAttribute(EnemyContract.Attribute.Health)
		if
			young:IsA("Model")
			and type(id) == "string"
			and type(health) == "number"
			and health > 0
		then
			table.insert(found, {
				target = id,
				at = function()
					return if young.Parent then young:GetPivot().Position else nil
				end,
				reach = YOUNG_REACH,
			})
		end
	end
	return found
end

function JetController:_canSee(from: Vector3, to: Vector3): boolean
	local params = self._params
	local way = to - from
	local hit = if params then Workspace:Raycast(from, way, params) else nil
	-- What stands at its feet hides nothing worth asking about.
	return hit == nil or hit.Distance > way.Magnitude * 0.93
end

-- Whatever is nearest the nose, and rather the one it already has.
function JetController:_look(state: JetFlight.State, dt: number)
	local best: Goal? = nil
	local bestScore = 0
	for _, goal in goals() do
		local at = goal.at()
		local aim = if at then JetContract.Aim(state.frame, at) else nil
		if at and aim then
			local score = aim + (if goal.target == self._lock.target then 0.3 else 0.01)
			if score > bestScore and self:_canSee(state.frame.Position, at) then
				best, bestScore = goal, score
			end
		end
	end
	local before = self._isLocked
	local isLocked = JetContract.Track(self._lock, if best then best.target else nil, dt)
	self._isLocked = isLocked
	if self._lock.target == nil then
		self._goal = nil
	elseif best and best.target == self._lock.target then
		if not self._goal or self._goal.target ~= best.target then
			self._goalAt, self._goalWay = best.at(), Vector3.zero
		end
		self._goal = best
	end
	if isLocked and not before then
		Sfx.Play("LockOn")
	end
end

-- Every frame -------------------------------------------------------------------------

-- Where what it has in its sights is, and which way it goes.
function JetController:_trail(dt: number)
	local goal = self._goal
	local at = if goal then goal.at() else nil
	if not at then
		self._goal = nil
		self._goalAt = nil
		return
	end
	local before = self._goalAt
	if before then
		local way = (at - before) / dt
		-- Faster than that it has been put somewhere else.
		if way.Magnitude < 260 then
			self._goalWay = self._goalWay:Lerp(way, 1 - math.exp(-dt * 6))
		end
	end
	self._goalAt = at
end

function JetController:_update(dt: number)
	self:_refresh()
	local model = self._model
	if not model or dt <= 0 then
		return
	end
	local state = self._state
	if not state then
		local at = model:GetPivot().Position
		local before = self._seenAt
		self._seenAt = at
		if before then
			local pace = math.min((at - before).Magnitude / dt, JetFlight.Top)
			self._seenPace += (pace - self._seenPace) * (1 - math.exp(-dt * 6))
		end
		if model:GetAttribute(ATTRIBUTE.State) == VehicleContract.State.PlayerControlled then
			self:_takeOver(model)
		end
		return
	end
	local knocks = tonumber(model:GetAttribute(JetContract.KnockAttribute)) or 0
	if knocks > self._knocks then
		JetFlight.Knock(state)
		CameraShake.Add(0.6)
	end
	self._knocks = knocks
	self:_checkSalvo()
	self:_learn(state)
	self:_trail(dt)
	self._lookClock += dt
	if self._lookClock >= LOOK_SECONDS then
		self:_look(state, self._lookClock)
		self._lookClock = 0
	end
	local now = os.clock()
	local pad = self._pad
	if pad then
		if pad:IsDown("fire") then
			self:_fire(state, now)
		end
		pad:SetWait("missile", self:_missileWait())
		pad:SetLevel("boost", state.boost)
		local since = self._outSince
		if since and now - since >= OUT_SECONDS then
			self._outSince = nil
			self:_send(ACTION.Exit)
			return
		end
	end
	self._sendClock += dt
	local every = Config.Factories.VehicleControlSendIntervalSeconds
	if self._sendClock >= every then
		self._sendClock %= every
		self:_send(ACTION.Input)
	end
end

-- The view: behind the tail, leaning with it, and a moment late, so that its nose is seen to
-- go where it turns.
function JetController:_follow(dt: number)
	local model, camera = self._model, Workspace.CurrentCamera
	if not model or not camera then
		return
	end
	local frame = model:GetPivot()
	local state = self._state
	local speed = if state then state.speed else self._seenPace
	local fast =
		math.clamp((speed - JetFlight.Cruise) / (JetFlight.Top - JetFlight.Cruise), -0.6, 1)
	self._pace += (fast - self._pace) * (1 - math.exp(-dt * 2.6))
	local lean = if isCalm() then CALM_LEAN else LEAN
	local up = Vector3.yAxis * (1 - lean) + frame.UpVector * lean
	local wanted = CFrame.lookAlong(Vector3.zero, frame.LookVector, up)
	local before = self._rotation or camera.CFrame.Rotation
	local rotation = before:Lerp(wanted, 1 - math.exp(-dt * FOLLOW)):Orthonormalize()
	self._rotation = rotation
	local offset = rotation.UpVector * ABOVE
		- rotation.LookVector * (BEHIND + FURTHER * math.max(0, self._pace))
	local params = self._params
	local wall = if params then Workspace:Raycast(frame.Position, offset, params) else nil
	if wall then
		offset = offset.Unit * math.max(6, wall.Distance - 3)
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = rotation + frame.Position + offset
	camera.Focus = frame
	camera.FieldOfView = WIDE + (if isCalm() then 0 else WIDER * self._pace)
end

function JetController:_warning(state: JetFlight.State?): (string?, boolean)
	if not state then
		return "TAKING OFF", true
	elseif state.stalled then
		return "TOO SLOW! NOSE DOWN", false
	elseif state.isLeaving then
		return "EDGE OF THE MAP", true
	elseif state.isHelped then
		return "PULL UP!", false
	end
	return nil, false
end

function JetController:_draw(dt: number)
	local hud, model, camera = self._hud, self._model, Workspace.CurrentCamera
	if not hud or not model or not camera then
		return
	end
	local state = self._state
	local frame = model:GetPivot()
	local function onScreen(at: Vector3): Vector2?
		local place, isThere = camera:WorldToViewportPoint(at)
		return if isThere then Vector2.new(place.X, place.Y) else nil
	end
	local isShown = not PanelState.IsOpen()
		and not PanelState.IsDown()
		and player:GetAttribute(PanelState.Scene) ~= true
	local warning, isNews = self:_warning(state)
	-- It goes on saying so for as long as it is true.
	self._warnClock += dt
	if warning and not isNews and isShown then
		if warning ~= self._warned or self._warnClock >= WARN_SECONDS then
			self._warnClock = 0
			Sfx.Play("MineBeep")
		end
	end
	self._warned = warning or ""
	local lock: { at: Vector2, extent: number, share: number, isReady: boolean }? = nil
	local goal, goalAt = self._goal, self._goalAt
	if state and goal and goalAt then
		local at = onScreen(goalAt)
		if at then
			local focal = camera.ViewportSize.Y / 2 / math.tan(math.rad(camera.FieldOfView) / 2)
			local distance = math.max(1, (goalAt - camera.CFrame.Position).Magnitude)
			lock = {
				at = at,
				extent = goal.reach * focal / distance,
				share = self._lock.held / JetContract.Missile.holdSeconds,
				isReady = self._isLocked,
			}
		end
	end
	local lead = if state then self:_leadPoint(state) else nil
	hud.Draw({
		isShown = isShown,
		nose = if state then onScreen(frame.Position + frame.LookVector * NOSE_REACH) else nil,
		lead = if lead then onScreen(lead) else nil,
		stick = if InputKind.Get() == Enum.PreferredInput.KeyboardAndMouse
			then self._mouse
			else nil,
		lock = lock,
		wait = self:_missileWait(),
		speed = if state then state.speed else self._seenPace,
		boost = if state then state.boost else 1,
		isDry = state ~= nil and state.isDry,
		warning = warning,
		isCalm = isNews,
	})
end

function JetController:Start()
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			self:_update(dt)
		end)
	)
	for _, attribute in { VehicleContract.PlayerAttribute, "RoundActive" } do
		table.insert(
			self._connections,
			player:GetAttributeChangedSignal(attribute):Connect(function()
				self:_refresh()
			end)
		)
	end
end

function JetController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	self:_end()
end

return JetController
