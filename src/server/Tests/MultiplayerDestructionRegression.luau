--!strict

-- Three-player Studio regression for the living island. One client starts a round
-- as the kaiju, a second joins late, and the pair play through a role roll, a
-- fight in both directions and a respawn. A third then joins so that there are two
-- cities to defend: one falls, its commander evacuates and repairs the other, and
-- the kaiju quits. Last, people come and go during a countdown. See
-- docs/MULTIPLAYER_TESTING.md for how to run it and what it does not prove.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local StudioTestService: any = nil
if RunService:IsStudio() then
	StudioTestService = game:GetService("StudioTestService")
end

local AirstrikeRules = require(ReplicatedStorage.Shared.AirstrikeRules)
local CityHelp = require(ReplicatedStorage.Shared.CityHelp)
local CityState = require(ReplicatedStorage.Shared.World.CityState)
local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local Config = require(ReplicatedStorage.Shared.Config)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local LobbyContract = require(ReplicatedStorage.Shared.LobbyContract)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local StudioTestProtocol = require(ReplicatedStorage.Shared.StudioTestProtocol)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TurretPlacementRules = require(ReplicatedStorage.Shared.TurretPlacementRules)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local WeakSpotContract = require(ReplicatedStorage.Shared.WeakSpotContract)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

type RoundService = {
	GetPhase: (self: RoundService) -> string,
	IsDrawn: (self: RoundService) -> boolean,
}

local MultiplayerDestructionRegression = {}

local function requestedTest(): (string?, string)
	if StudioTestService == nil then
		return nil, "island"
	end
	local ok, args = pcall(function()
		return StudioTestService:GetTestArgs()
	end)
	return StudioTestProtocol.Read(if ok then args else nil)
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
		and (role ~= PlayerRole.Kaiju or character:FindFirstChild("KaijuVisual") ~= nil)
end

local function flatDistance(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

function MultiplayerDestructionRegression.TryStart(
	roundService: RoundService,
	remotes: Folder,
	-- What eating that much of a town would do for the kaiju.
	feed: (kaiju: Player, energy: number) -> (),
	-- What heals it out in the country. Off while small amounts of harm are being measured.
	rest: { Start: (any) -> (), Destroy: (any) -> () }
)
	local requested, mapId = requestedTest()
	local mapKaiju = MapRoster.Get(mapId).kaiju[1]
	local smashDamage = Config.Combat.BasicAttackDamage * KaijuRoster.Get(mapKaiju).smash
	if not requested then
		return
	end
	-- What is counted here is what an ordinary round pays.
	ReplicatedStorage:SetAttribute(RoundTwist.OffAttribute, true)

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

		-- What a player asks for in the lobby's chooser. Nothing is staying in the lobby. Most of
		-- what is looked at here goes by the cities that have commanders, and no others.
		local function wish(player: Player, side: LobbyContract.Side?, city: string?, fill: string?)
			testRemote:FireClient(player, {
				command = "wish",
				wish = if side
					then {
						map = mapId,
						side = side,
						fill = fill or "nobody",
						kaiju = if side == "Kaiju" then mapKaiju else nil,
						city = city,
					}
					else nil,
			})
		end

		local function testRounds()
			ServerStorage:SetAttribute(CityHelp.Try.Factory, false)
			-- A lone player gets a full round as the kaiju.
			expect("first client ready", 100, function()
				local first = Players:GetPlayers()[1]
				return first ~= nil and ready[first] == true
			end)
			local first = Players:GetPlayers()[1]
			-- A new server may still be building the map they asked for.
			expect("solo round active with the player as kaiju", 150, function()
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
					and WorldPlan.RegionAt(plan_.cframe.X).id == mapId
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
			task.wait(1.2)
			expect("a kaiju that has not grown yet does a city no harm", 0, function()
				return health() == fullHealth
			end)
			feed(first, EconomyContract.EvolutionThresholds[1])
			task.wait(0.3)
			testRemote:FireClient(first, { command = "evolve" })
			expect("until it has eaten enough to evolve", 5, function()
				return first:GetAttribute("EvolutionLevel") == 1
			end)
			testRemote:FireClient(first, { command = "attack", hits = 1 })
			expect("one Smash damages the building by the configured amount", 5, function()
				return math.abs(health() - (fullHealth - smashDamage)) < 0.01
			end, function()
				local character = first.Character
				return `{buildingPlan.id} health {health()}/{fullHealth}, phase {roundService:GetPhase()}, `
					.. `same body {character ~= nil and root:IsDescendantOf(character)}, `
					.. `kaiju health {(humanoidOf(first) :: Humanoid).Health}, `
					.. `off by {(root.Position - face.Position).Magnitude}`
			end)
			-- One spare, in case a request lands inside the server's cooldown.
			local hits = math.ceil(fullHealth / smashDamage) + 1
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
			expect("late client ready", 100, function()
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

			expect("and is in line for the next one", 5, function()
				return LobbyContract.IsQueued(second)
			end)

			-- Watching brings the battle to them and leaves their body on the deck.
			testRemote:FireClient(second, { command = "watch", step = 1 })
			expect("they can watch the kaiju from the lobby", 5, function()
				local at = second:GetAttribute(LobbyContract.Attribute.WatchAt)
				return second:GetAttribute(LobbyContract.Attribute.Watching) == "kaiju"
					and typeof(at) == "Vector3"
					and flatDistance(at, rootOf(first).Position) < 60
					and second.ReplicationFocus ~= nil
					and rootOf(second).Anchored
			end)
			-- The server drops a second press within 0.15 seconds of the first.
			task.wait(0.5)
			testRemote:FireClient(second, { command = "watch", step = 1 })
			expect("and go on to the next view", 5, function()
				return second:GetAttribute(LobbyContract.Attribute.Watching) == "city"
			end, function()
				return tostring(second:GetAttribute(LobbyContract.Attribute.Watching))
			end)
			testRemote:FireClient(second, { command = "watch" })
			expect("and stop", 5, function()
				return second:GetAttribute(LobbyContract.Attribute.Watching) == nil
					and second.ReplicationFocus == nil
					and not rootOf(second).Anchored
			end)

			-- They need not only watch: asking to be a commander drops them into a city
			-- that the computer was running, and its factory takes their orders.
			wish(second, "Commander")
			expect("a late arrival joins the round as a commander", 15, function()
				local cityId = tostring(second:GetAttribute("AssignedCityId"))
				local city = WorldPlan.CityById(cityId)
				return isDeployed(second, PlayerRole.Human)
					and city ~= nil
					and flatDistance(rootOf(second).Position, city.center) < city.radius
					and roundService:GetPhase() == "Active"
			end)
			expect("with points to spend and a factory that is theirs", 5, function()
				local shops = ReplicatedStorage:FindFirstChild(UnitContract.ShopsName) :: Instance
				local shop =
					shops:FindFirstChild(tostring(second:GetAttribute("AssignedCityId"))) :: Instance
				return (tonumber(second:GetAttribute("DefenderPoints")) or 0) >= 150
					and shop:GetAttribute(UnitContract.ShopAttribute.Open) == true
			end, function()
				local shops = ReplicatedStorage:FindFirstChild(UnitContract.ShopsName) :: Instance
				local cityId = tostring(second:GetAttribute("AssignedCityId"))
				local shop = shops:FindFirstChild(cityId) :: Instance
				local state = {} :: { string }
				for name, value in shop:GetAttributes() do
					table.insert(state, `{name} {value}`)
				end
				table.sort(state)
				return `points {second:GetAttribute("DefenderPoints")}, {cityId}: `
					.. table.concat(state, ", ")
			end)
			expect("and is no longer waiting in line", 1, function()
				return not LobbyContract.IsQueued(second)
			end)

			-- Both want to be the kaiju next time, and one of them has just had a turn.
			wish(second, "Kaiju")

			-- Defeating the kaiju ends the round, and the next one resets the world.
			local kaijuHumanoid = humanoidOf(first) :: Humanoid
			kaijuHumanoid.Health = 0
			expect("defeating the kaiju ends the round", 10, function()
				return roundService:GetPhase() == "Results"
			end)
			expect("the next round starts with one kaiju and one commander", 90, function()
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

			local humanRoot, kaijuRoot = rootOf(human), rootOf(kaiju)

			-- A gun is captured by standing at it, and is nobody's again next round.
			local captured: Model? = nil
			for _, gun in CollectionService:GetTagged(TurretContract.Tag) do
				if
					gun:IsA("Model")
					and gun:GetAttribute("HomeCityId") == (assigned :: any).cityId
					and gun:GetAttribute(TurretContract.Attribute.IsRuntimePlaced) ~= true
					and gun:GetAttribute(TurretContract.Attribute.GuardsStation) ~= true
					and gun:GetAttribute(TurretContract.Attribute.GuardsAirbase) ~= true
				then
					captured = gun
					break
				end
			end
			assert(captured, "no gun in the commander's city")
			local cityGun = captured :: Model
			local hubFrame = humanRoot.CFrame
			humanRoot.CFrame = cityGun:GetPivot() * CFrame.new(9, 4, 9)
			expect("standing at a gun captures it for the commander", 9, function()
				return cityGun:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human
					and cityGun:GetAttribute(TurretContract.Attribute.OwnerUserId)
						== human.UserId
			end)

			-- Everybody starts with their factory, but not in this test: one that was left or
			-- lost has to be captured, and that is what is tried here.
			-- The factory shop: closed until it is captured, then it sells what its
			-- tier allows to its own commander and to nobody else.
			local shop = (
					ReplicatedStorage:FindFirstChild(UnitContract.ShopsName) :: Instance
				):FindFirstChild((assigned :: any).cityId) :: Instance
			local shopAttribute = UnitContract.ShopAttribute
			local function stock(unitId: string): number
				return (shop:GetAttribute(shopAttribute.CountPrefix .. unitId) or 0) :: number
			end
			local function pointsOf(player: Player): number
				return (player:GetAttribute("DefenderPoints") or 0) :: number
			end
			testRemote:FireClient(
				human,
				{ command = "unit", request = { action = "buy", unit = "Scout" } }
			)
			task.wait(0.8)
			expect("a factory nobody holds sells nothing", 0, function()
				return stock("Scout") == 0 and shop:GetAttribute(shopAttribute.Open) ~= true
			end)
			local factory =
				workspace:FindFirstChild(`{(assigned :: any).cityId}Factory`, true) :: Model
			local zone = factory:FindFirstChild("CaptureZone") :: BasePart
			humanRoot.CFrame = CFrame.new(zone.Position + Vector3.new(0, 5, 0))
			expect("standing at the factory opens the shop with a free tank", 14, function()
				return shop:GetAttribute(shopAttribute.Open) == true and stock("Tank") == 1
			end)
			ServerStorage:SetAttribute(CityHelp.Try.Factory, nil)
			-- Buying means going to the stand: from across town it does nothing.
			local purse = pointsOf(human)
			humanRoot.CFrame = cityGun:GetPivot() * CFrame.new(9, 4, 9)
			task.wait(0.4)
			testRemote:FireClient(
				human,
				{ command = "unit", request = { action = "buy", unit = "Scout" } }
			)
			task.wait(0.8)
			expect("the shop sells nothing to somebody across town", 0, function()
				return stock("Scout") == 0
			end)
			humanRoot.CFrame = CFrame.new(
				(shop:GetAttribute(shopAttribute.Console) :: Vector3) + Vector3.new(0, 4, 0)
			)
			task.wait(0.6)
			testRemote:FireClient(
				human,
				{ command = "unit", request = { action = "buy", unit = "Scout" } }
			)
			-- It goes through the factory first (WorksRules).
			expect("buying a scout takes the points and builds it", 12, function()
				return stock("Scout") == 1 and pointsOf(human) < purse
			end)
			testRemote:FireClient(
				human,
				{ command = "unit", request = { action = "buy", unit = "SiegeTank" } }
			)
			testRemote:FireClient(
				kaiju,
				{ command = "unit", request = { action = "buy", unit = "Tank" } }
			)
			task.wait(0.8)
			expect("the shop refuses the wrong tier, and the kaiju", 0, function()
				return stock("SiegeTank") == 0 and stock("Tank") == 1
			end)
			testRemote:FireClient(
				human,
				{ command = "unit", request = { action = "order", order = "Strike" } }
			)
			expect("a commander can order a strike", 3, function()
				return human:GetAttribute(UnitContract.OrderAttribute) == UnitContract.Order.Strike
			end)
			humanRoot.CFrame = hubFrame
			task.wait(1)

			-- A built gun survives one charge, falls to the next blows, and its wreck
			-- clears away so that the spot can be used again.
			local character = human.Character :: Model
			local buildSpot: Vector3? = nil
			for ring = 22, 40, 6 do
				for angle = 0, 345, 15 do
					local offset = CFrame.Angles(0, math.rad(angle), 0) * Vector3.new(0, 14, ring)
					local params = RaycastParams.new()
					params.FilterDescendantsInstances = { character }
					local ground = workspace:Raycast(
						humanRoot.Position + offset,
						Vector3.new(0, -32, 0),
						params
					)
					if
						ground
						and not TurretPlacementRules.Problem(
							human,
							character,
							ground,
							{ character } :: { Instance }
						)
					then
						buildSpot = ground.Position
						break
					end
				end
				if buildSpot then
					break
				end
			end
			assert(buildSpot, "nowhere to build a gun")
			testRemote:FireClient(human, {
				command = "turret",
				request = { action = "place", archetype = "Minigun", position = buildSpot },
			})
			local built: Model? = nil
			expect("the commander builds a gun", 5, function()
				for _, gun in CollectionService:GetTagged(TurretContract.Tag) do
					if
						gun:IsA("Model")
						and gun:GetAttribute(TurretContract.Attribute.IsRuntimePlaced) == true
					then
						built = gun
						return true
					end
				end
				return false
			end)
			local gun = built :: Model
			local function gunHealth(): number
				return gun:GetAttribute(TurretContract.Attribute.Health) :: number
			end
			-- Out of reach of what happens to the gun.
			humanRoot.Anchored = true
			humanRoot.CFrame = hubFrame + Vector3.new(0, 300, 0)
			local charger = humanoidOf(kaiju) :: Humanoid
			charger.MaxHealth, charger.Health = 1e6, 1e6
			local gunAt = gun:GetPivot().Position
			-- From whichever side has the least standing in the way.
			local laneParams = OverlapParams.new()
			laneParams.FilterDescendantsInstances =
				{ gun, character, kaiju.Character :: Model, workspace.Terrain }
			local approach, fewest = Vector3.zAxis, math.huge
			for angle = 0, 315, 45 do
				local side = CFrame.Angles(0, math.rad(angle), 0) * Vector3.zAxis
				local middle = gunAt + side * 28 + Vector3.new(0, 24, 0)
				local inTheWay = 0
				for _, part in
					workspace:GetPartBoundsInBox(
						CFrame.lookAt(middle, middle + side),
						Vector3.new(26, 40, 60),
						laneParams
					)
				do
					inTheWay += if part.CanCollide then 1 else 0
				end
				if inTheWay < fewest then
					approach, fewest = side, inTheWay
				end
			end
			local lane = gunAt + approach * 40 + Vector3.new(0, 28, 0)
			kaiju:RequestStreamAroundAsync(lane, 5)
			kaijuRoot.CFrame = CFrame.lookAt(lane, lane - approach)
			task.wait(0.5)
			local sound = gunHealth()
			testRemote:FireClient(
				kaiju,
				{ command = "ability", abilityId = "charge", aimDirection = -approach }
			)
			task.wait(1.5)
			expect("a charge hits a gun once", 0, function()
				-- This round's kaiju has not evolved, so the gun takes only a share.
				local share = EconomyContract.YoungKaijuGunDamage
				return math.abs(sound - gunHealth() - Config.Combat.ChargeTurretDamage * share)
					< 0.01
			end, function()
				local away = kaijuRoot.Position - gunAt
				return `{sound} to {gunHealth()}, {fewest} in the way, kaiju {away} from it`
			end)
			kaijuRoot.Anchored = true
			local stance = gunAt + approach * 30 + Vector3.new(0, 13, 0)
			kaijuRoot.CFrame = CFrame.lookAt(stance, stance - approach)
			task.wait(0.5)
			testRemote:FireClient(kaiju, { command = "attack", hits = 12 })
			expect("Smashes wreck the gun", 14, function()
				return gunHealth() <= 0
			end, function()
				return `health {gunHealth()}`
			end)
			-- A lone commander's city has crews that would put it up again by themselves the
			-- moment the kaiju is gone (CityHelp). Not while it is looked at what a wreck does.
			ServerStorage:SetAttribute(CityHelp.Try.Help, 0)
			task.wait(EconomyContract.TurretRepair.CalmSeconds + 1)
			expect("nobody can rebuild it under the kaiju's nose", 0, function()
				return gun:GetAttribute(TurretContract.Attribute.CanRebuild) ~= true
			end)
			kaijuRoot.Anchored = false

			-- A commander cannot use kaiju attacks, but their blaster works.
			humanRoot.Anchored, kaijuRoot.Anchored = true, true
			humanRoot.CFrame = face
			testRemote:FireClient(human, { command = "attack", hits = 1 })
			task.wait(1.2)
			expect("a commander cannot Smash", 0, function()
				return health() == fullHealth
			end)
			-- Over the map being played: the other one is too far off to load in time.
			local middle = 0
			for _, region in WorldPlan.Regions do
				if region.id == mapId then
					middle = region.originX
				end
			end
			local arena = Vector3.new(middle, 420, 0)
			human:RequestStreamAroundAsync(arena, 5)
			kaiju:RequestStreamAroundAsync(arena, 5)
			kaijuRoot.CFrame = CFrame.lookAt(arena + Vector3.new(0, 0, 90), arena)
			humanRoot.CFrame = CFrame.lookAt(arena, kaijuRoot.Position)
			task.wait(0.5)
			-- Something to stand on, or it plays its falling animation and swings about.
			local stand = Instance.new("Part")
			stand.Anchored = true
			stand.Size = Vector3.new(60, 4, 60)
			stand.Position = kaijuRoot.Position
				- Vector3.new(
					0,
					(humanoidOf(kaiju) :: Humanoid).HipHeight + kaijuRoot.Size.Y / 2 + 2,
					0
				)
			stand.Parent = workspace
			task.wait(1)
			rest:Destroy()
			local before = (humanoidOf(kaiju) :: Humanoid).Health
			testRemote:FireClient(
				human,
				{ command = "human_fire", shots = 2, target = kaijuRoot.Position }
			)
			expect("the commander's blaster hurts the kaiju", 5, function()
				return (humanoidOf(kaiju) :: Humanoid).Health
					<= before - Config.Combat.HumanFireDamage
			end)

			expect("with the kaiju gone the wreck can be rebuilt", 5, function()
				return gun:GetAttribute(TurretContract.Attribute.CanRebuild) == true
			end, function()
				return `health {gunHealth()}, {if gun.Parent then "there" else "gone"}`
			end)
			expect("and it clears away when nobody does", 32, function()
				return gun.Parent == nil
			end)
			ServerStorage:SetAttribute(CityHelp.Try.Help, nil)

			-- A shot that lands on a weak spot is worth more than one that does not.
			local weakSpot: BasePart? = nil
			for _, part in (kaiju.Character :: Model):GetDescendants() do
				if
					part:IsA("BasePart")
					and part:GetAttribute(WeakSpotContract.Attribute.Id) == "chest"
				then
					weakSpot = part
				end
			end
			assert(weakSpot, "the kaiju has no weak spot")
			kaijuRoot.CFrame = CFrame.lookAt(arena + Vector3.new(0, 0, 90), arena)
			humanRoot.CFrame = CFrame.lookAt(arena, kaijuRoot.Position)
			-- On its own feet. Hung up in the air it may swing its arms and body about, and
			-- not in time with what the shooter sees.
			kaijuRoot.Anchored = false
			task.wait(2)
			-- It turns to where its player looks, so the shooter goes to where it faces.
			local facing = (kaijuRoot.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit
			humanRoot.CFrame = CFrame.lookAt(kaijuRoot.Position + facing * 90, kaijuRoot.Position)
			-- Both plain shots above must be in, or the blaster is still cooling down.
			task.wait(1.2)
			local beforeSpot = (humanoidOf(kaiju) :: Humanoid).Health
			-- Aimed at the part as the shooter sees it, once it is at rest there.
			testRemote:FireClient(human, { command = "human_fire", shots = 3, part = weakSpot })
			expect("shots on a weak spot do more than plain hits", 14, function()
				return (humanoidOf(kaiju) :: Humanoid).Health
					<= beforeSpot
						- Config.Combat.HumanFireDamage * (2 + WeakSpotContract.DamageMultiplier)
						+ 0.01
			end, function()
				return `lost {beforeSpot - (humanoidOf(kaiju) :: Humanoid).Health}`
			end)
			kaijuRoot.Anchored = true

			-- The laser pointer: let go too soon and what it called turns away, hold it on
			-- the kaiju and it is hit. The kaiju is warned.
			local mark = AirstrikeRules.PlayerAttribute
			local strike = AirstrikeRules.KindIn(WorldPlan.RegionAt(kaijuRoot.Position.X).id)
			local volley = AirstrikeRules.Volley[strike]
			local function phaseIs(phase: string): () -> boolean
				return function()
					return human:GetAttribute(mark.Phase) == phase
				end
			end
			human:SetAttribute(WeaponContract.OwnedPrefix .. AirstrikeRules.WeaponId, true)
			human:SetAttribute(WeaponContract.EquippedAttribute, AirstrikeRules.WeaponId)
			task.wait(0.5)
			local beforeStrike = (humanoidOf(kaiju) :: Humanoid).Health
			testRemote:FireClient(human, { command = "human_fire", shots = 8, part = kaijuRoot })
			expect("a laser held on the kaiju calls a strike", 6, phaseIs("Inbound"))
			-- Asked again until it is there: a window in the background draws a frame now and
			-- then, and the warning is only written when one is drawn.
			local warned = report(kaiju, "bombers")
			local framesBefore = warned.framesDrawn
			expect("the kaiju is warned about it", 3, function()
				testRemote:FireClient(kaiju, { command = "report", stage = "bombers" })
				warned = reports.bombers
				return string.find(warned.airstrike, string.upper(strike), 1, true) ~= nil
			end, function()
				return `"{warned.airstrike}", {warned.framesDrawn - framesBefore} frames meanwhile, `
					.. warned.screen
			end)
			expect("letting go sends it away", 6, phaseIs("Waiting"))
			task.wait(volley.flight + 1)
			expect("and nothing falls", 0, function()
				return (humanoidOf(kaiju) :: Humanoid).Health >= beforeStrike
			end)
			expect(
				"it can be called again",
				AirstrikeRules.SpoiledCooldownSeconds + 1,
				phaseIs("Ready")
			)
			testRemote:FireClient(human, { command = "human_fire", shots = 20, part = kaijuRoot })
			expect("a strike that is guided in hits the kaiju", 16, function()
				return (humanoidOf(kaiju) :: Humanoid).Health
					<= beforeStrike - volley.kaijuDamage * 2
			end, function()
				return `lost {beforeStrike - (humanoidOf(kaiju) :: Humanoid).Health}`
			end)
			human:SetAttribute(WeaponContract.EquippedAttribute, WeaponContract.Default)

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
			local fellAt = os.clock()
			stand:Destroy()
			expect("the commander redeploys in their city", 35, function()
				return human.Character ~= fallen
					and isDeployed(human, PlayerRole.Human)
					and flatDistance(rootOf(human).Position, (assigned :: any).center)
						< (assigned :: any).radius
			end)

			expect("after sitting out for the respawn time", 0, function()
				return os.clock() - fellAt >= RespawnRules.FirstSeconds - 2
			end, function()
				return `{os.clock() - fellAt} seconds`
			end)

			rest:Start()

			-- Nothing carries over into the next round.
			local ending = humanoidOf(kaiju) :: Humanoid
			ending.Health = 0
			expect("that round ends too", 10, function()
				return roundService:GetPhase() ~= "Active"
			end)
			expect("another round follows", 90, function()
				return roundService:GetPhase() == "Active"
			end)
			expect("last round's guns belong to nobody", 1, function()
				return cityGun:GetAttribute(TurretContract.Attribute.OwnerUserId) == 0
			end)
			-- Whoever commands now has the factory of their city as it is after capturing it:
			-- open, with one free tank.
			local veteran = if human:GetAttribute(PlayerRole.Attribute) == PlayerRole.Human
				then human
				else kaiju
			local theirs = (shop.Parent :: Instance):FindFirstChild(
				tostring(veteran:GetAttribute("AssignedCityId"))
			) :: Instance
			expect("a commander starts with their factory", 3, function()
				return theirs:GetAttribute(shopAttribute.Open) == true
					and theirs:GetAttribute(shopAttribute.Units) == 1
					and theirs:GetAttribute(shopAttribute.CountPrefix .. "Tank") == 1
			end, function()
				return `{theirs.Name}, {theirs:GetAttribute(shopAttribute.Units)} units`
			end)
			expect("last round's factory and orders are gone", 1, function()
				return stock("Scout") == 0
					and (shop == theirs or shop:GetAttribute(shopAttribute.Open) ~= true)
					and human:GetAttribute(UnitContract.OrderAttribute)
						== UnitContract.Order.Defend
			end)
		end

		local function testSiege()
			-- With three players there are two commanders and so two cities at stake.
			local plan = WorldPlan.Get()
			-- Only the windows opening: on a busy computer the third takes its time.
			expect("three clients ready", 240, function()
				local count = 0
				for _, player in Players:GetPlayers() do
					count += if ready[player] then 1 else 0
				end
				return count == 3
			end)
			-- Whoever loaded first may already be playing alone.
			local kaiju = Players:GetPlayers()[1]
			-- A new server may still be building the map they asked for.
			expect("a round is running", 150, function()
				return roundService:GetPhase() == "Active"
			end)
			local waiting = false
			for _, player in Players:GetPlayers() do
				waiting = waiting
					or player:GetAttribute(PlayerRole.Attribute) == PlayerRole.Spectator
			end
			if waiting then
				for _, player in Players:GetPlayers() do
					local humanoid = humanoidOf(player)
					if
						humanoid
						and player:GetAttribute(PlayerRole.Attribute) == PlayerRole.Kaiju
					then
						humanoid.Health = 0
					end
				end
			end
			local commanders = {} :: { Player }
			expect("the round has one kaiju and two commanders", 100, function()
				table.clear(commanders)
				local attackers = 0
				for _, player in Players:GetPlayers() do
					if isDeployed(player, PlayerRole.Kaiju) then
						attackers += 1
						kaiju = player
					elseif isDeployed(player, PlayerRole.Human) then
						table.insert(commanders, player)
					end
				end
				return roundService:GetPhase() == "Active" and attackers == 1 and #commanders == 2
			end)
			local evacuee, host = commanders[1], commanders[2]
			local lostCity = tostring(evacuee:GetAttribute("AssignedCityId"))
			local refuge = tostring(host:GetAttribute("AssignedCityId"))
			expect("each commander was given their own city", 1, function()
				return lostCity ~= refuge
					and CityCoreContract.GetDefinition(lostCity) ~= nil
					and CityCoreContract.GetDefinition(refuge) ~= nil
			end)
			task.wait(Config.Round.SpawnProtectionSeconds + 1)
			-- Somebody who is down may come back at a teammate's side.
			local victim = humanoidOf(evacuee) :: Humanoid
			victim.Health = 0
			expect("a commander is out for a while", 3, function()
				return type(evacuee:GetAttribute("RespawnAt")) == "number"
			end)
			testRemote:FireClient(evacuee, {
				command = "city",
				request = { action = "returnTo", cityId = refuge },
			})
			-- It takes 15 seconds. But all the Studio windows of this test share one store on the
			-- disk, and a new body has been seen to wait 25 for that.
			expect("and comes back to help in a teammate's city", 75, function()
				local city = WorldPlan.CityById(refuge) :: any
				return evacuee:GetAttribute("RespawnAt") == nil
					and isDeployed(evacuee, PlayerRole.Human)
					and flatDistance(rootOf(evacuee).Position, city.center) < city.radius
			end)
			expect("while their own city stays theirs", 1, function()
				return evacuee:GetAttribute("AssignedCityId") == lostCity
			end)

			local function coreOf(cityId: string): Model
				for _, tagged in CollectionService:GetTagged(DestructibleContract.Tag) do
					if
						tagged:IsA("Model")
						and tagged:GetAttribute(CityCoreContract.Attribute.CoreId) ~= nil
						and tagged:GetAttribute(CityCoreContract.Attribute.CityId) == cityId
					then
						return tagged
					end
				end
				error(`no core in {cityId}`, 0)
			end
			local function stationOf(cityId: string): Model
				local id = WorldPlan.PowerStationId(cityId)
				for _, tagged in CollectionService:GetTagged(DestructibleContract.Tag) do
					if
						tagged:IsA("Model")
						and tagged:GetAttribute(DestructibleContract.Attribute.StructureId)
							== id
					then
						return tagged
					end
				end
				error(`no power station in {cityId}`, 0)
			end
			local function coreHealth(core: Model): number
				return core:GetAttribute(DestructibleContract.Attribute.CurrentHealth) :: number
			end
			local function besiege(core: Model)
				local id = core:GetAttribute(DestructibleContract.Attribute.StructureId) :: string
				local corePlan = plan.buildingById[id]
				assert(corePlan, `{id} is not in the plan`)
				local spot = corePlan.cframe
					* CFrame.new(0, 38, -corePlan.size.Z / 2 - 30)
					* CFrame.Angles(0, math.pi, 0)
				kaiju:RequestStreamAroundAsync(spot.Position, 5)
				local body = rootOf(kaiju)
				body.Anchored = true
				body.CFrame = spot
			end

			local lostCore, refugeCore = coreOf(lostCity), coreOf(refuge)
			local points = evacuee:GetAttribute("DefenderPoints") :: number
			local lostStation = stationOf(lostCity)
			expect("two guns guard the station without being claimed", 1, function()
				local guards = 0
				for _, gun in CollectionService:GetTagged(TurretContract.Tag) do
					if
						gun:GetAttribute("HomeCityId") == lostCity
						and gun:GetAttribute(TurretContract.Attribute.GuardsStation) == true
						and gun:GetAttribute(TurretContract.Attribute.OwnerTeam) == PlayerRole.Human
						and gun:GetAttribute(TurretContract.Attribute.Tier) == 1
					then
						guards += 1
					end
				end
				return guards == 2
			end)
			expect("a core is shielded by its power station", 1, function()
				return lostCore:GetAttribute(CoreShield.PoweredAttribute) == true
			end)
			besiege(lostCore)
			local sound = coreHealth(lostCore)
			testRemote:FireClient(kaiju, { command = "attack", hits = 3 })
			expect("a shield turns blows away from a core", 12, function()
				local turned = lostCore:GetAttribute(CoreShield.HitsAttribute)
				return type(turned) == "number" and turned > 0
			end)
			expect("and they do it no harm", 1, function()
				return coreHealth(lostCore) == sound
			end, function()
				return `{coreHealth(lostCore)} of {sound}`
			end)
			task.wait(3 * 0.72)
			-- The city's own guns must not decide how this check ends.
			local besieger = humanoidOf(kaiju) :: Humanoid
			besieger.MaxHealth, besieger.Health = 1e6, 1e6
			besiege(lostStation)
			local whole = coreHealth(lostStation)
			testRemote:FireClient(kaiju, { command = "attack", hits = 3 })
			task.wait(4 * 0.72)
			expect("a kaiju that has not grown yet cannot hurt a power station", 1, function()
				return coreHealth(lostStation) == whole
			end, function()
				return `{coreHealth(lostStation)} of {whole}`
			end)
			feed(kaiju, EconomyContract.EvolutionThresholds[1])
			expect("a town's worth of food lets it evolve", 3, function()
				return kaiju:GetAttribute("EvolutionChoicesPending") ~= ""
			end)
			testRemote:FireClient(kaiju, { command = "evolve" })
			expect("and it does", 5, function()
				return kaiju:GetAttribute("EvolutionLevel") == 1
			end)
			feed(kaiju, EconomyContract.EvolutionThresholds[2])
			-- What it eats while it rests counts for half, and never for the last bite.
			local fullest = EconomyContract.EvolutionThresholds[2] * EconomyContract.RestingFull
			expect("but not twice in a row", 1, function()
				local saved = kaiju:GetAttribute("BioEnergy") :: number
				return kaiju:GetAttribute("EvolutionChoicesPending") == ""
					and saved > 0
					and saved <= fullest
			end, function()
				return `{kaiju:GetAttribute("BioEnergy")} of {fullest}`
			end)
			local stationStartedAt = os.clock()
			task.spawn(function()
				while coreHealth(lostStation) > 0 and os.clock() - stationStartedAt < 60 do
					testRemote:FireClient(kaiju, { command = "attack", hits = 4 })
					task.wait(4 * 0.72)
				end
			end)
			expect("a power station falls and takes the shield with it", 60, function()
				return coreHealth(lostStation) <= 0
					and lostCore:GetAttribute(CoreShield.PoweredAttribute) ~= true
			end, function()
				return `station health {coreHealth(lostStation)}`
			end)
			expect("and a resting kaiju never saves up all of the next one", 1, function()
				return (kaiju:GetAttribute("BioEnergy") :: number) <= fullest
			end, function()
				return `{kaiju:GetAttribute("BioEnergy")} of {fullest}`
			end)
			expect("but the core is still whole", 1, function()
				return coreHealth(lostCore) == sound
			end)
			-- The other city's is all but broken already: once is enough to have tried it.
			local refugeStation = stationOf(refuge)
			task.wait(4 * 0.72)
			refugeStation:SetAttribute(DestructibleContract.Attribute.CurrentHealth, 1)
			besiege(refugeStation)
			testRemote:FireClient(kaiju, { command = "attack", hits = 3 })
			expect("the other city loses its station as well", 12, function()
				return refugeCore:GetAttribute(CoreShield.PoweredAttribute) ~= true
			end)
			task.wait(3 * 0.72)
			besiege(lostCore)
			local blowTimes = {} :: { string }
			local siegeStartedAt = os.clock()
			-- Tells a kaiju that never swung from one that swung and missed.
			local swings, lastSwing = 0, 0
			local folder = ReplicatedStorage:FindFirstChild("Remotes") :: Instance
			local swingConnection = (folder:FindFirstChild("AbilityRequest") :: RemoteEvent).OnServerEvent:Connect(
				function(player)
					if player == kaiju then
						swings += 1
						lastSwing = math.floor(os.clock() - siegeStartedAt)
					end
				end
			)
			lostCore
				:GetAttributeChangedSignal(DestructibleContract.Attribute.CurrentHealth)
				:Connect(function()
					table.insert(
						blowTimes,
						`{math.floor((os.clock() - siegeStartedAt) * 10) / 10}s {coreHealth(
							lostCore
						)}`
					)
				end)
			local function hasFallen(): boolean
				return lostCore:GetAttribute(CityCoreContract.Attribute.CoreState)
					== CityCoreContract.State.Destroyed
			end
			-- Four copies of the game on one machine can run well below full speed, and
			-- some cities mend their own cores, so it hits until the job is done.
			task.spawn(function()
				while not hasFallen() and os.clock() - siegeStartedAt < 90 do
					testRemote:FireClient(kaiju, { command = "attack", hits = 4 })
					task.wait(4 * 0.72)
				end
			end)
			expect("a core falls to repeated Smashes", 90, hasFallen, function()
				return `core health {coreHealth(lostCore)}, phase {roundService:GetPhase()}, `
					.. `{lostCity}, {swings} swings asked for, the last at {lastSwing}s, `
					.. `the kaiju {math.floor(
						(rootOf(kaiju).Position - lostCore:GetPivot().Position).Magnitude
					)} studs away, `
					.. table.concat(blowTimes, " ")
			end)
			swingConnection:Disconnect()
			expect("one core falling does not end the round", 1, function()
				return roundService:GetPhase() == "Active"
			end)
			-- They are left to watch it come down first.
			expect("only its commander is told to evacuate, with points to rebuild", 10, function()
				return evacuee:GetAttribute("NeedsEvacuation") == true
					and host:GetAttribute("NeedsEvacuation") ~= true
					and (evacuee:GetAttribute("DefenderPoints") :: number) >= points + 300
			end)
			task.wait(0.5)
			local stranded = report(evacuee, "stranded")
			expect("the evacuation choices are on screen", 1, function()
				return stranded.evacuationChoices == 1
			end, function()
				return `{stranded.evacuationChoices} choices`
			end)
			testRemote:FireClient(evacuee, {
				command = "city",
				request = { action = "evacuate", cityId = refuge },
			})
			expect("the evacuee lands in the other city", 6, function()
				local city = WorldPlan.CityById(refuge) :: any
				return evacuee:GetAttribute("AssignedCityId") == refuge
					and evacuee:GetAttribute("NeedsEvacuation") == false
					and flatDistance(rootOf(evacuee).Position, city.center) < city.radius
			end)

			-- The same choice, made by somebody who is down when they are asked.
			local deployedTo = evacuee:GetAttribute("AssignedCityId")
			task.wait(2.2)
			evacuee:SetAttribute("AssignedCityId", "")
			evacuee:SetAttribute("NeedsEvacuation", true);
			(humanoidOf(evacuee) :: Humanoid).Health = 0
			expect("a downed commander is told when they are back", 3, function()
				return type(evacuee:GetAttribute("RespawnAt")) == "number"
			end)
			testRemote:FireClient(evacuee, {
				command = "city",
				request = { action = "evacuate", cityId = refuge },
			})
			expect("a downed commander can choose a city", 4, function()
				return evacuee:GetAttribute("AssignedCityId") == deployedTo
					and evacuee:GetAttribute("NeedsEvacuation") == false
					and evacuee:GetAttribute("RespawnAt") ~= nil
			end)
			expect("and comes back in it", 40, function()
				local city = WorldPlan.CityById(refuge) :: any
				local humanoid = humanoidOf(evacuee)
				return humanoid ~= nil
					and humanoid.Health > 0
					and evacuee:GetAttribute("RespawnAt") == nil
					and flatDistance(rootOf(evacuee).Position, city.center) < city.radius
			end)

			-- Some cities land their commanders too far from the core to mend it.
			local mender = rootOf(evacuee)
			local corePosition = refugeCore:GetPivot().Position
			local away = (mender.Position - corePosition) * Vector3.new(1, 0, 1)
			local reach = EconomyContract.CoreRepair.MaxDistance * 0.7
			if away.Magnitude > reach then
				mender.CFrame += away.Unit * (reach - away.Magnitude)
			end
			besiege(refugeCore)
			local intact = coreHealth(refugeCore)
			-- With Titan Fortress standing, a shield gives back more than one hit does.
			local mending = false
			task.spawn(function()
				while not mending do
					testRemote:FireClient(kaiju, { command = "attack", hits = 2 })
					task.wait(2 * 0.72)
				end
			end)
			local bruised, bruise = pcall(expect, "the second core is damaged", 30, function()
				return coreHealth(refugeCore) <= intact - Config.Combat.BasicAttackDamage * 3
			end, function()
				return `{coreHealth(refugeCore)} of {intact} in {refuge}`
			end)
			mending = true
			assert(bruised, bruise)
			task.wait(1.5)
			expect("the evacuee has earned enough for a repair", 60, function()
				return (evacuee:GetAttribute("DefenderPoints") :: number) >= 180
			end)
			task.wait(0.6)
			local offered = report(evacuee, "repair").repairLabel
			expect("the repair button is ready", 1, function()
				return type(offered) == "string"
					and string.match(offered, "REPAIR CORE\n180 POINTS$") ~= nil
			end, function()
				return tostring(offered)
			end)
			local damaged = coreHealth(refugeCore)
			local repairRequest = {
				command = "city",
				request = { action = "repairCore", cityId = refuge },
			}
			testRemote:FireClient(evacuee, repairRequest)
			expect("the evacuee repairs the core", 5, function()
				return coreHealth(refugeCore) > damaged
			end)
			local repaired = coreHealth(refugeCore)
			testRemote:FireClient(evacuee, repairRequest)
			task.wait(1)
			expect("a second repair has to wait", 1, function()
				-- Lower is fine: the kaiju may still be swinging. So is a little more: the
				-- city's own crews are at work too (CityHelp).
				local most = refugeCore:GetAttribute(DestructibleContract.Attribute.MaxHealth)
				return coreHealth(refugeCore) <= repaired + (most :: number) * 0.05
			end)

			-- Going through the lobby is worth nothing: no new points, no shorter wait.
			local down = humanoidOf(evacuee) :: Humanoid
			down.Health = 0
			expect("a commander who has just spent is taken down", 3, function()
				return type(evacuee:GetAttribute(RespawnRules.Attribute)) == "number"
			end)
			local due = evacuee:GetAttribute(RespawnRules.Attribute) :: number
			local purse = evacuee:GetAttribute("DefenderPoints") :: number
			testRemote:FireClient(evacuee, { command = "giveUp" })
			expect("and may leave for the lobby", 10, function()
				return isDeployed(evacuee, PlayerRole.Spectator)
			end)
			wish(evacuee, "Commander", refuge)
			expect("coming back they still have to wait", 5, function()
				return evacuee:GetAttribute(PlayerRole.Attribute) == PlayerRole.Human
					and evacuee:GetAttribute(RespawnRules.Attribute) == due
					and not isDeployed(evacuee, PlayerRole.Human)
			end, function()
				return `{evacuee:GetAttribute(RespawnRules.Attribute)}, not {due}`
			end)
			expect("with what they had left", 1, function()
				return (evacuee:GetAttribute("DefenderPoints") :: number) <= purse + 40
			end, function()
				return `{evacuee:GetAttribute("DefenderPoints")} after {purse}`
			end)
			expect("until their time is up", 40, function()
				return isDeployed(evacuee, PlayerRole.Human)
					and evacuee:GetAttribute(RespawnRules.Attribute) == nil
					and workspace:GetServerTimeNow() >= due - 0.2
			end)

			-- If the kaiju quits, the round ends and the others play on without them.
			testRemote:FireClient(kaiju, { command = "leave" })
			expect("the kaiju leaving ends the round", 20, function()
				return #Players:GetPlayers() == 2 and roundService:GetPhase() ~= "Active"
			end)
			expect("the remaining pair get a new round", 90, function()
				local a, b = evacuee, host
				return roundService:GetPhase() == "Active"
					and (
						(isDeployed(a, PlayerRole.Kaiju) and isDeployed(b, PlayerRole.Human))
						or (isDeployed(b, PlayerRole.Kaiju) and isDeployed(a, PlayerRole.Human))
					)
			end)

			-- Nobody has to play. A game waits until somebody asks for one.
			local ending = if isDeployed(evacuee, PlayerRole.Kaiju) then evacuee else host
			wish(evacuee, nil)
			wish(host, nil)
			local ended = humanoidOf(ending) :: Humanoid
			ended.Health = 0
			expect("both are back in the lobby", 60, function()
				return isDeployed(evacuee, PlayerRole.Spectator)
					and isDeployed(host, PlayerRole.Spectator)
					and roundService:GetPhase() ~= "Results"
			end)
			task.wait(6)
			expect("with nobody in line no game starts", 0, function()
				return roundService:GetPhase() ~= "Active" and not roundService:IsDrawn()
			end)

			-- One of them wants to defend; the other and a newcomer both want the kaiju.
			local alreadyHere = {} :: { [Player]: boolean }
			for _, player in Players:GetPlayers() do
				alreadyHere[player] = true
			end
			StudioTestService:AddPlayers(1)
			local arrival: Player? = nil
			expect("somebody new asks for a game", 80, function()
				for _, player in Players:GetPlayers() do
					if not alreadyHere[player] then
						arrival = player
					end
				end
				return arrival ~= nil and LobbyContract.IsQueued(arrival :: Player)
			end)
			wish(evacuee, "Kaiju", nil, "computer")
			local cities = CityCoreContract.CitiesOf(mapId)
			local favourite = cities[math.random(#cities)].cityId
			wish(host, "Commander", favourite, "computer")
			expect("the teams are drawn once everybody is in", 30, function()
				return roundService:IsDrawn()
			end)
			expect("from those who asked for the kaiju", 1, function()
				local attackers = 0
				for _, player in { evacuee, arrival :: Player } do
					if player:GetAttribute(PlayerRole.Attribute) == PlayerRole.Kaiju then
						attackers += 1
					end
				end
				return attackers == 1
					and host:GetAttribute(PlayerRole.Attribute) == PlayerRole.Human
			end)
			local quitter = evacuee
			for _, player in Players:GetPlayers() do
				if player:GetAttribute(PlayerRole.Attribute) == PlayerRole.Kaiju then
					quitter = player
				end
			end
			testRemote:FireClient(quitter, { command = "leave" })
			expect("the kaiju leaving the countdown is replaced", 25, function()
				local attackers = 0
				for _, player in Players:GetPlayers() do
					if player:GetAttribute(PlayerRole.Attribute) == PlayerRole.Kaiju then
						attackers += 1
					end
				end
				return #Players:GetPlayers() == 2 and attackers == 1
			end)
			expect("and that round starts with a kaiju and a commander", 45, function()
				local attackers, defenders = 0, 0
				for _, player in Players:GetPlayers() do
					attackers += if isDeployed(player, PlayerRole.Kaiju) then 1 else 0
					defenders += if isDeployed(player, PlayerRole.Human) then 1 else 0
				end
				return roundService:GetPhase() == "Active" and attackers == 1 and defenders == 1
			end)
			expect("the commander defends the city they asked for", 1, function()
				return host:GetAttribute("AssignedCityId") == favourite
			end, function()
				return `{host:GetAttribute("AssignedCityId")}, not {favourite}`
			end)
			expect("and the computer holds one more, with its own guns", 3, function()
				local cores, manned = 0, 0
				for _, core in CollectionService:GetTagged(DestructibleContract.Tag) do
					if core:GetAttribute(CityCoreContract.Attribute.CoreId) == nil then
						continue
					end
					cores += 1
					if core:GetAttribute(CityCoreContract.Attribute.OwnerUserId) == 0 then
						local cityId = core:GetAttribute(CityCoreContract.Attribute.CityId)
						for _, gun in CollectionService:GetTagged(TurretContract.Tag) do
							manned += if gun:GetAttribute("HomeCityId") == cityId
									and gun:GetAttribute(TurretContract.Attribute.OwnerTeam)
										== PlayerRole.Human
								then 1
								else 0
						end
					end
				end
				return cores == 2 and manned >= 3
			end)

			-- Anybody may go back to the lobby without leaving the game.
			testRemote:FireClient(host, { command = "giveUp" })
			expect("a commander can leave the battle, and it goes on", 10, function()
				return isDeployed(host, PlayerRole.Spectator)
					and host:GetAttribute("AssignedCityId") == ""
					and not LobbyContract.IsQueued(host)
					and roundService:GetPhase() == "Active"
			end)
			local last = if quitter == evacuee then arrival :: Player else evacuee
			testRemote:FireClient(last, { command = "giveUp" })
			expect("the kaiju leaving the battle ends it", 10, function()
				return roundService:GetPhase() ~= "Active"
			end)
			expect("and both are in the lobby", 40, function()
				return isDeployed(host, PlayerRole.Spectator)
					and isDeployed(last, PlayerRole.Spectator)
			end)
		end

		local succeeded, failure = pcall(function()
			if requested == StudioTestProtocol.RoundsTest then
				testRounds()
			else
				testSiege()
			end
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
