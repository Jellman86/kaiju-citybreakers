--!strict

-- What becomes of somebody who is as good as knocked out while they are still in the air:
-- the real Launch, Flights and ClimbService, with bodies made of tables (FlightRules has its
-- own test). Nothing here falls or is thrown, so where a body is, is said by hand.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/last_chance.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local Vector3 = roblox.Vector3
local STILL = Vector3.new(0, 0, 0)
local BACK = Vector3.new(0, 73, 39)
local TORQUE = 500

local phase = "Active"
local steps = {} :: { [any]: (number) -> () }
local people = {} :: { any }
local Players: any = {}

local Thing = {}
Thing.__index = Thing
local function thing(class: string, name: string, more: { [string]: any }?): any
	local made = more or {}
	made.ClassName, made.Name = class, name
	made.attributes, made.children = {}, {}
	return setmetatable(made, Thing)
end
function Thing.IsA(self: any, class: string): boolean
	return self.ClassName == class or (class == "BasePart" and self.ClassName == "Part")
end
function Thing.GetAttribute(self: any, name: string): any
	return self.attributes[name]
end
function Thing.SetAttribute(self: any, name: string, value: any)
	self.attributes[name] = value
end
function Thing.FindFirstChild(self: any, name: string): any
	for _, child in self.children do
		if child.Name == name then
			return child
		end
	end
	return nil
end
function Thing.FindFirstChildOfClass(self: any, class: string): any
	for _, child in self.children do
		if child.ClassName == class and child.Parent == self then
			return child
		end
	end
	return nil
end
function Thing.GetDescendants(self: any): { any }
	return self.children
end
function Thing.IsDescendantOf(self: any): boolean
	return self.Parent ~= nil
end
function Thing.GetPivot(_: any): any
	return { Position = STILL, LookVector = Vector3.new(0, 0, -1) }
end
function Thing.Destroy(self: any)
	self.Parent = nil
end
function Thing.CanSetNetworkOwnership(self: any): boolean
	return not self.Anchored
end
function Thing.SetNetworkOwner(self: any, owner: any)
	self.owner = owner or "server"
end
function Thing.ApplyImpulse() end
function Thing.TakeDamage(self: any, damage: number)
	self.Health = math.max(0, self.Health - damage)
end

local function put(parent: any, child: any): any
	child.Parent = parent
	table.insert(parent.children, child)
	return child
end

local function part(parent: any, name: string, at: any): any
	local made = put(parent, thing("Part", name, { Position = at, Anchored = false, Size = STILL }))
	made.AssemblyRootPart, made.AssemblyMass = made, 1
	made.AssemblyLinearVelocity, made.AssemblyAngularVelocity = STILL, STILL
	return made
end

local kaiju = thing("Model", "Kaiju", { Parent = true })
put(kaiju, thing("Humanoid", "Humanoid", { Health = 100, MaxHealth = 100 }))
local spot = part(kaiju, "Back", BACK)
spot.attributes.SpotId = "Back"

local function person(at: any): (any, any)
	local body = thing("Model", "Body", { Parent = true })
	local humanoid = put(body, thing("Humanoid", "Humanoid", { Health = 100, MaxHealth = 100 }))
	humanoid.BreakJointsOnDeath, humanoid.PlatformStand = true, false
	part(body, "HumanoidRootPart", at)
	part(body, "UpperTorso", at)
	put(body, thing("AnimationConstraint", "Neck", { MaxTorque = TORQUE, IsKinematic = true }))
	local player = thing("Player", "Bo", { Character = body, UserId = 1, Parent = Players })
	table.clear(people)
	table.insert(people, player)
	return player, body
end

local function signal(): any
	return {
		Connect = function(self: any, run: any)
			steps[self] = run
			return {
				Disconnect = function()
					steps[self] = nil
				end,
			}
		end,
	}
end

function Players.GetPlayers(): { any }
	return people
end
function Players.GetPlayerFromCharacter(_: any, body: any): any
	for _, player in people do
		if player.Character == body then
			return player
		end
	end
	return nil
end
local named = setmetatable({}, {
	__index = function(_, name)
		return name
	end,
})
local SERVICES: { [string]: any } = {
	Players = Players,
	ReplicatedStorage = { Shared = named },
	RunService = { PreSimulation = signal(), Heartbeat = signal() },
}
local modules: { [string]: any } = {}

local function load(path: string): any
	return luau.load(fs.readFile(path), {
		debugName = path,
		environment = {
			Vector3 = Vector3,
			CFrame = roblox.CFrame,
			task = task,
			game = {
				GetService = function(_: any, name: string): any
					return SERVICES[name]
				end,
			},
			workspace = {
				Gravity = 196.2,
				GetServerTimeNow = os.clock,
				Raycast = function() end,
			},
			Enum = { RaycastFilterType = { Exclude = 1 } },
			RaycastParams = {
				new = function()
					return {}
				end,
			},
			Instance = {
				-- It goes among the children once it is told whose it is.
				new = function(class: string)
					return setmetatable({ ClassName = class, attributes = {}, children = {} }, {
						__index = Thing,
						__newindex = function(self: any, key: string, value: any)
							rawset(self, key, value)
							if key == "Parent" then
								table.insert(value.children, self)
							end
						end,
					})
				end,
			},
			typeof = function(value: any): string
				return typeof(value)
			end,
			script = { Parent = setmetatable({ Parent = { World = named } }, getmetatable(named)) },
			require = function(name: any): any
				return modules[name]
			end,
		} :: { [string]: any },
	})()
end

modules.LaunchRules = load("src/shared/LaunchRules.luau")
modules.FlightRules = load("src/shared/FlightRules.luau")
modules.BodyThrow = {
	Middle = function(body: any): any
		return body:FindFirstChild("UpperTorso")
	end,
	Parts = function(body: any): { any }
		local parts = {}
		for _, child in body.children do
			if child.ClassName == "Part" then
				table.insert(parts, child)
			end
		end
		return parts
	end,
	Lean = function() end,
	Send = function() end,
}
modules.KaijuLocator = {
	AiUserId = 0,
	Character = function(): any
		return kaiju
	end,
}
modules.RampageRules = { StruckAttribute = "Struck" }
modules.RoundTwist = {
	FlingTimes = function(): number
		return 1
	end,
}
modules.MoonRules = {
	GravityAt = function(): number
		return 196.2
	end,
}
modules.ClimbRules = {
	Attribute = {
		On = "On",
		Since = "Since",
		Hold = "Hold",
		Riders = "Riders",
		RestsUntil = "Rests",
		SetsAt = "SetsAt",
		BlowsAt = "BlowsAt",
		Blew = "Blew",
	},
	SetSeconds = 4,
	FuseSeconds = 2,
	SpotId = "Back",
	Holds = 4,
	Reach = 12,
	ReachSlack = 8,
	AiPatience = { Min = 4, Max = 8 },
	IsOn = function(body: any): boolean
		return body:GetAttribute("On") ~= nil
	end,
}
modules.GrabTarget = {
	IsTaken = function(body: any): boolean
		return body:GetAttribute("HeldBy") ~= nil
	end,
}
modules.PlayerRole = {
	IsHuman = function(): boolean
		return true
	end,
}
modules.VehicleContract = {
	IsOnFoot = function(): boolean
		return true
	end,
}
modules.WeakSpotContract = { Attribute = { Id = "SpotId" } }
modules.FreeBody = load("src/server/World/FreeBody.luau")
modules.Flights = load("src/server/World/Flights.luau")
modules.Launch = load("src/server/World/Launch.luau")
local Flights, Launch = modules.Flights, modules.Launch

local ClimbService = load("src/server/Services/ClimbService.luau")
local climb: any = setmetatable({
	_roundService = {
		GetPhase = function(): string
			return phase
		end,
	},
	_rides = {},
	_random = {
		NextNumber = function(): number
			return 5
		end,
	},
	_kaiju = kaiju,
	_spot = spot,
}, ClimbService)
Flights.SetClimb({
	back = function(): (any, any)
		return climb:_back()
	end,
	mayHold = function(player: any): boolean
		return climb:_mayHold(player)
	end,
	catch = function(body: any): boolean
		return climb:_catch(body)
	end,
})

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	phase = "Active"
	table.clear(climb._rides)
	spot.Position = BACK
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

local BESIDE = Vector3.new(0, 3, -60)
local function smash(body: any): boolean
	return Launch.Strike(body, body:FindFirstChildOfClass("Humanoid"), 1000, STILL, "Smash")
end
-- Knocked out beside the kaiju, with a chance.
local function dangling(): (any, any, any)
	local player, body = person(BESIDE)
	assert(smash(body) and Flights.HasChance(body), "there is no chance")
	return player, body, body:FindFirstChildOfClass("Humanoid")
end
local function step()
	for _, run in table.clone(steps) do
		run(1 / 60)
	end
end
local function move(body: any, at: any, velocity: any)
	for _, one in modules.BodyThrow.Parts(body) do
		one.Position, one.AssemblyLinearVelocity = at, velocity
	end
end

test("a chance is one sliver of health, and the server has the body", function()
	local _, body, humanoid = dangling()
	assert(humanoid.Health == 1 and humanoid.PlatformStand)
	assert(body:FindFirstChild("UpperTorso").owner == "server")
	assert(body:FindFirstChild("Neck").MaxTorque == 0)
	assert(body:FindFirstChildOfClass("ForceField"), "anything at all finishes them")
	Launch.Cancel(body)
end)

test("nothing else hits them while it lasts", function()
	local _, body, humanoid = dangling()
	body:SetAttribute("Struck", nil)
	local from = body:GetAttribute("FlungFrom")
	move(body, BESIDE + Vector3.new(0, 40, 0), STILL)
	assert(not smash(body), "a second smash did something")
	assert(not Launch.Strike(body, humanoid, 0.5, STILL, "Vacuum"), "the vacuum did something")
	assert(humanoid.Health == 1 and Flights.HasChance(body))
	assert(body:GetAttribute("FlungFrom") == from, "it is a second flight")
	assert(body:GetAttribute("Tumble") == nil and body:GetAttribute("Struck") == nil)
	Launch.Cancel(body)
end)

test("leaving, an evacuation or the end of the round is no knock-out", function()
	local player, body, humanoid = dangling()
	Launch.CancelAll()
	assert(humanoid.Health == 35, `{humanoid.Health} health`)
	assert(not humanoid.PlatformStand and humanoid.BreakJointsOnDeath)
	assert(body:FindFirstChild("Neck").MaxTorque == TORQUE, "a limb stays limp")
	assert(body:FindFirstChild("Neck").IsKinematic)
	assert(body:FindFirstChild("UpperTorso").owner == player, "the server still has the body")
	assert(body:FindFirstChildOfClass("ForceField") == nil, "the shield stays")
	assert(body:GetAttribute("SavedAt") == nil, "they are told that they are saved")
	assert(body:GetAttribute("LastChance") == nil and body:GetAttribute("FlungFrom") == nil)
	assert(next(steps) == nil, "it still runs with nobody in the air")
	-- And whoever is on their feet is left alone.
	humanoid.Health = 80
	Launch.CancelAll()
	assert(humanoid.Health == 80)
end)

test("one chance in each life", function()
	local _, body, humanoid = dangling()
	Launch.Cancel(body)
	smash(body)
	assert(humanoid.Health == 0 and not Flights.HasChance(body))
	local _, other = dangling()
	Launch.Cancel(other)
end)

test("grabbing hold on the way past saves them", function()
	local player, body, humanoid = dangling()
	move(body, BACK + Vector3.new(20, 20, 0), Vector3.new(0, -20, 0))
	step()
	Flights.Press(body)
	step()
	assert(climb._rides[player], "they are not on its back")
	assert(humanoid.Health == 35 and body:GetAttribute("SavedAt"))
	assert(body:FindFirstChild("Neck").MaxTorque == TORQUE)
end)

for what, spoil in
	{
		["the kaiju ran off"] = function()
			spot.Position = BACK + Vector3.new(400, 0, 0)
		end,
		["it is in a fist"] = function(body: any)
			body:SetAttribute("HeldBy", 7)
		end,
		["they are in a seat"] = function(body: any)
			body:FindFirstChildOfClass("Humanoid").SeatPart = spot
		end,
		["the round is decided"] = function()
			phase = "Results"
		end,
	} :: { [string]: (any) -> () }
do
	test(`a grab that cannot work saves nobody: {what}`, function()
		local player, body, humanoid = dangling()
		move(body, BACK + Vector3.new(20, 20, 0), Vector3.new(0, -20, 0))
		step()
		spoil(body)
		assert(not climb:_catch(body))
		assert(climb._rides[player] == nil and body:GetAttribute("SavedAt") == nil)
		assert(humanoid.Health == 1 and Flights.HasChance(body), "the flight has ended")
		Launch.Cancel(body)
	end)
end

test("whoever has just rammed it flies on", function()
	local player, body = person(BACK)
	body:SetAttribute("Tumble", Vector3.new(0, 90, 0))
	body:SetAttribute("ClearedFrom", BACK)
	climb:GrabFlying(player)
	assert(climb._rides[player] == nil and body:GetAttribute("Tumble"), "the flight was cut short")
	-- Anybody else who tumbles past may.
	body:SetAttribute("ClearedFrom", nil)
	climb:GrabFlying(player)
	assert(climb._rides[player] and body:GetAttribute("Tumble") == nil)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
