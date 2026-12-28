--!strict

-- What the server believes about a jet somebody flies, and what its missiles take hold of
-- (JetContract).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/jet_contract.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local JetFlight = luau.load(fs.readFile("src/shared/JetFlight.luau"), {
	debugName = "JetFlight",
	environment = setmetatable({ Vector3 = Vector3, CFrame = CFrame }, { __index = _G }) :: any,
})() :: any
local JetContract = luau.load(fs.readFile("src/shared/JetContract.luau"), {
	debugName = "JetContract",
	environment = setmetatable({
		Vector3 = Vector3,
		CFrame = CFrame,
		script = { Parent = { JetFlight = "JetFlight" } },
		require = function(_name: any): any
			return JetFlight
		end,
	}, { __index = _G }) :: any,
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

local HANDS_OFF = { pitch = 0, roll = 0, yaw = 0, throttle = 0 }
local OPEN_SKY = {
	floor = function()
		return 0
	end,
	ceiling = 900,
	keep = function(position: any)
		return position
	end,
}

test("a jet flown flat out is believed, message after message", function()
	local state = JetFlight.Begin(CFrame.new(0, 300, 0), JetFlight.Top)
	local allowance, from = JetContract.Allow(0), state.frame.Position
	for index = 1, 200 do
		local input = { pitch = math.sin(index / 9), roll = 1, yaw = 0, throttle = 1 }
		for _ = 1, 3 do
			JetFlight.Step(state, input, OPEN_SKY, 1 / 60)
		end
		-- Every fifth message is late, and arrives with the next.
		if index % 5 ~= 0 then
			local to = state.frame.Position
			assert(JetContract.CanBe(allowance, from, to, index / 20), `not believed at {index}`)
			from = to
		end
	end
end)

test("one that jumps across the map is not, and neither is nonsense", function()
	local allowance = JetContract.Allow(0)
	assert(not JetContract.CanBe(allowance, Vector3.zero, Vector3.new(400, 0, 0), 10), "a jump")
	assert(
		not JetContract.CanBe(allowance, Vector3.zero, Vector3.new(0 / 0, 0, 0), 11),
		"nowhere at all"
	)
	-- Waiting for a long time earns no more than a second's worth.
	local gone, at = 0, 100
	JetContract.CanBe(allowance, Vector3.zero, Vector3.zero, at)
	while JetContract.CanBe(allowance, Vector3.zero, Vector3.new(20, 0, 0), at) do
		gone += 20
		assert(gone < 2000, "without end")
	end
	assert(gone <= JetFlight.Top * 1.3, `{gone} studs at once`)
end)

test("what is ahead can be locked on to, and what is not cannot", function()
	local frame = CFrame.new(0, 200, 0)
	assert((JetContract.Aim(frame, Vector3.new(0, 200, -300)) or 0) > 0.99, "right on the nose")
	assert(JetContract.Aim(frame, Vector3.new(0, 200, 300)) == nil, "behind")
	assert(JetContract.Aim(frame, Vector3.new(0, 200, -20)) == nil, "too near")
	assert(JetContract.Aim(frame, Vector3.new(0, 200, -2000)) == nil, "too far")
	assert(JetContract.Aim(frame, Vector3.new(300, 200, -300)) == nil, "off to the side")
	local edge = Vector3.new(150, 200, -300)
	assert(JetContract.Aim(frame, edge) == nil, "just outside")
	assert(JetContract.Aim(frame, edge, JetContract.Missile.slack) ~= nil, "the server allows more")
end)

test("a jet is there for whoever can pay, at an open base that has one", function()
	local cost = JetContract.Cost
	assert(JetContract.Problem(true, true, 0, cost) == nil, "nothing is wrong")
	assert(JetContract.Problem(false, true, 0, cost) == "Closed", "nobody has taken it")
	assert(JetContract.Problem(true, true, JetContract.PerBase, cost) == "None", "all are up")
	assert(JetContract.Problem(true, false, 0, cost) == "None", "the last has just been lost")
	assert(JetContract.Problem(true, true, 1, cost - 1) == "Points", "too poor")
end)

test("one that is shoved goes round once, slows, and flies on the right way up", function()
	local state = JetFlight.Begin(CFrame.new(0, 300, 0), JetFlight.Cruise)
	JetFlight.Knock(state)
	assert(state.speed < JetFlight.Cruise, "it costs speed")
	local upsideDown = false
	for _ = 1, 60 * JetFlight.KnockSeconds do
		JetFlight.Step(state, HANDS_OFF, OPEN_SKY, 1 / 60)
		upsideDown = upsideDown or state.frame.UpVector.Y < -0.5
	end
	assert(upsideDown, "it goes over")
	for _ = 1, 120 do
		JetFlight.Step(state, HANDS_OFF, OPEN_SKY, 1 / 60)
	end
	assert(state.frame.UpVector.Y > 0.9, `and comes level again: {state.frame.UpVector.Y}`)
	assert(state.frame.Position.Y > 200, "it has not fallen out of the sky")
	assert(not state.stalled, "and still flies")
end)

-- Looks for `seconds` at what `seen` says it sees, and says whether it has it at the end.
local function look(lock: any, seconds: number, seen: any): boolean
	local has = false
	for _ = 1, math.round(seconds * 60) do
		has = JetContract.Track(lock, seen, 1 / 60)
	end
	return has
end

test("a lock takes a moment, and a tower in between does not end it", function()
	local lock, hold = JetContract.NoLock(), JetContract.Missile.holdSeconds
	assert(not look(lock, hold / 2, "kaiju"), "not at once")
	assert(look(lock, hold, "kaiju"), "after that it has it")
	assert(look(lock, JetContract.Missile.graceSeconds / 2, nil), "still, behind a tower")
	assert(look(lock, 0.1, "kaiju"), "and out again")
	assert(not look(lock, JetContract.Missile.graceSeconds + 0.1, nil), "but not for ever")
	assert(lock.target == nil and lock.held == 0, "it starts again from nothing")
end)

test("a lock does not jump to whatever comes past", function()
	local lock = JetContract.NoLock()
	look(lock, 1, "kaiju")
	assert(look(lock, 0.2, "flier"), "the kaiju is still what it has")
	assert(lock.target == "kaiju", tostring(lock.target))
	assert(not look(lock, JetContract.Missile.graceSeconds, "flier"), "the flier starts anew")
	assert(lock.target == "flier", tostring(lock.target))
	assert(look(lock, JetContract.Missile.holdSeconds, "flier"), "and is had in its turn")
end)

test("the gun leads what moves, and says so when it is too far", function()
	local gun = JetContract.Gun
	local still = JetContract.Lead(Vector3.zero, 120, Vector3.new(0, 0, -200), Vector3.zero)
	assert(still and (still - Vector3.new(0, 0, -200)).Magnitude < 1e-3, "straight at it")
	local way = Vector3.new(90, 0, 0)
	local ahead = JetContract.Lead(Vector3.zero, 120, Vector3.new(0, 0, -200), way)
	assert(ahead and ahead.X > 10, "in front of it")
	-- A round that leaves for there now and the thing itself arrive together.
	local seconds = ahead.Magnitude / (gun.speed + 120)
	local there = Vector3.new(0, 0, -200) + way * seconds
	assert((there - ahead).Magnitude < 1.5, `{(there - ahead).Magnitude} studs out`)
	local far = Vector3.new(0, 0, -(gun.speed + 120) * gun.life - 20)
	assert(JetContract.Lead(Vector3.zero, 120, far, Vector3.zero) == nil, "out of reach")
end)

print(`jet_contract: {passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
