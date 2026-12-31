--!strict

-- Standalone Lune test: checks that a laser pointer has to be held on the kaiju,
-- that standing still under the bombs hurts, and that dodging them works.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/airstrike.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

local Rules = luau.load(fs.readFile("src/shared/AirstrikeRules.luau"), {
	debugName = "AirstrikeRules",
	environment = { math = math, table = table, Vector3 = Vector3 } :: { [string]: any },
})() :: any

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

local STEP = 0.1
local NORTH = Vector3.new(0, 0, 1)
local STILL = Vector3.new(0, 0, 0)
local KINDS = { "Bombers", "Submarine", "Warship" }
-- As fast as a kaiju runs.
local RUN = 57

-- Shots that hit a kaiju that goes at `speed(seconds)`, counted from the first being let
-- go. Each is settled its warning before it lands, and led by how fast it goes then.
local function hits(kind: string, speed: (number) -> any): number
	local volley = Rules.Volley[kind]
	-- How far from its middle the server counts a kaiju as hit.
	local reach = volley.radius + 11
	local function at(seconds: number): any
		local place = STILL
		for step = 0, math.floor(seconds * 50) - 1 do
			place += speed(step / 50) / 50
		end
		return place
	end
	local count = 0
	for index = 1, volley.shots do
		local offset, leaves = Rules.Shot(kind, index, NORTH)
		local lands = leaves + volley.flight
		local settles = lands - volley.warning
		local spot = at(settles) + Rules.Lead(kind, speed(settles - 0.01)) + offset
		if (spot - at(lands)).Magnitude <= reach then
			count += 1
		end
	end
	return count
end

test("holding it on the kaiju calls the bombers in the time it says", function()
	local progress, seconds = 0, 0
	while progress < 1 do
		progress = Rules.Progress(progress, true, STEP)
		seconds += STEP
	end
	assert(math.abs(seconds - Rules.PaintSeconds) < 0.2, `took {seconds}`)
end)

test("a laser that is on it less than a third of the time never gets there", function()
	local progress = 0
	for step = 1, 600 do
		progress = Rules.Progress(progress, step % 10 < 3, STEP)
		assert(progress < 1, `full after {step} steps`)
	end
end)

test("bombs, missiles and shells are centred on the kaiju", function()
	for _, kind in KINDS do
		local total, shots = STILL, Rules.Volley[kind].shots
		for index = 1, shots do
			total += (Rules.Shot(kind, index, NORTH))
		end
		assert(math.abs(total.X) < 0.01, `{kind} is off to one side`)
		assert(math.abs(total.Z / shots) < 8, `{kind} is long or short`)
	end
end)

test("each part of the world has its own", function()
	assert(Rules.KindIn("island") == "Bombers", "the island")
	assert(Rules.KindIn("deep") == "Submarine", "the deep")
	assert(Rules.KindIn("moon") == "Warship", "the moon")
end)

test("a kaiju that stands still is hit by most of it, and by about as much of each", function()
	for _, kind in KINDS do
		local volley = Rules.Volley[kind]
		local count = hits(kind, function()
			return STILL
		end)
		local hurt = count * volley.kaijuDamage
		-- All nine bombs of a strike used to be dropped, and two of them never reached it.
		assert(count >= volley.shots * 0.75, `{kind}: {count} hit`)
		assert(hurt >= 350 and hurt <= 660, `{kind} does {hurt}`)
	end
end)

test("a big kaiju loses as large a share of its health", function()
	for _, kind in KINDS do
		local volley = Rules.Volley[kind]
		assert(Rules.KaijuDamage(kind, 6000) == volley.kaijuDamage, `{kind}: a small one`)
		for _, most in { 18000, 40000 } do
			local share = Rules.KaijuDamage(kind, most) * volley.shots / most
			assert(math.abs(share - Rules.Worth) < 1e-6, `{kind}: {share} of {most}`)
		end
	end
end)

test("running in a straight line does not get away", function()
	for _, kind in KINDS do
		local count = hits(kind, function()
			return NORTH * RUN
		end)
		assert(count >= Rules.Volley[kind].shots * 0.44, `{kind}: {count} hit`)
	end
end)

test("turning back and forth once the marks appear gets away from most of it", function()
	for _, kind in KINDS do
		local volley = Rules.Volley[kind]
		-- It turns round as each mark appears, or for what comes thick and fast, as soon
		-- as it has run clear of the last.
		local every = math.max(volley.gap, 0.8)
		local count = hits(kind, function(seconds)
			local since = seconds - (volley.flight - volley.warning)
			return NORTH * (if since >= 0 and since // every % 2 == 0 then -RUN else RUN)
		end)
		assert(count <= volley.shots * 0.55, `{kind}: {count} of {volley.shots} hit`)
	end
end)

test("there is always time to run clear of a mark", function()
	for _, kind in KINDS do
		local volley = Rules.Volley[kind]
		assert(volley.warning * RUN > volley.radius + 11, `{kind} cannot be dodged`)
		assert(volley.warning <= volley.flight, `{kind} is settled before it is fired`)
	end
end)

test("the planes are over the kaiju when the bombs land and far off when called", function()
	local over = Rules.Plane(2, STILL, NORTH, 0)
	assert(math.abs(over.X) < 0.01 and math.abs(over.Z) < 0.01, "they miss it")
	local seconds = Rules.InboundSeconds + Rules.Volley.Bombers.flight
	local start = Rules.Plane(2, STILL, NORTH, -seconds)
	assert(start.Magnitude > 1500, `only {start.Magnitude} studs off`)
end)

test("a ship stops far off, side on, in front of whoever called it", function()
	assert(#Rules.Berths("Bombers", STILL, NORTH) == 0, "bombers do not stop")
	for kind, least in { Submarine = 450, Warship = 900 } do
		local berths = Rules.Berths(kind, STILL, NORTH)
		local best = berths[1].place
		assert(best.Unit:Dot(NORTH) > 0.6, `{kind} is not on the screen`)
		for _, berth in berths do
			local flat = Vector3.new(berth.place.X, 0, berth.place.Z)
			assert(flat.Magnitude > least, `{kind} is {flat.Magnitude} studs off`)
			assert(math.abs(flat.Unit:Dot(berth.course)) < 0.01, `{kind} is not side on`)
			assert(math.abs(berth.course.Magnitude - 1) < 0.01, "its course is no direction")
		end
	end
end)

test("a ship comes in, lies still while it fires, and leaves", function()
	for _, kind in { "Submarine", "Warship" } do
		assert(Rules.Along(kind, -Rules.InboundSeconds) < -400, `{kind} is there at once`)
		local _, last = Rules.Shot(kind, Rules.Volley[kind].shots, NORTH)
		for seconds = -Rules.SteadySeconds, last, 0.1 do
			assert(Rules.Along(kind, seconds) == 0, `{kind} moves at {seconds}`)
		end
		assert(Rules.Along(kind, last + 5) > 400, `{kind} stays`)
		-- Sent away while it was still coming, it never jumps.
		local before = Rules.Along(kind, -3, -3)
		for step = 1, 60 do
			local along = Rules.Along(kind, -3 + step * 0.05, -3)
			assert(math.abs(along - before) < 60, `{kind} jumps {along - before}`)
			before = along
		end
	end
end)

test("a hit throws the kaiju on along the bombers' way, whichever side it was on", function()
	for _, offset in { Vector3.new(25, 0, 0), Vector3.new(-25, 0, 0), NORTH * -30, Vector3.zero } do
		local thrown = Rules.Throw(offset, NORTH)
		local seconds = 2 * thrown.Y / 196.2
		local along = thrown:Dot(NORTH) * seconds
		local far = Vector3.new(thrown.X, 0, thrown.Z).Magnitude * seconds
		assert(along > 60 and far < 130, `{far} studs, {along} of them forwards`)
		assert(seconds > 1 and seconds < 1.8, `{seconds} seconds in the air`)
	end
end)

test("only the last torpedo takes the kaiju off its feet, and the others push it", function()
	local shots = Rules.Volley.Submarine.shots
	for index = 1, shots do
		local share, isHard = Rules.ThrowShare("Submarine", index)
		assert(isHard == (index == shots), `torpedo {index}`)
		local seconds = 2 * Rules.Throw(NORTH * 5, NORTH, share).Y / 196.2
		-- On its feet again, with time to hit the next one, before that gets there.
		assert(isHard or seconds < Rules.Volley.Submarine.gap * 0.6, `{seconds} seconds up`)
	end
	local share, isHard = Rules.ThrowShare("Bombers", 1)
	assert(share == 1 and isHard, "bombs throw it")
end)

test("a fist sends a torpedo back, if it is in time and goes the right way", function()
	local bat, from = Rules.Bat, NORTH
	assert(Rules.CanBat("Submarine", bat.Seconds * 0.5, NORTH, from), "in time, and at it")
	assert(not Rules.CanBat("Submarine", bat.Seconds + 0.1, NORTH, from), "too soon")
	assert(not Rules.CanBat("Submarine", -0.05, NORTH, from), "too late")
	assert(not Rules.CanBat("Submarine", 0.3, NORTH * -1, from), "with its back to it")
	assert(not Rules.CanBat("Bombers", 0.3, NORTH, nil), "a fist does nothing to a bomb")
end)

test("a big blow all round knocks away bombs and torpedoes, and never what is light", function()
	assert(Rules.CanBat("Submarine", 0.9) and Rules.CanBat("Bombers", 0.9), "both")
	assert(not Rules.CanBat("Warship", 0.3), "a beam from a warship")
	assert(not Rules.CanBat("Bombers", Rules.Bat.BlowSeconds + 0.1), "long before they land")
end)

test("there is time to see a torpedo, turn round and hit it", function()
	-- From the press to the blow, as in Config.Combat, and what is lost on the way there.
	local fist, lag = 0.48, 0.12
	local volley = Rules.Volley.Submarine
	local window = Rules.Bat.Seconds + fist - (fist + lag)
	assert(window >= 0.6, `only {window} seconds to press`)
	-- The mark is there before the first moment that counts, with time to react.
	assert(volley.flight - Rules.Bat.Seconds - fist > 1.2, "it is hardly on its way")
	assert(volley.warning >= Rules.Bat.BlowSeconds, "it can be hit before it is marked")
end)

test("a submarine takes fewer hits than it fires", function()
	assert(Rules.Bat.Sinks < Rules.Volley.Submarine.shots)
	assert(Rules.SunkCooldownSeconds > Rules.CooldownSeconds)
end)

test("the submarine comes in over the roofs", function()
	for _, berth in Rules.Berths("Submarine", STILL, NORTH) do
		assert(berth.place.Y >= 180, `{berth.place.Y} over the kaiju`)
	end
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
