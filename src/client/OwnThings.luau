--!strict

-- The player's own body, and whatever they are driving or shooting from. None of it
-- counts as being in the way when their device works out what they can see or hit.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ControlMode = require(script.Parent.ControlMode)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

-- How long a gun is taken to be the only one that goes by its name.
local LOOK_SECONDS = 0.5

local OwnThings = {}

-- The gun being operated. This is asked for in every frame, and there are many guns.
local guns, gunsFor, lookedAt = {} :: { Instance }, "", -math.huge
local function operated(id: string): { Instance }
	local now = os.clock()
	local isFresh = gunsFor == id and #guns > 0 and now - lookedAt < LOOK_SECONDS
	for _, gun in guns do
		isFresh = isFresh and gun.Parent ~= nil
	end
	if not isFresh then
		guns, gunsFor, lookedAt = {}, id, now
		for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
			if turret:GetAttribute(TurretContract.Attribute.Id) == id then
				table.insert(guns, turret)
			end
		end
	end
	return guns
end

-- A new list every time, for the caller to add to.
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
		for _, gun in operated(operatedId) do
			table.insert(list, gun)
		end
	end
	return list
end

return table.freeze(OwnThings)
