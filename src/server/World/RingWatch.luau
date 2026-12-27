--!strict

-- Who stands in a ring on the ground, for whatever is there to be taken.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WildRules = require(ReplicatedStorage.Shared.WildRules)

local RingWatch = {}

-- Commanders on their own feet in the ring, and no further than `ceiling` off its ground.
function RingWatch.Commanders(center: Vector3, radius: number, ceiling: number): { Player }
	local holders = {} :: { Player }
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		if
			root
			and root:IsA("BasePart")
			and humanoid
			and humanoid.Health > 0
			and PlayerRole.IsHuman(player)
			and VehicleContract.IsOnFoot(player)
			and math.abs(root.Position.Y - center.Y) < ceiling
			and WildRules.IsInRing(center, root.Position, radius)
		then
			table.insert(holders, player)
		end
	end
	return holders
end

-- Where the kaiju is, whoever is driving it, unless it is dead.
function RingWatch.Kaiju(): Vector3?
	local kaiju = KaijuLocator.Character()
	local root = kaiju and kaiju:FindFirstChild("HumanoidRootPart")
	local humanoid = kaiju and kaiju:FindFirstChildOfClass("Humanoid")
	return if root
			and root:IsA("BasePart")
			and humanoid
			and humanoid.Health > 0
		then root.Position
		else nil
end

return table.freeze(RingWatch)
