--!strict

-- What somebody can still do while they are being thrown across the city (LaunchRules):
-- lean on the air to bend their flight, and, if it takes them past the kaiju's back, grab
-- hold of it. A few knock-outs right beside the kaiju go up and over it and not straight
-- away, so that a good steer makes it. Whoever does is not knocked out after all. All
-- numbers are provisional, because nobody has played with this (docs/DECISIONS.md says how
-- to tell whether it is any good).
local LaunchRules = require(script.Parent.LaunchRules)

local FlightRules = {}

-- To the server, a direction to steer in, or the word below.
FlightRules.RemoteName = "FlightControl"
FlightRules.Grab = "Grab"
-- Sent no more often than this, and again after so long although nothing has changed.
FlightRules.SendSeconds = 0.07
FlightRules.RepeatSeconds = 0.25
FlightRules.LeastSeconds = 0.025

FlightRules.Attribute = table.freeze({
	-- On a body in the air: they are as good as knocked out, but can still save themselves.
	Chance = "LastChance",
	-- On a body that did: when, by the server's clock.
	Saved = "SavedAt",
	-- On a body that has had its one chance. It goes with the body, so whoever comes back
	-- has another.
	Used = "ChanceUsed",
})

-- As a share of what they weigh. On the moon a flight lasts longer and bends as much.
FlightRules.SteerShare = 0.2
-- With a chance to save themselves they hang in the air a little, for time to steer in.
FlightRules.ChanceGravity = 110
FlightRules.ChanceSteerShare = 0.36

-- From the glow on its back to the middle of a body.
FlightRules.Reach = 50
-- The button is there a little before that.
FlightRules.Early = 14
-- How long after passing it a press still counts, and how long before.
FlightRules.GraceSeconds = 0.6
FlightRules.KeepSeconds = 0.6
-- Unsteered, they go past it at this distance, which is just too far.
FlightRules.Miss = 74
-- They come down on it from this far above.
FlightRules.Clear = 40
-- Whoever would have to go faster than this along the ground is too far away.
FlightRules.MostOut = 90
-- It may walk on in the meantime. This far is allowed for.
FlightRules.MostLead = 80
FlightRules.LongestChance = 5

-- Near its back, whoever steers roughly that way is helped the rest of it.
FlightRules.HelpRange = 125
FlightRules.HelpShare = 0.6
FlightRules.HelpAngle = math.cos(math.rad(70))
local HELP_RATE = 3
local LEAST_LEFT = 0.3
local LEAST_STEER = 0.25

-- What they have left of their health when they get there.
FlightRules.SpareHealth = 1
FlightRules.SavedShare = 0.35

-- More than the air, their own weight and their loose limbs can explain, so they have hit
-- something.
local KNOCK = 36

-- Blows from close by. Whoever is thrown out of its hand, rammed, or hit from far away is
-- on their way across the city and stays that way.
FlightRules.Kinds = table.freeze({
	Smash = true,
	Kick = true,
	Clap = true,
	Quake = true,
	Lift = true,
} :: { [string]: boolean })

local function flat(vector: Vector3): Vector3
	return Vector3.new(vector.X, 0, vector.Z)
end

export type Blow = {
	kind: string,
	-- On their own feet or in the air, and nothing has hold of them.
	isFree: boolean,
	-- They have had their chance since they last came back.
	hasUsed: boolean,
	-- The kaiju is there, and nobody else has the last place on its back. Whoever has only
	-- just been on it has to wait (ClimbRules), so nobody goes straight back up.
	mayHold: boolean,
}

-- Whether a blow that knocks them out leaves them a chance.
function FlightRules.MayHave(blow: Blow): boolean
	return FlightRules.Kinds[blow.kind] == true
		and blow.isFree
		and not blow.hasUsed
		and blow.mayHold
end

function FlightRules.Weight(gravity: number): number
	return math.min(gravity, FlightRules.ChanceGravity)
end

export type Plan = { velocity: Vector3, seconds: number, goal: Vector3 }

-- A throw from `at` that goes up over the kaiju and comes down past its back, on one side
-- (1) or the other (-1). Nil if that is too far away.
function FlightRules.Plan(
	at: Vector3,
	back: Vector3,
	backVelocity: Vector3,
	side: number,
	gravity: number
): Plan?
	local weight = FlightRules.Weight(gravity)
	local higher = back.Y - at.Y
	local rise = math.max(higher, 0) + FlightRules.Clear
	local up = math.sqrt(2 * weight * rise)
	local seconds = up / weight + math.sqrt(2 * (rise - higher) / weight)
	local lead = flat(backVelocity) * seconds
	if lead.Magnitude > FlightRules.MostLead then
		lead = lead.Unit * FlightRules.MostLead
	end
	local there = back + lead
	local along = flat(there - at)
	along = if along.Magnitude > 0.5 then along.Unit else Vector3.new(0, 0, 1)
	local goal = there + Vector3.new(-along.Z, 0, along.X) * (side * FlightRules.Miss)
	local out = flat(goal - at) / seconds
	local velocity = out + Vector3.new(0, up, 0)
	if out.Magnitude > FlightRules.MostOut or velocity.Magnitude > LaunchRules.MaximumSpeed then
		return nil
	end
	return { velocity = velocity, seconds = seconds, goal = goal }
end

-- Where that throw has taken them by then, if nobody steers.
function FlightRules.At(plan: Plan, from: Vector3, elapsed: number, gravity: number): Vector3
	return from
		+ plan.velocity * elapsed
		- Vector3.new(0, FlightRules.Weight(gravity) * elapsed * elapsed / 2, 0)
end

-- What a stick pushed right and forward means in the world, seen the way they see it. Never
-- longer than 1. `up` is for a view from straight above.
function FlightRules.Way(stick: Vector2, look: Vector3, right: Vector3, up: Vector3): Vector3
	local ahead = if flat(look).Magnitude > 0.2 then flat(look).Unit else flat(up)
	local across = flat(right)
	ahead = if ahead.Magnitude > 0.01 then ahead.Unit else Vector3.new(0, 0, -1)
	across = if across.Magnitude > 0.01 then across.Unit else Vector3.new(1, 0, 0)
	local way = ahead * stick.Y + across * stick.X
	if way.Magnitude < LEAST_STEER then
		return Vector3.new(0, 0, 0)
	end
	return if way.Magnitude > 1 then way.Unit else way
end

-- What a player's device sent, made safe: along the ground and never longer than 1.
function FlightRules.Clean(value: Vector3): Vector3
	local way = flat(value)
	local length = way.Magnitude
	if length ~= length or length == math.huge then
		return Vector3.new(0, 0, 0)
	end
	return if length > 1 then way / length else way
end

-- How they speed up along the ground. `back` is the kaiju's, for whoever may grab it.
function FlightRules.Push(
	way: Vector3,
	position: Vector3,
	velocity: Vector3,
	gravity: number,
	hasChance: boolean,
	back: Vector3?
): Vector3
	local weight = FlightRules.Weight(gravity)
	local push = if hasChance
		then way * (FlightRules.ChanceSteerShare * weight)
		else way * (FlightRules.SteerShare * gravity)
	if not back or way.Magnitude < LEAST_STEER then
		return push
	end
	local offset = flat(back - position)
	local distance = offset.Magnitude
	if
		distance > FlightRules.HelpRange
		or position.Y < back.Y - FlightRules.Reach
		or (distance > 1 and way.Unit:Dot(offset.Unit) < FlightRules.HelpAngle)
	then
		return push
	end
	-- As fast as takes them there by the time they have come down to it. It goes by where the
	-- back is now, so a kaiju that runs for it can leave them behind.
	local higher = math.max(0, position.Y - back.Y)
	local falls = hasChance and weight or gravity
	local left = (velocity.Y + math.sqrt(velocity.Y * velocity.Y + 2 * falls * higher)) / falls
	local wanted = offset / math.max(left, LEAST_LEFT)
	local help = (wanted - flat(velocity)) * HELP_RATE
	local most = FlightRules.HelpShare * weight
	return if help.Magnitude > most then help.Unit * most else help
end

function FlightRules.IsNear(position: Vector3, back: Vector3, more: number?): boolean
	return (position - back).Magnitude <= FlightRules.Reach + (more or 0)
end

-- The same for whoever has a chance to save themselves. Those hit right beside it go past
-- its back on the way up as well, before they have done anything to earn it.
function FlightRules.IsWithin(
	position: Vector3,
	velocity: Vector3,
	back: Vector3,
	more: number?
): boolean
	return velocity.Y <= 0 and FlightRules.IsNear(position, back, more)
end

-- A press counts if it came near enough to the moment they were near enough.
function FlightRules.Catches(sinceNear: number, sincePressed: number): boolean
	return sinceNear <= FlightRules.GraceSeconds and sincePressed <= FlightRules.KeepSeconds
end

export type State = {
	elapsed: number,
	sinceNear: number,
	-- It has hit something, and the flight is done.
	struck: boolean,
	position: Vector3,
	velocity: Vector3,
	back: Vector3,
}

-- Whether the chance has gone. The sooner that is said, the sooner they are back.
function FlightRules.IsOver(state: State): boolean
	if state.elapsed > FlightRules.LongestChance then
		return true
	elseif state.sinceNear <= FlightRules.GraceSeconds then
		return false
	end
	return state.struck
		or (state.velocity.Y < 0 and state.position.Y < state.back.Y - FlightRules.Reach)
end

-- Whether a body has hit something between two looks at it.
function FlightRules.Struck(
	before: Vector3,
	now: Vector3,
	seconds: number,
	gravity: number
): boolean
	return (now - before).Magnitude > KNOCK + gravity * 1.6 * seconds
end

return table.freeze(FlightRules)
