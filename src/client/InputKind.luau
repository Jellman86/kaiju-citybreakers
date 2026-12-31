--!strict

-- What the player is holding: a keyboard, a controller or a touch screen. The one
-- place that asks Roblox, so that in Studio a developer without a controller can
-- see what a player with one sees: set StudioInputKind on the player to "Gamepad"
-- or "Touch". A published game ignores it.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local OVERRIDE = "StudioInputKind"

local InputKind = {}

local player = Players.LocalPlayer
local changed = Instance.new("BindableEvent")
local isStudio = RunService:IsStudio()

InputKind.Changed = changed.Event

function InputKind.Get(): Enum.PreferredInput
	if isStudio then
		local pretended = player:GetAttribute(OVERRIDE)
		if pretended == "Gamepad" then
			return Enum.PreferredInput.Gamepad
		elseif pretended == "Touch" then
			return Enum.PreferredInput.Touch
		end
	end
	return UserInputService.PreferredInput
end

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	changed:Fire()
end)
if isStudio then
	player:GetAttributeChangedSignal(OVERRIDE):Connect(function()
		changed:Fire()
	end)
end

return table.freeze(InputKind)
