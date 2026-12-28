--!strict

-- Standalone Lune tests for what is heard when (SoundRules), for the recordings that go on
-- for a while (SoundBeds) and for how loud the effects are next to each other (Sfx).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/sound_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

local function load(path: string, more: { [string]: any }?): any
	local environment = {
		math = math,
		table = table,
		string = string,
		type = type,
		setmetatable = setmetatable,
		Vector3 = Vector3,
		NumberRange = roblox.NumberRange,
	} :: { [string]: any }
	for name, value in more or {} do
		environment[name] = value
	end
	return luau.load(fs.readFile(path), { debugName = path, environment = environment })()
end

-- Something to look any path up in.
local anything: any
anything = setmetatable({}, {
	__index = function()
		return anything
	end,
})

local Rules = load("src/shared/SoundRules.luau")
local Beds = load("src/client/Effects/SoundBeds.luau")
local Sfx = load("src/client/Effects/Sfx.luau", {
	game = {
		GetService = function()
			return anything
		end,
	},
	require = function()
		return Rules
	end,
	Random = { new = function() end },
})

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

local function same(got: any, wanted: any, what: string?)
	assert(got == wanted, `{what or "it"} is {got}, not {wanted}`)
end

-- Music ---------------------------------------------------------------------------------

local CITY = Vector3.new(1000, 20, 0)
local function fight(with: { [string]: any }?): any
	local made: { [string]: any } = {
		phase = "Active",
		isInLobby = false,
		kaijuAt = Vector3.new(-3000, 0, 0),
		kaijuShare = 1,
		secondsLeft = 600,
		cities = { { center = CITY, radius = 500, share = 1 } },
	}
	for key, value in with or {} do
		made[key] = value
	end
	return made
end

test("it is calm in the country and tense in a city", function()
	same(Rules.TrackFor(fight(), "Calm"), "Calm")
	same(Rules.TrackFor(fight({ kaijuAt = CITY }), "Calm"), "Tense")
	-- One that has fallen is not in the list any more.
	same(Rules.TrackFor(fight({ kaijuAt = CITY, cities = {} }), "Tense"), "Calm")
end)

test("a kaiju nobody has seen changes nothing", function()
	local unseen = fight({ cities = { { center = CITY, radius = 500, share = 0.1 } } })
	unseen.kaijuAt = nil
	same(Rules.TrackFor(unseen, "Calm"), "Calm")
end)

test("the last track comes for each of its reasons", function()
	same(Rules.TrackFor(fight({ secondsLeft = 120 }), "Calm"), "Final")
	same(Rules.TrackFor(fight({ secondsLeft = 121 }), "Calm"), "Calm")
	same(Rules.TrackFor(fight({ isLastStand = true }), "Calm"), "Final")
	same(Rules.TrackFor(fight({ kaijuShare = 0.2 }), "Calm"), "Final")
	local weak = { { center = CITY, radius = 500, share = 0.25 } }
	same(Rules.TrackFor(fight({ kaijuAt = CITY, cities = weak }), "Tense"), "Final")
	same(Rules.TrackFor(fight({ cities = weak }), "Calm"), "Calm", "one left alone")
end)

test("a kaiju that is not there yet is not nearly beaten", function()
	same(Rules.TrackFor(fight({ kaijuShare = 0 }), "Calm"), "Calm")
end)

test("on a border it stays with what is playing", function()
	local edge = fight({ kaijuAt = CITY + Vector3.new(500 + 170, 0, 0) })
	same(Rules.TrackFor(edge, "Calm"), "Calm")
	same(Rules.TrackFor(edge, "Tense"), "Tense")
	same(Rules.TrackFor(fight({ kaijuShare = 0.29 }), "Calm"), "Calm")
	same(Rules.TrackFor(fight({ kaijuShare = 0.29 }), "Final"), "Final")
end)

test("a commander next to it is in a fight anywhere", function()
	local at = Vector3.new(-3000, 0, 200)
	same(Rules.TrackFor(fight({ commanderAt = at }), "Calm"), "Tense")
	same(Rules.TrackFor(fight({ commanderAt = at * 2 }), "Calm"), "Calm")
end)

test("in the lobby and between rounds it is always the same", function()
	same(Rules.TrackFor(fight({ isInLobby = true, kaijuAt = CITY }), "Tense"), "Lobby")
	for _, phase in { "Waiting", "Countdown", "Results" } do
		same(Rules.TrackFor(fight({ phase = phase, secondsLeft = 3 }), "Final"), "Lobby", phase)
	end
end)

-- What the controller does, a few times a second.
local function follow(seconds: number, wishAt: (now: number) -> string): { string }
	local state = Rules.NewFollow("Calm", 0)
	local heard = { "Calm" }
	for step = 1, seconds * 4 do
		local now = step / 4
		local wish = wishAt(now)
		local settle, least = Rules.Patience(state.at, wish)
		state = Rules.Follow(state, wish, now, settle, least)
		if state.at ~= heard[#heard] then
			table.insert(heard, state.at)
		end
	end
	return heard
end

test("going in and out every second does not restart anything", function()
	local heard = follow(60, function(now)
		return if now < 6 or math.floor(now) % 2 == 0 then "Calm" else "Tense"
	end)
	assert(#heard <= 2, table.concat(heard, " "))
end)

test("it heats up within seconds and cools down slowly", function()
	local tenseAt, calmAt
	local state = Rules.NewFollow("Calm", -100)
	for step = 0, 400 do
		local now = step / 4
		local wish = if now < 30 then "Tense" else "Calm"
		local settle, least = Rules.Patience(state.at, wish)
		state = Rules.Follow(state, wish, now, settle, least)
		if state.at == "Tense" then
			tenseAt = tenseAt or now
		elseif tenseAt then
			calmAt = calmAt or now
		end
	end
	assert(tenseAt <= 1, `tense after {tenseAt}`)
	assert(calmAt >= 38 and calmAt <= 41, `calm at {calmAt}`)
end)

test("a round that begins or ends does not wait", function()
	for _, pair in { { "Lobby", "Calm" }, { "Final", "Lobby" }, { "Tense", "Lobby" } } do
		local settle, least = Rules.Patience(pair[1], pair[2])
		assert(settle == 0 and least == 0)
	end
end)

test("there are never three at once, and it ends with the one asked for", function()
	local fade = Rules.NewFade()
	local names = { "Calm", "Tense", "Final", "Lobby" }
	local before: { [string]: boolean } = {}
	for step = 1, 600 do
		-- A different one every quarter of a second, and then peace.
		local wanted = if step < 400 then names[step // 15 % 4 + 1] else "Final"
		fade = Rules.Fade(fade, wanted, 1 / 60, 2)
		local now: { [string]: boolean } = {}
		for _, name in { fade.on, fade.off } :: { string } do
			now[name] = true
		end
		if next(before) and fade.share > 0 then
			for name in now do
				assert(before[name], `{name} came in the middle of a change`)
			end
		end
		before = now
	end
	same(fade.on, "Final")
	same(fade.off, nil)
	same(fade.share, 1)
	local up, down = Rules.Levels(fade)
	assert(up == 1 and down < 1e-6)
end)

-- Moments -------------------------------------------------------------------------------

local function moment(phase: string, fallen: number, winner: string?, side: string?): any
	return { phase = phase, fallen = fallen, winner = winner, side = side }
end

test("each moment has its own piece", function()
	same(Rules.CueFor(moment("Countdown", 0), moment("Active", 0)), "Start")
	same(Rules.CueFor(moment("Active", 0), moment("Active", 1)), "City")
	same(Rules.CueFor(moment("Active", 1), moment("Active", 1)), nil)
	local before = moment("Active", 3)
	for _, row in
		{
			{ "Kaiju", "Kaiju", "Won" },
			{ "Kaiju", "Commander", "Lost" },
			{ "Defenders", "Kaiju", "Lost" },
			{ "Defenders", "Commander", "Won" },
		}
	do
		same(Rules.CueFor(before, moment("Results", 3, row[1], row[2])), row[3])
	end
end)

test("nothing for a draw, for a watcher, or for joining in the middle", function()
	same(Rules.CueFor(moment("Active", 0), moment("Results", 0, "None", "Kaiju")), nil)
	same(Rules.CueFor(moment("Active", 0), moment("Results", 0, "Kaiju")), nil)
	same(Rules.CueFor(moment("", 0), moment("Active", 2)), nil)
	same(Rules.CueFor(moment("", 0), moment("Results", 2, "Kaiju", "Kaiju")), nil)
	same(Rules.CueFor(moment("Results", 4), moment("Countdown", 0)), nil)
end)

test("only something greater cuts in", function()
	local start = Rules.TakeCue(nil, "Start", 0)
	local city = Rules.TakeCue(start, "City", 1)
	same(city.cue, "City")
	same(Rules.TakeCue(city, "Evolve", 1.2), city, "an equal")
	same(Rules.TakeCue(city, "Start", 1.2), city, "a lesser")
	-- The last city ends the round before its own piece has begun.
	local won = Rules.TakeCue(city, "Won", 1.3)
	same(won.cue, "Won")
	assert(city.startsAt > 1.3)
	same(Rules.TakeCue(won, "City", won.endsAt).cue, "City", "after it")
end)

test("music makes way for a moment, and is low under an alarm", function()
	local cue = Rules.TakeCue(nil, "City", 0)
	same((Rules.Duck(cue, 0, cue.startsAt - 0.01)), 1)
	same((Rules.Duck(cue, 0, cue.startsAt)), 0)
	same((Rules.Duck(cue, 0, cue.endsAt)), 1)
	local alarm = Rules.Duck(nil, 5, 4)
	assert(alarm > 0 and alarm < 0.5)
	same((Rules.Duck(nil, 5, 5)), 1)
end)

test("a fade ends exactly where it goes", function()
	local at = 1
	for _ = 1, 40 do
		at = Rules.Toward(at, 0.3, 0.0377)
	end
	same(at, 0.3)
	for _ = 1, 40 do
		at = Rules.Toward(at, 1, 0.0377)
	end
	same(at, 1)
end)

-- Places --------------------------------------------------------------------------------

local function here(with: { [string]: any }?): any
	local made: { [string]: any } = {
		region = "island",
		isInCity = false,
		hasFallen = false,
		hasAir = true,
		inland = 900,
		land = 30,
		above = 40,
		woods = -0.2,
		isNight = false,
	}
	for key, value in with or {} do
		made[key] = value
	end
	return made
end

test("the island", function()
	same(Rules.BedFor(here()), "Country")
	same(Rules.BedFor(here({ isNight = true })), "Night")
	same(Rules.BedFor(here({ woods = 0.3 })), "Forest")
	same(Rules.BedFor(here({ inland = 40 })), "Surf")
	same(Rules.BedFor(here({ land = 180 })), "Wind")
	same(Rules.BedFor(here({ above = 400, isInCity = true })), "Wind")
	same(Rules.BedFor(here({ place = "CrashedPlane" })), "Fire")
	same(Rules.BedFor(here({ place = "WhisperingWood" })), "Forest")
end)

test("the hum of a city dies with it", function()
	same(Rules.BedFor(here({ isInCity = true })), "City")
	same(Rules.BedFor(here({ isInCity = true, hasFallen = true })), "Wind")
	local deep = { region = "deep", isInCity = true }
	same(Rules.BedFor(here(deep)), "City")
	same(Rules.BedFor(here({ region = "deep", isInCity = true, hasAir = false })), "Deep")
	same(Rules.BedFor(here({ region = "moon", isInCity = true })), "Dome")
	same(Rules.BedFor(here({ region = "moon", isInCity = true, hasFallen = true })), "Space")
	same(Rules.BedFor(here({ region = "moon", isInCity = true, hasAir = false })), "Space")
end)

test("the deep and the moon", function()
	same(Rules.BedFor(here({ region = "deep" })), "Deep")
	same(Rules.BedFor(here({ region = "deep", place = "CoralGardens" })), "Reef")
	same(Rules.BedFor(here({ region = "deep", place = "SunkenFleet" })), "Wreck")
	same(Rules.BedFor(here({ region = "deep", place = "SunkenTemple" })), "Temple")
	-- None of what the island has, however high or near the edge.
	same(Rules.BedFor(here({ region = "moon", above = 900, inland = 10, woods = 1 })), "Space")
	same(Rules.BedFor(here({ region = "moon", place = "AlienWreck" })), "Alien")
end)

test("only the moon is muffled, and least under its glass", function()
	same(Rules.Muffled("island", false, true), 0)
	same(Rules.Muffled("deep", false, false), 0)
	same(Rules.Muffled("moon", true, true), 0)
	same(Rules.Muffled("moon", false, true), 1)
	local broken = Rules.Muffled("moon", true, false)
	assert(broken > 0 and broken < 1)
	same(Rules.Cutoff(0), 22000)
	assert(math.abs(Rules.Cutoff(1) - 850) < 1 and Rules.Cutoff(broken) > 3000)
end)

test("a place is left further out than it is entered", function()
	local places = { { id = "OldStones", center = Vector3.zero, flat = 100 } }
	same(Rules.PlaceAt(places, Vector3.new(160, 0, 0), nil), nil)
	same(Rules.PlaceAt(places, Vector3.new(140, 0, 0), nil), "OldStones")
	same(Rules.PlaceAt(places, Vector3.new(160, 0, 0), "OldStones"), "OldStones")
	same(Rules.PlaceAt(places, Vector3.new(0, 500, 0), "OldStones"), nil)
end)

test("every place and track there can be has a recording", function()
	for _, name in { "Lobby", "Calm", "Tense", "Final" } do
		assert(Beds.Music[name], name)
	end
	for _, name in { "Start", "Evolve", "City", "Won", "Lost" } do
		assert(Beds.Cues[name], name)
	end
	local wild = require("./support/plan")()
	local heard: { [string]: boolean } = {}
	for _, region in { "island", "deep", "moon" } do
		for _, night in { false, true } do
			for _, land in { 30, 200 } do
				for _, inland in { 10, 900 } do
					for _, woods in { -1, 1 } do
						for _, city in { false, true } do
							heard[Rules.BedFor(here({
								region = region,
								isNight = night,
								land = land,
								inland = inland,
								woods = woods,
								isInCity = city,
							}))] =
								true
						end
					end
				end
			end
		end
	end
	for _, place in wild.WildPlaces do
		heard[Rules.BedFor(here({ region = place.region, place = place.id }))] = true
	end
	for name in heard do
		assert(Beds.Places[name], `{name} has none`)
	end
	for name, piece in Beds.Places do
		assert(heard[name], `{name} is never heard`)
		for _, call in piece.calls or {} do
			assert(Sfx.Definitions[call], call)
		end
	end
end)

test("each sound of the island has some of it", function()
	local WorldPlan = require("./support/plan")()
	local count, all = {} :: { [string]: number }, 0
	for x = -4000, 4000, 100 do
		for z = -4000, 4000, 100 do
			local inland = WorldPlan.CoastDistance(x, z)
			if inland > 0 then
				local bed = Rules.BedFor(here({
					inland = inland,
					land = WorldPlan.BaseHeight(x, z),
					woods = WorldPlan.Woods(x, z),
				}))
				count[bed] = (count[bed] or 0) + 1
				all += 1
			end
		end
	end
	for _, bed in { "Country", "Forest", "Wind", "Surf" } do
		local share = (count[bed] or 0) / all
		print(string.format("        %-8s %2.0f %%", bed, share * 100))
		assert(share > 0.04, `{bed} is only {share}`)
	end
end)

-- Room ----------------------------------------------------------------------------------

test("a battle never plays more than twenty-four", function()
	local dice = 1
	local function roll(most: number): number
		dice = (dice * 1103515245 + 12345) % 2147483648
		return dice // 65536 % most + 1
	end
	for _, loops in { 0, 4, Rules.MostLoops } do
		local voices: { any } = {}
		for step = 1, 4000 do
			local now = step / 40
			local rank, loud = roll(4), roll(100) / 100
			local room = Rules.Room(loops)
			local picked = Rules.Pick(voices, room, rank, loud, now)
			if picked then
				if picked > 0 and voices[picked].freeAt > now then
					local lost = voices[picked]
					assert(lost.rank < rank or lost.rank == rank and lost.loud < loud)
				end
				voices[if picked == 0 then #voices + 1 else picked] =
					{ rank = rank, loud = loud, freeAt = now + roll(6) }
			end
			local busy = Rules.Busy(voices, now)
			assert(busy + loops + Rules.Kept <= Rules.Most, `{busy} and {loops}`)
		end
	end
end)

test("engines leave room for everything else", function()
	assert(Rules.Room(Rules.MostLoops) >= 8)
	same(Rules.MayLoop(Rules.SmallLoops, 1, 2), false)
	same(Rules.MayLoop(Rules.SmallLoops, 2, 3), true)
	same(Rules.MayLoop(Rules.MostLoops, 1, 4), false)
end)

test("in a crowd small things lose their layers first", function()
	same(Rules.LayersFor(4, 0, 19, 1), 4)
	same(Rules.LayersFor(4, 15, 19, 1), 1)
	same(Rules.LayersFor(4, 15, 19, 3), 3)
	same(Rules.LayersFor(4, 15, 19, 4), 4)
end)

test("there are only so many of the same, unless one is much nearer", function()
	local others: { any } = {}
	for over = 1, 3 do
		table.insert(others, { over = over, loud = 0.2 })
	end
	same(Rules.MayStart(others, 3, 0.2, 0.5), false)
	same(Rules.MayStart(others, 3, 0.8, 0.5), true)
	same(Rules.MayStart(others, 3, 0.2, 1), true)
	same(#others, 2)
end)

test("what comes in quick succession is not held back", function()
	-- How many a second there have to be room for.
	local quick = { Click = 8, LockOn = 8, WeakSpotHit = 6, Blaster = 7, RayGun = 7, Minigun = 7 }
	for name, wanted in quick do
		local over = 0
		for _, layer in Sfx.Definitions[name].layers do
			assert(layer.length, `{name} has a layer without a length`)
			over = math.max(over, (layer.delay or 0) + layer.length)
		end
		local each = (Sfx.Most[name] or 3) / over
		assert(each >= wanted, `{name}: {each}`)
	end
end)

-- Weight --------------------------------------------------------------------------------

test("a grown kaiju sounds bigger", function()
	same(Rules.PitchOf(1), 1)
	local last = 1
	-- As KaijuForm has them, with what they all stand taller put on top.
	same(Rules.SizeOf(1.65, 1.65), 1)
	for _, size in { 1.06, 1.12, 1.2 } do
		local pitch = Rules.PitchOf(Rules.SizeOf(size * 1.65, 1.65))
		assert(pitch < last and pitch > 0.7)
		last = pitch
	end
	assert(Rules.TowerSize(300) > Rules.TowerSize(60) and Rules.TowerSize(5000) <= 1.2)
end)

test("blows on a core build up, and start again after a pause", function()
	local row = { step = 0, at = -100 }
	local loudest, lowest = 0, 2
	for blow = 1, 7 do
		row = Rules.NextInRow(row, blow)
		local loud, size = Rules.RowWeight(row)
		assert(loud >= loudest and Rules.PitchOf(size) <= lowest)
		loudest, lowest = loud, Rules.PitchOf(size)
	end
	same(row.step, Rules.RowMost)
	same(Rules.NextInRow(row, 7 + Rules.RowSeconds + 0.1).step, 1)
end)

-- Room for a big moment -------------------------------------------------------------------

test("only what is small makes way, and all of it comes back", function()
	for rank = 1, 4 do
		same(Rules.Under(rank, 0), 1)
	end
	assert(Rules.Under(1, 1) < Rules.Under(2, 1) and Rules.Under(2, 1) < 0.7)
	same(Rules.Under(3, 1), 1)
	same(Rules.Under(4, 1), 1)
	assert(Rules.Under(2, 0.5) > Rules.Under(2, 1) and Rules.Under(2, 0.5) < 1)
end)

test("what makes others give way can never give way itself", function()
	for name, moment in Rules.Big do
		assert(Sfx.Definitions[name], `there is no {name}`)
		same(Sfx.Ranks[name], 4, name)
		assert(moment.room > 0 and moment.room <= 4, name)
		-- Something heard every second would keep the rest down for good.
		assert(Sfx.Definitions[name].gap > 0)
	end
end)

test("the same sound is never quite as loud, and never louder than it was mixed", function()
	same(Rules.Vary(3, true, 0), 1)
	assert(Rules.Vary(3, true, 1) >= 0.75 and Rules.Vary(1, true, 0.5) < 1)
	same(Rules.Vary(4, true, 1), 1)
	same(Rules.Vary(3, false, 1), 1)
end)

test("another recording each time, and each of them in turn", function()
	same(Rules.NextClip(1, 1, 0.9), 1)
	for count = 2, 4 do
		local seen, last = {} :: { [number]: boolean }, nil :: number?
		for step = 0, 60 do
			local clip = Rules.NextClip(count, last, (step * 0.37) % 1)
			assert(clip >= 1 and clip <= count and clip ~= last, `{clip} after {last or 0}`)
			seen[clip] = true
			last = clip
		end
		same(#seen, count)
	end
	assert(Rules.NextClip(3, nil, 1) == 3 and Rules.NextClip(3, 3, 1) <= 2)
end)

-- A loudspeaker the size of a coin plays next to nothing below 300 Hz or so. Recordings of
-- blows have most of what is higher up in them when they are not slowed below half.
test("what the kaiju does can be made out without any bass", function()
	for _, name in
		{ "Footstep", "SmashHit", "SmashFinish", "Slam", "Land", "TimberLand", "Collapse" }
	do
		local isClear = false
		for index, layer in Sfx.Definitions[name].layers do
			isClear = isClear or index <= 3 and layer.speed.Min >= 0.46 and layer.volume >= 0.5
		end
		assert(isClear, name)
	end
end)

test("each warning is its own, and the personal one is over quickly", function()
	local shapes = {} :: { [string]: string }
	for _, name in
		{ "Alarm", "Danger", "BadNews", "CoreCritical", "LastStand", "LastMinute", "ClockTick" }
	do
		local parts = {}
		for _, layer in Sfx.Definitions[name].layers do
			local source = layer.assets[1]
			local asset = if type(source) == "table" then source.asset else source
			table.insert(parts, `{asset}@{layer.speed.Min}+{layer.delay or 0}`)
		end
		local shape = table.concat(parts, " ")
		assert(not shapes[shape], `{name} is {shapes[shape]}`)
		shapes[shape] = name
	end
	for _, layer in Sfx.Definitions.Danger.layers do
		assert((layer.delay or 0) + layer.length <= 1, "it would be over first")
	end
end)

-- How loud ------------------------------------------------------------------------------

-- The loudest moment (LUFS, momentary) of each recording from where it is played, measured
-- with ffmpeg's ebur128 on 2026-12-27.
local MEASURED: { [string]: number } = {
	["9112812185@0.2"] = -13.5,
	["9113073742@2.4"] = -13.4,
	["9113176321@0"] = -11.2,
	["9113176384@0"] = -11.4,
	["9113176480@0"] = -11.2,
	["9113604075@0"] = -17.6,
	["9113604121@0"] = -28.4,
	["9113966327@0"] = -6.8,
	["9113980319@0"] = -16.5,
	["9113980507@0.55"] = -13.3,
	["9113980507@5.1"] = -10.8,
	["9113980512@0"] = -12.3,
	["9114221752@0"] = -11.1,
	["9114224721@0"] = -10.4,
	["9114361755@0.03"] = -12.9,
	["9114363398@0.02"] = -16.3,
	["9114524356@0.2"] = -14.7,
	["9114590265@0"] = -21.3,
	["9114776377@2"] = -22.8,
	["9116272374@0"] = -7.3,
	["9116277062@0"] = -5.6,
	["9116277954@0"] = -6.5,
	["9116302323@0.05"] = -15.7,
	["9116302511@0.1"] = -13,
	["9116546593@0.2"] = -10.4,
	["9116546968@0.2"] = -8.9,
	["9116638410@1"] = -15.1,
	["9116892199@0.3"] = -12.4,
	["9117114723@0"] = -22.3,
	["9117876319@0.36"] = -10.2,
	["9117876706@0.12"] = -9.4,
	["9118614998@0.16"] = -10.1,
	["9118617328@0"] = -8.3,
	["9118617342@0"] = -9.2,
	["9118617344@0"] = -7.8,
	["9118770617@0"] = -20,
	["9118792577@0.2"] = -14.4,
	["9118792593@0.19"] = -14.9,
	["9118793089@0.2"] = -14.4,
	["9118795907@0.14"] = -14.5,
	["9118795909@0.15"] = -14.4,
	["9119414082@0.9"] = -20.4,
	["9119661508@0.12"] = -13.7,
	["9119661511@0.1"] = -13.7,
	["9119845261@0"] = -26,
	["9120021237@6.4"] = -13.1,
	["9120021794@0.2"] = -16.2,
	["9120387061@0.6"] = -12.7,
	["9120479801@0"] = -3,
	["9120479831@0.4"] = -4.1,
	["9120549564@1"] = -17.3,
	["9120559990@1"] = -16.7,
	["9120610532@0"] = -15.8,
	["9125404769@0"] = -13.7,
	["9125404774@0"] = -14.3,
	["9125445726@0.7"] = -9.6,
	["9125466463@0.02"] = -15.5,
	["9125466992@0.02"] = -14.6,
	["9125467223@0.04"] = -13.5,
	["9125484367@0"] = -14.1,
	["9125484743@0"] = -12.1,
	["9125486009@8.2"] = -10.9,
	["9125667610@1.1"] = -10.9,
	["9125693640@0.95"] = -20.8,
	["9125738421@0.8"] = -23.1,
	["9126009951@0.12"] = -15.6,
	["9126010171@0.24"] = -15.2,
	["9126073001@0.12"] = -23,
	["9126073026@0.12"] = -22.9,
	["9126073318@0.1"] = -16.6,
	["9126210253@0"] = -23.2,
	["9126210261@0"] = -22.9,
	["9126210358@0"] = -24,
	["rbxasset://sounds/impact_explosion_03.mp3@0"] = -11,
	["rbxasset://sounds/impact_water.mp3@0"] = -14,
}

local function power(source: any, volume: number): number
	local asset, from, gain = source, 0, 1
	if type(source) == "table" then
		asset, from, gain = source.asset, source.from, source.gain
	end
	local id = string.gsub(asset, "rbxassetid://", "")
	local measured = MEASURED[string.format("%s@%g", id, from)]
	assert(measured, `{asset} from {from} has not been measured`)
	return 10 ^ ((measured + 20 * math.log10(math.min(3, volume * gain))) / 10)
end

local function loudness(name: string): number
	local sum = 0
	for _, layer in Sfx.Definitions[name].layers do
		local layered = 0
		for _, source in layer.assets do
			layered += power(source, layer.volume) / #layer.assets
		end
		sum += layered
	end
	return 10 * math.log10(sum)
end

test("what a player does is above what threatens them, and that above the rest", function()
	local OWN =
		{ "SmashHit", "SmashFinish", "Slam", "Quake", "CoreHit", "Thunder", "RamHit", "KaijuDown" }
	local THREATS = { "HeavyCannon", "AutoCannon", "Cannon", "Rocket", "BigExplosion", "Flak" }
	local REST = { "SmallCollapse", "Crunch", "Bump", "Splash", "WorksClank", "Wings", "Bullet" }
	local function ends(names: { string }): (number, number)
		local low, high = math.huge, -math.huge
		for _, name in names do
			low, high = math.min(low, loudness(name)), math.max(high, loudness(name))
		end
		return low, high
	end
	local own = ends(OWN)
	local _, threat = ends(THREATS)
	local _, rest = ends(REST)
	assert(own > threat, `{own} and {threat}`)
	assert(threat > rest + 3, `{threat} and {rest}`)
end)

test("no effect is far louder than the biggest thing there is", function()
	local most = loudness("CoreDestroyed")
	for name in Sfx.Definitions do
		assert(loudness(name) <= most, `{name} is {loudness(name)}`)
	end
end)

test("music and places stay well below the effects", function()
	for _, group in { Beds.Music, Beds.Places, Beds.Cues } do
		for name, piece in group do
			local volume = Rules.VolumeFor(piece.measured, piece.wanted)
			local real = piece.measured + 20 * math.log10(volume)
			assert(math.abs(real - piece.wanted) < 0.1, `{name} cannot be that loud`)
			assert(piece.wanted <= -20 and piece.wanted >= -55, name)
		end
	end
	for name, piece in Beds.Places do
		assert(piece.wanted < Beds.Music.Calm.wanted, name)
	end
end)

test("the big moments have something low in them, and three layers", function()
	local LOW = { "9119661511", "9119661508", "9125484367", "9125484743" }
	for _, name in
		{
			"SmashHit",
			"SmashFinish",
			"Slam",
			"Quake",
			"CoreHit",
			"Collapse",
			"CoreDestroyed",
			"Evolve",
			"TimberLand",
			"RamHit",
			"KaijuDown",
		}
	do
		local layers = Sfx.Definitions[name].layers
		assert(#layers >= 3, name)
		local isLow = false
		for index = 1, 2 do
			for _, source in layers[index].assets do
				local asset = if type(source) == "table" then source.asset else source
				for _, id in LOW do
					isLow = isLow or string.find(asset, id, 1, true) ~= nil
				end
			end
		end
		assert(isLow, `{name} has none that is always played`)
	end
	for name in Sfx.Ranks do
		assert(Sfx.Definitions[name], `there is no {name}`)
	end
end)

test("every recording is in the asset register, from one of the two publishers", function()
	local register = fs.readFile("assets/ASSET_REGISTER.md")
	local count = 0
	for _, path in { "src/client/Effects/Sfx.luau", "src/client/Effects/SoundBeds.luau" } do
		local source = fs.readFile(path)
		for id in string.gmatch(source, '[%("/](%d%d%d%d%d%d%d%d%d%d+)') do
			local line = string.match(register, "\n| `" .. id .. "` |[^\n]*")
			assert(line, `{id} is not in the register`)
			assert(
				string.find(line, "ProSoundEffects", 1, true)
					or string.find(line, "APMOfficial", 1, true),
				line
			)
			count += 1
		end
	end
	assert(count > 80, `only {count} were found`)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
