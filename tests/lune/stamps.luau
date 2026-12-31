--!strict

-- LAST STAND!, LAST MINUTE!, the surprises of a round and who finished it are all stamped in
-- the same place. Runs the real TwistController and LastStandController with stand-ins for
-- the engine, and looks how many of them are up at once.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/stamps.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

-- The engine ----------------------------------------------------------------------------

local now = 1000
local waiting: { { at: number, thread: thread } } = {}
local stamps: { any } = {}

local function resume(thread: thread, ...: any)
	local ok, problem = coroutine.resume(thread, ...)
	assert(ok, problem)
end

local function newInstance(class: string): any
	local attributes: { [string]: any }, changed: { [string]: { () -> () } } = {}, {}
	local instance: any = { ClassName = class, Name = class }
	function instance.Destroy(self: any)
		self.IsDestroyed = true
	end
	function instance.GetAttribute(_self: any, name: string): any
		return attributes[name]
	end
	function instance.SetAttribute(_self: any, name: string, value: any)
		if attributes[name] ~= value then
			attributes[name] = value
			for _, handler in changed[name] or {} do
				resume(coroutine.create(handler))
			end
		end
	end
	function instance.GetAttributeChangedSignal(_self: any, name: string): any
		return {
			Connect = function(_signal: any, handler: () -> ())
				changed[name] = changed[name] or {}
				table.insert(changed[name], handler)
			end,
		}
	end
	function instance.WaitForChild(self: any): any
		return self
	end
	if class == "ScreenGui" then
		table.insert(stamps, instance)
	end
	return instance
end

local task = {
	spawn = function(body: any, ...: any)
		resume(coroutine.create(body), ...)
	end,
	wait = function(seconds: number)
		table.insert(waiting, { at = now + seconds, thread = coroutine.running() })
		coroutine.yield()
	end,
}

local player, storage = newInstance("Player"), newInstance("ReplicatedStorage")
player.UserId, player.DisplayName = 7, "Joe"
local workspace = {
	GetServerTimeNow = function(): number
		return now
	end,
}
local services: { [string]: any } = {
	Players = {
		LocalPlayer = player,
		GetPlayers = function()
			return { player }
		end,
	},
	ReplicatedStorage = storage,
	Workspace = workspace,
	TweenService = {
		Create = function()
			return { Play = function() end }
		end,
	},
}

-- The game ------------------------------------------------------------------------------

local function nothing(): any
	return newInstance("Frame")
end
local role = "Human"
local colors = setmetatable({}, {
	__index = function()
		return roblox.Color3.new()
	end,
})
local modules: { [string]: any } = {
	HudScale = {
		Attach = nothing,
		IsCompact = function()
			return false
		end,
	},
	Look = {
		Color = colors,
		Face = {},
		Shape = nothing,
		Icon = nothing,
		Outline = nothing,
		Dress = nothing,
		Pop = nothing,
	},
	UiKit = { Label = nothing },
	LocaleFit = {
		Say = function(words: string): string
			return words
		end,
	},
	MeteorStreaks = { Show = nothing },
	DustPool = { Burst = nothing },
	SignalFlare = { Launch = nothing },
	VehicleContract = {},
	WorldPlan = {},
	MarkerLayer = { Hide = nothing, Show = nothing, Priority = {} },
	Sfx = { Play = nothing },
	Rumble = { Play = nothing },
	SpectateController = {
		IsWatching = function()
			return false
		end,
	},
	PlayerRole = {
		Attribute = "Role",
		IsKaiju = function()
			return role == "Kaiju"
		end,
		IsHuman = function()
			return role == "Human"
		end,
		IsSpectator = function()
			return role == "Spectator"
		end,
	},
	LobbyContract = { Attribute = { Watching = "Watching" } },
	MarkerRules = { LastStand = "LastStand" },
}
local FILES = {
	ComebackRules = "src/shared/ComebackRules.luau",
	FinishRules = "src/shared/FinishRules.luau",
	LastMinute = "src/shared/LastMinute.luau",
	LastStandRules = "src/shared/LastStandRules.luau",
	RespawnRules = "src/shared/RespawnRules.luau",
	RoundTwist = "src/shared/RoundTwist.luau",
	RunRules = "src/shared/RunRules.luau",
	PanelState = "src/client/PanelState.luau",
	TwistController = "src/client/Controllers/TwistController.luau",
	LastStandController = "src/client/Controllers/LastStandController.luau",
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
		modules[name] = luau.load(fs.readFile(file), {
			debugName = name,
			environment = {
				task = task,
				os = {
					clock = function()
						return now
					end,
				},
				typeof = roblox.typeof or typeof,
				Vector2 = roblox.Vector2,
				Vector3 = roblox.Vector3,
				UDim = roblox.UDim,
				UDim2 = roblox.UDim2,
				Enum = roblox.Enum,
				Color3 = roblox.Color3,
				TweenInfo = {
					new = function() end,
				},
				Instance = { new = newInstance },
				game = {
					GetService = function(_self: any, service: string): any
						return services[service]
					end,
				},
				script = path("script"),
				-- Shared modules come from ReplicatedStorage and the rest from beside the script.
				require = import,
			} :: { [string]: any },
		})()
	end
	return modules[name]
end
storage.Shared = path("Shared")

local LastMinute = import(path("LastMinute"))
local PanelState = import(path("PanelState"))
local RoundTwist = import(path("RoundTwist"))
local LastStandRules = import(path("LastStandRules"))

local tell: (snapshot: any) -> ()
import(path("TwistController")).Start({
	OnChanged = function(_self: any, handler: any)
		tell = handler
	end,
})
import(path("LastStandController")).Start()

-- What is on the screen -----------------------------------------------------------------

local function up(): { string }
	local names = {}
	for _, stamp in stamps do
		if not stamp.IsDestroyed then
			table.insert(names, stamp.Name)
		end
	end
	return names
end

-- Goes on for so long and says what was up, in order. Never two at once, and whatever is up
-- keeps the rest quiet.
local function watch(seconds: number): string
	local seen, till = {} :: { string }, now + seconds
	while now < till do
		now += 0.05
		local due = {}
		for index = #waiting, 1, -1 do
			if waiting[index].at <= now then
				table.insert(due, 1, table.remove(waiting, index))
			end
		end
		for _, one in due :: { any } do
			resume(one.thread)
		end
		local names = up()
		assert(#names <= 1, `{table.concat(names, " and ")} are up at once`)
		assert((#names == 1) == (player:GetAttribute(PanelState.Stamp) == true), "nobody was told")
		if names[1] and seen[#seen] ~= names[1] then
			table.insert(seen, names[1])
		end
	end
	return table.concat(seen, ", ")
end

local ATTRIBUTE = LastStandRules.Attribute
local round = 0
local function begin()
	storage:SetAttribute(ATTRIBUTE.At, nil)
	LastMinute.Set(false)
	RoundTwist.SetInPlay({}, "WarmUp")
	player:SetAttribute("NeedsEvacuation", false)
	player:SetAttribute(PanelState.Scene, nil)
	role = "Human"
	round += 1
	tell({ phase = "Countdown", roundNumber = round })
	tell({ phase = "Active", roundNumber = round })
	watch(20)
end

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	begin()
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

test("the last minute waits until LAST STAND! has gone", function()
	storage:SetAttribute(ATTRIBUTE.At, now)
	assert(watch(2) == "LastStandHud")
	LastMinute.Set(true)
	assert(watch(10) == "LastStandHud, TwistHud")
end)

test("neither covers the choice of a new city, and then they take turns", function()
	player:SetAttribute("NeedsEvacuation", true)
	storage:SetAttribute(ATTRIBUTE.At, now)
	watch(2)
	LastMinute.Set(true)
	assert(watch(9) == "", "it was over the choice")
	player:SetAttribute("NeedsEvacuation", false)
	-- Also when the choice and the first stamp together took longer than one waits for a scene.
	local seen = watch(12)
	assert(seen == "LastStandHud, TwistHud" or seen == "TwistHud, LastStandHud", seen)
end)

test("the last minute waits for an evolution", function()
	role = "Kaiju"
	player:SetAttribute(PanelState.Scene, true)
	LastMinute.Set(true)
	assert(watch(2) == "")
	player:SetAttribute(PanelState.Scene, nil)
	assert(watch(5) == "TwistHud")
end)

test("whoever joins in the middle hears of the last stand and of the surprise", function()
	role = "Spectator"
	player:SetAttribute("Role", "Spectator")
	RoundTwist.SetInPlay({ RoundTwist.Get(RoundTwist.Gold) }, "One")
	round += 1
	tell({ phase = "Active", roundNumber = round })
	tell({ phase = "Countdown", roundNumber = round })
	tell({ phase = "Active", roundNumber = round })
	storage:SetAttribute(ATTRIBUTE.At, now)
	assert(watch(2) == "", "it was over the lobby")
	role = "Human"
	player:SetAttribute("Role", "Human")
	assert(watch(12) == "LastStandHud, TwistHud")
end)

test("a comeback is said, with a surprise or without, and otherwise nothing is", function()
	local function start(): string
		round += 1
		tell({ phase = "Countdown", roundNumber = round })
		tell({ phase = "Active", roundNumber = round })
		return watch(12)
	end
	assert(start() == "", "nothing to say")
	player:SetAttribute("Comeback", 1)
	assert(start() == "TwistHud")
	RoundTwist.SetInPlay({ RoundTwist.Get(RoundTwist.Gold) }, "One")
	assert(start() == "TwistHud")
	player:SetAttribute("Comeback", nil)
end)

test("a round that ends takes both away and says who finished it", function()
	storage:SetAttribute(ATTRIBUTE.At, now)
	watch(1)
	LastMinute.Set(true)
	watch(1)
	local finish = { side = "City", kind = "Heart", userId = 7, name = "Joe" }
	-- Whichever of the two reaches this player first.
	LastMinute.Set(false)
	tell({ phase = "Results", roundNumber = round, finish = finish })
	storage:SetAttribute(ATTRIBUTE.At, nil)
	assert(watch(0.3) == "TwistHud")
	watch(5)
	assert(#up() == 0)
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
