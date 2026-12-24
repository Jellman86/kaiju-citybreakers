--!strict

-- Brings the command deck to life: the pad you have chosen shines, every pad says
-- who is on that side, and the tutorial button goes down when it is pressed.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RolePads = require(ReplicatedStorage.Shared.RolePads)
local TutorialController = require(script.Parent.TutorialController)

local player = Players.LocalPlayer

local WHITE = Color3.new(1, 1, 1)
local NIGHT = Color3.fromRGB(24, 30, 44)
local REFRESH_SECONDS = 0.3
local NAMES_SHOWN = 3

local LobbyController = {}

-- Who has picked a side, as it reads on the sign above its pad.
local function whoChose(padId: string): string
	local names = {}
	for _, other in Players:GetPlayers() do
		if RolePads.ChosenBy(other) == padId then
			if other == player then
				table.insert(names, 1, "YOU")
			else
				table.insert(names, other.DisplayName)
			end
		end
	end
	local extra = #names - NAMES_SHOWN
	local shown = table.concat(names, ", ", 1, math.min(#names, NAMES_SHOWN))
	if extra > 0 then
		return `{shown} +{extra}`
	end
	return if #names > 0 then `▲ {shown}` else "Walk on to choose"
end

local secondsLeft: () -> number = function()
	return 0
end

local function paint()
	-- While a round is on, the pads say what they do for somebody who is watching.
	local watching = player:GetAttribute("RoundActive") == true and PlayerRole.IsSpectator(player)
	local joinable = watching and RolePads.CanJoinNow(player, secondsLeft())
	local mine = if joinable then RolePads.CommanderId else RolePads.ChosenBy(player)
	for _, model in CollectionService:GetTagged(RolePads.Tag) do
		local pad = RolePads.Get(model:GetAttribute(RolePads.IdAttribute))
		if not pad then
			continue
		end
		local glow = model:FindFirstChild("RolePad_Glow")
		if glow and glow:IsA("BasePart") then
			glow.Color = if pad.id == mine
				then pad.accent:Lerp(WHITE, 0.35)
				else pad.accent:Lerp(NIGHT, 0.62)
		end
		local who = model:FindFirstChild("Who", true)
		if who and who:IsA("TextLabel") then
			local words = if joinable and pad.id == RolePads.CommanderId
				then "Walk on to JOIN NOW"
				elseif watching and pad.id ~= mine then "Walk on for the next round"
				else whoChose(pad.id)
			if who.Text ~= words then
				who.Text = words
			end
		end
	end
end

local function watchButton(model: Instance)
	local solid = model:WaitForChild("Solid", 10)
	local prompt = if solid then solid:WaitForChild(RolePads.PromptName, 10) else nil
	if not prompt or not prompt:IsA("ProximityPrompt") then
		return
	end
	prompt.Triggered:Connect(function()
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
		TutorialController.Open()
	end)
end

function LobbyController.Start(roundController: any)
	secondsLeft = function()
		return roundController:GetRemainingSeconds()
	end
	player:GetAttributeChangedSignal("KaijuOptOut"):Connect(paint)
	player:GetAttributeChangedSignal("KaijuChoice"):Connect(paint)
	CollectionService:GetInstanceAddedSignal(RolePads.ButtonTag):Connect(watchButton)
	for _, model in CollectionService:GetTagged(RolePads.ButtonTag) do
		task.spawn(watchButton, model)
	end
	task.spawn(function()
		while true do
			paint()
			task.wait(REFRESH_SECONDS)
		end
	end)

	-- The pack over the commanders' pad turns slowly, so the pad reads from afar.
	local pieces = {} :: { { part: BasePart, rest: CFrame } }
	local middle: CFrame? = nil
	RunService.Heartbeat:Connect(function()
		local camera = Workspace.CurrentCamera
		if not middle or #pieces < 2 or not pieces[1].part.Parent or not pieces[2].part.Parent then
			table.clear(pieces)
			local deck = Workspace:FindFirstChild("CommandOverlook")
			for _, name in { "CommanderPack", "Jetpack_Glow" } do
				local part = if deck then deck:FindFirstChild(name) else nil
				if part and part:IsA("BasePart") then
					table.insert(pieces, { part = part, rest = part:GetPivot() })
				end
			end
			middle = if pieces[1] then pieces[1].rest else nil
			return
		end
		if (camera.CFrame.Position - middle.Position).Magnitude > 160 then
			return
		end
		local now = os.clock()
		local turn = CFrame.new(0, math.sin(now * 1.4) * 0.4, 0) * CFrame.Angles(0, now * 0.6, 0)
		for _, piece in pieces do
			piece.part:PivotTo(middle * turn)
		end
	end)
end

return table.freeze(LobbyController)
