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
	-- Set if there was only ever one city.
	Only = "LastStandOnly",
	Front = "LastStandFront",
	-- Where a wave has just set out, and a red flare goes up.
	Flare = "LastStandFlare",
	-- On each of those vehicles: the server time at which it set out.
	SetOut = "LastStandSetOut",
})

-- The city before it is still falling, and its commanders are being asked where to next.
LastStandRules.AfterSeconds = 5.5
-- With one city from the start it begins when that city's shield is down instead, which has
-- news and an alarm of its own to be over first.
LastStandRules.AfterShieldSeconds = 7
-- And in Total Destruction, where there is no shield, once this little of the city is left.
LastStandRules.RuinLeft = 0.35
-- With less than this left there is no time for one, and the last minute has a word of its own.
LastStandRules.LeastLeft = 75

-- What is in it for the kaiju: how much a thing broken counts for its chain, and what is left
-- of the wait for its special, its power and its leap.
LastStandRules.ChainTimes = 2
LastStandRules.WaitTimes = 0.6

-- The computer's kaiju against its one commander: it turns on those who come to the rescue,
-- for so long from when the first is this near. That gives the commander time to breathe, so
-- it gets this share of its health back as they set out.
LastStandRules.LureSeconds = 10
LastStandRules.LureReach = 260
LastStandRules.RescueHeal = 0.15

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
-- The first wave has to be seen at once, so it sets out nearer than that wherever something
-- hides it, and otherwise from any road at that distance or little more.
LastStandRules.Near = table.freeze({ least = 150, most = 300 })
LastStandRules.FarthestRoad = 520
LastStandRules.Apart = 34

-- How many of that city's wrecked guns are put up again. With one city the fight goes on where
-- the guns are, and every one of them counts for far more.
LastStandRules.Guns = table.freeze({
	Alone = 99,
	People = 99,
	Crowd = 99,
	Computer = 99,
	Duel = 0,
	Rescue = 0,
}) :: { [string]: number }

-- The airbase of that city, unless it was the only one: how long its aircraft stay down, as a
-- share of what is usual, and how far beyond the last houses they go to meet the kaiju.
LastStandRules.AirTimes = 0.4
LastStandRules.AirReach = 700

-- Who is in it. A city the computer runs has no commander to make the most of it. One that is
-- defended by people gets less for nothing, and one with many of them least: they have units
-- and guns of their own. The last two are for rounds with one city and one commander: against
-- a person, and against the computer.
export type Kind = "Alone" | "People" | "Crowd" | "Computer" | "Duel" | "Rescue"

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
	Duel = table.freeze({
		table.freeze({ "Tank", "Gunship" }),
		table.freeze({ "Tank" }),
	}),
	Rescue = table.freeze({
		table.freeze({ "Tank", "Gunship" }),
		table.freeze({ "Tank" }),
	}),
}) :: { [string]: { { string } } }

-- What each side is told, under the title. Both have to be read in the middle of a fight.
LastStandRules.Title = "LAST STAND!"
LastStandRules.Say = table.freeze({
	Kaiju = "THEY SEND EVERYTHING AT YOU! SMASHING COUNTS DOUBLE",
	Commander = "THE LAST CITY! FREE UNITS COME OUT TO HELP YOU",
	-- For whoever has had only the one city all along.
	OnlyCity = "SAVE YOUR CITY! FREE UNITS ARE COMING TO THE RESCUE",
})
-- On the marker that shows the kaiju where the first of them is, until it is this near. After
-- that it can see for itself.
LastStandRules.Coming = "THEY ARE COMING"
LastStandRules.FrontNear = 240
-- Whoever comes in later than this is not told: it is no news any more. Long enough for a
-- commander who is still choosing a new city when it begins.
LastStandRules.NewsSeconds = 25

function LastStandRules.KindOf(isKaijuPlayed: boolean, commanders: number, cities: number): Kind
	if cities == 1 then
		return if isKaijuPlayed then "Duel" else "Rescue"
	elseif not isKaijuPlayed then
		return "Computer"
	end
	return if commanders == 0 then "Alone" elseif commanders <= 2 then "People" else "Crowd"
end

-- Whether this is the moment: there were others, and one is left. If there was only ever one,
-- it has to be `isOpen`: without its shield, or mostly in ruins.
function LastStandRules.IsDue(
	cities: number,
	standing: number,
	secondsLeft: number,
	isOpen: boolean
): boolean
	return standing == 1 and (cities >= 2 or isOpen) and secondsLeft >= LastStandRules.LeastLeft
end

-- How long it waits from that moment.
function LastStandRules.After(cities: number): number
	return if cities == 1 then LastStandRules.AfterShieldSeconds else LastStandRules.AfterSeconds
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

-- For the first wave: the nearest place that `isHidden`, on the city's side of the kaiju if
-- there is one. Nil if nothing hides anybody there.
function LastStandRules.SetOutNear(
	places: { Vector3 },
	kaiju: Vector3,
	city: Vector3,
	commanders: { Vector3 },
	taken: { Vector3 },
	isHidden: (place: Vector3) -> boolean
): Vector3?
	local FLAT = Vector3.new(1, 0, 1)
	local function isClear(place: Vector3, others: { Vector3 }, room: number): boolean
		for _, other in others do
			if ((place - other) * FLAT).Magnitude < room then
				return false
			end
		end
		return true
	end
	local ranked = {} :: { { place: Vector3, cost: number } }
	for _, place in places do
		local way = (place - kaiju) * FLAT
		local distance = way.Magnitude
		if distance >= LastStandRules.Near.least and distance <= LastStandRules.Near.most then
			local isBehind = way:Dot((city - kaiju) * FLAT) < 0
			table.insert(ranked, {
				place = place,
				cost = distance + if isBehind then LastStandRules.Near.most else 0,
			})
		end
	end
	table.sort(ranked, function(a, b)
		return a.cost < b.cost
	end)
	for _, one in ranked do
		if
			isClear(one.place, commanders, LastStandRules.ClearOfCommander)
			and isClear(one.place, taken, LastStandRules.Apart)
			-- Last, because it is the only one that costs anything to find out.
			and isHidden(one.place)
		then
			return one.place
		end
	end
	return nil
end

-- Whether one is going on. Both the server and every client can ask.
function LastStandRules.IsOn(): boolean
	return ReplicatedStorage:GetAttribute(LastStandRules.Attribute.At) ~= nil
end

function LastStandRules.IsAt(cityId: string): boolean
	return LastStandRules.IsOn()
		and ReplicatedStorage:GetAttribute(LastStandRules.Attribute.City) == cityId
end

function LastStandRules.IsOnlyCity(): boolean
	return ReplicatedStorage:GetAttribute(LastStandRules.Attribute.Only) == true
end

function LastStandRules.Chain(): number
	return if LastStandRules.IsOn() then LastStandRules.ChainTimes else 1
end

function LastStandRules.Wait(): number
	return if LastStandRules.IsOn() then LastStandRules.WaitTimes else 1
end

return table.freeze(LastStandRules)
