--!strict

-- The last act of a round. Once every city but one has fallen, the island throws all it has
-- left at the kaiju: the last city's wrecked guns are up again, free units come out to meet it
-- in waves, and its aircraft hardly touch the ground. The kaiju gets something for it: what it
-- breaks counts double for its chain, and its big attacks come back much sooner. The same for
-- people and for the computer on either side. Plain numbers and sums; LastStandService does
-- the work and LastStandController says so. All numbers are provisional (docs/DECISIONS.md).
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LastStandRules = {}

-- On ReplicatedStorage, for as long as it lasts: the server time at which it began, the city
-- it is about, and where the nearest of those who are coming are now.
LastStandRules.Attribute = table.freeze({
	At = "LastStandAt",
	City = "LastStandCity",
	Front = "LastStandFront",
})

-- The city before it is still falling, and its commanders are being asked where to next.
LastStandRules.AfterSeconds = 5.5
-- With less than this left there is no time for one, and the last minute has a word of its own.
LastStandRules.LeastLeft = 75

-- What is in it for the kaiju: how much a thing broken counts for its chain, and what is left
-- of the wait for its special, its power and its leap.
LastStandRules.ChainTimes = 2
LastStandRules.WaitTimes = 0.6

-- Between two waves. The first sets out as the words come up.
LastStandRules.WaveSeconds = 10
-- One after another, so that nobody comes up inside anybody else.
LastStandRules.UnitSeconds = 0.8
-- With this many units alive none are added. A round with four commanders has always been
-- allowed 28, so an iPad has seen more than this.
LastStandRules.MostAlive = 18
-- They look for the kaiju for this long, and then stay by their city like the rest.
LastStandRules.MarchSeconds = 80
-- And hear again where it is this often.
LastStandRules.TellSeconds = 5
-- Out of sight of the kaiju and of any commander when they set out.
LastStandRules.ClearOfKaiju = 330
LastStandRules.ClearOfCommander = 170
LastStandRules.Apart = 34

-- The airbase of that city: how long its aircraft stay down, as a share of what is usual, and
-- how far beyond the last houses they go to meet the kaiju.
LastStandRules.AirTimes = 0.4
LastStandRules.AirReach = 700

-- Who is in it. A city the computer runs has no commander to make the most of it. One that is
-- defended by people gets less for nothing, and one with many of them least: they have units
-- and guns of their own.
export type Kind = "Alone" | "People" | "Crowd" | "Computer"

LastStandRules.Waves = table.freeze({
	Alone = table.freeze({
		table.freeze({ "Tank", "Gunship", "Tank" }),
		table.freeze({ "Gunship", "Tank", "Gunship" }),
		table.freeze({ "SiegeTank", "Tank", "Gunship" }),
	}),
	People = table.freeze({
		table.freeze({ "Tank", "Gunship" }),
		table.freeze({ "Tank", "Tank" }),
		table.freeze({ "Gunship", "Tank" }),
	}),
	Crowd = table.freeze({
		table.freeze({ "Tank" }),
		table.freeze({ "Gunship" }),
	}),
	Computer = table.freeze({
		table.freeze({ "Tank", "Gunship" }),
		table.freeze({ "Tank", "Gunship" }),
	}),
}) :: { [string]: { { string } } }

-- What each side is told, under the title. Both have to be read in the middle of a fight.
LastStandRules.Title = "LAST STAND!"
LastStandRules.Say = table.freeze({
	Kaiju = "THEY SEND EVERYTHING AT YOU! SMASHING COUNTS DOUBLE",
	Commander = "THE LAST CITY! FREE UNITS COME OUT TO HELP YOU",
})
-- On the marker that shows the kaiju where the first of them is, until it is this near. After
-- that it can see for itself.
LastStandRules.Coming = "THEY ARE COMING"
LastStandRules.FrontNear = 240
-- Whoever comes in later than this is not told: it is no news any more. Long enough for a
-- commander who is still choosing a new city when it begins.
LastStandRules.NewsSeconds = 25

function LastStandRules.KindOf(isKaijuPlayed: boolean, commanders: number): Kind
	if not isKaijuPlayed then
		return "Computer"
	end
	return if commanders == 0 then "Alone" elseif commanders <= 2 then "People" else "Crowd"
end

-- Whether this is the moment: there were others, and one is left.
function LastStandRules.IsDue(cities: number, standing: number, secondsLeft: number): boolean
	return cities >= 2 and standing == 1 and secondsLeft >= LastStandRules.LeastLeft
end

-- How many waves should have set out by now, `since` seconds after it began.
function LastStandRules.WavesBy(kind: Kind, since: number): number
	if since < 0 then
		return 0
	end
	return math.min(#LastStandRules.Waves[kind], 1 + since // LastStandRules.WaveSeconds)
end

-- Out of so many places, the one that is nearest to the kaiju without anybody seeing them set
-- out from it. Nil if there is none, and then they come out of the factory gate.
function LastStandRules.SetOut(
	places: { Vector3 },
	kaiju: Vector3,
	commanders: { Vector3 },
	taken: { Vector3 }
): Vector3?
	local function away(a: Vector3, b: Vector3): number
		return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
	end
	local function isClear(place: Vector3, others: { Vector3 }, room: number): boolean
		for _, other in others do
			if away(place, other) < room then
				return false
			end
		end
		return true
	end
	local best: Vector3?, nearest = nil, math.huge
	for _, place in places do
		local distance = away(place, kaiju)
		if
			distance < nearest
			and distance >= LastStandRules.ClearOfKaiju
			and isClear(place, commanders, LastStandRules.ClearOfCommander)
			and isClear(place, taken, LastStandRules.Apart)
		then
			best, nearest = place, distance
		end
	end
	return best
end

-- Whether one is going on. Both the server and every client can ask.
function LastStandRules.IsOn(): boolean
	return ReplicatedStorage:GetAttribute(LastStandRules.Attribute.At) ~= nil
end

function LastStandRules.IsAt(cityId: string): boolean
	return LastStandRules.IsOn()
		and ReplicatedStorage:GetAttribute(LastStandRules.Attribute.City) == cityId
end

function LastStandRules.Chain(): number
	return if LastStandRules.IsOn() then LastStandRules.ChainTimes else 1
end

function LastStandRules.Wait(): number
	return if LastStandRules.IsOn() then LastStandRules.WaitTimes else 1
end

return table.freeze(LastStandRules)
