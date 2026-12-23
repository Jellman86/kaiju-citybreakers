--!strict

local CollectionService = game:GetService("CollectionService")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local DestructibleContract = require(ReplicatedStorage.Shared.DestructibleContract)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local ShuffleBag = require(ReplicatedStorage.Shared.ShuffleBag)

type ControlGrantedCallback = (player: Player) -> ()
type Role = PlayerRole.Value
type LobbySpawnProvider = () -> BasePart?

local BODY_COLOR = Color3.fromRGB(31, 48, 55)
local ARMOR_COLOR = Color3.fromRGB(22, 33, 42)
local ENERGY_COLOR = Color3.fromRGB(53, 225, 211)
local EYE_COLOR = Color3.fromRGB(255, 190, 64)
local SPAWN_CLEARANCE_STUDS = 1

local function scaledOffset(offset: CFrame, scale: number): CFrame
	return CFrame.new(offset.Position * scale) * offset.Rotation
end

local function getBodyPart(character: Model, name: string): BasePart?
	local bodyPart = character:FindFirstChild(name, true)
	if bodyPart and bodyPart:IsA("BasePart") then
		return bodyPart
	end
	return nil
end

local function createHeadAimPivot(character: Model, shell: Model)
	local head = getBodyPart(character, "Head")
	if not head then
		return
	end

	local pivot = Instance.new("Part")
	pivot.Name = "HeadAimPivot"
	pivot.Size = Vector3.one
	pivot.CFrame = head.CFrame
	pivot.Transparency = 1
	pivot.Anchored = false
	pivot.CanCollide = false
	pivot.CanQuery = false
	pivot.CanTouch = false
	pivot.Massless = true
	pivot.CastShadow = false
	pivot.Parent = shell

	local motor = Instance.new("Motor6D")
	motor.Name = "HeadAimMotor"
	motor.Part0 = head
	motor.Part1 = pivot
	motor.Parent = pivot
end

local function createShellPart(
	parent: Instance,
	target: BasePart,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = target.CFrame * offset
	part.Color = color
	part.Material = material
	part.Shape = shape
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent

	-- A dedicated shell motor keeps the procedural Brontide skin attached to the
	-- invisible avatar while giving client-side attack poses a persistent visual
	-- pivot. Animator-owned body-joint transforms are cleared by the avatar pass;
	-- this motor's C0 is not.
	local motor = Instance.new("Motor6D")
	motor.Name = "ShellMotor"
	motor.Part0 = target
	motor.Part1 = part
	motor.C0 = offset
	motor.Parent = part

	return part
end

local function attachShellPart(
	character: Model,
	parent: Instance,
	targetName: string,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material,
	shape: Enum.PartType
)
	local target = getBodyPart(character, targetName)
	if target then
		local shellScale = Config.StarterKaiju.PrototypeScale
			/ Config.StarterKaiju.ShellReferenceScale
		createShellPart(
			parent,
			target,
			name,
			size * shellScale,
			scaledOffset(offset, shellScale),
			color,
			material,
			shape
		)
	end
end

local function hideAvatarAppearance(character: Model)
	local shell = character:FindFirstChild("BrontideVisual")
	for _, descendant in character:GetDescendants() do
		if shell and descendant:IsDescendantOf(shell) then
			continue
		end
		if descendant:IsA("BasePart") then
			descendant.Transparency = 1
			descendant.CastShadow = false
		elseif descendant:IsA("Decal") then
			descendant.Transparency = 1
		end
	end
end

local function createBrontideShell(character: Model)
	local previousShell = character:FindFirstChild("BrontideVisual")
	if previousShell then
		previousShell:Destroy()
	end

	hideAvatarAppearance(character)

	local shell = Instance.new("Model")
	shell.Name = "BrontideVisual"
	shell:SetAttribute("OriginalCharacter", "Brontide")
	shell.Parent = character
	createHeadAimPivot(character, shell)

	attachShellPart(
		character,
		shell,
		"UpperTorso",
		"Chest",
		Vector3.new(10, 7.5, 6),
		CFrame.new(0, 0.3, 0),
		BODY_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Block
	)
	attachShellPart(
		character,
		shell,
		"LowerTorso",
		"Belly",
		Vector3.new(7.5, 4.5, 5.5),
		CFrame.new(0, 0, 0),
		ARMOR_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Block
	)
	attachShellPart(
		character,
		shell,
		"UpperTorso",
		"LeftShoulder",
		Vector3.new(5, 5, 5),
		CFrame.new(-5.2, 1.5, 0),
		BODY_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"UpperTorso",
		"RightShoulder",
		Vector3.new(5, 5, 5),
		CFrame.new(5.2, 1.5, 0),
		BODY_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)

	attachShellPart(
		character,
		shell,
		"HeadAimPivot",
		"Skull",
		Vector3.new(7, 5.8, 6.5),
		CFrame.new(0, 0.2, 0),
		BODY_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"HeadAimPivot",
		"Muzzle",
		Vector3.new(5.8, 2.8, 5),
		CFrame.new(0, -1.1, -4),
		ARMOR_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Block
	)
	attachShellPart(
		character,
		shell,
		"HeadAimPivot",
		"LeftEye",
		Vector3.new(0.8, 0.8, 0.8),
		CFrame.new(-1.65, 0.65, -3),
		EYE_COLOR,
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"HeadAimPivot",
		"RightEye",
		Vector3.new(0.8, 0.8, 0.8),
		CFrame.new(1.65, 0.65, -3),
		EYE_COLOR,
		Enum.Material.Neon,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"HeadAimPivot",
		"CrownLeft",
		Vector3.new(1.4, 4.5, 1.4),
		CFrame.new(-2, 3, 0.4) * CFrame.Angles(0, 0, math.rad(-24)),
		ENERGY_COLOR,
		Enum.Material.Neon,
		Enum.PartType.Block
	)
	attachShellPart(
		character,
		shell,
		"HeadAimPivot",
		"CrownCentre",
		Vector3.new(1.6, 5.5, 1.6),
		CFrame.new(0, 3.5, 0.8) * CFrame.Angles(math.rad(-10), 0, 0),
		ENERGY_COLOR,
		Enum.Material.Neon,
		Enum.PartType.Block
	)
	attachShellPart(
		character,
		shell,
		"HeadAimPivot",
		"CrownRight",
		Vector3.new(1.4, 4.5, 1.4),
		CFrame.new(2, 3, 0.4) * CFrame.Angles(0, 0, math.rad(24)),
		ENERGY_COLOR,
		Enum.Material.Neon,
		Enum.PartType.Block
	)

	attachShellPart(
		character,
		shell,
		"LeftUpperArm",
		"LeftUpperArmShell",
		Vector3.new(4.2, 7.5, 4.2),
		CFrame.identity,
		BODY_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"RightUpperArm",
		"RightUpperArmShell",
		Vector3.new(4.2, 7.5, 4.2),
		CFrame.identity,
		BODY_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"LeftLowerArm",
		"LeftForearmShell",
		Vector3.new(4.5, 7, 4.5),
		CFrame.new(0, -0.2, 0),
		ARMOR_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"RightLowerArm",
		"RightForearmShell",
		Vector3.new(4.5, 7, 4.5),
		CFrame.new(0, -0.2, 0),
		ARMOR_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"LeftHand",
		"LeftClaw",
		Vector3.new(5.5, 2.4, 6),
		CFrame.new(0, -0.5, -1.2),
		ARMOR_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"RightHand",
		"RightClaw",
		Vector3.new(5.5, 2.4, 6),
		CFrame.new(0, -0.5, -1.2),
		ARMOR_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)

	attachShellPart(
		character,
		shell,
		"LeftUpperLeg",
		"LeftThighShell",
		Vector3.new(5.2, 8, 5.2),
		CFrame.identity,
		BODY_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"RightUpperLeg",
		"RightThighShell",
		Vector3.new(5.2, 8, 5.2),
		CFrame.identity,
		BODY_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"LeftLowerLeg",
		"LeftShinShell",
		Vector3.new(4.7, 7.5, 4.7),
		CFrame.identity,
		ARMOR_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"RightLowerLeg",
		"RightShinShell",
		Vector3.new(4.7, 7.5, 4.7),
		CFrame.identity,
		ARMOR_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Ball
	)
	attachShellPart(
		character,
		shell,
		"LeftFoot",
		"LeftFootShell",
		Vector3.new(5.5, 2.5, 8),
		CFrame.new(0, -0.2, -1.5),
		ARMOR_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Block
	)
	attachShellPart(
		character,
		shell,
		"RightFoot",
		"RightFootShell",
		Vector3.new(5.5, 2.5, 8),
		CFrame.new(0, -0.2, -1.5),
		ARMOR_COLOR,
		Enum.Material.Slate,
		Enum.PartType.Block
	)

	for index = 1, 4 do
		local height = 5 - index * 0.55
		attachShellPart(
			character,
			shell,
			if index <= 2 then "UpperTorso" else "LowerTorso",
			`EnergySpine{index}`,
			Vector3.new(1.4, height, 1.4),
			CFrame.new(0, 3.2 - index * 2.25, 3.5) * CFrame.Angles(math.rad(38), 0, math.rad(45)),
			ENERGY_COLOR,
			Enum.Material.Neon,
			Enum.PartType.Block
		)
	end

	for index = 1, 5 do
		local width = 4.8 - index * 0.55
		attachShellPart(
			character,
			shell,
			"LowerTorso",
			`Tail{index}`,
			Vector3.new(width, width, 4.8),
			CFrame.new(0, -0.7 - index * 0.45, 3.5 + index * 3.35)
				* CFrame.Angles(math.rad(8 + index * 2), 0, 0),
			if index == 5 then ENERGY_COLOR else BODY_COLOR,
			if index == 5 then Enum.Material.Neon else Enum.Material.Slate,
			Enum.PartType.Ball
		)
	end

	local highlight = Instance.new("Highlight")
	highlight.Name = "ReadabilityOutline"
	highlight.Adornee = shell
	highlight.FillTransparency = 1
	highlight.OutlineColor = Color3.fromRGB(13, 26, 31)
	highlight.OutlineTransparency = 0.25
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = shell
end

local function createKaijuContactHull(character: Model, rootPart: BasePart)
	local previousHull = character:FindFirstChild("KaijuContactHull")
	if previousHull then
		previousHull:Destroy()
	end

	local hull = Instance.new("Part")
	hull.Name = "KaijuContactHull"
	hull.Shape = Enum.PartType.Cylinder
	hull.Size = Config.MixedScale.ContactHullSize
	hull.CFrame = rootPart.CFrame
		* CFrame.new(Config.MixedScale.ContactHullOffset)
		* CFrame.Angles(0, 0, math.rad(90))
	hull.Transparency = 1
	hull.Anchored = false
	hull.CanCollide = true
	hull.CanQuery = false
	hull.CanTouch = false
	hull.Massless = true
	hull.CastShadow = false
	hull.Parent = character
	hull.CollisionGroup = PlayerRole.CollisionGroup.KaijuContact

	local weld = Instance.new("WeldConstraint")
	weld.Name = "KaijuContactWeld"
	weld.Part0 = rootPart
	weld.Part1 = hull
	weld.Parent = hull
end

local KaijuService = {}
KaijuService.__index = KaijuService

-- Holds a character still until the ground around its spawn has reached the
-- client, so nobody drops through terrain that has not streamed in yet.
local function holdUntilStreamed(player: Player, character: Model, rootPart: BasePart)
	rootPart.Anchored = true
	task.spawn(function()
		pcall(function()
			player:RequestStreamAroundAsync(rootPart.Position, 5)
		end)
		task.wait(0.35)
		if character.Parent and rootPart.Parent then
			rootPart.Anchored = false
		end
	end)
end

local function placeCharacterAtSpawn(
	character: Model,
	rootPart: BasePart,
	spawnName: string
): boolean
	local world = workspace:FindFirstChild(Config.Prototype.WorldName)
	local spawn = world and world:FindFirstChild(spawnName)
	if not spawn or not spawn:IsA("SpawnLocation") then
		warn(`[KaijuService] Generated {spawnName} is unavailable`)
		return false
	end

	local boundingCFrame, boundingSize = character:GetBoundingBox()
	local characterBottom = boundingCFrame.Position.Y - boundingSize.Y / 2
	local rootToBottom = math.max(rootPart.Position.Y - characterBottom, 0)
	local spawnTop = spawn.Position.Y + spawn.Size.Y / 2
	local rootPosition = Vector3.new(
		spawn.Position.X,
		spawnTop + rootToBottom + SPAWN_CLEARANCE_STUDS,
		spawn.Position.Z
	)
	local lookVector = spawn.CFrame.LookVector
	local horizontalLook = Vector3.new(lookVector.X, 0, lookVector.Z)
	if horizontalLook.Magnitude < 0.001 then
		horizontalLook = Vector3.new(0, 0, -1)
	else
		horizontalLook = horizontalLook.Unit
	end

	rootPart.CFrame = CFrame.lookAt(rootPosition, rootPosition + horizontalLook)
	rootPart.AssemblyLinearVelocity = Vector3.zero
	rootPart.AssemblyAngularVelocity = Vector3.zero
	return true
end

function KaijuService.new(
	onControlGranted: ControlGrantedCallback,
	getLobbySpawn: LobbySpawnProvider?,
	onKaijuDefeated: (() -> ())?,
	onKaijuDisconnected: (() -> ())?,
	onDefenderRemoved: ((player: Player) -> ())?
)
	local self = setmetatable({}, KaijuService)

	self._onControlGranted = onControlGranted
	self._getLobbySpawn = getLobbySpawn
	self._onKaijuDefeated = onKaijuDefeated
	self._onKaijuDisconnected = onKaijuDisconnected
	self._onDefenderRemoved = onDefenderRemoved
	self._connections = {} :: { RBXScriptConnection }
	self._characterConnections = {} :: { [Model]: { RBXScriptConnection } }
	self._playerConnections = {} :: { [Player]: { RBXScriptConnection } }
	self._loadingPlayers = {} :: { [Player]: boolean }
	self._roles = {} :: { [Player]: Role }
	self._kaijuOptOut = {} :: { [Player]: boolean }
	self._shuffleBag = ShuffleBag.new()
	self._kaijuPlayer = nil :: Player?
	self._roundActive = false
	self._activeCityCount = 1
	self._stopped = false

	return self
end

local function ensureCollisionGroup(name: string)
	if not PhysicsService:IsCollisionGroupRegistered(name) then
		PhysicsService:RegisterCollisionGroup(name)
	end
end

function KaijuService:_configureCollisionGroups()
	local groups = PlayerRole.CollisionGroup
	ensureCollisionGroup(groups.Kaiju)
	ensureCollisionGroup(groups.Human)
	ensureCollisionGroup(groups.KaijuContact)
	ensureCollisionGroup(groups.KaijuDamageQuery)
	ensureCollisionGroup(groups.HumanWeaponQuery)
	ensureCollisionGroup(groups.HumanScaleGeometry)
	ensureCollisionGroup("ModularChunk")

	PhysicsService:CollisionGroupSetCollidable(groups.Kaiju, groups.Human, false)
	PhysicsService:CollisionGroupSetCollidable(groups.Kaiju, groups.Kaiju, false)
	PhysicsService:CollisionGroupSetCollidable(groups.Human, groups.Human, false)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuContact, groups.Human, true)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuContact, groups.Kaiju, false)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuContact, groups.KaijuContact, false)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuContact, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(
		groups.KaijuContact,
		groups.HumanScaleGeometry,
		false
	)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuDamageQuery, groups.Human, true)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuDamageQuery, groups.Kaiju, false)
	PhysicsService:CollisionGroupSetCollidable(groups.KaijuDamageQuery, "Default", false)
	PhysicsService:CollisionGroupSetCollidable(groups.HumanWeaponQuery, groups.Kaiju, true)
	PhysicsService:CollisionGroupSetCollidable(groups.HumanWeaponQuery, groups.Human, true)
	PhysicsService:CollisionGroupSetCollidable(groups.HumanWeaponQuery, "Default", true)
	PhysicsService:CollisionGroupSetCollidable(
		groups.HumanWeaponQuery,
		DestructibleContract.DamageHitboxCollisionGroup,
		true
	)
	PhysicsService:CollisionGroupSetCollidable(groups.HumanWeaponQuery, "ModularChunk", true)
	PhysicsService:CollisionGroupSetCollidable(groups.Kaiju, "ModularChunk", true)
	PhysicsService:CollisionGroupSetCollidable(groups.Human, "ModularChunk", true)
	PhysicsService:CollisionGroupSetCollidable(groups.Kaiju, groups.HumanScaleGeometry, false)
	PhysicsService:CollisionGroupSetCollidable(groups.Human, groups.HumanScaleGeometry, true)

	for _, tagged in CollectionService:GetTagged(PlayerRole.HumanScaleGeometryTag) do
		if tagged:IsA("BasePart") then
			tagged.CollisionGroup = groups.HumanScaleGeometry
		end
	end
end

function KaijuService:_cleanupCharacterConnections(character: Model)
	local connections = self._characterConnections[character]
	if not connections then
		return
	end
	for _, connection in connections do
		connection:Disconnect()
	end
	self._characterConnections[character] = nil
end

function KaijuService:_assignCharacterCollisionGroup(character: Model, role: Role)
	self:_cleanupCharacterConnections(character)
	local collisionGroup = if role == PlayerRole.Kaiju
		then PlayerRole.CollisionGroup.Kaiju
		else PlayerRole.CollisionGroup.Human

	local function assign(instance: Instance)
		if instance:IsA("BasePart") then
			instance.CollisionGroup = collisionGroup
		end
	end
	for _, descendant in character:GetDescendants() do
		assign(descendant)
	end

	local connections = {} :: { RBXScriptConnection }
	table.insert(connections, character.DescendantAdded:Connect(assign))
	table.insert(
		connections,
		character.Destroying:Once(function()
			self:_cleanupCharacterConnections(character)
		end)
	)
	self._characterConnections[character] = connections
end

function KaijuService:_setRole(player: Player, role: Role)
	self._roles[player] = role
	player:SetAttribute(PlayerRole.Attribute, role)
	if role == PlayerRole.Kaiju then
		self._kaijuPlayer = player
	elseif self._kaijuPlayer == player then
		self._kaijuPlayer = nil
	end
end

function KaijuService:SetKaijuOptOut(player: Player, optOut: boolean)
	self._kaijuOptOut[player] = optOut
	player:SetAttribute("KaijuOptOut", optOut)
end

function KaijuService:AssignRolesForRound(
	activeCityCount: number
): (Player?, { Player }, { Player }, { string })
	self._activeCityCount = math.max(1, activeCityCount)
	local players = Players:GetPlayers()
	local candidates = {} :: { ShuffleBag.Candidate }
	local diceCandidates = {} :: { string }
	for _, player in players do
		table.insert(candidates, {
			id = player.UserId,
			optOut = self._kaijuOptOut[player] == true,
		})
		table.insert(diceCandidates, player.DisplayName)
	end

	local pickedUserId = self._shuffleBag:Draw(candidates)
	local kaijuPlayer: Player? = nil
	local defenders = {} :: { Player }
	local spectators = {} :: { Player }

	for _, player in players do
		if pickedUserId and player.UserId == pickedUserId and not kaijuPlayer then
			kaijuPlayer = player
			self:_setRole(player, PlayerRole.Kaiju)
		elseif #defenders < Config.Round.MaxDefenders then
			table.insert(defenders, player)
			self:_setRole(player, PlayerRole.Human)
		else
			table.insert(spectators, player)
			self:_setRole(player, PlayerRole.Spectator)
		end
	end

	return kaijuPlayer, defenders, spectators, diceCandidates
end

function KaijuService:SetActiveCityCount(count: number)
	self._activeCityCount = math.max(1, count)
end

function KaijuService:SetRoundActive(active: boolean)
	self._roundActive = active
	for _, player in Players:GetPlayers() do
		if not active then
			self:_setRole(player, PlayerRole.Spectator)
		end
		self:_loadCharacter(player)
	end
end

function KaijuService:HealKaiju(fraction: number, bonusMaxHealth: number?)
	local kaijuPlayer = self._kaijuPlayer
	if not kaijuPlayer or not self._roundActive then
		return
	end
	local character = kaijuPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid and humanoid.Health > 0 then
		if bonusMaxHealth and bonusMaxHealth > 0 then
			humanoid.MaxHealth += bonusMaxHealth
		end
		local amount = humanoid.MaxHealth * math.clamp(fraction, 0, 1)
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + amount)
	end
end

function KaijuService:SetKaijuSpeedMultiplier(multiplier: number)
	local kaijuPlayer = self._kaijuPlayer
	if not kaijuPlayer or not self._roundActive then
		return
	end
	local character = kaijuPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid then
		humanoid.WalkSpeed = Config.StarterKaiju.WalkSpeed * math.clamp(multiplier, 0.5, 2)
	end
end

function KaijuService:GetKaijuHealth(): (number?, number?)
	local kaijuPlayer = self._kaijuPlayer
	local character = kaijuPlayer and kaijuPlayer.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil
	if humanoid then
		return humanoid.Health, humanoid.MaxHealth
	end
	return nil, nil
end

function KaijuService:GetKaijuPlayer(): Player?
	return self._kaijuPlayer
end

function KaijuService:_assignInitialRole(player: Player): Role
	if not self._roundActive then
		self:_setRole(player, PlayerRole.Spectator)
		return PlayerRole.Spectator
	end
	if not Config.MixedScale.Enabled then
		self:_setRole(player, PlayerRole.Kaiju)
		return PlayerRole.Kaiju
	end
	-- Mid-round joiners spawn safely in the Command Overlook until the next
	-- shuffle-bag roll so they never disrupt an active city assignment.
	self:_setRole(player, PlayerRole.Spectator)
	return PlayerRole.Spectator
end

function KaijuService:_promoteHumanIfNeeded()
	-- Active-round Kaiju disconnects end the round cleanly via RoundService
	-- rather than pulling a human defender out of their city.
end

function KaijuService:_configureCharacter(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	local rootPart = character:WaitForChild("HumanoidRootPart", 10)
	if
		not humanoid
		or not humanoid:IsA("Humanoid")
		or not rootPart
		or not rootPart:IsA("BasePart")
	then
		warn(`[KaijuService] Character for {player.Name} is incomplete`)
		return
	end

	local role = self._roles[player] or self:_assignInitialRole(player)
	character:SetAttribute(PlayerRole.Attribute, role)
	self:_assignCharacterCollisionGroup(character, role)
	local passiveHealthScript = character:FindFirstChild("Health")
	if passiveHealthScript and passiveHealthScript:IsA("BaseScript") then
		passiveHealthScript.Enabled = false
	end

	if role == PlayerRole.Kaiju and self._roundActive then
		character:ScaleTo(Config.StarterKaiju.PrototypeScale)
		character:SetAttribute("KaijuId", Config.StarterKaiju.Id)
		createBrontideShell(character)
		createKaijuContactHull(character, rootPart)
		if not placeCharacterAtSpawn(character, rootPart, "KaijuSpawn") then
			return
		end
		local scaledMaxHealth = Config.Round.KaijuHealthBase
			+ math.max(0, self._activeCityCount - 1) * Config.Round.KaijuHealthPerExtraCity
		humanoid.MaxHealth = scaledMaxHealth
		humanoid.WalkSpeed = Config.StarterKaiju.WalkSpeed
		humanoid.CameraOffset = Vector3.new(0, Config.StarterKaiju.CameraFocusHeight, 0)
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Subject
		humanoid.NameDisplayDistance = 0
		humanoid.HealthDisplayDistance = Config.Combat.HumanFireRange
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
		player.CameraMinZoomDistance = Config.StarterKaiju.CameraMinZoom
		player.CameraMaxZoomDistance = Config.StarterKaiju.CameraMaxZoom
	elseif role == PlayerRole.Human and self._roundActive then
		character:SetAttribute("KaijuId", nil)
		-- Each commander deploys inside the city they were assigned.
		local cityId = player:GetAttribute("AssignedCityId")
		local world = workspace:FindFirstChild(Config.Prototype.WorldName)
		local citySpawn = `HumanSpawn_{cityId}`
		if
			not placeCharacterAtSpawn(
				character,
				rootPart,
				if world and world:FindFirstChild(citySpawn) then citySpawn else "HumanSpawn"
			)
		then
			return
		end
		humanoid.MaxHealth = Config.Human.MaxHealth
		humanoid.WalkSpeed = Config.Human.WalkSpeed
		humanoid.CameraOffset = Vector3.new(0, Config.Human.CameraFocusHeight, 0)
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
		humanoid.NameDisplayDistance = 80
		humanoid.HealthDisplayDistance = 100
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.DisplayWhenDamaged
		player.CameraMinZoomDistance = Config.Human.CameraMinZoom
		player.CameraMaxZoomDistance = Config.Human.CameraMaxZoom
		local ff = Instance.new("ForceField")
		ff.Name = "SpawnProtection"
		ff.Parent = character
		task.delay(Config.Round.SpawnProtectionSeconds, function()
			if ff.Parent then
				ff:Destroy()
			end
		end)
	else
		-- Spectator / Command Overlook staging avatar.
		character:SetAttribute("KaijuId", nil)
		local lobbySpawn = if self._getLobbySpawn then self._getLobbySpawn() else nil
		if lobbySpawn then
			local targetPos = lobbySpawn.Position + Vector3.new(0, 4, 0)
			rootPart.CFrame = CFrame.lookAt(targetPos, targetPos + lobbySpawn.CFrame.LookVector)
			rootPart.AssemblyLinearVelocity = Vector3.zero
			rootPart.AssemblyAngularVelocity = Vector3.zero
		else
			placeCharacterAtSpawn(character, rootPart, "HumanSpawn")
		end
		humanoid.MaxHealth = Config.Human.MaxHealth
		humanoid.WalkSpeed = Config.Human.WalkSpeed
		humanoid.CameraOffset = Vector3.new(0, Config.Human.CameraFocusHeight, 0)
		player.CameraMinZoomDistance = Config.Human.CameraMinZoom
		player.CameraMaxZoomDistance = Config.Human.CameraMaxZoom
	end
	humanoid.Health = humanoid.MaxHealth
	holdUntilStreamed(player, character, rootPart)

	local charConns = self._characterConnections[character]
	if not charConns then
		charConns = {}
		self._characterConnections[character] = charConns
	end
	table.insert(
		charConns,
		humanoid.Died:Once(function()
			if self._roles[player] == PlayerRole.Kaiju and self._roundActive then
				if self._onKaijuDefeated then
					self._onKaijuDefeated()
				end
				return
			end
			local delaySeconds = if self._roundActive
				then Config.Round.DefenderRespawnSeconds
				else 2
			task.delay(delaySeconds, function()
				if not self._stopped and player.Parent == Players then
					self:_loadCharacter(player)
				end
			end)
		end)
	)

	self._onControlGranted(player)
end

function KaijuService:_loadCharacter(player: Player)
	if self._stopped or player.Parent ~= Players or self._loadingPlayers[player] then
		return
	end

	self._loadingPlayers[player] = true
	local succeeded, message = pcall(function()
		player:LoadCharacterAsync()
	end)
	self._loadingPlayers[player] = nil

	if not succeeded and not self._stopped and player.Parent == Players then
		warn(`[KaijuService] Failed to load {player.Name}: {message}`)
	end
end

function KaijuService:_watchPlayer(player: Player)
	self:_assignInitialRole(player)
	local pConns = {} :: { RBXScriptConnection }
	self._playerConnections[player] = pConns
	table.insert(
		pConns,
		player.CharacterAppearanceLoaded:Connect(function(character)
			if self._roles[player] == PlayerRole.Kaiju then
				hideAvatarAppearance(character)
			end
		end)
	)
	table.insert(
		pConns,
		player.CharacterRemoving:Connect(function(character)
			self:_cleanupCharacterConnections(character)
		end)
	)

	table.insert(
		pConns,
		player.CharacterAdded:Connect(function(character)
			task.defer(function()
				self:_configureCharacter(player, character)
			end)
		end)
	)

	if player.Character then
		task.defer(function()
			self:_configureCharacter(player, player.Character :: Model)
		end)
	else
		task.defer(function()
			self:_loadCharacter(player)
		end)
	end
end

function KaijuService:Start()
	self._stopped = false
	self:_configureCollisionGroups()
	table.insert(
		self._connections,
		Players.PlayerAdded:Connect(function(player)
			self:_watchPlayer(player)
		end)
	)
	table.insert(
		self._connections,
		Players.PlayerRemoving:Connect(function(player)
			local previousRole = self._roles[player]
			local pConns = self._playerConnections[player]
			if pConns then
				for _, conn in pConns do
					conn:Disconnect()
				end
				self._playerConnections[player] = nil
			end
			if player.Character then
				self:_cleanupCharacterConnections(player.Character)
			end
			self._loadingPlayers[player] = nil
			self._roles[player] = nil
			self._kaijuOptOut[player] = nil
			self._shuffleBag:Remove(player.UserId)
			if self._kaijuPlayer == player then
				self._kaijuPlayer = nil
				if self._roundActive and self._onKaijuDisconnected then
					self._onKaijuDisconnected()
				end
			elseif previousRole == PlayerRole.Human and self._roundActive then
				if self._onDefenderRemoved then
					self._onDefenderRemoved(player)
				end
			end
		end)
	)

	for _, player in Players:GetPlayers() do
		self:_watchPlayer(player)
	end
end

function KaijuService:Stop()
	self._stopped = true
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for _, pConns in self._playerConnections do
		for _, conn in pConns do
			conn:Disconnect()
		end
	end
	table.clear(self._playerConnections)
	for character in self._characterConnections do
		self:_cleanupCharacterConnections(character)
	end
	table.clear(self._loadingPlayers)
	table.clear(self._roles)
	table.clear(self._kaijuOptOut)
	self._kaijuPlayer = nil
	self._roundActive = false
end

return KaijuService
