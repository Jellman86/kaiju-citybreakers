--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local KaijuRoster = require(ReplicatedStorage.Shared.KaijuRoster)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RolePads = require(ReplicatedStorage.Shared.RolePads)
local Types = require(ReplicatedStorage.Shared.Types)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local OverlookPads = require(script.Parent.Parent.World.OverlookPads)

type RoundSnapshot = Types.RoundSnapshot

-- How far below the deck somebody has to be before they are lifted back up.
local FALLEN_STUDS = 16
local FALL_CHECK_SECONDS = 1
local PAD_CHECK_SECONDS = 0.15

local LobbyService = {}
LobbyService.__index = LobbyService

local function createPart(
	parent: Instance,
	name: string,
	size: Vector3,
	cframe: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?,
	canCollide: boolean?
): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.Color = color
	part.Material = material
	part.Transparency = transparency or 0
	part.Anchored = true
	part.CanCollide = if canCollide == nil then true else canCollide
	part.CanTouch = false
	part.CanQuery = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Parent = parent
	return part
end

-- `onChoose` hears which pad somebody has just walked onto.
-- `onChoose` answers false to be asked again while they stand there.
function LobbyService.new(onChoose: (player: Player, pad: RolePads.Pad) -> boolean)
	local self = setmetatable({}, LobbyService)
	self._onChoose = onChoose
	self._pads = {} :: { [string]: Vector3 }
	self._standingOn = {} :: { [Player]: string }
	self._folder = nil :: Folder?
	self._running = false
	self._spawnPart = nil :: BasePart?
	self._plinths = {} :: { CFrame }
	self._boardStatusLabel = nil :: TextLabel?
	self._boardMetaLabel = nil :: TextLabel?
	return self
end

function LobbyService:GetSpawnPart(): BasePart?
	return self._spawnPart
end

function LobbyService:Start()
	local existing = workspace:FindFirstChild("CommandOverlook")
	if existing then
		existing:Destroy()
	end

	local folder = Instance.new("Folder")
	folder.Name = "CommandOverlook"
	folder.Parent = workspace
	self._folder = folder
	self._running = true
	task.spawn(function()
		while self._running do
			self:_returnTheFallen()
			task.wait(FALL_CHECK_SECONDS)
		end
	end)
	task.spawn(function()
		while self._running do
			self:_watchPads()
			task.wait(PAD_CHECK_SECONDS)
		end
	end)

	local center = Config.Lobby.OverlookPosition
	local size = Config.Lobby.OverlookSize
	local deckCFrame = CFrame.new(center)

	local top = size.Y * 0.5
	local halfX, halfZ = size.X * 0.5, size.Z * 0.5
	local STEEL = Color3.fromRGB(104, 114, 128)
	local DARK = Color3.fromRGB(58, 66, 80)
	local CYAN = Color3.fromRGB(38, 168, 160)
	local AMBER = Color3.fromRGB(236, 170, 48)
	local function place(
		name: string,
		partSize: Vector3,
		offset: CFrame,
		color: Color3,
		material: Enum.Material,
		transparency: number?,
		collide: boolean?
	): Part
		return createPart(
			folder,
			name,
			partSize,
			deckCFrame * offset,
			color,
			material,
			transparency,
			collide
		)
	end
	local function disc(
		name: string,
		diameter: number,
		height: number,
		position: Vector3,
		color: Color3,
		material: Enum.Material
	): Part
		local part = place(
			name,
			Vector3.new(height, diameter, diameter),
			CFrame.new(position) * CFrame.Angles(0, 0, math.rad(90)),
			color,
			material,
			0,
			false
		)
		part.Shape = Enum.PartType.Cylinder
		return part
	end

	-- The command carrier: a flight deck held over the crater by four rotors.
	local floor = place("DeckFloor", size, CFrame.identity, STEEL, Enum.Material.DiamondPlate)
	floor.CastShadow = true
	place(
		"HullUpper",
		Vector3.new(size.X - 8, 7, size.Z - 8),
		CFrame.new(0, -5.5, 0),
		DARK,
		Enum.Material.Metal,
		0,
		false
	)
	place(
		"HullLower",
		Vector3.new(size.X * 0.66, 8, size.Z * 0.6),
		CFrame.new(0, -12.5, 0),
		Color3.fromRGB(44, 50, 62),
		Enum.Material.Metal,
		0,
		false
	)
	place(
		"HullKeel",
		Vector3.new(size.X * 0.36, 5, size.Z * 0.3),
		CFrame.new(0, -18.5, 0),
		CYAN,
		Enum.Material.Neon,
		0,
		false
	)
	for _, side in { -1, 1 } do
		for _, finish in { -1, 1 } do
			local corner = Vector3.new(side * (halfX + 13), -5, finish * (halfZ - 12))
			place(
				"RotorArm",
				Vector3.new(18, 3.4, 7),
				CFrame.new(side * (halfX + 3), -5, finish * (halfZ - 12)),
				DARK,
				Enum.Material.Metal,
				0,
				false
			)
			disc("RotorDuct", 25, 6, corner, STEEL, Enum.Material.Metal)
			disc(
				"RotorWell",
				20,
				6.3,
				corner,
				Color3.fromRGB(24, 28, 36),
				Enum.Material.SmoothPlastic
			)
			disc("RotorGlow", 15, 6.6, corner, CYAN, Enum.Material.Neon)
			disc("RotorHub", 6, 7.6, corner, AMBER, Enum.Material.Metal)
		end
	end

	-- Painted deck markings.
	for index = -5, 5 do
		place(
			"CentreLine",
			Vector3.new(5.5, 0.12, 0.7),
			CFrame.new(index * 9, top + 0.06, 2),
			Color3.fromRGB(226, 230, 234),
			Enum.Material.SmoothPlastic,
			0,
			false
		)
	end
	for _, side in { -1, 1 } do
		place(
			"SafetyLine",
			Vector3.new(size.X - 8, 0.12, 0.9),
			CFrame.new(0, top + 0.06, side * (halfZ - 4)),
			AMBER,
			Enum.Material.SmoothPlastic,
			0,
			false
		)
	end

	-- Waist-high rails: solid to walk into, open to look through.
	for _, rail in
		{
			{ Vector3.new(size.X, 8, 1), Vector3.new(0, 0, -halfZ + 0.5) },
			{ Vector3.new(size.X, 8, 1), Vector3.new(0, 0, halfZ - 0.5) },
			{ Vector3.new(1, 8, size.Z), Vector3.new(-halfX + 0.5, 0, 0) },
			{ Vector3.new(1, 8, size.Z), Vector3.new(halfX - 0.5, 0, 0) },
		}
	do
		local railSize, offset = rail[1], rail[2]
		place(
			"RailBarrier",
			railSize,
			CFrame.new(offset + Vector3.new(0, top + 4, 0)),
			STEEL,
			Enum.Material.SmoothPlastic,
			1
		)
		local long = math.max(railSize.X, railSize.Z)
		local alongX = railSize.X > railSize.Z
		for _, height in { 1.9, 3.5 } do
			place(
				"RailBar",
				if alongX then Vector3.new(long, 0.28, 0.28) else Vector3.new(0.28, 0.28, long),
				CFrame.new(offset + Vector3.new(0, top + height, 0)),
				Color3.fromRGB(196, 204, 214),
				Enum.Material.Metal,
				0,
				false
			)
		end
		local posts = math.floor(long / 9)
		for index = 0, posts do
			local along = -long / 2 + index * long / posts
			place(
				"RailPost",
				Vector3.new(0.5, 3.7, 0.5),
				CFrame.new(
					offset
						+ Vector3.new(
							if alongX then along else 0,
							top + 1.85,
							if alongX then 0 else along
						)
				),
				DARK,
				Enum.Material.Metal,
				0,
				false
			)
		end
	end

	-- Bridge tower with glazing and a mast.
	local bridge = Vector3.new(halfX - 12, top, halfZ - 13)
	place(
		"BridgeBase",
		Vector3.new(18, 13, 20),
		CFrame.new(bridge + Vector3.new(0, 6.5, 0)),
		Color3.fromRGB(122, 132, 146),
		Enum.Material.Metal
	).CastShadow =
		true
	place(
		"BridgeGlass",
		Vector3.new(18.6, 4, 20.6),
		CFrame.new(bridge + Vector3.new(0, 10, 0)),
		Color3.fromRGB(52, 92, 118),
		Enum.Material.Glass,
		0.05,
		false
	)
	place(
		"BridgeRoof",
		Vector3.new(21, 1.4, 23),
		CFrame.new(bridge + Vector3.new(0, 13.7, 0)),
		DARK,
		Enum.Material.Metal,
		0,
		false
	)
	place(
		"Mast",
		Vector3.new(0.9, 20, 0.9),
		CFrame.new(bridge + Vector3.new(3, 24, 0)),
		STEEL,
		Enum.Material.Metal,
		0,
		false
	)
	place(
		"MastLight",
		Vector3.new(1.6, 1.6, 1.6),
		CFrame.new(bridge + Vector3.new(3, 34, 0)),
		Color3.fromRGB(214, 48, 44),
		Enum.Material.Neon,
		0,
		false
	)
	disc(
		"Radar",
		8,
		0.8,
		bridge + Vector3.new(-5, 16.2, 0),
		Color3.fromRGB(196, 204, 214),
		Enum.Material.Metal
	)

	-- Briefing table: a glowing model of the island and its four cities.
	local tableAt = Vector3.new(0, top, -25)
	disc("BriefingBase", 17, 3, tableAt + Vector3.new(0, 1.5, 0), DARK, Enum.Material.Metal)
	disc(
		"BriefingSea",
		18.5,
		0.5,
		tableAt + Vector3.new(0, 3.2, 0),
		Color3.fromRGB(16, 74, 104),
		Enum.Material.Glass
	)
	local tableScale = 17 / (WorldPlan.HalfExtent * 2)
	local cells = 22
	local cell = WorldPlan.HalfExtent * 2 / cells
	for column = 0, cells - 1 do
		for row = 0, cells - 1 do
			local x = -WorldPlan.HalfExtent + (column + 0.5) * cell
			local z = -WorldPlan.HalfExtent + (row + 0.5) * cell
			local height = WorldPlan.BaseHeight(x, z)
			if height > 1 then
				local tall = 0.25 + height * tableScale * 2.6
				place(
					"BriefingLand",
					Vector3.new(cell * tableScale, tall, cell * tableScale),
					CFrame.new(
						tableAt + Vector3.new(x * tableScale, 3.45 + tall / 2, z * tableScale)
					),
					Color3.fromRGB(44, 92, 88)
						:Lerp(Color3.fromRGB(168, 206, 206), math.clamp(height / 190, 0, 1)),
					Enum.Material.SmoothPlastic,
					0,
					false
				)
			end
		end
	end
	for _, city in WorldPlan.Get().cities do
		place(
			"BriefingCity",
			Vector3.new(0.5, 1.9, 0.5),
			CFrame.new(
				tableAt + Vector3.new(city.center.X * tableScale, 4.9, city.center.Z * tableScale)
			),
			AMBER,
			Enum.Material.Neon,
			0,
			false
		)
	end

	self._pads = OverlookPads.Build(folder, deckCFrame * CFrame.new(0, top, 0))

	-- Stores lashed to the deck.
	for index, crate in
		{
			{ Vector3.new(-halfX + 9, 2.5, halfZ - 9), 5 },
			{ Vector3.new(-halfX + 15, 2, halfZ - 8), 4 },
			{ Vector3.new(-halfX + 9.5, 6.6, halfZ - 9.4), 3.2 },
			{ Vector3.new(halfX - 9, 2.2, -halfZ + 9), 4.4 },
		} :: { { any } }
	do
		local edge: number = crate[2]
		place(
			"Crate",
			Vector3.new(edge, edge, edge),
			CFrame.new((crate[1] :: Vector3) + Vector3.new(0, top, 0))
				* CFrame.Angles(0, index * 0.6, 0),
			if index % 2 == 0 then Color3.fromRGB(94, 110, 74) else Color3.fromRGB(150, 116, 62),
			Enum.Material.WoodPlanks
		)
	end

	-- Arrivals land facing the briefing table and the northern city.
	disc(
		"ArrivalRing",
		19,
		0.14,
		Vector3.new(0, top + 0.07, 16),
		Color3.fromRGB(226, 230, 234),
		Enum.Material.SmoothPlastic
	)
	disc("ArrivalPad", 17.4, 0.18, Vector3.new(0, top + 0.09, 16), DARK, Enum.Material.Concrete)
	local spawnPart = createPart(
		folder,
		"LobbySpawn",
		Vector3.new(16, 0.5, 16),
		CFrame.lookAt(
			center + Vector3.new(0, top + 0.25, 16),
			center + Vector3.new(0, top + 0.25, -40)
		),
		DARK,
		Enum.Material.SmoothPlastic,
		1,
		false
	)
	self._spawnPart = spawnPart

	-- Live battle board, on legs along the right-hand rail.
	local boardFrame =
		CFrame.lookAt(center + Vector3.new(47, top + 11, -2), center + Vector3.new(0, top + 9, 16))
	createPart(
		folder,
		"StatusFrame",
		Vector3.new(30, 16, 1),
		boardFrame * CFrame.new(0, 0, 0.5),
		DARK,
		Enum.Material.Metal
	)
	for _, side in { -1, 1 } do
		createPart(
			folder,
			"StatusLeg",
			Vector3.new(1.2, 8, 1.2),
			boardFrame * CFrame.new(side * 11, -9.5, 0.6),
			DARK,
			Enum.Material.Metal
		)
	end
	local board = createPart(
		folder,
		"StatusBoard",
		Vector3.new(28, 14, 0.6),
		boardFrame,
		Color3.fromRGB(16, 22, 34),
		Enum.Material.SmoothPlastic
	)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "LiveRoundStatus"
	gui.Face = Enum.NormalId.Front
	gui.CanvasSize = Vector2.new(700, 350)
	gui.Parent = board

	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, -24, 0, 74)
	title.Position = UDim2.fromOffset(12, 16)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 44
	title.TextColor3 = Color3.fromRGB(80, 232, 220)
	title.Text = "COMMAND OVERLOOK"
	title.Parent = gui

	local statusLabel = Instance.new("TextLabel")
	statusLabel.Size = UDim2.new(1, -32, 0, 110)
	statusLabel.Position = UDim2.fromOffset(16, 98)
	statusLabel.BackgroundTransparency = 1
	statusLabel.Font = Enum.Font.GothamBold
	statusLabel.TextSize = 36
	statusLabel.TextColor3 = Color3.fromRGB(241, 245, 249)
	statusLabel.TextWrapped = true
	statusLabel.Text = "WAITING FOR ROUND"
	statusLabel.Parent = gui
	self._boardStatusLabel = statusLabel

	local metaLabel = Instance.new("TextLabel")
	metaLabel.Size = UDim2.new(1, -32, 0, 110)
	metaLabel.Position = UDim2.fromOffset(16, 218)
	metaLabel.BackgroundTransparency = 1
	metaLabel.Font = Enum.Font.GothamMedium
	metaLabel.TextSize = 26
	metaLabel.TextColor3 = Color3.fromRGB(190, 206, 224)
	metaLabel.TextWrapped = true
	metaLabel.Text = "Fair dice roll • No pay-to-win"
	metaLabel.Parent = gui
	self._boardMetaLabel = metaLabel

	-- One plinth per kaiju, left and right of the view over the city so arrivals
	-- see both at once. The statues themselves arrive through SetStatue.
	table.clear(self._plinths)
	for index, kind in KaijuRoster.Order do
		local side = if index % 2 == 1 then -1 else 1
		local plinth = Vector3.new(side * 30, top, -23)
		local facing = CFrame.lookAt(
			center + plinth + Vector3.new(0, 3, 0),
			center + Vector3.new(0, top + 3, 14)
		)
		self._plinths[index] = facing
		disc("PlinthBase", 23, 1.6, plinth + Vector3.new(0, 0.8, 0), DARK, Enum.Material.Metal)
		disc(
			"PlinthGlow",
			20.6,
			0.3,
			plinth + Vector3.new(0, 1.7, 0),
			kind.accent,
			Enum.Material.Neon
		)
		disc("PlinthTop", 19.6, 1.4, plinth + Vector3.new(0, 2.3, 0), STEEL, Enum.Material.Slate)

		local plate = createPart(
			folder,
			"PlinthPlate",
			Vector3.new(11, 2.6, 0.4),
			facing * CFrame.new(0, -1.4, -12.4) * CFrame.Angles(math.rad(-24), 0, 0),
			DARK,
			Enum.Material.Metal,
			0,
			false
		)
		local plateGui = Instance.new("SurfaceGui")
		plateGui.Face = Enum.NormalId.Front
		plateGui.CanvasSize = Vector2.new(440, 104)
		plateGui.Parent = plate
		local plateText = Instance.new("TextLabel")
		plateText.Size = UDim2.fromScale(1, 1)
		plateText.BackgroundTransparency = 1
		plateText.Font = Enum.Font.GothamBlack
		plateText.TextSize = 44
		plateText.RichText = true
		plateText.TextColor3 = kind.accent
		plateText.Text =
			`{string.upper(kind.name)}\n<font size="26" color="#D8E2EE">{kind.title}</font>`
		plateText.Parent = plateGui
	end
end

-- The rail can be jumped from the stores. Anyone waiting who goes over it is put
-- back on deck, or they would be left standing in the middle of the battle.
function LobbyService:_returnTheFallen()
	local spawnPart = self._spawnPart
	if not spawnPart then
		return
	end
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		if
			character
			and root
			and root:IsA("BasePart")
			and character:GetAttribute(PlayerRole.Attribute) == PlayerRole.Spectator
			and PlayerRole.IsSpectator(player)
			and root.Position.Y < spawnPart.Position.Y - FALLEN_STUDS
		then
			root.AssemblyLinearVelocity = Vector3.zero
			root.CFrame = spawnPart.CFrame * CFrame.new(0, 5, 0)
		end
	end
end

-- Walking onto a pad is the choice. Standing still on one is not a new one, so the
-- choice can still be changed somewhere else.
function LobbyService:_watchPads()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
		local on: string? = nil
		if root and root:IsA("BasePart") then
			for id, middle in self._pads do
				if RolePads.IsOn(root.Position, middle) then
					on = id
					break
				end
			end
		end
		if on ~= self._standingOn[player] then
			local pad = if on then RolePads.Get(on) else nil
			if not pad or self._onChoose(player, pad) then
				self._standingOn[player] = on :: any
			end
		end
	end
	for player in self._standingOn do
		if player.Parent ~= Players then
			self._standingOn[player] = nil
		end
	end
end

-- Stands a finished model of a kaiju on its plinth.
function LobbyService:SetStatue(index: number, statue: Model?)
	local folder, plinth = self._folder, self._plinths[index]
	if not statue then
		return
	end
	if not folder or not plinth then
		statue:Destroy()
		return
	end
	statue:PivotTo(plinth)
	local lowest = math.huge
	for _, part in statue:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 0.95 then
			lowest = math.min(lowest, part.Position.Y - part.Size.Y / 2)
		end
	end
	if lowest < math.huge then
		statue:PivotTo(plinth + Vector3.new(0, plinth.Position.Y - lowest, 0))
	end
	statue.Parent = folder
end

function LobbyService:UpdateBoard(snapshot: RoundSnapshot)
	if not self._boardStatusLabel or not self._boardMetaLabel then
		return
	end
	local playerCount = #Players:GetPlayers()
	local aliveCores = 0
	local totalCores = 0
	if snapshot.coreSnapshots then
		totalCores = #snapshot.coreSnapshots
		for _, core in snapshot.coreSnapshots do
			if core.state ~= "Destroyed" then
				aliveCores += 1
			end
		end
	end

	if snapshot.phase == "Waiting" then
		self._boardStatusLabel.Text = "WAITING FOR PLAYERS"
		self._boardMetaLabel.Text =
			`Players: {playerCount}/{Config.Round.MaxPlayers} • Starting soon`
	elseif snapshot.phase == "Countdown" then
		local kaijuName = snapshot.kaijuName or "Rolling..."
		self._boardStatusLabel.Text = if string.find(kaijuName, "...", 1, true)
			then "DICE ROLL: ROLLING..."
			else `DICE ROLL: {string.upper(kaijuName)} IS KAIJU`
		self._boardMetaLabel.Text = `Round #{snapshot.roundNumber or 1} • Get ready`
	elseif snapshot.phase == "Active" then
		local stageLabel = if snapshot.stage == "Siege" then "FIGHT" else "PREPARE"
		local kaijuHp = if snapshot.kaijuHealth and snapshot.kaijuMaxHealth
			then `{math.ceil(snapshot.kaijuHealth)}/{math.ceil(snapshot.kaijuMaxHealth)} health`
			else "Active"
		self._boardStatusLabel.Text = `{stageLabel} • CORES {aliveCores}/{totalCores}`
		self._boardMetaLabel.Text = `Kaiju: {snapshot.kaijuName or KaijuRoster.Get(
			snapshot.kaijuKind
		).name} ({kaijuHp}) • Players: {playerCount}`
	else
		local winner = snapshot.winnerTeam or "None"
		self._boardStatusLabel.Text = if winner == "Kaiju"
			then "KAIJU WINS!"
			elseif winner == "Defenders" then "COMMANDERS WIN!"
			else "ROUND OVER"
		self._boardMetaLabel.Text = snapshot.winReason or "Next dice roll soon..."
	end
end

function LobbyService:Stop()
	self._running = false
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
	self._spawnPart = nil
	self._boardStatusLabel = nil
	self._boardMetaLabel = nil
end

return LobbyService
