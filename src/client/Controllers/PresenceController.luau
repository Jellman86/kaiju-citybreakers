--!strict

-- Keeps a battle from hanging on somebody who is not there. Whoever has not touched
-- anything for a while is asked whether they still are, and then goes back to the
-- lobby. It also turns off Roblox's own "Reset Character" for the kaiju, because that
-- would count as being beaten.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")

local Buttons = require(script.Parent.Parent.Buttons)
local Config = require(ReplicatedStorage.Shared.Config)
local HudScale = require(script.Parent.Parent.HudScale)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local QueueController = require(script.Parent.QueueController)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UiKit = require(script.Parent.Parent.UiKit)

local player = Players.LocalPlayer
local COLOR = UiKit.Color
local CHECK_SECONDS = 0.25
-- A thumbstick that is not quite centred is not somebody playing.
local STICK_SLACK = 0.25

local PresenceController = {}

local touchedAt = os.clock()

local function build(): (ScreenGui, TextLabel)
	local gui = Instance.new("ScreenGui")
	gui.Name = "PresenceHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 40
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Enabled = false
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.fromScale(0.5, 0.42)
	card.Size = UDim2.fromOffset(440, 118)
	card.BackgroundColor3 = COLOR.Ink
	card.BackgroundTransparency = 0.05
	card.BorderSizePixel = 0
	card.Parent = gui
	UiKit.Corner(card, 16)
	UiKit.Stroke(card, COLOR.Amber, 2.5)
	HudScale.Attach(card, 0.75)
	UiKit.Label(card, UDim2.fromOffset(16, 14), UDim2.new(1, -32, 0, 36), 28, COLOR.Amber, true).Text =
		"STILL THERE?"
	local body =
		UiKit.Label(card, UDim2.fromOffset(16, 54), UDim2.new(1, -32, 0, 52), 17, COLOR.Text)
	gui.Parent = player:WaitForChild("PlayerGui")
	return gui, body
end

local function watchInput()
	local function touch()
		touchedAt = os.clock()
	end
	UserInputService.InputBegan:Connect(touch)
	UserInputService.InputEnded:Connect(touch)
	UserInputService.InputChanged:Connect(function(input)
		local moved = true
		if
			input.KeyCode == Enum.KeyCode.Thumbstick1
			or input.KeyCode == Enum.KeyCode.Thumbstick2
		then
			moved = input.Position.Magnitude > STICK_SLACK
		elseif input.UserInputType == Enum.UserInputType.MouseMovement then
			-- Letting go of the pointer when somebody goes down looks like a movement.
			moved = input.Delta.Magnitude > 0 and not PanelState.IsDown()
		end
		if moved then
			touch()
		end
	end)
end

-- A key or a stick held still sends nothing new, but the body it moves is moving.
local function isHolding(): boolean
	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	return (humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1)
		or #UserInputService:GetKeysPressed() > 0
end

local function watchResetButton()
	local allowed: boolean? = nil
	local function sync()
		local wanted = not (
			PlayerRole.IsKaiju(player) and player:GetAttribute("RoundActive") == true
		)
		if wanted == allowed then
			return
		end
		-- Roblox's menu may not be ready to be told for the first few seconds.
		if pcall(StarterGui.SetCore, StarterGui, "ResetButtonCallback", wanted) then
			allowed = wanted
		end
	end
	return sync
end

function PresenceController.Start(roundController: any)
	local gui, body = build()
	local syncReset = watchResetButton()
	watchInput()
	local saidSecond = -1
	task.spawn(function()
		while true do
			task.wait(CHECK_SECONDS)
			syncReset()
			local snapshot = roundController:GetSnapshot()
			local playing = snapshot ~= nil
				and snapshot.phase == "Active"
				and not PlayerRole.IsSpectator(player)
				and player:GetAttribute("StayInBattle") ~= true
			if not playing or isHolding() then
				touchedAt = os.clock()
			end
			if PanelState.IsDown() then
				-- There is nothing to press, so nobody is asked. It does not count as being
				-- there either: they are asked soon after they come back.
				touchedAt = math.max(touchedAt, os.clock() - Config.Round.IdleWarnSeconds + 5)
			end
			local idle = os.clock() - touchedAt
			gui.Enabled = idle >= Config.Round.IdleWarnSeconds
			if not gui.Enabled then
				saidSecond = -1
				continue
			end
			local left = math.max(0, math.ceil(Config.Round.IdleLeaveSeconds - idle))
			if left ~= saidSecond then
				saidSecond = left
				local how = if Buttons.Device() == "Touch"
					then "Tap the screen"
					else "Press anything"
				body.Text = `{how} to keep playing.\nBack to the lobby in {left}s.`
				Sfx.Play("Click")
			end
			if idle >= Config.Round.IdleLeaveSeconds then
				touchedAt = os.clock()
				QueueController.LeaveBattle()
			end
		end
	end)
end

return PresenceController
