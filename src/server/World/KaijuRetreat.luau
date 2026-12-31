--!strict

-- Whether the computer's kaiju runs from a city, where to, when it has rested enough, and
-- which way and with what in mind it comes back. Plain values in and out, like KaijuMind,
-- which asks it before everything else. The numbers are in RetreatRules and are handed in.
-- Whatever it is doing has a time limit, so that nothing can leave it stuck.
local KaijuRetreat = {}
KaijuRetreat.__index = KaijuRetreat

export type Stage = "Running" | "Resting" | "Returning"
export type Aim = "Guns" | "Power" | "Core"
export type Refuge = { id: string, kind: string, position: Vector3 }

export type City = {
	id: string,
	center: Vector3,
	radius: number,
	-- How much of what it has to break there still stands, and whether that is nearly done.
	left: number,
	isFinishing: boolean,
	hasStation: boolean,
	-- Where it can come in from.
	sides: { Vector3 }?,
}

export type View = {
	now: number,
	position: Vector3,
	-- 0 to 1, and what it has lost since the last look.
	health: number,
	lost: number,
	timeLeft: number?,
	isYoung: boolean,
	-- In the middle of an attack, off its feet or in the air: it cannot be getting anywhere.
	isHeld: boolean,
	city: City?,
	-- Every city that still stands.
	cities: { City },
	refuges: { Refuge },
	-- Towards whatever is firing at it, or nothing.
	fire: Vector3?,
	-- Who has hurt it since the last look, and where they are.
	hurt: { { id: string, amount: number } },
	placeOf: (id: string) -> Vector3?,
}

export type Order = {
	stage: Stage,
	-- Where to, unless it stays where it is.
	goal: Vector3?,
	pace: number,
	roar: boolean,
}

-- What it has made up its mind to do once it is back.
export type Plan = {
	cityId: string,
	from: Vector3,
	aim: Aim,
	-- The guns that hurt it most, worst first.
	guns: { { id: string, position: Vector3 } },
}

type Sample = { at: number, health: number, left: number }
type Grudge = { amount: number, position: Vector3 }

local MOST_GUNS = 3
-- A gun is worth coming back for when it did this much of the harm.
local WORST_SHARE = 0.25
-- What makes one refuge better than another. Its lair is home, and a wild place that is
-- awake gives it a new pack.
local HOMELY: { [string]: number } = { Lair = 16, Wild = 20, Open = 0 }
local USED_BEFORE = 45

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return flat(a - b).Magnitude
end

-- How near the straight way from one place to another comes to a third.
local function passes(from: Vector3, to: Vector3, place: Vector3): number
	local way, middle = flat(to - from), flat(place - from)
	local along = math.clamp(middle:Dot(way) / math.max(1, way:Dot(way)), 0, 1)
	return (middle - way * along).Magnitude
end

-- The angle between two places seen from a third, in degrees.
local function between(middle: Vector3, a: Vector3, b: Vector3): number
	local one, two = flat(a - middle), flat(b - middle)
	if one.Magnitude < 1 or two.Magnitude < 1 then
		return 0
	end
	return math.deg(math.acos(math.clamp(one.Unit:Dot(two.Unit), -1, 1)))
end

function KaijuRetreat.new(rules: any)
	return setmetatable({
		_rules = rules,
		_stage = nil :: Stage?,
		_times = 0,
		_isForced = false,
		_samples = {} :: { Sample },
		_sampledCity = nil :: string?,
		_grudges = {} :: { [string]: Grudge },
		-- Where it first set foot in the city it is fighting for.
		_cameFrom = nil :: Vector3?,
		_startedAt = 0,
		_stageAt = 0,
		_ceiling = 1,
		_goal = nil :: Vector3?,
		_used = {} :: { [string]: boolean },
		_tried = {} :: { [string]: boolean },
		_tries = 0,
		_cityId = "",
		_lastAim = nil :: Aim?,
		_plan = nil :: Plan?,
		_backAt = -math.huge,
		_notBefore = -math.huge,
		-- How it is getting on.
		_movedAt = 0,
		_movedFrom = Vector3.zero,
		_nearest = math.huge,
		_nearerAt = 0,
		_lookedAt = 0,
		-- What it has lost since it began what it is doing.
		_disturbed = 0,
	}, KaijuRetreat)
end

function KaijuRetreat:Stage(): Stage?
	return self._stage
end

function KaijuRetreat:Rules(): any
	return self._rules
end

function KaijuRetreat:Times(): number
	return self._times
end

-- The share of its health that it does not heal past, while it is away.
function KaijuRetreat:Ceiling(): number?
	return if self._stage then self._ceiling else nil
end

-- For trying it out: it runs at the next look, whatever it thinks of its chances.
function KaijuRetreat:Force()
	self._isForced = true
end

function KaijuRetreat:_isAt(view: View, city: City): boolean
	return flatDistance(view.position, city.center) < city.radius * 1.1 + self._rules.CityMargin
end

-- Out of reach of what stands in any of them.
function KaijuRetreat:_isAway(view: View): boolean
	for _, city in view.cities do
		if self:_isAt(view, city) then
			return false
		end
	end
	return true
end

-- Keeps count of how the fight goes, and of who does it most harm.
function KaijuRetreat:_watch(view: View)
	local city = view.city
	if not city or not self:_isAt(view, city) then
		table.clear(self._samples)
		self._sampledCity = nil
		return
	end
	if self._sampledCity ~= city.id then
		self._sampledCity = city.id
		self._cameFrom = view.position
		table.clear(self._samples)
		table.clear(self._grudges)
	end
	for _, entry in view.hurt do
		local place = view.placeOf(entry.id)
		local known = self._grudges[entry.id]
		if known then
			known.amount += entry.amount
			known.position = place or known.position
		elseif place then
			self._grudges[entry.id] = { amount = entry.amount, position = place }
		end
	end
	local samples: { Sample } = self._samples
	local last = samples[#samples]
	if not last or view.now - last.at >= self._rules.SampleSeconds then
		table.insert(samples, { at = view.now, health = view.health, left = city.left })
		while #samples > 1 and view.now - samples[1].at > self._rules.WindowSeconds do
			table.remove(samples, 1)
		end
	end
end

-- Losing is not the same as being hurt: a kaiju that breaks the city faster than the city
-- breaks it stays, however bad it looks.
function KaijuRetreat:_isLosing(view: View, city: City): boolean
	local rules = self._rules
	local first: Sample? = self._samples[1]
	if not first or view.now - first.at < rules.WindowLeast then
		return false
	end
	local lost = first.health - view.health
	local worse = lost - math.max(0, first.left - city.left)
	if lost < rules.LeastLost or worse <= 0 then
		return false
	end
	local line = rules.Line
		+ math.clamp(worse * 0.5, 0, rules.Haste)
		- (if self._times > 0 then rules.Wiser else 0)
	return view.health <= line
end

function KaijuRetreat:_mayRun(view: View): boolean
	local rules = self._rules
	local city = view.city
	return city ~= nil
		and not view.isYoung
		and not city.isFinishing
		and self._times < rules.Most
		and view.health > rules.TooLate
		and view.now >= self._notBefore
		and view.now - self._backAt >= rules.AgainSeconds
		and (view.timeLeft == nil or view.timeLeft >= rules.LastSeconds)
		and self:_isAt(view, city)
		and self:_isLosing(view, city)
end

-- Far enough to be a chase and near enough to be one, away from the guns and past nobody
-- else's.
function KaijuRetreat:_chooseRefuge(view: View): Refuge?
	local rules = self._rules
	local best: Refuge? = nil
	local bestScore = -math.huge
	for _, refuge in view.refuges do
		local away = flatDistance(refuge.position, view.position)
		if self._tried[refuge.id] or away < rules.Nearest or away > rules.Furthest then
			continue
		end
		local score = 100 - math.abs(away - rules.Ideal) / rules.Ideal * 70
		score += HOMELY[refuge.kind] or 0
		score -= if self._used[refuge.id] then USED_BEFORE else 0
		local fire = view.fire
		if fire and fire.Magnitude > 0.1 then
			score -= flat(refuge.position - view.position).Unit:Dot(flat(fire).Unit) * 22
		end
		local isSafe = true
		for _, city in view.cities do
			local reach = city.radius * 1.1 + rules.Clear
			if flatDistance(refuge.position, city.center) < reach then
				isSafe = false
				break
			elseif
				-- The one it is in cannot be helped, but right through the middle of it is the
				-- long way out.
				self:_isAt(view, city)
			then
				local through = 1 - passes(view.position, refuge.position, city.center) / reach
				local onwards = flat(refuge.position - view.position):Dot(
					flat(city.center - view.position)
				) > 0
				score -= if onwards then through * 40 else 0
			elseif passes(view.position, refuge.position, city.center) < reach then
				score -= 60
			end
		end
		if isSafe and score > bestScore then
			best, bestScore = refuge, score
		end
	end
	return best
end

function KaijuRetreat:_enter(view: View, stage: Stage, goal: Vector3?)
	self._stage = stage
	self._stageAt = view.now
	self._disturbed = 0
	self:_setOut(view, goal)
end

function KaijuRetreat:_setOut(view: View, goal: Vector3?)
	self._goal = goal
	self._movedAt, self._movedFrom = view.now, view.position
	self._nearest, self._nearerAt = math.huge, view.now
end

-- Whether it has stopped getting anywhere. What keeps it from trying does not count.
function KaijuRetreat:_isStuck(view: View): boolean
	local rules = self._rules
	local goal: Vector3? = self._goal
	if view.isHeld or not goal then
		self._movedAt += view.now - self._lookedAt
		self._nearerAt += view.now - self._lookedAt
		return false
	end
	if flatDistance(view.position, self._movedFrom) > rules.StuckStuds then
		self._movedAt, self._movedFrom = view.now, view.position
	end
	local away = flatDistance(goal, view.position)
	if away < self._nearest - rules.StuckStuds then
		self._nearest, self._nearerAt = away, view.now
	end
	return view.now - self._movedAt > rules.StuckSeconds
		or view.now - self._nearerAt > rules.NoNearerSeconds
end

function KaijuRetreat:_begin(view: View): Order?
	local city = view.city
	table.clear(self._tried)
	self._tries = 0
	local refuge = if city then self:_chooseRefuge(view) else nil
	if not refuge or not city then
		-- Nowhere to go. It fights on, and looks again in a while.
		self._notBefore = view.now + 10
		return nil
	end
	self._times += 1
	self._startedAt = view.now
	self._ceiling = self._rules.Ceiling
	self._cityId = city.id
	self._used[refuge.id], self._tried[refuge.id] = true, true
	self:_enter(view, "Running", refuge.position)
	return { stage = "Running", goal = refuge.position, pace = self._rules.Pace, roar = true }
end

-- The way in that is furthest round from the last one without being a walk right round the
-- city, and not one that leads through the middle of it.
function KaijuRetreat:_chooseSide(view: View, city: City): Vector3
	local rules = self._rules
	local before: Vector3 = self._cameFrom or view.position
	local best: Vector3? = nil
	local bestScore = -math.huge
	for _, side in city.sides or {} do
		local round = between(city.center, side, before)
		local score = math.min(round, rules.OtherSide) / rules.OtherSide * 100
		score -= flatDistance(side, view.position) * 0.02
		if passes(view.position, side, city.center) < city.radius then
			score -= 35
		end
		if score > bestScore then
			best, bestScore = side, score
		end
	end
	return best or city.center
end

function KaijuRetreat:_choosePlan(city: City, from: Vector3): Plan
	local guns = {} :: { { id: string, position: Vector3, amount: number } }
	local whole = 0
	for id, grudge in self._grudges do
		whole += grudge.amount
		if string.sub(id, 1, 7) == "turret:" then
			table.insert(guns, { id = id, position = grudge.position, amount = grudge.amount })
		end
	end
	table.sort(guns, function(a, b)
		return if a.amount ~= b.amount then a.amount > b.amount else a.id < b.id
	end)
	local worst = {} :: { { id: string, position: Vector3 } }
	for index = 1, math.min(#guns, MOST_GUNS) do
		table.insert(worst, { id = guns[index].id, position = guns[index].position })
	end
	local hasGuns = guns[1] ~= nil and guns[1].amount >= whole * WORST_SHARE
	local mayPower = city.hasStation and self._lastAim ~= "Power"
	local aim: Aim = "Core"
	-- Any gun will do when there is no power station to go for.
	if self._lastAim ~= "Guns" and (hasGuns or (#worst > 0 and not mayPower)) then
		aim = "Guns"
	elseif mayPower then
		aim = "Power"
	end
	self._lastAim = aim
	return { cityId = city.id, from = from, aim = aim, guns = worst }
end

function KaijuRetreat:_turnBack(view: View): Order?
	local city: City? = nil
	for _, other in view.cities do
		if other.id == self._cityId then
			city = other
		end
	end
	city = city or view.city
	if not city then
		self:_end(view)
		return nil
	end
	local side = self:_chooseSide(view, city)
	self._plan = self:_choosePlan(city, side)
	self:_enter(view, "Returning", side)
	return { stage = "Returning", goal = side, pace = self._rules.BackPace, roar = true }
end

function KaijuRetreat:_end(view: View)
	self._stage = nil
	self._goal = nil
	self._backAt = view.now
	table.clear(self._samples)
	self._sampledCity = nil
end

function KaijuRetreat:_run(view: View): Order?
	local rules = self._rules
	local goal: Vector3 = self._goal
	local isAway = self:_isAway(view)
	if flatDistance(view.position, goal) < rules.Arrived then
		self:_enter(view, "Resting", nil)
		return { stage = "Resting", goal = nil, pace = 1, roar = false }
	end
	local isLate = view.now - self._stageAt > rules.RunSeconds
	if isLate or self:_isStuck(view) then
		if isAway then
			-- As good a place as any.
			self:_enter(view, "Resting", nil)
			return { stage = "Resting", goal = nil, pace = 1, roar = false }
		end
		self._tries += 1
		local other = if self._tries < 3 and not isLate then self:_chooseRefuge(view) else nil
		if not other then
			-- There is no way out of here, so it had better fight.
			self:_end(view)
			return nil
		end
		self._used[other.id], self._tried[other.id] = true, true
		self:_setOut(view, other.position)
	end
	return { stage = "Running", goal = self._goal, pace = rules.Pace, roar = false }
end

function KaijuRetreat:_rest(view: View): Order?
	local rules = self._rules
	local rested, gone = view.now - self._stageAt, view.now - self._startedAt
	local isWell = view.health >= self._ceiling - 0.015
	local isDisturbed = self._disturbed >= rules.RestDisturbed
	local isShort = view.timeLeft ~= nil and view.timeLeft < rules.LastSeconds / 2
	if
		isDisturbed
		or isShort
		or (
			rested >= rules.RestLeast
			and (gone >= rules.BackBy or (isWell and gone >= rules.BackFrom))
		)
	then
		return self:_turnBack(view)
	end
	return { stage = "Resting", goal = nil, pace = 1, roar = false }
end

function KaijuRetreat:_return(view: View): (Order?, Plan?)
	local rules = self._rules
	local plan: Plan = self._plan
	local city: City? = nil
	for _, other in view.cities do
		if other.id == plan.cityId then
			city = other
		end
	end
	if
		not city
		or flatDistance(view.position, plan.from) < rules.Arrived * 1.6
		or flatDistance(view.position, city.center) < city.radius * 0.9
		or view.now - self._stageAt > rules.RoundSeconds
		or self._disturbed >= rules.BackDisturbed
		or self:_isStuck(view)
	then
		self:_end(view)
		return nil, if city then plan else nil
	end
	return { stage = "Returning", goal = plan.from, pace = rules.BackPace, roar = false }, nil
end

-- What it is to do now, or nil to fight as it always does; with a plan at the moment that it
-- is back.
function KaijuRetreat:Step(view: View): (Order?, Plan?)
	local stage: Stage? = self._stage
	local order: Order?, plan: Plan? = nil, nil
	if stage then
		self._disturbed += view.lost
		if stage ~= "Returning" and self:_isAway(view) then
			self._ceiling = math.max(
				self._rules.CeilingLeast,
				self._ceiling - view.lost * self._rules.ChasedCost
			)
		end
	end
	if stage == "Running" then
		order = self:_run(view)
	elseif stage == "Resting" then
		order = self:_rest(view)
	elseif stage == "Returning" then
		order, plan = self:_return(view)
	else
		self:_watch(view)
		if self._isForced or self:_mayRun(view) then
			self._isForced = false
			order = self:_begin(view)
		end
	end
	self._lookedAt = view.now
	return order, plan
end

return table.freeze(KaijuRetreat)
