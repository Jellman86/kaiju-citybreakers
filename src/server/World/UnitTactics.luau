--!strict

-- Pure tactical decisions for non-kaiju AI: squad slot spacing, retreat with
-- hysteresis, fair dodging, gunship attack passes, scout search, target scoring,
-- lead prediction, AI city production, cross-city aid and rogue robot movement.
-- Takes plain values and returns decisions without touching game services so
-- every rule can be tested outside Roblox.

export type SlotCandidate = {
	position: Vector3,
	hasLineOfSight: boolean,
	roadReachable: boolean,
}

export type SlotUnit = {
	id: string,
	position: Vector3,
	range: number,
	isSiege: boolean,
	currentSlot: Vector3?,
	-- It has reached that slot and cannot see the kaiju from it.
	slotBlind: boolean?,
	shotsFired: number,
	orderIndex: number,
}

export type SlotOptions = {
	minSeparation: number?,
	beamCorridorRadians: number?,
	tankMinShare: number?,
	tankMaxShare: number?,
	siegeMinShare: number?,
	siegeMaxShare: number?,
	relocateShots: number?,
	-- Whether a tank can leave the road for this spot. Anywhere when nil.
	isOpenGround: ((Vector3) -> boolean)?,
	tankReverseDistance: number?,
	siegeReverseDistance: number?,
}

export type TankMoveMode = "Hold" | "Advance" | "Reverse" | "Rally"

export type TankMoveDecision = {
	mode: TankMoveMode,
	destination: Vector3,
	faceTarget: Vector3?,
}

export type RoadNode = { position: Vector3, links: { { to: number, cost: number } } }

export type EscapeOptions = {
	-- Longest way worth driving, how far the kaiju's arms reach, and how much
	-- further from it the end has to be than the start.
	maxLength: number?,
	threatReach: number?,
	minimumGain: number?,
}

export type ScreenUnit = {
	id: string,
	position: Vector3,
	isSiege: boolean,
	orderIndex: number,
	currentSlot: Vector3?,
}

export type PreservationState = "Fighting" | "Retreating" | "HoldingReserve"

export type PreservationInput = {
	state: PreservationState,
	stateChangedAt: number,
	healthFraction: number,
	unitPos: Vector3,
	cityPos: Vector3,
	corePos: Vector3,
	coreHealthFraction: number,
	kaijuPos: Vector3?,
	range: number,
	now: number,
}

export type PreservationOptions = {
	enterHealthFraction: number?,
	exitHealthFraction: number?,
	minHoldSeconds: number?,
	followCommitDistance: number?,
	followReleaseDistance: number?,
	coreDangerDistance: number?,
	coreSafeDistance: number?,
	coreDangerHealthFraction: number?,
	safeCityRadius: number?,
}

export type PreservationDecision = {
	state: PreservationState,
	changed: boolean,
	fallbackGoal: Vector3?,
}

export type ThreatKind = "None" | "Quake" | "Charge" | "Beam"

export type ThreatSignal = {
	id: number,
	kind: ThreatKind,
	origin: Vector3,
	direction: Vector3,
	radius: number,
	range: number,
	startedAt: number,
	endsAt: number,
}

export type DodgeMemory = {
	threatId: number,
	willReact: boolean,
	reactAt: number,
	dodgeUntil: number,
	dodgeGoal: Vector3?,
	climbBoost: number,
}

export type DodgeOptions = {
	delayMin: number?,
	delayMax: number?,
	failChance: number?,
	duration: number?,
	breakAwayClimb: number?,
}

export type GunshipPhase = "Approach" | "AttackPass" | "BreakAway"

export type GunshipPassState = {
	phase: GunshipPhase,
	phaseStartedAt: number,
	passAngle: number,
	passClearance: number,
	passIndex: number,
	side: number,
}

export type GunshipOptions = {
	passSeconds: number?,
	breakAwaySeconds: number?,
	clearanceMin: number?,
	clearanceMax: number?,
	breakAwayClimb: number?,
}

export type GunshipFlightPlan = {
	goal: Vector3,
	clearance: number,
	face: Vector3?,
}

export type ScoutOptions = {
	standoffShare: number?,
	hurtStandoffShare: number?,
	searchGoalSpacing: number?,
}

export type SearchSettlement = {
	id: string,
	position: Vector3,
	isCity: boolean,
	isStanding: boolean,
}

export type CombatTargetInfo = {
	id: string,
	position: Vector3,
	velocity: Vector3,
	distance: number,
	health: number,
	maxHealth: number,
	incomingDamage: number,
	isKaiju: boolean,
	distToCore: number?,
	-- One of the kaiju's young, and whether it is one of those that fly.
	isYoung: boolean?,
	flies: boolean?,
}

-- What something is best at, and so takes on before anything else.
export type First = "Pack" | "Fliers"

export type TargetScoreOptions = {
	stickinessBonus: number?,
	focusBonus: number?,
	overkillPenalty: number?,
	first: First?,
}

-- A missile that goes off beside something small does about this much of its damage.
local NEAR_MISS_SHARE = 0.8

export type IdleScanOptions = {
	scanIntervalSeconds: number?,
	scanAngleDegrees: number?,
	restFraction: number?,
}

export type AiFactoryInput = {
	tier: number,
	totalUnits: number,
	capacity: number,
	counts: { [string]: number },
	limits: { [string]: number },
	kaijuSpotted: boolean,
	kaijuDistToCity: number?,
	kaijuDistToCore: number?,
	kaijuSpeed: number,
	anyCoreUnderAttack: boolean,
	ownCoreHealthFraction: number,
	secondsToNextTier: number,
}

export type AiBuildOptions = {
	fastKaijuSpeed: number?,
	coreThreatDistance: number?,
	saveWindowSeconds: number?,
}

export type AiBuildChoice = "Scout" | "Tank" | "Gunship" | "SiegeTank" | "Save" | "None"

export type AiCityStatus = {
	cityId: string,
	center: Vector3,
	radius: number,
	coreHealthFraction: number,
	-- What the kaiju has to break next there: the power station, and then the core.
	objective: Vector3?,
	standing: boolean,
}

export type RogueInput = {
	position: Vector3,
	healthFraction: number,
	enraged: boolean,
	flankSide: number,
	flankSwitchAt: number,
	nextAttackReadyAt: number,
	backoffUntil: number,
	attackRange: number,
	lungeRange: number,
	targetPos: Vector3?,
	hasLineOfSight: boolean,
	distance: number?,
	lastKnownPos: Vector3?,
	lastKnownVel: Vector3?,
	searchStep: number,
	now: number,
	jitterRoll: number,
}

export type RogueOptions = {
	flankAngleDegrees: number?,
	flankSwitchSeconds: number?,
	attackJitterMin: number?,
	attackJitterMax: number?,
	backoffHealthFraction: number?,
	backoffDistance: number?,
	searchSweepDistance: number?,
	searchSweepCount: number?,
	arrivalDistance: number?,
}

export type RogueAction = "Patrol" | "Search" | "Chase" | "Flank" | "Swipe" | "Lunge" | "Backoff"

export type RogueDecision = {
	action: RogueAction,
	moveGoal: Vector3?,
	nextFlankSide: number,
	nextFlankSwitchAt: number,
	nextAttackReadyAt: number,
	nextSearchStep: number,
}

local UnitTactics = {}

local EPSILON = 1e-4
local TWO_PI = math.pi * 2

local function isFinite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

local function isFiniteVec(v: Vector3): boolean
	return isFinite(v.X) and isFinite(v.Y) and isFinite(v.Z)
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatDist(a: Vector3, b: Vector3): number
	local dx = a.X - b.X
	local dz = a.Z - b.Z
	return math.sqrt(dx * dx + dz * dz)
end

local function safeFlatUnit(v: Vector3, fallback: Vector3): Vector3
	local f = flat(v)
	local mag = f.Magnitude
	if mag > EPSILON and isFinite(mag) then
		return f / mag
	end
	local fb = flat(fallback)
	local fbMag = fb.Magnitude
	if fbMag > EPSILON and isFinite(fbMag) then
		return fb / fbMag
	end
	return Vector3.new(0, 0, -1)
end

local function wrapAngle(radians: number): number
	return math.atan2(math.sin(radians), math.cos(radians))
end

local function rotateFlat(direction: Vector3, radians: number): Vector3
	local c = math.cos(radians)
	local s = math.sin(radians)
	return Vector3.new(direction.X * c - direction.Z * s, 0, direction.X * s + direction.Z * c)
end

-- Exact straight-line intercept solver for constant-speed projectiles.
-- Clamps lead time and vertical swing so sudden hops or turns never send shots wide.
function UnitTactics.PredictIntercept(
	origin: Vector3,
	targetPos: Vector3,
	targetVel: Vector3,
	projectileSpeed: number,
	maxLeadSeconds: number
): (Vector3, number)
	if not isFiniteVec(origin) or not isFiniteVec(targetPos) then
		return Vector3.zero, 0
	end
	if
		not isFinite(projectileSpeed)
		or projectileSpeed <= EPSILON
		or not isFinite(maxLeadSeconds)
		or maxLeadSeconds <= 0
		or not isFiniteVec(targetVel)
	then
		return targetPos, 0
	end

	local vel = Vector3.new(targetVel.X, math.clamp(targetVel.Y, -16, 16), targetVel.Z)
	local rel = targetPos - origin
	local dist = rel.Magnitude
	if dist < EPSILON then
		return targetPos, 0
	end

	local a = vel:Dot(vel) - projectileSpeed * projectileSpeed
	local b = 2 * rel:Dot(vel)
	local c = rel:Dot(rel)

	local t: number
	if math.abs(a) < EPSILON then
		if math.abs(b) > EPSILON then
			t = -c / b
		else
			t = dist / projectileSpeed
		end
	else
		local disc = b * b - 4 * a * c
		if disc < 0 then
			t = dist / projectileSpeed
		else
			local root = math.sqrt(disc)
			local t1 = (-b - root) / (2 * a)
			local t2 = (-b + root) / (2 * a)
			if t1 > 0 and t2 > 0 then
				t = math.min(t1, t2)
			elseif t1 > 0 then
				t = t1
			elseif t2 > 0 then
				t = t2
			else
				t = dist / projectileSpeed
			end
		end
	end

	if not isFinite(t) then
		t = 0
	end
	t = math.clamp(t, 0, maxLeadSeconds)
	local predicted = targetPos + vel * t
	if not isFiniteVec(predicted) then
		return targetPos, 0
	end
	return predicted, t
end

-- Rough hit probability (0..1) used by turrets and vehicles to weigh slow shells
-- against fast or distant targets.
function UnitTactics.EstimateHitChance(
	origin: Vector3,
	targetPos: Vector3,
	targetVel: Vector3,
	projectileSpeed: number,
	range: number,
	isLargeTarget: boolean
): number
	local safeRange = math.max(range, 1)
	local rel = targetPos - origin
	local dist = rel.Magnitude
	if not isFinite(dist) or dist > safeRange * 1.15 then
		return 0.05
	end
	local rangeFactor = math.clamp(1 - (dist / safeRange) * 0.28, 0.45, 1)
	if not isFinite(projectileSpeed) or projectileSpeed <= EPSILON then
		return rangeFactor
	end

	local flightTime = dist / projectileSpeed
	local dir = if dist > EPSILON then rel / dist else Vector3.new(0, 0, -1)
	local safeVel = if isFiniteVec(targetVel) then targetVel else Vector3.zero
	-- Lateral velocity makes slow rockets miss; radial movement does not.
	local radial = dir * safeVel:Dot(dir)
	local lateralSpeed = (safeVel - radial).Magnitude
	local bodyRadius = if isLargeTarget then 26 else 8
	local missRatio = (lateralSpeed * flightTime) / (bodyRadius * 2.2)
	local speedFactor = 1 / (1 + missRatio * missRatio * 0.45)
	return math.clamp(rangeFactor * speedFactor, 0.12, 1)
end

-- Assigns each ground unit a separated firing slot around the kaiju.
-- Siege tanks are placed behind frontline tanks on the anchor (city) side.
function UnitTactics.AssignSquadSlots(
	kaijuPos: Vector3,
	anchorPos: Vector3,
	units: { SlotUnit },
	candidates: { SlotCandidate }?,
	options: SlotOptions?
): { [string]: Vector3 }
	local result: { [string]: Vector3 } = {}
	if #units == 0 or not isFiniteVec(kaijuPos) then
		return result
	end

	local opts = options or {} :: SlotOptions
	local minSeparation = opts.minSeparation or 64
	local isOpenGround = opts.isOpenGround
	local beamCorridor = opts.beamCorridorRadians or 0.28
	local tankMinShare = opts.tankMinShare or 0.66
	local tankMaxShare = opts.tankMaxShare or 0.84
	local siegeMinShare = opts.siegeMinShare or 0.80
	local siegeMaxShare = opts.siegeMaxShare or 0.93

	local safeAnchor = if isFiniteVec(anchorPos) then anchorPos else kaijuPos + Vector3.new(0, 0, 1)
	local anchorDir = safeFlatUnit(safeAnchor - kaijuPos, Vector3.new(0, 0, 1))
	local baseBearing = math.atan2(anchorDir.Z, anchorDir.X)

	-- Place frontline tanks first so siege tanks can clearly pick slots behind them.
	local ordered = table.clone(units)
	table.sort(ordered, function(a, b)
		if a.isSiege ~= b.isSiege then
			return not a.isSiege
		end
		if a.orderIndex ~= b.orderIndex then
			return a.orderIndex < b.orderIndex
		end
		return a.id < b.id
	end)

	local claimed: { { pos: Vector3, bearing: number, dist: number, isSiege: boolean } } = {}

	-- Build synthetic ring candidates when world candidates are absent or sparse,
	-- so open country and pure tests always have well-spaced options.
	local pool: { SlotCandidate } = {}
	if candidates then
		for _, cand in candidates do
			if isFiniteVec(cand.position) then
				table.insert(pool, cand)
			end
		end
	end

	local totalCount = #ordered
	local rings = { 0.72, 0.82, 0.90 }
	local spokes = math.max(12, totalCount * 3)
	for _, share in rings do
		for i = 0, spokes - 1 do
			local angle = baseBearing + (i / spokes) * TWO_PI
			local radius = 240 * share
			local pos = Vector3.new(
				kaijuPos.X + math.cos(angle) * radius,
				kaijuPos.Y,
				kaijuPos.Z + math.sin(angle) * radius
			)
			if not isOpenGround or isOpenGround(pos) then
				table.insert(pool, {
					position = pos,
					hasLineOfSight = true,
					roadReachable = false,
				})
			end
		end
	end

	for index, unit in ordered do
		local minShare = if unit.isSiege then siegeMinShare else tankMinShare
		local maxShare = if unit.isSiege then siegeMaxShare else tankMaxShare
		local idealShare = (minShare + maxShare) * 0.5
		local minDist = unit.range * minShare
		local maxDist = unit.range * maxShare
		local idealDist = unit.range * idealShare

		-- Generate unit-specific ring options scaled to its exact weapon range so
		-- siege tanks (range 300) and regular tanks (range 240) sit in distinct bands.
		local unitCandidates: { SlotCandidate } = {}
		for _, cand in pool do
			local d = flatDist(cand.position, kaijuPos)
			if d >= unit.range * 0.45 and d <= unit.range * 1.02 then
				table.insert(unitCandidates, cand)
			end
		end
		local ringSpokes = math.max(12, totalCount * 2 + 4)
		for i = 0, ringSpokes - 1 do
			local offset = (i / ringSpokes) * TWO_PI
			-- Slight stagger per unit index avoids identical bearings on identical ranges.
			local angle = baseBearing + offset + (unit.orderIndex % 5) * 0.09
			local distBand = idealDist + ((i % 3) - 1) * ((maxDist - minDist) * 0.35)
			local pos = Vector3.new(
				kaijuPos.X + math.cos(angle) * distBand,
				kaijuPos.Y,
				kaijuPos.Z + math.sin(angle) * distBand
			)
			if not isOpenGround or isOpenGround(pos) then
				table.insert(unitCandidates, {
					position = pos,
					hasLineOfSight = true,
					roadReachable = false,
				})
			end
		end

		-- Keep the unit's current slot in contention when it does not need to relocate,
		-- so tanks commit cleanly instead of oscillating between tied street corners.
		if
			unit.currentSlot
			and not unit.slotBlind
			and isFiniteVec(unit.currentSlot)
			and unit.shotsFired < (opts.relocateShots or 3)
		then
			local curDist = flatDist(unit.currentSlot, kaijuPos)
			if curDist >= minDist * 0.92 and curDist <= maxDist * 1.05 then
				table.insert(unitCandidates, {
					position = unit.currentSlot,
					hasLineOfSight = true,
					roadReachable = true,
				})
			end
		end

		local bestPos = kaijuPos + anchorDir * idealDist
		local bestScore = -math.huge
		local unitShiftPhase = (unit.shotsFired // math.max(1, opts.relocateShots or 3)) * 1.05

		for _, cand in unitCandidates do
			local toCand = flat(cand.position - kaijuPos)
			local dist = toCand.Magnitude
			if dist < EPSILON then
				continue
			end
			local bearing = math.atan2(toCand.Z, toCand.X)
			local score = 0

			-- Prefer candidates with clear line of sight and road access.
			if cand.hasLineOfSight then
				score += 45
			else
				score -= 40
			end
			if cand.roadReachable then
				score += 24
			end

			-- Standoff band fit.
			local distErr = math.abs(dist - idealDist) / math.max(unit.range, 1)
			score -= distErr * 55
			if dist < minDist then
				score -= ((minDist - dist) / math.max(unit.range, 1)) * 140
			elseif dist > maxDist then
				score -= ((dist - maxDist) / math.max(unit.range, 1)) * 120
			end

			-- Siege tanks hang behind the frontline, on the defending city side.
			if unit.isSiege then
				local align = toCand.Unit:Dot(anchorDir)
				score += align * 32
				for _, other in claimed do
					if not other.isSiege and dist <= other.dist + 18 then
						score -= 45
					end
				end
			else
				-- Frontline tanks slightly favour the approach arc so they don't drive
				-- all the way behind the kaiju when only a couple are present.
				local desiredBearing = baseBearing
					+ wrapAngle((index - 1) * 2.1 + unitShiftPhase) * 0.65
				local angDiff = math.abs(wrapAngle(bearing - desiredBearing))
				score -= angDiff * 6
			end

			-- Separation from already claimed slots: avoid quake clusters and beam corridors.
			for _, other in claimed do
				local sep = flatDist(cand.position, other.pos)
				if sep < minSeparation then
					local ratio = 1 - sep / minSeparation
					score -= 160 * ratio + 45
				end
				local angGap = math.abs(wrapAngle(bearing - other.bearing))
				if angGap < beamCorridor then
					local ratio = 1 - angGap / beamCorridor
					score -= 95 * ratio
				end
			end

			-- The kaiju walks about as fast as a tank drives, so time spent circling it to a
			-- better corner is time not shooting. The near side of the ring nearly always wins.
			local travel = flatDist(cand.position, unit.position)
			score -= travel / 280 * 45

			-- When relocating, push away from the old slot; otherwise favour keeping it steady.
			if unit.currentSlot and isFiniteVec(unit.currentSlot) then
				local fromOld = flatDist(cand.position, unit.currentSlot)
				if unit.slotBlind or unit.shotsFired >= (opts.relocateShots or 3) then
					if fromOld < minSeparation * 0.8 then
						score -= 50
					end
				elseif fromOld < 24 then
					score += 18
				end
			end

			if score > bestScore then
				bestScore = score
				bestPos = cand.position
			end
		end

		result[unit.id] = bestPos
		local chosenOffset = flat(bestPos - kaijuPos)
		table.insert(claimed, {
			pos = bestPos,
			bearing = math.atan2(chosenOffset.Z, chosenOffset.X),
			dist = chosenOffset.Magnitude,
			isSiege = unit.isSiege,
		})
	end

	return result
end

function UnitTactics.ShouldRelocateSlot(
	unitPos: Vector3,
	slotPos: Vector3?,
	kaijuPos: Vector3,
	range: number,
	isSiege: boolean,
	shotsFired: number,
	hasLineOfSight: boolean,
	lostLosSeconds: number,
	options: SlotOptions?
): boolean
	if not slotPos or not isFiniteVec(slotPos) or not isFiniteVec(kaijuPos) then
		return true
	end
	local opts = options or {} :: SlotOptions
	local relocateShots = opts.relocateShots or 3
	if shotsFired >= relocateShots then
		return true
	end
	if not hasLineOfSight and lostLosSeconds >= 1.5 then
		return true
	end
	local slotToKaiju = flatDist(slotPos, kaijuPos)
	local minSafe = if isSiege
		then (opts.siegeReverseDistance or 185)
		else (opts.tankReverseDistance or 128)
	if slotToKaiju < minSafe or slotToKaiju > range * 1.02 then
		return true
	end
	local unitToKaiju = flatDist(unitPos, kaijuPos)
	if unitToKaiju < minSafe * 0.92 then
		return true
	end
	return false
end

-- Strike tanks pause briefly near a rally point so a small wave arrives together,
-- without ever stalling for long.
function UnitTactics.DecideStrikeRally(
	unitPos: Vector3,
	kaijuPos: Vector3,
	allyStrikePositions: { Vector3 },
	rallyStartedAt: number?,
	now: number,
	options: {
		maxWaitSeconds: number?,
		rallyDistance: number?,
		rallyRadius: number?,
	}?
): (boolean, Vector3)
	if not isFiniteVec(unitPos) or not isFiniteVec(kaijuPos) then
		return false, unitPos
	end
	local opts = options
		or {} :: { maxWaitSeconds: number?, rallyDistance: number?, rallyRadius: number? }
	local maxWait = opts.maxWaitSeconds or 5
	local rallyDist = opts.rallyDistance or 360
	local rallyRadius = opts.rallyRadius or 115

	local distToKaiju = flatDist(unitPos, kaijuPos)
	-- Already committed close to the fight, or lone tank with no friends to wait for.
	if distToKaiju < rallyDist * 0.72 or #allyStrikePositions == 0 then
		return false, unitPos
	end
	if rallyStartedAt and now - rallyStartedAt >= maxWait then
		return false, unitPos
	end

	local dirFromKaiju = safeFlatUnit(unitPos - kaijuPos, Vector3.new(0, 0, 1))
	local rallyPoint = kaijuPos + dirFromKaiju * rallyDist

	-- Only hold if at least one ally is behind us en route, and nobody has already pushed in.
	local nearbyAllies = 0
	local trailingAllies = 0
	for _, allyPos in allyStrikePositions do
		if isFiniteVec(allyPos) then
			local allyDistToKaiju = flatDist(allyPos, kaijuPos)
			if allyDistToKaiju < rallyDist * 0.72 then
				-- An ally is already engaging: go support immediately.
				return false, rallyPoint
			end
			if flatDist(allyPos, unitPos) <= rallyRadius then
				nearbyAllies += 1
			elseif allyDistToKaiju <= rallyDist + 480 then
				trailingAllies += 1
			end
		end
	end

	-- Ready to push once we have a partner gathered or nobody is close behind.
	if nearbyAllies >= 1 or trailingAllies == 0 then
		return false, rallyPoint
	end
	-- Wait only once we reach the staging ring.
	if distToKaiju <= rallyDist + 65 then
		return true, rallyPoint
	end
	return false, rallyPoint
end

-- Whether a ground unit should stop where it is and shoot. A unit that is already
-- holding stays put until the kaiju is almost out of range, so it does not creep.
function UnitTactics.ShouldHoldAndFire(
	unitPos: Vector3,
	kaijuPos: Vector3,
	range: number,
	isSiege: boolean,
	hasShot: boolean,
	wasHolding: boolean,
	options: SlotOptions?
): boolean
	if not hasShot then
		return false
	end
	local opts = options or {} :: SlotOptions
	local settleShare = if isSiege
		then (opts.siegeMaxShare or 0.93)
		else (opts.tankMaxShare or 0.84)
	local reach = range * (if wasHolding then math.max(settleShare, 0.97) else settleShare)
	return flatDist(unitPos, kaijuPos) <= reach
end

-- Decides whether a ground unit advances to its slot, reverses away while facing
-- the kaiju, rallies for a strike wave, or holds its ground.
function UnitTactics.DecideTankMovement(
	unitPos: Vector3,
	slotPos: Vector3,
	kaijuPos: Vector3,
	isSiege: boolean,
	shouldRally: boolean,
	rallyPoint: Vector3?,
	options: SlotOptions?
): TankMoveDecision
	local opts = options or {} :: SlotOptions
	local reverseDist = if isSiege
		then (opts.siegeReverseDistance or 185)
		else (opts.tankReverseDistance or 128)

	local distToKaiju = flatDist(unitPos, kaijuPos)
	if distToKaiju < reverseDist then
		local away = safeFlatUnit(unitPos - kaijuPos, Vector3.new(0, 0, 1))
		local stepBack = math.max(36, reverseDist - distToKaiju + 24)
		return {
			mode = "Reverse",
			destination = unitPos + away * stepBack,
			faceTarget = kaijuPos,
		}
	end

	if shouldRally and rallyPoint and isFiniteVec(rallyPoint) then
		return {
			mode = "Rally",
			destination = rallyPoint,
			faceTarget = kaijuPos,
		}
	end

	if flatDist(unitPos, slotPos) <= 18 then
		return {
			mode = "Hold",
			destination = slotPos,
			faceTarget = kaijuPos,
		}
	end

	return {
		mode = "Advance",
		destination = slotPos,
		faceTarget = nil,
	}
end

-- The next point to fly to on the way from `from` to `goal` without passing over
-- the kaiju: straight there when the way is clear, otherwise round its near side.
function UnitTactics.SkirtPoint(
	from: Vector3,
	goal: Vector3,
	center: Vector3,
	keepOut: number
): Vector3
	if not isFiniteVec(from) or not isFiniteVec(goal) or not isFiniteVec(center) then
		return goal
	end
	local path = flat(goal - from)
	local length = path.Magnitude
	local toCenter = flat(center - from)
	local distance = toCenter.Magnitude
	if length < EPSILON or distance < EPSILON then
		return goal
	end
	local direction = path / length
	local along = toCenter:Dot(direction)
	if distance <= keepOut then
		-- Already too close: go outwards first, bending towards the goal.
		local out = toCenter / -distance
		local bent = out + direction * 0.6
		if bent.Magnitude < 0.5 then
			bent = out + Vector3.new(-out.Z, 0, out.X)
		end
		return from + bent.Unit * (keepOut - distance + 40)
	end
	if along <= 0 or along - keepOut >= length then
		return goal
	end
	local miss = toCenter - direction * along
	if miss.Magnitude >= keepOut then
		return goal
	end
	-- Leave along the edge of the circle, on whichever side is already nearer.
	local bearing = toCenter / distance
	local side = if bearing.X * direction.Z - bearing.Z * direction.X >= 0 then 1 else -1
	local angle = math.asin(math.clamp(keepOut / distance, 0, 1)) + 0.06
	local reach = math.sqrt(math.max(distance * distance - keepOut * keepOut, 0))
	return from + rotateFlat(bearing, angle * side) * math.max(reach, 40)
end

-- Whether the kaiju is coming for this unit, rather than just being near it.
function UnitTactics.IsHunted(
	unitPos: Vector3,
	kaijuPos: Vector3,
	kaijuVelocity: Vector3,
	reverseDistance: number
): boolean
	local toUnit = flat(unitPos - kaijuPos)
	local distance = toUnit.Magnitude
	if not isFinite(distance) or distance < EPSILON then
		return false
	end
	local velocity = if isFiniteVec(kaijuVelocity) then flat(kaijuVelocity) else Vector3.zero
	local speed = velocity.Magnitude
	if distance >= reverseDistance * 1.4 or speed < 8 then
		return false
	end
	return velocity:Dot(toUnit) / (speed * distance) > 0.8
end

-- The way out for a tank that is being chased: the junction it can reach before
-- the kaiju does that puts the most ground between them. Nil when cornered.
function UnitTactics.FindEscapeRoute(
	graph: { RoadNode },
	starts: { { index: number, cost: number } },
	threat: Vector3,
	threatSpeed: number,
	unitSpeed: number,
	refuge: Vector3?,
	options: EscapeOptions?
): { Vector3 }?
	local opts = options or {} :: EscapeOptions
	local maxLength = opts.maxLength or 420
	local reach = opts.threatReach or 45
	local minimumGain = opts.minimumGain or 40
	local pursuit = math.max(threatSpeed, 1)
	local pace = math.max(unitSpeed, 1)

	-- It has to be past each junction before the kaiju can be standing on it.
	local function isSafe(index: number, cost: number): boolean
		local threatTime = math.max(0, flatDist(graph[index].position, threat) - reach) / pursuit
		return threatTime > cost / pace
	end

	local best = {} :: { [number]: number }
	local cameFrom = {} :: { [number]: number }
	local closed = {} :: { [number]: boolean }
	local open = {} :: { number }
	local nearestStart = math.huge
	for _, start in starts do
		if graph[start.index] then
			nearestStart = math.min(nearestStart, flatDist(graph[start.index].position, threat))
			if isSafe(start.index, start.cost) then
				best[start.index] = start.cost
				table.insert(open, start.index)
			end
		end
	end

	local goal: number? = nil
	local goalScore = -math.huge
	while #open > 0 do
		local pick = 1
		for slot = 2, #open do
			if best[open[slot]] < best[open[pick]] then
				pick = slot
			end
		end
		local current = open[pick]
		open[pick] = open[#open]
		table.remove(open)
		if closed[current] then
			continue
		end
		closed[current] = true
		local cost = best[current]
		local position = graph[current].position
		local gap = flatDist(position, threat)
		if gap >= nearestStart + minimumGain then
			local score = gap - cost * 0.3
			if refuge then
				score -= flatDist(position, refuge) * 0.2
			end
			if score > goalScore then
				goal, goalScore = current, score
			end
		end
		for _, edge in graph[current].links do
			local total = cost + edge.cost
			if
				total <= maxLength
				and not closed[edge.to]
				and (not best[edge.to] or total < best[edge.to])
				and isSafe(edge.to, total)
			then
				best[edge.to] = total
				cameFrom[edge.to] = current
				table.insert(open, edge.to)
			end
		end
	end

	if not goal then
		return nil
	end
	local route = {} :: { Vector3 }
	local cursor: number? = goal
	while cursor do
		table.insert(route, 1, graph[cursor].position)
		cursor = cameFrom[cursor]
	end
	return route
end

-- Where a city's tanks wait for a kaiju that is on its way: spread across the
-- side it is coming from, heavier ones further back.
function UnitTactics.AssignScreenSlots(
	center: Vector3,
	radius: number,
	threat: Vector3,
	units: { ScreenUnit },
	junctions: { Vector3 },
	minSeparation: number?
): { [string]: Vector3 }
	local result: { [string]: Vector3 } = {}
	if #units == 0 or not isFiniteVec(threat) or flatDist(center, threat) < EPSILON then
		return result
	end
	local separation = minSeparation or 64
	local bearing = safeFlatUnit(threat - center, Vector3.new(0, 0, 1))
	local ordered = table.clone(units)
	table.sort(ordered, function(a, b)
		if a.isSiege ~= b.isSiege then
			return not a.isSiege
		end
		return a.orderIndex < b.orderIndex
	end)

	local claimed = {} :: { Vector3 }
	for _, unit in ordered do
		local depth = if unit.isSiege then 0.35 else 0.75
		local bestScore, chosen = -math.huge, nil :: Vector3?
		for _, point in junctions do
			local offset = flat(point - center)
			local forward = offset:Dot(bearing)
			local aside = (offset - bearing * forward).Magnitude
			-- Never on the far side of town.
			if forward < radius * 0.1 then
				continue
			end
			local score = -math.abs(forward - radius * depth) - aside * 0.45
			for _, other in claimed do
				local gap = flatDist(point, other)
				if gap < separation then
					score -= (1 - gap / separation) * 400 + 60
				end
			end
			score -= flatDist(point, unit.position) * 0.12
			if unit.currentSlot and flatDist(unit.currentSlot, point) < 5 then
				score += 45
			end
			if score > bestScore then
				bestScore, chosen = score, point
			end
		end
		if chosen then
			result[unit.id] = chosen
			table.insert(claimed, chosen)
		end
	end
	return result
end

-- Self-preservation with hysteresis: wounded units withdraw toward their city,
-- where the caller may send them to be repaired. They come back once they are fit
-- again, or sooner if the kaiju follows them or their city core is threatened.
function UnitTactics.DecidePreservation(
	input: PreservationInput,
	options: PreservationOptions?
): PreservationDecision
	local opts = options or {} :: PreservationOptions
	local enterHp = opts.enterHealthFraction or 0.32
	local exitHp = opts.exitHealthFraction or 0.50
	local minHold = opts.minHoldSeconds or 3.5
	local followCommit = opts.followCommitDistance or 150
	local followRelease = opts.followReleaseDistance or 235
	local coreDangerDist = opts.coreDangerDistance or 280
	local coreSafeDist = opts.coreSafeDistance or 370
	local coreDangerHp = opts.coreDangerHealthFraction or 0.55
	local safeCityRadius = opts.safeCityRadius or 180

	local hp = math.clamp(if isFinite(input.healthFraction) then input.healthFraction else 1, 0, 1)
	local coreHp =
		math.clamp(if isFinite(input.coreHealthFraction) then input.coreHealthFraction else 1, 0, 1)
	local kaijuDist = if input.kaijuPos then flatDist(input.unitPos, input.kaijuPos) else math.huge
	local kaijuToCore = if input.kaijuPos
		then flatDist(input.corePos, input.kaijuPos)
		else math.huge
	local distToCity = flatDist(input.unitPos, input.cityPos)

	local coreInDanger = coreHp <= coreDangerHp or kaijuToCore <= coreDangerDist
	local coreClearlySafe = coreHp > coreDangerHp + 0.1 and kaijuToCore >= coreSafeDist
	local kaijuPursuing = kaijuDist <= followCommit
	local kaijuFarEnough = kaijuDist >= math.max(followRelease, input.range + 65)
	local holdElapsed = (input.now - input.stateChangedAt) >= minHold

	local awayDir = if input.kaijuPos
		then safeFlatUnit(input.cityPos - input.kaijuPos, input.cityPos - input.unitPos)
		else safeFlatUnit(input.cityPos - input.unitPos, Vector3.new(0, 0, 1))
	local fallbackGoal = input.cityPos + awayDir * math.min(safeCityRadius * 0.55, 90)

	if input.state == "Fighting" then
		-- Retreat when badly hurt, unless already making a last stand for the core or cornered.
		if
			hp <= enterHp
			and not coreInDanger
			and not kaijuPursuing
			and (holdElapsed or input.stateChangedAt <= 0)
		then
			return { state = "Retreating", changed = true, fallbackGoal = fallbackGoal }
		end
		return { state = "Fighting", changed = false, fallbackGoal = nil }
	end

	-- Already Retreating or HoldingReserve: never flip back just because we escaped range.
	if hp >= exitHp and holdElapsed then
		return { state = "Fighting", changed = true, fallbackGoal = nil }
	end
	if (coreInDanger or kaijuPursuing) and holdElapsed then
		return { state = "Fighting", changed = true, fallbackGoal = nil }
	end

	if input.state == "Retreating" then
		if distToCity <= safeCityRadius and kaijuFarEnough and coreClearlySafe then
			return { state = "HoldingReserve", changed = true, fallbackGoal = fallbackGoal }
		end
		return { state = "Retreating", changed = false, fallbackGoal = fallbackGoal }
	end

	-- HoldingReserve: stay parked safely at the city unless pushed back further or recalled.
	if kaijuDist < math.max(followRelease, input.range + 30) and not kaijuPursuing then
		return { state = "Retreating", changed = true, fallbackGoal = fallbackGoal }
	end
	return { state = "HoldingReserve", changed = false, fallbackGoal = fallbackGoal }
end

-- Fair dodging of kaiju quake, charge and beam. Units react after a human-like
-- delay (0.4..0.8 s) and a share fail to react so kaiju players still land hits.
function UnitTactics.EvaluateDodge(
	unitPos: Vector3,
	unitKind: string,
	isAir: boolean,
	threat: ThreatSignal?,
	memory: DodgeMemory,
	now: number,
	failRoll: number,
	delayRoll: number,
	sideRoll: number,
	options: DodgeOptions?
): (boolean, Vector3?, number, DodgeMemory)
	local opts = options or {} :: DodgeOptions
	local delayMin = opts.delayMin or 0.4
	local delayMax = opts.delayMax or 0.8
	local failChance = opts.failChance or 0.28
	local duration = opts.duration or 1.7
	local breakAwayClimb = opts.breakAwayClimb or 28

	local updated: DodgeMemory = {
		threatId = memory.threatId,
		willReact = memory.willReact,
		reactAt = memory.reactAt,
		dodgeUntil = memory.dodgeUntil,
		dodgeGoal = memory.dodgeGoal,
		climbBoost = memory.climbBoost,
	}

	-- Continue an already-started evasive manoeuvre until its timer ends.
	if updated.dodgeGoal and now < updated.dodgeUntil then
		return true, updated.dodgeGoal, updated.climbBoost, updated
	end

	if not threat or threat.kind == "None" or now > threat.endsAt then
		updated.dodgeGoal = nil
		updated.climbBoost = 0
		return false, nil, 0, updated
	end

	if threat.id ~= updated.threatId then
		updated.threatId = threat.id
		local clampedFail = math.clamp(if isFinite(failRoll) then failRoll else 0, 0, 1)
		local clampedDelay = math.clamp(if isFinite(delayRoll) then delayRoll else 0.5, 0, 1)
		updated.willReact = clampedFail >= failChance
		updated.reactAt = threat.startedAt + delayMin + (delayMax - delayMin) * clampedDelay
		updated.dodgeUntil = 0
		updated.dodgeGoal = nil
		updated.climbBoost = 0
	end

	if not updated.willReact or now < updated.reactAt then
		return false, nil, 0, updated
	end

	local sideSign = if sideRoll < 0.5 then -1 else 1
	local goal: Vector3? = nil
	local climb = 0

	if threat.kind == "Quake" then
		local dist = flatDist(unitPos, threat.origin)
		local heightAbove = unitPos.Y - threat.origin.Y
		local quakeZone = math.max(threat.radius, 104) + 34
		if dist <= quakeZone and (not isAir or heightAbove < 82) then
			local away = safeFlatUnit(unitPos - threat.origin, Vector3.new(sideSign, 0, 1))
			-- Small personal fan-out keeps tanks from stacking as they scatter.
			local jitter = (math.clamp(sideRoll, 0, 1) - 0.5) * 0.7
			local dir = rotateFlat(away, jitter)
			local escapeDist = math.max(55, quakeZone - dist + 38)
			goal = unitPos + dir * escapeDist
			climb = if isAir then math.max(breakAwayClimb, 36) else 0
		end
	elseif threat.kind == "Charge" or threat.kind == "Beam" then
		local forward = safeFlatUnit(threat.direction, Vector3.new(0, 0, -1))
		local rel = flat(unitPos - threat.origin)
		local along = rel:Dot(forward)
		local reach = if threat.kind == "Charge" then 135 else math.max(threat.range, 480)
		local corridor = if threat.kind == "Charge" then 42 else 38
		if along > -15 and along <= reach then
			local lateral = rel - forward * along
			local lateralDist = lateral.Magnitude
			if lateralDist <= corridor then
				local right = Vector3.new(-forward.Z, 0, forward.X)
				local chosenSide = if lateralDist > 2
					then (if lateral:Dot(right) >= 0 then 1 else -1)
					else sideSign
				local dodgeDir = right * chosenSide
				if isAir then
					-- Gunships and scouts break off sideways and climb out of the beam.
					local step = if unitKind == "Scout" then 120 else 95
					goal = unitPos + (dodgeDir * 0.85 + forward * -0.35).Unit * step
					climb = breakAwayClimb
				else
					goal = unitPos + dodgeDir * 72
					climb = 0
				end
			end
		end
	end

	if goal and isFiniteVec(goal) then
		updated.dodgeGoal = goal
		updated.climbBoost = climb
		updated.dodgeUntil = now + duration
		return true, goal, climb, updated
	end

	return false, nil, 0, updated
end

-- Gunships fly varied attack passes (approach -> sweep -> break away) from
-- shifting directions and heights instead of a flat constant circle.
function UnitTactics.StepGunshipPass(
	unitPos: Vector3,
	targetPos: Vector3,
	range: number,
	squadIndex: number,
	state: GunshipPassState,
	now: number,
	angleJitter: number,
	heightRoll: number,
	options: GunshipOptions?
): (GunshipFlightPlan, GunshipPassState)
	local opts = options or {} :: GunshipOptions
	local passSeconds = opts.passSeconds or 3.2
	local breakAwaySeconds = opts.breakAwaySeconds or 2.2
	local clearanceMin = opts.clearanceMin or 42
	local clearanceMax = opts.clearanceMax or 76
	local breakAwayClimb = opts.breakAwayClimb or 28

	local nextState: GunshipPassState = {
		phase = state.phase,
		phaseStartedAt = state.phaseStartedAt,
		passAngle = state.passAngle,
		passClearance = state.passClearance,
		passIndex = state.passIndex,
		side = if state.side == 0 then 1 else state.side,
	}

	if nextState.phaseStartedAt <= 0 then
		nextState.phaseStartedAt = now
		nextState.passAngle = squadIndex * 2.15 + angleJitter * 0.6
		nextState.passClearance = clearanceMin
			+ (clearanceMax - clearanceMin) * math.clamp(heightRoll, 0, 1)
		nextState.side = if squadIndex % 2 == 0 then 1 else -1
	end

	local elapsed = now - nextState.phaseStartedAt
	local radial = Vector3.new(math.cos(nextState.passAngle), 0, math.sin(nextState.passAngle))
	local tangent = Vector3.new(-radial.Z, 0, radial.X) * nextState.side

	if nextState.phase == "Approach" then
		local entryPoint = targetPos + radial * (range * 0.92) - tangent * (range * 0.45)
		if flatDist(unitPos, entryPoint) <= 45 or elapsed >= 4.5 then
			nextState.phase = "AttackPass"
			nextState.phaseStartedAt = now
		end
		return {
			goal = entryPoint,
			clearance = nextState.passClearance,
			face = targetPos,
		},
			nextState
	elseif nextState.phase == "AttackPass" then
		local sweepPoint = targetPos + radial * (range * 0.56) + tangent * (range * 0.68)
		if elapsed >= passSeconds or flatDist(unitPos, sweepPoint) <= 32 then
			nextState.phase = "BreakAway"
			nextState.phaseStartedAt = now
		end
		return {
			goal = sweepPoint,
			clearance = nextState.passClearance,
			face = targetPos,
		},
			nextState
	end

	-- BreakAway: climb and peel out before lining up from a fresh heading and height.
	local exitPoint = targetPos + radial * (range * 1.15) + tangent * (range * 0.85)
	if elapsed >= breakAwaySeconds then
		nextState.phase = "Approach"
		nextState.phaseStartedAt = now
		nextState.passIndex += 1
		nextState.side = -nextState.side
		-- Shift heading by 80..155 degrees so consecutive passes come from varied quarters.
		local shift = math.rad(80 + math.clamp(angleJitter, 0, 1) * 75) * nextState.side
		nextState.passAngle = wrapAngle(nextState.passAngle + shift)
		nextState.passClearance = clearanceMin
			+ (clearanceMax - clearanceMin) * math.clamp(heightRoll, 0, 1)
	end
	return {
		goal = exitPoint,
		clearance = nextState.passClearance + breakAwayClimb,
		face = nil,
	},
		nextState
end

-- Scouts keep near the edge of sight, and pull further out + higher when shot at.
function UnitTactics.ComputeScoutOrbit(
	sight: number,
	unitIndex: number,
	totalScouts: number,
	hurtRecently: boolean,
	baseClearance: number,
	options: ScoutOptions?
): { radius: number, clearance: number, bearingOffset: number }
	local opts = options or {} :: ScoutOptions
	local normalShare = opts.standoffShare or 0.78
	local hurtShare = opts.hurtStandoffShare or 0.92
	local share = if hurtRecently then hurtShare else normalShare
	local count = math.max(1, totalScouts)
	local slot = (unitIndex - 1) % count
	return {
		radius = math.max(120, sight * share),
		clearance = baseClearance + (if hurtRecently then 34 else 0),
		bearingOffset = (slot / count) * TWO_PI,
	}
end

-- Probabilistic multi-scout search: checks the kaiju's extrapolated path first,
-- then ranks settlements along its heading while splitting multiple scouts apart.
function UnitTactics.ChooseScoutSearchGoal(
	scoutPos: Vector3,
	lastSeen: Vector3,
	kaijuVelocity: Vector3,
	seenAgoSeconds: number,
	settlements: { SearchSettlement },
	otherScoutGoals: { Vector3 },
	visitedAt: { [string]: number },
	now: number,
	options: ScoutOptions?
): (Vector3, string?)
	if not isFiniteVec(lastSeen) then
		return scoutPos, nil
	end
	local opts = options or {} :: ScoutOptions
	local spacing = opts.searchGoalSpacing or 260
	local flatVel = if isFiniteVec(kaijuVelocity) then flat(kaijuVelocity) else Vector3.zero
	local speed = flatVel.Magnitude
	local hasHeading = speed > 3
	local heading = if hasHeading then flatVel / speed else Vector3.zero

	local function overlapPenalty(candidatePos: Vector3): number
		local penalty = 0
		for _, otherGoal in otherScoutGoals do
			if isFiniteVec(otherGoal) then
				local d = flatDist(candidatePos, otherGoal)
				if d < spacing then
					penalty += 140 * (1 - d / spacing) + 45
				end
			end
		end
		return penalty
	end

	local bestPos: Vector3? = nil
	local bestId: string? = nil
	local bestScore = -math.huge

	-- First candidate: extrapolated point along the kaiju's last known direction of travel.
	local lastTrailId = "__last_heading__"
	local trailCheckedAt = visitedAt[lastTrailId] or -math.huge
	if now - trailCheckedAt > 18 then
		local travel = if hasHeading
			then math.clamp(speed * math.clamp(seenAgoSeconds, 3, 18), 110, 520)
			else 0
		local predictedPos = lastSeen + heading * travel
		local distFromScout = flatDist(scoutPos, predictedPos)
		if distFromScout > 140 then
			local score = 115
				- overlapPenalty(predictedPos)
				- math.min(distFromScout / 1200, 1) * 15
			if score > bestScore then
				bestScore = score
				bestPos = predictedPos
				bestId = lastTrailId
			end
		end
	end

	-- Next: settlements ranked by heading alignment, standing city value and freshness.
	for _, place in settlements do
		if not isFiniteVec(place.position) then
			continue
		end
		local offset = flat(place.position - lastSeen)
		local distFromLast = offset.Magnitude
		local score = 50
		if hasHeading and distFromLast > 20 then
			local alignment = (offset / distFromLast):Dot(heading)
			-- Settlements ahead on the kaiju's heading are strongly preferred.
			score += alignment * 68
		end
		if place.isCity and place.isStanding then
			score += 24
		elseif place.isCity then
			score -= 10
		end
		-- Closer to where the kaiju could realistically have reached.
		local expectedTravel =
			math.clamp(math.max(speed, 28) * math.max(seenAgoSeconds, 4), 150, 1400)
		local distanceError = math.abs(distFromLast - expectedTravel)
		score -= math.min(distanceError / 1200, 2) * 28

		local lastVisit = visitedAt[place.id]
		if lastVisit then
			local age = now - lastVisit
			if age < 25 then
				score -= (1 - age / 25) * 95
			end
		end

		score -= overlapPenalty(place.position)
		local travelFromScout = flatDist(scoutPos, place.position)
		score -= math.min(travelFromScout / 2000, 1.2) * 12

		if score > bestScore then
			bestScore = score
			bestPos = place.position
			bestId = place.id
		end
	end

	return bestPos or lastSeen, bestId
end

-- Shared target scoring for vehicles (with squad focus fire) and turrets.
local function scoreTarget(
	origin: Vector3,
	range: number,
	projectileSpeed: number,
	currentTargetId: string,
	squadFocusCount: number,
	target: CombatTargetInfo,
	stickiness: number,
	focusBonus: number,
	overkillPenalty: number
): number
	local hitChance = UnitTactics.EstimateHitChance(
		origin,
		target.position,
		target.velocity,
		projectileSpeed,
		range,
		target.isKaiju
	)

	-- Base threat weight: kaiju is always the primary threat; enemies threatening a core rise fast.
	local threat = if target.isKaiju then 1.35 else 0.90
	if target.distToCore and isFinite(target.distToCore) then
		local corePressure = math.clamp(1 - target.distToCore / 550, 0, 1)
		threat += corePressure * 0.45
	end
	local closeness = math.clamp(1 - target.distance / math.max(range, 1), 0, 1)
	threat += closeness * 0.30

	local score = threat * (0.45 + 0.55 * hitChance)

	if target.id == currentTargetId then
		score *= (1 + stickiness)
	end
	if squadFocusCount > 0 then
		-- Concentrate fire without making every unit ignore a point-blank threat.
		score *= (1 + math.min(squadFocusCount, 3) * (focusBonus * 0.5))
	end

	-- Avoid wasting slow shells on a target already doomed by in-flight shots.
	if target.health > 0 and target.incomingDamage >= target.health then
		score *= math.max(0.05, 1 - overkillPenalty)
	elseif target.maxHealth > 0 and target.health > 0 and not target.isKaiju then
		-- Finish wounded threats cleanly.
		local woundBonus = math.clamp(1 - target.health / target.maxHealth, 0, 1)
		score *= (1 + woundBonus * 0.14)
	end

	return score
end

-- What it is there for, while there is any of it in range that enough is not already on
-- its way to. Otherwise everything.
local function firstOf(
	targets: { CombatTargetInfo },
	range: number,
	first: First?
): { CombatTargetInfo }
	if not first then
		return targets
	end
	local suited = {} :: { CombatTargetInfo }
	for _, target in targets do
		if
			target.isYoung
			and (first == "Pack" or target.flies)
			and target.distance <= range
			and isFiniteVec(target.position)
			and target.incomingDamage < target.health
		then
			table.insert(suited, target)
		end
	end
	return if #suited > 0 then suited else targets
end

-- Whom each missile of a salvo is for when there are fliers about: as many at each as it
-- takes, the nearest first, and the others at the kaiju. Six at one small flier would be
-- a waste of a silo. With no kaiju in sight the rest go round the fliers again. `health`
-- is what is left of each after whatever is on its way already.
function UnitTactics.ShareSalvo(
	rounds: number,
	missileDamage: number,
	fliers: { { id: string, health: number } },
	kaijuId: string?
): { string }
	local orders = {} :: { string }
	for _, flier in fliers do
		local needed = math.ceil(flier.health / math.max(missileDamage * NEAR_MISS_SHARE, 0.01))
		for _ = 1, math.max(1, needed) do
			if #orders < rounds then
				table.insert(orders, flier.id)
			end
		end
	end
	local used = #orders
	for index = used + 1, rounds do
		local id = kaijuId or orders[(index - used - 1) % math.max(used, 1) + 1]
		if id then
			table.insert(orders, id)
		end
	end
	return orders
end

function UnitTactics.SelectVehicleTarget(
	origin: Vector3,
	range: number,
	projectileSpeed: number,
	currentTargetId: string,
	squadFocusCounts: { [string]: number }?,
	targets: { CombatTargetInfo },
	options: TargetScoreOptions?
): string?
	local opts = options or {} :: TargetScoreOptions
	local stickiness = opts.stickinessBonus or 0.18
	local focusBonus = opts.focusBonus or 0.28
	local overkillPenalty = opts.overkillPenalty or 0.70

	local bestId: string? = nil
	local bestScore = -math.huge
	for _, target in firstOf(targets, range, opts.first) do
		if target.distance <= range and isFiniteVec(target.position) then
			local focusCount = if squadFocusCounts then (squadFocusCounts[target.id] or 0) else 0
			local score = scoreTarget(
				origin,
				range,
				projectileSpeed,
				currentTargetId,
				focusCount,
				target,
				stickiness,
				focusBonus,
				overkillPenalty
			)
			if score > bestScore then
				bestScore = score
				bestId = target.id
			end
		end
	end
	return bestId
end

function UnitTactics.SelectTurretTarget(
	origin: Vector3,
	range: number,
	projectileSpeed: number,
	currentTargetId: string,
	targets: { CombatTargetInfo },
	options: TargetScoreOptions?
): (string?, number)
	local opts = options or {} :: TargetScoreOptions
	local stickiness = opts.stickinessBonus or 0.18
	local overkillPenalty = opts.overkillPenalty or 0.75

	local bestId: string? = nil
	local bestScore = -math.huge
	for _, target in firstOf(targets, range, opts.first) do
		if target.distance <= range and isFiniteVec(target.position) then
			local score = scoreTarget(
				origin,
				range,
				projectileSpeed,
				currentTargetId,
				0,
				target,
				stickiness,
				0,
				overkillPenalty
			)
			if score > bestScore then
				bestScore = score
				bestId = target.id
			end
		end
	end
	return bestId, bestScore
end

-- Idle gun lookout: slowly sweeps the horizon around its rest bearing and
-- periodically returns smoothly to rest (`aimActive = false`), never snapping.
function UnitTactics.ComputeTurretIdleAim(
	origin: Vector3,
	restDirection: Vector3,
	turretSeed: number,
	now: number,
	lastSeenKaiju: Vector3?,
	options: IdleScanOptions?
): (boolean, Vector3)
	local opts = options or {} :: IdleScanOptions
	local interval = math.max(opts.scanIntervalSeconds or 2.6, 0.5)
	local maxAngle = math.rad(opts.scanAngleDegrees or 42)
	local restFraction = math.clamp(opts.restFraction or 0.35, 0.1, 0.8)

	local forward = safeFlatUnit(restDirection, Vector3.new(0, 0, -1))
	local cycle = interval * 4
	local phase = ((now + turretSeed * 1.37) % cycle) / cycle
	if phase < restFraction then
		-- Return smoothly to rest.
		return false, origin + forward * 120
	end

	-- Smooth sinusoidal sweep across the lookout arc, nudged slightly toward last-seen kaiju.
	local scanT = (phase - restFraction) / math.max(1 - restFraction, EPSILON)
	local baseDir = forward
	if lastSeenKaiju and isFiniteVec(lastSeenKaiju) then
		local toKaiju = safeFlatUnit(lastSeenKaiju - origin, forward)
		local angleToKaiju =
			math.atan2(forward.X * toKaiju.Z - forward.Z * toKaiju.X, forward:Dot(toKaiju))
		baseDir = rotateFlat(forward, math.clamp(angleToKaiju, -maxAngle * 0.65, maxAngle * 0.65))
	end
	local sweep = math.sin(scanT * TWO_PI) * maxAngle * 0.75
	local lookDir = rotateFlat(baseDir, sweep)
	return true, origin + lookDir * 140 + Vector3.new(0, 6, 0)
end

-- Situational purchasing for AI-defended cities:
-- scout first when unseen, gunship for a fast kaiju, save/build a siege tank
-- when a core is threatened, and tanks to hold approaching pressure.
function UnitTactics.DecideAiFactoryBuild(
	input: AiFactoryInput,
	options: AiBuildOptions?
): AiBuildChoice
	if input.totalUnits >= input.capacity or input.capacity <= 0 then
		return "None"
	end

	local opts = options or {} :: AiBuildOptions
	local fastSpeed = opts.fastKaijuSpeed or 36
	local coreThreatDist = opts.coreThreatDistance or 420
	local saveWindow = opts.saveWindowSeconds or 22

	local scouts = input.counts.Scout or 0
	local tanks = input.counts.Tank or 0
	local gunships = input.counts.Gunship or 0
	local sieges = input.counts.SiegeTank or 0

	local scoutLimit = input.limits.Scout or 2
	local tankLimit = input.limits.Tank or 6
	local gunshipLimit = input.limits.Gunship or 3
	local siegeLimit = input.limits.SiegeTank or 1

	local function canBuild(kind: string): boolean
		if kind == "Scout" then
			return input.tier >= 1 and scouts < scoutLimit
		elseif kind == "Tank" then
			return input.tier >= 1 and tanks < tankLimit
		elseif kind == "Gunship" then
			return input.tier >= 2 and gunships < gunshipLimit
		elseif kind == "SiegeTank" then
			return input.tier >= 3 and sieges < siegeLimit
		end
		return false
	end

	local coreThreatened = input.anyCoreUnderAttack
		or input.ownCoreHealthFraction < 0.92
		or (input.kaijuDistToCore ~= nil and input.kaijuDistToCore <= coreThreatDist)
	local kaijuApproaching = input.kaijuDistToCity ~= nil and input.kaijuDistToCity <= 1250
	local kaijuFast = input.kaijuSpeed >= fastSpeed

	-- 1. Unseen kaiju: field a scout first so defences know where it is heading.
	if not input.kaijuSpotted and scouts == 0 and canBuild("Scout") then
		return "Scout"
	end

	-- 2. Kaiju at a core: build a siege tank at tier 3, or hold the last slot briefly
	-- when tier 3 is nearly ready instead of filling up with a lighter unit.
	if coreThreatened and sieges == 0 then
		if canBuild("SiegeTank") then
			return "SiegeTank"
		elseif
			input.tier == 2
			and input.secondsToNextTier > 0
			and input.secondsToNextTier <= saveWindow
			and input.totalUnits >= input.capacity - 1
		then
			return "Save"
		end
	end

	-- 3. Fast kaiju: build a gunship to slow its march.
	if kaijuFast and gunships == 0 and canBuild("Gunship") then
		return "Gunship"
	end

	-- 4. Kaiju coming toward the city: get frontline tanks out.
	if kaijuApproaching and tanks < 2 and canBuild("Tank") then
		return "Tank"
	end

	-- 5. Balanced fill by tier.
	if input.tier >= 3 and sieges == 0 and canBuild("SiegeTank") then
		return "SiegeTank"
	end
	if input.tier >= 2 and gunships < 1 and canBuild("Gunship") then
		return "Gunship"
	end
	if tanks < 2 and canBuild("Tank") then
		return "Tank"
	end
	if scouts == 0 and canBuild("Scout") then
		return "Scout"
	end
	if canBuild("Gunship") and gunships <= tanks then
		return "Gunship"
	end
	if canBuild("Tank") then
		return "Tank"
	end
	if canBuild("Scout") then
		return "Scout"
	end
	return "None"
end

-- Decides whether an AI-defended city should dispatch surplus combat units to a
-- neighbouring city under attack while keeping a guard at home.
function UnitTactics.DecideAiCityReinforcement(
	homeCityId: string,
	cities: { AiCityStatus },
	kaijuPos: Vector3?,
	kaijuSpotted: boolean,
	homeCombatUnitIds: { string },
	homeGuardCount: number?,
	threatMargin: number?,
	-- No more than this many go, those last in the list first. All that can be spared
	-- when nil.
	most: number?
): (string?, { [string]: boolean })
	local send: { [string]: boolean } = {}
	if not kaijuPos or not kaijuSpotted or not isFiniteVec(kaijuPos) then
		return nil, send
	end
	local guard = math.max(1, homeGuardCount or 1)
	local margin = threatMargin or 360
	if #homeCombatUnitIds <= guard then
		return nil, send
	end

	local home: AiCityStatus? = nil
	local threatenedNeighbour: AiCityStatus? = nil
	local bestThreatScore = -math.huge

	for _, city in cities do
		if city.cityId == homeCityId then
			home = city
		elseif city.standing then
			local dist = flatDist(kaijuPos, city.center)
			local underAttack = dist <= city.radius + margin or city.coreHealthFraction < 0.85
			if underAttack and dist <= city.radius + margin * 1.4 then
				local score = (city.radius + margin * 1.4 - dist)
					+ (1 - city.coreHealthFraction) * 450
				if score > bestThreatScore then
					bestThreatScore = score
					threatenedNeighbour = city
				end
			end
		end
	end

	-- Never abandon a home city that is itself threatened.
	if home then
		local homeDist = flatDist(kaijuPos, home.center)
		if homeDist <= home.radius + margin * 1.15 or home.coreHealthFraction < 0.85 then
			return nil, send
		end
	end

	if not threatenedNeighbour then
		return nil, send
	end

	-- Keep the first `guard` units at home and send the rest to reinforce.
	local spare = math.min(#homeCombatUnitIds - guard, most or math.huge)
	for index = #homeCombatUnitIds, #homeCombatUnitIds - spare + 1, -1 do
		send[homeCombatUnitIds[index]] = true
	end
	return threatenedNeighbour.cityId, send
end

-- Rogue robot tactics: circles and flanks, varies attack timing, checks LOS,
-- sweeps along last-known heading when target is lost, and backs off when hurt.
function UnitTactics.DecideRogueAction(input: RogueInput, options: RogueOptions?): RogueDecision
	local opts = options or {} :: RogueOptions
	local flankAngle = math.rad(opts.flankAngleDegrees or 52)
	local flankSwitchSeconds = opts.flankSwitchSeconds or 3.2
	local jitterMin = opts.attackJitterMin or 0.25
	local jitterMax = opts.attackJitterMax or 0.95
	local backoffDist = opts.backoffDistance or 36
	local sweepDist = opts.searchSweepDistance or 38
	local sweepCount = math.max(1, opts.searchSweepCount or 3)
	local arrivalDist = opts.arrivalDistance or 8

	local side = if input.flankSide < 0 then -1 else 1
	local nextSwitchAt = input.flankSwitchAt
	if input.now >= nextSwitchAt then
		side = -side
		nextSwitchAt = input.now + flankSwitchSeconds
	end

	local nextAttackReadyAt = input.nextAttackReadyAt
	local jitterScale = if input.enraged then 0.6 else 1
	local clampedRoll =
		math.clamp(if isFinite(input.jitterRoll) then input.jitterRoll else 0.5, 0, 1)

	-- 1. Backoff window (post-stagger or badly hurt reset).
	if input.now < input.backoffUntil and input.targetPos and isFiniteVec(input.targetPos) then
		local away = safeFlatUnit(input.position - input.targetPos, Vector3.new(side, 0, 1))
		local angled = rotateFlat(away, side * 0.35)
		return {
			action = "Backoff",
			moveGoal = input.position + angled * backoffDist,
			nextFlankSide = side,
			nextFlankSwitchAt = nextSwitchAt,
			nextAttackReadyAt = nextAttackReadyAt,
			nextSearchStep = 0,
		}
	end

	-- 2. Active sensed target.
	if input.targetPos and isFiniteVec(input.targetPos) then
		local dist = input.distance or flatDist(input.position, input.targetPos)
		local attackReady = input.now >= nextAttackReadyAt

		if input.hasLineOfSight and attackReady then
			local nextDelay = (jitterMin + (jitterMax - jitterMin) * clampedRoll) * jitterScale
			if dist <= input.attackRange then
				return {
					action = "Swipe",
					moveGoal = input.targetPos,
					nextFlankSide = side,
					nextFlankSwitchAt = nextSwitchAt,
					nextAttackReadyAt = input.now + nextDelay,
					nextSearchStep = 0,
				}
			elseif dist <= input.lungeRange and dist > input.attackRange * 0.85 then
				return {
					action = "Lunge",
					moveGoal = input.targetPos,
					nextFlankSide = side,
					nextFlankSwitchAt = nextSwitchAt,
					nextAttackReadyAt = input.now + nextDelay,
					nextSearchStep = 0,
				}
			end
		end

		-- If LOS is blocked, chase directly around cover to regain sightlines.
		if not input.hasLineOfSight then
			return {
				action = "Chase",
				moveGoal = input.targetPos,
				nextFlankSide = side,
				nextFlankSwitchAt = nextSwitchAt,
				nextAttackReadyAt = nextAttackReadyAt,
				nextSearchStep = 0,
			}
		end

		-- Circle and flank at mid/close range instead of walking straight into fire.
		if dist <= input.lungeRange * 1.75 then
			local toTarget = safeFlatUnit(input.targetPos - input.position, Vector3.new(0, 0, -1))
			local flankDir = rotateFlat(toTarget, flankAngle * side)
			local step = math.clamp(dist * 0.55, 16, 42)
			return {
				action = "Flank",
				moveGoal = input.position + flankDir * step,
				nextFlankSide = side,
				nextFlankSwitchAt = nextSwitchAt,
				nextAttackReadyAt = nextAttackReadyAt,
				nextSearchStep = 0,
			}
		end

		return {
			action = "Chase",
			moveGoal = input.targetPos,
			nextFlankSide = side,
			nextFlankSwitchAt = nextSwitchAt,
			nextAttackReadyAt = nextAttackReadyAt,
			nextSearchStep = 0,
		}
	end

	-- 3. Lost target: multi-point directional search along last-known heading.
	if input.lastKnownPos and isFiniteVec(input.lastKnownPos) and input.searchStep < sweepCount then
		local heading = if input.lastKnownVel
				and isFiniteVec(input.lastKnownVel)
				and flat(input.lastKnownVel).Magnitude > 2
			then safeFlatUnit(input.lastKnownVel, Vector3.new(0, 0, -1))
			else safeFlatUnit(input.lastKnownPos - input.position, Vector3.new(0, 0, -1))

		local step = input.searchStep
		local goal: Vector3
		if step == 0 then
			goal = input.lastKnownPos
		elseif step == 1 then
			goal = input.lastKnownPos + heading * sweepDist
		else
			local checkDir = rotateFlat(heading, side * math.rad(55))
			goal = input.lastKnownPos + checkDir * (sweepDist * 0.9)
		end

		local nextStep = step
		if flatDist(input.position, goal) <= arrivalDist then
			nextStep = step + 1
		end
		if nextStep < sweepCount then
			return {
				action = "Search",
				moveGoal = goal,
				nextFlankSide = side,
				nextFlankSwitchAt = nextSwitchAt,
				nextAttackReadyAt = nextAttackReadyAt,
				nextSearchStep = nextStep,
			}
		end
	end

	return {
		action = "Patrol",
		moveGoal = nil,
		nextFlankSide = side,
		nextFlankSwitchAt = nextSwitchAt,
		nextAttackReadyAt = nextAttackReadyAt,
		nextSearchStep = sweepCount,
	}
end

-- Whether a step keeps a tank out of its neighbours. A tank already inside one may
-- always take a step that leads out of it.
function UnitTactics.StepIsClear(
	position: Vector3,
	travelled: Vector3,
	others: { Vector3 },
	body: number
): boolean
	for _, other in others do
		local after = flatDist(other, travelled)
		if after < body and after < flatDist(other, position) then
			return false
		end
	end
	return true
end

-- Which way a halted tank shuffles to stop standing in another one, or nil when
-- there is room. `sideways` settles it for two in exactly the same place.
function UnitTactics.WayToRoom(
	position: Vector3,
	sideways: Vector3,
	others: { Vector3 },
	room: number
): Vector3?
	local push = Vector3.zero
	for _, other in others do
		local away = flat(position - other)
		local distance = away.Magnitude
		if distance < room then
			local unit = if distance > 0.5 then away / distance else sideways
			push += unit * (1 - distance / room)
		end
	end
	return if push.Magnitude > 0.02 then push.Unit else nil
end

return table.freeze(UnitTactics)
