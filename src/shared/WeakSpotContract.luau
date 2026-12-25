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
	-- How near it is to breaking, from 0 to 1.
	Damage = "WeakSpotDamage",
	-- When a broken one lights up again, by the server's clock.
	HealsAt = "WeakSpotHealsAt",
})

-- Nothing else on or about a kaiju is this colour; see KaijuForm.
WeakSpotContract.Color = Color3.fromRGB(255, 206, 24)

-- All provisional until people have played with them.
WeakSpotContract.DamageMultiplier = 2.5
-- Share of the kaiju's full health, counted after the multiplier.
WeakSpotContract.BreakFraction = 0.035
WeakSpotContract.BrokenSeconds = 20
WeakSpotContract.StaggerSeconds = 1.3
WeakSpotContract.StaggerSpeed = 0.25
WeakSpotContract.BreakPoints = 60
-- Whoever shoots sees the kaiju where it was about this long ago. A shot that lands
-- beside a spot counts if the spot can have been there. Standing still, it cannot.
WeakSpotContract.LateSeconds = 0.2
WeakSpotContract.MostLateStuds = 8

-- How far beside a spot a shot may land, by how fast the kaiju is going.
function WeakSpotContract.Leeway(speed: number): number
	return math.min(WeakSpotContract.MostLateStuds, speed * WeakSpotContract.LateSeconds)
end

-- From a point to the nearest edge of a box, both in the box's own space.
function WeakSpotContract.Gap(point: Vector3, size: Vector3): number
	local x = math.max(0, math.abs(point.X) - size.X / 2)
	local y = math.max(0, math.abs(point.Y) - size.Y / 2)
	local z = math.max(0, math.abs(point.Z) - size.Z / 2)
	return math.sqrt(x * x + y * y + z * z)
end

return table.freeze(WeakSpotContract)
