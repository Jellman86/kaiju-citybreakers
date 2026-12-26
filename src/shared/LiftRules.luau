--!strict

-- Perigon's Lift: everything round it comes off the ground, hangs there, and is thrown
-- back down. How high a thing is at any moment, for whoever draws it. What the fall
-- does to it is up to CombatService. All numbers are provisional.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)

local LiftRules = {}

local combat = Config.Combat

-- How high something in the middle goes. Out at the edge it is less than half of that.
LiftRules.Highest = 36
LiftRules.EdgeShare = 0.4
-- The way down takes this much of the time at the very end.
LiftRules.DropSeconds = 0.17
LiftRules.Whole = combat.LiftWindupSeconds + combat.LiftSeconds

-- From 0 on the ground to 1 all the way up, `elapsed` seconds after it began.
function LiftRules.Share(elapsed: number): number
	local since = elapsed - combat.LiftWindupSeconds
	if since <= 0 or since >= combat.LiftSeconds then
		return 0
	end
	local rising = combat.LiftSeconds - LiftRules.DropSeconds
	if since < rising then
		return 1 - (1 - math.min(1, since / (rising * 0.8))) ^ 2.2
	end
	return 1 - ((since - rising) / LiftRules.DropSeconds) ^ 2
end

function LiftRules.IsDropping(elapsed: number): boolean
	return elapsed >= LiftRules.Whole - LiftRules.DropSeconds
end

-- `seed` keeps two cars side by side from rising as one.
function LiftRules.Height(elapsed: number, distance: number, seed: number): number
	if distance >= combat.LiftRadius then
		return 0
	end
	local share = LiftRules.Share(elapsed)
	if share <= 0 then
		return 0
	end
	local near = 1 - (1 - LiftRules.EdgeShare) * (distance / combat.LiftRadius) ^ 2
	local own = 0.8 + 0.2 * math.sin(seed * 12.9898)
	local bob = math.sin(elapsed * 3.1 + seed) * 1.2
	return math.max(0, share * (LiftRules.Highest * near * own + bob))
end

return table.freeze(LiftRules)
