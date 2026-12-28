--!strict

-- Driving something into the kaiju on purpose. The vehicle is lost, the kaiju is hurt a
-- little and staggers, and whoever drove is thrown clear, alive. What counts is a run-up:
-- fast, pointed at the kaiju and held for a moment. Brushing against it, driving past it or
-- being walked into is no ram, and everything in here that says so is worked out by the
-- server from where the vehicle really was. All numbers are provisional.
local RamRules = {}

RamRules.RemoteName = "Ram"

RamRules.Attribute = table.freeze({
	-- On a vehicle that would ram the kaiju if it kept going.
	Ready = "RamReady",
	-- On a wreck that did. The kaiju did not break it and gets nothing for it.
	Wreck = "RamWreck",
})

-- `hold` is for one that needs a run-up of another length than the rest.
export type Craft = { bought: boolean, flies: boolean, hold: number? }
-- By archetype. Tanks are too slow, and that is on purpose.
RamRules.Craft = table.freeze({
	Recon = table.freeze({ bought = false, flies = false }),
	ArcadeHeli = table.freeze({ bought = false, flies = true }),
	Helicopter = table.freeze({ bought = true, flies = true }),
	-- It is there in under a second from where a run-up begins to count.
	Jet = table.freeze({ bought = true, flies = true, hold = 0.35 }),
} :: { [string]: Craft })

-- Studs a second. A buggy does 78, a helicopter 96, a gunship 84 and a jet up to 196 with
-- somebody at the stick.
RamRules.LeastSpeed = 45
-- From how far out a run-up counts, and how long it has to be held. Somebody in a gunship
-- they paid for is given longer to turn away.
RamRules.Range = 170
RamRules.HoldSeconds = 0.5
RamRules.BoughtHoldSeconds = 0.8
-- How far beside the kaiju's middle it may be pointed.
RamRules.Aside = 14
-- The kaiju's body lets a vehicle no nearer, so it is slower when they touch than it was.
RamRules.KeepSeconds = 0.45
-- Losing this share of its health on the way ends the run-up: the kaiju was quicker.
RamRules.SmashedShare = 0.15
RamRules.SmashedSeconds = 1.2

-- Half as wide as the kaiju's body is, before it has grown (KaijuRig), and how far in front
-- of its own middle a vehicle reaches.
RamRules.BodyRadius = 10
RamRules.Reach = 13
-- How far under its feet and over its head still counts.
RamRules.Under = 3
RamRules.Over = 8
-- Further off than that it may still come up or down to it during the run-up, by this much.
RamRules.Climb = 25

-- Shares of the kaiju's full health.
RamRules.FreeShare = 0.02
RamRules.BoughtShare = 0.03
RamRules.TiredShare = 0.015
RamRules.Points = 80
RamRules.TiredPoints = 40
-- So many by one player in a round, and the rest are worth less.
RamRules.FreshRams = 3
RamRules.StaggerSeconds = 1.3
-- After one, nobody can do it again for so long.
RamRules.RestSeconds = 10
-- A free vehicle that was rammed takes this many times as long to come back.
RamRules.RespawnTimes = 2

-- How whoever drove it leaves: to one side and a little back, high over the roofs.
RamRules.Out = 130
RamRules.Up = 150
RamRules.Veer = math.rad(105)
-- On the moon nobody is in the air for longer than this either.
RamRules.FlightSeconds = 3
-- Limp for as long as it takes to come down, and no longer than this.
RamRules.LongestTumble = 3.8
-- More than any throw can do, so nobody's device can claim more.
RamRules.FurthestMetres = 600

-- The computer's kaiju answers one in this many with its fist.
RamRules.AnswerOneIn = 3
-- Its fist needs this long to get there, and reaches this far.
RamRules.AnswerSeconds = 0.4
RamRules.AnswerReach = 48

local SAMPLE_SECONDS = 0.12
local OLDEST_SAMPLE = 0.3
-- Nothing moves like this. It has been put somewhere else.
local JUMP_SPEED = 220
local JUMP_SLACK = 12

function RamRules.CraftOf(archetype: any): Craft?
	return if type(archetype) == "string" then RamRules.Craft[archetype] else nil
end

function RamRules.HoldFor(craft: Craft): number
	return craft.hold or (if craft.bought then RamRules.BoughtHoldSeconds else RamRules.HoldSeconds)
end

-- What `earlier` rams by the same player leave this one worth.
function RamRules.Worth(craft: Craft, earlier: number): (number, number)
	if earlier >= RamRules.FreshRams then
		return RamRules.TiredShare, RamRules.TiredPoints
	end
	return if craft.bought then RamRules.BoughtShare else RamRules.FreeShare, RamRules.Points
end

-- Where the kaiju is: the middle of its body, how wide that is, its feet and its head.
export type Target = { middle: Vector3, radius: number, feet: number, head: number }

-- One vehicle's run-up, from one look to the next.
export type Track = {
	places: { { at: Vector3, when: number } },
	heldFor: number,
	lookedAt: number,
	linedAt: number,
	barredUntil: number,
	health: number,
	heading: Vector3,
}

function RamRules.Track(now: number, health: number): Track
	return {
		places = {},
		heldFor = 0,
		lookedAt = now,
		linedAt = -math.huge,
		barredUntil = -math.huge,
		health = health,
		heading = Vector3.zero,
	}
end

function RamRules.Reset(track: Track)
	table.clear(track.places)
	track.heldFor = 0
	track.linedAt = -math.huge
end

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

-- Between its feet and its head. Whoever jumps over a buggy is not hit by it.
function RamRules.IsLevel(at: Vector3, target: Target): boolean
	return at.Y >= target.feet - RamRules.Under and at.Y <= target.head + RamRules.Over
end

-- Whether it is going fast enough, at the kaiju.
function RamRules.IsLined(at: Vector3, velocity: Vector3, target: Target): boolean
	local way = flat(velocity)
	local offset = flat(target.middle - at)
	if way.Magnitude < RamRules.LeastSpeed or offset.Magnitude > RamRules.Range then
		return false
	elseif at.Y < target.feet - RamRules.Climb or at.Y > target.head + RamRules.Climb then
		return false
	end
	local along = offset:Dot(way.Unit)
	if along <= 0 then
		return false
	end
	return (offset - way.Unit * along).Magnitude <= target.radius + RamRules.Aside
end

-- Call it as often as the vehicle is looked at. True while hitting the kaiju would be a ram.
function RamRules.Look(
	track: Track,
	now: number,
	at: Vector3,
	health: number,
	maxHealth: number,
	target: Target,
	hold: number
): boolean
	local passed = math.clamp(now - track.lookedAt, 0, 0.2)
	track.lookedAt = now
	if track.health - health >= maxHealth * RamRules.SmashedShare then
		track.barredUntil = now + RamRules.SmashedSeconds
		track.health = health
		RamRules.Reset(track)
	elseif track.heldFor <= 0 or health > track.health then
		-- Only what it loses during the run-up counts.
		track.health = health
	end

	local places = track.places
	local last = places[#places]
	if last and (at - last.at).Magnitude > JUMP_SPEED * (now - last.when) + JUMP_SLACK then
		RamRules.Reset(track)
	end
	table.insert(places, { at = at, when = now })
	while #places > 2 and now - places[2].when >= SAMPLE_SECONDS do
		table.remove(places, 1)
	end
	local first = places[1]
	local span = now - first.when
	if span >= SAMPLE_SECONDS and span <= OLDEST_SAMPLE + 0.2 then
		local velocity = (at - first.at) / span
		if RamRules.IsLined(at, velocity, target) then
			track.heldFor += passed
			track.linedAt = now
			track.heading = flat(velocity).Unit
		end
	end
	if now - track.linedAt > RamRules.KeepSeconds then
		track.heldFor = 0
	end
	return track.heldFor >= hold and now >= track.barredUntil
end

-- How far it still is from touching the kaiju's body.
function RamRules.Gap(at: Vector3, target: Target): number
	return flat(target.middle - at).Magnitude - target.radius - RamRules.Reach
end

-- How whoever drove it is thrown: off to the side of the kaiju they were already on.
function RamRules.Throw(heading: Vector3, at: Vector3, middle: Vector3, gravity: number): Vector3
	local way = flat(heading)
	way = if way.Magnitude > 0.01 then way.Unit else Vector3.zAxis
	local offset = flat(at - middle)
	local right = Vector3.new(-way.Z, 0, way.X)
	local side = if offset:Dot(right) < 0 then -1 else 1
	local out = way * math.cos(RamRules.Veer) + right * (side * math.sin(RamRules.Veer))
	return out * RamRules.Out
		+ Vector3.new(0, math.min(RamRules.Up, gravity * RamRules.FlightSeconds / 2), 0)
end

return table.freeze(RamRules)
