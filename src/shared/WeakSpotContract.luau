--!strict

-- The glowing places on a kaiju where a player's own aim is worth more. Guns,
-- tanks and drones that fire by themselves do ordinary damage there.
local WeakSpotContract = {}

WeakSpotContract.RemoteName = "WeakSpot"
WeakSpotContract.PartName = "WeakSpot"
WeakSpotContract.FaceName = "WeakSpotFace"

WeakSpotContract.Attribute = table.freeze({
	Id = "WeakSpotId",
	Label = "WeakSpotLabel",
	Broken = "WeakSpotBroken",
})

-- All provisional until people have played with them.
WeakSpotContract.DamageMultiplier = 2.5
-- Share of the kaiju's full health, counted after the multiplier.
WeakSpotContract.BreakFraction = 0.035
WeakSpotContract.BrokenSeconds = 20
WeakSpotContract.StaggerSeconds = 1.3
WeakSpotContract.StaggerSpeed = 0.25
WeakSpotContract.BreakPoints = 60

return table.freeze(WeakSpotContract)
