--!strict

-- Driving into the kaiju on purpose, as it looks and sounds (RamRules; the server decides).
-- Whoever drives reads RAM SPEED! while it would work. Whoever plays the kaiju hears a horn
-- and sees which vehicle is coming, in time to jump, to smash it or to step aside. Nothing
-- in here runs from frame to frame.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local HudPlaces = require(script.Parent.Parent.HudPlaces)
local HudScale = require(script.Parent.Parent.HudScale)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local Look = require(script.Parent.Parent.Look)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RamRules = require(ReplicatedStorage.Shared.RamRules)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local READY = RamRules.Attribute.Ready
local BLAST = 34
local FELT_STUDS = 700
local WORDS_SECONDS = 1.8
local WORDS_RANGE = 1400

local player = Players.LocalPlayer

local RamController = {}
RamController.__index = RamController

-- `getPoser` gives whatever moves the body of the kaiju for this player.
function RamController.new(remote: RemoteEvent, intelController: any, getPoser: (Model) -> any)
	return setmetatable({
		_remote = remote,
		_intel = intelController,
		_getPoser = getPoser,
		_plate = nil :: TextLabel?,
		_words = nil :: TextLabel?,
		-- What this player is driving, while it would ram the kaiju.
		_own = nil :: Model?,
		_marks = {} :: { [Model]: BillboardGui },
		_gui = nil :: ScreenGui?,
	}, RamController)
end

function RamController:_build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "RamHud"
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local plate = UiKit.Label(
		gui,
		HudPlaces.Foot,
		UDim2.fromOffset(300, 62),
		36,
		Look.Color.Ink,
		Look.Face.Plate
	)
	plate.Name = "RamSpeed"
	plate.Text = "RAM SPEED!"
	plate.Visible = false
	self._words = Look.Dress(plate, "Plate", Look.Color.Yellow).words
	HudScale.Attach(plate, HudPlaces.FootFloor)
	-- Under the news, which is often about the same kaiju. A phone has no room there.
	HudScale.Bind(plate, function()
		local isCompact = HudScale.IsCompact()
		plate.AnchorPoint = Vector2.new(0.5, if isCompact then 1 else 0)
		plate.Position = if isCompact
			then HudPlaces.Foot
			else UDim2.new(
				0.5,
				0,
				0,
				HudPlaces.UnderNotice(
					HudPlaces.NoticeTop(HudScale.Get(0.64), HudScale.IsTouch(), false, false),
					HudScale.Get(HudPlaces.NoticeFloor)
				)
			)
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	self._plate, self._gui = plate, gui
end

function RamController:_unmark(model: Model)
	local mark = self._marks[model]
	if mark then
		self._marks[model] = nil
		mark:Destroy()
	end
	if self._own == model then
		self._own = nil
		(self._plate :: TextLabel).Visible = false
	end
end

-- Over a vehicle that is coming for this player's kaiju, where it can be seen through smoke.
local function buildMark(model: Model, root: BasePart, parent: Instance): BillboardGui
	local mark = Instance.new("BillboardGui")
	mark.Name = "RamMark"
	mark.Adornee = root
	mark.AlwaysOnTop = true
	mark.LightInfluence = 0
	mark.Size = UDim2.fromOffset(150, 60)
	mark.StudsOffsetWorldSpace = Vector3.new(0, model:GetExtentsSize().Y * 0.5 + 9, 0)
	local words = UiKit.Label(
		mark,
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromScale(1, 1),
		40,
		Look.Color.Red,
		Look.Face.Shout
	)
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Text = "RAM!"
	Look.Outline(words, 5)
	mark.Parent = parent
	Look.Pop(words, 1.6)
	return mark
end

function RamController:_look(model: Model)
	if model:GetAttribute(READY) ~= true then
		self:_unmark(model)
		return
	end
	local root = model.PrimaryPart
	if not root then
		return
	end
	-- A horn, or the ping of a submarine: everybody near hears that somebody means it.
	Sfx.Play("Horn", root.Position)
	if model:GetAttribute(VehicleContract.Attribute.DriverUserId) == player.UserId then
		local plate = self._plate :: TextLabel
		self._own = model
		plate.Visible = true
		if self._words then
			Look.Pop(self._words, 1.4, 0.2)
		end
	elseif PlayerRole.IsKaiju(player) and not self._marks[model] then
		self._marks[model] = buildMark(model, root, self._gui :: ScreenGui)
		local craft = RamRules.CraftOf(model:GetAttribute(VehicleContract.Attribute.Archetype))
		self._intel:RamComing(craft ~= nil and craft.flies)
	end
end

function RamController:_watch(model: Instance)
	if not model:IsA("Model") then
		return
	end
	-- It goes with the model.
	model:GetAttributeChangedSignal(READY):Connect(function()
		self:_look(model)
	end)
	if model:GetAttribute(READY) == true then
		self:_look(model)
	end
end

local function shout(at: Vector3)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = at
	anchor.Parent = Workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Name = "RamShout"
	gui.Adornee = anchor
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = WORDS_RANGE
	gui.Size = UDim2.fromOffset(420, 90)
	gui.Parent = anchor
	local words = UiKit.Label(
		gui,
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromScale(1, 1),
		54,
		Look.Color.White,
		Look.Face.Shout
	)
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Text = "RAMMED IT!"
	local edge = Look.Outline(words, 6)
	Look.Pop(words, 1.7)
	local rise = TweenInfo.new(WORDS_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, rise, { StudsOffset = Vector3.new(0, 16, 0) }):Play()
	local fade = TweenInfo.new(WORDS_SECONDS, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
	TweenService:Create(words, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(edge, fade, { Transparency = 1 }):Play()
	Debris:AddItem(anchor, WORDS_SECONDS)
end

function RamController:_onRam(message: any)
	if type(message) ~= "table" or typeof(message.at) ~= "Vector3" then
		return
	end
	local at: Vector3 = message.at
	CombatVisuals.Explosion(at + Vector3.new(0, 4, 0), BLAST)
	Sfx.Play("Crunch", at)
	Sfx.Play("Collapse", at, 0.8)
	CameraShake.AddAt(at, 0.8, FELT_STUDS)
	local kaiju = KaijuLocator.Character()
	if kaiju then
		CombatVisuals.Shockring(at, 44, Look.Color.White)
		-- It reels, unless it is busy with a blow of its own.
		if kaiju:GetAttribute("ClientPose") == nil then
			self._getPoser(kaiju):Play(kaiju, "Reel")
		end
	end
	-- Whoever did it reads it on the screen, as they are gone from here (LaunchController).
	if message.userId ~= player.UserId then
		shout(at + Vector3.new(0, 14, 0))
	end
end

function RamController:Start()
	self:_build()
	self._remote.OnClientEvent:Connect(function(message)
		self:_onRam(message)
	end)
	CollectionService:GetInstanceAddedSignal(VehicleContract.Tag):Connect(function(model)
		self:_watch(model)
	end)
	CollectionService:GetInstanceRemovedSignal(VehicleContract.Tag):Connect(function(model)
		if model:IsA("Model") then
			self:_unmark(model)
		end
	end)
	for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
		self:_watch(model)
	end
end

return RamController
