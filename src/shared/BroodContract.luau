--!strict

-- The small creatures a kaiju calls up with the energy it has eaten. They keep
-- commanders busy and bring back more energy when they break something. Each
-- kaiju has two kinds of its own, and each kind asks for a different answer. As the
-- kaiju evolves, its young come up fully grown instead: a new body and one trick more.
--
-- The numbers are set so that one commander with the first weapon, missing four
-- shots in ten, clears a pack in 8 to 18 seconds and loses less than half of a
-- gun to it (tests/lune/brood_balance.luau plays that out). They are provisional
-- until people have tried them.
local BroodContract = {}

-- Dart: a razorwing, which flies as aircraft do (RazorFlight). Still: an egg.
export type Move = "Walk" | "Roll" | "Fly" | "Dart" | "Still"
-- What a grown one can do besides bite:
-- Arc: the bite jumps on to the next gun or vehicle.
-- Toss: its bolt sends a commander flying.
-- Stamp: now and then it hurts everything round it.
-- Split: shot to pieces, the pieces come on.
-- Grip: what it has hold of cannot move or fire.
-- Ink: guns near the place it hits cannot see.
-- Blink: it is suddenly beside whatever it is after.
-- Gaze: what it stares at stops.
export type Trick = "Arc" | "Toss" | "Stamp" | "Split" | "Grip" | "Ink" | "Blink" | "Gaze"
export type Bite = {
	turret: number,
	unit: number,
	human: number,
	structure: number,
	core: number,
	-- What those that fly do to a gunship, if that is not what they do to any vehicle.
	gunship: number?,
}
export type Mob = {
	id: string,
	name: string,
	move: Move,
	-- How many of them are in one call.
	count: number,
	health: number,
	speed: number,
	size: Vector3,
	bodyHeight: number,
	reach: number,
	biteSeconds: number,
	bite: Bite,
	-- How much further away than it is each kind of prey seems. Lower is keener.
	taste: { [string]: number },
	points: number,
	-- Every few bites on a gun shut it down for this long.
	stunSeconds: number?,
	-- Goes off when it arrives, hurting everything this near.
	blastRadius: number?,
	-- Studs above the ground, or above whatever it is after.
	hover: number?,
	-- Set on the grown kinds: which young one it was, and what it has learned.
	elderOf: string?,
	trick: Trick?,
	-- The kind that comes out of it when it is shot, three at a time.
	pieces: string?,
	-- How much bigger it is for each evolution, if that is not what it is for the others.
	grows: number?,
}

BroodContract.Tag = "KaijuHatchling"
BroodContract.FolderName = "Hatchlings"
BroodContract.IdPrefix = "hatchling_"
BroodContract.MobAttribute = "HatchlingMob"
BroodContract.StateAttribute = "HatchlingState"
BroodContract.BiteAttribute = "HatchlingBites"
-- How many times its parent had evolved when it hatched. It is bigger for each.
BroodContract.GrowthAttribute = "HatchlingGrowth"
BroodContract.SizePerGrowth = 0.2
-- What a flier's bolt is aimed at, set just before the bite that fires it.
BroodContract.ZapAttribute = "HatchlingZapAt"
-- Where a grown one's trick has just worked. It is never the same twice running.
BroodContract.TrickAttribute = "HatchlingTrickAt"
-- Where the server leaves one small body per kind for clients to copy.
BroodContract.BodiesName = "HatchlingBodies"
-- On each limb of such a body: the joint it swings about, how, and when in the stride.
BroodContract.LimbAttribute = table.freeze({ Hip = "Hip", Move = "Move", Phase = "Phase" })

-- What the kaiju has told its young to go for. `Guns` is what they do of their own accord:
-- whatever is nearest that can shoot. The other two leave guns alone unless one hurts them.
export type Order = "Guns" | "Commanders" | "City"
BroodContract.Order = table.freeze({
	Guns = "Guns" :: Order,
	Commanders = "Commanders" :: Order,
	City = "City" :: Order,
})
-- On whoever plays the kaiju.
BroodContract.OrderAttribute = "BroodOrder"
-- How much nearer something seems to a pack that has been sent after it.
local SENT = 0.02
-- A pack hunting commanders finds them this far off.
BroodContract.HuntRange = 2600

BroodContract.PlayerAttribute = table.freeze({
	-- Energy that can still be spent. Evolutions count everything ever eaten, so
	-- calling hatchlings never puts one off.
	Energy = "BroodEnergy",
	Alive = "BroodAlive",
	-- Whether it has a giant, which is not one of those.
	Alpha = "BroodAlpha",
})

BroodContract.Cost = 90
BroodContract.PerCall = 6
BroodContract.MaximumAlive = 12
-- For a kaiju that has become a Pack Leader (KaijuGrowth.Leader): so many times as many
-- come, and no more than this are about at once.
BroodContract.LeaderTimes = 2
BroodContract.LeaderMost = 18
BroodContract.CooldownSeconds = 16
BroodContract.MaximumEnergy = 360
BroodContract.SightRange = 420
BroodContract.LifetimeSeconds = 130
BroodContract.StunEveryBites = 4
-- For how long a pack is after whoever hurt its parent, and how much nearer they
-- seem to it.
BroodContract.RevengeSeconds = 9
BroodContract.RevengePull = 0.32
-- Those that fly go for gunships before anything else, and faster than they fly about:
-- as fast as one with only its crew aboard. A commander at the stick can outrun them.
BroodContract.ChaseTimes = 1.5

-- The numbers behind the tricks.
BroodContract.Trick = table.freeze({
	ArcReach = 48,
	ArcShare = 0.5,
	-- For each commander, however many are after them.
	TossEverySeconds = 9,
	StampEveryBites = 3,
	StampReach = 20,
	StampShare = 0.6,
	SplitCount = 3,
	GripEveryBites = 3,
	GripSeconds = 1.8,
	InkEveryBites = 2,
	InkReach = 24,
	InkSeconds = 2.4,
	BlinkEverySeconds = 6,
	-- It has to be this far off to bother, and no further than this.
	BlinkFrom = 34,
	BlinkReach = 130,
	-- Where it turns up, short of what it is after.
	BlinkShort = 13,
	GazeEveryBites = 3,
	GazeSeconds = 2.8,
	-- However many of them are at it, a gun or a tank gets this long to itself between
	-- one stun and the next. Without it two Inkrays could hold one still for good.
	StunRestSeconds = 2.5,
})

-- Brontide's: quick and brittle. They switch guns off, so somebody has to come.
local ZAPLING: Mob = table.freeze({
	id = "Zapling",
	name = "Zapling",
	move = "Walk" :: Move,
	count = 4,
	health = 20,
	speed = 40,
	size = Vector3.new(5, 6, 7),
	bodyHeight = 7,
	reach = 8,
	biteSeconds = 0.75,
	bite = table.freeze({ turret = 4, unit = 4, human = 2.1, structure = 0.4, core = 0.4 }),
	taste = table.freeze({ Turret = 0.6, Human = 0.9, Unit = 1, Core = 1.6 }),
	points = 10,
	stunSeconds = 1.4,
})
-- The answer to a gunship, and to a commander who has made a roof their home.
local STORMWING: Mob = table.freeze({
	id = "Stormwing",
	name = "Stormwing",
	move = "Fly" :: Move,
	count = 2,
	health = 23,
	speed = 36,
	size = Vector3.new(9, 7, 8),
	bodyHeight = 9,
	reach = 46,
	biteSeconds = 1.5,
	bite = table.freeze({
		turret = 4.5,
		unit = 6.5,
		gunship = 8.5,
		human = 3.8,
		structure = 0.5,
		core = 0.5,
	}),
	taste = table.freeze({ Gunship = 0.2, Human = 0.5, Unit = 0.8, Turret = 1.2, Core = 2 }),
	points = 18,
	hover = 15,
})
-- Tecton's: slow and stubborn. They walk past a commander to get at the city.
local CRAGLING: Mob = table.freeze({
	id = "Cragling",
	name = "Cragling",
	move = "Walk" :: Move,
	count = 3,
	health = 36,
	speed = 25,
	size = Vector3.new(7, 8, 9),
	bodyHeight = 9.5,
	reach = 9,
	biteSeconds = 1.3,
	bite = table.freeze({ turret = 7.5, unit = 9, human = 6, structure = 1.1, core = 1.1 }),
	taste = table.freeze({ Core = 0.8, Turret = 0.9, Unit = 0.9, Human = 1.2 }),
	points = 16,
})
-- Rolls at a gun or a tank and goes off. Shoot it on the way in.
local RUMBLER: Mob = table.freeze({
	id = "Rumbler",
	name = "Rumbler",
	move = "Roll" :: Move,
	count = 3,
	health = 16,
	speed = 44,
	size = Vector3.new(6.5, 6.5, 6.5),
	bodyHeight = 6.5,
	reach = 5,
	biteSeconds = 1,
	bite = table.freeze({ turret = 42, unit = 40, human = 20, structure = 4, core = 3 }),
	taste = table.freeze({ Unit = 0.5, Turret = 0.6, Human = 1.4, Core = 1.8 }),
	points = 12,
	blastRadius = 14,
})

-- Maelgrim's: a pair that snaps at anything with legs or tracks, and a pair that
-- glides over the walls the first two have to go round. The gliders are the
-- quickest things out there and fall to a few shots.
local SNAPLING: Mob = table.freeze({
	id = "Snapling",
	name = "Snapling",
	move = "Walk" :: Move,
	count = 3,
	health = 25,
	speed = 34,
	size = Vector3.new(6, 7, 8),
	bodyHeight = 8.5,
	reach = 8,
	biteSeconds = 0.95,
	bite = table.freeze({ turret = 5, unit = 7.5, human = 4.2, structure = 0.7, core = 0.7 }),
	taste = table.freeze({ Unit = 0.6, Turret = 0.8, Human = 0.9, Core = 1.4 }),
	points = 13,
})
local RAYLING: Mob = table.freeze({
	id = "Rayling",
	name = "Rayling",
	move = "Fly" :: Move,
	count = 3,
	health = 15,
	speed = 46,
	size = Vector3.new(9, 5, 8),
	bodyHeight = 6,
	reach = 34,
	biteSeconds = 1.6,
	bite = table.freeze({
		turret = 4.4,
		unit = 5,
		gunship = 8.5,
		human = 3.6,
		structure = 0.4,
		core = 0.4,
	}),
	taste = table.freeze({ Gunship = 0.2, Turret = 0.6, Human = 0.8, Unit = 0.9, Core = 1.8 }),
	points = 12,
	hover = 11,
})

-- Perigon's: thin grey things that would rather have you than your guns, and an eye on
-- a stalk of nothing that drifts over the rooftops looking in.
local GREYLING: Mob = table.freeze({
	id = "Greyling",
	name = "Greyling",
	move = "Walk" :: Move,
	count = 4,
	health = 20,
	speed = 37,
	size = Vector3.new(6, 9, 6),
	bodyHeight = 10.5,
	reach = 8,
	biteSeconds = 1,
	bite = table.freeze({ turret = 5, unit = 4.5, human = 2.8, structure = 0.4, core = 0.4 }),
	taste = table.freeze({ Human = 0.6, Turret = 0.7, Unit = 1, Core = 1.6 }),
	points = 10,
})
local GLOAMLING: Mob = table.freeze({
	id = "Gloamling",
	name = "Gloamling",
	move = "Fly" :: Move,
	count = 2,
	health = 22,
	speed = 32,
	size = Vector3.new(7, 8, 7),
	bodyHeight = 9,
	reach = 42,
	biteSeconds = 1.6,
	bite = table.freeze({
		turret = 5,
		unit = 6.5,
		gunship = 8.5,
		human = 4.4,
		structure = 0.5,
		core = 0.5,
	}),
	taste = table.freeze({ Gunship = 0.2, Turret = 0.6, Unit = 0.7, Human = 0.9, Core = 1.9 }),
	points = 18,
	hover = 13,
})

-- What a young one grows into: a little bigger and tougher, worth a little more.
local function grown(young: Mob, id: string, name: string, trick: Trick, changes: any?): Mob
	local mob = table.clone(young) :: any
	mob.id, mob.name, mob.elderOf, mob.trick = id, name, young.id, trick
	mob.health = math.round(young.health * 1.2)
	mob.size = young.size * 1.12
	mob.bodyHeight = young.bodyHeight * 1.12
	mob.points = math.round(young.points * 1.5)
	for key, value in changes or {} do
		mob[key] = value
	end
	return table.freeze(mob) :: Mob
end

local ARCFANG = grown(ZAPLING, "Arcfang", "Arcfang", "Arc")
local GALEWING = grown(STORMWING, "Galewing", "Galewing", "Toss")
local STAMPBACK = grown(CRAGLING, "Stampback", "Stampback", "Stamp")
local SPLITSTONE = grown(RUMBLER, "Splitstone", "Splitstone", "Split", { pieces = "Pebblet" })
local GRIPCLAW = grown(SNAPLING, "Gripclaw", "Gripclaw", "Grip")
local INKRAY = grown(RAYLING, "Inkray", "Inkray", "Ink")
local LONGFINGER = grown(GREYLING, "Longfinger", "Longfinger", "Blink")
local NIGHTGAZE = grown(GLOAMLING, "Nightgaze", "Nightgaze", "Gaze")
-- What is left of a Splitstone. One shot each, but there are three of them.
local PEBBLET: Mob = table.freeze({
	id = "Pebblet",
	name = "Pebblet",
	move = "Roll" :: Move,
	count = 0,
	health = 6,
	speed = 38,
	size = Vector3.one * 3.4,
	bodyHeight = 3.4,
	reach = 4,
	biteSeconds = 1,
	bite = table.freeze({ turret = 14, unit = 12, human = 8, structure = 1, core = 1 }),
	taste = table.freeze({ Unit = 0.5, Turret = 0.6, Human = 1.1, Core = 1.8 }),
	points = 3,
	blastRadius = 8,
})

-- What comes out of a sky nest (NestContract), whichever kaiju woke it. Each bite is one of
-- the few bolts it spits as it goes by.
local RAZORWING: Mob = table.freeze({
	id = "Razorwing",
	name = "Razorwing",
	move = "Dart" :: Move,
	count = 0,
	health = 34,
	speed = 138,
	size = Vector3.new(15, 7, 17),
	bodyHeight = 7,
	reach = 88,
	biteSeconds = 0.3,
	bite = table.freeze({
		turret = 3,
		unit = 4,
		gunship = 9,
		human = 3.6,
		structure = 0,
		core = 0,
	}),
	taste = table.freeze({}),
	points = 30,
	grows = 0.07,
})
-- One of the three in the nest. It does nothing but lie there.
local SKY_EGG: Mob = table.freeze({
	id = "SkyEgg",
	name = "Sky egg",
	move = "Still" :: Move,
	count = 0,
	health = 110,
	speed = 0,
	size = Vector3.new(7, 8.8, 7),
	bodyHeight = 8.8,
	reach = 0,
	biteSeconds = 1,
	bite = table.freeze({ turret = 0, unit = 0, human = 0, structure = 0, core = 0 }),
	taste = table.freeze({}),
	points = 35,
	grows = 0,
})
BroodContract.Razorwing = RAZORWING
BroodContract.SkyEgg = SKY_EGG

BroodContract.Mobs = table.freeze({
	ZAPLING,
	STORMWING,
	CRAGLING,
	RUMBLER,
	SNAPLING,
	RAYLING,
	ARCFANG,
	GALEWING,
	STAMPBACK,
	SPLITSTONE,
	GRIPCLAW,
	INKRAY,
	GREYLING,
	GLOAMLING,
	LONGFINGER,
	NIGHTGAZE,
	PEBBLET,
	RAZORWING,
	SKY_EGG,
}) :: { Mob }

-- The two kinds each kaiju has, young and grown.
type Kinds = { { young: Mob, grown: Mob } }
local PACKS: { [string]: Kinds } = table.freeze({
	brontide = {
		{ young = ZAPLING, grown = ARCFANG },
		{ young = STORMWING, grown = GALEWING },
	},
	tecton = {
		{ young = CRAGLING, grown = STAMPBACK },
		{ young = RUMBLER, grown = SPLITSTONE },
	},
	maelgrim = {
		{ young = SNAPLING, grown = GRIPCLAW },
		{ young = RAYLING, grown = INKRAY },
	},
	perigon = {
		{ young = GREYLING, grown = LONGFINGER },
		{ young = GLOAMLING, grown = NIGHTGAZE },
	},
})

function BroodContract.GetMob(id: any): Mob
	for _, mob in BroodContract.Mobs do
		if mob.id == id then
			return mob
		end
	end
	return ZAPLING
end

-- The one giant that a kaiju gets for being first to a treasure (TreasureRules). It is the
-- first of its two kinds fully grown, with a body as if its parent had evolved this often,
-- and it stays until somebody brings it down.
BroodContract.AlphaGrowth = 7
BroodContract.AlphaAttribute = "HatchlingAlpha"
local ALPHA_HEALTH = 340
local ALPHA_BITE = 3.2
function BroodContract.Alpha(kaijuId: string): Mob
	local mob = table.clone((PACKS[kaijuId] or PACKS.brontide)[1].grown) :: any
	local bite = {}
	for what, amount in mob.bite do
		bite[what] = amount * ALPHA_BITE
	end
	mob.bite = table.freeze(bite)
	mob.health = ALPHA_HEALTH
	mob.reach *= 2
	mob.points = 150
	return table.freeze(mob) :: Mob
end

-- What comes to meet a commander in their first round (EarlyRaid.Greeting): one of the
-- kaiju's walkers, slow, two hits from the first weapon, and more bark than bite.
local GREETER_HEALTH = 12
local GREETER_PACE = 0.7
local GREETER_BITE = 0.4
-- It leaves whoever it bites, or the vehicle they are in, at least this share of their health.
BroodContract.GreeterSpares = 0.5
function BroodContract.Greeter(kaijuId: string): Mob
	local mob = table.clone((PACKS[kaijuId] or PACKS.brontide)[1].young) :: any
	local bite = {}
	for what, amount in mob.bite do
		bite[what] = amount * GREETER_BITE
	end
	mob.bite = table.freeze(bite)
	mob.health = GREETER_HEALTH
	mob.speed *= GREETER_PACE
	mob.stunSeconds = nil
	return table.freeze(mob) :: Mob
end

-- How big one is that hatched from a kaiju which had evolved so often.
function BroodContract.SizeAt(mob: Mob, growth: number): number
	return 1 + (mob.grows or BroodContract.SizePerGrowth) * growth
end

-- One entry for each creature in a call, by the kaiju making it. Its first evolution
-- brings up the first kind fully grown, and its second the other as well.
function BroodContract.Pack(kaijuId: string, evolutions: number?, leads: boolean?): { Mob }
	local pack = {} :: { Mob }
	for index, kind in PACKS[kaijuId] or PACKS.brontide do
		local mob = if (evolutions or 0) >= index then kind.grown else kind.young
		for _ = 1, mob.count * (if leads then BroodContract.LeaderTimes else 1) do
			table.insert(pack, mob)
		end
	end
	return pack
end

-- Every kind that can come up out of this kaiju's ground, pieces included.
function BroodContract.KindsOf(kaijuId: string): { Mob }
	local kinds = {} :: { Mob }
	for _, kind in PACKS[kaijuId] or PACKS.brontide do
		table.insert(kinds, kind.young)
		table.insert(kinds, kind.grown)
		if kind.grown.pieces then
			table.insert(kinds, BroodContract.GetMob(kind.grown.pieces))
		end
	end
	return kinds
end

-- How much tougher, and how much harder biting, a pack is in this round. More
-- commanders can shoot more of them; an evolved kaiju has bigger young; and
-- against a lone commander they follow the level of the computer's kaiju.
function BroodContract.Strength(
	commanders: number,
	evolutions: number,
	soloLevel: number?
): (number, number)
	local evolved = 1 + 0.16 * math.clamp(evolutions, 0, 4)
	local solo = 1 + 0.08 * math.clamp(soloLevel or 0, -4, 3)
	return evolved * solo * (1 + 0.25 * math.clamp(commanders - 1, 0, 3)), evolved * solo
end

-- How much a creature wants something; the smallest wins. What it is already after
-- stays attractive, or it would dither. Company puts it off, so that a pack spreads
-- out. Whoever has just hurt its parent is worth running a long way for.
function BroodContract.PreyScore(
	distance: number,
	taste: number,
	isCurrent: boolean,
	company: number,
	hurtParent: boolean
): number
	return (distance + 12)
		* taste
		* (if isCurrent then 0.7 else 1)
		* (1 + 0.3 * math.max(0, company))
		* (if hurtParent then BroodContract.RevengePull else 1)
end

-- How an order changes what a creature wants. `isCrewed` is a vehicle with a commander in it.
function BroodContract.Pull(order: string?, kind: string, isCrewed: boolean?): number
	if order == "Commanders" then
		return if kind == "Human" or isCrewed then SENT else 1
	elseif order == "City" then
		return if kind == "Core" then SENT else 1
	end
	return 1
end

function BroodContract.IsOrder(value: any): boolean
	return type(value) == "string" and (BroodContract.Order :: any)[value] ~= nil
end

-- There has to be room for a whole call.
function BroodContract.Problem(energy: number, alive: number, leads: boolean?): string?
	local most, call = BroodContract.MaximumAlive, BroodContract.PerCall
	if leads then
		most, call = BroodContract.LeaderMost, call * BroodContract.LeaderTimes
	end
	if alive > most - call then
		return "PACK FULL"
	elseif energy < BroodContract.Cost then
		-- Not in energy: that word belongs to the ring in the middle.
		return `{math.floor(BroodContract.Share(energy) * 100)}%`
	end
	return nil
end

-- How much of the price of a pack it has.
function BroodContract.Share(energy: number): number
	return math.clamp(energy / BroodContract.Cost, 0, 1)
end

return table.freeze(BroodContract)
