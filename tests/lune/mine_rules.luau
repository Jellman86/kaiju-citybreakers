--!strict

-- Standalone Lune tests for mines in the streets (MineRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/mine_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local Mine = luau.load(fs.readFile("src/shared/MineRules.luau"), {
	debugName = "MineRules",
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

-- As it wakes, and fully grown.
local SMALL, LARGE = 1.65, 2.2
local HERE = Vector3.zero

test("a kaiju that walks over a mine is on it, one that walks past is not", function()
	assert(Mine.IsOn(HERE, Vector3.new(16, 0, 0), SMALL))
	assert(not Mine.IsOn(HERE, Vector3.new(40, 0, 0), SMALL))
	assert(Mine.ReachOf(LARGE) > Mine.ReachOf(SMALL))
end)

test("in the middle of a jump it is over it, on a kerb it is not", function()
	assert(not Mine.IsOn(HERE, Vector3.new(0, 12, 0), SMALL))
	assert(Mine.IsOn(HERE, Vector3.new(0, 3, 0), SMALL))
	assert(Mine.IsOn(HERE, Vector3.new(0, -4, 0), SMALL))
end)

test("whoever keeps walking is caught, whoever runs or jumps in time is not", function()
	local reach = Mine.ReachOf(SMALL)
	local function after(speed: number, up: number): boolean
		local feet = Vector3.new(-reach + speed * Mine.FuseSeconds, up, 0)
		return Mine.IsOn(HERE, feet, SMALL, Mine.BlastShare)
	end
	assert(after(31, 0), "walking")
	assert(after(0, 0), "standing at the edge of it")
	assert(not after(31, 15), "jumping")
	assert(not after(130, 0), "charging right through")
end)

test("a kaiju that walks up to one is warned a second and more before it is on it", function()
	for _, scale in { SMALL, LARGE } do
		local reach = Mine.ReachOf(scale)
		assert(Mine.Warning(HERE, Vector3.new(Mine.WarnRange + 1, 0, 0), scale) == nil)
		assert(Mine.Warning(HERE, Vector3.new(reach, 0, 0), scale) > 0.999)
		assert(Mine.Warning(HERE, HERE, scale) == 1)
		local halfway = Mine.Warning(HERE, Vector3.new((Mine.WarnRange + reach) / 2, 0, 0), scale)
		assert(math.abs(halfway - 0.5) < 1e-6)
		-- The fastest any of them walks without running (Config.StarterKaiju.WalkSpeed).
		assert((Mine.WarnRange - reach) / 46 > 1.2, `size {scale}`)
	end
end)

test("a blow that shakes the ground has the mines within its reach and no others", function()
	assert(Mine.IsShaken(HERE, 50, Vector3.new(49, 0, 0)))
	assert(Mine.IsShaken(HERE, 50, Vector3.new(30, 40, 0)), "up a slope")
	assert(not Mine.IsShaken(HERE, 50, Vector3.new(51, 0, 0)))
	assert(not Mine.IsShaken(HERE, 50, Vector3.new(0, 90, 0)), "far overhead")
end)

test("three in a row and then a rest", function()
	local row = {}
	for index = 1, Mine.MostInARow do
		assert(Mine.MayGoOff(row, index * 0.2))
		table.insert(row, index * 0.2)
	end
	assert(not Mine.MayGoOff(row, 1))
	assert(not Mine.MayGoOff(row, Mine.RowSeconds - 0.1))
	assert(Mine.MayGoOff(row, Mine.RowSeconds + 0.3))
end)

test("a round's mines cannot beat a kaiju by themselves", function()
	local spent = 0
	for _ = 1, 100 do
		spent += Mine.Harm(spent)
	end
	assert(math.abs(spent - Mine.RoundShare) < 1e-9 and spent <= 0.25, `{spent}`)
	assert(Mine.Harm(0) == Mine.Share)
end)

test("once they have cost it all they may, they trip it and pay nothing", function()
	local spent, went = 0, 0
	while Mine.Bites(Mine.Harm(spent)) do
		local harm = Mine.Harm(spent)
		assert(Mine.PointsFor(went, harm) > 0 and Mine.StaggerFor(harm) == Mine.StaggerSeconds)
		spent += harm
		went += 1
	end
	assert(went == math.round(Mine.RoundShare / Mine.Share), `{went}`)
	local harm = Mine.Harm(spent)
	assert(Mine.PointsFor(0, harm) == 0, "no pay, not even for somebody's first")
	assert(Mine.StaggerFor(harm) > 0 and Mine.StaggerFor(harm) < Mine.StaggerSeconds / 2)
	-- As many as may go off hold it up for less than a quarter of the time.
	assert(Mine.StaggerFor(harm) * Mine.MostInARow < Mine.RowSeconds / 4)
end)

test("laying them for the points alone does not pay", function()
	local balance = 0
	for index = 0, 29 do
		balance += Mine.PointsFor(index, Mine.Share) - Mine.Cost
	end
	assert(balance < 0, `{balance}`)
	assert(Mine.PointsFor(0, Mine.Share) > Mine.Cost, "the first is worth laying")
end)

test("the computer's kaiju gets past the ones it sees", function()
	for _, scale in { SMALL, LARGE } do
		for _, aside in { -20, -8, 0, 8, 20 } do
			local mine = Vector3.new(120, 0, aside)
			local feet, goal = Vector3.zero, Vector3.new(400, 0, 0)
			for _ = 1, 400 do
				local offset = goal - feet
				if offset.Magnitude < 10 then
					break
				end
				local way = Mine.Steer(feet, offset.Unit, { mine }, scale)
				feet += way * 31 * 0.15
				assert(not Mine.IsOn(mine, feet, scale), `trod on it, {aside} aside, size {scale}`)
			end
			assert((goal - feet).Magnitude < 12, `never got there, {aside} aside`)
		end
	end
end)

test("with nothing in its way it goes where it was going", function()
	local way = Vector3.new(0, 0, -1)
	local same, round = Mine.Steer(HERE, way, { Vector3.new(0, 0, 60) }, SMALL)
	assert(same == way and round == nil, "turned for one behind it")
	assert(Mine.Steer(HERE, way, {}, SMALL) == way)
	assert(Mine.Steer(HERE, Vector3.zero, { Vector3.new(0, 0, -5) }, SMALL) == Vector3.zero)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
