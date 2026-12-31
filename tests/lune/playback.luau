--!strict

-- Standalone Lune tests for how late a moving thing is shown (Playback).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/playback.luau

local process = require("@lune/process")
local Playback = require("../../src/shared/Playback")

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

local SPEED = 230

type Seen = { back: number, slowest: number, fastest: number, starved: number, lag: number }

-- A jet at an even speed, as a player sees it: news sent every `gap`, on its way for between
-- `least` and `most`, and drawn at `fps`.
local function fly(
	gap: number,
	least: number,
	most: number,
	fps: number,
	isStamped: boolean,
	seed: number
): Seen
	local state = seed
	local function random(): number
		state = (state * 16807) % 2147483647
		return state / 2147483647
	end
	local news = {} :: { { sent: number, due: number } }
	local due = 0
	for index = 0, 1200 do
		local sent = index * gap
		-- In order, as Roblox sends it.
		due = math.max(due, sent + least + (most - least) * random() ^ 3)
		table.insert(news, { sent = sent, due = due })
	end
	local clock: Playback.Clock? = nil
	local heard = {} :: { { at: number, place: number } }
	local nextNews, now = 1, 0
	local seen: Seen = { back = 0, slowest = math.huge, fastest = 0, starved = 0, lag = 0 }
	local before: number? = nil
	while now < 55 do
		local dt = 1 / fps * (0.8 + 0.4 * random())
		now += dt
		while news[nextNews] and news[nextNews].due <= now do
			local one = news[nextNews]
			local stamp = if isStamped then one.sent else now
			-- Two in one frame: the later one is what is seen.
			local following = news[nextNews + 1]
			nextNews += 1
			if following and following.due <= now then
				continue
			end
			if clock then
				Playback.Hear(clock, stamp, now)
			else
				clock = Playback.New(stamp, now)
			end
			table.insert(heard, { at = stamp, place = one.sent * SPEED })
		end
		if not clock or #heard < 3 then
			continue
		end
		local at = Playback.At(clock, now, dt)
		local place = heard[#heard].place
		if at > heard[#heard].at then
			seen.starved += if now > 8 then dt else 0
			-- Only with the server's times is it known how fast it goes.
			place += if isStamped
				then math.min(at - heard[#heard].at, Playback.Ahead) * SPEED
				else 0
		else
			for index = #heard, 2, -1 do
				local from, to = heard[index - 1], heard[index]
				if from.at <= at then
					place = from.place
						+ (to.place - from.place)
							* (at - from.at)
							/ math.max(to.at - from.at, 1e-4)
					break
				end
			end
		end
		if before and now > 8 then
			local pace = (place - before) / dt
			seen.back += if pace < 0 then 1 else 0
			seen.slowest = math.min(seen.slowest, pace)
			seen.fastest = math.max(seen.fastest, pace)
			seen.lag = math.max(seen.lag, now - place / SPEED)
		end
		before = place
	end
	return seen
end

test("something in flight never goes back, on any connection or device", function()
	for _, fps in { 60, 30, 20 } do
		for _, most in { 0.04, 0.1, 0.25 } do
			for seed = 1, 6 do
				for _, isStamped in { true, false } do
					local seen = fly(0.05, 0.03, most, fps, isStamped, seed)
					assert(seen.back == 0, `{fps} fps, up to {most} s: {seen.back} steps back`)
				end
			end
		end
	end
end)

test("with the server's own times its speed is even", function()
	for _, fps in { 60, 30, 20 } do
		for seed = 1, 6 do
			local seen = fly(0.05, 0.03, 0.12, fps, true, seed)
			assert(
				seen.slowest > SPEED * 0.6 and seen.fastest < SPEED * 1.25,
				`{fps} fps: {seen.slowest} to {seen.fastest}`
			)
			assert(seen.starved < 0.4, `{seen.starved} s without news`)
			assert(seen.lag < 0.3, `{seen.lag} s behind`)
		end
	end
end)

test("a good connection is shown sooner than a bad one, and a bad moment is forgotten", function()
	local good, bad = fly(0.05, 0.02, 0.03, 60, true, 3), fly(0.05, 0.02, 0.2, 60, true, 3)
	assert(good.lag < 0.16 and good.lag < bad.lag, `{good.lag} and {bad.lag}`)
	local clock = Playback.New(0, 0)
	Playback.Hear(clock, 0.05, 0.05)
	Playback.Hear(clock, 0.35, 0.35)
	local now = 0.35
	local worst = 0
	for _ = 1, 60 * 20 do
		now += 1 / 60
		Playback.Hear(clock, now, now)
		worst = math.max(worst, now - Playback.At(clock, now, 1 / 60))
	end
	assert(worst > 0.25 and now - Playback.At(clock, now, 1 / 60) < 0.12, tostring(worst))
end)

test("after a rest it does not count as late, and a long sleep is made up at once", function()
	local clock = Playback.New(0, 0)
	Playback.Rest(clock, 9.95, 10)
	Playback.Hear(clock, 10, 10)
	assert(10 - Playback.At(clock, 10, 1 / 60) < 0.1, "it waits for a pause that is over")
	local other = Playback.New(0, 0)
	other.lag = 5
	assert(1 - Playback.At(other, 1, 1 / 60) < 0.2)
end)

test("however long it was parked, it sets off on time", function()
	for _, minutes in { 1, 3, 6, 9 } do
		-- News takes 0.05 to get here.
		local clock = Playback.New(0, 0.05)
		local now = 0.05
		while now < minutes * 60 do
			now += 1 / 60
			Playback.At(clock, now, 1 / 60)
		end
		local stamp = now - 0.05
		Playback.Rest(clock, stamp, now)
		Playback.Hear(clock, stamp, now)
		local behind = now - Playback.At(clock, now, 1 / 60)
		assert(behind < 0.15, `{minutes} minutes: {behind} s behind`)
	end
end)

test("news held up on the way is not taken for a rest", function()
	local clock = Playback.New(0, 0.05)
	Playback.Hear(clock, 1, 1.4)
	local before = clock.lag
	Playback.Rest(clock, 1.6, 1.65)
	assert(clock.lag == before, "it would jump")
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
