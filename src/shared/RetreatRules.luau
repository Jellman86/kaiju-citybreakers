--!strict

-- When the computer's kaiju has had enough of a city, how it gets away, how long it licks its
-- wounds and what it comes back for. The numbers are here, and what everybody may read off its
-- body; the deciding is done in KaijuRetreat. That a fight with a break in it is a better one
-- is a hypothesis, and every number is provisional (docs/DECISIONS.md).
local RetreatRules = {}

export type Stage = "Running" | "Resting" | "Returning"
RetreatRules.Stage = table.freeze({
	Running = "Running" :: Stage,
	Resting = "Resting" :: Stage,
	Returning = "Returning" :: Stage,
})

-- On the kaiju's body: which of those it is at, or nothing.
RetreatRules.Attribute = "Retreat"
-- And the share of its health that nothing heals it past until it is back.
RetreatRules.CeilingAttribute = "HealsUpTo"
-- On ServerStorage, in Studio only: set it to true and the kaiju has had enough.
RetreatRules.TryAttribute = "ForceRetreat"
-- What it is brought down to for that, if it has more.
RetreatRules.TryHealth = 0.42

export type Rules = {
	-- How often in a round.
	Most: number,
	-- It thinks of running from this share of its health down.
	Line: number,
	-- Losing fast moves the line up by as much as this; having run before moves it down.
	Haste: number,
	Wiser: number,
	-- Under this it is too late: it stays and goes down fighting.
	TooLate: number,
	-- What it has to have lost over the last while, however the city is doing.
	LeastLost: number,
	-- How long that while is, and how much of it there has to have been.
	WindowSeconds: number,
	WindowLeast: number,
	SampleSeconds: number,
	-- No running with less time left than this, nor so soon after it came back.
	LastSeconds: number,
	AgainSeconds: number,
	-- This far outside a city's houses still counts as fighting for it.
	CityMargin: number,

	-- How far it goes, in studs: a chase of twenty to forty seconds.
	Nearest: number,
	Ideal: number,
	Furthest: number,
	-- How far a refuge and the way to it keep from other cities.
	Clear: number,
	Pace: number,
	Arrived: number,
	-- It gives a refuge up after this long without getting anywhere, or any nearer.
	StuckSeconds: number,
	StuckStuds: number,
	NoNearerSeconds: number,
	RunSeconds: number,

	-- What it heals up to. Every share of its health it is shot for meanwhile takes this many
	-- times as much off that, down to the least.
	Ceiling: number,
	CeilingLeast: number,
	ChasedCost: number,
	RestLeast: number,
	-- Losing this much of its health while it rests, it gets up again.
	RestDisturbed: number,
	-- Seconds after it ran at which it sets out again: not before the first, whatever happens
	-- by the second.
	BackFrom: number,
	BackBy: number,

	BackPace: number,
	-- How long it may take to get round to the other side.
	RoundSeconds: number,
	-- Shot at for this much on the way, it deals with whoever that is first.
	BackDisturbed: number,
	-- How far round from the way it came in last time, in degrees.
	OtherSide: number,

	-- One blow at whoever hurts it from close by, for no longer than this, and then not again
	-- for a while.
	BlowSeconds: number,
	BlowRest: number,
}

local USUAL: Rules = {
	Most = 2,
	Line = 0.45,
	Haste = 0.08,
	Wiser = 0.08,
	TooLate = 0.14,
	LeastLost = 0.05,
	WindowSeconds = 24,
	WindowLeast = 8,
	SampleSeconds = 2,
	LastSeconds = 150,
	AgainSeconds = 45,
	CityMargin = 130,

	Nearest = 800,
	Ideal = 1450,
	Furthest = 2700,
	Clear = 230,
	-- 53 studs a second. A buggy does 78 and a helicopter 96.
	Pace = 1.7,
	Arrived = 75,
	StuckSeconds = 8,
	StuckStuds = 45,
	NoNearerSeconds = 16,
	RunSeconds = 55,

	Ceiling = 0.75,
	CeilingLeast = 0.55,
	ChasedCost = 1,
	RestLeast = 8,
	RestDisturbed = 0.08,
	BackFrom = 42,
	BackBy = 58,

	BackPace = 1.5,
	RoundSeconds = 70,
	BackDisturbed = 0.06,
	OtherSide = 60,

	BlowSeconds = 2.2,
	BlowRest = 6,
}

-- What is different about each of them.
local MOODS: { [string]: { [string]: number } } = {
	-- Stubborn: it has to be hurt a good deal more, and takes its time afterwards.
	tecton = { Line = 0.37, Ceiling = 0.8, BackFrom = 48, BackBy = 60 },
	-- Proud: it cannot stand having run, and is back before it is really well.
	brontide = { Line = 0.45, Ceiling = 0.7, BackFrom = 36, BackBy = 46, BackPace = 1.7 },
	-- Sly: gone before it is in real trouble, and never through the same gate twice.
	maelgrim = { Line = 0.5, OtherSide = 100 },
	-- Leaps away, and so gets further.
	perigon = { Ideal = 1900, Furthest = 3000 },
}

-- For somebody who defends alone and is new to it, or has just lost: having to beat it three
-- times over is no first round. It runs once, and comes back not much better for it.
local GENTLE = { Most = 1, Ceiling = 0.6 }

function RetreatRules.For(kindId: string, isGentle: boolean?): Rules
	local rules = table.clone(USUAL) :: any
	for name, value in MOODS[kindId] or {} do
		rules[name] = value
	end
	if isGentle then
		for name, value in GENTLE do
			rules[name] = math.min(rules[name], value)
		end
	end
	return table.freeze(rules) :: Rules
end

-- Running or getting its breath back it is there for the taking, and hits on it pay what they
-- do on a kaiju that has yet to evolve.
function RetreatRules.IsPrey(stage: any): boolean
	return stage == RetreatRules.Stage.Running or stage == RetreatRules.Stage.Resting
end

return table.freeze(RetreatRules)
