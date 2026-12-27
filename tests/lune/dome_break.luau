--!strict

-- Standalone Lune tests for what a broken dome does to the cars and to whoever has to
-- swim (DomeDebris, SwimRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/dome_break.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local function load(name: string, required: any?): any
	return luau.load(fs.readFile(`src/shared/{name}.luau`), {
		debugName = name,
		environment = {
			Vector3 = Vector3,
			script = { Parent = { FloodRules = "FloodRules" } },
			require = function()
				return required
			end,
		} :: { [string]: any },
	})()
end
local Flood = load("FloodRules")
local Debris = load("DomeDebris", Flood)
local Swim = load("SwimRules")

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

local MOON = { center = Vector3.new(41000, 30, 900), radius = 436, height = 319, airless = true }
local SEA = { center = Vector3.new(20900, 34, -2110), radius = 436, height = 319 }
local BREACH = MOON.center + Vector3.new(436, 0, 0)
local GRAVITY = 65

local function flights(): { { flight: any, isLost: boolean, from: any } }
	local made = {}
	for _, away in { 20, 200, 500, 800 } do
		for _, across in { -1, 0, 0.9 } do
			for _, isLost in { false, true } do
				local from = BREACH + Vector3.new(-away, 2, across * 90)
				local hole, out = Debris.Hole(MOON, BREACH, across, 0.4)
				table.insert(made, {
					flight = Debris.Fly(MOON, from, hole, out, 70, GRAVITY, isLost),
					isLost = isLost,
					from = from,
				})
			end
		end
	end
	return made
end

test("every car on the moon starts where it stood and leaves through the hole", function()
	for _, each in flights() do
		assert((Debris.At(each.flight, 0) - each.from).Magnitude < 0.01)
		local through = Debris.At(each.flight, each.flight.reach)
		assert((through - each.flight.hole).Magnitude < 0.01)
		assert(math.abs(through.X - BREACH.X) < 0.01)
		assert(math.abs(through.Z - BREACH.Z) <= Debris.HoleHalfWidth + 0.01)
	end
end)

test("it goes on outwards from there, without a jump", function()
	for _, each in flights() do
		local flight = each.flight
		local before = Debris.At(flight, flight.reach - 1e-3)
		local after = Debris.At(flight, flight.reach + 1e-3)
		assert((after - before).Magnitude < 2)
		assert(flight.velocity.X > 90, `{flight.velocity}`)
		assert(Debris.At(flight, flight.reach + 1).X > BREACH.X + 90)
	end
end)

test("it is over in the time the air takes to leave", function()
	for _, each in flights() do
		assert(each.flight.reach <= Flood.LeavingSeconds - Flood.RushSeconds, each.flight.reach)
	end
end)

test("most of them come down outside, and the others go up a long way first", function()
	local furthest = 0
	for _, each in flights() do
		local lands = Debris.Lands(each.flight, MOON.center.Y + 3)
		local place = Debris.At(each.flight, lands)
		assert(math.abs(place.Y - MOON.center.Y - 3) < 0.05)
		if each.isLost then
			local late = Debris.At(each.flight, each.flight.reach + Debris.LostSeconds / 2)
			assert(late.Y > MOON.center.Y + 170, late.Y)
		else
			furthest = math.max(furthest, place.X - BREACH.X)
			assert(place.X > BREACH.X + 150, place.X - BREACH.X)
		end
	end
	assert(furthest < 1100, furthest)
end)

test("cars in the sea come up with the water and stop at the glass", function()
	local middle, edge = SEA.center, SEA.center + Vector3.new(380, 0, 0)
	local before = -1
	for step = 0, 24 do
		local height, isAtGlass = Debris.Float(SEA, middle, step * 0.5, 2.5)
		assert(height >= before and height >= SEA.center.Y + 2.5)
		assert(height < SEA.center.Y + SEA.height)
		assert(isAtGlass == (height > SEA.center.Y + SEA.height - 6) or step == 0)
		before = height
	end
	local side, isAtGlass = Debris.Float(SEA, edge, 12, 2.5)
	assert(isAtGlass and side < SEA.center.Y + 160 and side > SEA.center.Y + 120, side)
	assert(Flood.IsInside(SEA, Vector3.new(edge.X, side + 2.5, edge.Z)))
end)

local AHEAD = Vector3.new(0, 0, -1)
local function looking(degrees: number)
	return Vector3.new(0, math.sin(math.rad(degrees)), -math.cos(math.rad(degrees)))
end

test("the glass between two places is the piece the line goes through", function()
	local middle = SEA.center + Vector3.new(0, 20, 0)
	for sector = 1, Flood.Sectors do
		local out = Flood.SectorOut(sector)
		local far = SEA.center + out * 900 + Vector3.new(0, 40, 0)
		assert(Flood.SectorBetween(SEA, far, middle) == sector, `in through {sector}`)
		assert(Flood.SectorBetween(SEA, middle, far) == sector, `and out through {sector}`)
		-- On past the city and through it: the side it comes to first.
		assert(Flood.SectorBetween(SEA, far, SEA.center - out * 900) == sector, "the near side")
		assert(Flood.SectorBetween(SEA, far, SEA.center + out * 500) == nil, "both outside")
	end
	assert(Flood.SectorBetween(SEA, middle, middle + Vector3.new(60, 10, 0)) == nil, "both inside")
	assert(Flood.SectorBetween(SEA, middle, middle) == nil, "no way at all")
	local over = SEA.center + Vector3.new(0, 900, 0)
	assert(
		Flood.SectorBetween(SEA, over + Vector3.new(-900, 0, 0), over + Vector3.new(900, 0, 0))
			== nil,
		"over the top of it"
	)
end)

test("a swimmer goes the way they look, and an ordinary look is level", function()
	assert(math.abs(Swim.Wanted(AHEAD, looking(-15), false, false).Y) < 0.01)
	assert(Swim.Wanted(AHEAD, looking(-60), false, false).Y < -12)
	assert(Swim.Wanted(AHEAD, looking(40), false, false).Y > 12)
	-- Backwards it is the other way about, and sideways neither.
	assert(Swim.Wanted(-AHEAD, looking(40), false, false).Y < -12)
	assert(math.abs(Swim.Wanted(Vector3.xAxis, looking(40), false, false).Y) < 0.01)
	for _, degrees in { -80, -40, 0, 40, 80 } do
		local speed = Swim.Wanted(AHEAD, looking(degrees), false, false).Magnitude
		assert(math.abs(speed - Swim.Speed) < 0.1, `{degrees}: {speed}`)
	end
end)

test("the button always takes them up, and nothing at all lets them sink slowly", function()
	for _, degrees in { -80, 0, 80 } do
		assert(Swim.Wanted(AHEAD, looking(degrees), true, false).Y >= Swim.RiseSpeed)
	end
	local idle = Swim.Wanted(Vector3.zero, looking(-20), false, false)
	assert(idle.Y < 0 and idle.Y > -5 and idle.X == 0)
end)

test("a swimmer keeps moving for a moment, and never goes past the top", function()
	local velocity = Vector3.new(30, 0, 0)
	velocity = Swim.Step(velocity, Vector3.zero, 100, 0.1)
	assert(velocity.X > 15 and velocity.X < 25)
	local height, speed = 0, Vector3.zero
	for _ = 1, 60 * 12 do
		speed = Swim.Step(speed, Vector3.new(0, Swim.RiseSpeed, 0), 190 - height, 1 / 60)
		height += speed.Y / 60
		assert(height < 190.5, height)
	end
	assert(height > 185)
end)

test("a swimmer is quicker than somebody walking and slower than a kaiju", function()
	assert(Swim.Speed > 16 and Swim.SprintSpeed < 46)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
