--!strict

-- Standalone Lune tests for how cities are dealt out (CityDraft).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/city_draft.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local CityDraft = luau.load(fs.readFile("src/shared/CityDraft.luau"), {
	debugName = "CityDraft",
	environment = { math = math, table = table } :: { [string]: any },
})()

local ORDER = { "Arc", "Central", "Azure", "Titan" }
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
local function first(): number
	return 1
end
local function last(count: number): number
	return count
end
local function deal(wishes: { string }, rotation: number?, pick: any): any
	local least = if #wishes > 0 then #wishes else 3
	return CityDraft.Deal(ORDER, wishes, least, rotation or 0, pick or first)
end

test("one commander gets the city they asked for, whatever the turn", function()
	for rotation = 0, 7 do
		local dealt = deal({ "Azure" }, rotation)
		assert(#dealt.active == 1 and dealt.active[1] == "Azure", "wrong city in play")
		assert(dealt.assigned[1] == "Azure", "wrong city given")
	end
end)

test("with one city more than commanders, nobody loses theirs and nobody has the other", function()
	for rotation = 0, 7 do
		local dealt = CityDraft.Deal(ORDER, { "Azure", "Azure" }, 3, rotation, first)
		assert(#dealt.active == 3 and #dealt.assigned == 2, "three cities, two of them taken")
		assert(dealt.assigned[1] == "Azure" and dealt.assigned[2] ~= "Azure", "the wish was lost")
		local seen = {}
		for _, cityId in dealt.active do
			assert(not seen[cityId], "a city twice")
			seen[cityId] = true
		end
		assert(seen[dealt.assigned[2]], "a commander outside the cities in play")
	end
	assert(#CityDraft.Deal(ORDER, { "", "", "", "" }, 9, 0, first).active == 4, "no more than all")
end)

test("without a wish the cities take turns", function()
	local seen = {}
	for rotation = 0, 3 do
		seen[deal({ "" }, rotation).assigned[1]] = true
	end
	for _, cityId in ORDER do
		assert(seen[cityId], `{cityId} never came up`)
	end
end)

test("two who want the same city: one gets it, the other a city of their own", function()
	for _, pick in { first, last } do
		local dealt = deal({ "Titan", "Titan" }, 1, pick)
		assert(#dealt.active == 2, "two cities should be in play")
		assert(dealt.assigned[1] ~= dealt.assigned[2], "they share a city")
		assert(table.find(dealt.assigned, "Titan"), "nobody got it")
	end
	assert(deal({ "Titan", "Titan" }, 1, first).assigned[1] == "Titan", "first draw ignored")
	assert(deal({ "Titan", "Titan" }, 1, last).assigned[2] == "Titan", "last draw ignored")
end)

test("a wish beats the turn of somebody who has none", function()
	for rotation = 0, 3 do
		local dealt = deal({ "", "Central", "" }, rotation)
		assert(dealt.assigned[2] == "Central", "wish lost")
	end
end)

test("every mix of wishes gives each commander a city of their own that is in play", function()
	local choices = { "", "Arc", "Central", "Azure", "Titan", "Pearl" }
	for commanders = 1, 4 do
		for code = 0, (#choices) ^ commanders - 1 do
			local wishes, rest = {}, code
			for index = 1, commanders do
				wishes[index] = choices[rest % #choices + 1]
				rest //= #choices
			end
			local dealt = deal(wishes, code % 5, if code % 2 == 0 then first else last)
			local seen = {}
			assert(#dealt.active == commanders, "wrong number of cities")
			assert(#dealt.assigned == commanders, "somebody has no city")
			for index, cityId in dealt.assigned do
				assert(not seen[cityId], "two share a city")
				seen[cityId] = true
				assert(table.find(dealt.active, cityId), "a city that is not in play")
				local wish = wishes[index]
				if table.find(ORDER, wish) and cityId ~= wish then
					local taken = false
					for other, given in dealt.assigned do
						taken = taken or (other ~= index and given == wish)
					end
					assert(taken, "a wish was refused although the city was free")
				end
			end
		end
	end
end)

test("a wish for the other map's city is no wish", function()
	assert(table.find(ORDER, deal({ "Pearl" }).assigned[1]), "off the map")
end)

test("a lone kaiju has three cities to break, all different", function()
	local dealt = deal({}, 2)
	assert(#dealt.active == 3 and #dealt.assigned == 0, "wrong number")
	assert(dealt.active[1] ~= dealt.active[2] and dealt.active[2] ~= dealt.active[3], "twice")
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
