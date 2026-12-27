--!strict

-- Every evolution has to look like a different kaiju, and its fists still have to reach
-- the street once it stands taller.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/kaiju_form.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Color3 = roblox.Color3
local roster = {
	Get = function(id: string)
		return { id = id }
	end,
}
local growth = {}
local script = { Parent = { KaijuGrowth = growth, KaijuRoster = roster } }
local KaijuForm = luau.load(fs.readFile("src/shared/KaijuForm.luau"), {
	debugName = "KaijuForm",
	environment = setmetatable({
		Color3 = Color3,
		script = script,
		require = function(module: any)
			return module
		end,
	}, { __index = _G }) :: any,
})() :: any
local config = luau.load(fs.readFile("src/shared/Config.luau"), {
	environment = setmetatable({ Vector3 = roblox.Vector3 }, { __index = _G }) :: any,
})() :: any
local combat = config.Combat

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

-- Hue in degrees, and how much of a colour there is at all.
local function hueOf(color: any): (number, number)
	local r, g, b = color.R, color.G, color.B
	local most, least = math.max(r, g, b), math.min(r, g, b)
	local span = most - least
	if span < 0.001 then
		return 0, 0
	end
	local hue = if most == r
		then ((g - b) / span) % 6
		elseif most == g then (b - r) / span + 2
		else (r - g) / span + 4
	return hue * 60, span
end

local function apart(a: any, b: any): number
	local first, second = hueOf(a), hueOf(b)
	local gap = math.abs(first - second) % 360
	return math.min(gap, 360 - gap)
end

for _, id in { "brontide", "tecton", "maelgrim" } do
	test(`{id} changes colour every time`, function()
		for level = 1, KaijuForm.Last do
			local before, after = KaijuForm.Get(id, level - 1), KaijuForm.Get(id, level)
			assert(apart(before.accent, after.accent) >= 15, `light, to {level}`)
			-- The hide it wakes with is close to white, so only the later ones are dyed.
			if level > 1 then
				assert(apart(before.hide, after.hide) >= 30, `hide, to {level}`)
			end
			assert(after.scale > before.scale, `size, to {level}`)
		end
	end)
	test(`{id} is never the gold of a weak spot`, function()
		for level = 0, KaijuForm.Last do
			local hue, strength = hueOf(KaijuForm.Get(id, level).accent)
			assert(strength < 0.2 or hue < 35 or hue > 65, `at {level}: {hue}`)
		end
	end)
end

test("its fists reach the street at every size", function()
	-- Its middle is this far up when it wakes, and rises as it grows.
	local middle = 30
	for level = 0, KaijuForm.Last do
		local scale = KaijuForm.Get("brontide", level).scale
		for _, size in { combat.BasicAttackHitboxSize, combat.ChargeImpactHitboxSize } do
			local bottom = middle * scale - size.Y * scale / 2
			assert(bottom <= 0.01, `level {level}: {bottom} above the street`)
		end
	end
end)

-- The players of version 35 asked for a quarter more of both (docs/DECISIONS.md).
test("a kaiju is a quarter bigger and tougher than it was in version 35", function()
	for _, id in { "brontide", "tecton", "maelgrim", "perigon" } do
		assert(math.abs(KaijuForm.Get(id, 0).scale - 1.25) < 0.001, id)
	end
	assert(config.Round.KaijuHealthBase == 4200 * 1.25)
	assert(config.Round.KaijuHealthPerExtraCity == 800 * 1.25)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
