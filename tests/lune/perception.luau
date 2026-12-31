--!strict

-- Standalone Lune tests for what units and guns see, hear, tell each other and forget
-- (PerceptionRules), with the game's own numbers (Config.Perception).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/perception.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3

local function load(path: string): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			math = math,
			table = table,
			setmetatable = setmetatable,
			Vector3 = Vector3,
			CFrame = roblox.CFrame,
			Color3 = roblox.Color3,
			Enum = roblox.Enum,
		} :: { [string]: any },
	})()
end

local Rules = load("src/shared/PerceptionRules.luau")
local tuning = load("src/shared/Config.luau").Perception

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

local HERE = Vector3.zero
local NORTH = Vector3.new(0, 0, -1)
local STEP = 0.33
local WALK = { speed = 46, isAttacking = false }
local TANK = { sight = 280, halfAngle = tuning.HalfAngleDegrees }

local function ahead(studs: number): any
	return NORTH * studs
end

local function glimpse(target: any, eyes: any?, motion: any?): number
	return Rules.Glimpse(HERE, NORTH, target, eyes or TANK, motion or WALK, tuning)
end

type Watch = { mind: any, now: number }
local function watch(): Watch
	return { mind = Rules.New(0), now = 0 }
end

-- Looks for a while. `target` is nil when something is in the way.
local function look(self: Watch, seconds: number, target: any?, hasArrived: boolean?, motion: any?)
	local till = self.now + seconds
	while self.now < till - 1e-6 do
		self.now += STEP
		local eyes = Rules.Eyes(self.mind, TANK.sight, TANK.halfAngle, tuning)
		local rate = if target then glimpse(target, eyes, motion) else 0
		self.mind = Rules.Step(self.mind, {
			now = self.now,
			dt = STEP,
			isVisible = rate > 0,
			rate = rate,
			position = target,
			velocity = Vector3.new(30, 0, 0),
			hasArrived = hasArrived == true,
		}, tuning)
	end
end

local function secondsToAlert(target: any, motion: any?): number
	local self = watch()
	while self.mind.state ~= "Alert" and self.now < 60 do
		look(self, STEP, target, false, motion)
	end
	return self.now
end

local function alerted(): Watch
	local self = watch()
	look(self, 10, ahead(150))
	assert(self.mind.state == "Alert", self.mind.state)
	return self
end

test("a unit that sees nothing stays on patrol", function()
	local self = watch()
	look(self, 30)
	assert(self.mind.state == "Patrol" and self.mind.awareness == 0, "it woke up")
	assert(self.mind.place == nil, "it knows a place")
end)

test("in front of it and in the open it grows curious, and then sure", function()
	local self = watch()
	local states = {}
	for _ = 1, 40 do
		look(self, STEP, ahead(180))
		if states[#states] ~= self.mind.state then
			table.insert(states, self.mind.state)
		end
	end
	assert(table.concat(states, " ") == "Patrol Curious Alert", table.concat(states, " "))
	assert(self.mind.place == ahead(180), "it knows another place")
end)

test("noticing takes seconds: least up close, most at the edge of sight", function()
	local near, middle, edge =
		secondsToAlert(ahead(60)), secondsToAlert(ahead(180)), secondsToAlert(ahead(275))
	assert(near < middle and middle < edge, `{near} {middle} {edge}`)
	assert(near > 0.5 and near < 1.5, `up close {near}`)
	assert(middle > 1 and middle < 3, `middle {middle}`)
	assert(edge > 2.5 and edge < 7, `edge {edge}`)
end)

test("out of range, or behind and not close, is not seen at all", function()
	assert(glimpse(ahead(281)) == 0, "past its sight")
	assert(glimpse(ahead(-150)) == 0, "behind it")
	local side = Vector3.new(200, 0, -40)
	assert(glimpse(side) == 0, "off to the side")
	assert(glimpse(side, { sight = 280, halfAngle = 120 }) > 0, "a scout sees that far round")
end)

test("a giant is noticed close by from behind, but not at once", function()
	local behind = ahead(-(tuning.NearStuds - 10))
	assert(glimpse(behind) > 0, "it walked right up to it")
	assert(glimpse(behind) < glimpse(-behind) / 2, "as quickly as in front")
	-- Time enough to cover the last of the ground at a walk and hit it.
	local toReach = (tuning.NearStuds - 35) / 46
	assert(secondsToAlert(behind) > toReach, `{secondsToAlert(behind)} against {toReach}`)
end)

test("the edge of the cone is slower than the middle of it", function()
	local angle = math.rad(tuning.HalfAngleDegrees - 3)
	local edge = Vector3.new(math.sin(angle), 0, -math.cos(angle)) * 180
	assert(glimpse(edge) > 0 and glimpse(edge) < glimpse(ahead(180)), "no slower")
end)

test("running and attacking give it away, standing still helps", function()
	local still = glimpse(ahead(180), nil, { speed = 0, isAttacking = false })
	local running = glimpse(ahead(180), nil, { speed = 90, isAttacking = false })
	local attacking = glimpse(ahead(180), nil, { speed = 46, isAttacking = true })
	assert(still < glimpse(ahead(180)), "standing still")
	assert(running > glimpse(ahead(180)), "running")
	assert(attacking > running, "attacking")
end)

test("nonsense positions are not seen", function()
	assert(glimpse(Vector3.new(0 / 0, 0, 0)) == 0, "NaN")
	assert(Rules.Glimpse(HERE, Vector3.zero, ahead(100), TANK, WALK, tuning) > 0, "no facing")
end)

test("behind cover awareness drains away again", function()
	local self = watch()
	look(self, STEP, ahead(180))
	local seen = self.mind.awareness
	assert(seen > 0 and self.mind.state == "Patrol", `{seen} {self.mind.state}`)
	look(self, 1)
	assert(self.mind.awareness < seen, "it does not drain")
	look(self, tuning.DrainSeconds)
	assert(self.mind.awareness == 0, "some is left")
end)

test("curious about nothing, it looks around there and goes home", function()
	local self = watch()
	self.mind = Rules.Cue(self.mind, ahead(200), 0, tuning)
	assert(self.mind.state == "Curious" and self.mind.place == ahead(200), "it did not listen")
	look(self, 6)
	assert(self.mind.state == "Curious", "it gave up on the way")
	look(self, tuning.LookAroundSeconds + 1, nil, true)
	assert(self.mind.state == "Patrol" and self.mind.place == nil, "it is still there")
end)

test("a place it cannot get to does not hold it for ever", function()
	local self = watch()
	self.mind = Rules.Cue(self.mind, ahead(900), 0, tuning)
	look(self, tuning.CuriousSeconds + 1)
	assert(self.mind.state == "Patrol", self.mind.state)
end)

test("lost, it searches the last place IT saw, spot by spot, and then gives up", function()
	local self = alerted()
	look(self, tuning.LoseSeconds - 0.7)
	assert(self.mind.state == "Alert", "it lost it at once")
	look(self, 1.4)
	assert(self.mind.state == "Searching", self.mind.state)
	assert(self.mind.place == ahead(150), "it knows more than it saw")
	assert(Rules.SearchSpot(self.mind, 1, tuning) == ahead(150), "not there first")
	look(self, tuning.LookAroundSeconds + 0.7, nil, true)
	assert(self.mind.step >= 1, "it stands still")
	-- It was last going east.
	local spot = Rules.SearchSpot(self.mind, 1, tuning)
	assert(spot and spot.X > 60, `next spot {spot}`)
	look(self, tuning.SearchSeconds)
	assert(self.mind.state == "Patrol" and self.mind.awareness == 0, self.mind.state)
end)

test("one that is searching finds it again sooner", function()
	local self = alerted()
	look(self, tuning.LoseSeconds + 0.7)
	local since = self.now
	while self.mind.state ~= "Alert" and self.now < since + 20 do
		look(self, STEP, ahead(180))
	end
	assert(self.now - since < secondsToAlert(ahead(180)) * 0.6, `{self.now - since} s`)
end)

test("whoever is fighting follows it all round, and a little further", function()
	local mind = alerted().mind
	local eyes = Rules.Eyes(mind, 280, 65, tuning)
	assert(eyes.halfAngle == 180 and eyes.sight > 280, "as on patrol")
	assert(Rules.Eyes(Rules.New(0), 280, 65, tuning).sight == 280, "on patrol")
end)

test("a noise is about that place, for those in earshot", function()
	assert(Rules.CanHear(HERE, ahead(290), tuning.HearFall), "in earshot")
	assert(not Rules.CanHear(HERE, ahead(310), tuning.HearFall), "too far")
	local self = watch()
	for index = 1, 20 do
		self.mind = Rules.Cue(self.mind, ahead(index * 10), index, tuning)
	end
	assert(self.mind.state == "Curious" and self.mind.awareness < 1, "noise made it sure")
	assert(self.mind.place == ahead(200), "not the last of them")
end)

test("what it sees counts for more than what it hears", function()
	local self = alerted()
	assert(Rules.Cue(self.mind, ahead(-90), self.now, tuning).place == ahead(150), "led away")
	look(self, 1)
	local led = Rules.Cue(self.mind, ahead(-90), self.now, tuning)
	assert(led.place == ahead(-90) and led.state == "Alert", "out of sight it should listen")
end)

test("news starts a search again", function()
	local self = alerted()
	look(self, tuning.LoseSeconds + 12)
	assert(self.mind.state == "Searching", self.mind.state)
	self.mind = Rules.Cue(self.mind, ahead(60), self.now, tuning)
	assert(self.mind.state == "Searching" and self.mind.step == 0, "not begun again")
	look(self, tuning.SearchSeconds - 2)
	assert(self.mind.state == "Searching", "it gave up early")
end)

test("the radio takes a moment, repeats, and only says where", function()
	local self = watch()
	while self.mind.state ~= "Alert" do
		look(self, STEP, ahead(150))
	end
	assert(not Rules.ShouldRadio(self.mind, self.now, tuning), "at once")
	look(self, tuning.RadioDelaySeconds + 0.4, ahead(150))
	assert(Rules.ShouldRadio(self.mind, self.now, tuning), "never")
	self.mind = Rules.Radioed(self.mind, self.now, tuning)
	assert(not Rules.ShouldRadio(self.mind, self.now, tuning), "twice")
	assert(Rules.ShouldRadio(self.mind, self.now + tuning.RadioRepeatSeconds, tuning), "only once")
	local friend = Rules.Cue(Rules.New(0), self.mind.place, self.now, tuning)
	assert(friend.state == "Curious", "Alert by magic")
	assert(not Rules.ShouldRadio(friend, self.now + 60, tuning), "it passes on hearsay")
	look(self, 1)
	assert(not Rules.ShouldRadio(self.mind, self.now + 60, tuning), "it tells what it cannot see")
end)

test("being hit wakes it at once, whatever it was doing", function()
	for _, before in { Rules.New(0), Rules.Cue(Rules.New(0), ahead(100), 0, tuning) } do
		local hit = Rules.Hit(before, ahead(-300), 1)
		assert(hit.state == "Alert" and hit.awareness == 1, hit.state)
		assert(hit.place == ahead(-300), "it does not know from where")
	end
	local self = watch()
	self.mind = Rules.Hit(self.mind, ahead(-300), 0)
	look(self, tuning.LoseSeconds + 1)
	assert(self.mind.state == "Searching", "it never gives up")
end)

test("no rule changes the mind it was given", function()
	local mind = Rules.New(0)
	Rules.Hit(mind, HERE, 1)
	Rules.Cue(mind, HERE, 1, tuning)
	Rules.Radioed(mind, 1, tuning)
	assert(mind.state == "Patrol" and mind.awareness == 0 and mind.nextRadioAt < 0, "it did")
end)

test("units search in different places", function()
	local mind = Rules.Cue(Rules.New(0), HERE, 0, tuning)
	mind.step = 2
	local spots = {}
	for seed = 1, 5 do
		spots[seed] = Rules.SearchSpot(mind, seed, tuning)
		for other = 1, seed - 1 do
			assert((spots[seed] - spots[other]).Magnitude > 30, `{other} and {seed} together`)
		end
	end
	assert(Rules.SearchSpot(Rules.New(0), 1, tuning) == nil, "a search for nothing")
end)

test("a gun needs longer the further off it is, unless it is wide awake", function()
	local function reaction(distance: number, fired: number, hit: number): number
		return Rules.GunReaction(distance, 300, fired, hit, tuning)
	end
	assert(reaction(30, 60, 60) < reaction(280, 60, 60), "distance")
	assert(reaction(0, 60, 60) > 0.2 and reaction(300, 60, 60) <= 3, "bounds")
	assert(reaction(280, 1, 60) == 0, "it was firing")
	assert(reaction(280, 60, 1) == 0, "it was hit")
	assert(reaction(280, math.huge, math.huge) > 0, "it never fired")
end)

test("others are called out only for an attack that lasts", function()
	local fight = Rules.NoteFight(nil, "Harbour", HERE, 100, tuning)
	assert(not Rules.NeedsHelp(fight, 101, tuning), "one blow brought everybody")
	for now = 105, 100 + tuning.HelpAfterSeconds + 5, 5 do
		fight = Rules.NoteFight(fight, "Harbour", ahead(now), now, tuning)
	end
	assert(fight.since == 100 and Rules.NeedsHelp(fight, fight.lastAt + 1, tuning), "no help")
	assert(not Rules.NeedsHelp(fight, fight.lastAt + tuning.FightGapSeconds + 1, tuning), "over")
	local elsewhere = Rules.NoteFight(fight, "Mill", HERE, fight.lastAt + 1, tuning)
	assert(not Rules.NeedsHelp(elsewhere, fight.lastAt + 2, tuning), "a new place starts again")
	local later = fight.lastAt + tuning.FightGapSeconds + 1
	assert(Rules.NoteFight(fight, "Harbour", HERE, later, tuning).since == later, "an old one")
	assert(not Rules.NeedsHelp(nil, 500, tuning), "none")
end)

test("the kaiju is told in one word", function()
	assert(Rules.Word(0, 0, tuning) == "HIDDEN", "nobody")
	assert(Rules.Word(0, 0.2, tuning) == "HIDDEN", "hardly")
	assert(Rules.Word(0, Rules.Rounded(tuning.CuriousAt), tuning) == "NOTICED", "curious")
	assert(Rules.Word(1, 0, tuning) == "SPOTTED", "seen")
	assert(Rules.Rounded(0.4499) == 0.4 and Rules.Rounded(2) == 1, "rounding")
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
