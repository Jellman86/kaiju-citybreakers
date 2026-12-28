--!strict

-- Standalone Lune tests for the sea coming through a dome (FloodRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/flood_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local Rules = luau.load(fs.readFile("src/shared/FloodRules.luau"), {
	debugName = "FloodRules",
	environment = { Vector3 = Vector3 } :: { [string]: any },
})()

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

local CENTER = Vector3.new(20900, 34, -2110)
local RADIUS = 410
local function around(degrees: number, out: number): Vector3
	return CENTER + CFrame.Angles(0, math.rad(degrees), 0).LookVector * out
end

test("each piece of glass is where the dome draws it", function()
	for sector = 1, Rules.Sectors do
		local drawn = CFrame.Angles(0, (sector - 1) * math.pi * 2 / Rules.Sectors, 0).LookVector
		assert((Rules.SectorOut(sector) - drawn).Magnitude < 0.001)
		local found = Rules.SectorsAt(CENTER, RADIUS, CENTER + drawn * RADIUS)
		assert(#found == 1 and found[1] == sector, `piece {sector}`)
	end
end)

test("the glass only breaks near a kaiju, and never without one of its pieces", function()
	for degrees = 0, 359, 3 do
		assert(#Rules.SectorsAt(CENTER, RADIUS, around(degrees, 300)) == 0)
		assert(#Rules.SectorsAt(CENTER, RADIUS, around(degrees, 480)) == 0)
		local pieces = #Rules.SectorsAt(CENTER, RADIUS, around(degrees, 400))
		assert(pieces == 1 or pieces == 2, `{pieces} pieces at {degrees}`)
	end
	assert(#Rules.SectorsAt(CENTER, RADIUS, CENTER) == 0)
end)

local DOME = { center = CENTER, radius = RADIUS, height = 300 }

test("the rush gets to the far side of the city, and nowhere outside the glass", function()
	local breach = Rules.Breach(DOME, around(37, 420))
	assert((breach - around(37, RADIUS)).Magnitude < 0.01)
	assert(Rules.Rush(DOME, 0) == 0)
	local last = Rules.Rush(DOME, Rules.RushSeconds)
	for degrees = 0, 355, 5 do
		for _, out in { 0, 200, 400 } do
			local at = around(degrees, out)
			assert(Rules.IsInside(DOME, at))
			assert((at - breach).Magnitude <= last + 0.01, `never got to {degrees}, {out}`)
		end
		assert(not Rules.IsInside(DOME, around(degrees, 415)))
	end
	assert(not Rules.IsInside(DOME, CENTER + Vector3.new(0, 301, 0)))
	assert(not Rules.IsInside(DOME, CENTER + Vector3.new(300, 280, 0)))
end)

test("it is strongest at the hole and spent on the far side", function()
	local last = math.huge
	for distance = 0, RADIUS * 2, 20 do
		local strength = Rules.Strength(DOME, distance)
		assert(strength > 0 and strength <= 1 and strength < last)
		last = strength
	end
	assert(Rules.Strength(DOME, 0) == 1 and last < 0.15)
	-- Somebody in the middle of the city is swept off their feet, somebody at the back not.
	assert(Rules.Strength(DOME, RADIUS) > Rules.Harmless)
	assert(Rules.Strength(DOME, RADIUS * 1.7) < Rules.Harmless)
end)

test("it pushes away from the hole, along the ground", function()
	local breach = Rules.Breach(DOME, around(0, RADIUS))
	for degrees = 5, 355, 10 do
		local at = around(degrees, 250) + Vector3.new(0, 60, 0)
		local push = Rules.Push(DOME, breach, at)
		assert(push.Y == 0 and math.abs(push.Magnitude - 1) < 0.001)
		assert(push:Dot(at - breach) > 0)
	end
	-- Right in the hole it goes in.
	assert(Rules.Push(DOME, breach, breach):Dot(CENTER - breach) > 0)
end)

test("the dome fills to the top and stays full", function()
	local last = -1
	for seconds = 0, Rules.FillSeconds, 0.25 do
		local level = Rules.Level(DOME, seconds)
		assert(level > last)
		last = level
	end
	assert(last == DOME.height)
	assert(Rules.Level(DOME, 500) == DOME.height)
	assert(Rules.Width(DOME, 0) == RADIUS and Rules.Width(DOME, DOME.height) == 0)
end)

test("the glass is a roof for whoever is outside, but not where it is broken", function()
	local outside = CENTER + Vector3.new(0, 60, RADIUS * 3)
	assert(
		math.abs(
			(Rules.RoofAt(DOME, outside, CENTER.X, CENTER.Z, {}) :: number)
				- (CENTER.Y + DOME.height)
		) < 0.01
	)
	assert(Rules.RoofAt(DOME, outside, CENTER.X + RADIUS * 1.01, CENTER.Z, {}) == nil)
	-- Under it there is only the city to fly into.
	local inside = CENTER + Vector3.new(0, 60, 40)
	assert(Rules.RoofAt(DOME, inside, CENTER.X, CENTER.Z, {}) == nil)
	for sector = 1, Rules.Sectors do
		local at = CENTER + Rules.SectorOut(sector) * RADIUS * 0.8
		assert(Rules.RoofAt(DOME, outside, at.X, at.Z, {}))
		assert(Rules.RoofAt(DOME, outside, at.X, at.Z, { sector }) == nil)
		assert(Rules.RoofAt(DOME, outside, at.X, at.Z, { sector % Rules.Sectors + 1 }))
	end
end)

test("nobody is hurt by it", function()
	assert(Rules.Scratch <= 2)
	assert(Rules.MostOfHealth < 1)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
