--!strict

-- Mines as they look and sound (MineRules; the server decides everything). Their lamps
-- blink for both sides, slowly while they wait and fast in the half second before they go
-- off. The player who is the kaiju sees the ring that sets one off as they come near, and
-- everybody sees it while the fuse burns. While there are no mines, nothing runs.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CameraShake = require(script.Parent.Parent.Effects.CameraShake)
local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local Look = require(script.Parent.Parent.Look)
local MineRules = require(ReplicatedStorage.Shared.MineRules)
local MineShape = require(ReplicatedStorage.Shared.World.MineShape)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)

local ATTRIBUTE = MineRules.Attribute
local LOOK_SECONDS = 0.05
-- How long a lamp is on and off again, and how much of that it is on.
local SLOW, FAST = 1.1, 0.14
local LIT_SHARE = 0.45
local LAMP = Color3.fromRGB(255, 38, 24)
local DARK_LAMP = Color3.fromRGB(92, 18, 14)
local BEEP_GAP = 0.14
local BLAST = 32
-- A low red band on the ground, seen from up beside a kaiju's head on a phone.
local RING_WIDE, RING_HIGH = 2.4, 2.4
local RING_FAINT, RING_PLAIN = 0.85, 0.2
local WORDS_SECONDS = 1.6

-- Without a lamp while it is too far away for this device to have been sent it.
type Shown = {
	model: Model,
	lamp: BasePart?,
	light: PointLight?,
	isLit: boolean?,
	ring: CylinderHandleAdornment?,
}

local player = Players.LocalPlayer

local MineController = {}
MineController.__index = MineController

-- `getPoser` gives whatever moves the body of the kaiju for this player.
function MineController.new(remote: RemoteEvent, intelController: any, getPoser: (Model) -> any)
	return setmetatable({
		_remote = remote,
		_intel = intelController,
		_getPoser = getPoser,
		_shown = {} :: { [Model]: Shown },
		_loop = nil :: RBXScriptConnection?,
		_clock = 0,
		_beepedAt = -math.huge,
	}, MineController)
end

local function light(shown: Shown, lamp: BasePart, isLit: boolean)
	if shown.isLit == isLit then
		return
	end
	shown.isLit = isLit
	lamp.Color = if isLit then LAMP else DARK_LAMP
	lamp.Material = if isLit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if shown.light then
		shown.light.Enabled = isLit
	end
end

-- It comes and goes as the mine is streamed in and out.
local function lampOf(shown: Shown): BasePart?
	local lamp = shown.lamp
	if lamp and lamp.Parent == shown.model then
		return lamp
	end
	local found = shown.model:FindFirstChild(MineShape.LampName)
	lamp = if found and found:IsA("BasePart") then found else nil
	shown.lamp = lamp
	shown.light = if lamp then lamp:FindFirstChildOfClass("PointLight") else nil
	shown.isLit = nil
	if shown.ring then
		shown.ring:Destroy()
		shown.ring = nil
	end
	return lamp
end

-- `plainly` is from 0 to 1, or nil for no ring.
local function showRing(shown: Shown, lamp: BasePart, radius: number, plainly: number?)
	local ring = shown.ring
	if not plainly then
		if ring then
			ring.Visible = false
		end
		return
	end
	if not ring then
		local made = Instance.new("CylinderHandleAdornment")
		made.Name = "Reach"
		made.Color3 = LAMP
		made.Height = RING_HIGH
		made.Adornee = lamp
		-- On the ground, wherever the lamp is.
		made.CFrame = lamp.CFrame:ToObjectSpace(shown.model:GetPivot())
			* CFrame.new(0, RING_HIGH / 2, 0)
			* CFrame.Angles(math.rad(90), 0, 0)
		made.Parent = lamp
		shown.ring = made
		ring = made
	end
	ring.Visible = true
	ring.Radius = radius
	ring.InnerRadius = radius - RING_WIDE
	ring.Transparency = RING_FAINT + (RING_PLAIN - RING_FAINT) * plainly
end

function MineController:_blink()
	local now, clock = Workspace:GetServerTimeNow(), os.clock()
	local kaiju = KaijuLocator.Character()
	local scale = KaijuForm.Of(kaiju).scale
	local reach = MineRules.ReachOf(scale)
	-- For the one who has to look where they walk. Commanders know where theirs are.
	local walker = if kaiju and PlayerRole.IsKaiju(player) then kaiju:GetPivot().Position else nil
	for model, shown in self._shown do
		local lamp = lampOf(shown)
		if not lamp then
			continue
		end
		local isFused = model:GetAttribute(ATTRIBUTE.Fuse) == true
		local armedAt = model:GetAttribute(ATTRIBUTE.ArmedAt)
		if type(armedAt) == "number" and now < armedAt then
			light(shown, lamp, false)
			continue
		end
		local period = if isFused then FAST else SLOW
		local isLit = (now % period) / period < LIT_SHARE
		light(shown, lamp, isLit)
		local plainly = nil :: number?
		if isFused then
			plainly = if isLit then 1 else 0.4
		elseif walker then
			plainly = MineRules.Warning(model:GetPivot().Position, walker, scale)
		end
		showRing(shown, lamp, reach, plainly)
		if isFused and clock - self._beepedAt >= BEEP_GAP then
			self._beepedAt = clock
			Sfx.Play("MineBeep", lamp.Position)
		end
	end
end

function MineController:_sync()
	if next(self._shown) and not self._loop then
		self._loop = RunService.Heartbeat:Connect(function(dt)
			self._clock += dt
			if self._clock >= LOOK_SECONDS then
				self._clock = 0
				self:_blink()
			end
		end)
	elseif not next(self._shown) and self._loop then
		self._loop:Disconnect()
		self._loop = nil
	end
end

function MineController:_add(model: Instance)
	if not model:IsA("Model") or self._shown[model] then
		return
	end
	self._shown[model] =
		{ model = model, lamp = nil, light = nil, isLit = nil, ring = nil } :: Shown
	self:_sync()
end

local function gotcha(at: Vector3)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = at
	anchor.Parent = Workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Name = "MineWords"
	gui.Adornee = anchor
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.Size = UDim2.fromOffset(340, 80)
	gui.Parent = anchor
	local words = UiKit.Label(
		gui,
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromScale(1, 1),
		50,
		Look.Color.White,
		Look.Face.Shout
	)
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Text = "GOTCHA!"
	local edge = Look.Outline(words, 6)
	Look.Pop(words, 1.7)
	local rise = TweenInfo.new(WORDS_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, rise, { StudsOffset = Vector3.new(0, 14, 0) }):Play()
	local fade = TweenInfo.new(WORDS_SECONDS, Enum.EasingStyle.Quart, Enum.EasingDirection.In)
	TweenService:Create(words, fade, { TextTransparency = 1 }):Play()
	TweenService:Create(edge, fade, { Transparency = 1 }):Play()
	Debris:AddItem(anchor, WORDS_SECONDS)
end

function MineController:_onBurst(message: any)
	if type(message) ~= "table" or typeof(message.at) ~= "Vector3" then
		return
	end
	local at: Vector3 = message.at
	local hurt = message.hurt == true
	CombatVisuals.Explosion(
		at + Vector3.new(0, 3, 0),
		if hurt then BLAST else BLAST * 0.6,
		"MineBlast"
	)
	if not hurt then
		return
	end
	CombatVisuals.Shockring(at + Vector3.new(0, 2, 0), 34, Look.Color.Orange)
	local kaiju = KaijuLocator.Character()
	-- It stumbles, unless it is busy with a blow of its own.
	if kaiju and kaiju:GetAttribute("ClientPose") == nil then
		self._getPoser(kaiju):Play(kaiju, "Reel")
	end
	if PlayerRole.IsKaiju(player) then
		CameraShake.Add(0.35, "Mine")
		self._intel:SteppedOnMine()
	elseif message.ownerUserId == player.UserId then
		gotcha(at + Vector3.new(0, 16, 0))
		-- They are often looking the other way by the time it works.
		self._intel:MineWorked(if type(message.points) == "number" then message.points else 0)
	end
end

function MineController:Start()
	self._remote.OnClientEvent:Connect(function(message)
		self:_onBurst(message)
	end)
	CollectionService:GetInstanceAddedSignal(MineRules.Tag):Connect(function(model)
		self:_add(model)
	end)
	CollectionService:GetInstanceRemovedSignal(MineRules.Tag):Connect(function(model)
		if model:IsA("Model") then
			self._shown[model] = nil
			self:_sync()
		end
	end)
	for _, model in CollectionService:GetTagged(MineRules.Tag) do
		self:_add(model)
	end
end

return MineController
