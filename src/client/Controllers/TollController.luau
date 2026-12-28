--!strict

-- Shows what one big hit took off the kaiju (TollRules), over its head and rising, on every
-- screen: whoever did it knows it was worth it, and the kaiju knows what to dodge.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local Look = require(script.Parent.Parent.Look)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TollRules = require(ReplicatedStorage.Shared.TollRules)
local UiKit = require(script.Parent.Parent.UiKit)

local Players = game:GetService("Players")
local player = Players.LocalPlayer

local SHOWN_SECONDS = 1.5
local FADE_SECONDS = 0.35
local RISE = 34
-- Twice as big for a hit of this much.
local BIG = 8

local TollController = {}
TollController.__index = TollController

function TollController.new()
	return setmetatable({
		_kaiju = nil :: Model?,
		_count = nil :: any,
		_connection = nil :: RBXScriptConnection?,
	}, TollController)
end

-- There is one number at a time: the next one goes on counting from it.
local standing: (() -> ())? = nil

local function show(kaiju: Model, percent: number, harm: number)
	if standing then
		standing()
	end
	local extents = kaiju:GetExtentsSize()
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = kaiju:GetPivot().Position + Vector3.new(0, extents.Y * 0.42, 0)
	anchor.Parent = Workspace.Terrain
	local gui = Instance.new("BillboardGui")
	gui.Name = "Toll"
	gui.Adornee = anchor
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.Size = UDim2.fromOffset(260, 90)
	local isMine = PlayerRole.IsKaiju(player)
	-- Whoever is the kaiju has their sights and what to do about it above its head.
	gui.StudsOffset = if isMine then Vector3.new(extents.X * 0.55, 0, 0) else Vector3.zero
	local words = UiKit.Label(
		gui,
		UDim2.fromScale(0.5, 0.5),
		UDim2.fromScale(1, 1),
		math.round(34 + 26 * math.min(1, percent / BIG)),
		if isMine then Look.Color.Red else Look.Color.Yellow,
		Look.Face.Shout
	)
	words.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Text = `-{harm}`
	local stroke = Look.Outline(words, 5)
	gui.Parent = player:WaitForChild("PlayerGui")
	Look.Pop(words, 2, 0.25)
	TweenService:Create(
		gui,
		TweenInfo.new(SHOWN_SECONDS, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ StudsOffsetWorldSpace = Vector3.new(0, RISE, 0) }
	):Play()
	task.delay(SHOWN_SECONDS - FADE_SECONDS, function()
		local fade = TweenInfo.new(FADE_SECONDS)
		TweenService:Create(words, fade, { TextTransparency = 1 }):Play()
		TweenService:Create(stroke, fade, { Transparency = 1 }):Play()
	end)
	local function clear()
		if standing == clear then
			standing = nil
		end
		gui:Destroy()
		anchor:Destroy()
	end
	standing = clear
	task.delay(SHOWN_SECONDS, clear)
end

function TollController:_look()
	local kaiju = KaijuLocator.Character()
	local count = if kaiju then kaiju:GetAttribute(TollRules.CountAttribute) else nil
	if kaiju ~= self._kaiju then
		-- A body that was there before this player was: its old hits are no news.
		self._kaiju, self._count = kaiju, count
		return
	elseif count == self._count then
		return
	end
	self._count = count
	local percent = if kaiju then kaiju:GetAttribute(TollRules.PercentAttribute) else nil
	local harm = if kaiju then kaiju:GetAttribute(TollRules.HarmAttribute) else nil
	if kaiju and type(percent) == "number" and percent > 0 and type(harm) == "number" then
		show(kaiju, percent, harm)
	end
end

function TollController:Start()
	self._connection = RunService.Heartbeat:Connect(function()
		self:_look()
	end)
end

function TollController:Destroy()
	if self._connection then
		self._connection:Disconnect()
	end
end

return TollController
