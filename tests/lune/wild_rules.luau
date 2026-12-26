--!strict

-- Standalone Lune tests for who gets what out of the wild places (WildRules), and for
-- what stands in them (WildLayout).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/wild_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local WorldPlan: any = nil
local function load(path: string): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			Vector2 = roblox.Vector2,
			Vector3 = roblox.Vector3,
			CFrame = roblox.CFrame,
			script = { Parent = { WorldPlan = "WorldPlan" } },
			require = function(_name: any): any
				return WorldPlan
			end,
		} :: { [string]: any },
	})()
end

local Vector3 = roblox.Vector3
local WildRules = load("src/shared/WildRules.luau")
WorldPlan = load("src/shared/World/WorldPlan.luau")
local WildLayout = load("src/shared/World/WildLayout.luau")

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

local function secondsFor(advance: (share: number) -> number): number
	local share, seconds = 0, 0
	while share < 1 and seconds < 120 do
		share = advance(share)
		seconds += STEP
	end
	return seconds
end

test("the kaiju is quick about it, and commanders are quicker together", function()
	local kaiju = secondsFor(function(share)
		return WildRules.AdvanceKaiju(share, true, STEP)
	end)
	local times = {}
	for hands = 1, 4 do
		times[hands] = secondsFor(function(share)
			return WildRules.AdvanceCommanders(share, hands, false, STEP)
		end)
	end
	assert(math.abs(kaiju - WildRules.KaijuSeconds) < 0.5, `kaiju takes {kaiju}`)
	assert(math.abs(times[1] - WildRules.CommanderSeconds) < 0.5, `one takes {times[1]}`)
	assert(times[1] > times[2] and times[2] > times[3], "no quicker together")
	assert(times[4] == times[3], "a fourth pair of hands helps")
	assert(times[3] > kaiju, "three commanders beat the kaiju standing in it")
end)

test("a kaiju close by holds commanders up, but undoes nothing", function()
	assert(WildRules.AdvanceCommanders(0.4, 2, true, STEP) == 0.4)
	assert(WildRules.AdvanceCommanders(0.4, 0, false, STEP) < 0.4, "nobody there")
	assert(WildRules.AdvanceKaiju(0.4, false, STEP) < 0.4)
	assert(WildRules.AdvanceKaiju(0, false, STEP) == 0 and WildRules.AdvanceKaiju(1, true, 9) == 1)
end)

test("never the same place twice running, and every place gets its turn", function()
	local ids = { "a", "b", "c" }
	local last: string? = nil
	local seen = {}
	for index = 1, 200 do
		local following = WildRules.Next(ids, last, nil, function(count)
			return index * 7 % count + 1
		end)
		assert(following and following ~= last, "twice running")
		seen[following] = true
		last = following
	end
	assert(seen.a and seen.b and seen.c)
	local function first(_count: number): number
		return 1
	end
	assert(WildRules.Next({ "only" }, "only", "only", first) == "only")
	assert(WildRules.Next({}, nil, nil, first) == nil)
	-- Not on the kaiju's doorstep, unless there is nowhere else.
	assert(WildRules.Next(ids, nil, "a", first) == "b")
	assert(WildRules.Next(ids, "b", "a", first) == "c")
	assert(WildRules.Next({ "a", "b" }, "b", "a", first) == "a")
end)

test("the pay is for the walk: a full cannon for whoever goes, a gun for the rest", function()
	-- Building a cannon and both its upgrades (EconomyContract).
	assert(WildRules.HolderPoints >= 490, "less than a full cannon")
	assert(WildRules.TeamPoints >= 150 and WildRules.TeamPoints < WildRules.HolderPoints / 2)
end)

test("the first one wakes while the shields are up, and can be reached from any lair", function()
	assert(WildRules.FirstAfterSeconds < 45)
	-- Walking across open country, with a fifth more for going round things.
	local speed = 31 * 1.45
	for _, place in WorldPlan.WildPlaces do
		for _, lair in WorldPlan.Lairs do
			if lair.region == place.region then
				local away = (lair.center - place.center) * Vector3.new(1, 0, 1)
				local seconds = away.Magnitude * 1.2 / speed + WildRules.KaijuSeconds
				print(string.format("        %s from %s: %d s", place.id, lair.id, seconds))
				assert(seconds < WildRules.AwakeSeconds, `{place.id} from {lair.id}: {seconds}`)
			end
		end
	end
end)

test("the computer's kaiju goes when it is on its way, and not when it is not", function()
	local function errand(changes: { [string]: any }): any
		local made = {
			toPlace = 500,
			onwards = 900,
			direct = 1200,
			speed = 40,
			secondsAwake = 80,
			secondsLeft = 400,
			healthShare = 1,
			underWay = false,
		} :: { [string]: any }
		for key, value in changes do
			made[key] = value
		end
		return made
	end
	assert(WildRules.IsWorthIt(errand({})), "a short way round")
	assert(not WildRules.IsWorthIt(errand({ secondsAwake = 14 })), "it would be too late")
	assert(not WildRules.IsWorthIt(errand({ secondsLeft = 100 })), "the round is nearly over")
	assert(not WildRules.IsWorthIt(errand({ onwards = 2400 })), "the other side of the map")
	assert(
		WildRules.IsWorthIt(errand({ onwards = 1900, healthShare = 0.4 })),
		"hurt, it goes further"
	)
	assert(
		WildRules.IsWorthIt(errand({ onwards = 1700, underWay = true })),
		"it does not turn back halfway"
	)
end)

test("nothing stands in the ring but flowers, and nothing on the way to it", function()
	for _, place in WorldPlan.WildPlaces do
		local solids = WildLayout.Solids(place)
		local pieces = WildLayout.Pieces(place)
		local lit = 0
		assert(#pieces >= 12, `{place.id} has {#pieces} things in it`)
		for _, piece in pieces do
			lit += if piece.lit then 1 else 0
			local away = (piece.frame.Position - place.center) * Vector3.new(1, 0, 1)
			assert(away.Magnitude < place.flat + 110, `{place.id}: {piece.prop} is far out`)
		end
		assert(lit >= 3, `{place.id} hardly lights up`)
		for _, solid in solids do
			local away = (solid.frame.Position - place.center) * Vector3.new(1, 0, 1)
			local half = if solid.round
				then solid.size.Y / 2
				else math.max(solid.size.X, solid.size.Z) / 2
			assert(
				away.Magnitude - half > WildRules.CommanderRadius,
				`{place.id}: something solid {away.Magnitude - half} from the middle`
			)
		end
	end
end)

test("the server and every player lay a place out the same", function()
	for _, place in WorldPlan.WildPlaces do
		local a, b = WildLayout.Pieces(place), WildLayout.Pieces(place)
		assert(#a == #b)
		for index, piece in a do
			assert(piece.prop == b[index].prop and piece.frame == b[index].frame, place.id)
		end
	end
end)

print(`\nSummary: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
