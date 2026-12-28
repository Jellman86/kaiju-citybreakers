--!strict

-- Four rounds make a run, and each is more of a party than the one before: an ordinary one,
-- one with a surprise, one with two of them, and THE BIG ONE with all there are. A visit is
-- about half an hour, and the finale should be in it. What everybody sees is where the run is
-- and what comes next, so there is always a reason for one more. That it is reason enough is
-- a hypothesis (docs/DECISIONS.md).
--
-- The run belongs to everybody on the server, so that all the cards say the same. Who won
-- what in it is each player's own. RunBook keeps it, on the server, and it ends with the visit.
local RunRules = {}

export type Kind = "WarmUp" | "One" | "Double" | "Big"
export type Side = "Kaiju" | "Commander"
export type Look = { title: string, say: string }

-- How somebody did against the one other player there was: which side each win was on,
-- the oldest first and no more than a few, and how many there are in all.
export type Record = { name: string, wins: number, on: { Side }, isChampion: boolean? }
-- Whoever won most of a run in which players met each other. With the score if it was the
-- same two all along, and nobody's name if they came out level.
export type Champion = { name: string?, own: number?, theirs: number? }
-- What each player is told of the run with the results of a round.
export type View = {
	-- One letter for each round of it so far, this one included.
	marks: string,
	-- Whether it was one of the run at all: not if its kaiju gave up.
	isCounted: boolean,
	-- That was the last round of the run. The next one begins another.
	isDone: boolean,
	-- Whoever played each side, if there was one of each and nobody else.
	duel: { kaiju: Record, commander: Record }?,
	-- With more of them: who has won how often on this visit, the most first.
	wins: { { name: string, wins: number, isChampion: boolean? } }?,
	-- Only with the last round of a run, and only if there was anybody to beat in it.
	champion: Champion?,
}

-- A kaiju who walks out has lost. Nobody sets a record against somebody who has gone, and
-- the round is not one of the run. This early it was not a round at all, and counts for
-- nothing. The number is provisional.
export type Forfeit = "Void" | "Late"
RunRules.VoidSeconds = 60

RunRules.Length = 4
RunRules.Mark = table.freeze({ Won = "W", Lost = "L", Missed = "-" })
-- On every player, written by the server: their marks in the run that is going on, and
-- whether they have been to the end of a round before.
RunRules.MarksAttribute = "RunMarks"
RunRules.VeteranAttribute = "HasPlayedRound"
-- And who else they last played against, one to one, with how often each has won.
RunRules.RivalAttribute = "Rival"
RunRules.RivalWinsAttribute = "RivalWins"
-- And whether they won the last run there was. Until the next one ends, or they leave.
RunRules.ChampionAttribute = "IsChampion"

local PLAN = table.freeze({ "WarmUp", "One", "Double", "Big" }) :: { Kind }

RunRules.Kinds = table.freeze({
	WarmUp = { title = "WARM-UP ROUND", say = "No surprises. Just smash and defend!" },
	One = { title = "SURPRISE ROUND", say = "One surprise. Nobody knows which!" },
	Double = { title = "DOUBLE TWIST", say = "Two surprises at once!" },
	Big = { title = "THE BIG ONE", say = "Every surprise at once!" },
} :: { [Kind]: Look })

function RunRules.KindAt(place: number): Kind
	return PLAN[(place - 1) % RunRules.Length + 1]
end

-- What the next round is, with `done` of the run behind them. Somebody who plays with
-- friends who know the game can do with a surprise. A crowd of newcomers cannot, and gets
-- an ordinary round first: the run waits for them (Counts).
function RunRules.KindFor(done: number, players: number, veterans: number): Kind
	if veterans <= 0 or veterans * 2 < players then
		return "WarmUp"
	end
	return RunRules.KindAt(done + 1)
end

-- Whether a round of this kind was the next one of the run. One that newcomers were spared
-- is still to come, or a run could end without its finale.
function RunRules.Counts(done: number, kind: Kind): boolean
	return kind == RunRules.KindAt(done + 1)
end

function RunRules.ForfeitAfter(seconds: number): Forfeit
	return if seconds < RunRules.VoidSeconds then "Void" else "Late"
end

-- Somebody's name as everybody sees it, with a star for the champion.
function RunRules.Starred(name: string, isChampion: any): string
	return if isChampion == true then `★ {name}` else name
end

local function count(marks: string, letter: string): number
	return select(2, string.gsub(marks, letter, ""))
end

-- How many of the rounds somebody has won, and how many they played.
function RunRules.Tally(marks: string): (number, number)
	local won = count(marks, RunRules.Mark.Won)
	return won, won + count(marks, RunRules.Mark.Lost)
end

return table.freeze(RunRules)
