--!strict

-- The laser pointer and what it calls: bombers over the island, an attack submarine in
-- The Deep and a warship high over the moon. Holding it on the kaiju long enough calls
-- them in, and they need it held there until they let go. The server keeps the count;
-- each client draws the laser, the craft and what they fire from attributes. All numbers
-- are provisional.
export type Phase = "Ready" | "Inbound" | "Waiting"
export type Kind = "Bombers" | "Submarine" | "Warship"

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
	-- Where each shot comes down, from the moment that is settled.
	ShotPrefix = "Shot",
	-- What came. A ship stops somewhere and looks along its course; bombers do neither.
	Kind = "Kind",
	Station = "Station",
	Course = "Course",
})
AirstrikeRules.State = table.freeze({
	Coming = "Coming",
	Dropped = "Dropped",
	Spoiled = "Spoiled",
})

AirstrikeRules.PaintSeconds = 2.4
AirstrikeRules.InboundSeconds = 5
-- How long the laser may slip off the kaiju before they turn away.
AirstrikeRules.GraceSeconds = 1.1
-- A pointer that sends nothing for this long is off.
AirstrikeRules.LaserSeconds = 0.5
AirstrikeRules.CooldownSeconds = 45
AirstrikeRules.SpoiledCooldownSeconds = 14

export type Volley = {
	shots: number,
	-- From one being let go to its landing.
	flight: number,
	-- How long before that the spot is settled and marked on the ground, which is all the
	-- time there is to get out from under it. Until then it follows the kaiju.
	warning: number,
	-- Between one shot, or one row of bombs, and the next.
	gap: number,
	radius: number,
	kaijuDamage: number,
	unitDamage: number,
}

-- Each does about as much to a kaiju that stands still. Bombs all come down at once, so it
-- is where you are that counts. Missiles come one after another and each is aimed again, so
-- it is no use to run straight on. Cannons are few and slow, and hurt most.
AirstrikeRules.Volley = table.freeze({
	Bombers = table.freeze({
		shots = 9,
		flight = 1.6,
		warning = 1.6,
		gap = 0.16,
		radius = 20,
		kaijuDamage = 58,
		unitDamage = 120,
	}),
	Submarine = table.freeze({
		shots = 8,
		flight = 2.9,
		warning = 1.15,
		gap = 0.26,
		radius = 17,
		kaijuDamage = 62,
		unitDamage = 120,
	}),
	Warship = table.freeze({
		shots = 4,
		flight = 1.2,
		warning = 1.2,
		gap = 0.8,
		radius = 30,
		kaijuDamage = 118,
		unitDamage = 220,
	}),
}) :: { [Kind]: Volley }

AirstrikeRules.Planes = 3
AirstrikeRules.BombsPerPlane = 3
local ABREAST = 22
local APART = 24
-- The missiles of a submarine come down on alternate sides of the middle.
local MISSILES_APART = 9
-- What a hit does to the kaiju's feet: up over the shops and most of a block away.
local THROW_UP, THROW_ALONG = 132, 84
-- However many commanders call a strike, it gets this long on the ground in between.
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

-- What comes for a kaiju in this part of the world.
function AirstrikeRules.KindIn(regionId: string): Kind
	return if regionId == "deep"
		then "Submarine"
		elseif regionId == "moon" then "Warship"
		else "Bombers"
end

-- How far ahead of a moving kaiju a shot is put, when it is settled.
function AirstrikeRules.Lead(kind: Kind, velocity: Vector3): Vector3
	local seconds = AirstrikeRules.Volley[kind].warning * LEAD_SHARE
	local run = Vector3.new(velocity.X, 0, velocity.Z) * seconds
	return if run.Magnitude > LONGEST_LEAD then run.Unit * LONGEST_LEAD else run
end

-- Where shot `index` goes from where the kaiju will be, looking along `heading`, and how
-- long after the first one it is let go.
function AirstrikeRules.Shot(kind: Kind, index: number, heading: Vector3): (Vector3, number)
	local volley = AirstrikeRules.Volley[kind]
	local right = heading:Cross(Vector3.yAxis)
	if kind == "Bombers" then
		local plane = (index - 1) % AirstrikeRules.Planes + 1
		local row = (index - 1) // AirstrikeRules.Planes + 1
		local across = plane - (AirstrikeRules.Planes + 1) / 2
		local along = row - (AirstrikeRules.BombsPerPlane + 1) / 2
		-- The outer planes hang back a little, so the pattern is an arrowhead.
		return right * across * ABREAST + heading * (along * APART - math.abs(across) * 9),
			(row - 1) * volley.gap
	elseif kind == "Submarine" then
		local side = if index % 2 == 1 then 1 else -1
		local along = if (index - 1) // 2 % 2 == 0 then 1 else -1
		return (right * side + heading * along) * MISSILES_APART, (index - 1) * volley.gap
	end
	return Vector3.zero, (index - 1) * volley.gap
end

-- How long after the first shot is let go the last one lands.
function AirstrikeRules.Lasts(kind: Kind): number
	local volley = AirstrikeRules.Volley[kind]
	local _, last = AirstrikeRules.Shot(kind, volley.shots, Vector3.zAxis)
	return last + volley.flight
end

-- How a hit throws the kaiju: away from whoever is pointing at it, and away from the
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

-- The ships ------------------------------------------------------------------

export type Berth = { place: Vector3, course: Vector3 }

-- How far off a ship stops and how far above the kaiju, how much of its run up to there is
-- seen, and how hard it pulls away afterwards.
local SHIPS = table.freeze({
	Submarine = table.freeze({ away = 540, rise = 70, run = 520, push = 62 }),
	Warship = table.freeze({ away = 1020, rise = 640, run = 1400, push = 280 }),
})
-- It has stopped this long before it opens fire, and stays this long after its last shot.
AirstrikeRules.SteadySeconds = 0.9
local LINGERS = 0.7
-- Beyond the kaiju and a little to one side, for whoever is pointing at it: both are on
-- the screen then, and neither is in front of the other. The rest are for when there is a
-- hill in the way.
local BEARINGS = { 32, -32, 55, -55, 85, -85, 120, -120, 160, -160 }

-- The places a ship could stop, best first. It lies side on to the kaiju, having come in
-- from the outside towards the middle of the screen.
function AirstrikeRules.Berths(kind: Kind, kaiju: Vector3, heading: Vector3): { Berth }
	local ship = (SHIPS :: any)[kind]
	local berths = {} :: { Berth }
	if ship then
		local right = heading:Cross(Vector3.yAxis)
		for _, bearing in BEARINGS do
			local angle = math.rad(bearing)
			local side = if bearing > 0 then 1 else -1
			local way = heading * math.cos(angle) + right * math.sin(angle)
			table.insert(berths, {
				place = kaiju + way * ship.away + Vector3.new(0, ship.rise, 0),
				course = (heading * math.sin(angle) - right * math.cos(angle)) * side,
			})
		end
	end
	return berths
end

-- How far along its course a ship is from where it stops, `seconds` after its first shot
-- (or before, if negative). `away` is when it turned to leave without having fired.
function AirstrikeRules.Along(kind: Kind, seconds: number, away: number?): number
	local ship = (SHIPS :: any)[kind]
	if not ship then
		return 0
	end
	local before = math.max(0, -seconds - AirstrikeRules.SteadySeconds)
		/ (AirstrikeRules.InboundSeconds - AirstrikeRules.SteadySeconds)
	local _, last = AirstrikeRules.Shot(kind, AirstrikeRules.Volley[kind].shots, Vector3.zAxis)
	local after = math.max(0, seconds - (away or last + LINGERS))
	return ship.push * after * after / 2 - ship.run * before * before
end

return table.freeze(AirstrikeRules)
