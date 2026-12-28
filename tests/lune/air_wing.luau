--!strict

-- A sortie from each kind of airbase, flown out in full: off the ground, in at the kaiju four
-- times, and home (AirWing).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/air_wing.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local LEVEL = Vector3.new(1, 0, 1)
local AirWing = luau.load(fs.readFile("src/shared/AirWing.luau"), {
	debugName = "AirWing",
	environment = setmetatable({ Vector3 = Vector3, CFrame = CFrame }, { __index = _G }) :: any,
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

local STEP = 1 / 20
type Told = {
	seconds: number,
	fired: number,
	phases: { [string]: number },
	slowest: number,
	hardest: number,
	jump: number,
	lowest: number,
	nearest: number,
	furthest: number,
	finished: boolean,
}

local function fly(
	mapId: string,
	berth: number,
	base: any,
	kaiju: (seconds: number) -> any,
	floor: (x: number, z: number) -> number
): Told
	local craft = AirWing.New(mapId, berth, base)
	local told: Told = {
		seconds = 0,
		fired = 0,
		phases = {},
		slowest = math.huge,
		hardest = 0,
		jump = 0,
		lowest = math.huge,
		nearest = math.huge,
		furthest = 0,
		finished = false,
	}
	while told.seconds < 150 do
		told.seconds += STEP
		local target = kaiju(told.seconds)
		local before, facing, phase = craft.position, craft.forward, craft.phase
		AirWing.Step(craft, { base = base, target = target, floor = floor }, STEP)
		told.phases[craft.phase] = (told.phases[craft.phase] or 0) + STEP
		if craft.phase == "Inside" then
			told.finished = true
			break
		end
		local moved = (craft.position - before).Magnitude
		told.jump = math.max(told.jump, moved)
		if phase == craft.phase and phase ~= "Launch" and phase ~= "Land" then
			told.slowest = math.min(told.slowest, moved / STEP)
			local turned = math.acos(math.clamp(craft.forward:Dot(facing), -1, 1))
			told.hardest = math.max(told.hardest, math.deg(turned) / STEP)
			told.lowest =
				math.min(told.lowest, craft.position.Y - floor(craft.position.X, craft.position.Z))
			if target then
				told.nearest = math.min(told.nearest, (craft.position - target).Magnitude)
			end
			told.furthest = math.max(told.furthest, (craft.position - base.Position).Magnitude)
		end
		if target and AirWing.IsLinedUp(craft, target) then
			craft.hasFired = true
			told.fired += 1
		end
		local frame = AirWing.Frame(craft)
		assert(frame.Position.X == frame.Position.X, "it is nowhere")
	end
	return told
end

local function level(): number
	return 0
end

local MAPS = { "island", "deep", "moon" }

for _, mapId in MAPS do
	test(`{mapId}: up, in at the kaiju, and home`, function()
		for berth = 1, 2 do
			for turn = 0, 7 do
				local angle = turn / 8 * math.pi * 2
				local base = CFrame.new(300, 20, -200) * CFrame.Angles(0, angle, 0)
				local kaiju = Vector3.new(-350, 60, 300)
				local told = fly(mapId, berth, base, function()
					return kaiju
				end, function()
					return 20
				end)
				local own = AirWing.Shapes[mapId]
				assert(told.finished, `never came home, {turn}`)
				assert(told.phases.Land, `did not land, {turn}`)
				assert(told.fired >= AirWing.Passes - 1, `fired {told.fired} times, {turn}`)
				assert(told.fired <= AirWing.Passes, `fired {told.fired} times, {turn}`)
				assert(told.slowest > own.speed * 0.9, `{told.slowest} at its slowest`)
				assert(told.hardest < own.turn * 1.7, `turned {told.hardest} degrees a second`)
				assert(told.jump < own.speed * STEP * 2.2, `jumped {told.jump}`)
				assert(told.lowest >= 7.9, `{told.lowest} over the ground`)
				assert(told.nearest < 135, `never nearer than {told.nearest}`)
				if turn == 0 then
					print(
						`        {berth}: {math.round(told.seconds)} s, {told.fired} pairs, as near as {math.round(
							told.nearest
						)}, {math.round(told.furthest)} out`
					)
				end
			end
		end
	end)
end

test("one that walks about is still found", function()
	local base = CFrame.new(0, 0, 0)
	local told = fly("island", 1, base, function(seconds)
		return Vector3.new(
			500 + math.sin(seconds * 0.2) * 230,
			40,
			400 + math.cos(seconds * 0.2) * 230
		)
	end, level)
	assert(told.finished and told.fired >= 3, `fired {told.fired} times`)
end)

test("it goes over a dome and a tower, and not through", function()
	local base = CFrame.new(631, 0, 0)
	local function dome(x: number, z: number): number
		local out = math.sqrt(x * x + z * z) / 466
		return if out < 1 then 341 * math.sqrt(1 - out * out) else 0
	end
	for berth = 1, 2 do
		local craft = AirWing.New("deep", berth, base)
		local deepest = 0
		for _ = 1, 110 / STEP do
			local before, was = craft.position, craft.phase
			AirWing.Step(craft, {
				base = base,
				target = Vector3.new(-200, 40, 610),
				floor = dome,
			}, STEP)
			local moved = (craft.position - before).Magnitude
			assert(was == "Launch" or moved < 14, `jumped {moved} in {was}`)
			if craft.phase == "Inside" then
				break
			elseif craft.phase ~= "Launch" and craft.phase ~= "Land" then
				local over = craft.position.Y - dome(craft.position.X, craft.position.Z)
				deepest = math.min(deepest, over)
			end
		end
		assert(deepest >= 0, `{deepest} inside the glass`)
		assert(craft.phase == "Inside", `still {craft.phase}`)
	end
end)

test("with nobody to go for it turns round", function()
	local told = fly("moon", 1, CFrame.new(0, 0, 0), function(seconds)
		return if seconds < 6 then Vector3.new(600, 40, 600) else nil
	end, level)
	assert(told.finished, "never came home")
	assert(told.seconds < 60, `took {told.seconds} s`)
end)

-- How far apart two of them are, seen from what they are after, while the second comes in.
local function apart(knowsMate: boolean): number
	local base = CFrame.new(0, 0, 0)
	local target = Vector3.new(120, 40, -1100)
	local pair = { AirWing.New("island", 1, base), AirWing.New("island", 2, base) }
	local angles, count = 0, 0
	for tick = 1, 70 / STEP do
		for index, craft in pair do
			if index == 1 or tick * STEP > AirWing.GapSeconds then
				local mate = pair[3 - index]
				AirWing.Step(craft, {
					base = base,
					target = target,
					floor = level,
					mate = if knowsMate then mate.position else nil,
				}, STEP)
			end
		end
		if pair[1].passes > 0 and pair[2].passes > 0 and pair[2].phase == "Attack" then
			local one = ((pair[1].position - target) * LEVEL).Unit
			local other = ((pair[2].position - target) * LEVEL).Unit
			angles += math.deg(math.acos(math.clamp(one:Dot(other), -1, 1)))
			count += 1
		end
	end
	return angles / math.max(count, 1)
end

test("two of them come in from different sides", function()
	local alone, together = apart(false), apart(true)
	print(`        {math.round(alone)} degrees apart, and {math.round(together)} together`)
	assert(together > 80, `only {together} degrees apart`)
	assert(together > alone, `{alone} without knowing of each other`)
end)

test("one goes straight at something that flies, and fires at it", function()
	for turn = 0, 5 do
		local base = CFrame.new(0, 0, 0)
		local craft = AirWing.New("island", 2, base)
		local fired, nearest = 0, math.huge
		for tick = 1, 60 / STEP do
			local at = tick * STEP * 0.35 + turn
			local target = Vector3.new(math.sin(at) * 140, 150, -900 + math.cos(at) * 140)
			AirWing.Step(
				craft,
				{ base = base, target = target, floor = level, isFlying = true },
				STEP
			)
			if AirWing.IsLinedUp(craft, target) then
				craft.hasFired = true
				fired += 1
			end
			nearest = math.min(nearest, (craft.position - target).Magnitude)
		end
		assert(fired >= 3, `fired {fired} times, {turn}`)
		assert(nearest < 70, `never nearer than {nearest}, {turn}`)
	end
end)

test("a shove breaks its run off, and it comes in again", function()
	local base = CFrame.new(0, 0, 0)
	local craft = AirWing.New("island", 1, base)
	local target = Vector3.new(200, 40, 900)
	local shoved, again = false, false
	for _ = 1, 40 / STEP do
		AirWing.Step(craft, { base = base, target = target, floor = level }, STEP)
		if craft.phase == "Attack" and not shoved and (craft.position - target).Magnitude < 300 then
			AirWing.Tumble(craft)
			shoved = true
			assert(craft.phase == "Extend", craft.phase)
			assert(not AirWing.IsLinedUp(craft, target), "it fires on its back")
		elseif shoved and craft.phase == "Attack" then
			again = true
		end
	end
	assert(shoved and again, "it never came back")
end)

test("they leave a kaiju alone that has gone to rest, unless it is at their door", function()
	local rest = luau.load(fs.readFile("src/shared/KaijuRest.luau"))() :: any
	assert(AirWing.CityMargin < rest.Margin, "they hunt it where it heals")
	assert(AirWing.IsNear(0, 900), "in the city")
	assert(not AirWing.IsNear(rest.Margin, 900), "out in the country")
	assert(AirWing.IsNear(rest.Margin + 200, 200), "at the base")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
