--!strict

-- What a commander sees while they are out of the fight: how long is left, their city
-- from above, and which city to come back in, so the wait is spent deciding.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Bar = require(script.Parent.Parent.Bar)
local BodyThrow = require(ReplicatedStorage.Shared.BodyThrow)
local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local HudScale = require(script.Parent.Parent.HudScale)
local LaunchController = require(script.Parent.LaunchController)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local Look = require(script.Parent.Parent.Look)
local PanelState = require(script.Parent.Parent.PanelState)
local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)

local player = Players.LocalPlayer

local C, Face = Look.Color, Look.Face
-- On the spot where it happened for a moment, then up over the city.
local LINGER_SECONDS = 1.8
-- Somebody sent flying is followed all the way, from this far off.
local CHASE_DISTANCE = 30
-- From the first that has a clear view: how much of that distance, and how high.
local CHASE_SLOPES = {
	{ out = 1, up = 11 },
	{ out = 0.7, up = 26 },
	{ out = 0.25, up = 40 },
}
local CHASE_NEAREST = 7
-- Longer than anybody flies, which on the moon is a good while.
local CHASE_GRACE = 0.5
-- As far as this, and that is the news rather than being out of the fight. Provisional.
local FAR_FLIGHT = 60
local ORBIT_RADIUS = 190
local ORBIT_HEIGHT = 120
local CARD_WIDTH = 470
local CARD_HEIGHT = 186
local CARD_HEIGHT_WITH_CHOICE = 248
local TIPS = {
	"Your guns and tanks fight on without you.",
	"A vehicle takes the hits for you. Get in one at your factory.",
	"Kaiju close in fast. Shoot from far away, or from a rooftop.",
	"Hit the yellow spots for much more damage.",
	"Beating you makes the kaiju stronger. Take cover when you are hurt.",
}

local DownedController = {}
DownedController.__index = DownedController

function DownedController.new(roundController: any, cityAction: RemoteEvent)
	return setmetatable({
		_roundController = roundController,
		_cityAction = cityAction,
		_card = nil :: Frame?,
		_title = nil :: TextLabel?,
		_choice = nil :: UiKit.KeyButton?,
		_next = "",
		_gui = nil :: ScreenGui?,
		_count = nil :: TextLabel?,
		_tip = nil :: TextLabel?,
		_bar = nil :: Bar.Bar?,
		_startedAt = 0,
		_length = 1,
		_angle = 0,
		_orbiting = false,
		_chase = nil :: Vector3?,
		_gaze = Vector3.zero,
		_tipIndex = 0,
		_shownSecond = -1,
		_connections = {} :: { RBXScriptConnection },
	}, DownedController)
end

local function label(
	parent: Instance,
	size: number,
	color: Color3,
	face: Font,
	y: number,
	height: number
)
	return UiKit.Label(
		parent,
		UDim2.fromOffset(24, y),
		UDim2.new(1, -48, 0, height),
		size,
		color,
		face
	)
end

function DownedController:_build()
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "DownedHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 18
	gui.Enabled = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 1)
	card.Position = UDim2.new(0.5, 0, 1, -28)
	card.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	card.Parent = gui
	Look.Dress(card, "Ink")
	HudScale.Attach(card, 0.75)
	self._card = card
	self._title = label(card, 24, C.Red, Face.Shout, 14, 28)
	self._title.TextWrapped = false
	self._count = label(card, 58, C.Bone, Face.Shout, 40, 60)
	local tip = label(card, 18, C.Ash, Face.Body, 122, 46)
	self._tip = tip
	self._bar = Bar.New(card, UDim2.fromOffset(28, 106), UDim2.new(1, -56, 0, 10))
	local choice = UiKit.KeyButton(
		card,
		"ReturnCity",
		"",
		Enum.KeyCode.C,
		Enum.KeyCode.ButtonX,
		C.Yellow,
		function()
			if self._next ~= "" then
				Sfx.Play("Click")
				self._cityAction:FireServer({ action = "returnTo", cityId = self._next })
			end
		end,
		true
	)
	choice.button.AnchorPoint = Vector2.new(0.5, 1)
	choice.button.Position = UDim2.new(0.5, 0, 1, -18)
	choice.button.Size = UDim2.fromOffset(410, 50)
	self._choice = choice
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
end

local function cityName(cityId: string): string
	local city = CityCoreContract.GetDefinition(cityId)
	return if city then string.upper(city.displayName) else "YOUR CITY"
end

-- Which city it will be, and the button that goes on to the next one.
function DownedController:_describeChoice()
	local home = tostring(player:GetAttribute("AssignedCityId") or "")
	local snapshot = self._roundController:GetSnapshot()
	local standing = {} :: { string }
	for _, core in if snapshot then snapshot.coreSnapshots or {} else {} do
		if core.state ~= "Destroyed" then
			table.insert(standing, if core.cityId == home then 1 else #standing + 1, core.cityId)
		end
	end
	-- Somebody whose city has fallen picks their new one on a panel of its own.
	local offered = #standing > 1
		and standing[1] == home
		and player:GetAttribute("NeedsEvacuation") ~= true
	local picked = player:GetAttribute(RespawnRules.CityAttribute)
	local now = table.find(standing, picked) or 1
	self._next = if offered then standing[now % #standing + 1] else ""
	local choice = self._choice :: UiKit.KeyButton
	if offered then
		choice.SetText(
			if self._next == home
				then `GO HOME TO {cityName(home)}`
				else `HELP {cityName(self._next)} INSTEAD`
		)
	end
	choice.SetShown(offered and (self._gui :: ScreenGui).Enabled)
	local flew, metres = LaunchController.Result()
	local isNews = flew ~= nil and metres >= FAR_FLIGHT
	local title = self._title :: TextLabel
	title.Text = if isNews
		then flew :: string
		elseif offered then `COMING BACK IN {cityName(standing[now])}`
		else "YOU ARE DOWN"
	title.TextColor3 = if isNews then C.Yellow else C.Red
	-- With the headline taken, where they come back goes under the count instead. Without
	-- that to say, it is what there is to beat.
	local tip = self._tip :: TextLabel
	local board = LaunchController.Board()
	if isNews and offered then
		tip.Text = `COMING BACK IN {cityName(standing[now])}`
	elseif isNews and board ~= "" then
		tip.Text = board
		tip.TextColor3 = C.Bone
		tip.FontFace = Face.Plate
	end
	(self._card :: Frame).Size =
		UDim2.fromOffset(CARD_WIDTH, if offered then CARD_HEIGHT_WITH_CHOICE else CARD_HEIGHT)
end

function DownedController:_sync()
	local gui = self._gui :: ScreenGui
	local back = player:GetAttribute(RespawnRules.Attribute)
	local down = type(back) == "number"
	if down and not gui.Enabled then
		self._startedAt = os.clock()
		self._length = math.max(1, (back :: number) - Workspace:GetServerTimeNow())
		self._tipIndex = self._tipIndex % #TIPS + 1
		(self._tip :: TextLabel).Text = TIPS[self._tipIndex];
		(self._tip :: TextLabel).TextColor3 = C.Ash;
		(self._tip :: TextLabel).FontFace = Face.Body
		self._shownSecond = -1
		self._orbiting = false
		self._chase = nil
	end
	gui.Enabled = down
	self:_describeChoice()
end

-- Backs away in front of a body that has been sent flying, on the side the camera
-- was on already, so what sent it stays in the picture. False once that is over.
function DownedController:_followFlight(dt: number): boolean
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local middle = BodyThrow.Middle(character)
	if
		not camera
		or not character
		or not middle
		or self._orbiting
		or not character:GetAttribute(LaunchRules.FlungAttribute)
		or character:GetAttribute(LaunchRules.GoneAttribute)
		or os.clock() - self._startedAt
			> LaunchRules.Longest(LaunchRules.LongestFlight, Workspace.Gravity) + CHASE_GRACE
	then
		return false
	end
	local at = middle.Position
	local first = self._chase == nil
	if first then
		local flat = (camera.CFrame.Position - at) * Vector3.new(1, 0, 1)
		local side = if flat.Magnitude > 0.5 then flat.Unit else Vector3.zAxis
		self._chase = side * CHASE_DISTANCE
		self._gaze = camera.CFrame.Position
			+ camera.CFrame.LookVector * (camera.CFrame.Position - at).Magnitude
		camera.CameraType = Enum.CameraType.Scriptable
	end
	local offset = self._chase :: Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	params.IgnoreWater = true
	-- Leaves and signs may pass in front; walls may not.
	params.RespectCanCollide = true
	-- With a building in the way it looks down from higher up, and only when that is no
	-- better does it come nearer.
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local clearest = 0
	for _, slope in CHASE_SLOPES do
		local wish = flat * slope.out + Vector3.new(0, slope.up, 0)
		local wall = Workspace:Raycast(at + Vector3.new(0, 2, 0), wish, params)
		local room = if wall then wall.Distance - 2 else wish.Magnitude
		if room > clearest + 4 then
			clearest = room
			offset = wish.Unit * math.max(CHASE_NEAREST, room)
		end
		if not wall then
			break
		end
	end
	local eye = camera.CFrame.Position:Lerp(at + offset, 1 - math.exp(-7 * dt))
	-- What it looks at lags a little, not the turn itself, which would tilt the picture.
	self._gaze = (self._gaze :: Vector3):Lerp(at, 1 - math.exp(-14 * dt))
	camera.CFrame = CFrame.lookAt(eye, self._gaze)
	camera.Focus = CFrame.new(at)
	return true
end

function DownedController:_watchCity(dt: number)
	local camera = Workspace.CurrentCamera
	local flying = self:_followFlight(dt);
	(self._card :: Frame).Visible = not flying
	if flying then
		return
	end
	local flew, metres = LaunchController.Result()
	if flew and metres >= FAR_FLIGHT then
		if self._title.Text ~= flew then
			self:_describeChoice()
			Look.Pop(self._card :: Frame, 1.12)
		end
	elseif flew and self._tip.Text ~= flew then
		self._tip.Text = flew
		self._tip.TextColor3 = C.Yellow
		self._tip.FontFace = Face.Plate
	end
	if not camera or os.clock() - self._startedAt < LINGER_SECONDS then
		return
	end
	local snapshot = self._roundController:GetSnapshot()
	local cityId = player:GetAttribute("AssignedCityId")
	local focus: Vector3? = nil
	for _, core in if snapshot then snapshot.coreSnapshots or {} else {} do
		if core.cityId == cityId then
			focus = core.position
		end
	end
	if not focus then
		return
	end
	if not self._orbiting then
		self._orbiting = true
		camera.CameraType = Enum.CameraType.Scriptable
		local offset = camera.CFrame.Position - focus
		self._angle = math.atan2(offset.Z, offset.X)
	end
	self._angle += dt * 0.12
	local target = focus + Vector3.new(0, 30, 0)
	local eye = focus
		+ Vector3.new(
			math.cos(self._angle) * ORBIT_RADIUS,
			ORBIT_HEIGHT,
			math.sin(self._angle) * ORBIT_RADIUS
		)
	camera.CFrame = camera.CFrame:Lerp(CFrame.lookAt(eye, target), 1 - math.exp(-2.4 * dt))
	camera.Focus = CFrame.new(target)
end

function DownedController:Start()
	self:_build()
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal(RespawnRules.Attribute):Connect(function()
			self:_sync()
		end)
	)
	table.insert(
		self._connections,
		RunService.RenderStepped:Connect(function(dt)
			local back = player:GetAttribute(RespawnRules.Attribute)
			if not PanelState.IsDown() or type(back) ~= "number" then
				return
			end
			local left = math.max(0, back - Workspace:GetServerTimeNow())
			local seconds = math.ceil(left)
			if seconds ~= self._shownSecond then
				self._shownSecond = seconds
				self:_describeChoice();
				(self._count :: TextLabel).Text = if seconds > 0
					then `BACK IN {seconds}`
					else "HERE WE GO"
				if seconds <= 3 and seconds > 0 then
					Sfx.Play("Click")
				end
			end
			(self._bar :: Bar.Bar).Set(1 - left / self._length, C.Red, true)
			self:_watchCity(dt)
		end)
	)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal(RespawnRules.CityAttribute):Connect(function()
			self:_describeChoice()
		end)
	)
	self:_sync()
end

function DownedController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return DownedController
