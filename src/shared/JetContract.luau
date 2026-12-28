--!strict

-- A jet that a commander buys at an open airbase and flies (JetFlight): what it costs and
-- carries, what the server believes about where it is, and what its missiles can take hold of.
-- The client flies it and looks for a lock; the server asks the same questions again before
-- anything is hurt. No Roblox services. All numbers are provisional.
local JetFlight = require(script.Parent.JetFlight)

local JetContract = {}

-- What VehicleContract.PlayerKindAttribute says while somebody flies one.
JetContract.Kind = "Jet"
JetContract.PromptName = "JetPrompt"
-- The stand at an airbase where one is bought.
JetContract.StandTag = "JetStand"
-- On the jet: goes up by one each time something shoves it.
JetContract.KnockAttribute = "JetKnocks"
-- On the jet: goes up by one each time its missiles really go.
JetContract.SalvoAttribute = "JetSalvos"
-- On a player, by their own device: how far they are with learning to fly (GuideRules).
JetContract.LessonAttribute = "JetLesson"
-- On a player: the stick pushed up is nose up, for whoever wants it so.
JetContract.FlipAttribute = "FlipFlying"

JetContract.Cost = 120
JetContract.Health = 150
-- Two of them for a city at a time, whoever flies them, and one that is lost is not made up for
-- at once.
JetContract.PerBase = 2
JetContract.RestSeconds = 20
-- How near its stand somebody has to be to climb in.
JetContract.Reach = 18
-- The top of the sky, over the highest ground of each map: clear of Storm Peak by a turn, and as
-- much room over the moon, which lies higher than the sea.
JetContract.Ceilings = table.freeze({ island = 820, deep = 640, moon = 860 })

JetContract.Gun = table.freeze({
	seconds = 0.14,
	damage = 10,
	kaijuShare = 2,
	-- Studs a second on top of its own speed, and for how long.
	speed = 760,
	life = 0.7,
	-- Either side of the nose.
	muzzle = Vector3.new(3.2, -1, -14),
})
JetContract.Missile = table.freeze({
	seconds = 6,
	kaijuDamage = 140,
	unitDamage = 80,
	splash = 18,
	speed = 330,
	near = 70,
	far = 560,
	-- How far off the nose something may be, and how long it has to be kept there.
	degrees = 24,
	holdSeconds = 0.8,
	-- The server saw it a moment later than the pilot did.
	slack = 1.7,
	-- Something in the way for no longer than this does not end a lock.
	graceSeconds = 0.4,
})

-- How far beyond the edge of the map one may be on its way round again.
JetContract.Outside = 330
-- It has come as near as this to the middle of the kaiju's body, in its widths.
JetContract.Touch = 9

-- How much further it may still have gone, going by the last thing the server heard of it.
export type Allowance = { room: number, at: number }
local FASTEST = JetFlight.Top * 1.2
local LOAN = 8

function JetContract.Allow(now: number): Allowance
	return { room = FASTEST * 0.4, at = now }
end

-- Whether it can be where its pilot says it is. What is not used is saved up, for messages that
-- come late, but never more than a second's worth.
function JetContract.CanBe(allowance: Allowance, from: Vector3, to: Vector3, now: number): boolean
	allowance.room = math.min(allowance.room + FASTEST * math.max(0, now - allowance.at), FASTEST)
	allowance.at = now
	local gone = (to - from).Magnitude
	if gone ~= gone or gone > allowance.room + LOAN then
		return false
	end
	allowance.room -= gone
	return true
end

-- How well it can be locked on to from here: 1 is right on the nose, and nil is not at all.
function JetContract.Aim(frame: CFrame, target: Vector3, slack: number?): number?
	local missile = JetContract.Missile
	local offset = target - frame.Position
	local distance = offset.Magnitude
	if distance ~= distance or distance < missile.near / (slack or 1) then
		return nil
	elseif distance > missile.far * math.min(slack or 1, 1.2) then
		return nil
	end
	local off = math.acos(math.clamp(frame.LookVector:Dot(offset / distance), -1, 1))
	local widest = math.rad(missile.degrees) * (slack or 1)
	return if off > widest then nil else 1 - off / widest
end

-- What a pilot's missiles are taking hold of, and for how many seconds they have been at it.
export type Lock = { target: any, held: number, lostFor: number }

function JetContract.NoLock(): Lock
	return { target = nil, held = 0, lostFor = 0 }
end

-- One look further: `seen` is what is on the nose now, or nil. Whether it has it, afterwards.
function JetContract.Track(lock: Lock, seen: any, dt: number): boolean
	local missile = JetContract.Missile
	if seen ~= nil and seen == lock.target then
		lock.held = math.min(missile.holdSeconds, lock.held + dt)
		lock.lostFor = 0
	elseif seen ~= nil and (lock.target == nil or lock.lostFor + dt > missile.graceSeconds) then
		lock.target, lock.held, lock.lostFor = seen, 0, 0
	else
		lock.lostFor += dt
		if lock.lostFor > missile.graceSeconds then
			lock.target, lock.held = nil, 0
		end
	end
	return lock.target ~= nil and lock.held >= missile.holdSeconds - 1e-6
end

-- Where the gun has to point to meet something that moves, or nil when it is out of reach.
function JetContract.Lead(from: Vector3, pace: number, goal: Vector3, way: Vector3): Vector3?
	local gun = JetContract.Gun
	local speed = gun.speed + pace
	local seconds = (goal - from).Magnitude / speed
	-- Twice over is as near as anybody can see.
	seconds = (goal + way * seconds - from).Magnitude / speed
	return if seconds > gun.life then nil else goal + way * seconds
end

-- Why nobody can get into one here now, or nil. `out` is how many of the base's are up with a
-- commander in them.
function JetContract.Problem(
	isOpen: boolean,
	isRested: boolean,
	out: number,
	points: number
): string?
	if not isOpen then
		return "Closed"
	elseif out >= JetContract.PerBase or not isRested then
		return "None"
	elseif points < JetContract.Cost then
		return "Points"
	end
	return nil
end

return table.freeze(JetContract)
