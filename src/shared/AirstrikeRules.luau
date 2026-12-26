--!strict

-- The laser pointer and the bombers it calls. Holding it on the kaiju long enough
-- calls them in, and they need it held there until they let go. The server keeps
-- the count; each client draws the laser, the planes and the bombs from
-- attributes. All numbers are provisional.
export type Phase = "Ready" | "Inbound" | "Waiting"

local AirstrikeRules = {}

AirstrikeRules.WeaponId = "Designator"
AirstrikeRules.FolderName = "Airstrikes"

-- On a commander with the pointer.
AirstrikeRules.PlayerAttribute = table.freeze({
	Phase = "StrikePhase",
	Progress = "StrikeProgress",
	-- Server time at which the phase ends, for everything but Ready.
	Until = "StrikeUntil",
	-- Where the laser is, while it is on, and whether that is the kaiju.
	Laser = "StrikeLaser",
	OnKaiju = "StrikeOnKaiju",
})
-- On the record of one flight.
AirstrikeRules.Attribute = table.freeze({
	State = "State",
	Point = "Point",
	Heading = "Heading",
	-- Server time at which the first bombs land.
	LandsAt = "LandsAt",
	BombPrefix = "Bomb",
})
AirstrikeRules.State = table.freeze({
	Coming = "Coming",
	Dropped = "Dropped",
	Spoiled = "Spoiled",
})

AirstrikeRules.PaintSeconds = 2.4
AirstrikeRules.InboundSeconds = 5
AirstrikeRules.FallSeconds = 1.6
-- How long the laser may slip off the kaiju before the bombers turn away.
AirstrikeRules.GraceSeconds = 1.1
-- A pointer that sends nothing for this long is off.
AirstrikeRules.LaserSeconds = 0.5
AirstrikeRules.CooldownSeconds = 45
AirstrikeRules.SpoiledCooldownSeconds = 14

AirstrikeRules.Planes = 3
AirstrikeRules.BombsPerPlane = 3
AirstrikeRules.Bombs = AirstrikeRules.Planes * AirstrikeRules.BombsPerPlane
local ABREAST = 22
local APART = 24
-- Between one row of bombs landing and the next.
AirstrikeRules.RowSeconds = 0.16
AirstrikeRules.Radius = 20
AirstrikeRules.KaijuDamage = 70
AirstrikeRules.UnitDamage = 120
-- What a hit does to the kaiju's feet: up over the shops and most of a block away.
local THROW_UP, THROW_ALONG = 132, 84
-- However many commanders call bombers, it gets this long on the ground in between.
AirstrikeRules.ThrowRestSeconds = 8

-- Low enough to be on screen for whoever is pointing at the kaiju.
AirstrikeRules.Altitude = 150
AirstrikeRules.PlaneSpeed = 300
AirstrikeRules.PlaneGap = 74
-- A kaiju that keeps running straight is led by this much of its run.
local LEAD_SHARE = 0.9
local LONGEST_LEAD = 85

-- Fills while the laser is on the kaiju and drains at half that while it is not.
function AirstrikeRules.Progress(progress: number, onKaiju: boolean, dt: number): number
	local change = dt / AirstrikeRules.PaintSeconds
	return math.clamp(progress + (if onKaiju then change else -change / 2), 0, 1)
end

-- How far ahead of a moving kaiju the bombs are put.
function AirstrikeRules.Lead(velocity: Vector3): Vector3
	local run = Vector3.new(velocity.X, 0, velocity.Z) * AirstrikeRules.FallSeconds * LEAD_SHARE
	return if run.Magnitude > LONGEST_LEAD then run.Unit * LONGEST_LEAD else run
end

-- Where bomb `index` goes from the middle of the pattern, looking along `heading`,
-- and how long after the first row it lands.
function AirstrikeRules.Bomb(index: number, heading: Vector3): (Vector3, number)
	local plane = (index - 1) % AirstrikeRules.Planes + 1
	local row = (index - 1) // AirstrikeRules.Planes + 1
	local right = heading:Cross(Vector3.yAxis)
	local across = plane - (AirstrikeRules.Planes + 1) / 2
	local along = row - (AirstrikeRules.BombsPerPlane + 1) / 2
	-- The outer planes hang back a little, so the pattern is an arrowhead.
	return right * across * ABREAST + heading * (along * APART - math.abs(across) * 9),
		(row - 1) * AirstrikeRules.RowSeconds
end

-- How a hit throws the kaiju: on along the way the planes are going, and away from the
-- bomb. `offset` is from the bomb to the kaiju.
function AirstrikeRules.Throw(offset: Vector3, heading: Vector3): Vector3
	local away = Vector3.new(offset.X, 0, offset.Z)
	local way = heading + (if away.Magnitude > 0.1 then away.Unit * 0.7 else Vector3.zero)
	return way.Unit * THROW_ALONG + Vector3.new(0, THROW_UP, 0)
end

-- Where plane `index` is, `seconds` after the bombs land (or before, if negative).
function AirstrikeRules.Plane(
	index: number,
	point: Vector3,
	heading: Vector3,
	seconds: number
): Vector3
	local across = index - (AirstrikeRules.Planes + 1) / 2
	return point
		+ Vector3.new(0, AirstrikeRules.Altitude + math.abs(across) * 8, 0)
		+ heading * (seconds * AirstrikeRules.PlaneSpeed - math.abs(across) * 46)
		+ heading:Cross(Vector3.yAxis) * across * AirstrikeRules.PlaneGap
end

return table.freeze(AirstrikeRules)
