--!strict

-- Standalone Lune tests for the treasures (TreasureRules, TreasureWords), for hanging on a
-- kaiju's back (ClimbRules), and for the light of the special places (PlaceMoods).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/treasures_and_climbing.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

local function load(path: string, modules: { [string]: any }): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			Vector3 = Vector3,
			CFrame = roblox.CFrame,
			Color3 = roblox.Color3,
			NumberRange = roblox.NumberRange,
			script = {
				Parent = setmetatable({}, {
					__index = function(_, name)
						return name
					end,
				}),
			},
			require = function(name: any): any
				return modules[name]
			end,
		} :: { [string]: any },
	})()
end

local WorldPlan = require("./support/plan")()
local TreasureRules = load("src/shared/TreasureRules.luau", {})
local TreasureWords = load("src/shared/TreasureWords.luau", { TreasureRules = TreasureRules })
local ClimbRules = load("src/shared/ClimbRules.luau", {})
local PlaceMoods = load("src/client/World/PlaceMoods.luau", {})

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

local STEP = 0.2
local function secondsFor(seconds: number): number
	local share, clock = 0, 0
	while share < 1 and clock < 60 do
		share = TreasureRules.Advance(share, true, false, seconds, STEP)
		clock += STEP
	end
	return clock
end

test("two treasures on every map, one to hold and one that follows", function()
	local kinds: { [string]: { [string]: number } } = {}
	for _, place in WorldPlan.WildPlaces do
		if place.prize then
			local on = kinds[place.region] or {}
			on[place.prize] = (on[place.prize] or 0) + 1
			kinds[place.region] = on
		end
	end
	for _, region in { "island", "deep", "moon" } do
		assert(kinds[region] and kinds[region].Weapon == 1 and kinds[region].Helper == 1, region)
	end
end)

test("each has something of its own for both sides, in few enough words", function()
	local seen: { [string]: string } = {}
	for _, place in WorldPlan.WildPlaces do
		if not place.prize then
			continue
		end
		local prizes = TreasureRules.PrizesOf(place.id)
		assert((prizes.weapon ~= nil) == (place.prize == "Weapon"), `{place.id}: weapon`)
		assert((prizes.helper ~= nil) == (place.prize == "Helper"), `{place.id}: helper`)
		for _, side in { "Kaiju", "Commander" } do
			local words = TreasureWords.For(place.id, side)
			assert(words and #words.name > 0 and #words.name <= 16, `{place.id} {side}: name`)
			assert(#words.does > 0 and #words.does <= 56, `{place.id} {side}: {words.does}`)
			-- Giants are the same on every map; nothing else is.
			if words.name ~= "GIANT" then
				assert(not seen[words.name], `{words.name} twice`)
				seen[words.name] = place.id
			end
		end
	end
end)

test("getting one takes a few seconds, and is undone more slowly than it is done", function()
	assert(math.abs(secondsFor(TreasureRules.KaijuSeconds) - TreasureRules.KaijuSeconds) < 0.5)
	assert(
		math.abs(secondsFor(TreasureRules.CommanderSeconds) - TreasureRules.CommanderSeconds) < 0.5
	)
	local half = 0.5
	assert(TreasureRules.Advance(half, true, true, 5, STEP) == half, "contested, it stands still")
	local lost = half - TreasureRules.Advance(half, false, false, 5, STEP)
	local won = TreasureRules.Advance(half, true, false, 5, STEP) - half
	assert(lost > 0 and lost < won, "as fast lost as won")
	assert(TreasureRules.Advance(0, false, false, 5, STEP) == 0)
	assert(TreasureRules.Advance(1, true, false, 5, STEP) == 1)
end)

local function ends(fields: { [string]: any }): string?
	local state = { fit = true, heldFor = 3, shaken = false, letGo = false }
	for name, value in fields do
		(state :: any)[name] = value
	end
	return ClimbRules.Ends(state)
end

test("a climb ends when it should, and not by accident", function()
	assert(ends({}) == nil)
	assert(ends({ fit = false }) == "Over")
	assert(ends({ shaken = true }) == "Shaken")
	assert(ends({ letGo = true }) == "LetGo")
	assert(ends({ heldFor = ClimbRules.HoldSeconds }) == "Tired")
	-- The blow that was already on its way, and the thumb still on the jetpack.
	assert(ends({ heldFor = 0.2, shaken = true }) == nil)
	assert(ends({ heldFor = 0.2, letGo = true }) == nil)
	assert(ends({ heldFor = 0.2, fit = false }) == "Over")
	-- Nor is that press kept for later (ClimbService).
	assert(not ClimbRules.CanLetGo(0.2) and ClimbRules.CanLetGo(ClimbRules.SettleSeconds))
	assert(ClimbRules.AiPatience.Max < ClimbRules.HoldSeconds, "the computer never throws them off")
end)

test(
	"hanging on long enough sets a bomb, and the kaiju has time to do something about it",
	function()
		assert(not ClimbRules.HasSet(ClimbRules.SetSeconds - 0.1, false), "too soon")
		assert(ClimbRules.HasSet(ClimbRules.SetSeconds, false))
		assert(not ClimbRules.HasSet(ClimbRules.SetSeconds, true), "there is one on it already")
		-- A jump and a smash take about a second and a half, after the one it takes to see it.
		assert(ClimbRules.SetSeconds >= 3.5, "nobody could shake them off in that time")
		-- Whoever stays is still there when it goes off, and goes with it.
		assert(ClimbRules.HoldSeconds > ClimbRules.SetSeconds + ClimbRules.FuseSeconds)
		assert(ClimbRules.FuseSeconds >= 2, "there is no time to jump clear")
		local patience = ClimbRules.AiPatience
		local inTime = (ClimbRules.SetSeconds - patience.Min) / (patience.Max - patience.Min)
		assert(inTime > 0.2 and inTime < 0.5, `the computer is in time {inTime} of the time`)
		assert(ClimbRules.BombShare <= 0.03 and ClimbRules.BombRestSeconds >= 20)
	end
)

test("hopping on and off again feeds nobody", function()
	local hold, again = ClimbRules.PayHoldSeconds, ClimbRules.PayAgainSeconds
	assert(ClimbRules.IsWorthPaying(hold, math.huge) and ClimbRules.IsWorthPaying(3, again))
	assert(not ClimbRules.IsWorthPaying(hold - 0.1, math.huge), "off before they were on")
	assert(not ClimbRules.IsWorthPaying(3, again - 1), "the same one again at once")
	-- Whoever is thrown off in time was always worth something the first time.
	assert(hold > ClimbRules.SettleSeconds and hold < ClimbRules.SetSeconds / 2)
end)

test("nobody hangs in front of what they came to shoot, or on top of each other", function()
	for _, size in { Vector3.new(6, 6, 4), Vector3.new(14, 12, 6), Vector3.new(26, 20, 9) } do
		local places = {}
		for hold = 1, ClimbRules.Holds do
			local at = ClimbRules.Place(hold, size).Position
			assert(
				math.abs(at.X) > size.X / 2 + 1 or math.abs(at.Y) > size.Y / 2 + 1,
				`hold {hold} is over the glow`
			)
			assert(at.Z > size.Z / 2, `hold {hold} is inside the kaiju`)
			for other, before in places do
				assert((at - before).Magnitude > 3, `holds {other} and {hold} are the same`)
			end
			table.insert(places, at)
		end
	end
end)

test("every special place has a light of its own, and one a tablet can draw", function()
	local tints: { [string]: string } = {}
	for _, place in WorldPlan.WildPlaces do
		local mood = PlaceMoods.For(place.id)
		assert(mood, `{place.id} has no mood`)
		assert(mood.sun > 0.3 and mood.sun < 1.5, `{place.id}: {mood.sun} of the sun`)
		assert(#mood.lamps >= 2 and #mood.lamps <= 6, `{place.id}: {#mood.lamps} lamps`)
		assert(#mood.shafts <= 5 and #mood.motes <= 3, `{place.id} is too much to draw`)
		for _, lamp in mood.lamps do
			assert(lamp.range <= 60, `{place.id}: a light reaches no further than 60`)
			assert(lamp.at.Magnitude < place.flat + 60, `{place.id}: a lamp is far out`)
		end
		local rate = 0
		for _, motes in mood.motes do
			rate += motes.rate
		end
		assert(rate <= 20, `{place.id}: {rate} motes a second`)
		local key = tostring(mood.ambient)
		assert(not tints[key], `{place.id} has the light of {tints[key]}`)
		tints[key] = place.id
	end
end)

test("the light turns over on the way in, and is itself again outside", function()
	for _, place in WorldPlan.WildPlaces do
		local function at(share: number, height: number): number
			return PlaceMoods.Within(place.flat, Vector3.new(place.flat * share, height, 0))
		end
		assert(at(0, 5) == 1 and at(0.9, 5) == 1, `{place.id}: not itself in the middle`)
		assert(at(2.2, 5) == 0 and at(0, 500) == 0, `{place.id}: it follows you home`)
		local before = 1
		for step = 9, 22 do
			local now = at(step / 10, 5)
			assert(now <= before, `{place.id}: brighter further out`)
			before = now
		end
	end
end)

test("no beat goes dark for good or brighter than it can", function()
	for _, beat in { "Steady", "Breathe", "Heart", "Flicker", "Blink", "Dying", "Wave", "Chase" } do
		local low, high = math.huge, -math.huge
		for step = 0, 4000 do
			local level = PlaceMoods.BeatAt(beat, step * 0.05, 0.3, 0.4)
			low, high = math.min(low, level), math.max(high, level)
		end
		assert(low >= 0 and high <= 1.001, `{beat}: {low} to {high}`)
		assert(high > 0.7, `{beat} never lights up`)
	end
end)

print(`\nSummary: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
