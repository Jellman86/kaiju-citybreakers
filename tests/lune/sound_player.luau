--!strict

-- Runs the real AudioController and Sfx through two rounds, with stand-ins for the engine:
-- nothing is heard, but what is playing can be counted. What should be on when is in
-- sound_rules.luau.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/sound_player.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local CFrame = roblox.CFrame
local WorldPlan = require("./support/plan")()

-- The engine ----------------------------------------------------------------------------

local now = 1000
local waiting: { { at: number, thread: thread, arguments: { any } } } = {}
local instances: { any } = {}
-- How often each recording has been started. A voice plays one thing after another.
local started = {} :: { [string]: number }

local function resume(thread: thread, ...: any)
	local ok, problem = coroutine.resume(thread, ...)
	assert(ok, problem)
end

local function newSignal(): any
	local handlers = {}
	return {
		Connect = function(_self: any, handler: any)
			handlers[handler] = true
			return {
				Disconnect = function()
					handlers[handler] = nil
				end,
			}
		end,
		Fire = function(_self: any, ...: any)
			for handler in table.clone(handlers) do
				handler(...)
			end
		end,
	}
end

local function newInstance(class: string): any
	local attributes, changed = {}, {}
	local instance: any = {
		ClassName = class,
		Name = class,
		IsPlaying = false,
		IsReady = true,
		TimePosition = 0,
		Volume = 1,
		Ended = newSignal(),
	}
	function instance.Destroy(self: any)
		self.IsDestroyed = true
		self.IsPlaying = false
		for _, other in instances do
			if other.Parent == self and not other.IsDestroyed then
				other:Destroy()
			end
		end
	end
	function instance.Play(self: any)
		assert(not self.IsDestroyed, "played after it was destroyed")
		self.IsPlaying = true
		self.starts = (self.starts or 0) + 1
		if self.Asset then
			started[self.Asset] = (started[self.Asset] or 0) + 1
		end
	end
	function instance.Stop(self: any)
		self.IsPlaying = false
	end
	function instance.SetDistanceAttenuation() end
	function instance.GetAttribute(_self: any, name: string): any
		return attributes[name]
	end
	function instance.SetAttribute(_self: any, name: string, value: any)
		if attributes[name] ~= value then
			attributes[name] = value
			if changed[name] then
				changed[name]:Fire()
			end
		end
	end
	function instance.GetAttributeChangedSignal(_self: any, name: string): any
		changed[name] = changed[name] or newSignal()
		return changed[name]
	end
	instance.GetPropertyChangedSignal = instance.GetAttributeChangedSignal
	table.insert(instances, instance)
	return instance
end

local task = {
	delay = function(seconds: number, body: any, ...: any)
		local thread = if type(body) == "thread" then body else coroutine.create(body)
		table.insert(
			waiting,
			{ at = now + math.max(seconds, 0), thread = thread, arguments = { ... } }
		)
	end,
	spawn = function(body: any, ...: any)
		resume(coroutine.create(body), ...)
	end,
	wait = function(seconds: number)
		table.insert(waiting, { at = now + seconds, thread = coroutine.running(), arguments = {} })
		coroutine.yield()
	end,
}

local heartbeat = newSignal()
local player = newInstance("Player")
local sounds = newInstance("SoundService")
local camera = newInstance("Camera")
camera.CFrame = CFrame.new(0, 100, 0)
local services = {
	Players = { LocalPlayer = player },
	RunService = {
		Heartbeat = heartbeat,
		IsStudio = function()
			return true
		end,
	},
	SoundService = sounds,
}
local workspace = newInstance("Workspace")
workspace.CurrentCamera = camera
workspace.Terrain = newInstance("Terrain")
function workspace.GetServerTimeNow(): number
	return now
end

-- The game ------------------------------------------------------------------------------

local role, inLobby = "Spectator", true
local intel: any = nil
local size = 1
local flooded: { [string]: number } = {}
local modules: { [string]: any } = {
	WorldPlan = WorldPlan,
	PlayerRole = {
		IsKaiju = function()
			return role == "Kaiju"
		end,
		IsSpectator = function()
			return role == "Spectator"
		end,
	},
	LobbyContract = {
		IsInLobby = function()
			return inLobby
		end,
	},
	KaijuIntel = {
		LingerSeconds = 3,
		Read = function()
			return intel
		end,
	},
	KaijuLocator = { Character = function() end },
	KaijuForm = {
		Stature = 1.65,
		Of = function()
			return { scale = size * 1.65 }
		end,
	},
	RoundTwist = {
		Night = "night",
		Is = function()
			return false
		end,
	},
	GameMode = {
		IsRuin = function()
			return false
		end,
	},
	DeepWater = {
		FloodedFor = function(cityId: string)
			return flooded[cityId]
		end,
		IsDry = function()
			return true
		end,
	},
	LastStandRules = {
		IsOn = function()
			return false
		end,
	},
	Types = {},
}
local FILES = {
	SoundRules = "src/shared/SoundRules.luau",
	SoundLevels = "src/shared/SoundLevels.luau",
	MoonRules = "src/shared/MoonRules.luau",
	CityCoreContract = "src/shared/CityCoreContract.luau",
	SoundBeds = "src/client/Effects/SoundBeds.luau",
	Sfx = "src/client/Effects/Sfx.luau",
	AudioController = "src/client/Controllers/AudioController.luau",
}

-- A path is only good for the last name in it.
local function path(name: string): any
	return setmetatable({ last = name }, {
		__index = function(_self: any, key: string)
			return path(key)
		end,
	})
end

local function import(at: any): any
	local name = rawget(at, "last")
	if modules[name] == nil then
		local file = FILES[name]
		assert(file, `nothing stands in for {name}`)
		local seed = 1
		modules[name] = luau.load(fs.readFile(file), {
			debugName = name,
			environment = {
				math = math,
				table = table,
				string = string,
				type = type,
				typeof = roblox.typeof or typeof,
				next = next,
				tostring = tostring,
				setmetatable = setmetatable,
				Vector3 = Vector3,
				CFrame = CFrame,
				NumberRange = roblox.NumberRange,
				Enum = roblox.Enum,
				Color3 = roblox.Color3,
				task = task,
				os = {
					clock = function()
						return now
					end,
				},
				Instance = { new = newInstance },
				Random = {
					new = function()
						local dice: any = {}
						function dice.NextNumber(_self: any, low: number, high: number): number
							seed = (seed * 1103515245 + 12345) % 2147483648
							return low + (high - low) * seed / 2147483648
						end
						function dice.NextInteger(self: any, low: number, high: number): number
							return math.min(high, math.floor(self:NextNumber(low, high + 1)))
						end
						return dice
					end,
				},
				workspace = workspace,
				game = {
					GetService = function(_self: any, service: string): any
						return services[service] or path(service)
					end,
				},
				script = path("script"),
				require = import,
			} :: { [string]: any },
		})()
	end
	return modules[name]
end

local Sfx = import(path("Sfx"))
local Rules = import(path("SoundRules"))
local SoundBeds = import(path("SoundBeds"))
local AudioController = import(path("AudioController"))

local snapshot: any = nil
local changed = newSignal()
local endsAt = math.huge
local struck = newSignal()
local controller = AudioController.new({
	GetSnapshot = function()
		return snapshot
	end,
	GetRemainingSeconds = function()
		return endsAt - now
	end,
	OnChanged = function(_self: any, handler: any)
		local connection = changed:Connect(handler)
		return function()
			connection.Disconnect()
		end
	end,
}, { OnClientEvent = struck })

local ISLAND = WorldPlan.CitiesOf("island")
local health: { [string]: number } = {}
local function send(phase: string, more: { [string]: any }?)
	local cores = {}
	for _, city in ISLAND do
		local left = health[city.cityId] or 1000
		table.insert(cores, {
			cityId = city.cityId,
			state = if left <= 0 then "Destroyed" elseif left < 1000 then "Damaged" else "Intact",
			health = left,
			maxHealth = 1000,
			position = city.center,
		})
	end
	snapshot = {
		phase = phase,
		endsAt = endsAt,
		kaijuHealth = 5000,
		kaijuMaxHealth = 5000,
		coreSnapshots = cores,
	}
	for key, value in more or {} do
		snapshot[key] = value
	end
	changed:Fire(snapshot)
end

-- Every recording that is playing, by the fader it goes to.
local function playing(bus: string?): { any }
	local found = {}
	for _, instance in instances do
		if instance.ClassName == "AudioPlayer" and instance.IsPlaying then
			local parent = instance.Parent
			if not bus or (parent and parent.Name == bus) then
				table.insert(found, instance)
			end
		end
	end
	return found
end

local MUSIC, PLACES, CUES =
	"CitybreakersMusicFader", "CitybreakersPlacesFader", "CitybreakersCueFader"
local most = 0
local function run(seconds: number, eachStep: ((at: number) -> ())?)
	for _ = 1, seconds * 30 do
		now += 1 / 30
		local due = {}
		for index = #waiting, 1, -1 do
			if waiting[index].at <= now then
				table.insert(due, table.remove(waiting, index))
			end
		end
		table.sort(due, function(a: any, b: any)
			return a.at < b.at
		end)
		for _, each in due do
			resume(each.thread, table.unpack(each.arguments))
		end
		if eachStep then
			eachStep(now)
		end
		heartbeat:Fire(1 / 30)
		local all = #playing()
		most = math.max(most, all)
		assert(all <= Rules.Most, `{all} at once`)
		assert(#playing(MUSIC) <= 2 and #playing(PLACES) <= 2)
	end
end

local function on(bus: string): string
	local names = {}
	for _, each in playing(bus) do
		table.insert(names, each.Name)
	end
	table.sort(names)
	return table.concat(names, " ")
end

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

local function hears(bus: string, wanted: string)
	assert(on(bus) == wanted, `{on(bus)}, not {wanted}`)
end

local function stand(position: any)
	camera.CFrame = CFrame.new(position)
	player.Character = { PrimaryPart = { Position = position } }
end

local COUNTRY = Vector3.new(-1200, WorldPlan.BaseHeight(-1200, -600) + 60, -600)
local city = ISLAND[1]
local IN_CITY = city.center + Vector3.new(0, 70, 0)

-- The rounds ----------------------------------------------------------------------------

stand(Vector3.new(1560, 340, -60))
controller:Start()

test("the lobby has its own track, and the first minute loads first", function()
	send("Waiting")
	run(3)
	hears(MUSIC, "Lobby")
	local early = #instances
	run(60)
	assert(#instances > early + 20, "the rest never came")
	for _, instance in instances do
		assert(instance.ClassName ~= "AudioPlayer" or instance.Asset, "one without a recording")
	end
end)

for round = 1, 2 do
	test(`round {round}: from calm to tense and to the end`, function()
		health = {}
		flooded = {}
		endsAt = now + 5
		send("Countdown")
		run(3)
		hears(MUSIC, "Lobby")
		role, inLobby = "Kaiju", false
		stand(COUNTRY)
		endsAt = now + 600
		send("Active")
		run(1)
		hears(CUES, "Start")
		assert(controller._music.bus.Volume == 0, "the track goes on under it")
		run(20)
		hears(CUES, "")
		hears(MUSIC, "Calm")
		assert(controller._music.bus.Volume == 1)

		stand(IN_CITY)
		run(6)
		hears(MUSIC, "Tense")
		hears(PLACES, "City")

		health[city.cityId] = 200
		send("Active")
		run(8)
		hears(MUSIC, "Final")

		health[city.cityId] = 0
		send("Active")
		run(1.5)
		hears(CUES, "City")
		run(40)
		hears(PLACES, "Wind")
		hears(MUSIC, "Calm")

		endsAt = now + 100
		run(8)
		hears(MUSIC, "Final")
		send("Results", { winnerTeam = "Kaiju", card = { side = "Kaiju" } })
		role, inLobby = "Spectator", true
		run(1)
		hears(CUES, "Won")
		run(15)
		hears(MUSIC, "Lobby")
		hears(CUES, "")
	end)
end

test("a commander only hears what they have been told", function()
	role, inLobby, endsAt = "Human", false, now + 600
	health = {}
	stand(COUNTRY)
	send("Countdown")
	run(1)
	send("Active")
	intel = { spotted = false, position = city.center, seenAt = now - 60 }
	run(30)
	hears(MUSIC, "Calm")
	intel = { spotted = true, position = city.center, seenAt = now }
	run(5)
	hears(MUSIC, "Tense")
end)

test("a track goes on from where it was, and the last one starts over", function()
	local calm, last = SoundBeds.Music.Calm, SoundBeds.Music.Final
	assert(not calm.restarts and last.restarts)
	playing(MUSIC)[1].TimePosition = 33
	intel = nil
	run(40)
	hears(MUSIC, "Calm")
	intel = { spotted = true, position = city.center, seenAt = now }
	run(20)
	assert(playing(MUSIC)[1].TimePosition == 33)
end)

test("an alarm keeps the music down for as long as it lasts", function()
	Sfx.Play("Alarm")
	run(2)
	assert(math.abs(controller._music.bus.Volume - 0.3) < 1e-6)
	run(6)
	assert(controller._music.bus.Volume == 1)
end)

test("an evolution has its piece, and nothing for those in the lobby", function()
	Sfx.Moment("Evolve")
	run(1)
	hears(CUES, "Evolve")
	run(6)
	inLobby = true
	Sfx.Moment("Evolve")
	run(1)
	hears(CUES, "")
	inLobby = false
end)

test("outside the domes on the moon everything is muffled", function()
	local dome = WorldPlan.CitiesOf("moon")[1]
	local muffler = controller._muffler
	assert(muffler.Bypass == true)
	stand(dome.center + Vector3.new(0, 60, 0))
	run(3)
	hears(PLACES, "Dome")
	assert(muffler.Bypass == true)
	stand(dome.center + Vector3.new(WorldPlan.DomeRadius + 60, 60, 0))
	run(6)
	hears(PLACES, "Space")
	assert(muffler.Bypass == false and muffler.Frequency < 900)
	flooded[dome.cityId] = 5
	stand(dome.center + Vector3.new(0, 60, 0))
	run(6)
	assert(muffler.Frequency > 3000 and muffler.Frequency < 6000)
	stand(IN_CITY)
	run(6)
	assert(muffler.Bypass == true)
end)

test("in the worst battle there is there are never too many", function()
	local names = {}
	for name in Sfx.Definitions do
		table.insert(names, name)
	end
	table.sort(names)
	local loops = {}
	for _, name in { "Rotor", "EngineTank", "Jets", "Beam", "Bombers", "FloodRun", "WorksHum" } do
		table.insert(loops, Sfx.Loop(name, IN_CITY) or false)
	end
	local turn = 0
	most = 0
	run(20, function()
		for _ = 1, 5 do
			turn = turn % #names + 1
			Sfx.Play(names[turn], IN_CITY + Vector3.new(turn * 3, 0, 40))
		end
		-- The same big blow has to get through all the same.
		Sfx.Play("Slam", IN_CITY)
		struck:Fire({
			structureId = "core_ArcPowerPlant",
			state = "Damaged",
			attackType = "Smash",
			position = IN_CITY,
		})
	end)
	assert(most >= 18, `only {most}, so this proves nothing`)
	for _, loop in loops do
		if loop then
			loop:Stop()
		end
	end
	run(20)
	assert(Sfx.Count() == 0, `{Sfx.Count()} are left`)
	-- As many again may start, so none of them has been forgotten.
	local again = Sfx.Loop("Beam", IN_CITY)
	assert(again)
	again:Stop()
	run(1)
end)

local STEPS = { "rbxassetid://9125404769", "rbxassetid://9125404774" }
local function startsOf(assets: { string }): number
	local count = 0
	for _, asset in assets do
		count += started[asset] or 0
	end
	return count
end

test("every step of a kaiju is heard, at a walk and at a run", function()
	-- It walks at 46 studs a second, 1.45 times that in the open and 1.55 times that at a run,
	-- and a stride is 27 studs for its size (CityDecorController).
	for _, pace in { 46, 46 * 1.45, 46 * 1.45 * 1.55 } do
		run(3)
		local before = startsOf(STEPS)
		for _ = 1, 12 do
			Sfx.Play("Footstep", IN_CITY)
			run(27 * 1.65 / pace)
		end
		local heard = startsOf(STEPS) - before
		assert(heard == 12, `{heard} of 12 at {pace}`)
	end
end)

test("a kaiju that has just woken is not as low as it goes, and a grown one is lower", function()
	local function speedOf(scale: number): number
		size = scale
		run(6)
		Sfx.Play("SmashFinish", IN_CITY)
		local found = 0
		for _, each in playing() do
			if each.Asset == "rbxassetid://9118614998" then
				found = each.PlaybackSpeed
			end
		end
		size = 1
		return found
	end
	local young, grown = speedOf(1), speedOf(1.2)
	assert(young >= 0.7 and young <= 0.8, `{young}`)
	assert(grown < 0.61 and grown > 0.5, `{grown}`)
end)

test("small things make way for a big one, and come back", function()
	run(6)
	local engine = Sfx.Loop("EngineCar", IN_CITY, 3)
	local source = engine.layers[1].player
	local full = source.Volume
	assert(full > 0)
	Sfx.Play("CoreDestroyed", IN_CITY + Vector3.new(0, 0, 40))
	assert(source.Volume == full, "what this player drives stays as it is")
	engine:Stop()
	run(8)
	local jets = Sfx.Loop("Jets", IN_CITY)
	source = jets.layers[1].player
	full = source.Volume
	Sfx.Play("CoreDestroyed", IN_CITY + Vector3.new(0, 0, 40))
	assert(source.Volume < full * 0.6, `{source.Volume} of {full}`)
	jets:SetVolume(1)
	assert(source.Volume < full * 0.6, "it is told again and forgets")
	run(5)
	assert(math.abs(source.Volume - full) < 1e-6, `{source.Volume} of {full}`)
	-- One on the other side of the map is no reason to.
	run(3)
	Sfx.Play("Slam", IN_CITY + Vector3.new(1500, 0, 0))
	assert(math.abs(source.Volume - full) < 1e-6)
	jets:Stop()
	run(2)
end)

test("the same recording does not come twice in a row", function()
	run(4)
	local last = ""
	for _ = 1, 12 do
		local seen = {} :: { [any]: number }
		for _, instance in instances do
			seen[instance] = instance.starts or 0
		end
		Sfx.Play("Capture")
		Sfx.Play("Crunch", IN_CITY)
		local found = ""
		for _, instance in instances do
			if
				(instance.starts or 0) > (seen[instance] or 0)
				and string.find(instance.Asset or "", "91165", 1, true)
			then
				found = instance.Asset
			end
		end
		assert(found ~= "" and found ~= last, `{found} after {last}`)
		last = found
		run(1.6)
	end
end)

test("a warning for this player is heard straight after the siren", function()
	run(7)
	Sfx.Play("Alarm")
	run(0.5)
	local before = #playing()
	Sfx.Play("Danger")
	assert(#playing() > before)
	run(6)
end)

test("ten clicks in two seconds are ten clicks", function()
	local before = 0
	for _, instance in instances do
		before += instance.starts or 0
	end
	for _ = 1, 10 do
		Sfx.Play("Click")
		run(0.2)
	end
	local after = 0
	for _, instance in instances do
		after += instance.starts or 0
	end
	assert(after - before >= 10, `{after - before}`)
end)

test("a blow on a core is heard, one of the beam is not", function()
	local function blow(with: string): number
		local before = #playing()
		struck:Fire({
			structureId = "core_ArcPowerPlant",
			state = "Damaged",
			attackType = with,
			position = IN_CITY,
		})
		return #playing() - before
	end
	run(1)
	local beam, smash = blow("Beam"), blow("Smash")
	assert(beam == 0 and smash == 4, `{beam} and {smash}`)
end)

test("in Studio anything can be put on by name", function()
	for name in SoundBeds.Places do
		sounds:SetAttribute("Listen", `Place:{name}`)
		run(5)
		hears(PLACES, name)
	end
	for name in SoundBeds.Music do
		sounds:SetAttribute("Listen", `Music:{name}`)
		run(6)
		hears(MUSIC, name)
	end
	for name in SoundBeds.Cues do
		sounds:SetAttribute("Listen", `Cue:{name}`)
		run(2)
		hears(CUES, name)
		run(12)
	end
	sounds:SetAttribute("Listen", "Slam")
	assert(sounds:GetAttribute("Listen") == "")
	run(25)
	hears(PLACES, "City")
end)

test("nothing piles up", function()
	local count = 0
	for _, instance in instances do
		if instance.ClassName == "Attachment" and not instance.IsDestroyed then
			count += 1
		end
	end
	assert(count <= Rules.Most - Rules.Kept, `{count} voices`)
end)

test("it can be taken away", function()
	controller:Destroy()
	run(5)
	assert(#playing(MUSIC) + #playing(PLACES) + #playing(CUES) == 0)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
