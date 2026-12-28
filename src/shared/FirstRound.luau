--!strict

-- What somebody who has never been to the end of a round is shown, and when. The game used to
-- say everything it has in the first minute: five orders in twenty seconds, and then nothing
-- but errands until the kaiju came. Now one thing follows another: the factory, a tank and
-- guns, the first of the kaiju's young, a treasure, and only then all the rest. For a kaiju:
-- its buttons first, a treasure once it has evolved, and then the rest.
--
-- Plain values in and out. That this keeps more people playing is a hypothesis, and every
-- number is provisional (docs/DECISIONS.md).
local FirstRound = {}

export type Stage = "First" | "Learning" | "Treasure" | "Open"
export type Thing = "Sites" | "Treasure" | "Wild" | "Supplies"

export type Moment = {
	isKaiju: boolean,
	-- Since the round began for them, and since this stage did.
	elapsed: number,
	stageSeconds: number,
	factoryOpen: boolean,
	-- They have the guns that the card asks for.
	isArmed: boolean,
	-- How long ago the first young came for them (EarlyRaid), and whether any are left there.
	raidAgo: number?,
	youngNear: boolean,
	hasEvolved: boolean,
	-- How many treasures nobody has, how many there were when the stage began, and how far it
	-- is to the nearest.
	treasures: number,
	treasuresBefore: number,
	treasureDistance: number?,
}

-- In all this time a new commander has one card, one marker with a name and no line across the
-- screen, unless the kaiju is upon them.
FirstRound.QuietSeconds = 60
-- The treasure is the thing to do from here on, whatever is unfinished.
FirstRound.TreasureBy = 110
-- With the guns up and no young by now, there are none to wait for: they only come ahead of the
-- computer's kaiju, from EarlyRaid.Waves[1].after on.
FirstRound.NoYoungBy = 78
-- They turn up one after another, so for this long none being there means nothing.
FirstRound.YoungSeconds = 8
-- Whoever does not go for it is shown the rest after this long, and whoever is nearly there a
-- little later.
FirstRound.TreasureSeconds = 100
FirstRound.TreasureMost = 150
FirstRound.NearlyThere = 500

-- From which stage on each thing has a marker, a line across the screen and a card.
local ORDER: { [string]: number } =
	table.freeze({ First = 1, Learning = 2, Treasure = 3, Open = 4 })
local FROM: { [string]: number } = table.freeze({
	Sites = ORDER.Learning,
	Treasure = ORDER.Treasure,
	Wild = ORDER.Open,
	Supplies = ORDER.Open,
})

-- Whoever has no stage knows the game, and is shown everything.
function FirstRound.Shows(stage: string?, thing: Thing): boolean
	return stage == nil or (ORDER[stage] or ORDER.Open) >= FROM[thing]
end

-- The buttons that somebody new does without until there is a use for them. The two of the
-- kaiju come with a goal on the card or its first evolution; making faces is for a round in
-- which everything else is known.
function FirstRound.HasButton(
	stage: string?,
	id: string,
	hasEvolved: boolean,
	wasOnCard: boolean
): boolean
	if stage == nil then
		return true
	elseif id == "taunt" then
		return false
	elseif id == "roar" or id == "brood" then
		return hasEvolved or wasOnCard
	end
	return true
end

local function isReadyForTreasure(moment: Moment): boolean
	if moment.isKaiju then
		return moment.hasEvolved
	elseif moment.elapsed >= FirstRound.TreasureBy then
		return true
	end
	-- Guns first: with the kaiju's young at an empty city nobody is sent off into the country.
	if not moment.isArmed then
		return false
	end
	local ago = moment.raidAgo
	-- One from an earlier round is no news.
	if ago and ago <= moment.elapsed + 2 then
		return ago >= FirstRound.YoungSeconds and not moment.youngNear
	end
	return moment.elapsed >= FirstRound.NoYoungBy
end

-- Never goes back: a factory that is lost again is the card's business (GuideRules).
function FirstRound.Next(stage: Stage, moment: Moment): Stage
	if stage == "Open" then
		return stage
	elseif stage == "First" then
		return if moment.isKaiju or moment.factoryOpen then "Learning" else "First"
	elseif stage == "Learning" then
		if not isReadyForTreasure(moment) then
			return stage
		end
		return if moment.treasures > 0 then "Treasure" else "Open"
	end
	if moment.treasures < moment.treasuresBefore or moment.treasures == 0 then
		return "Open"
	end
	local isNearlyThere = (moment.treasureDistance or math.huge) < FirstRound.NearlyThere
	local most = if isNearlyThere then FirstRound.TreasureMost else FirstRound.TreasureSeconds
	return if moment.stageSeconds >= most then "Open" else "Treasure"
end

return table.freeze(FirstRound)
