--!strict

-- Run via: lune run tests/lune/early_raid.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local path = "src/shared/EarlyRaid.luau"
local Vector3 = roblox.Vector3
local EarlyRaid =
	luau.load(fs.readFile(path), { debugName = path, environment = { Vector3 = Vector3 } :: any })()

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

local FIRST, SECOND = EarlyRaid.Waves[1], EarlyRaid.Waves[2]

-- A grid of streets round the middle of a city, 100 studs apart.
local function grid(cityId: string, across: number): { any }
	local streets = {}
	for x = -5, 5 do
		for z = -5, 5 do
			table.insert(streets, {
				cityId = cityId,
				from = Vector3.new(across + x * 100, 0, z * 100),
				to = Vector3.new(across + x * 100 + 100, 0, z * 100),
			})
		end
	end
	return streets
end

test("the first waits for a gun to meet it, but not for ever", function()
	assert(EarlyRaid.When(FIRST, FIRST.after - 1, 3) == "Wait")
	assert(EarlyRaid.When(FIRST, FIRST.after, 0) == "Wait")
	assert(EarlyRaid.When(FIRST, FIRST.after, 1) == "Now")
	assert(EarlyRaid.When(FIRST, FIRST.anyway, 0) == "Now")
end)

test("somebody who joins late does not get both at once", function()
	assert(EarlyRaid.When(FIRST, 400, 3) == "Missed" and EarlyRaid.When(SECOND, 400, 3) == "Missed")
end)

test("the second comes after the first, and before the kaiju does", function()
	assert(SECOND.after > FIRST.anyway + 30 and SECOND.anyway < 200)
	assert(FIRST.count < SECOND.count)
end)

test("they come up where they can be seen, on the kaiju's side and on nobody's toes", function()
	local streets = grid("Home", 0)
	for _, other in grid("Away", 150) do
		table.insert(streets, other)
	end
	local me = Vector3.new(20, 0, 10)
	for _, kaiju in { Vector3.new(3000, 0, 0), Vector3.new(0, 0, -3000) } do
		local places = EarlyRaid.Places(streets, "Home", me, kaiju, SECOND.count)
		assert(#places == SECOND.count, #places)
		for _, place in places do
			local far = (place - me).Magnitude
			assert(far > 80 and far < 420, tostring(place))
			assert(place:Dot(kaiju) > 0, "from the wrong side")
			assert(math.abs(place.Z % 100) < 0.01, "off the street")
		end
		assert((places[1] - places[2]).Magnitude > 8, "all in one spot")
	end
end)

test(
	"somebody new has something to shoot at in the first minute, and a tank to do it with",
	function()
		local greeting = EarlyRaid.Greeting
		assert(greeting.after <= 25 and greeting.anyway <= 40 and greeting.count == 3)
		assert(EarlyRaid.GreetsWhen(greeting.after - 1, true) == "Wait")
		assert(EarlyRaid.GreetsWhen(greeting.after, true) == "Now")
		assert(
			EarlyRaid.GreetsWhen(greeting.after, false) == "Wait",
			"they are on the way to their tank"
		)
		assert(EarlyRaid.GreetsWhen(greeting.anyway, false) == "Now")
		assert(EarlyRaid.GreetsWhen(200, true) == "Missed", "whoever joins late does without")
		assert(greeting.anyway < FIRST.after - 20, "and is done before the others come")
	end
)

test("those come up nearer", function()
	local streets, me = grid("Home", 0), Vector3.new(20, 0, 10)
	local places = EarlyRaid.Places(streets, "Home", me, Vector3.new(3000, 0, 0), 3, true)
	assert(#places == 3)
	for _, place in places do
		local far = (place - me).Magnitude
		assert(far > 40 and far < 160, far)
	end
end)

test("a city with no street in reach gets none", function()
	local places = EarlyRaid.Places(
		grid("Home", 0),
		"Home",
		Vector3.new(5000, 0, 0),
		Vector3.new(9000, 0, 0),
		3
	)
	assert(#places == 0)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
