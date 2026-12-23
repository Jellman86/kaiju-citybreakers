--!strict

-- Two-player Studio regression for the living island. One client starts a round
-- as the kaiju, a second joins late, and the pair play through a role roll, a
-- fight in both directions, a respawn and the kaiju quitting. See
-- docs/MULTIPLAYER_TESTING.md for how to run it and what it does not prove.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local StudioTestService: any = nil
if RunService:IsStudio() then
	StudioTestService = game:GetService("StudioTestService")
end

local CityState = require(ReplicatedStorage.Shared.World.CityState)
local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local StudioTestProtocol = require(ReplicatedStorage.Shared.StudioTestProtocol)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type RoundService = { GetPhase: (self: RoundService) -> string }

local MultiplayerDestructionRegression = {}

local function isRequestedTest(): boolean
	if StudioTestService == nil then
		return false
	end
	local ok, args = pcall(function()
		return StudioTestService:GetTestArgs()
	end)
	return ok and args == StudioTestProtocol.MultiplayerDestructionTest
end

local function rootOf(player: Player): BasePart
	local character = player.Character :: Model
	return character:FindFirstChild("HumanoidRootPart") :: BasePart
end

local function humanoidOf(player: Player): Humanoid?
	return if player.Character then player.Character:FindFirstChildOfClass("Humanoid") else nil
end

local function isDeployed(player: Player, role: string): boolean
	local character = player.Character
	local humanoid = humanoidOf(player)
	return character ~= nil
		and player:GetAttribute(PlayerRole.Attribute) == role
		and character:GetAttribute(PlayerRole.Attribute) == role
		and character:FindFirstChild("HumanoidRootPart") ~= nil
		and humanoid ~= nil
		and humanoid.Health > 0
		and (role ~= PlayerRole.Kaiju or character:FindFirstChild("BrontideVisual") ~= nil)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

function MultiplayerDestructionRegression.TryStart(roundService: RoundService, remotes: Folder)
	if not isRequestedTest() then
		return
	end

	task.spawn(function()
		local testRemote = Instance.new("RemoteEvent")
		testRemote.Name = StudioTestProtocol.RemoteName
		testRemote.Parent = remotes

		local passed = {} :: { string }
		local ready = {} :: { [Player]: boolean }
		local reports = {} :: { [string]: { [string]: any } }
		testRemote.OnServerEvent:Connect(function(player, payload)
			if type(payload) ~= "table" then
				return
			end
			if payload.kind == "ready" then
				ready[player] = true
			elseif payload.kind == "report" and type(payload.stage) == "string" then
				payload.player = player
				reports[payload.stage] = payload
			end
		end)

		local function expect(
			name: string,
			timeoutSeconds: number,
			predicate: () -> boolean,
			describe: (() -> string)?
		)
			local deadline = os.clock() + timeoutSeconds
			while os.clock() < deadline do
				if predicate() then
					table.insert(passed, name)
					return
				end
				task.wait(0.1)
			end
			if not predicate() then
				error(if describe then `{name} [{describe()}]` else name, 0)
			end
			table.insert(passed, name)
		end
		local function report(player: Player, stage: string): { [string]: any }
			testRemote:FireClient(player, { command = "report", stage = stage })
			expect(`{stage} client reported`, 15, function()
				return reports[stage] ~= nil and reports[stage].player == player
			end)
			return reports[stage]
		end
		local function collapsedCount(): number
			local count = 0
			for _ in CityState.GetFolder():GetAttributes() do
				count += 1
			end
			return count
		end

		local succeeded, failure = pcall(function()
			-- A lone player gets a full round as the kaiju.
			expect("first client ready", 40, function()
				local first = Players:GetPlayers()[1]
				return first ~= nil and ready[first] == true
			end)
			local first = Players:GetPlayers()[1]
			expect("solo round active with the player as kaiju", 60, function()
				return roundService:GetPhase() == "Active" and isDeployed(first, PlayerRole.Kaiju)
			end)
			task.wait(1.5)
			local plan = WorldPlan.Get()
			expect("kaiju starts out in the wilds", 5, function()
				for _, city in plan.cities do
					if flatDistance(rootOf(first).Position, city.center) < city.radius then
						return false
					end
				end
				return true
			end)

			-- A normal Smash damages a tall building through the public remote.
			local target: Model? = nil
			local blueprint: WorldPlan.BuildingPlan? = nil
			for _, tagged in CollectionService:GetTagged(DestructibleContract.Tag) do
				local id = tagged:GetAttribute(DestructibleContract.Attribute.StructureId)
				local plan_ = if type(id) == "string" then plan.buildingById[id] else nil
				if
					plan_
					and tagged:IsA("Model")
					and not plan_.crushable
					and plan_.size.Y > 70
					and plan_.health <= 20
				then
					target, blueprint = tagged, plan_
					break
				end
			end
			assert(target and blueprint, "no suitable building in the plan")
			local building, buildingPlan = target :: Model, blueprint :: WorldPlan.BuildingPlan
			local face = buildingPlan.cframe
				* CFrame.new(0, 38, -buildingPlan.size.Z / 2 - 30)
				* CFrame.Angles(0, math.pi, 0)
			first:RequestStreamAroundAsync(face.Position, 5)
			local root = rootOf(first)
			root.Anchored = true
			root.CFrame = face
			local function health(): number
				return building:GetAttribute(DestructibleContract.Attribute.CurrentHealth) :: number
			end
			local fullHealth = health()
			testRemote:FireClient(first, { command = "attack", hits = 1 })
			expect("one Smash damages the building by the configured amount", 5, function()
				return health() == fullHealth - Config.Combat.BasicAttackDamage
			end, function()
				local character = first.Character
				return `{buildingPlan.id} health {health()}/{fullHealth}, phase {roundService:GetPhase()}, `
					.. `same body {character ~= nil and root:IsDescendantOf(character)}, `
					.. `kaiju health {(humanoidOf(first) :: Humanoid).Health}, `
					.. `off by {(root.Position - face.Position).Magnitude}`
			end)
			-- One spare, in case a request lands inside the server's cooldown.
			local hits = math.ceil(fullHealth / Config.Combat.BasicAttackDamage) + 1
			testRemote:FireClient(first, { command = "attack", hits = hits })
			expect("repeated Smashes collapse it", hits * 0.72 + 8, function()
				return health() <= 0 and CityState.GetFolder():GetAttribute(buildingPlan.id) ~= nil
			end, function()
				return `{buildingPlan.id} health {health()}/{fullHealth}, phase {roundService:GetPhase()}, `
					.. `off by {(root.Position - face.Position).Magnitude}`
			end)
			root.Anchored = false

			-- A late joiner watches safely and already sees the ruins.
			StudioTestService:AddPlayers(1)
			expect("late client ready", 60, function()
				for _, player in Players:GetPlayers() do
					if player ~= first and ready[player] then
						return true
					end
				end
				return false
			end)
			local second = first
			for _, player in Players:GetPlayers() do
				if player ~= first then
					second = player
				end
			end
			expect("late client spectates the running round", 15, function()
				return isDeployed(second, PlayerRole.Spectator)
			end)
			task.wait(1)
			local lateView = report(second, "late")
			local liveView = report(first, "live")
			expect("both clients agree on what has collapsed", 1, function()
				return lateView.collapsed == liveView.collapsed
					and string.find(lateView.collapsed, buildingPlan.id, 1, true) ~= nil
			end)
			expect("the late client drew the city", 1, function()
				return lateView.buildingsDrawn > 100
			end)

			-- Defeating the kaiju ends the round, and the next one resets the world.
			local kaijuHumanoid = humanoidOf(first) :: Humanoid
			kaijuHumanoid.Health = 0
			expect("defeating the kaiju ends the round", 10, function()
				return roundService:GetPhase() == "Results"
			end)
			expect("the next round starts with one kaiju and one commander", 60, function()
				if roundService:GetPhase() ~= "Active" then
					return false
				end
				return (
					isDeployed(first, PlayerRole.Kaiju) and isDeployed(second, PlayerRole.Human)
				)
					or (
						isDeployed(second, PlayerRole.Kaiju) and isDeployed(first, PlayerRole.Human)
					)
			end)
			expect("every building was rebuilt", 5, function()
				return collapsedCount() == 0 and health() == fullHealth
			end)
			local kaiju = if first:GetAttribute(PlayerRole.Attribute) == PlayerRole.Kaiju
				then first
				else second
			local human = if kaiju == first then second else first
			expect("the kaiju role rotated to the player who had not had it", 1, function()
				return kaiju == second
			end)
			task.wait(Config.Round.SpawnProtectionSeconds + 1)

			local assigned = WorldPlan.CityById(tostring(human:GetAttribute("AssignedCityId")))
			assert(assigned, "commander was not assigned a city")
			expect("the commander deployed on the ground in their own city", 5, function()
				local position = rootOf(human).Position
				return flatDistance(position, (assigned :: any).center) < (assigned :: any).radius
					and position.Y > (assigned :: any).center.Y - 2
					and position.Y < (assigned :: any).center.Y + 20
			end)
			local humanView, kaijuView = report(human, "human"), report(kaiju, "kaiju")
			expect("each client has only its own controls and camera", 1, function()
				return humanView.role == PlayerRole.Human
					and not humanView.hasSmash
					and humanView.cameraMax == Config.Human.CameraMaxZoom
					and kaijuView.role == PlayerRole.Kaiju
					and not kaijuView.hasFire
					and kaijuView.cameraMax == Config.StarterKaiju.CameraMaxZoom
			end, function()
				return `human {humanView.role} smash {humanView.hasSmash} zoom {humanView.cameraMax}, `
					.. `kaiju {kaijuView.role} fire {kaijuView.hasFire} zoom {kaijuView.cameraMax}`
			end)

			-- A commander cannot use kaiju attacks, but their blaster works.
			local humanRoot, kaijuRoot = rootOf(human), rootOf(kaiju)
			humanRoot.Anchored, kaijuRoot.Anchored = true, true
			humanRoot.CFrame = face
			testRemote:FireClient(human, { command = "attack", hits = 1 })
			task.wait(1.2)
			expect("a commander cannot Smash", 0, function()
				return health() == fullHealth
			end)
			local arena = Vector3.new(0, 420, 0)
			kaijuRoot.CFrame = CFrame.lookAt(arena + Vector3.new(0, 0, 90), arena)
			humanRoot.CFrame = CFrame.lookAt(arena, kaijuRoot.Position)
			task.wait(0.5)
			local before = (humanoidOf(kaiju) :: Humanoid).Health
			testRemote:FireClient(
				human,
				{ command = "human_fire", shots = 2, target = kaijuRoot.Position }
			)
			expect("the commander's blaster hurts the kaiju", 5, function()
				return (humanoidOf(kaiju) :: Humanoid).Health
					<= before - Config.Combat.HumanFireDamage
			end)

			-- The kaiju flattens the commander, who redeploys in the same city.
			local fallen = human.Character
			humanRoot.CFrame = kaijuRoot.CFrame
				* CFrame.new(0, 0, -Config.Combat.BasicAttackForwardOffset)
			task.wait(0.4)
			testRemote:FireClient(kaiju, { command = "attack", hits = 2 })
			expect("a Smash defeats the commander", 6, function()
				local humanoid = humanoidOf(human)
				return humanoid ~= nil and humanoid.Health <= 0
			end)
			expect("the commander redeploys in their city", 25, function()
				return human.Character ~= fallen
					and isDeployed(human, PlayerRole.Human)
					and flatDistance(rootOf(human).Position, (assigned :: any).center)
						< (assigned :: any).radius
			end)

			-- If the kaiju quits, the round ends and the remaining player takes over.
			testRemote:FireClient(kaiju, { command = "leave" })
			expect("the kaiju leaving ends the round", 20, function()
				return #Players:GetPlayers() == 1 and roundService:GetPhase() ~= "Active"
			end)
			expect("the remaining player gets a solo kaiju round", 60, function()
				return roundService:GetPhase() == "Active" and isDeployed(human, PlayerRole.Kaiju)
			end)
		end)

		testRemote:Destroy()
		StudioTestService:EndTest({
			passed = succeeded,
			reason = if succeeded then nil else tostring(failure),
			checks = passed,
		})
	end)
end

return table.freeze(MultiplayerDestructionRegression)
