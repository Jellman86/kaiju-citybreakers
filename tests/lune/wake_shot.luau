--!strict

-- The few seconds of the kaiju waking that open a commander's round (WakeShot).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/wake_shot.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local WakeShot =
	luau.load(fs.readFile("src/shared/WakeShot.luau"), { debugName = "WakeShot" })() :: any
local KaijuRoster = luau.load(fs.readFile("src/shared/KaijuRoster.luau"), {
	debugName = "KaijuRoster",
	environment = { Color3 = roblox.Color3 } :: { [string]: any },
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

local function wanted(more: { [string]: any }?): boolean
	local moment: { [string]: any } = {
		before = "Countdown",
		phase = "Active",
		hasPart = true,
		isCalm = false,
		isBusy = false,
	}
	for key, value in more or {} do
		moment[key] = value
	end
	return WakeShot.IsWanted(moment)
end

test("commanders and the kaiju see it when the round begins", function()
	assert(wanted())
end)

test("nobody else does, nor anybody in the middle of something", function()
	assert(not wanted({ hasPart = false }), "somebody who only watches")
	assert(not wanted({ isCalm = true }), "reduced effects")
	assert(not wanted({ isBusy = true }), "a panel is open")
end)

test("it is for the start of a round and nothing else", function()
	assert(not wanted({ before = "" }), "somebody who joined half way through")
	assert(not wanted({ before = "Active" }), "the same round goes on")
	for _, phase in { "Waiting", "Intermission", "Countdown", "Results" } do
		assert(not wanted({ before = "Active", phase = phase }), phase)
	end
end)

test("waiting for the kaiju comes out of the shot, not out of the round", function()
	assert(WakeShot.Seconds <= 3.5, "it takes too long")
	assert(WakeShot.Length(0) == WakeShot.Seconds)
	for waited = 0, 3, 0.1 do
		local length = WakeShot.Length(waited)
		assert(length + math.min(waited, WakeShot.Patience) <= WakeShot.Seconds + 1e-6)
		assert(length >= 2, `only {length} s left after waiting {waited}`)
	end
end)

test("every kaiju gets up and is seen to roar, however late it arrived", function()
	local shortest =
		math.min(WakeShot.Length(WakeShot.Patience), WakeShot.Length(WakeShot.Patience, true))
	for _, kind in KaijuRoster.Order do
		local roarAt = WakeShot.RoarAt(kind.lair)
		assert(roarAt >= WakeShot.RiseSeconds, `{kind.id} has no time to get up`)
		-- Its mouth is open 0.6 s into the roar.
		assert(roarAt + 0.6 < shortest, `{kind.id} is cut off before it opens its mouth`)
	end
	assert(WakeShot.RoarAt("NoSuchLair") >= WakeShot.RiseSeconds)
end)

test("its own player sees it for two and a half to three seconds", function()
	assert(WakeShot.Length(0, true) == 3 and WakeShot.Length(5, true) == 2.5)
	assert(WakeShot.PatienceOf(true) < WakeShot.PatienceOf(false))
end)

test("a press skips it, but not one that was already on its way", function()
	assert(not WakeShot.CanSkip(0))
	assert(not WakeShot.CanSkip(0.2))
	assert(WakeShot.CanSkip(0.5))
	assert(WakeShot.CanSkip(3))
end)

test("the camera looks up at its front and never jumps", function()
	local last: any = nil
	for step = 0, 100 do
		local view = WakeShot.View(step / 100)
		assert(math.abs(view.angle) < math.rad(60), "it is seen from the side")
		-- The floor of the smallest lair is 175 studs from its middle to the wall.
		assert(view.reach > 80 and view.reach < 165, `{view.reach} studs away`)
		assert(view.look > view.eye, "a giant is seen from below")
		if last then
			assert(math.abs(view.reach - last.reach) < 2, "it jumps back")
			assert(math.abs(view.eye - last.eye) < 1.5, "it jumps up")
			assert(math.abs(view.angle - last.angle) < math.rad(2), "it jumps round")
		end
		last = view
	end
end)

test("a shot that has run over stays where it ended", function()
	local ended, over = WakeShot.View(1), WakeShot.View(1.4)
	assert(ended.reach == over.reach and ended.eye == over.eye and ended.angle == over.angle)
end)

print(`wake_shot: {passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
