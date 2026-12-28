--!strict

-- Hanging on to a kaiju's back (ClimbRules). Every screen puts the body on the back it can
-- see, bending and falling with it, and the bomb that is stuck to it; whoever it is also sees
-- how long it takes to set that, and how long it is until it goes off.
-- The server has hold of the body all this while and says when it is over (ClimbService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ActionPad = require(script.Parent.Parent.ActionPad)
local Bar = require(script.Parent.Parent.Bar)
local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local HudPlaces = require(script.Parent.Parent.HudPlaces)
local HudScale = require(script.Parent.Parent.HudScale)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local Look = require(script.Parent.Parent.Look)
local MineShape = require(ReplicatedStorage.Shared.World.MineShape)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local SeatController = require(script.Parent.SeatController)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)

type Body = { root: BasePart, from: CFrame, startedAt: number, place: CFrame }

local ATTRIBUTE = ClimbRules.Attribute
local KEY = Enum.KeyCode
-- From where they were in the air to the back.
local REACH_SECONDS = 0.22
-- Legs all over the place.
local LOOSE = 0.14
local LOOK_SECONDS = 0.1
-- How often it looks for a glow that a kaiju has not grown yet.
local SEEK_SECONDS = 0.5
local CARD = Vector2.new(330, 74)
-- Above the guns, which are what this is for.
local PLACE = UDim2.fromScale(0.5, 0.745)
local BLAST_RADIUS = 34
-- It beeps this far apart when it is set, and this far just before it goes off.
local BEEPS = NumberRange.new(0.09, 0.42)
local BOMB_SCALE = 0.9
local HANG_ON, SETTING, IS_SET =
	"HANG ON AND SHOOT!", "HOLD ON! SETTING A BOMB", "BOMB SET! JUMP CLEAR!"
-- Said once a visit, to a commander on foot who is this near.
local TIP_REACH = 190

local player = Players.LocalPlayer

local ClimbController = {}
ClimbController.__index = ClimbController

function ClimbController.new(remote: RemoteEvent, kaijuIntelController: any)
	return setmetatable({
		_remote = remote,
		_intel = kaijuIntelController,
		_bodies = {} :: { [Model]: Body },
		-- The back of the kaiju there is now.
		_kaiju = nil :: Model?,
		_spot = nil :: BasePart?,
		_soughtAt = -math.huge,
		_clock = 0,
		_isOn = false,
		_told = {} :: { [Player]: boolean },
		_hasTip = false,
		_pad = nil :: ActionPad.Pad?,
		_gui = nil :: ScreenGui?,
		_frame = nil :: Frame?,
		_card = nil :: Frame?,
		_title = nil :: TextLabel?,
		_bar = nil :: Bar.Bar?,
		-- What is stuck to its back, when it next beeps, and the last bang that was seen.
		_bomb = nil :: Model?,
		_beepsAt = 0,
		_blew = nil :: number?,
	}, ClimbController)
end

local function spotOf(kaiju: Model): BasePart?
	for _, part in kaiju:GetDescendants() do
		if
			part:IsA("BasePart")
			and part:GetAttribute(WeakSpotContract.Attribute.Id) == ClimbRules.SpotId
		then
			return part
		end
	end
	return nil
end

-- The glow on the back of the kaiju there is now, if it has come this far.
function ClimbController:Back(): BasePart?
	local kaiju = KaijuLocator.Character()
	local spot = self._spot :: BasePart?
	if kaiju ~= self._kaiju or not spot or not spot:IsDescendantOf(Workspace) then
		local now = os.clock()
		if kaiju == self._kaiju and now - self._soughtAt < SEEK_SECONDS then
			return nil
		end
		self._kaiju, self._soughtAt = kaiju, now
		spot = if kaiju then spotOf(kaiju) else nil
		self._spot = spot
	end
	return spot
end

-- Before the camera looks where they are. The server's own idea of it comes ten times a
-- second, and is written over here.
function ClimbController:_carry()
	local now = os.clock()
	for _, owner in Players:GetPlayers() do
		local character = owner.Character
		if not character or not ClimbRules.IsOn(character) then
			if character then
				self._bodies[character] = nil
			end
			continue
		end
		local spot = self:Back()
		local root = character:FindFirstChild("HumanoidRootPart")
		local hold = character:GetAttribute(ATTRIBUTE.Hold)
		if not spot or not root or not root:IsA("BasePart") then
			continue
		end
		local body: Body = self._bodies[character]
			or { root = root, from = root.CFrame, startedAt = now, place = root.CFrame }
		self._bodies[character] = body
		local elapsed = now - body.startedAt
		local swing =
			CFrame.Angles(math.sin(elapsed * 5.1) * LOOSE, 0, math.cos(elapsed * 3.7) * LOOSE * 1.6)
		local place = spot.CFrame
			* ClimbRules.Place(if type(hold) == "number" then hold else 1, spot.Size)
			* swing
		local alpha = math.clamp(elapsed / REACH_SECONDS, 0, 1)
		body.place = body.from:Lerp(place, alpha * (2 - alpha))
		root.CFrame = body.place
	end
	for character in self._bodies do
		if not character.Parent then
			self._bodies[character] = nil
		end
	end
end

local function numberOn(kaiju: Model?, name: string): number?
	local value = if kaiju then kaiju:GetAttribute(name) else nil
	return if type(value) == "number" then value else nil
end

-- Everybody sees it, blinking faster and faster.
function ClimbController:_drawBomb()
	local kaiju = KaijuLocator.Character()
	local now = Workspace:GetServerTimeNow()
	local blew = numberOn(kaiju, ATTRIBUTE.Blew)
	local spot = self:Back()
	if blew ~= self._blew then
		self._blew = blew
		if blew and now - blew < 1 and spot then
			local at = (spot.CFrame * ClimbRules.BombPlace(spot.Size)).Position
			CombatVisuals.Explosion(at, BLAST_RADIUS)
		end
	end
	local blowsAt = numberOn(kaiju, ATTRIBUTE.BlowsAt)
	local bomb = self._bomb :: Model?
	if not blowsAt or not spot then
		if bomb then
			bomb:Destroy()
			self._bomb = nil
		end
		return
	end
	if not bomb then
		bomb = MineShape.Build(false)
		assert(bomb, "a bomb")
		bomb.Name = "BackBomb"
		bomb:ScaleTo(BOMB_SCALE)
		bomb.Parent = Workspace
		self._bomb = bomb
		self._beepsAt = 0
	end
	bomb:PivotTo(spot.CFrame * ClimbRules.BombPlace(spot.Size))
	local left = math.clamp((blowsAt - now) / ClimbRules.FuseSeconds, 0, 1)
	if now >= self._beepsAt then
		self._beepsAt = now + BEEPS.Min + (BEEPS.Max - BEEPS.Min) * left
		Sfx.Play("MineBeep", spot.Position)
		local lamp = bomb:FindFirstChild(MineShape.LampName)
		local light = lamp and lamp:FindFirstChildOfClass("PointLight")
		if light then
			light.Brightness = if light.Brightness > 3 then 0.5 else 7
		end
	end
end

-- After our own has been turned to where we aim (AimController): it still leans with the
-- back it is on.
function ClimbController:_settle()
	local character = player.Character
	local body: Body? = if character then self._bodies[character] else nil
	if body and body.root.Parent then
		body.root.CFrame = body.place
	end
end

function ClimbController:_build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClimbHud"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 17
	gui.Enabled = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	-- The one gets the size of the screen and the other pops, so neither undoes the other.
	local frame = Instance.new("Frame")
	frame.Name = "Place"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Size = UDim2.fromOffset(CARD.X, CARD.Y)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	HudScale.Attach(frame, HudPlaces.FootFloor)
	HudScale.Bind(frame, function()
		frame.Position = if HudScale.IsCompact() then HudPlaces.Foot else PLACE
	end)
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(1, 1)
	card.Parent = frame
	Look.Dress(card, "Plate", Look.Color.Yellow)
	local title = UiKit.Label(
		card,
		UDim2.fromOffset(16, 6),
		UDim2.new(1, -32, 0, 38),
		34,
		Look.Color.Ink,
		Look.Face.Plate
	)
	title.Name = "Title"
	title.Text = SETTING
	UiKit.Fit(title, 34, 16)
	self._title = title
	self._bar = Bar.New(card, UDim2.fromOffset(20, 48), UDim2.new(1, -40, 0, 14))
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui, self._frame, self._card = gui, frame, card
end

function ClimbController:_begin()
	self._isOn = true
	-- They have found out for themselves.
	self._hasTip = true
	(self._bar :: Bar.Bar).Set(0, Bar.Color.Good, true);
	(self._gui :: ScreenGui).Enabled = true
	SeatController.Sync()
	Look.Pop(self._card :: Frame, 1.3)
	Sfx.Play("BodyThump", nil, 0.8)
	CameraShake.Add(0.35, "Grab")
	self._pad = ActionPad.Open("Climbing", ActionPad.Priority.Held, {
		{
			id = "climbLetGo",
			label = "LET GO",
			keys = { KEY.Space },
			pad = { KEY.ButtonA },
			color = ActionPad.Color.Exit,
			pressed = function()
				self._remote:FireServer()
			end,
		},
	})
end

function ClimbController:_finish()
	self._isOn = false
	(self._gui :: ScreenGui).Enabled = false
	SeatController.Sync()
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
end

function ClimbController:_grip()
	local character = player.Character
	local since = character and character:GetAttribute(ATTRIBUTE.Since)
	if type(since) ~= "number" then
		return
	end
	local kaiju = KaijuLocator.Character()
	local now = Workspace:GetServerTimeNow()
	local blowsAt, held = numberOn(kaiju, ATTRIBUTE.BlowsAt), now - since
	local title, bar = self._title :: TextLabel, self._bar :: Bar.Bar
	local words = SETTING
	if blowsAt then
		words = IS_SET
		bar.Set(math.max(0, blowsAt - now) / ClimbRules.FuseSeconds, Bar.Color.Bad)
	elseif held > ClimbRules.SetSeconds + 0.5 then
		-- Somebody else's has gone off already, and there is not another in it.
		words = HANG_ON
		bar.Set(1 - held / ClimbRules.HoldSeconds, Bar.Color.Bad)
	else
		bar.Set(math.min(1, held / ClimbRules.SetSeconds), Bar.Color.Good)
	end
	if title.Text ~= words then
		title.Text = words
		Look.Pop(self._card :: Frame, 1.25)
		if words == IS_SET then
			Sfx.Play("Upgrade")
			CameraShake.Add(0.3, "Grab")
		end
	end
end

-- Nobody would think of it by themselves.
function ClimbController:_tip()
	local character = player.Character
	local spot = self:Back()
	if
		self._hasTip
		or not spot
		or not character
		or player:GetAttribute("RoundActive") ~= true
		or not PlayerRole.IsHuman(player)
		or not VehicleContract.IsOnFoot(player)
		or PanelState.IsDown()
		or (character:GetPivot().Position - spot.Position).Magnitude > TIP_REACH
	then
		return
	end
	self._hasTip = self._intel:ClimbTip()
end

-- Nothing is offered that the server would turn down: they need a rest after a ride.
function ClimbController:_rest()
	local spot = self:Back()
	local prompt = spot and spot:FindFirstChild(ClimbRules.PromptName)
	if prompt and prompt:IsA("ProximityPrompt") then
		local untilTime = player:GetAttribute(ATTRIBUTE.RestsUntil)
		prompt.Enabled = type(untilTime) ~= "number" or Workspace:GetServerTimeNow() >= untilTime
	end
end

function ClimbController:_look()
	local character = player.Character
	local isOn = ClimbRules.IsOn(character)
	self:_rest()
	if isOn and not self._isOn then
		self:_begin()
	elseif not isOn and self._isOn then
		self:_finish()
	end
	if isOn then
		self:_grip()
	else
		self:_tip()
	end
	for _, owner in Players:GetPlayers() do
		local rides = ClimbRules.IsOn(owner.Character)
		if rides and not self._told[owner] then
			self._told[owner] = true
			if owner ~= player then
				self._intel:Climbed(owner.DisplayName)
			end
		elseif not rides then
			self._told[owner] = nil
		end
	end
end

function ClimbController:Start()
	self:_build()
	-- Before the camera, and after whoever turns our own body with it.
	RunService:BindToRenderStep("Climbers", Enum.RenderPriority.Camera.Value - 1, function()
		self:_carry()
		self:_drawBomb()
	end)
	RunService:BindToRenderStep("ClimberLeans", Enum.RenderPriority.Camera.Value + 3, function()
		self:_settle()
	end)
	RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= LOOK_SECONDS then
			self._clock = 0
			self:_look()
		end
	end)
	Players.PlayerRemoving:Connect(function(owner)
		self._told[owner] = nil
	end)
end

return ClimbController
