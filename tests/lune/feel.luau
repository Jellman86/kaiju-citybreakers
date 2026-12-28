--!strict

-- FeelController with stand-ins for the engine: what is heard and felt when somebody is hit,
-- on foot, as the kaiju or in a vehicle, when a core goes and when it is over.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local function signal(): any
	local listeners = {}
	return {
		Connect = function(_self: any, listener: (...any) -> ())
			listeners[listener] = true
			return {
				Disconnect = function()
					listeners[listener] = nil
				end,
			}
		end,
		Fire = function(_self: any, ...: any)
			for listener in table.clone(listeners) do
				listener(...)
			end
		end,
	}
end

local function thing(attributes: { [string]: any }): any
	local changed: { [string]: any } = {}
	local self: any = {}
	function self.GetAttribute(_self: any, name: string): any
		return attributes[name]
	end
	function self.GetAttributeChangedSignal(_self: any, name: string): any
		changed[name] = changed[name] or signal()
		return changed[name]
	end
	function self.SetAttribute(_self: any, name: string, value: any)
		attributes[name] = value
		if changed[name] then
			changed[name]:Fire()
		end
	end
	return self
end

local now, role, ride = 100, "Human", "OnFoot"
local heard, felt, shaken = {} :: { string }, {} :: { string }, 0
local rideChanged = signal()
local humanoid = {
	Health = 100,
	MaxHealth = 100,
	HealthChanged = signal(),
	IsA = function()
		return true
	end,
}
local body = {
	WaitForChild = function()
		return humanoid
	end,
	GetPivot = function()
		return { Position = roblox.Vector3.zero }
	end,
}
local player = thing({ RoundActive = true, AssignedCityId = "a" })
player.UserId, player.Character, player.CharacterAdded = 7, body, signal()
local tank = thing({ DriverUserId = 7, VehicleHealth = 50, VehicleMaxHealth = 50 })

local modules: { [string]: any } = {
	CameraShake = {
		AddAt = function(_at: any, _amount: number, _radius: number, feel: string?)
			shaken += 1
			if feel then
				table.insert(felt, feel)
			end
		end,
	},
	ControlMode = {
		Get = function()
			return ride, "x"
		end,
		OnChanged = function(callback: () -> ())
			rideChanged:Connect(callback)
		end,
	},
	KaijuLocator = {
		Character = function()
			return body
		end,
	},
	PlayerRole = {
		IsKaiju = function()
			return role == "Kaiju"
		end,
	},
	Rumble = {
		Play = function(name: string)
			table.insert(felt, name)
		end,
	},
	Sfx = {
		Play = function(name: string)
			table.insert(heard, name)
		end,
	},
	TurretContract = { Tag = "Gun", Attribute = {} },
	VehicleContract = {
		Tag = "Vehicle",
		Attribute = {
			Health = "VehicleHealth",
			MaxHealth = "VehicleMaxHealth",
			DriverUserId = "DriverUserId",
		},
	},
}

local function path(name: string): any
	return setmetatable({ last = name }, {
		__index = function(_self: any, key: string)
			return path(key)
		end,
	})
end

local services: { [string]: any } = {
	CollectionService = {
		GetTagged = function(_self: any, tag: string)
			return if tag == "Vehicle" then { tank } else {}
		end,
	},
	Players = { LocalPlayer = player },
	ReplicatedStorage = path("ReplicatedStorage"),
}

local function import(at: any): any
	local name = rawget(at, "last")
	if name == "RumbleRules" then
		return luau.load(fs.readFile("src/shared/RumbleRules.luau"), { debugName = name })()
	end
	return assert(modules[name], `nothing stands in for {name}`)
end

local controller = luau.load(fs.readFile("src/client/Controllers/FeelController.luau"), {
	debugName = "FeelController",
	environment = {
		require = import,
		script = path("script"),
		os = {
			clock = function()
				return now
			end,
		},
		-- Whatever comes later comes at once.
		task = {
			spawn = function(call: (...any) -> (), ...: any)
				call(...)
			end,
			delay = function(_seconds: number, call: (...any) -> (), ...: any)
				call(...)
			end,
		},
		game = {
			GetService = function(_self: any, name: string): any
				return services[name]
			end,
		},
	} :: any,
})()

local tell: (snapshot: any) -> () = nil :: any
controller.Start({
	OnChanged = function(_self: any, listener: (any) -> ())
		tell = listener
	end,
})

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	table.clear(heard)
	table.clear(felt)
	shaken = 0
	now += 60
	local ok, message = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {message}`)
	end
end

local function health(value: number)
	humanoid.Health = value
	humanoid.HealthChanged:Fire(value)
end
local function said(list: { string }, wanted: string)
	assert(table.concat(list, " ") == wanted, `"{table.concat(list, " ")}", not "{wanted}"`)
end

test("a commander hears and feels being hit, and not getting better", function()
	health(90)
	said(heard, "Hurt")
	said(felt, "Hurt")
	now += 5
	health(100)
	said(heard, "Hurt")
	now += 5
	health(60)
	said(felt, "Hurt HurtBadly")
end)

test("a new form is no blow", function()
	role = "Kaiju"
	humanoid.MaxHealth = 400
	health(50)
	said(heard, "")
	health(380)
	health(340)
	said(heard, "KaijuHurt")
	role = "Human"
end)

test("whoever sits in something feels what hits that, until they get out", function()
	ride = "Tank"
	rideChanged:Fire()
	tank:SetAttribute("VehicleHealth", 35)
	said(felt, "HurtBadly")
	ride = "OnFoot"
	rideChanged:Fire()
	now += 5
	tank:SetAttribute("VehicleHealth", 5)
	said(felt, "HurtBadly")
end)

test("nothing hurts between rounds", function()
	player:SetAttribute("RoundActive", false)
	health(10)
	said(heard, "")
	player:SetAttribute("RoundActive", true)
end)

local function core(cityId: string, state: string): any
	return { cityId = cityId, state = state, position = roblox.Vector3.zero }
end

test("a core is felt once, and by whoever it is about", function()
	-- That one had gone before they came in.
	tell({ phase = "Active", coreSnapshots = { core("a", "Active"), core("c", "Destroyed") } })
	assert(shaken == 0)
	local gone = { core("a", "Destroyed"), core("c", "Destroyed") }
	tell({ phase = "Active", coreSnapshots = gone })
	tell({ phase = "Active", coreSnapshots = gone })
	assert(shaken == 1, `{shaken}`)
	said(felt, "CoreBreak")
end)

test("a beaten kaiju is heard, and whoever won feels it", function()
	tell({
		phase = "Results",
		winnerTeam = "Human",
		finish = { side = "Kaiju" },
		card = { side = "Human" },
		coreSnapshots = {},
	})
	said(heard, "KaijuDown")
	said(felt, "Floored Won")
	tell({ phase = "Results", winnerTeam = "Human", card = { side = "Human" } })
	said(heard, "KaijuDown")
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
