--!strict

-- What a player feels in their hands (RumbleRules): that each blow has a shape of its own,
-- that a big one is never cut short by a small one, and that it never becomes a buzz.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/rumble_rules.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local Rules = luau.load(fs.readFile("src/shared/RumbleRules.luau"), {
	debugName = "RumbleRules",
	environment = setmetatable({}, { __index = _G }) :: any,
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

local PAD, PHONE = 1, Rules.PhoneFrom

test("every shape goes forward in time, stays in bounds and ends at rest", function()
	for name, kind in Rules.Kinds do
		local last = -1
		for _, key in kind.keys do
			assert(key[1] > last, `{name} goes back at {key[1]}`)
			assert(key[2] >= 0 and key[2] <= 1, name)
			last = key[1]
		end
		assert(kind.keys[1][1] == 0 and kind.keys[#kind.keys][2] == 0, name)
		assert(kind.rank >= 1 and kind.rank <= 5 and kind.rest > 0, name)
		assert(Rules.Seconds(name) <= 1.5, `{name} goes on for too long`)
	end
end)

test("no two of them are the same", function()
	local seen = {} :: { [string]: string }
	for name, kind in Rules.Kinds do
		local shape = {}
		for _, key in kind.keys do
			table.insert(shape, `{key[1]}:{key[2]}`)
		end
		local written = table.concat(shape, " ")
		assert(not seen[written], `{name} is {seen[written]}`)
		seen[written] = name
	end
end)

test("a harder shake is a harder rumble, and a faint one is none", function()
	assert(Rules.ByAmount(0.1) == nil)
	assert(Rules.ByAmount(0.2) == "Tap" and Rules.ByAmount(0.4) == "Thump")
	assert(Rules.ByAmount(0.9) == "Heavy")
end)

test("a small one waits for a big one, a big one does not wait", function()
	local state = Rules.New()
	assert(Rules.Take(state, "Slam", PAD, 10))
	assert(not Rules.Take(state, "Tap", PAD, 10.1) and not Rules.Take(state, "Smash", PAD, 10.1))
	assert(Rules.Take(state, "CoreBreak", PAD, 10.2) and state.on == "CoreBreak")
	assert(not Rules.Take(state, "Slam", PAD, 11.3))
	assert(Rules.Take(state, "Smash", PAD, 11.5))
end)

test("the same one rests in between", function()
	local state = Rules.New()
	assert(Rules.Take(state, "Hurt", PAD, 5))
	assert(not Rules.Take(state, "Hurt", PAD, 5.9))
	assert(Rules.Take(state, "Hurt", PAD, 6.1))
end)

test("a phone leaves the smallest out", function()
	local state = Rules.New()
	assert(not Rules.Take(state, "Step", PHONE, 1) and not Rules.Take(state, "Tap", PHONE, 1))
	assert(Rules.Take(state, "Smash", PHONE, 1))
	assert(not Rules.Take(state, "NoSuchThing", PHONE, 9))
end)

-- How much of the time it is on when everything small happens over and over.
local function shareOf(names: { string }, seconds: number): number
	local state, felt = Rules.New(), 0
	for tick = 1, seconds * 60 do
		for _, name in names do
			if Rules.Take(state, name, PAD, tick / 60) then
				felt += Rules.Seconds(name)
			end
		end
	end
	return felt / seconds
end

test("a siege is no buzz", function()
	local share = shareOf({ "Tap", "Thump", "Step", "Shot", "Spot", "Hurt", "Tick" }, 60)
	assert(share <= Rules.SmallShare + 0.05, `{share}`)
	assert(share > 0.15, `{share} is next to nothing`)
end)

test("a kaiju feels its feet while it walks, and its fists all the same", function()
	-- One stride at a walk in town, in the open, and at a run.
	for _, stride in { 0.97, 0.67, 0.43 } do
		local state, felt = Rules.New(), 0
		for step = 1, 40 do
			felt += if Rules.Take(state, "Step", PAD, step * stride) then 1 else 0
		end
		assert(felt == 40, `{felt} of 40 at {stride}`)
		assert(Rules.Take(state, "Smash", PAD, 40 * stride))
	end
end)

test("a beam throbs", function()
	local on, last = 0, Rules.Hum[#Rules.Hum][1]
	for index = 2, #Rules.Hum do
		local from, to = Rules.Hum[index - 1], Rules.Hum[index]
		if from[2] > 0 or to[2] > 0 then
			on += to[1] - from[1]
		end
	end
	assert(on / last < 0.65, `on for {on} of {last}`)
end)

test("scratches only count together, and are forgotten", function()
	local wounds = { lost = 0, at = 0 }
	assert(Rules.Wound(wounds, 0.012, true, 1) == nil)
	assert(Rules.Wound(wounds, 0.012, true, 1.4) == "Hurt")
	assert(Rules.Wound(wounds, 0.012, true, 1.6) == nil, "it had been told of those")
	assert(Rules.Wound(wounds, 0.012, true, 4) == nil, "that was long ago")
	assert(Rules.Wound(wounds, 0.1, true, 9) == "HurtBadly")
	-- The same for a commander is a knock, not a disaster.
	assert(Rules.Wound({ lost = 0, at = 0 }, 0.1, false, 9) == "Hurt")
	assert(Rules.Wound({ lost = 0, at = 0 }, 0.3, false, 9) == "HurtBadly")
end)

test("whatever is asked for by name is there", function()
	local asked = 0
	local function visit(path: string)
		for _, entry in fs.readDir(path) do
			local child = `{path}/{entry}`
			if fs.isDir(child) then
				visit(child)
			elseif string.sub(entry, -5) == ".luau" then
				local source = fs.readFile(child)
				for name in string.gmatch(source, 'Rumble%.Play%(%s*"(%a+)"') do
					asked += 1
					assert(Rules.Kinds[name], `{child} wants {name}`)
				end
				for call in string.gmatch(source, "CameraShake%.Add%a*(%b())") do
					for name in string.gmatch(call, '"(%a+)"') do
						-- Which blow it was is written in such a call too.
						if name ~= "Rocket" and name ~= "Beam" then
							asked += 1
							assert(Rules.Kinds[name], `{child} wants {name}`)
						end
					end
				end
			end
		end
	end
	visit("src/client")
	assert(asked >= 15, `only {asked} were found`)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
