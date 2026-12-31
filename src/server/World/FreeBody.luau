--!strict

-- Whether a commander's body is their own just now. In a kaiju's fist, on its back or
-- halfway through the air, nothing else may take hold of it, a seat least of all.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local GrabTarget = require(ReplicatedStorage.Shared.GrabTarget)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)

local FreeBody = {}

-- `mayFly` is for something to be caught hold of in the air.
function FreeBody.Is(character: Model, root: BasePart, mayFly: boolean?): boolean
	return not root.Anchored
		and not GrabTarget.IsTaken(character)
		and not ClimbRules.IsOn(character)
		and (mayFly == true or not LaunchRules.IsFlying(character))
end

return table.freeze(FreeBody)
