--!strict

-- Rules that apply whenever the player is operating something: no jumping out
-- of the seat by accident, no walking away from a gun, and no world prompts
-- firing from the same key that leaves the seat.
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local ControlMode = require(script.Parent.Parent.ControlMode)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)
local WalkControls = require(script.Parent.Parent.WalkControls)

local player = Players.LocalPlayer

local SeatController = {}

local walkingDisabled = false

local function sync()
	local mode = ControlMode.Get()
	-- Guns, stations and vehicles belong to the commanders. The server never lets a
	-- kaiju use one, so it is not offered them, not even its own back once the round is
	-- over; nor is anybody who is down or reading the results. In the lobby, where
	-- nobody is a kaiju, everyone may use what is there.
	ProximityPromptService.Enabled = mode == "OnFoot"
		and not ClimbRules.IsOn(player.Character)
		and not LaunchRules.IsFlying(player.Character)
		and not PanelState.IsDown()
		-- Not with a new gun in hand: the same keys would climb into the one beside it.
		and player:GetAttribute("PlacingGun") ~= true
		and not PlayerRole.IsKaiju(player)
		and player:GetAttribute(PanelState.Results) ~= true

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
		local current = WalkControls.Get()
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

-- For whoever changes something that this goes by.
SeatController.Sync = sync

function SeatController.Start()
	ControlMode.OnChanged(sync)
	for _, attribute in
		{
			PlayerRole.Attribute,
			RespawnRules.Attribute,
			PanelState.Results,
			PanelState.Attribute.Play,
			LobbyContract.Attribute.Watching,
			"PlacingGun",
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
