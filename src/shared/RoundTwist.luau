--!strict

-- One thing that is different about this round, so that no two feel the same. Everybody is
-- told in the lobby, while they wait. A first round has none: there is enough to learn.
--
-- Which one it is, is an attribute that only the server writes. Whoever does something
-- another way because of it asks `Is`, or `Gives` for a power that all kaiju have.
-- Every number in here is provisional.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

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
}
export type Draw = {
	map: string,
	-- How many are playing, and how many of them have been to the end of a round before.
	players: number,
	veterans: number,
	last: string?,
	-- How often each has come up here.
	drawn: { [string]: number },
	-- One of this many, by chance.
	pick: (count: number) -> number,
}

local RoundTwist = {}

local IN_PLAY = "TwistInPlay"
-- For tests that count every blow, and for turning all of this off in a hurry.
RoundTwist.OffAttribute = "TwistsOff"

RoundTwist.Night = "night"
RoundTwist.Meteors = "meteors"
RoundTwist.Gold = "gold"
RoundTwist.Pack = "pack"
RoundTwist.Boom = "boom"
RoundTwist.HeadStart = "headstart"

local rgb = Color3.fromRGB
RoundTwist.Order = table.freeze({
	table.freeze({
		id = RoundTwist.Night,
		title = "NIGHT RAID",
		kaiju = "It is dark. Guns only see you from half as far.",
		commander = "It is dark. Your guns only see half as far. Look for the glow!",
		icon = "Eye",
		accent = rgb(150, 160, 255),
		-- It is always dark at the bottom of the sea, and the moon has no night.
		maps = table.freeze({ "island" }) :: { string },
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
	}),
	table.freeze({
		id = RoundTwist.Boom,
		title = "BOOM TOWN",
		kaiju = "Every building you flatten explodes!",
		commander = "Falling buildings explode. Hits on the kaiju pay double.",
		icon = "Fire",
		accent = rgb(255, 74, 52),
		gives = "siege_chain",
	}),
	table.freeze({
		id = RoundTwist.HeadStart,
		title = "HEAD START",
		kaiju = "You can evolve right away!",
		commander = "You start with 250 more points. The kaiju starts stronger too!",
		icon = "Evolve",
		accent = rgb(196, 120, 255),
	}),
}) :: { Twist }

-- NIGHT RAID: how far away a kaiju is seen, as a share of the usual.
RoundTwist.NightSight = 0.55
-- HEAD START: what each commander gets on top.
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
	-- What it does to a kaiju that is stood under it, and how near that is.
	kaijuRadius = 34,
	kaijuDamage = 90,
	points = 100,
	energy = 40,
	mostAtOnce = 7,
	-- How long one lies there glowing.
	restSeconds = 45,
})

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

-- What the next round gets. One of those that have come up least, so a few rounds in a
-- row show all of them, and never the one there has just been.
function RoundTwist.Draw(draw: Draw): Twist?
	-- Somebody who plays with friends who know the game can do with a surprise. A crowd of
	-- newcomers cannot.
	if draw.veterans <= 0 or draw.veterans * 2 < draw.players then
		return nil
	end
	local fresh = {} :: { Twist }
	local fewest = math.huge
	for _, twist in RoundTwist.Order do
		if twist.id == draw.last or not fits(twist, draw.map) then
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

-- What is different about this round, or the one about to start.
function RoundTwist.InPlay(): Twist?
	return RoundTwist.Get(ReplicatedStorage:GetAttribute(IN_PLAY))
end

-- Only the server says so.
function RoundTwist.SetInPlay(twist: Twist?)
	ReplicatedStorage:SetAttribute(IN_PLAY, if twist then twist.id else nil)
end

function RoundTwist.Observe(changed: () -> ()): RBXScriptConnection
	return ReplicatedStorage:GetAttributeChangedSignal(IN_PLAY):Connect(changed)
end

function RoundTwist.Is(id: string): boolean
	return ReplicatedStorage:GetAttribute(IN_PLAY) == id
end

-- So many times what the kaiju eats, and what a commander is paid.
function RoundTwist.EnergyTimes(): number
	return if RoundTwist.Is(RoundTwist.Gold) then 2 else 1
end

function RoundTwist.PointTimes(): number
	return if RoundTwist.Is(RoundTwist.Gold) then 2 else 1
end

-- Whether every kaiju has this power for now, evolved or not.
function RoundTwist.Gives(growth: string): boolean
	local twist = RoundTwist.InPlay()
	return twist ~= nil and twist.gives == growth
end

return table.freeze(RoundTwist)
