--!strict

-- A sky nest: the kaiju's answer to an airbase. It sleeps until a kaiju has stood on it for a
-- few seconds. Then it hatches razorwings (RazorFlight), a few at a time, that stay with the
-- kaiju and go for whatever flies at it. Commanders put a nest out by breaking its eggs, and
-- after a while it has grown new ones and can be woken again. No Roblox services. All numbers
-- are provisional.
local NestContract = {}

-- A folder in ReplicatedStorage with one entry for each nest of the map in play, named after it.
NestContract.FolderName = "SkyNests"
NestContract.Attribute = table.freeze({
	State = "State",
	-- How far a kaiju is with waking it.
	Progress = "Progress",
	-- Which of its eggs are whole: 1 for the first, 2 for the second, 4 for the third.
	Eggs = "Eggs",
	-- Server time at which the next one hatches, or the broken eggs have grown again.
	Next = "Next",
	-- Goes up by one with each that hatches, and which egg that one came out of.
	Hatched = "Hatched",
	HatchedFrom = "HatchedFrom",
	-- Whose it is: the kaiju's kind and how often it had evolved when it last came by.
	Kind = "Kind",
	Growth = "Growth",
})
export type State = "Asleep" | "Awake" | "Broken"
NestContract.State = table.freeze({
	Asleep = "Asleep" :: State,
	Awake = "Awake" :: State,
	Broken = "Broken" :: State,
})

-- A kaiju stands this near the middle of it, for this long. Whoever steps off loses it again
-- half as fast.
NestContract.Radius = 46
NestContract.Seconds = 3.5
NestContract.Fade = 0.5
-- What it eats there, on its way to the next evolution.
NestContract.Energy = 45

NestContract.EggCount = 3
NestContract.EggRing = 6.4
-- Seconds until a nest whose eggs are all broken can be woken again.
NestContract.RestSeconds = 75

-- The first comes out at once, as its reward for having come.
NestContract.FirstSeconds = 0.8
NestContract.HatchSeconds = 19
-- As many as one nest keeps in the air, and as many as there are at all.
NestContract.PerNest = 2
NestContract.MostFlying = 3

-- What whoever breaks the last egg is paid on top of what each egg is worth (BroodContract).
NestContract.BreakPoints = 120

NestContract.AllEggs = 2 ^ NestContract.EggCount - 1

-- Where the foot of an egg is, seen from the middle of its nest. As the model has it
-- (assets/blender/props/nest.py).
function NestContract.EggAt(index: number): Vector3
	local angle = (index - 1) / NestContract.EggCount * math.pi * 2
	return Vector3.new(
		-math.sin(angle) * NestContract.EggRing,
		0.4,
		-math.cos(angle) * NestContract.EggRing
	)
end

function NestContract.IsWhole(eggs: number, index: number): boolean
	return bit32.btest(eggs, 2 ^ (index - 1))
end

function NestContract.Without(eggs: number, index: number): number
	return bit32.band(eggs, bit32.bnot(2 ^ (index - 1)))
end

function NestContract.CountWhole(eggs: number): number
	local whole = 0
	for index = 1, NestContract.EggCount do
		whole += if NestContract.IsWhole(eggs, index) then 1 else 0
	end
	return whole
end

function NestContract.Wake(progress: number, isThere: boolean, dt: number): number
	local rate = if isThere then 1 else -NestContract.Fade
	return math.clamp(progress + rate * dt / NestContract.Seconds, 0, 1)
end

-- How long until the next one, with so many eggs left: each that is gone slows it down.
function NestContract.HatchAfter(whole: number): number
	return NestContract.HatchSeconds * NestContract.EggCount / math.max(1, whole)
end

function NestContract.MayHatch(whole: number, ownFlying: number, allFlying: number): boolean
	return whole > 0 and ownFlying < NestContract.PerNest and allFlying < NestContract.MostFlying
end

-- What a razorwing goes for. It guards its kaiju, so that what counts is how near a thing is
-- to that one, and only then how near it is to itself.
export type Prey = "Air" | "Human" | "Unit" | "Turret"
local WANTS: { [Prey]: { reach: number, taste: number } } = {
	Air = { reach = 900, taste = 0.35 },
	Human = { reach = 340, taste = 1 },
	Unit = { reach = 340, taste = 1.15 },
	Turret = { reach = 260, taste = 1.6 },
}
-- The one it is already after, and one that another is after.
local LOYAL, SHARED = 0.65, 1.7
-- The lower the better, or nil for nothing to do with it.
function NestContract.Score(
	kind: Prey,
	fromKaiju: number,
	fromItself: number,
	isCurrent: boolean,
	isShared: boolean
): number?
	local want = WANTS[kind]
	if fromKaiju > want.reach * (if isCurrent then 1.25 else 1) then
		return nil
	end
	return (fromKaiju + fromItself * 0.5 + 40)
		* want.taste
		* (if isCurrent then LOYAL else 1)
		* (if isShared then SHARED else 1)
end

return table.freeze(NestContract)
