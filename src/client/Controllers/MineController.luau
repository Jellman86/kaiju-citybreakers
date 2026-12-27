--!strict

-- Mines as they look and sound (MineRules; the server decides everything). Their lamps
-- blink for both sides, slowly while they wait and fast in the half second before they go
-- off. While there are no mines, nothing runs.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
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
local BLAST = 24
local WORDS_SECONDS = 1.6

type Shown = { model: Model, lamp: BasePart, light: PointLight?, isLit: boolean }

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

local function light(shown: Shown, isLit: boolean)
	if shown.isLit == isLit then
		return
	end
	shown.isLit = isLit
	shown.lamp.Color = if isLit then LAMP else DARK_LAMP
	shown.lamp.Material = if isLit then Enum.Material.Neon else Enum.Material.SmoothPlastic
	if shown.light then
		shown.light.Enabled = isLit
	end
end

function MineController:_blink()
	local now, clock = Workspace:GetServerTimeNow(), os.clock()
	for model, shown in self._shown do
		local isFused = model:GetAttribute(ATTRIBUTE.Fuse) == true
		local armedAt = model:GetAttribute(ATTRIBUTE.ArmedAt)
		if type(armedAt) == "number" and now < armedAt then
			light(shown, false)
			continue
		end
		local period = if isFused then FAST else SLOW
		light(shown, (now % period) / period < LIT_SHARE)
		if isFused and clock - self._beepedAt >= BEEP_GAP then
			self._beepedAt = clock
			Sfx.Play("MineBeep", shown.lamp.Position)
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
	-- Its pieces may come a moment after it does.
	task.spawn(function()
		local lamp = model:WaitForChild(MineShape.LampName, 5)
		if not lamp or not lamp:IsA("BasePart") or not model:IsDescendantOf(Workspace) then
			return
		end
		self._shown[model] = {
			model = model,
			lamp = lamp,
			light = lamp:FindFirstChildOfClass("PointLight"),
			isLit = true,
		}
		self:_sync()
	end)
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
	CombatVisuals.Explosion(at + Vector3.new(0, 3, 0), if hurt then BLAST else BLAST * 0.6)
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
		self._intel:SteppedOnMine()
	elseif message.ownerUserId == player.UserId then
		gotcha(at + Vector3.new(0, 16, 0))
		Sfx.Play("Capture")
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
