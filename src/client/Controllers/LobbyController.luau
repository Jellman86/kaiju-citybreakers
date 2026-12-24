--!strict

-- Brings the lobby deck to life: stepping on the pad opens the chooser, the gate says
-- how many are in, the scopes let you watch, and the big button explains the game.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local ChooserController = require(script.Parent.ChooserController)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local SpectateController = require(script.Parent.SpectateController)
local TutorialController = require(script.Parent.TutorialController)
local UiKit = require(script.Parent.Parent.UiKit)

local player = Players.LocalPlayer
local COLOR = UiKit.Color

local PAD_SECONDS = 0.1
-- The title card is still up for a moment after the first body appears.
local SETTLE_SECONDS = 1

local LobbyController = {}

local function padModel(): Model?
	for _, model in CollectionService:GetTagged(LobbyContract.PadTag) do
		if model:IsA("Model") and model.PrimaryPart then
			return model
		end
	end
	return nil
end

-- Stepping on is what asks. Standing still on it does not ask again.
local function watchPad()
	local wasOn = false
	while true do
		task.wait(PAD_SECONDS)
		local model = padModel()
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			not model
			or not root
			or not root:IsA("BasePart")
			or not PlayerRole.IsSpectator(player)
		then
			wasOn = false
			continue
		end
		local middle = (model.PrimaryPart :: BasePart).Position
		local on = LobbyContract.IsOnPad(root.Position, middle)
		if on and not wasOn then
			if LobbyContract.IsQueued(player) or not ChooserController.CanOpen() then
				-- In already, or reading something else: walking about changes nothing.
				wasOn = LobbyContract.IsQueued(player)
				continue
			end
			ChooserController.Open()
		end
		wasOn = on
	end
end

local function paintGate(roundController: any)
	local model = padModel()
	local small = if model then model:FindFirstChild("Small", true) else nil
	if not model or not small or not small:IsA("TextLabel") then
		return
	end
	local ready, here = 0, 0
	for _, other in Players:GetPlayers() do
		here += 1
		ready += if LobbyContract.IsQueued(other) then 1 else 0
	end
	local joinable = LobbyContract.CanJoinNow(player, roundController:GetRemainingSeconds())
	small.Text = if LobbyContract.IsQueued(player)
		then "YOU'RE IN!"
		elseif joinable then "JOIN THE BATTLE NOW"
		elseif ready > 0 then `{ready} OF {here} READY`
		else "STEP ON THE PAD"
	small.TextColor3 = if LobbyContract.IsQueued(player) then COLOR.Amber else COLOR.Cyan
end

local function pressCap(model: Instance)
	local cap = model:FindFirstChild("Cap")
	if cap and cap:IsA("BasePart") then
		local up = cap:GetAttribute("Up") or cap.Position
		cap:SetAttribute("Up", up)
		cap.Position = up - Vector3.new(0, 0.45, 0)
		TweenService:Create(
			cap,
			TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
			{ Position = up }
		):Play()
	end
end

local scopes = {} :: { ProximityPrompt }

local function watchThing(model: Instance)
	local solid = model:WaitForChild("Solid", 10)
	local prompt = if solid then solid:WaitForChild(LobbyContract.PromptName, 10) else nil
	if not prompt or not prompt:IsA("ProximityPrompt") then
		return
	end
	if prompt:GetAttribute("Does") == "Watch" then
		table.insert(scopes, prompt)
		prompt.Triggered:Connect(function()
			SpectateController.Begin()
		end)
	else
		prompt.Triggered:Connect(function()
			pressCap(model)
			TutorialController.Open()
		end)
	end
end

-- The rings of the pad breathe, so that the eye goes to it.
local function pulsePad()
	local glow: BasePart? = nil
	RunService.Heartbeat:Connect(function()
		if not glow or not glow.Parent then
			local model = padModel()
			local found = if model then model:FindFirstChild("RolePad_Glow") else nil
			glow = if found and found:IsA("BasePart") then found else nil
			return
		end
		local wave = 0.5 + 0.5 * math.sin(os.clock() * 3)
		local base = if LobbyContract.IsQueued(player) then COLOR.Amber else COLOR.Cyan;
		(glow :: BasePart).Color = base:Lerp(Color3.new(1, 1, 1), wave * 0.45)
	end)
end

function LobbyController.Start(roundController: any)
	for _, tag in { LobbyContract.ButtonTag, LobbyContract.ScopeTag } do
		CollectionService:GetInstanceAddedSignal(tag):Connect(watchThing)
		for _, model in CollectionService:GetTagged(tag) do
			task.spawn(watchThing, model)
		end
	end
	pulsePad()
	task.delay(SETTLE_SECONDS, watchPad)
	task.spawn(function()
		while true do
			paintGate(roundController)
			-- There is only something to see while a game is on.
			local active = player:GetAttribute("RoundActive") == true
			for _, prompt in scopes do
				prompt.Enabled = active and not PanelState.IsOpen()
			end
			task.wait(0.3)
		end
	end)
end

return LobbyController
