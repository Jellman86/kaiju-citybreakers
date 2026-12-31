--!strict

-- What is different about this round, so that no two feel the same. Everybody is told in the
-- lobby, while they wait. How many there are at once is up to the run (RunRules): none in a
-- first round, as there is enough to learn, then one, two, and in the last all that fit.
--
-- Which ones, is an attribute that only the server writes. Whoever does something another
-- way because of one asks `Is`, or `Gives` for a power that all kaiju have. Where two of
-- them pull at the same number, the sum is in here and nowhere else.
-- Every number in here is provisional.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- As in RunRules.
export type Kind = "WarmUp" | "One" | "Double" | "Big"
export type Twist = {
	id: string,
	title: string,
	-- What it means to each side, in one sentence.
	kaiju: string,
	commander: string,
	-- One of the pictures in Look.
	icon: string,
	accent: Color3,
	-- Only here. Without it, everywhere.
	maps: { string }?,
	-- A power of an evolved kaiju (KaijuGrowth) that comes with it, for nothing.
	gives: string?,
	-- It helps the kaiju more than it helps the commanders. Never two of those in a pair.
	helpsKaiju: boolean?,
	-- Never in a pair with this one, which would undo it.
	clash: string?,
}
export type Draw = {
	map: string,
	-- And it has to fit these as well, while it is open where the round will be.
	also: { string }?,
	kind: Kind,
	-- Those of the round there has just been.
	last: { string },
	-- How often each has come up here.
	drawn: { [string]: number },
	-- One of this many, by chance.
	pick: (count: number) -> number,
}

local RoundTwist = {}

-- The ids with commas between them, and the kind of round it is.
local IN_PLAY = "TwistInPlay"
local KIND = "TwistKind"
-- The one that the next SURPRISE ROUND has been promised to have.
local PROMISED = "TwistPromised"
-- For tests that count every blow, and for turning all of this off in a hurry.
RoundTwist.OffAttribute = "TwistsOff"

RoundTwist.Night = "night"
RoundTwist.Meteors = "meteors"
RoundTwist.Gold = "gold"
RoundTwist.Pack = "pack"
RoundTwist.Boom = "boom"
RoundTwist.HeadStart = "headstart"
RoundTwist.LowGravity = "lowgravity"
RoundTwist.MegaFling = "megafling"
RoundTwist.GiantCars = "giantcars"

local rgb = Color3.fromRGB
RoundTwist.Order = table.freeze({
	table.freeze({
		id = RoundTwist.Night,
		title = "NIGHT RAID",
		kaiju = "Guns see half as far until you hit a power station or core.",
		commander = "Guns see half as far until it hits your power station or core.",
		icon = "Eye",
		accent = rgb(150, 160, 255),
		-- It is always dark at the bottom of the sea, and the moon has no night.
		maps = table.freeze({ "island" }) :: { string },
		helpsKaiju = true,
	}),
	table.freeze({
		id = RoundTwist.Meteors,
		title = "METEOR SHOWER",
		kaiju = "Star rocks crash down. Stamp on one to eat its energy.",
		commander = "Star rocks crash down. Touch one for 100 points!",
		icon = "Meteor",
		accent = rgb(255, 122, 62),
		-- The sea would stop them.
		maps = table.freeze({ "island", "moon" }) :: { string },
	}),
	table.freeze({
		id = RoundTwist.Gold,
		title = "GOLD RUSH",
		kaiju = "Everything you eat gives double energy.",
		commander = "Everything pays you double points.",
		icon = "Money",
		accent = rgb(255, 196, 12),
	}),
	table.freeze({
		id = RoundTwist.Pack,
		title = "PACK ATTACK",
		kaiju = "Every pack you call is twice as big.",
		commander = "Packs are twice as big, and pay double.",
		icon = "Pack",
		accent = rgb(140, 214, 74),
		gives = "jug_pack",
		helpsKaiju = true,
	}),
	table.freeze({
		id = RoundTwist.Boom,
		title = "BOOM TOWN",
		kaiju = "Every building you flatten explodes!",
		commander = "Falling buildings explode. Hits on the kaiju pay double.",
		icon = "Fire",
		accent = rgb(255, 74, 52),
		gives = "siege_chain",
		helpsKaiju = true,
	}),
	table.freeze({
		id = RoundTwist.HeadStart,
		title = "HEAD START",
		kaiju = "You can evolve right away!",
		commander = "You start with 250 more points. The kaiju starts stronger too!",
		icon = "Evolve",
		accent = rgb(196, 120, 255),
		helpsKaiju = true,
	}),
	table.freeze({
		id = RoundTwist.LowGravity,
		title = "LOW GRAVITY",
		kaiju = "You weigh almost nothing. Jump right over the houses!",
		commander = "You weigh almost nothing. Jump up onto the roofs!",
		icon = "Jump",
		accent = rgb(110, 220, 230),
		-- The moon is like that anyway, and in the sea everybody floats already.
		maps = table.freeze({ "island" }) :: { string },
		clash = RoundTwist.MegaFling,
	}),
	table.freeze({
		id = RoundTwist.MegaFling,
		title = "MEGA FLING",
		kaiju = "Commanders you knock out fly twice as far!",
		commander = "Knocked out? You fly twice as far. 1 point for each metre!",
		icon = "Throw",
		accent = rgb(255, 130, 190),
		-- On the moon a body flies out of sight without any help.
		maps = table.freeze({ "island", "deep" }) :: { string },
		clash = RoundTwist.LowGravity,
	}),
	table.freeze({
		id = RoundTwist.GiantCars,
		title = "GIANT CARS",
		kaiju = "Every car you pick up turns giant. Throw it at them!",
		commander = "The cars it throws are giant. Do not stand still!",
		icon = "Car",
		accent = rgb(255, 170, 60),
		helpsKaiju = true,
	}),
}) :: { Twist }

-- NIGHT RAID: how far away a kaiju is seen, as a share of the usual (Sight).
RoundTwist.NightSight = 0.55
-- Guns too, but only until the kaiju lights itself up at a power station or core.
RoundTwist.NightGunSight = 0.5
RoundTwist.GunKeepsSeconds = 6
RoundTwist.GunHitSeconds = 5
-- HEAD START: what each commander gets on top (ExtraPoints).
RoundTwist.StartPoints = 250
-- METEOR SHOWER. Studs from whoever a rock is meant for, and how far it stays from a core
-- or a power station, which are for the kaiju to break and nothing else.
RoundTwist.Rock = table.freeze({
	firstSeconds = 20,
	everySeconds = 15,
	fallSeconds = 3.4,
	nearest = 90,
	furthest = 240,
	clearOfCore = 170,
	-- How far from the glass of a dome, and how wide the ring around it is where they land.
	clearOfDome = 20,
	domeRing = 70,
	-- What it does to a kaiju that is stood under it, and how near that is.
	kaijuRadius = 34,
	kaijuDamage = 90,
	points = 100,
	energy = 40,
	mostAtOnce = 7,
	-- How long one lies there glowing.
	restSeconds = 45,
})
-- LOW GRAVITY pulls as hard as the moon does (MoonRules.Gravity).
RoundTwist.LightGravity = 65
-- MEGA FLING: so many times as fast is this much squared as far. What a flight pays, by the
-- metre and at the most.
RoundTwist.FlingSpeed = 1.45
RoundTwist.FlightPoints = 1
RoundTwist.FlightPointsMost = 250
-- GIANT CARS: how much bigger one is drawn, and what it does as so many times the usual.
RoundTwist.GiantCar = table.freeze({ size = 2.4, splash = 2, damage = 1.4, structures = 6 })
-- And the computer waits this much of its usual time between two cars, or a commander would
-- hardly notice what kind of round it is.
RoundTwist.GiantCarWait = 0.4
-- THE BIG ONE. Most of the surprises suit the kaiju: it starts evolved, with a double pack
-- and buildings that explode. So commanders start with more, see further in the dark than on
-- an ordinary night, and have a little less kaiju to bring down.
RoundTwist.BigOne = table.freeze({
	startPoints = 500,
	nightSight = 0.75,
	gunSight = 0.75,
	kaijuHealth = 0.95,
	-- So that an iPad keeps up: young out at once, and fewer rocks, further apart.
	mostYoung = 14,
	rocksAtOnce = 4,
	rockSeconds = 24,
})
-- Buildings that may go off in one second: any number with one surprise, then fewer.
RoundTwist.BlastsASecond = table.freeze({ Double = 5, Big = 3 }) :: { [string]: number }

function RoundTwist.Get(id: any): Twist?
	for _, twist in RoundTwist.Order do
		if twist.id == id then
			return twist
		end
	end
	return nil
end

local function fits(twist: Twist, map: string): boolean
	return twist.maps == nil or table.find(twist.maps, map) ~= nil
end

function RoundTwist.FitsAll(twist: Twist, maps: { string }): boolean
	for _, map in maps do
		if not fits(twist, map) then
			return false
		end
	end
	return true
end

-- Whether these two can be the pair of a DOUBLE TWIST.
function RoundTwist.GoTogether(a: Twist, b: Twist): boolean
	return a.id ~= b.id
		and a.clash ~= b.id
		and b.clash ~= a.id
		and not (a.helpsKaiju == true and b.helpsKaiju == true)
end

function RoundTwist.AllOn(map: string): { Twist }
	local all = {} :: { Twist }
	for _, twist in RoundTwist.Order do
		if fits(twist, map) then
			table.insert(all, twist)
		end
	end
	return all
end

-- One of those that have come up least, out of whichever pass.
local function leastDrawn(draw: Draw, passes: (Twist) -> boolean): Twist?
	local fresh = {} :: { Twist }
	local fewest = math.huge
	for _, twist in RoundTwist.AllOn(draw.map) do
		if not passes(twist) or (draw.also and not RoundTwist.FitsAll(twist, draw.also)) then
			continue
		end
		local times = draw.drawn[twist.id] or 0
		if times < fewest then
			fewest = times
			table.clear(fresh)
		end
		if times == fewest then
			table.insert(fresh, twist)
		end
	end
	return if #fresh > 0 then fresh[draw.pick(#fresh)] else nil
end

-- What the next round gets. A few rounds in a row show all of them, and never one of those
-- there have just been, unless nothing else would do.
function RoundTwist.Draw(draw: Draw): { Twist }
	if draw.kind == "WarmUp" then
		return {}
	elseif draw.kind == "Big" then
		return RoundTwist.AllOn(draw.map)
	end
	local function isNew(twist: Twist): boolean
		return table.find(draw.last, twist.id) == nil
	end
	local first = leastDrawn(draw, isNew)
	if not first then
		return {}
	elseif draw.kind == "One" then
		return { first }
	end
	local second = leastDrawn(draw, function(twist)
		return isNew(twist) and RoundTwist.GoTogether(first, twist)
	end) or leastDrawn(draw, function(twist)
		return RoundTwist.GoTogether(first, twist)
	end)
	return if second then { first, second } else { first }
end

-- Asked many times a second, and it hardly ever changes.
local readFrom: any = nil
local inPlay = {} :: { Twist }

-- What is different about this round, or the one about to start.
function RoundTwist.InPlay(): { Twist }
	local list = ReplicatedStorage:GetAttribute(IN_PLAY)
	if list ~= readFrom then
		readFrom = list
		inPlay = {}
		for _, id in if type(list) == "string" then string.split(list, ",") else {} do
			local twist = RoundTwist.Get(id)
			if twist then
				table.insert(inPlay, twist)
			end
		end
	end
	return inPlay
end

function RoundTwist.Kind(): Kind
	return ReplicatedStorage:GetAttribute(KIND) or "WarmUp"
end

-- Only the server says so.
function RoundTwist.SetInPlay(twists: { Twist }, kind: Kind)
	local ids = {} :: { string }
	for _, twist in twists do
		table.insert(ids, twist.id)
	end
	ReplicatedStorage:SetAttribute(KIND, if kind == "WarmUp" then nil else kind)
	ReplicatedStorage:SetAttribute(IN_PLAY, if #ids > 0 then table.concat(ids, ",") else nil)
end

-- Only the server promises, and Draw keeps it (TwistService).
function RoundTwist.Promise(twist: Twist?)
	local id = if twist then twist.id else nil
	if ReplicatedStorage:GetAttribute(PROMISED) ~= id then
		ReplicatedStorage:SetAttribute(PROMISED, id)
	end
end

function RoundTwist.Promised(): Twist?
	return RoundTwist.Get(ReplicatedStorage:GetAttribute(PROMISED))
end

function RoundTwist.Is(id: string): boolean
	for _, twist in RoundTwist.InPlay() do
		if twist.id == id then
			return true
		end
	end
	return false
end

local function isBig(): boolean
	return RoundTwist.Kind() == "Big"
end

-- So many times what the kaiju eats, and what a commander is paid.
function RoundTwist.EnergyTimes(): number
	return if RoundTwist.Is(RoundTwist.Gold) then 2 else 1
end

function RoundTwist.PointTimes(): number
	return if RoundTwist.Is(RoundTwist.Gold) then 2 else 1
end

-- Something that pays double by itself. Everything is paid through PointTimes too, and
-- together they come to three times as much and not to four.
local function doubled(id: string): number
	return if not RoundTwist.Is(id) then 1 elseif RoundTwist.Is(RoundTwist.Gold) then 1.5 else 2
end

function RoundTwist.HitTimes(): number
	return doubled(RoundTwist.Boom)
end

function RoundTwist.PackPointTimes(): number
	return doubled(RoundTwist.Pack)
end

-- And by a gun, which cannot go and look for it.
function RoundTwist.GunSight(): number
	if not RoundTwist.Is(RoundTwist.Night) then
		return 1
	end
	return if isBig() then RoundTwist.BigOne.gunSight else RoundTwist.NightGunSight
end

-- HEAD START: what each commander gets on top.
function RoundTwist.ExtraPoints(): number
	return if isBig() then RoundTwist.BigOne.startPoints else RoundTwist.StartPoints
end

-- How far away a kaiju is seen, as a share of the usual.
function RoundTwist.Sight(): number
	if not RoundTwist.Is(RoundTwist.Night) then
		return 1
	end
	return if isBig() then RoundTwist.BigOne.nightSight else RoundTwist.NightSight
end

-- Whether a gun makes out the kaiju at this distance. In the dark only from less far, but one
-- that was hit a moment ago, or had it in its sights, does not lose it for that. And while
-- the kaiju is at a power station or a core (`isLit`), all the guns of that city see it.
function RoundTwist.GunSees(
	distance: number,
	range: number,
	sinceSeen: number,
	sinceHit: number,
	isLit: () -> boolean
): boolean
	return distance <= range * RoundTwist.GunSight()
		or sinceSeen < RoundTwist.GunKeepsSeconds
		or sinceHit < RoundTwist.GunHitSeconds
		or isLit()
end

function RoundTwist.KaijuHealth(): number
	return if isBig() then RoundTwist.BigOne.kaijuHealth else 1
end

-- How hard the ground pulls, on a map where it usually pulls this hard.
function RoundTwist.Gravity(usual: number): number
	return if RoundTwist.Is(RoundTwist.LowGravity)
		then math.min(usual, RoundTwist.LightGravity)
		else usual
end

-- How much faster a knocked-out body is sent off. With nothing pulling it down it goes
-- three times as far already.
function RoundTwist.FlingTimes(): number
	return if RoundTwist.Is(RoundTwist.MegaFling) and not RoundTwist.Is(RoundTwist.LowGravity)
		then RoundTwist.FlingSpeed
		else 1
end

-- What a flight of so many metres pays whoever made it.
function RoundTwist.FlightPay(metres: number): number
	return if RoundTwist.Is(RoundTwist.MegaFling)
		then math.min(math.floor(metres) * RoundTwist.FlightPoints, RoundTwist.FlightPointsMost)
		else 0
end

-- How many young may be about at once.
function RoundTwist.MostYoung(): number
	return if isBig() then RoundTwist.BigOne.mostYoung else math.huge
end

-- Seconds between two rocks, and how many may lie about.
function RoundTwist.RockPace(): (number, number)
	if isBig() then
		return RoundTwist.BigOne.rockSeconds, RoundTwist.BigOne.rocksAtOnce
	end
	return RoundTwist.Rock.everySeconds, RoundTwist.Rock.mostAtOnce
end

-- How many buildings may go off in one second.
function RoundTwist.MostBlasts(): number
	return RoundTwist.BlastsASecond[RoundTwist.Kind()] or math.huge
end

-- Whether every kaiju has this power for now, evolved or not.
function RoundTwist.Gives(growth: string): boolean
	for _, twist in RoundTwist.InPlay() do
		if twist.gives == growth then
			return true
		end
	end
	return false
end

return table.freeze(RoundTwist)
