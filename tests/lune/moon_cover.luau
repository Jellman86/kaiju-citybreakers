--!strict

-- What is solid between the streets and the glass on the moon (MoonGrounds.CoversOf,
-- MoonCoverService): it stops rays, traps no vehicle, blinds no gun, and is gone for
-- everybody once the kaiju has trodden on it.
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/moon_cover.luau

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local RayWorld = require("./support/ray_world")
local WorldPlan = require("./support/plan")()
local loadGrounds = require("./support/moon_grounds")

local MoonGrounds = loadGrounds(WorldPlan)
local Vector3, CFrame = roblox.Vector3, roblox.CFrame
local FLAT = Vector3.new(1, 0, 1)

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

local function load(path: string, environment: any): any
	environment.math, environment.table, environment.os = math, table, os
	environment.Vector3, environment.CFrame = Vector3, CFrame
	environment.setmetatable, environment.type = setmetatable, type
	return luau.load(fs.readFile(path), { debugName = path, environment = environment })() :: any
end

-- Anything asked of this by name is that name, so `require` can look it up.
local function names(): any
	return setmetatable({}, {
		__index = function(_: any, name: string): any
			return if name == "World" or name == "Shared" or name == "Parent" then names() else name
		end,
	}) :: any
end

local CoverContract = load("src/shared/CoverContract.luau", {})
local Config = load("src/shared/Config.luau", { Color3 = roblox.Color3, Enum = roblox.Enum })

local cities = WorldPlan.CitiesOf(WorldPlan.Moon.id)
-- The same number for a kaiju that has just woken (KaijuForm.Stature).
local SCALE = 1.65

-- More of these would be parts that the server has to send to everybody.
local MOST_PARTS = 100

test("whatever is solid has a part on the server", function()
	local seen: { [string]: boolean } = {}
	for _, city in cities do
		local solids = 0
		for _, group in MoonGrounds.Of(city) do
			for _, thing in group.things do
				for _, piece in thing.pieces do
					solids += if piece.solid then 1 else 0
					assert(not piece.solid or thing.kind ~= "Fixed", `{group.what} never falls`)
				end
			end
		end
		local parts = 0
		for _, cover in MoonGrounds.CoversOf(city) do
			assert(not seen[cover.id], cover.id)
			seen[cover.id] = true
			assert(string.match(cover.id, "^[%w_]+$"), `{cover.id} is no name for an attribute`)
			assert(cover.top > city.center.Y + 3, `{cover.id} is no higher than a kerb`)
			for _, solid in cover.solids do
				parts += 1
				assert(solid.size.Magnitude > 1 and solid.shape ~= "Cargo", solid.shape)
			end
		end
		print(`        {city.cityId}: {parts} parts on the server`)
		assert(parts == solids, `{parts} parts for {solids}`)
		assert(parts <= MOST_PARTS, `{parts} parts in {city.cityId}`)
	end
	local kit = fs.readFile("src/shared/World/PropKit.luau")
	assert(string.find(kit, "size = Vector3.new(8, 8.06, 20.12)", 1, true), "cargo has changed")
end)

test("a shot at somebody behind it stops there", function()
	for _, city in cities do
		for _, cover in MoonGrounds.CoversOf(city) do
			local world = RayWorld.new(city.center.Y, cover.solids)
			for _, solid in cover.solids do
				local middle = solid.frame.Position
				for turn = 1, 8 do
					local side = CFrame.Angles(0, turn * math.pi / 4 + 0.1, 0).LookVector * 60
					local hit = world:Raycast(middle + side, -side * 2)
					assert(hit and hit.Distance < 60.5, cover.id)
				end
			end
		end
	end
end)

-- Another for every city. VehicleDrive holds on to this, which passes it on.
local world = RayWorld.new(0, {})
local current = {
	Raycast = function(_: any, from: any, way: any): any
		return world:Raycast(from, way)
	end,
	Spherecast = function(_: any, from: any, radius: number, way: any): any
		return world:Spherecast(from, radius, way)
	end,
}
local modules: { [any]: any } = {
	Config = Config,
	MoonRules = {
		RoverRest = 2.2,
		PullAt = function()
			return 1
		end,
		KickAt = function()
			return nil
		end,
	},
	WorldPlan = {
		KeepInside = function(position: any)
			return position
		end,
	},
}
local VehicleDrive = load("src/shared/VehicleDrive.luau", {
	Enum = roblox.Enum,
	game = {
		GetService = function(_: any, name: string): any
			return if name == "Workspace" then current else names()
		end,
	},
	require = function(name: any)
		return modules[name]
	end,
})

local STEP = 1 / 20
-- As in FactoryService.
local RESET_SECONDS = 0.25
local SPECS = {
	{ kind = "Tank", speed = 34 },
	{ kind = "Buggy", speed = VehicleDrive.BuggySpeed },
	{ kind = "Copter", speed = VehicleDrive.CopterSpeed },
	{ kind = "Gunship", speed = 56 },
}

local function input(changes: any): any
	local made = table.clone(VehicleDrive.StillInput)
	for key, value in changes do
		made[key] = value
	end
	return made
end

test("nothing that is driven gets into it, or stuck on it", function()
	local runs, allResets = 0, 0
	for _, city in cities do
		local ground = city.center.Y
		local all = {} :: { any }
		for _, cover in MoonGrounds.CoversOf(city) do
			for _, solid in cover.solids do
				table.insert(all, solid)
			end
		end
		world = RayWorld.new(ground, all)
		for _, cover in MoonGrounds.CoversOf(city) do
			local near = {} :: { any }
			for _, solid in all do
				if ((solid.frame.Position - cover.at) * FLAT).Magnitude < 130 then
					table.insert(near, solid)
				end
			end
			world.solids = near
			for _, spec in SPECS do
				local flies = VehicleDrive.Flies(spec.kind)
				for turn = 1, 6 do
					local way = CFrame.Angles(0, turn * math.pi / 3 + 0.2, 0).LookVector
					local start = cover.at * FLAT
						- way * math.max(55, (cover.reach or 0) * 1.7)
						+ Vector3.yAxis
							* (ground + if flies then 12 else VehicleDrive.BuggyClearance)
					local isTaken = false
					for _, solid in near do
						isTaken = isTaken or RayWorld.Contains(solid, start)
					end
					if isTaken then
						continue
					end
					local state = VehicleDrive.Begin(CFrame.lookAt(start, start + way))
					local allowance = VehicleDrive.NewAllowance(0)
					local at, now = state.position, 0
					local resetAt, resets = -math.huge, 0
					local function drive(wanted: any, seconds: number)
						for _ = 1, math.round(seconds / STEP) do
							VehicleDrive.Step(spec, state, wanted, STEP, nil)
							now += STEP
							local accepted =
								VehicleDrive.Check(spec, allowance, at, state.position, now, nil)
							at = accepted or at
							if not accepted and now - resetAt > RESET_SECONDS then
								-- Put back to where the server has it, as in the game.
								resetAt = now
								resets += 1
								state = VehicleDrive.Begin(
									CFrame.new(at) * CFrame.Angles(0, state.yaw, 0)
								)
							end
							for _, solid in near do
								assert(
									not RayWorld.Contains(solid, state.position),
									`{spec.kind} is inside {cover.id}`
								)
							end
						end
					end
					drive(input({ throttle = 1, move = way }), 4)
					local before = state.position
					drive(input({ throttle = -1, move = -way }), 3)
					local got = ((state.position - before) * FLAT).Magnitude
					assert(got > 12, `{spec.kind} cannot back away from {cover.id}: {got}`)
					assert(resets <= 2, `{spec.kind} is put back {resets} times by {cover.id}`)
					runs += 1
					allResets += resets
				end
			end
		end
	end
	print(`        put back {allResets} times in {runs} drives`)
	assert(allResets / runs < 0.05, "the server and the driver see different walls")
end)

test("no gun of a city is blinded by it", function()
	for _, city in cities do
		local solids = {} :: { any }
		for _, cover in MoonGrounds.CoversOf(city) do
			for _, solid in cover.solids do
				table.insert(solids, solid)
			end
		end
		local sky = RayWorld.new(-math.huge, solids)
		local worst = 0
		for _, group in { city.turretSites, city.powerGuns } do
			for _, site in group do
				-- A muzzle stands about this high, and the middle of a kaiju.
				local muzzle = site.Position * FLAT + Vector3.yAxis * (city.center.Y + 10)
				local looks, blocked = 0, 0
				for turn = 1, 72 do
					for _, away in { 60, 120, 200, 300 } do
						local target = muzzle
							+ CFrame.Angles(0, turn * math.pi / 36, 0).LookVector * away
							+ Vector3.yAxis * 22
						looks += 1
						if sky:Raycast(muzzle, target - muzzle) then
							blocked += 1
						end
					end
				end
				worst = math.max(worst, blocked / looks)
			end
		end
		print(string.format("        %s: %.1f%% of the view at most", city.cityId, worst * 100))
		assert(worst < 0.1, `{worst} of what a gun in {city.cityId} sees`)
	end
end)

test("a kaiju knocks over what it walks into, and not what it leaps over", function()
	local at = Vector3.new(100, 180, 0)
	local function treads(x: number, y: number, reach: number?): boolean
		return CoverContract.Treads(Vector3.new(x, y, 0), SCALE, at, reach, 200)
	end
	assert(treads(110, 180) and treads(80, 180, 26), "it goes through")
	assert(not treads(160, 180, 26), "from far away")
	assert(treads(150, 180, 60), "what is wide falls from further off")
	assert(not treads(100, 201), "on the way over")
end)

-- The service on plain instances, with everything it asks standing in.
local beat: ((number) -> ())? = nil
local kaiju: any = nil
local feet = Vector3.zero
local tagged: { [any]: string } = {}
local place = roblox.Instance.new("Folder")
local collection = {
	AddTag = function(_: any, part: any, tag: string)
		tagged[part] = tag
	end,
	HasTag = function(_: any, part: any, tag: string)
		return tagged[part] == tag
	end,
	GetTagged = function()
		return {}
	end,
}
local serviceModules: { [any]: any } = {
	CoverContract = CoverContract,
	WorldPlan = WorldPlan,
	MoonGrounds = MoonGrounds,
	PlayerRole = { CollisionGroup = { HumanScaleGeometry = "HumanScaleGeometry" } },
	KaijuForm = {
		Of = function()
			return { scale = SCALE }
		end,
	},
	KaijuLocator = {
		Character = function()
			return kaiju
		end,
	},
	GrabTarget = {
		Root = function()
			return kaiju, feet
		end,
	},
}
local MoonCoverService = load("src/server/Services/MoonCoverService.luau", {
	Instance = roblox.Instance,
	Enum = roblox.Enum,
	workspace = place,
	task = {
		spawn = function(work: () -> ())
			work()
		end,
		wait = function() end,
	},
	game = {
		GetService = function(_: any, name: string): any
			if name == "CollectionService" then
				return collection
			elseif name == "RunService" then
				return {
					Heartbeat = {
						Connect = function(_: any, step: (number) -> ())
							beat = step
							return { Disconnect = function() end }
						end,
					},
				}
			end
			return names()
		end,
	},
	require = function(name: any)
		return assert(serviceModules[name], name)
	end,
})

test("the server takes away what is trodden on, says so, and puts it back", function()
	local service = MoonCoverService.new()
	service:Start()
	local folder = place:FindFirstChild(CoverContract.Folder)
	local step = assert(beat, "it never looks")
	local parts = folder:GetChildren()
	assert(#parts > 20, `{#parts} parts`)
	for _, part in parts do
		assert(part.CanCollide and part.CanQuery and part.Anchored, part.Name)
		assert(part.Transparency == 1 and not part.CastShadow, part.Name)
		assert(part.CollisionGroup == "HumanScaleGeometry", "a kaiju would walk into it")
		assert(tagged[part] == CoverContract.Tag, part.Name)
	end
	local cover = MoonGrounds.CoversOf(cities[1])[1] or MoonGrounds.CoversOf(cities[2])[1]
	local function standing(): (number, number)
		local up, down = 0, 0
		for _, part in parts do
			assert(part.CanCollide == part.CanQuery, "seen and not felt, or felt and not seen")
			local isDown = folder:GetAttribute(part.Name) == true
			assert(isDown ~= part.CanCollide, `{part.Name} is told wrongly`)
			up += if part.CanCollide then 1 else 0
			down += if part.CanCollide or part.Name ~= cover.id then 0 else 1
		end
		return up, down
	end
	step(1)
	assert(standing() == #parts, "down without a kaiju")
	kaiju = {}
	feet = Vector3.new(cover.at.X, cover.top + 5, cover.at.Z)
	step(1)
	assert(standing() == #parts, "down although it leapt over")
	feet = cover.at
	step(1)
	local up, down = standing()
	assert(up < #parts and down == #cover.solids, "it stands with a kaiju in it")
	kaiju = nil
	service:Reset()
	assert(standing() == #parts, "still down in the next round")
end)

test("no gun and no mine goes on top of it", function()
	local root = {
		Position = Vector3.zero,
		IsA = function()
			return true
		end,
	}
	local character = {
		FindFirstChild = function()
			return root
		end,
	}
	local ruleModules: { [any]: any } = {
		CoverContract = CoverContract,
		Config = { World = {} },
		EconomyContract = {
			MaxPlacementDistance = 60,
			MinPlacementNormalY = 0.8,
			MinTurretSpacing = 10,
		},
	}
	for path, says in
		{
			["src/shared/TurretPlacementRules.luau"] = "SPOT IS BLOCKED",
			["src/shared/MinePlacement.luau"] = "ONLY ON THE GROUND",
		}
	do
		local rules = load(path, {
			Enum = roblox.Enum,
			workspace = place,
			OverlapParams = {
				new = function()
					return {}
				end,
			},
			script = names(),
			game = {
				GetService = function()
					return collection
				end,
			},
			require = function(name: any): any
				return ruleModules[name] or {}
			end,
		})
		local part = roblox.Instance.new("Part")
		part.Parent = place
		tagged[part] = CoverContract.Tag
		local surface = { Position = Vector3.zero, Normal = Vector3.yAxis, Instance = part }
		assert(rules.Problem({}, character, surface, {}) == says, path)
	end
end)

print(`{passed} passed, {failed} failed`)
if failed > 0 then
	process.exit(1)
end
