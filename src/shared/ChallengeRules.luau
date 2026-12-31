--!strict

-- One small goal at a time for the player of a kaiju: which ones are possible here and
-- now, what they say, and when they are done. Plain values in and new values out; the
-- numbers are in Config.Rampage.Challenge and the server decides (RampageService).
local ChallengeRules = {}

export type Goal = { count: number, seconds: number }
export type Tuning = {
	FirstAfterSeconds: number,
	LearntAnywaySeconds: number,
	PauseSeconds: number,
	LastCallSeconds: number,
	Energy: number,
	HealShare: number,
	CoreNearlyBroken: number,
	Goals: { [string]: Goal },
	WildWalkSeconds: number,
	TownLeast: number,
	TownMost: number,
}

-- What is round the kaiju. Everything counted is close enough to matter.
export type Field = {
	mapId: string,
	-- As in KaijuRoster.
	power: string,
	leaps: boolean,
	-- Not evolved yet: too weak for a city.
	isYoung: boolean,
	hasCars: boolean,
	guns: number,
	launchers: number,
	-- Only what it can break.
	buildings: number,
	fliers: number,
	tanks: number,
	town: { id: string, left: number }?,
	wild: { name: string, walkSeconds: number, secondsLeft: number }?,
	-- 0 to 1, and whether it stands in one of the cities it has come for.
	health: number,
	inCity: boolean,
}

export type Moment = {
	elapsed: number,
	left: number,
	-- Reading how to play, or with an evolution to choose.
	isBusy: boolean,
	-- See HasLearnt.
	hasLearnt: boolean,
	-- In one of the cities it has come for: a fight is goal enough.
	inCity: boolean,
	-- Somebody new has enough to read without (FirstRound).
	isFirstRound: boolean,
	-- Of the weakest core that can be hit, 0 to 1; nil when there is none.
	weakestCore: number?,
}

export type Challenge = {
	goal: string,
	count: number,
	target: number,
	seconds: number,
	endsAt: number,
	-- Which town, or the name of the wild place.
	place: string?,
}

export type Event = {
	kind: "Building"
		| "Gun"
		| "Flier"
		| "CarHit"
		| "Wild"
		| "Missile"
		| "TankLanding"
		| "Chain"
		| "Hurt",
	-- How many at once, or how long the chain is.
	amount: number?,
	townId: string?,
}

-- The place in this list is the goal's number in the shuffle bag.
ChallengeRules.Order = table.freeze({
	"Cars",
	"Guns",
	"Untouched",
	"Flier",
	"Wild",
	"Missile",
	"Town",
	"TankLanding",
	"Chain",
}) :: { string }

-- On the player, for the screen. The goal is "" when there is none.
ChallengeRules.Attribute = table.freeze({
	Goal = "ChallengeGoal",
	Count = "ChallengeCount",
	Target = "ChallengeTarget",
	Seconds = "ChallengeSeconds",
	Until = "ChallengeUntil",
	Place = "ChallengePlace",
	-- "Energy", "Heal", "Missed" or "", and how much energy it was. `Ended` goes up with
	-- every one, so that the same answer twice running is still news.
	Result = "ChallengeResult",
	Paid = "ChallengePaid",
	Ended = "ChallengeEnded",
})

-- Nobody leaves a fight they are winning for a rest at the lake.
local WILD_BELOW = 0.65
-- Seconds in a wild place's ring, and a few to spare.
local WILD_SPARE = 12

-- The powers that bring a missile down, and how to do it.
local MISSILE_HELP: { [string]: string } = {
	Clap = "Let one get close, then clap it out of the sky.",
	Whirlpool = "Let one get close, then swallow it with your whirlpool.",
	Lift = "Let one get close, then use your Lift to throw it off.",
}

local SUITS: { [string]: (tuning: Tuning, field: Field) -> boolean } = {
	Cars = function(_, field)
		return field.hasCars
	end,
	-- Guns hardly feel a kaiju that has not evolved.
	Guns = function(tuning, field)
		return not field.isYoung and field.guns >= tuning.Goals.Guns.count
	end,
	Untouched = function(tuning, field)
		return field.buildings >= tuning.Goals.Untouched.count + 2 and field.guns <= 2
	end,
	Flier = function(_, field)
		return field.fliers > 0
	end,
	Wild = function(tuning, field)
		local wild = field.wild
		return wild ~= nil
			and field.health < WILD_BELOW
			and not field.inCity
			and wild.walkSeconds <= tuning.WildWalkSeconds
			and wild.walkSeconds + WILD_SPARE <= wild.secondsLeft
	end,
	Missile = function(_, field)
		return field.launchers > 0 and MISSILE_HELP[field.power] ~= nil
	end,
	Town = function(tuning, field)
		local town = field.town
		return town ~= nil and town.left >= tuning.TownLeast and town.left <= tuning.TownMost
	end,
	TankLanding = function(_, field)
		return field.leaps and field.tanks > 0
	end,
	Chain = function(tuning, field)
		return field.buildings >= tuning.Goals.Chain.count
	end,
}

-- The numbers of every goal that can be done from here. When the last one is all there
-- is, nothing: the same thing twice running is a chore.
function ChallengeRules.Suitable(tuning: Tuning, field: Field, last: number?): { number }
	local list = {} :: { number }
	for index, goal in ChallengeRules.Order do
		if SUITS[goal](tuning, field) then
			table.insert(list, index)
		end
	end
	if #list == 1 and list[1] == last then
		return {}
	end
	return list
end

-- The guide teaches the three attacks one after another, on the player's own device. This is
-- as much of that as the server can see.
function ChallengeRules.HasLearnt(
	tuning: Tuning,
	level: number,
	used: { [string]: boolean },
	elapsed: number
): boolean
	return level > 0
		or (
			used.smash == true
			and used.special == true
			and (used.power == true or elapsed >= tuning.LearntAnywaySeconds)
		)
end

local function isCoreFalling(tuning: Tuning, moment: Moment): boolean
	return moment.weakestCore ~= nil and moment.weakestCore <= tuning.CoreNearlyBroken
end

function ChallengeRules.MayStart(tuning: Tuning, moment: Moment): boolean
	return moment.elapsed >= tuning.FirstAfterSeconds
		and moment.left >= tuning.LastCallSeconds
		and moment.hasLearnt
		and not moment.isBusy
		and not moment.inCity
		and not moment.isFirstRound
		and not isCoreFalling(tuning, moment)
end

-- Whether to take one away without a word, because there is something better to do.
function ChallengeRules.IsCalledOff(tuning: Tuning, moment: Moment): boolean
	return isCoreFalling(tuning, moment)
end

function ChallengeRules.Begin(tuning: Tuning, number: number, field: Field, now: number): Challenge
	local goal = ChallengeRules.Order[number]
	local own = tuning.Goals[goal]
	local target, seconds = own.count, own.seconds
	local place: string? = nil
	if goal == "Town" and field.town then
		target, place = field.town.left, field.town.id
	elseif goal == "Wild" and field.wild then
		seconds, place = math.min(seconds, field.wild.secondsLeft), field.wild.name
	end
	return {
		goal = goal,
		count = 0,
		target = target,
		seconds = seconds,
		endsAt = now + seconds,
		place = place,
	}
end

local LISTENS: { [string]: string } = {
	Cars = "CarHit",
	Guns = "Gun",
	Untouched = "Building",
	Flier = "Flier",
	Wild = "Wild",
	Missile = "Missile",
	Town = "Building",
	TankLanding = "TankLanding",
	Chain = "Chain",
}

-- How far along it is after something has happened.
function ChallengeRules.Note(challenge: Challenge, event: Event): Challenge
	local count = challenge.count
	if event.kind == "Hurt" then
		-- Back to the start, and not over: that would only teach it to hide.
		count = if challenge.goal == "Untouched" then 0 else count
	elseif event.kind ~= LISTENS[challenge.goal] then
		return challenge
	elseif event.kind == "Chain" then
		count = math.max(count, math.floor(event.amount or 0))
	elseif challenge.goal ~= "Town" or event.townId == challenge.place then
		count += event.amount or 1
	end
	count = math.min(count, challenge.target)
	if count == challenge.count then
		return challenge
	end
	local after = table.clone(challenge)
	after.count = count
	return after
end

function ChallengeRules.IsDone(challenge: Challenge): boolean
	return challenge.count >= challenge.target
end

-- What the screen says about it. `place` is the name of a wild place.
function ChallengeRules.Say(
	goal: string,
	target: number,
	place: string?,
	mapId: string,
	power: string
): (string, string)
	if goal == "Cars" then
		return `THROW {target} THINGS`, "Pick one up, aim and throw. It has to hit something!"
	elseif goal == "Guns" then
		return `SMASH {target} GUNS`, "Any guns will do. They started it."
	elseif goal == "Untouched" then
		return `BREAK {target} BUILDINGS UNTOUCHED`, "One hit on you and the count starts again."
	elseif goal == "Flier" then
		if mapId == "deep" then
			return "SMASH A SUB", "Attack subs and sea drones both count."
		end
		return "SWAT A FLYER", "Anything that flies counts. Even the little drones."
	elseif goal == "Wild" then
		return `REST AT {string.upper(place or "")}`,
			"Follow the green marker and stand in the ring until it fills up."
	elseif goal == "Missile" then
		return "SWAT A MISSILE", MISSILE_HELP[power] or MISSILE_HELP.Clap
	elseif goal == "Town" then
		return "LEAVE NOTHING STANDING",
			"Knock down every building left in this town. Yes, the sheds too."
	elseif goal == "TankLanding" then
		return "LAND ON A TANK", "Leap, and come down right on top of one. Crunch!"
	end
	return `GET A CHAIN OF {target}`, "Break things fast, one after another. Do not stop!"
end

-- What to look at beside it (LookSheet).
ChallengeRules.Icon = table.freeze({
	Cars = "Car",
	Guns = "MachineGun",
	Untouched = "Smash",
	Flier = "Gunship",
	Wild = "Star",
	Missile = "Rocket",
	Town = "City",
	TankLanding = "Tank",
	Chain = "Boom",
}) :: { [string]: string }

return table.freeze(ChallengeRules)
