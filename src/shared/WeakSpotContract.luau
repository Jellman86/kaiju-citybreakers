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
-- Share of the kaiju's full health, counted after the multiplier. When that doubled this came
-- down, so that it takes about as many shots as it did, and a little more.
WeakSpotContract.BreakFraction = 0.022
WeakSpotContract.BrokenSeconds = 20
WeakSpotContract.StaggerSeconds = 1.3
WeakSpotContract.StaggerSpeed = 0.25
WeakSpotContract.BreakPoints = 60
-- A broken spot takes its feet from under it: on its backside from the front, on its
-- hands and knees from behind. Then it cannot be floored again for a while, though the
-- other spot still makes it stagger. Two commanders could keep it down otherwise.
WeakSpotContract.FallSeconds = 2.7
WeakSpotContract.FallRestSeconds = 12
-- One clock for everything that takes a player's kaiju off its feet or knocks it off its
-- stride: a broken spot, a mine, a ram, a bomb on its back, a strike. Each of them had one of
-- its own, and one after another they kept its player from doing anything for up to twenty
-- seconds. For this long after one is over the next still hurts, and no more than that.
WeakSpotContract.SteadySeconds = 7
-- How much further beside a spot counts while it is down: its body is not quite where
-- the server has it.
WeakSpotContract.DownStuds = 12
-- On the kaiju: until when it is down, by the server's clock, and which way it fell.
WeakSpotContract.DownUntilAttribute = "DownUntil"
WeakSpotContract.FellBackAttribute = "FellBack"
-- Whoever shoots sees the kaiju where it was about this long ago. A shot that lands
-- beside a spot counts if the spot can have been there. Standing still, it cannot.
WeakSpotContract.LateSeconds = 0.2
WeakSpotContract.MostLateStuds = 8
-- An attack bends the body players see at the waist, and the server has it upright all
-- along. For this long after one starts, a shot this far beside a spot counts too.
WeakSpotContract.PoseSeconds = 1.6
WeakSpotContract.PoseStuds = 9

function WeakSpotContract.IsDown(character: Instance, now: number): boolean
	local downUntil = character:GetAttribute(WeakSpotContract.DownUntilAttribute)
	return type(downUntil) == "number" and now < downUntil
end

-- Whether a broken spot floors it, or only makes it stagger.
function WeakSpotContract.Floors(sinceLastFall: number, grounded: boolean): boolean
	return grounded and sinceLastFall >= WeakSpotContract.FallRestSeconds
end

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
