--!strict

-- Our own flight, after the kaiju has sent us across the city (FlightRules): the stick bends
-- it, and near the kaiju's back a big button grabs hold. Whoever is still in the fight is
-- moved by this device. Whoever has been knocked out is moved by the server, which is told
-- where they lean. With a chance to save ourselves the view turns to the kaiju, so that up
-- on the stick is always towards it. Nothing runs while we are on our feet.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local BodyThrow = require(ReplicatedStorage.Shared.BodyThrow)
local Buttons = require(script.Parent.Parent.Buttons)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local FlightRules = require(ReplicatedStorage.Shared.FlightRules)
local HudPlaces = require(script.Parent.Parent.HudPlaces)
local HudScale = require(script.Parent.Parent.HudScale)
local InputKind = require(script.Parent.Parent.InputKind)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local Look = require(script.Parent.Parent.Look)
local MoonRules = require(ReplicatedStorage.Shared.MoonRules)
local PanelState = require(script.Parent.Parent.PanelState)
local SeatController = require(script.Parent.SeatController)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)
local WalkControls = require(script.Parent.Parent.WalkControls)

type Flight = {
	character: Model,
	middle: BasePart,
	humanoid: Humanoid?,
	parts: { BasePart },
	-- Still in the fight, so this device does the moving.
	isOwn: boolean,
	startedAt: number,
	velocity: Vector3,
	way: Vector3,
	-- Until it hits something for the first time.
	steers: boolean,
	sent: Vector3,
	sentAt: number,
	pressedAt: number,
	-- Which way from the kaiju's back the view is, and where it has got to.
	side: Vector3?,
	eye: Vector3,
	gaze: Vector3,
}

local ATTRIBUTE = FlightRules.Attribute
local KEY = Enum.KeyCode
local STEP_NAME = "OwnFlight"
-- The first push goes on for a few steps, and is not a knock.
local PUSHED_SECONDS = 0.25
local LONGEST_STEP = 1 / 15
-- A press that came to nothing may be made again after this long.
local PRESS_SECONDS = 0.35
-- Behind them and over their head, seen from its back.
local VIEW_OUT, VIEW_UP = 26, 12
-- How far from them towards its back the view looks.
local VIEW_SHARE = 0.3
-- Closer than this they are over it, and the view stays on the side it was.
local VIEW_TURNS = 24
-- Somebody who has flown so often has seen that it can be steered.
local LESSONS = 3
local BUTTON_PLACE = UDim2.fromScale(0.5, 0.68)
-- The button is drawn as any other and then made this much bigger.
local BUTTON_TIMES = 1.7

local player = Players.LocalPlayer

local FlightController = {}
FlightController.__index = FlightController

function FlightController.new(remote: RemoteEvent, climbController: any, kaijuIntelController: any)
	return setmetatable({
		_remote = remote,
		_climb = climbController,
		_intel = kaijuIntelController,
		_flight = nil :: Flight?,
		_pushing = nil :: RBXScriptConnection?,
		_lessons = 0,
		_hint = nil :: Frame?,
		_hintWords = nil :: TextLabel?,
		_caps = {} :: { Buttons.Cap },
		_button = nil :: UiKit.KeyButton?,
	}, FlightController)
end

function FlightController:_build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "FlightPrompt"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets

	local hint = Instance.new("Frame")
	hint.Name = "Steer"
	hint.Size = UDim2.fromOffset(410, 58)
	hint.Visible = false
	hint.Parent = gui
	Look.Dress(hint, "Plate", Look.Color.Bone)
	HudScale.Attach(hint, HudPlaces.FootFloor)
	-- Where the button comes that takes its place, clear of the news at the top.
	HudScale.Bind(hint, function()
		local isCompact = HudScale.IsCompact()
		hint.AnchorPoint = Vector2.new(0.5, if isCompact then 1 else 0.5)
		hint.Position = if isCompact then HudPlaces.Foot else BUTTON_PLACE
	end)
	local words = UiKit.Label(
		hint,
		UDim2.fromOffset(18, 10),
		UDim2.new(1, -36, 0, 38),
		32,
		Look.Color.Ink,
		Look.Face.Plate
	)
	words.Name = "Words"
	for index = 1, 2 do
		local cap = Buttons.CreateCap(hint, 34)
		cap.frame.AnchorPoint = Vector2.new(0, 0.5)
		cap.frame.Position = UDim2.new(0, 16 + (index - 1) * 42, 0.5, 0)
		cap.frame.ZIndex = 2
		table.insert(self._caps, cap)
	end
	self._hint, self._hintWords = hint, words

	local place = Instance.new("Frame")
	place.Name = "Place"
	place.AnchorPoint = Vector2.new(0.5, 0.5)
	place.Position = BUTTON_PLACE
	place.Size = UDim2.fromOffset(240, 58)
	place.BackgroundTransparency = 1
	place.Parent = gui
	HudScale.Attach(place, 0.7)
	local big = Instance.new("Frame")
	big.Name = "Big"
	big.AnchorPoint = Vector2.new(0.5, 0.5)
	big.Position = UDim2.fromScale(0.5, 0.5)
	big.Size = UDim2.fromScale(1, 1)
	big.BackgroundTransparency = 1
	big.Parent = place
	local scale = Instance.new("UIScale")
	scale.Scale = BUTTON_TIMES
	scale.Parent = big
	local function press()
		self:_press()
	end
	local button =
		UiKit.KeyButton(big, "GrabOn", "GRAB ON!", KEY.E, KEY.ButtonX, Look.Color.Yellow, press)
	button.button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.button.Position = UDim2.fromScale(0.5, 0.5)
	button.button.Size = UDim2.fromScale(1, 1)
	-- On the way down and not on the way up: there is no time to lose.
	button.button.MouseButton1Down:Connect(press)
	self._button = button

	gui.Parent = player:WaitForChild("PlayerGui")
	InputKind.Changed:Connect(function()
		self:_mark()
	end)
end

-- Which keys steer, for whatever the player is holding. A thumb is on the stick already.
function FlightController:_mark()
	local flight = self._flight :: Flight?
	local hasChance = flight ~= nil and flight.character:GetAttribute(ATTRIBUTE.Chance) == true
	local device = Buttons.Device()
	local keys = {} :: { Enum.KeyCode }
	if device == "Gamepad" then
		keys = { KEY.Thumbstick1 }
	elseif device == "Keyboard" then
		keys = if hasChance then { KEY.W } else { KEY.A, KEY.D }
	end
	local room = 18
	for index, cap in self._caps do
		local key = keys[index]
		cap.frame.Visible = key ~= nil
		if key then
			cap.Set(key)
			cap.frame.Position = UDim2.new(0, room, 0.5, 0)
			room += cap.frame.Size.X.Offset + 8
		end
	end
	local words = self._hintWords :: TextLabel
	words.Position = UDim2.fromOffset(room, 10)
	words.Size = UDim2.new(1, -room - 18, 0, 38)
end

function FlightController:_teach(flight: Flight)
	local hasChance = flight.character:GetAttribute(ATTRIBUTE.Chance) == true
	local hint = self._hint :: Frame
	self._lessons += 1
	if not hasChance and self._lessons > LESSONS then
		hint.Visible = false
		return
	end
	(self._hintWords :: TextLabel).Text = if hasChance then "STEER TO ITS BACK!" else "STEER!"
	self:_mark()
	hint.Visible = true
	Look.Pop(self._hintWords :: TextLabel, 1.3)
end

-- What this device can do to its own body. The server does the same to the ones it has.
function FlightController:_lean(dt: number)
	local flight = self._flight :: Flight?
	if not flight or not flight.isOwn or not flight.steers then
		return
	end
	local velocity = flight.middle.AssemblyLinearVelocity
	local gravity = MoonRules.GravityAt(flight.middle.Position)
	if flight.humanoid and flight.humanoid.SeatPart then
		-- Out of a wreck: the seat lets go a moment later, and only then does it begin.
		flight.startedAt = os.clock()
	end
	if
		os.clock() - flight.startedAt > PUSHED_SECONDS
		and FlightRules.Struck(flight.velocity, velocity, dt, gravity)
	then
		flight.steers = false
		return
	end
	flight.velocity = velocity
	local spot = if self:_mayGrab(flight) then self._climb:Back() else nil
	local push = FlightRules.Push(
		flight.way,
		flight.middle.Position,
		velocity,
		gravity,
		false,
		if spot then spot.Position else nil
	)
	if push.Magnitude > 0.01 then
		BodyThrow.Lean(flight.parts, push, math.min(dt, LONGEST_STEP))
	end
end

-- Whether the server would let us hold on at all, were we there.
function FlightController:_mayGrab(flight: Flight): boolean
	if player:GetAttribute("RoundActive") ~= true then
		return false
	elseif not flight.isOwn then
		return flight.character:GetAttribute(ATTRIBUTE.Chance) == true
	elseif
		-- Away from a ram of their own doing, or not out of their seat yet.
		flight.character:GetAttribute(LaunchRules.ClearedAttribute) ~= nil
		or (flight.humanoid and flight.humanoid.SeatPart)
	then
		return false
	end
	local kaiju = KaijuLocator.Character()
	local humanoid = kaiju and kaiju:FindFirstChildOfClass("Humanoid")
	local rests = player:GetAttribute(ClimbRules.Attribute.RestsUntil)
	return humanoid ~= nil
		and humanoid.Health > 0
		and not (type(rests) == "number" and Workspace:GetServerTimeNow() < rests)
end

function FlightController:_press()
	local flight = self._flight :: Flight?
	local now = os.clock()
	if not flight or now - flight.pressedAt < PRESS_SECONDS then
		return
	end
	flight.pressedAt = now
	Sfx.Play("Click")
	self._remote:FireServer(FlightRules.Grab)
end

function FlightController:_tell(flight: Flight, now: number)
	local changed = (flight.way - flight.sent).Magnitude > 0.08
	local since = now - flight.sentAt
	if
		(changed and since >= FlightRules.SendSeconds)
		or (since >= FlightRules.RepeatSeconds and flight.way.Magnitude > 0)
	then
		flight.sent, flight.sentAt = flight.way, now
		self._remote:FireServer(flight.way)
	end
end

-- From behind them, looking at the kaiju past them.
function FlightController:_watch(flight: Flight, back: Vector3, dt: number)
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local at = flight.middle.Position
	local offset = (at - back) * Vector3.new(1, 0, 1)
	local before = flight.side
	if not before then
		flight.eye = camera.CFrame.Position
		flight.gaze = camera.CFrame.Position
			+ camera.CFrame.LookVector * (camera.CFrame.Position - at).Magnitude
	end
	local side = before or Vector3.zAxis
	if offset.Magnitude > VIEW_TURNS or not before then
		side = if offset.Magnitude > 1 then offset.Unit else Vector3.zAxis
	end
	flight.side = side
	local wish = side * VIEW_OUT + Vector3.new(0, VIEW_UP, 0)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { flight.character }
	params.IgnoreWater = true
	params.RespectCanCollide = true
	local wall = Workspace:Raycast(at, wish, params)
	if wall then
		wish = wish.Unit * math.max(6, wall.Distance - 2)
	end
	flight.eye = flight.eye:Lerp(at + wish, 1 - math.exp(-7 * dt))
	flight.gaze = flight.gaze:Lerp(at:Lerp(back, VIEW_SHARE), 1 - math.exp(-9 * dt))
	if (flight.gaze - flight.eye).Magnitude > 0.5 then
		camera.CFrame = CFrame.lookAt(flight.eye, flight.gaze)
		camera.Focus = CFrame.new(at)
	end
end

function FlightController:_step(dt: number)
	local flight = self._flight :: Flight?
	if not flight then
		return
	end
	local now = os.clock()
	if
		player.Character ~= flight.character
		or not flight.middle:IsDescendantOf(Workspace)
		or now - flight.startedAt
			> LaunchRules.Longest(LaunchRules.LongestFlight, Workspace.Gravity)
	then
		self:_finish()
		return
	end
	local hasChance = flight.character:GetAttribute(ATTRIBUTE.Chance) == true
	local mayGrab = self:_mayGrab(flight)
	local spot: BasePart? = if mayGrab then self._climb:Back() else nil
	if not flight.isOwn then
		-- The server takes no more steering after the first knock.
		local velocity = flight.middle.AssemblyLinearVelocity
		if
			now - flight.startedAt > PUSHED_SECONDS * 2
			and FlightRules.Struck(flight.velocity, velocity, dt, Workspace.Gravity)
		then
			flight.steers = false
		end
		flight.velocity = velocity
		if not flight.steers and not hasChance then
			self:_finish()
			return
		end
	end
	if hasChance and spot then
		self:_watch(flight, spot.Position, dt)
	end
	local camera = Workspace.CurrentCamera
	local stick = if PanelState.IsOpen() then nil else WalkControls.Stick()
	flight.way = if camera and stick
		then FlightRules.Way(
			stick,
			camera.CFrame.LookVector,
			camera.CFrame.RightVector,
			camera.CFrame.UpVector
		)
		else Vector3.zero
	if not flight.isOwn then
		self:_tell(flight, now)
	end
	local isNear = spot ~= nil
		and (
			if flight.isOwn
				then FlightRules.IsNear(flight.middle.Position, spot.Position, FlightRules.Early)
				else FlightRules.IsWithin(
					flight.middle.Position,
					flight.velocity,
					spot.Position,
					FlightRules.Early
				)
		)
	local button = self._button :: UiKit.KeyButton
	local shows = isNear and now - flight.pressedAt >= PRESS_SECONDS
	if shows and not button.button.Visible then
		button.SetShown(true)
		Look.Pop(button.button, 1.35, 0.18)
	elseif not shows then
		button.SetShown(false)
	end
	if isNear or not flight.steers or (flight.way.Magnitude > 0 and not hasChance) then
		-- They have got the idea, or have something better to read.
		(self._hint :: Frame).Visible = false
	end
end

function FlightController:_begin(character: Model, isOwn: boolean)
	local middle = BodyThrow.Middle(character)
	if not middle then
		return
	end
	self:_finish()
	local flight: Flight = {
		character = character,
		middle = middle,
		humanoid = character:FindFirstChildOfClass("Humanoid"),
		parts = if isOwn then BodyThrow.Parts(character) else {},
		isOwn = isOwn,
		startedAt = os.clock(),
		velocity = middle.AssemblyLinearVelocity,
		way = Vector3.zero,
		steers = true,
		sent = Vector3.zero,
		sentAt = -math.huge,
		pressedAt = -math.huge,
		side = nil,
		eye = Vector3.zero,
		gaze = Vector3.zero,
	}
	self._flight = flight
	if isOwn then
		self._pushing = RunService.PreSimulation:Connect(function(dt)
			self:_lean(dt)
		end)
	end
	-- After the camera, whoever moves it, and after everything that is added to it.
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Camera.Value + 2, function(dt)
		self:_step(dt)
	end)
	self:_teach(flight)
	SeatController.Sync()
end

function FlightController:_finish()
	if not self._flight then
		return
	end
	self._flight = nil
	RunService:UnbindFromRenderStep(STEP_NAME)
	if self._pushing then
		self._pushing:Disconnect()
		self._pushing = nil
	end
	(self._hint :: Frame).Visible = false
	(self._button :: UiKit.KeyButton).SetShown(false)
	SeatController.Sync()
end

function FlightController:_watchCharacter(character: Model)
	character:GetAttributeChangedSignal(LaunchRules.FlungAttribute):Connect(function()
		if typeof(character:GetAttribute(LaunchRules.FlungAttribute)) == "Vector3" then
			self:_begin(character, false)
		else
			self:_finish()
		end
	end)
	character:GetAttributeChangedSignal(LaunchRules.TumbleAttribute):Connect(function()
		if typeof(character:GetAttribute(LaunchRules.TumbleAttribute)) == "Vector3" then
			self:_begin(character, true)
		elseif self._flight and self._flight.isOwn then
			self:_finish()
		end
	end)
	character:GetAttributeChangedSignal(LaunchRules.GoneAttribute):Connect(function()
		self:_finish()
	end)
	-- The chance has gone, but they can still choose where to come down.
	character:GetAttributeChangedSignal(ATTRIBUTE.Chance):Connect(function()
		if self._flight and character:GetAttribute(ATTRIBUTE.Chance) == nil then
			(self._hint :: Frame).Visible = false
		end
	end)
	character:GetAttributeChangedSignal(ATTRIBUTE.Saved):Connect(function()
		self._intel:Saved()
		Sfx.Play("Capture")
	end)
end

function FlightController:Start()
	self:_build()
	player.CharacterAdded:Connect(function(character)
		self:_finish()
		self:_watchCharacter(character)
	end)
	if player.Character then
		self:_watchCharacter(player.Character)
	end
end

return FlightController
