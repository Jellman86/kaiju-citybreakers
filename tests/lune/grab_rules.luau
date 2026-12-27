--!strict

-- What a kaiju can pick up besides a car, and how whoever it holds gets out (GrabRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/grab_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local function shared(name: string, needs: any): any
	return luau.load(fs.readFile(`src/shared/{name}.luau`), {
		debugName = name,
		environment = {
			math = math,
			table = table,
			string = string,
			type = type,
			tonumber = tonumber,
			Vector3 = Vector3,
			script = { Parent = { CarryRules = "CarryRules" } },
			require = function()
				return needs
			end,
		} :: { [string]: any },
	})() :: any
end
local CarryRules = shared("CarryRules", nil)
local GrabRules = shared("GrabRules", CarryRules)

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

local v3 = Vector3.new
local FEET = v3(100, 20, 100)
local AHEAD = v3(0, 0, -1)

local function at(kind: string, offset: any, crewed: boolean?): any
	return { kind = kind, position = FEET + offset, crewed = crewed }
end
local function score(kind: string, offset: any, crewed: boolean?): number?
	return GrabRules.Score(FEET, AHEAD, at(kind, offset, crewed), 1)
end
local function facts(changes: any): any
	local all = { kind = "Tank", young = false, now = 100 } :: any
	for key, value in changes do
		all[key] = value
	end
	return all
end
local function hold(changes: any): any
	local all = {
		kaijuFit = true,
		thingFit = true,
		hurt = 0,
		struck = false,
		wriggles = 0,
		heldFor = 1,
		holdFor = GrabRules.HoldSeconds,
	} :: any
	for key, value in changes do
		all[key] = value
	end
	return all
end

test("at the same spot, somebody comes before a vehicle and a vehicle before a car", function()
	local spot = v3(10, 0, -30)
	local somebody = assert(score("Commander", spot))
	local tank = assert(score("Tank", spot))
	local car = assert(score("Car", spot))
	assert(somebody < tank and tank < car)
	-- A driver is somebody, whatever is round them.
	assert(score("Buggy", spot, true) == somebody)
	-- A car is judged as it always was.
	assert(car == CarryRules.Score(FEET, AHEAD, FEET + spot))
end)

test("what is much nearer wins, however dull it is", function()
	local car = assert(score("Car", v3(0, 0, -22)))
	assert(car < assert(score("Tank", v3(0, 0, -60))))
	assert(car < assert(score("Commander", v3(0, 0, -62))))
	-- And so does what is in the middle of the view.
	assert(assert(score("Tank", v3(0, 0, -40))) < assert(score("Commander", v3(40, 0, 0))))
end)

test("nothing behind it or past its arm can be taken", function()
	assert(score("Tank", v3(0, 0, 40)) == nil)
	assert(score("Commander", v3(0, 0, -CarryRules.Reach - 1)) == nil)
	assert(score("Commander", v3(0, 0, -CarryRules.Reach + 1)) ~= nil)
end)

test("a helicopter has to be low enough, and a tank on the ground", function()
	assert(score("Helicopter", v3(0, GrabRules.RiseReach - 1, -20)) ~= nil)
	assert(score("Helicopter", v3(0, GrabRules.RiseReach + 1, -20)) == nil)
	assert(score("Tank", v3(0, GrabRules.GroundReach + 1, -20)) == nil)
	-- Down in a hole.
	assert(score("Commander", v3(0, -GrabRules.GroundReach - 1, -20)) == nil)
	-- A bigger kaiju reaches higher.
	local high = at("Helicopter", v3(0, GrabRules.RiseReach + 8, -20))
	assert(GrabRules.CanReach(FEET, high, 1.2, 0) and not GrabRules.CanReach(FEET, high, 1, 0))
end)

test("the server allows for what moved on, and no more than that", function()
	local away = at("Tank", v3(0, 0, -CarryRules.Reach - 20))
	assert(not GrabRules.CanReach(FEET, away, 1, 0))
	assert(GrabRules.CanReach(FEET, away, 1, CarryRules.ReachSlack))
	local far = at("Tank", v3(0, 0, -CarryRules.Reach - CarryRules.ReachSlack - 1))
	assert(not GrabRules.CanReach(FEET, far, 1, CarryRules.ReachSlack))
end)

test("a kaiju that has not evolved lifts anything but a tank", function()
	assert(GrabRules.Problem(facts({ young = true })) == "too_heavy")
	assert(GrabRules.Problem(facts({ young = false })) == nil)
	for _, kind in { "Commander", "Buggy", "Helicopter" } do
		assert(GrabRules.Problem(facts({ kind = kind, young = true })) == nil, kind)
	end
end)

test("nobody is taken twice in a row, or as they arrive, or from indoors", function()
	assert(GrabRules.Problem(facts({ restsUntil = 101 })) == "resting")
	assert(GrabRules.Problem(facts({ restsUntil = 100 })) == nil)
	assert(GrabRules.Problem(facts({ inside = true })) == "inside")
	assert(GrabRules.Problem(facts({ shielded = true })) == "shielded")
	assert(GrabRules.Problem(facts({ held = true })) == "held")
	assert(GrabRules.RestSeconds >= 20 and GrabRules.NewSeconds >= 5)
end)

test("a time that is not a time does not rest anything", function()
	assert(GrabRules.RestsUntil(12) == 12)
	for _, other in { "12", {}, 0 / 0, true } :: { any } do
		assert(GrabRules.RestsUntil(other) == nil)
	end
	assert(GrabRules.RestsUntil(nil) == nil)
end)

test("the hand rests longer after something big, and after anybody", function()
	assert(GrabRules.Cooldown("Car") == CarryRules.CooldownSeconds)
	assert(GrabRules.Cooldown("Building") == CarryRules.CooldownSeconds)
	assert(GrabRules.Cooldown("Buggy") == CarryRules.CooldownSeconds)
	for _, kind in { "Tank", "Helicopter", "Commander" } do
		assert(GrabRules.Cooldown(kind) == GrabRules.BigCooldownSeconds, kind)
	end
	assert(GrabRules.Cooldown("Buggy", true) == GrabRules.BigCooldownSeconds)
	assert(GrabRules.BigCooldownSeconds > CarryRules.CooldownSeconds)
end)

test("a hold ends by itself with a throw, and not a moment before", function()
	assert(GrabRules.Ends(hold({})) == nil)
	assert(GrabRules.Ends(hold({ heldFor = GrabRules.HoldSeconds - 0.01 })) == nil)
	assert(GrabRules.Ends(hold({ heldFor = GrabRules.HoldSeconds })) == "Thrown")
	assert(GrabRules.Ends(hold({ heldFor = 1.5, holdFor = GrabRules.AiHoldSeconds })) == "Thrown")
	-- What has nobody in it can be carried somewhere first.
	assert(GrabRules.HoldFor(true) == GrabRules.HoldSeconds)
	assert(GrabRules.HoldFor(false) == GrabRules.EmptyHoldSeconds)
	assert(GrabRules.EmptyHoldSeconds > GrabRules.HoldSeconds)
end)

test("the others can shoot somebody free, and they can wriggle out", function()
	assert(GrabRules.Ends(hold({ hurt = GrabRules.FreeDamage - 1 })) == nil)
	assert(GrabRules.Ends(hold({ hurt = GrabRules.FreeDamage })) == "Freed")
	assert(GrabRules.Ends(hold({ struck = true })) == "Freed")
	assert(GrabRules.Ends(hold({ wriggles = GrabRules.WrigglePresses - 1 })) == nil)
	assert(GrabRules.Ends(hold({ wriggles = GrabRules.WrigglePresses })) == "Wriggled")
	-- Freed at the last moment is freed, not thrown.
	assert(GrabRules.Ends(hold({ struck = true, heldFor = 9 })) == "Freed")
end)

test("nothing is thrown by a kaiju that is down, or once it is gone", function()
	for _, gone in { "kaijuFit", "thingFit" } do
		for _, more in { {}, { heldFor = 9 }, { struck = true }, { wriggles = 20 } } :: { any } do
			local ended = hold(more)
			ended[gone] = false
			assert(GrabRules.Ends(ended) == "Over", gone)
		end
	end
end)

test("eight presses fit into the time there is, for a ten year old", function()
	-- Six presses a second is about what a thumb on a button manages.
	assert(GrabRules.WrigglePresses / 6 < GrabRules.HoldSeconds - CarryRules.LiftSeconds)
	assert(GrabRules.WrigglePresses * GrabRules.WriggleGap < 1)
end)

test("a tank does the most where it lands, and everything more than a car", function()
	local tank = GrabRules.Loads.Tank
	for kind, load in GrabRules.Loads do
		assert(load.damage > CarryRules.Damage and load.damage <= tank.damage, kind)
		assert(load.splash > CarryRules.Splash and load.splash <= tank.splash, kind)
		assert(load.structures >= CarryRules.Structures, kind)
		assert(load.turretDamage > CarryRules.TurretDamage, kind)
		assert(load.vehicleDamage > CarryRules.VehicleDamage, kind)
		assert(load.humanDamage == CarryRules.HumanDamage, kind)
	end
end)

test("a throw comes down where it was worked out to", function()
	local from, to, gravity, seconds = v3(0, 60, 0), v3(120, 5, -90), 110, 1.4
	local velocity = (to - from) / seconds + v3(0, gravity * seconds / 2, 0)
	assert((GrabRules.Along(from, velocity, gravity, 0) - from).Magnitude < 0.001)
	assert((GrabRules.Along(from, velocity, gravity, seconds) - to).Magnitude < 0.01)
	assert(GrabRules.Along(from, velocity, gravity, seconds / 2).Y > to.Y)
	assert(GrabRules.Tumble("Tank", 0) == 0)
	assert(GrabRules.Tumble("Tank", 1) < GrabRules.Tumble("Buggy", 1))
end)

test("a name comes back as what it was made from", function()
	local somebody = assert(GrabRules.Parse(GrabRules.CommanderId(-3)))
	assert(somebody.what == "Commander" and tonumber(somebody.id) == -3)
	local vehicle = assert(GrabRules.Parse(GrabRules.VehicleId("hub_City:1_Recon")))
	assert(vehicle.what == "Vehicle" and vehicle.id == "hub_City:1_Recon")
	local building = assert(GrabRules.Parse(GrabRules.StructureId("CentralCity_B_12")))
	assert(building.what == "Structure" and building.id == "CentralCity_B_12")
	local chunk = assert(GrabRules.Parse(GrabRules.ChunkId("Tower:4", 12)))
	assert(chunk.what == "Chunk" and chunk.id == "Tower:4" and chunk.index == 12)
end)

test("a made-up name is nothing", function()
	local junk = {
		"",
		"C",
		"C:",
		"X:1",
		"V1",
		"M:tower",
		"M:123:tower",
		"M:1:",
		string.rep("V:", 90),
		7,
		{},
		true,
	} :: { any }
	for _, value in junk do
		assert(GrabRules.Parse(value) == nil, tostring(value))
	end
	assert(GrabRules.Parse(nil) == nil)
end)

test("the computer waits until somebody has stayed, and then a good while", function()
	assert(GrabRules.CloseSince(nil, 30, 10) == 10)
	assert(GrabRules.CloseSince(10, 30, 11) == 10)
	assert(GrabRules.CloseSince(10, GrabRules.AiReach + 1, 11) == nil)
	assert(not GrabRules.AiWants(nil, -1000, 50))
	assert(not GrabRules.AiWants(49, -1000, 50))
	assert(GrabRules.AiWants(48, -1000, 50))
	assert(not GrabRules.AiWants(40, 30, 50))
	assert(GrabRules.AiWants(40, 25, 50))
	assert(GrabRules.AiReach < CarryRules.Reach)
	assert(GrabRules.AiHoldSeconds < GrabRules.HoldSeconds)
end)

test("whoever walks away from the warning is missed", function()
	assert(not GrabRules.AiMisses(FEET, FEET))
	assert(not GrabRules.AiMisses(FEET, FEET + v3(0, 0, GrabRules.AiMissBy - 1)))
	-- Half a second to see it, and then a commander's walk.
	local walked = 16 * (GrabRules.AiWarnSeconds - 0.45)
	assert(GrabRules.AiMisses(FEET, FEET + v3(walked, 0, 0)))
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
