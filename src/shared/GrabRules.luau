--!strict

-- What a kaiju can pick up besides a car, for how long, and how whoever is in its fist
-- gets out again. The server knows where all of these are, so a client only ever names
-- one: whether it may be taken is worked out here, the same way on both sides, and the
-- server's answer is the one that counts. Every number here is provisional: nobody has
-- played with any of it.
local CarryRules = require(script.Parent.CarryRules)

local GrabRules = {}

export type Kind = "Commander" | "Helicopter" | "Tank" | "Buggy" | "Car" | "Building" | "Heart"

GrabRules.Kind = table.freeze({
	Commander = "Commander" :: "Commander",
	Helicopter = "Helicopter" :: "Helicopter",
	Tank = "Tank" :: "Tank",
	Buggy = "Buggy" :: "Buggy",
	Car = "Car" :: "Car",
	Building = "Building" :: "Building",
	-- Out of a core that is nearly broken (HeartRules).
	Heart = "Heart" :: "Heart",
})

-- What a lump of building goes by once it is in the hand, where a car has its kind.
GrabRules.Rubble = "Rubble"
-- One press of whoever is held, trying to get out.
GrabRules.RemoteName = "GrabWriggle"

GrabRules.Attribute = table.freeze({
	-- On a vehicle, and on a player: the server time from which it may be taken.
	RestsUntil = "NoGrabUntil",
	-- On a vehicle or a commander's body in the fist: the user id of the kaiju, which is
	-- KaijuLocator.AiUserId for the computer's. Absent when it is free.
	HeldBy = "HeldBy",
	-- Where the middle of it was when the fist closed.
	HeldFrom = "HeldFrom",
	-- How often whoever is in there has pressed.
	Wriggles = "Wriggles",
	-- On a vehicle on its way through the air.
	FlownFrom = "ThrownFrom",
	FlownVelocity = "ThrownVelocity",
	FlownAt = "ThrownAt",
	FlownSeconds = "ThrownSeconds",
	-- On the kaiju: what kind of thing it is holding.
	Holding = "Holding",
})

-- The middle of something low in the air, or of somebody on a roof, above the kaiju's
-- feet. A gunship on its usual circle is well over this.
GrabRules.RiseReach = 78
-- And of whatever is on wheels or tracks.
GrabRules.GroundReach = CarryRules.HeightReach
-- A roof this close over a commander's head and they are indoors, out of its reach.
GrabRules.RoofHeight = 12
-- How far round the kaiju to look for anything at all.
GrabRules.LookRadius = 180

-- From picking somebody up to them leaving the hand by itself, and the same for what has
-- nobody in it: long enough to carry it to somewhere worth throwing it at.
GrabRules.HoldSeconds = 3
GrabRules.EmptyHoldSeconds = 8
-- Between two times for the same commander or vehicle, from when it was let go.
GrabRules.RestSeconds = 20
-- And for somebody who has only just arrived.
GrabRules.NewSeconds = 5
-- From letting go of something big, or of somebody, to the next. A car is as it was.
GrabRules.BigCooldownSeconds = 8

-- Getting out. Three people with the gun everybody starts with do this much in about two
-- and a half seconds. One person has to hit the fist, or a weak spot. Guns that fire by
-- themselves free nobody: a city has so many that a kaiju could not hold on to anything
-- in one.
GrabRules.FreeDamage = 120
GrabRules.WrigglePresses = 8
-- Presses closer together than a thumb can manage are counted as one.
GrabRules.WriggleGap = 0.07

-- Commanders in or on a hub's free helicopter or buggy are left alone. Turn this on and
-- they can be taken like anybody who is driving.
GrabRules.TakesRiders = false

-- The computer's kaiju does it seldom, to somebody who has stayed too close, and says so
-- first. Then it reaches for the spot they were standing on, and whoever has got this far
-- from it is missed: a second's walk, with half a second to see it coming.
GrabRules.AiCloseSeconds = 2
GrabRules.AiReach = 66
GrabRules.AiRestSeconds = 25
GrabRules.AiWarnSeconds = 1.5
GrabRules.AiMissBy = 16
GrabRules.AiHoldSeconds = 1.5

export type Load = {
	splash: number,
	damage: number,
	structures: number,
	turretDamage: number,
	vehicleDamage: number,
	humanDamage: number,
}

local function load(
	splash: number,
	damage: number,
	structures: number,
	turretDamage: number,
	vehicleDamage: number
): Load
	return table.freeze({
		splash = splash,
		damage = damage,
		structures = structures,
		turretDamage = turretDamage,
		vehicleDamage = vehicleDamage,
		humanDamage = CarryRules.HumanDamage,
	})
end

-- What each does where it comes down. A car is 24, 15, 3, 190 and 130.
GrabRules.Loads = table.freeze({
	Tank = load(30, 22, 5, 260, 190),
	Helicopter = load(28, 19, 4, 230, 170),
	Buggy = load(25, 16, 3, 200, 140),
	Building = load(26, 17, 3, 200, 140),
}) :: { [string]: Load }

-- In studs: how much further off something may be and still be taken before what is less
-- fun to throw. Somebody inside counts as somebody, whatever they are sitting in.
local FUN: { [string]: number } = table.freeze({
	Commander = 18,
	Helicopter = 12,
	Tank = 12,
	Buggy = 12,
	Car = 0,
})

export type Thing = {
	kind: Kind,
	position: Vector3,
	crewed: boolean?,
}

-- How high above the feet the middle of something may be.
function GrabRules.HighestReach(kind: string, scale: number): number
	return if kind == "Commander" or kind == "Helicopter"
		then GrabRules.RiseReach * scale
		else GrabRules.GroundReach
end

-- `slack` is for whatever moved on while the message was on its way.
function GrabRules.CanReach(feet: Vector3, thing: Thing, scale: number, slack: number): boolean
	local offset = thing.position - feet
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= CarryRules.Reach + slack
		and offset.Y >= -GrabRules.GroundReach
		and offset.Y <= GrabRules.HighestReach(thing.kind, scale) + slack / 2
end

-- How good this is to pick up, against a car. Lower is better; nil is out of reach.
function GrabRules.Score(feet: Vector3, look: Vector3, thing: Thing, scale: number): number?
	if not GrabRules.CanReach(feet, thing, scale, 0) then
		return nil
	end
	local level = Vector3.new(thing.position.X, feet.Y, thing.position.Z)
	local score = CarryRules.Score(feet, look, level)
	if not score then
		return nil
	end
	return score - (if thing.crewed then FUN.Commander else FUN[thing.kind] or 0)
end

export type Facts = {
	kind: Kind,
	-- The kaiju has not evolved yet.
	young: boolean,
	-- Server times. `restsUntil` is the later of the thing's own and its driver's.
	now: number,
	restsUntil: number?,
	-- In a gun, under a roof, or riding something of a hub's.
	inside: boolean?,
	shielded: boolean?,
	-- In a hand or in the air already, or held still by something else.
	held: boolean?,
}

-- Why this one may not be taken, or nil.
function GrabRules.Problem(facts: Facts): string?
	if facts.held then
		return "held"
	elseif facts.inside then
		return "inside"
	elseif facts.shielded then
		return "shielded"
	elseif facts.young and facts.kind == "Tank" then
		return "too_heavy"
	elseif facts.restsUntil and facts.now < facts.restsUntil then
		return "resting"
	end
	return nil
end

-- What an attribute says, if it is a time at all.
function GrabRules.RestsUntil(value: any): number?
	return if type(value) == "number" and value == value then value else nil
end

-- How long the hand rests after letting go of something.
function GrabRules.Cooldown(kind: string, crewed: boolean?): number
	return if crewed
			or kind == "Tank"
			or kind == "Helicopter"
			or kind == "Commander"
		then GrabRules.BigCooldownSeconds
		else CarryRules.CooldownSeconds
end

function GrabRules.HoldFor(crewed: boolean?): number
	return if crewed then GrabRules.HoldSeconds else GrabRules.EmptyHoldSeconds
end

export type HoldFacts = {
	-- The round is on, and the kaiju stands there with the same body it took this with.
	kaijuFit: boolean,
	-- What it holds is still there, and whoever was in it still is.
	thingFit: boolean,
	-- Damage that players have done to the kaiju since, and whether anybody hit the fist
	-- or a weak spot.
	hurt: number,
	struck: boolean,
	wriggles: number,
	heldFor: number,
	holdFor: number,
}

-- Why the hand opens now, or nil while it stays shut. "Over" wants nothing from
-- anybody, "Freed" and "Wriggled" are a win for whoever was in it, "Thrown" is the end
-- of its time.
function GrabRules.Ends(facts: HoldFacts): string?
	if not facts.kaijuFit or not facts.thingFit then
		return "Over"
	elseif facts.struck or facts.hurt >= GrabRules.FreeDamage then
		return "Freed"
	elseif facts.wriggles >= GrabRules.WrigglePresses then
		return "Wriggled"
	elseif facts.heldFor >= facts.holdFor then
		return "Thrown"
	end
	return nil
end

-- Where something thrown is after this long.
function GrabRules.Along(
	from: Vector3,
	velocity: Vector3,
	gravity: number,
	elapsed: number
): Vector3
	return from + velocity * elapsed - Vector3.new(0, gravity * elapsed * elapsed / 2, 0)
end

-- How far over it has tumbled by then, in radians. Something heavy goes over slowly, and
-- it starts from standing still in the hand.
function GrabRules.Tumble(kind: string, elapsed: number): number
	return elapsed * (if kind == "Tank" then 3.2 else 4.6)
end

-- How a thing is named in a request. Everything in it is made up until it is looked up.
local LONGEST_ID = 120
local PREFIX = table.freeze({
	C = "Commander",
	V = "Vehicle",
	B = "Structure",
	M = "Chunk",
	H = "Heart",
})

export type Named = { what: string, id: string, index: number? }

function GrabRules.CommanderId(userId: number): string
	return `C:{userId}`
end

function GrabRules.VehicleId(vehicleId: string): string
	return `V:{vehicleId}`
end

function GrabRules.StructureId(structureId: string): string
	return `B:{structureId}`
end

function GrabRules.HeartId(structureId: string): string
	return `H:{structureId}`
end

function GrabRules.ChunkId(towerId: string, index: number): string
	return `M:{index}:{towerId}`
end

function GrabRules.Parse(value: any): Named?
	if type(value) ~= "string" or #value < 3 or #value > LONGEST_ID then
		return nil
	end
	local what = PREFIX[string.sub(value, 1, 1)]
	if not what or string.sub(value, 2, 2) ~= ":" then
		return nil
	end
	local rest = string.sub(value, 3)
	if what ~= "Chunk" then
		return { what = what, id = rest }
	end
	local index, id = string.match(rest, "^(%d%d?):(.+)$")
	if not index or not id then
		return nil
	end
	return { what = what, id = id, index = tonumber(index) }
end

-- The computer's kaiju keeps count of how long somebody has been this close. Returns
-- when they came near, or nil once they have gone.
function GrabRules.CloseSince(since: number?, distance: number, now: number): number?
	if distance > GrabRules.AiReach then
		return nil
	end
	return since or now
end

function GrabRules.AiMisses(warnedAt: Vector3, at: Vector3): boolean
	return (at - warnedAt).Magnitude > GrabRules.AiMissBy
end

function GrabRules.AiWants(since: number?, lastAt: number, now: number): boolean
	return since ~= nil
		and now - since >= GrabRules.AiCloseSeconds
		and now - lastAt >= GrabRules.AiRestSeconds
end

return table.freeze(GrabRules)
