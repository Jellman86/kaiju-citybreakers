--!strict

-- What is heard when: which track plays, which place is heard, which short piece of music
-- marks a moment, and which sounds give way when there are too many. Pure arithmetic with
-- no game services, so tests/lune can run it. AudioController and Sfx do the rest.
-- Every number is provisional: nobody has listened to the mix yet.
local SoundRules = {}

local FLAT = Vector3.new(1, 0, 1)

-- Loudness ------------------------------------------------------------------------------

-- What an AudioPlayer may be turned up to.
SoundRules.Loudest = 10

-- The volume that brings a recording from the loudness it was measured at (LUFS) to the one
-- it should have here.
function SoundRules.VolumeFor(measured: number, wanted: number): number
	return math.clamp(10 ^ ((wanted - measured) / 20), 0, SoundRules.Loudest)
end

-- One step on the way, that ends exactly there.
function SoundRules.Toward(at: number, to: number, step: number): number
	return if math.abs(to - at) <= step then to else at + math.sign(to - at) * step
end

-- One thing at a time ---------------------------------------------------------------------

-- Something that is changed only once the wish for another has lasted.
export type Follow = { at: string, since: number, wish: string, wishedAt: number }

function SoundRules.NewFollow(at: string, now: number): Follow
	return { at = at, since = now, wish = at, wishedAt = now }
end

-- `settle` is how long the same wish has to last, `least` how long whatever is on stays on.
function SoundRules.Follow(
	follow: Follow,
	wish: string,
	now: number,
	settle: number,
	least: number
): Follow
	if wish ~= follow.wish then
		follow = { at = follow.at, since = follow.since, wish = wish, wishedAt = now }
	end
	if wish ~= follow.at and now - follow.wishedAt >= settle and now - follow.since >= least then
		return { at = wish, since = now, wish = wish, wishedAt = now }
	end
	return follow
end

-- One coming up while the last goes down. Whatever is asked for in the middle of that waits
-- until it is done, so there are never three.
export type Fade = { on: string?, off: string?, share: number }

function SoundRules.NewFade(): Fade
	return { on = nil, off = nil, share = 1 }
end

function SoundRules.Fade(fade: Fade, wanted: string?, dt: number, seconds: number): Fade
	if fade.share < 1 then
		local share = math.min(1, fade.share + dt / seconds)
		return { on = fade.on, off = if share < 1 then fade.off else nil, share = share }
	elseif wanted ~= fade.on then
		return { on = wanted, off = fade.on, share = 0 }
	end
	return fade
end

-- How loud each of the two is, so that together they stay about level.
function SoundRules.Levels(fade: Fade): (number, number)
	return math.sin(fade.share * math.pi / 2), math.cos(fade.share * math.pi / 2)
end

-- Music -----------------------------------------------------------------------------------

export type Track = "Lobby" | "Calm" | "Tense" | "Final"
export type Standing = { center: Vector3, radius: number, share: number }
export type Fight = {
	phase: string,
	isInLobby: boolean,
	-- As far as this player has been told. A kaiju that sneaks is not given away by the music.
	kaijuAt: Vector3?,
	kaijuShare: number?,
	-- Whether this is a commander, and where they are.
	commanderAt: Vector3?,
	secondsLeft: number,
	-- Only one city is left, and everything there is comes out for it (LastStandRules).
	isLastStand: boolean?,
	-- Cities that have not fallen, and how much is left of the core of each.
	cities: { Standing },
}

SoundRules.LastSeconds = 120
-- To come on, and to go off again: never the same number, or it would go to and fro.
SoundRules.NearlyBeaten = table.freeze({ on = 0.25, off = 0.33 })
SoundRules.NearlyDown = table.freeze({ on = 0.3, off = 0.38 })
-- Beyond the last houses of a city.
SoundRules.InCity = table.freeze({ on = 110, off = 240 })
-- A commander this near to it is in a fight, wherever that is.
SoundRules.FaceToFace = table.freeze({ on = 320, off = 450 })

local HEAT = table.freeze({ Lobby = 0, Calm = 1, Tense = 2, Final = 3 }) :: { [string]: number }

local function flatly(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

function SoundRules.TrackFor(fight: Fight, playing: string): Track
	if fight.phase ~= "Active" or fight.isInLobby then
		return "Lobby"
	end
	local function limit(pair: { read on: number, read off: number }, isOn: boolean): number
		return if isOn then pair.off else pair.on
	end
	local isFinal = playing == "Final"
	local isHot = isFinal or playing == "Tense"
	if fight.secondsLeft <= SoundRules.LastSeconds or fight.isLastStand then
		return "Final"
	end
	local health = fight.kaijuShare
	if health and health > 0 and health <= limit(SoundRules.NearlyBeaten, isFinal) then
		return "Final"
	end
	local kaiju = fight.kaijuAt
	if not kaiju then
		return "Calm"
	end
	local track: Track = "Calm"
	for _, city in fight.cities do
		if flatly(kaiju, city.center) < city.radius + limit(SoundRules.InCity, isHot) then
			-- One that is nearly down and left alone is not the end of anything.
			if city.share > 0 and city.share <= limit(SoundRules.NearlyDown, isFinal) then
				return "Final"
			end
			track = "Tense"
		end
	end
	local commander = fight.commanderAt
	if commander and flatly(kaiju, commander) < limit(SoundRules.FaceToFace, isHot) then
		track = "Tense"
	end
	return track
end

-- It heats up at once and cools down slowly. Seconds, as Follow takes them.
function SoundRules.Patience(from: string, to: string): (number, number)
	local now, next = HEAT[from] or 0, HEAT[to] or 0
	if now == 0 or next == 0 then
		return 0, 0
	elseif next > now then
		return 0.8, 5
	end
	return 9, 18
end

SoundRules.TrackSeconds = 2.4

-- Moments ----------------------------------------------------------------------------------

-- A few seconds of music in place of the track.
export type Cue = "Start" | "Evolve" | "City" | "Won" | "Lost"
export type Playing = { cue: Cue, startsAt: number, endsAt: number }
export type Moment = {
	phase: string,
	fallen: number,
	winner: string?,
	-- Whose side this player was on when it ended, or nothing if they only watched.
	side: string?,
}
-- `after` is how long it waits, so that something greater can still take its place: the
-- last city and the end of the round come within half a second of each other.
local CUES = table.freeze({
	Start = table.freeze({ rank = 1, after = 0, seconds = 5 }),
	Evolve = table.freeze({ rank = 2, after = 0.35, seconds = 3.4 }),
	City = table.freeze({ rank = 2, after = 0.6, seconds = 5 }),
	Won = table.freeze({ rank = 3, after = 0, seconds = 4.6 }),
	Lost = table.freeze({ rank = 3, after = 0, seconds = 9 }),
}) :: { [string]: { read rank: number, read after: number, read seconds: number } }

function SoundRules.CueFor(before: Moment, now: Moment): Cue?
	if now.phase == "Active" then
		if before.phase ~= "Active" then
			-- Somebody who comes in the middle of a round has not seen it start.
			return if before.phase == "" then nil else "Start"
		end
		return if now.fallen > before.fallen then "City" else nil
	elseif now.phase == "Results" and before.phase == "Active" then
		local side, winner = now.side, now.winner
		if not side or not winner or winner == "None" then
			return nil
		end
		return if (side == "Kaiju") == (winner == "Kaiju") then "Won" else "Lost"
	end
	return nil
end

-- What is on after one more is asked for. A lesser one, or the same, does not cut in.
function SoundRules.TakeCue(on: Playing?, cue: Cue, now: number): Playing
	local wanted = CUES[cue]
	if on and now < on.endsAt and CUES[on.cue].rank >= wanted.rank then
		return on
	end
	local startsAt = now + wanted.after
	return { cue = cue, startsAt = startsAt, endsAt = startsAt + wanted.seconds }
end

-- How much of the track, and of the place, is left under one of those or under an alarm.
function SoundRules.Duck(on: Playing?, hushedUntil: number, now: number): (number, number)
	if on and now >= on.startsAt and now < on.endsAt then
		return 0, 0.4
	elseif now < hushedUntil then
		return 0.3, 0.4
	end
	return 1, 1
end

-- Places -----------------------------------------------------------------------------------

export type Bed =
	"City"
	| "Country"
	| "Night"
	| "Forest"
	| "Wind"
	| "Surf"
	| "Fire"
	| "Deep"
	| "Reef"
	| "Wreck"
	| "Temple"
	| "Dome"
	| "Space"
	| "Alien"
export type Whereabouts = {
	region: string,
	-- In the streets of a city, whether it has fallen, and whether there is air under its
	-- glass (which there always is where there is no glass).
	isInCity: boolean,
	hasFallen: boolean,
	hasAir: boolean,
	-- The special place this is in (WorldPlan.WildPlaces).
	place: string?,
	-- How far inland, how high the land is, and how high the ears are above it.
	inland: number,
	land: number,
	above: number,
	woods: number,
	isNight: boolean,
}

local PLACES: { [string]: Bed } = table.freeze({
	WhisperingWood = "Forest",
	OldStones = "Wind",
	OldGuardian = "Wind",
	CrashedPlane = "Fire",
	CoralGardens = "Reef",
	JellyGarden = "Reef",
	SunkenFleet = "Wreck",
	SunkenTemple = "Temple",
	GiantBones = "Temple",
	AlienWreck = "Alien",
	AlienNest = "Alien",
} :: { [string]: Bed })

-- Provisional, in studs. Up here there is only wind.
SoundRules.High = 230
SoundRules.Hills = 105
SoundRules.Shore = 95

function SoundRules.BedFor(at: Whereabouts): Bed
	local place = if at.place then PLACES[at.place] else nil
	if at.region == "moon" then
		if at.isInCity and at.hasAir and not at.hasFallen then
			return "Dome"
		end
		return place or "Space"
	elseif at.region == "deep" then
		if at.isInCity and at.hasAir and not at.hasFallen then
			return "City"
		end
		return place or "Deep"
	elseif at.above > SoundRules.High then
		return "Wind"
	elseif at.isInCity then
		return if at.hasFallen then "Wind" else "City"
	elseif place then
		return if place == "Forest" and at.isNight then "Night" else place
	elseif at.inland < SoundRules.Shore then
		return "Surf"
	elseif at.land > SoundRules.Hills then
		return "Wind"
	elseif at.isNight then
		return "Night"
	end
	return if at.woods > 0 then "Forest" else "Country"
end

-- The special place this is in. It is left a little further out than it is entered.
function SoundRules.PlaceAt(
	places: { { id: string, center: Vector3, flat: number } },
	eye: Vector3,
	current: string?
): string?
	for _, place in places do
		local reach = place.flat * (if place.id == current then 1.8 else 1.45)
		if flatly(eye, place.center) < reach and eye.Y - place.center.Y < 300 then
			return place.id
		end
	end
	return nil
end

-- As Follow takes them, and how long one place takes to become another.
SoundRules.BedSettle = 0.8
SoundRules.BedLeast = 3
SoundRules.BedSeconds = 1.8

-- There is no air on the moon to carry a sound. Out there everything is as if through a
-- wall. Where the glass has broken it is only half so, because that is where the fight is.
function SoundRules.Muffled(region: string, isInCity: boolean, hasAir: boolean): number
	if region ~= "moon" or (isInCity and hasAir) then
		return 0
	end
	return if isInCity then 0.5 else 1
end

-- Above how many hertz nothing is left.
local OPEN, SHUT = 22000, 850
function SoundRules.Cutoff(muffled: number): number
	return OPEN * (SHUT / OPEN) ^ math.clamp(muffled, 0, 1)
end

-- Room for sounds --------------------------------------------------------------------------

-- An iPad should not have to play more than this many recordings at once. Two tracks, two
-- places and one short piece of music are always kept room for.
SoundRules.Most = 24
SoundRules.Kept = 5
-- Of those, engines and whatever else goes on and on.
SoundRules.MostLoops = 11
SoundRules.SmallLoops = 8

-- 4: news, and what must never be lost. 3: what this player and the kaiju do. 2: the rest of
-- the fight. 1: small things in the street.
export type Voice = { rank: number, loud: number, freeAt: number }

function SoundRules.Room(loops: number): number
	return SoundRules.Most - SoundRules.Kept - math.min(loops, SoundRules.MostLoops)
end

function SoundRules.Busy(voices: { Voice }, now: number): number
	local busy = 0
	for _, voice in voices do
		if voice.freeAt > now then
			busy += 1
		end
	end
	return busy
end

-- The one that would be missed least.
function SoundRules.Weakest(voices: { Voice }, now: number): number?
	local found: number? = nil
	for index, voice in voices do
		local best = if found then voices[found] else nil
		if
			voice.freeAt > now
			and (
				not best
				or voice.rank < best.rank
				or (voice.rank == best.rank and voice.loud < best.loud)
			)
		then
			found = index
		end
	end
	return found
end

-- Which voice a new sound gets: one of them, 0 for one more, or none at all when everything
-- that is playing matters more.
function SoundRules.Pick(
	voices: { Voice },
	room: number,
	rank: number,
	loud: number,
	now: number
): number?
	if SoundRules.Busy(voices, now) < room then
		for index, voice in voices do
			if voice.freeAt <= now then
				return index
			end
		end
		return 0
	end
	local weakest = SoundRules.Weakest(voices, now)
	if not weakest then
		return nil
	end
	local voice = voices[weakest]
	return if voice.rank < rank or (voice.rank == rank and voice.loud < loud) then weakest else nil
end

function SoundRules.MayLoop(loops: number, layers: number, rank: number): boolean
	return loops + layers <= (if rank >= 3 then SoundRules.MostLoops else SoundRules.SmallLoops)
end

-- How many of the layers of a sound are played. The first ones are the ones that count.
function SoundRules.LayersFor(layers: number, busy: number, room: number, rank: number): number
	if busy < room * 0.55 then
		return layers
	end
	return math.min(layers, if rank >= 4 then 4 elseif rank == 3 then 3 else 1)
end

-- For this share of its length one counts as one of the same. What is left after that is its
-- tail, and another may start over it: counted to the very end, every third step of a kaiju
-- made no sound.
SoundRules.CountsFor = 0.6

-- Whether there may be one more of the same, which forgets the ones that are over. Those far
-- away do not hold back one that is much louder.
export type Same = { over: number, loud: number }

function SoundRules.MayStart(others: { Same }, most: number, loud: number, now: number): boolean
	local count = 0
	for index = #others, 1, -1 do
		if others[index].over <= now then
			table.remove(others, index)
		elseif others[index].loud * 2 >= loud then
			count += 1
		end
	end
	return count < most
end

-- Room for a big moment -------------------------------------------------------------------

-- What everything small makes way for, and for how many seconds: `room` is for the rest of the
-- fight, `hush` for the music and the place. There may be room for all of them at once and a
-- big one still be lost in the noise.
export type Big = { read room: number, read hush: number }

local function big(room: number, hush: number): Big
	return table.freeze({ room = room, hush = hush })
end

SoundRules.Big = table.freeze({
	CoreDestroyed = big(3.5, 3),
	KaijuDown = big(3, 0),
	HeartBurst = big(2, 2),
	ShieldDown = big(1.6, 1.6),
	Evolve = big(1.6, 0),
	WeakSpotBreak = big(1.2, 0),
	RamHit = big(1.2, 0),
	TimberLand = big(1, 0),
	Quake = big(1, 0),
	Slam = big(0.8, 0),
	SmashFinish = big(0.5, 0),
	Roar = big(1.4, 0),
	RoarTecton = big(1.4, 0),
	RoarMaelgrim = big(1.6, 0),
	RoarPerigon = big(1.6, 0),
	-- Warnings, which have to be heard over the music more than over the guns.
	Alarm = big(0.8, 5),
	LastStand = big(1.6, 5.5),
	CoreCritical = big(1.6, 3),
	LastMinute = big(1.2, 2.6),
	BadNews = big(0.8, 2.4),
	Danger = big(0.7, 1.2),
}) :: { [string]: Big }
-- One that is further off or softer than this is no big moment here.
SoundRules.BigFrom = 0.3
-- How loud something of each rank stays meanwhile (Voice). What the player does themselves,
-- and what is news, stays as it was.
local UNDER = table.freeze({ 0.4, 0.55, 1, 1 })

-- `way` is how much of the way is made, from 0 to 1.
function SoundRules.Under(rank: number, way: number): number
	return 1 - (1 - (UNDER[rank] or 1)) * math.clamp(way, 0, 1)
end

-- No two of the same are quite as loud. `roll` is from 0 to 1. Never louder than it was mixed.
-- What marks a moment, and what has no place, is the same every time.
SoundRules.Varies = 0.2
function SoundRules.Vary(rank: number, hasPlace: boolean, roll: number): number
	return if hasPlace and rank <= 3 then 1 - SoundRules.Varies * roll else 1
end

-- Which of several recordings comes next: never the one that has just been.
function SoundRules.NextClip(count: number, last: number?, roll: number): number
	if count <= 1 then
		return 1
	elseif not last then
		return math.min(count, 1 + math.floor(roll * count))
	end
	local step = 1 + math.min(count - 2, math.floor(roll * (count - 1)))
	return (last - 1 + step) % count + 1
end

-- Loud up close, then a long tail, so distant fights still rumble. Shares of the reach.
SoundRules.Tail = table.freeze({
	table.freeze({ at = 0, loud = 1 }),
	table.freeze({ at = 0.08, loud = 0.82 }),
	table.freeze({ at = 0.3, loud = 0.4 }),
	table.freeze({ at = 0.6, loud = 0.13 }),
	table.freeze({ at = 1, loud = 0 }),
})

function SoundRules.LoudAt(share: number): number
	local last = SoundRules.Tail[1]
	for _, point in SoundRules.Tail do
		if share <= point.at then
			local along = if point.at > last.at then (share - last.at) / (point.at - last.at) else 0
			return last.loud + (point.loud - last.loud) * along
		end
		last = point
	end
	return 0
end

-- Weight -----------------------------------------------------------------------------------

-- How big a kaiju sounds: 1 when it has just woken. They all stand taller than they were first
-- drawn (KaijuForm.Stature), and with that counted in every one of them was as low as it goes
-- from the start, too low for the loudspeaker of an iPad, and growing changed nothing.
function SoundRules.SizeOf(scale: number, stature: number): number
	return scale / stature
end

-- And how much louder than the recordings were levelled for.
SoundRules.KaijuLouder = 1.25

-- The bigger it is, the lower: from 1 for a kaiju that has just woken (SizeOf).
function SoundRules.PitchOf(size: number): number
	return math.clamp(math.max(size, 0.1) ^ -1.6, 0.6, 1.2)
end

-- A tower comes down lower than a block of flats, on the same scale as a kaiju.
function SoundRules.TowerSize(height: number): number
	return 1 + math.clamp((height - 50) / 900, -0.03, 0.2)
end

-- Blows on a core that follow each other are one thing, and each is lower and louder.
export type Row = { step: number, at: number }
SoundRules.RowSeconds = 2.4
SoundRules.RowMost = 5

function SoundRules.NextInRow(row: Row, now: number): Row
	return {
		step = if now - row.at <= SoundRules.RowSeconds
			then math.min(row.step + 1, SoundRules.RowMost)
			else 1,
		at = now,
	}
end

-- How loud and how big that one is.
function SoundRules.RowWeight(row: Row): (number, number)
	return 0.8 + 0.08 * row.step, 1 + 0.035 * (row.step - 1)
end

return table.freeze(SoundRules)
