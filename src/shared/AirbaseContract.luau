--!strict

-- An airbase as something to take. In a city with commanders its aircraft stay on the ground
-- until one of them has stood in front of the hangar for a few seconds. A city that nobody
-- commands has had it open all along, and so has whoever makes the last stand. A kaiju ends it
-- by smashing the hangar. No Roblox services. All numbers are provisional.
local AirbaseContract = {}

-- A folder in ReplicatedStorage with one entry for each base whose hangar stands, named after
-- its city.
AirbaseContract.FolderName = "Airbases"

AirbaseContract.Attribute = table.freeze({
	-- How many of its aircraft are up.
	Flying = "Flying",
	-- Whether anything flies from it.
	Open = "Open",
	-- How far a commander is with taking it.
	Progress = "Progress",
})

-- A commander stands this near the middle of the ring, for this long. Whoever steps out of it
-- loses it again as fast.
AirbaseContract.Radius = 20
AirbaseContract.Height = 14
AirbaseContract.Seconds = 6
-- Worth nearly two guns (EconomyContract.CaptureRewardPoints), and its own two come with it: it
-- is a long way out, and the kaiju may be there first.
AirbaseContract.RewardPoints = 200

-- How far it is after `dt` more seconds.
function AirbaseContract.Take(progress: number, isThere: boolean, dt: number): number
	local step = dt / AirbaseContract.Seconds
	return math.clamp(progress + (if isThere then step else -step), 0, 1)
end

-- Whether somebody who stands `offset` away from the middle of the ring is in it.
function AirbaseContract.IsInRing(offset: Vector3): boolean
	return offset.X * offset.X + offset.Z * offset.Z <= AirbaseContract.Radius ^ 2
		and math.abs(offset.Y) <= AirbaseContract.Height
end

return table.freeze(AirbaseContract)
