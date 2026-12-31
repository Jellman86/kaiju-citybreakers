--!strict

-- What one lookout knows about the kaiju: a tank, an aircraft, a robot or a gun.
-- Each has a mind of its own. It fills with awareness while it can see the kaiju, it
-- goes to look at what it heard or was told of, and it forgets. Plain values in,
-- decisions out: no services and no clock, so every rule can be tested outside Roblox.
-- The numbers are in Config.Perception.
local PerceptionRules = {}

-- Patrol: knows nothing. Curious: something was seen or heard, and it goes to look.
-- Alert: sees the kaiju and fights it. Searching: has lost it, and looks around the
-- last place it knows of.
export type State = "Patrol" | "Curious" | "Alert" | "Searching"

export type Mind = {
	state: State,
	-- 0 to 1. Full is what makes it Alert.
	awareness: number,
	-- Where IT believes the kaiju is, and which way that was going when last in view.
	place: Vector3?,
	heading: Vector3,
	-- Whether the kaiju was in view the last time it looked.
	isVisible: boolean,
	seenAt: number,
	stateAt: number,
	-- Which spot of its search it is at, and since when.
	step: number,
	stepAt: number,
	arrivedAt: number?,
	nextRadioAt: number,
}

export type Eyes = {
	sight: number,
	-- Half the width of what it sees, in degrees. 180 is all round.
	halfAngle: number,
}

export type Motion = { speed: number, isAttacking: boolean }

export type Look = {
	now: number,
	-- Since the last look.
	dt: number,
	isVisible: boolean,
	-- What Glimpse said, for as long as the kaiju is visible.
	rate: number,
	position: Vector3?,
	velocity: Vector3?,
	-- Whether it has got to the spot it was going to.
	hasArrived: boolean,
}

export type Tuning = {
	NoticeSeconds: number,
	NearStuds: number,
	NearRate: number,
	EdgeRate: number,
	ConeEdgeRate: number,
	BehindRate: number,
	StillRate: number,
	RunningRate: number,
	RunningSpeed: number,
	AttackingRate: number,
	LookingRate: number,
	AlertSightShare: number,
	DrainSeconds: number,
	CuriousAt: number,
	SearchAwareness: number,
	LoseSeconds: number,
	LookAroundSeconds: number,
	SpotSeconds: number,
	CuriousSeconds: number,
	SearchSeconds: number,
	SearchRingStuds: number,
	RadioDelaySeconds: number,
	RadioRepeatSeconds: number,
	GunReactionNearSeconds: number,
	GunReactionFarSeconds: number,
	GunReadySeconds: number,
	GunHitSeconds: number,
	HelpAfterSeconds: number,
	FightGapSeconds: number,
}

-- An attack on one city or town, for as long as it goes on.
export type Fight = {
	placeId: string,
	since: number,
	lastAt: number,
	-- Where the last of it was seen or heard.
	position: Vector3,
}

PerceptionRules.Attribute = table.freeze({
	-- On a unit or a gun.
	Awareness = "Awareness",
	State = "AwareState",
	-- On the kaiju's player: how many are Alert, and how far on the next one is.
	SeenBy = "SeenBy",
	Noticing = "Noticing",
})

local HORIZONTAL = Vector3.new(1, 0, 1)
local GOLDEN_ANGLE = math.rad(137.5)

local function lerp(from: number, to: number, share: number): number
	return from + (to - from) * math.clamp(share, 0, 1)
end

function PerceptionRules.New(now: number): Mind
	return {
		state = "Patrol",
		awareness = 0,
		place = nil,
		heading = Vector3.zero,
		isVisible = false,
		seenAt = -math.huge,
		stateAt = now,
		step = 0,
		stepAt = now,
		arrivedAt = nil,
		nextRadioAt = -math.huge,
	}
end

-- What it watches with. Whoever is already fighting turns to follow, and holds on to
-- what it has a little further out.
function PerceptionRules.Eyes(mind: Mind, sight: number, halfAngle: number, tuning: Tuning): Eyes
	return if mind.state == "Alert"
		then { sight = sight * tuning.AlertSightShare, halfAngle = 180 }
		else { sight = sight, halfAngle = halfAngle }
end

-- How fast awareness would fill, each second, if nothing were in the way. Nought when
-- the kaiju is too far away or behind it, and then there is no need to look for walls.
function PerceptionRules.Glimpse(
	eye: Vector3,
	facing: Vector3,
	target: Vector3,
	eyes: Eyes,
	motion: Motion,
	tuning: Tuning
): number
	local offset = (target - eye) * HORIZONTAL
	local distance = offset.Magnitude
	if distance ~= distance or distance > eyes.sight then
		return 0
	end
	local forward = facing * HORIZONTAL
	local angle = 0
	if distance > 1 and forward.Magnitude > 0.01 then
		angle = math.deg(math.acos(math.clamp(forward.Unit:Dot(offset.Unit), -1, 1)))
	end
	local isInCone = angle <= eyes.halfAngle
	-- It is a giant: this near, nobody needs to be looking.
	if not isInCone and distance > tuning.NearStuds then
		return 0
	end
	local byDistance = lerp(
		tuning.NearRate,
		tuning.EdgeRate,
		(distance - tuning.NearStuds) / math.max(eyes.sight - tuning.NearStuds, 1)
	)
	local byAngle = if isInCone
		then lerp(1, tuning.ConeEdgeRate, angle / math.max(eyes.halfAngle, 1))
		else tuning.BehindRate
	local byMotion =
		lerp(tuning.StillRate, tuning.RunningRate, motion.speed / math.max(tuning.RunningSpeed, 1))
	local byAttack = if motion.isAttacking then tuning.AttackingRate else 1
	return byDistance * byAngle * byMotion * byAttack / tuning.NoticeSeconds
end

local function enter(mind: Mind, state: State, now: number)
	if mind.state ~= state then
		mind.state = state
		mind.stateAt = now
	end
	mind.step = 0
	mind.stepAt = now
	mind.arrivedAt = nil
end

local function forget(mind: Mind, now: number)
	enter(mind, "Patrol", now)
	mind.awareness = 0
	mind.place = nil
	mind.heading = Vector3.zero
	mind.isVisible = false
end

-- One look round. Never changes the mind it is given.
function PerceptionRules.Step(before: Mind, look: Look, tuning: Tuning): Mind
	local mind = table.clone(before)
	local now = look.now
	local position = look.position
	mind.isVisible = look.isVisible and position ~= nil
	if mind.isVisible then
		mind.seenAt = now
		-- Whoever already knows there is something is quicker to see it.
		local quicker = if mind.state == "Patrol" then 1 else tuning.LookingRate
		mind.awareness = math.min(1, mind.awareness + look.rate * quicker * look.dt)
		if mind.state ~= "Patrol" or mind.awareness >= tuning.CuriousAt then
			mind.place = position
			mind.heading = look.velocity or Vector3.zero
			-- A search that is given up here begins again from here.
			mind.step = 0
			mind.stepAt = now
			mind.arrivedAt = nil
		end
		if mind.awareness >= 1 then
			if mind.state ~= "Alert" then
				enter(mind, "Alert", now)
			end
		elseif mind.state == "Patrol" and mind.awareness >= tuning.CuriousAt then
			enter(mind, "Curious", now)
		end
		return mind
	end

	if mind.state == "Alert" then
		if now - mind.seenAt > tuning.LoseSeconds then
			enter(mind, "Searching", now)
			mind.awareness = tuning.SearchAwareness
		end
		return mind
	end
	mind.awareness -= look.dt / tuning.DrainSeconds
	if mind.state == "Patrol" then
		mind.awareness = math.max(0, mind.awareness)
		return mind
	end
	mind.awareness = math.max(tuning.CuriousAt, mind.awareness)
	if look.hasArrived and not mind.arrivedAt then
		mind.arrivedAt = now
	end
	local arrivedAt = mind.arrivedAt
	local hasLooked = arrivedAt ~= nil and now - arrivedAt > tuning.LookAroundSeconds
	if mind.state == "Curious" then
		if hasLooked or now - mind.stateAt > tuning.CuriousSeconds then
			forget(mind, now)
		end
	elseif now - mind.stateAt > tuning.SearchSeconds then
		forget(mind, now)
	elseif hasLooked or now - mind.stepAt > tuning.SpotSeconds then
		mind.step += 1
		mind.stepAt = now
		mind.arrivedAt = nil
	end
	return mind
end

-- Heard something at a place, or was told of one. That is all it knows: nobody becomes
-- Alert by ear or over the radio.
function PerceptionRules.Cue(before: Mind, place: Vector3, now: number, tuning: Tuning): Mind
	local mind = table.clone(before)
	if mind.state == "Alert" then
		-- It believes its own eyes first.
		if not mind.isVisible then
			mind.place = place
			mind.heading = Vector3.zero
		end
		return mind
	end
	if mind.isVisible and mind.state ~= "Patrol" then
		return mind
	end
	enter(mind, if mind.state == "Searching" then "Searching" else "Curious", now)
	-- Fresh news is worth a full search.
	mind.stateAt = now
	mind.awareness = math.max(mind.awareness, tuning.CuriousAt)
	mind.place = place
	mind.heading = Vector3.zero
	return mind
end

-- Being hit leaves no doubt, and shows where it came from.
function PerceptionRules.Hit(before: Mind, attacker: Vector3, now: number): Mind
	local mind = table.clone(before)
	if mind.state ~= "Alert" then
		enter(mind, "Alert", now)
	end
	mind.awareness = 1
	mind.seenAt = now
	if not mind.isVisible then
		mind.place = attacker
		mind.heading = Vector3.zero
	end
	return mind
end

-- Whether a noise that carries `reach` studs is heard from here.
function PerceptionRules.CanHear(ear: Vector3, noise: Vector3, reach: number): boolean
	return ((ear - noise) * HORIZONTAL).Magnitude <= reach
end

-- Whether it has watched the kaiju for long enough to tell the others where it is.
function PerceptionRules.ShouldRadio(mind: Mind, now: number, tuning: Tuning): boolean
	return mind.state == "Alert"
		and mind.isVisible
		and now - mind.stateAt >= tuning.RadioDelaySeconds
		and now >= mind.nextRadioAt
end

function PerceptionRules.Radioed(before: Mind, now: number, tuning: Tuning): Mind
	local mind = table.clone(before)
	mind.nextRadioAt = now + tuning.RadioRepeatSeconds
	return mind
end

-- Where it looks now: the place itself, then the way the kaiju was going, then round
-- about. `seed` sends every unit somewhere else, so that they spread out.
function PerceptionRules.SearchSpot(mind: Mind, seed: number, tuning: Tuning): Vector3?
	local place = mind.place
	if not place then
		return nil
	end
	if mind.step == 0 then
		return place
	end
	local ring = tuning.SearchRingStuds
	local heading = mind.heading * HORIZONTAL
	if mind.step == 1 and heading.Magnitude > 3 then
		return place + heading.Unit * ring * 1.4
	end
	local bearing = (seed * 2 + mind.step) * GOLDEN_ANGLE
	return place
		+ Vector3.new(math.cos(bearing), 0, math.sin(bearing))
			* ring
			* (0.8 + 0.25 * (mind.step % 3))
end

-- How long a gun nobody is sitting at takes to lay on a kaiju it has just seen. One
-- that was firing a moment ago, or has been hit, is wide awake.
function PerceptionRules.GunReaction(
	distance: number,
	range: number,
	sinceFired: number,
	sinceHit: number,
	tuning: Tuning
): number
	if sinceFired < tuning.GunReadySeconds or sinceHit < tuning.GunHitSeconds then
		return 0
	end
	return lerp(
		tuning.GunReactionNearSeconds,
		tuning.GunReactionFarSeconds,
		distance / math.max(range, 1)
	)
end

function PerceptionRules.NoteFight(
	before: Fight?,
	placeId: string,
	position: Vector3,
	now: number,
	tuning: Tuning
): Fight
	local goesOn = before
		and before.placeId == placeId
		and now - before.lastAt <= tuning.FightGapSeconds
	return {
		placeId = placeId,
		since = if before and goesOn then before.since else now,
		lastAt = now,
		position = position,
	}
end

-- Whether it has lasted long enough for another city to send somebody.
function PerceptionRules.NeedsHelp(fight: Fight?, now: number, tuning: Tuning): boolean
	return fight ~= nil
		and now - fight.since >= tuning.HelpAfterSeconds
		and now - fight.lastAt <= tuning.FightGapSeconds
end

-- To a tenth, so that an attribute changes ten times at most on the way up.
function PerceptionRules.Rounded(awareness: number): number
	return math.round(math.clamp(awareness, 0, 1) * 10) / 10
end

-- The one word for the kaiju's own player.
export type Word = "HIDDEN" | "NOTICED" | "SPOTTED"
function PerceptionRules.Word(seenBy: number, noticing: number, tuning: Tuning): Word
	return if seenBy > 0
		then "SPOTTED"
		elseif noticing >= tuning.CuriousAt - 0.01 then "NOTICED"
		else "HIDDEN"
end

return table.freeze(PerceptionRules)
