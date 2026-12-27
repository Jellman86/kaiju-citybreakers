--!strict

-- When a commander's taunt ends, and what getting away with one is worth (TauntRules).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/taunt_rules.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

-- It needs nothing from Roblox, and must stay that way.
local TauntRules = luau.load(fs.readFile("src/shared/TauntRules.luau"), {
	debugName = "TauntRules",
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

local function look(changes: { [string]: any }): any
	local made = { elapsed = 1, moved = 0, wasHurt = false, isFree = true } :: any
	for key, value in changes do
		made[key] = value
	end
	return made
end

test("never the same one twice running, and every one turns up", function()
	math.randomseed(4)
	local seen, last = {}, nil :: string?
	for _ = 1, 400 do
		local kind = TauntRules.Next(last, math.random())
		assert(TauntRules.IsKind(kind) and kind ~= last, tostring(kind))
		seen[kind] = true
		last = kind
	end
	for _, kind in TauntRules.Kinds do
		assert(seen[kind], `{kind} never came up`)
	end
	assert(
		TauntRules.IsKind(TauntRules.Next(nil, 0)) and TauntRules.IsKind(TauntRules.Next(nil, 1))
	)
end)

test("only the names there are count as one", function()
	for _, kind in { "Rude", "", 3, true, {} } :: { any } do
		assert(not TauntRules.IsKind(kind))
	end
	assert(not TauntRules.IsKind(nil))
end)

test("moving, being hurt, being picked up and time all end it", function()
	assert(not TauntRules.IsOver(look({})))
	assert(not TauntRules.IsOver(look({ moved = 0.5 })), "breathing is not moving")
	assert(TauntRules.IsOver(look({ moved = 3 })))
	assert(TauntRules.IsOver(look({ wasHurt = true })))
	assert(TauntRules.IsOver(look({ isFree = false })))
	assert(TauntRules.IsOver(look({ elapsed = TauntRules.Seconds })))
end)

test("it pays after eight seconds, once", function()
	local dare = TauntRules.NewDare()
	assert(not TauntRules.Settle(dare, 5, true), "nothing has begun")
	assert(TauntRules.Begin(dare, 10))
	assert(not TauntRules.Settle(dare, 17.9, true))
	assert(TauntRules.Settle(dare, 18, true))
	assert(not TauntRules.Settle(dare, 19, true))
end)

test("whoever goes down first gets nothing, and may try again", function()
	local dare = TauntRules.NewDare()
	assert(TauntRules.Begin(dare, 10))
	assert(not TauntRules.Settle(dare, 12, false))
	assert(not TauntRules.Settle(dare, 30, true))
	assert(TauntRules.Begin(dare, 31))
end)

test("a second one does not start the clock again", function()
	local dare = TauntRules.NewDare()
	assert(TauntRules.Begin(dare, 10))
	assert(not TauntRules.Begin(dare, 15))
	assert(TauntRules.Settle(dare, 18, true))
end)

test("dancing all day pays once a minute at most", function()
	local dare, paid, last = TauntRules.NewDare(), 0, -math.huge
	for tick = 0, 6000 do
		local now = tick / 10
		TauntRules.Begin(dare, now)
		if TauntRules.Settle(dare, now, true) then
			assert(now - last >= TauntRules.PaySeconds, `{now - last}`)
			last = now
			paid += 1
		end
	end
	assert(paid >= 8 and paid <= 10, `{paid} times in ten minutes`)
end)

test("the kaiju is not kept from its work", function()
	local share = TauntRules.LureSeconds / (TauntRules.LureSeconds + TauntRules.LureRestSeconds)
	assert(share <= 0.3, `{share} of the time`)
	assert(TauntRules.LureReach > TauntRules.Reach)
	assert(TauntRules.CountsAfter < TauntRules.Seconds)
	assert(TauntRules.Seconds < TauntRules.RestSeconds)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
