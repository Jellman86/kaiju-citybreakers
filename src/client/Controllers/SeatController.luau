--!strict

-- Rules that apply whenever the player is operating something: no jumping out
-- of the seat by accident, no walking away from a gun, and no world prompts
-- firing from the same key that leaves the seat.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local ControlMode = require(script.Parent.Parent.ControlMode)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)

local player = Players.LocalPlayer

local SeatController = {}

local controls: any = nil

local function getControls(): any
	if controls then
		return controls
	end
	local scripts = player:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module and module:IsA("ModuleScript") then
		local ok, result = pcall(function()
			return (require :: any)(module):GetControls()
		end)
		if ok then
			controls = result
		end
	end
	return controls
end

local walkingDisabled = false

local function sync()
	local mode = ControlMode.Get()
	-- Guns, stations and vehicles belong to the commanders. The server never lets a
	-- kaiju use one, so it is not offered them; nor is anybody who is down. In the
	-- lobby everyone may use what is there.
	ProximityPromptService.Enabled = mode == "OnFoot"
		and not PanelState.IsDown()
		and not (PlayerRole.IsKaiju(player) and player:GetAttribute("RoundActive") == true)

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		-- Space is "climb" in a helicopter. Left enabled, Roblox would also
		-- treat it as "jump out of the seat".
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, mode == "OnFoot")
		if mode ~= "OnFoot" then
			humanoid.Jump = false
		end
	end

	local holdStill = mode == "Turret"
		or player:GetAttribute(PanelState.Attribute.Play) == true
		or player:GetAttribute(LobbyContract.Attribute.Watching) ~= nil
	if holdStill ~= walkingDisabled then
		local current = getControls()
		if current then
			walkingDisabled = holdStill
			if holdStill then
				current:Disable()
			else
				current:Enable()
			end
		end
	end
end

function SeatController.Start()
	ControlMode.OnChanged(sync)
	for _, attribute in
		{
			PlayerRole.Attribute,
			RespawnRules.Attribute,
			"RoundActive",
			PanelState.Attribute.Play,
			LobbyContract.Attribute.Watching,
		}
	do
		player:GetAttributeChangedSignal(attribute):Connect(sync)
	end
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("Humanoid", 10)
		sync()
	end)
	sync()
end

return SeatController
