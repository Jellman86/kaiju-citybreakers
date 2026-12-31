--!strict

-- Lets a commander run: hold Shift, press the left stick in, or push a thumb right
-- over. A player's own body is moved by their own device, so only their walking
-- speed changes, and only between the two speeds this knows about: anything else
-- that has set it, like the jetpack, is left alone.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ActionPad = require(script.Parent.Parent.ActionPad)
local Config = require(ReplicatedStorage.Shared.Config)
local ControlMode = require(script.Parent.Parent.ControlMode)
local InputKind = require(script.Parent.Parent.InputKind)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sights = require(script.Parent.Parent.Sights)
local SprintRules = require(ReplicatedStorage.Shared.SprintRules)

local player = Players.LocalPlayer
local WALK = Config.Human.WalkSpeed

local SprintController = {}

local state = SprintRules.New()
local held = false
local running = false
local pad: ActionPad.Pad? = nil

local function sync()
	local wanted = player:GetAttribute("RoundActive") == true
		and PlayerRole.IsHuman(player)
		and ControlMode.Get() == "OnFoot"
		and not PanelState.IsDown()
	if wanted and not pad then
		pad = ActionPad.Open("Sprint", ActionPad.Priority.OnFoot, {
			{
				id = "sprint",
				label = "SPRINT",
				keys = { Enum.KeyCode.LeftShift },
				pad = { Enum.KeyCode.ButtonL3 },
				pressed = function()
					if InputKind.Get() == Enum.PreferredInput.Gamepad then
						SprintRules.Press(state)
					else
						held = true
					end
				end,
				released = function()
					held = false
				end,
			},
		})
	elseif not wanted and pad then
		pad:Close()
		pad = nil
		held = false
		-- Getting out of a vehicle does not carry on a run from before it.
		state = SprintRules.New()
	end
end

function SprintController.IsRunning(): boolean
	return running
end

function SprintController.Start(isFiring: () -> boolean)
	ControlMode.OnChanged(sync)
	for _, attribute in { "RoundActive", PlayerRole.Attribute, "RespawnAt" } do
		player:GetAttributeChangedSignal(attribute):Connect(sync)
	end
	player.CharacterAdded:Connect(function()
		state = SprintRules.New()
		sync()
	end)
	sync()
	RunService.PreSimulation:Connect(function(dt)
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if not humanoid then
			running = false
			return
		end
		running = pad ~= nil
			and SprintRules.Step(state, {
				stick = humanoid.MoveDirection.Magnitude,
				held = held,
				touch = InputKind.Get() == Enum.PreferredInput.Touch,
				busy = Sights.Held() or isFiring() or PanelState.TakesInput(),
				dt = dt,
			})
		if running and humanoid.WalkSpeed == WALK then
			humanoid.WalkSpeed = SprintRules.Speed
		elseif not running and humanoid.WalkSpeed == SprintRules.Speed then
			humanoid.WalkSpeed = WALK
		end
	end)
end

return SprintController
