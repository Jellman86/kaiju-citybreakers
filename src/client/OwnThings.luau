--!strict

-- The player's own body, and whatever they are driving or shooting from. None of it
-- counts as being in the way when their device works out what they can see or hit.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ControlMode = require(script.Parent.ControlMode)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

local OwnThings = {}

function OwnThings.List(): { Instance }
	local character = Players.LocalPlayer.Character
	if not character then
		return {}
	end
	local list = { character } :: { Instance }
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
	if vehicle then
		table.insert(list, vehicle)
	end
	local mode, operatedId = ControlMode.Get()
	if mode == "Turret" then
		for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
			if turret:GetAttribute(TurretContract.Attribute.Id) == operatedId then
				table.insert(list, turret)
			end
		end
	end
	return list
end

return table.freeze(OwnThings)
