--!strict

-- A commander in a kaiju's fist. Everybody's screen puts the body in the fist it can see;
-- whoever it is also gets told, in big words, how to get out, and a button to do it with.
-- The server has hold of the body all this while and says when it is over (GrabService).
-- Vehicles are drawn by VehicleMotionController; who is in one is looked after here.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ActionPad = require(script.Parent.Parent.ActionPad)
local Bar = require(script.Parent.Parent.Bar)
local Buttons = require(script.Parent.Parent.Buttons)
local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local GrabRules = require(ReplicatedStorage.Shared.GrabRules)
local GrabVisual = require(script.Parent.Parent.Effects.GrabVisual)
local HudPlaces = require(script.Parent.Parent.HudPlaces)
local HudScale = require(script.Parent.Parent.HudScale)
local InputKind = require(script.Parent.Parent.InputKind)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local Look = require(script.Parent.Parent.Look)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

type Body = {
	root: BasePart,
	kaiju: Model,
	-- Where they were standing.
	from: CFrame,
	startedAt: number,
	-- Where the fist has them this frame.
	place: CFrame,
	-- Which way they are looking, if they are us.
	yaw: number,
}

local ATTRIBUTE = GrabRules.Attribute
local KEY = Enum.KeyCode
-- Of the body, from the knuckles up: the rest is inside the fist.
local TALL = 3
-- How far it swings about, which is a good deal more than a tank does.
local LOOSE = 0.3
local LOOK_SECONDS = 0.1
-- Long enough for the server to have said that they were thrown and not let go of.
local FREE_AFTER = 0.15
local FREE_SECONDS = 1.6
local CARD_WIDTH = 400
local CARD_HEIGHT = 146
local FREE_HEIGHT = 86
-- Where the guns and the health were (PanelState.Held), so that the fist can be seen; and
-- above them once they are back.
local HELD_PLACE = UDim2.fromScale(0.5, 0.97)
local FREE_PLACE = UDim2.fromScale(0.5, 0.75)

local player = Players.LocalPlayer

local GrabController = {}
GrabController.__index = GrabController

function GrabController.new(
	wriggleRemote: RemoteEvent,
	abilityResultRemote: RemoteEvent,
	kaijuIntelController: any
)
	return setmetatable({
		_wriggleRemote = wriggleRemote,
		_abilityResultRemote = abilityResultRemote,
		_intel = kaijuIntelController,
		_bodies = {} :: { [Model]: Body },
		_clock = 0,
		-- What we are in or are ourselves, while a kaiju has it.
		_heldIn = nil :: Model?,
		_wasIn = nil :: Model?,
		_freeAt = math.huge,
		_hideAt = math.huge,
		-- Everybody whose bad luck has been announced.
		_told = {} :: { [Player]: boolean },
		_pressed = 0,
		_pressedAt = -math.huge,
		_pad = nil :: ActionPad.Pad?,
		_gui = nil :: ScreenGui?,
		_frame = nil :: Frame?,
		_card = nil :: Frame?,
		_skin = nil :: Look.Skin?,
		_title = nil :: TextLabel?,
		_how = nil :: Frame?,
		_key = nil :: Buttons.Cap?,
		_bar = nil :: Bar.Bar?,
	}, GrabController)
end

-- The body --------------------------------------------------------------------------

local function begin(character: Model, root: BasePart, kaiju: Model): Body
	local from = character:GetAttribute(ATTRIBUTE.HeldFrom)
	local _, yaw = root.CFrame:ToOrientation()
	local at = if typeof(from) == "Vector3" then from else root.Position
	local start = CFrame.new(at) * CFrame.Angles(0, yaw, 0)
	return {
		root = root,
		kaiju = kaiju,
		from = start,
		startedAt = os.clock(),
		place = start,
		yaw = yaw,
	}
end

-- Before the camera looks where they are. The server's own idea of it comes ten times a
-- second, and is written over here.
function GrabController:_carry()
	for _, owner in Players:GetPlayers() do
		local character = owner.Character
		if not character then
			continue
		elseif character:GetAttribute(ATTRIBUTE.HeldBy) == nil then
			self._bodies[character] = nil
			continue
		end
		local kaiju = GrabVisual.HolderOf(character)
		local root = character:FindFirstChild("HumanoidRootPart")
		if not kaiju or not root or not root:IsA("BasePart") then
			continue
		end
		local body: Body = self._bodies[character] or begin(character, root, kaiju)
		self._bodies[character] = body
		local place = GrabVisual.InHand(kaiju, body.from, os.clock() - body.startedAt, TALL, LOOSE)
		if place then
			body.place = place
			root.CFrame = if owner == player
				then CFrame.new(place.Position) * CFrame.Angles(0, body.yaw, 0)
				else place
		end
	end
	for character in self._bodies do
		if not character.Parent then
			self._bodies[character] = nil
		end
	end
end

-- After our own has been turned to where we aim (AimController): it dangles from there.
function GrabController:_dangle()
	local character = player.Character
	local body: Body? = if character then self._bodies[character] else nil
	if not body or not body.root.Parent then
		return
	end
	local _, yaw = body.root.CFrame:ToOrientation()
	body.yaw = yaw
	local elapsed = os.clock() - body.startedAt
	body.root.CFrame = CFrame.new(body.place.Position)
		* CFrame.Angles(math.sin(elapsed * 2.6) * LOOSE, yaw, math.cos(elapsed * 2.1) * LOOSE)
end

-- The words -------------------------------------------------------------------------

function GrabController:_build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "GrabbedHud"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 17
	gui.Enabled = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	-- The one gets the size of the screen and the other pops, so neither undoes the other.
	local frame = Instance.new("Frame")
	frame.Name = "Place"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Size = UDim2.fromOffset(CARD_WIDTH, CARD_HEIGHT)
	frame.BackgroundTransparency = 1
	frame.Parent = gui
	HudScale.Attach(frame, 0.64)
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.5)
	card.Size = UDim2.fromScale(1, 1)
	card.Parent = frame
	self._skin = Look.Dress(card, "Main")
	local title = UiKit.Label(
		card,
		UDim2.fromOffset(20, 10),
		UDim2.new(1, -40, 0, 62),
		58,
		Look.Color.Ink,
		Look.Face.Plate
	)
	title.Name = "Title"
	local how = Instance.new("Frame")
	how.Name = "How"
	how.BackgroundTransparency = 1
	how.Position = UDim2.fromOffset(16, 72)
	how.Size = UDim2.new(1, -32, 0, 32)
	how.Parent = card
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.HorizontalAlignment = Enum.HorizontalAlignment.Center
	row.VerticalAlignment = Enum.VerticalAlignment.Center
	row.SortOrder = Enum.SortOrder.LayoutOrder
	row.Padding = UDim.new(0, 10)
	row.Parent = how
	local key = Buttons.CreateCap(how, 28, KEY.Space)
	key.frame.LayoutOrder = 1
	local words =
		UiKit.Label(how, UDim2.new(), UDim2.fromOffset(0, 32), 24, Look.Color.Ink, Look.Face.Plate)
	words.Name = "Words"
	words.AutomaticSize = Enum.AutomaticSize.X
	words.TextWrapped = false
	words.LayoutOrder = 2
	words.Text = "JUMP TO WRIGGLE FREE"
	self._bar = Bar.New(card, UDim2.fromOffset(28, 113), UDim2.new(1, -56, 0, 14))
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui, self._frame, self._card = gui, frame, card
	self._title, self._how, self._key = title, how, key
	self:_markKey()
	InputKind.Changed:Connect(function()
		self:_markKey()
	end)
end

function GrabController:_markKey()
	local device = Buttons.Device()
	local key = self._key :: Buttons.Cap
	-- A thumb has the button itself.
	key.frame.Visible = device ~= "Touch"
	key.Set(if device == "Gamepad" then KEY.ButtonA else KEY.Space)
end

function GrabController:_write(words: string, isHeld: boolean)
	(self._title :: TextLabel).Text = words;
	(self._how :: Frame).Visible = isHeld;
	(self._bar :: Bar.Bar).frame.Visible = isHeld;
	(self._frame :: Frame).Size =
		UDim2.fromOffset(CARD_WIDTH, if isHeld then CARD_HEIGHT else FREE_HEIGHT);
	(self._frame :: Frame).Position = if isHeld
		then HELD_PLACE
		elseif HudScale.IsCompact() then HudPlaces.Foot
		else FREE_PLACE;
	(self._skin :: Look.Skin).Set(
		if isHeld then "Main" else "Plate",
		if isHeld then nil else Look.Color.Green
	);
	(self._gui :: ScreenGui).Enabled = true
	Look.Pop(self._card :: Frame, 1.35)
end

-- Getting out -----------------------------------------------------------------------

function GrabController:_wriggle()
	local now = os.clock()
	if not self._heldIn or now - self._pressedAt < GrabRules.WriggleGap then
		return
	end
	self._pressedAt = now
	self._pressed += 1
	self._wriggleRemote:FireServer()
	Sfx.Play("Click")
	Look.Pop(self._card :: Frame, 1.06, 0.12)
	CameraShake.Add(0.08)
	self:_fill()
end

-- What the server has counted, or what we have pressed that it has not heard of yet.
function GrabController:_fill()
	local model = self._heldIn :: Model?
	local counted = if model then model:GetAttribute(ATTRIBUTE.Wriggles) else nil
	local presses = math.max(self._pressed, if type(counted) == "number" then counted else 0);
	(self._bar :: Bar.Bar).Set(presses / GrabRules.WrigglePresses, Bar.Color.Good)
end

function GrabController:_openPad()
	self._pad = ActionPad.Open("Grabbed", ActionPad.Priority.Held, {
		{
			id = "wriggle",
			label = "JUMP",
			keys = { KEY.Space },
			pad = { KEY.ButtonA },
			color = ActionPad.Color.Fire,
			pressed = function()
				self:_wriggle()
			end,
		},
	})
end

function GrabController:_closePad()
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
end

-- Roblox's own jump button, on a touch screen: it says jump, so it counts.
function GrabController:_watchTouchJump()
	local playerGui = player:WaitForChild("PlayerGui")
	local function watch(instance: Instance)
		if instance.Name == "JumpButton" and instance:IsA("GuiObject") then
			instance.InputBegan:Connect(function(input)
				if
					input.UserInputType == Enum.UserInputType.Touch
					and not PanelState.TakesInput()
				then
					self:_wriggle()
				end
			end)
		end
	end
	playerGui.DescendantAdded:Connect(watch)
	for _, instance in playerGui:GetDescendants() do
		watch(instance)
	end
end

-- Who is in it ----------------------------------------------------------------------

-- Every commander a kaiju has hold of, and what they are in: themselves, if on foot.
local function victims(): { [Player]: Model }
	local list = {} :: { [Player]: Model }
	local kaiju = KaijuLocator.Character()
	if not kaiju or kaiju:GetAttribute(ATTRIBUTE.Holding) == nil then
		return list
	end
	for _, owner in Players:GetPlayers() do
		local character = owner.Character
		if character and character:GetAttribute(ATTRIBUTE.HeldBy) ~= nil then
			list[owner] = character
		end
	end
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if vehicle:IsA("Model") and vehicle:GetAttribute(ATTRIBUTE.HeldBy) ~= nil then
			local userId = vehicle:GetAttribute(VehicleContract.Attribute.DriverUserId)
			local driver = if type(userId) == "number" and userId ~= 0
				then Players:GetPlayerByUserId(userId)
				else nil
			if driver then
				list[driver] = vehicle
			end
		end
	end
	return list
end

function GrabController:_caught(model: Model)
	self._heldIn, self._wasIn = model, model
	self._freeAt, self._hideAt = math.huge, math.huge
	self._pressed, self._pressedAt = 0, -math.huge;
	(self._bar :: Bar.Bar).Set(0, Bar.Color.Good, true)
	self:_write("GRABBED!", true)
	self:_openPad()
	player:SetAttribute(PanelState.Held, true)
	Sfx.Play("Danger")
	CameraShake.Add(0.6, "Grabbed")
end

function GrabController:_released()
	self._heldIn = nil
	player:SetAttribute(PanelState.Held, nil)
	self:_closePad();
	(self._gui :: ScreenGui).Enabled = false
	self._freeAt = os.clock() + FREE_AFTER
end

-- Let go of, and not thrown, knocked out or sent home at the end of the round.
function GrabController:_isFree(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local model = self._wasIn :: Model?
	return character ~= nil
		and humanoid ~= nil
		and humanoid.Health > 0
		and character:GetAttribute(LaunchRules.FlungAttribute) == nil
		and not PanelState.IsDown()
		and player:GetAttribute("RoundActive") == true
		and model ~= nil
		and model.Parent ~= nil
		and model:GetAttribute(ATTRIBUTE.FlownFrom) == nil
end

function GrabController:_look()
	local now = os.clock()
	local list = victims()
	local model = list[player]
	if model and model ~= self._heldIn then
		if self._heldIn then
			self:_closePad()
		end
		self:_caught(model)
	elseif not model and self._heldIn then
		self:_released()
	end
	if self._heldIn then
		self:_fill()
	elseif now >= self._freeAt then
		self._freeAt = math.huge
		if self:_isFree() then
			self:_write("FREE!", false)
			Sfx.Play("Capture", nil, 0.6)
			self._hideAt = now + FREE_SECONDS
		end
	elseif now >= self._hideAt then
		self._hideAt = math.huge;
		(self._gui :: ScreenGui).Enabled = false
	end
	for owner in list do
		if not self._told[owner] then
			self._told[owner] = true
			if owner ~= player and PlayerRole.IsHuman(player) then
				self._intel:Grabbed(owner.DisplayName)
			end
		end
	end
	for owner in self._told do
		if not list[owner] then
			self._told[owner] = nil
		end
	end
end

function GrabController:Start()
	self:_build()
	task.spawn(function()
		self:_watchTouchJump()
	end)
	-- Before the camera, and after whoever turns our own body with it.
	RunService:BindToRenderStep("HeldBodies", Enum.RenderPriority.Camera.Value - 1, function()
		self:_carry()
	end)
	RunService:BindToRenderStep("HeldBodyDangles", Enum.RenderPriority.Camera.Value + 3, function()
		self:_dangle()
	end)
	RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= LOOK_SECONDS then
			self._clock = 0
			self:_look()
		end
	end)
	-- The kaiju's own player hears why its hand is empty.
	self._abilityResultRemote.OnClientEvent:Connect(function(result: any)
		if
			type(result) == "table"
			and result.accepted == true
			and result.abilityId == "grabDrop"
			and (result.weapon == "Freed" or result.weapon == "Wriggled")
		then
			if result.hitCount == 0 then
				self._intel:LostGrip()
			else
				self._intel:Grabbed(nil)
			end
		end
	end)
end

return GrabController
