--!strict

-- How far a commander is sent when something enormous hits them. Only the kaiju's
-- own blows do this, and one kind of its grown young. Everything else knocks a
-- commander down where they stand, so that a flight stays something to laugh about.
-- All speeds are provisional.
local LaunchRules = {}

-- On a body that is being thrown about but is still in the fight: how fast it was
-- sent. Its owner's device does the throwing. Absent once it is back on its feet.
LaunchRules.TumbleAttribute = "Tumble"
-- On a body that was knocked out by such a blow: where it was standing.
LaunchRules.FlungAttribute = "FlungFrom"
-- On the same body, once it has come to rest and should be seen no more.
LaunchRules.GoneAttribute = "FlungGone"

-- On a body that was thrown clear of a crash and lives: where that was. It is there while
-- they are in the air, and their flight is measured like the other kind.
LaunchRules.ClearedAttribute = "ClearedFrom"

-- Either of the first two, so nothing else may move or turn it.
function LaunchRules.IsFlying(character: Instance?): boolean
	return character ~= nil
		and (
			character:GetAttribute(LaunchRules.TumbleAttribute) ~= nil
			or character:GetAttribute(LaunchRules.FlungAttribute) ~= nil
		)
end

-- Nothing is ever thrown faster than this, whatever the numbers below say. Only a round
-- of MEGA FLING goes past it (RoundTwist.FlingTimes).
LaunchRules.MaximumSpeed = 200

-- A thrown survivor is limp for at least this long, and never longer than that.
LaunchRules.ShortestTumble = 0.8
LaunchRules.LongestTumble = 1.7
-- However it goes, a flight is over after this long. A body that lies still is done sooner.
LaunchRules.LongestFlight = 6
-- All of these are for Earth. Where less pulls at a body it stays up for longer, but nobody
-- waits more than this many times as long (Longest).
LaunchRules.Gravity = 196.2
LaunchRules.MostStretch = 2
-- Slower than this and a body has come to rest.
LaunchRules.RestingSpeed = 10

function LaunchRules.Longest(seconds: number, gravity: number): number
	return seconds * math.clamp(LaunchRules.Gravity / gravity, 1, LaunchRules.MostStretch)
end

export type Kind = { out: number, up: number, hurtOut: number, hurtUp: number }

-- `out` and `up` for a knock-out, `hurtOut` and `hurtUp` for somebody who lives.
-- With no speed for the living, the blow leaves them on their feet.
LaunchRules.Kinds = table.freeze({
	-- Up and over the rooftops.
	Smash = { out = 118, up = 128, hurtOut = 62, hurtUp = 72 },
	-- Like a ball off a boot: long and low.
	Charge = { out = 162, up = 92, hurtOut = 82, hurtUp = 56 },
	-- Along the beam.
	Beam = { out = 134, up = 74, hurtOut = 60, hurtUp = 44 },
	Clap = { out = 138, up = 112, hurtOut = 118, hurtUp = 78 },
	Whirlpool = { out = 116, up = 142, hurtOut = 104, hurtUp = 82 },
	-- Hung in the air, then dashed down: most of the way back up again.
	Lift = { out = 92, up = 150, hurtOut = 92, hurtUp = 74 },
	-- The wave of air that goes out after every one of those (ShoveRules).
	Shove = { out = 122, up = 84, hurtOut = 100, hurtUp = 62 },
	Boulder = { out = 96, up = 124, hurtOut = 52, hurtUp = 68 },
	-- Out of its hand, from up beside its head: the furthest anybody goes.
	Throw = { out = 158, up = 98, hurtOut = 70, hurtUp = 64 },
	-- Off its back, where they had been hanging on (ClimbRules).
	Buck = { out = 146, up = 110, hurtOut = 112, hurtUp = 94 },
	-- The ground itself jumps.
	Quake = { out = 96, up = 150, hurtOut = 98, hurtUp = 90 },
	-- Walked into. It only sends somebody flying if it finishes them.
	Kick = { out = 112, up = 84, hurtOut = 0, hurtUp = 0 },
	-- Run into. Off to one side and over the parked cars.
	Ram = { out = 146, up = 88, hurtOut = 96, hurtUp = 58 },
	-- The sea, bursting in through a broken dome.
	Flood = { out = 124, up = 84, hurtOut = 92, hurtUp = 66 },
	-- The air of a whole city, leaving through one hole in the glass on the moon.
	Vacuum = { out = 158, up = 96, hurtOut = 140, hurtUp = 78 },
	-- The bolt of a grown Galewing, which is a gust as much as a spark.
	Gust = { out = 98, up = 90, hurtOut = 54, hurtUp = 60 },
	-- Out of a gun or a vehicle the kaiju has just wrecked.
	Eject = { out = 0, up = 0, hurtOut = 44, hurtUp = 92 },
} :: { [string]: Kind })

-- The velocity a blow from `from` gives a body at `at`. `ahead` is used when one is
-- right on top of the other. Nil when the blow does not throw anybody.
function LaunchRules.Velocity(
	kind: string,
	from: Vector3,
	at: Vector3,
	ahead: Vector3,
	knockedOut: boolean
): Vector3?
	local speeds = LaunchRules.Kinds[kind]
	assert(speeds, `Unknown kind of launch: {kind}`)
	local out = if knockedOut then speeds.out else speeds.hurtOut
	local up = if knockedOut then speeds.up else speeds.hurtUp
	if out <= 0 and up <= 0 then
		return nil
	end
	local away = Vector3.new(at.X - from.X, 0, at.Z - from.Z)
	if away.Magnitude < 0.5 then
		away = Vector3.new(ahead.X, 0, ahead.Z)
	end
	if away.Magnitude < 0.01 then
		away = Vector3.new(0, 0, 1)
	end
	local velocity = away.Unit * out + Vector3.new(0, up, 0)
	if velocity.Magnitude > LaunchRules.MaximumSpeed then
		velocity = velocity.Unit * LaunchRules.MaximumSpeed
	end
	return velocity
end

-- Which ways a knock-out may go, in degrees off straight away from the blow. The first
-- that is good enough wins, so it only turns when a building is in the way.
LaunchRules.Turns = table.freeze({ 0, 22, -22, 45, -45 })
-- How much longer, as a share of the whole flight, before turning further is worth it.
LaunchRules.WorthTurning = 0.12

-- How high a throw goes and how far along flat ground.
function LaunchRules.Arc(velocity: Vector3, gravity: number): (number, number)
	local seconds = velocity.Y / gravity
	local along = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	return velocity.Y * seconds / 2, along * seconds * 2
end

-- Head over heels in the direction of flight.
function LaunchRules.Spin(velocity: Vector3, turnsPerSecond: number): Vector3
	local flat = Vector3.new(velocity.X, 0, velocity.Z)
	if flat.Magnitude < 0.01 then
		flat = Vector3.new(0, 0, 1)
	end
	return Vector3.new(flat.Z, 0, -flat.X).Unit * turnsPerSecond * math.pi * 2
end

-- How far a flight went, along the ground: up and down again is not a distance.
function LaunchRules.Distance(from: Vector3, to: Vector3): number
	return math.floor(Vector3.new(to.X - from.X, 0, to.Z - from.Z).Magnitude + 0.5)
end

return table.freeze(LaunchRules)
