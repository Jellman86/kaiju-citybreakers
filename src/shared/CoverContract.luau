--!strict

-- What is solid between the streets and the glass on the moon: silos, tanks, walls, cargo,
-- the big dishes. The server has one plain part for each that nobody sees (MoonCoverService),
-- so that whoever asks the world with a ray is told the same: a vehicle that feels its way, a
-- shot, a beam, a thrown rock, a gun that wants to see. The devices draw them
-- (MoonGroundsScene) and are told by name which have come down.
local CoverContract = {}

-- The folder in the workspace. It has an attribute for every one that is down.
CoverContract.Folder = "MoonCover"
-- On every part of it. No gun and no mine goes on top: it may be gone in a moment.
CoverContract.Tag = "MoonCover"
-- How near a kaiju's foot has to come to anything, at the size every reach was measured for.
CoverContract.Tread = 19

local FLAT = Vector3.new(1, 0, 1)

-- Whether a kaiju whose feet are there knocks something over that is this high at the top.
-- Leaping over it does it no harm.
function CoverContract.Treads(
	feet: Vector3,
	scale: number,
	at: Vector3,
	reach: number?,
	top: number
): boolean
	local near = math.max(reach or 0, CoverContract.Tread * scale)
	return feet.Y < top and ((feet - at) * FLAT).Magnitude < near
end

return table.freeze(CoverContract)
