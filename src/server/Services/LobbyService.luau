--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.Shared.Config)
local Types = require(ReplicatedStorage.Shared.Types)

type RoundSnapshot = Types.RoundSnapshot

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

function LobbyService.new()
	local self = setmetatable({}, LobbyService)
	self._folder = nil :: Folder?
	self._spawnPart = nil :: BasePart?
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

	local center = Config.Lobby.OverlookPosition
	local size = Config.Lobby.OverlookSize
	local deckCFrame = CFrame.new(center)

	-- Main elevated staging deck overlooking the city northwards (-Z).
	createPart(
		folder,
		"DeckFloor",
		size,
		deckCFrame,
		Color3.fromRGB(36, 44, 58),
		Enum.Material.Concrete
	)
	createPart(
		folder,
		"DeckTrim",
		Vector3.new(size.X + 2, 1.2, size.Z + 2),
		deckCFrame * CFrame.new(0, -1.6, 0),
		Color3.fromRGB(53, 225, 211),
		Enum.Material.Neon,
		0.35,
		false
	)

	-- Clear low-profile safety glass rails so players can see the live city below.
	local railHeight = 7
	local railY = size.Y * 0.5 + railHeight * 0.5
	local halfX = size.X * 0.5 - 0.5
	local halfZ = size.Z * 0.5 - 0.5
	createPart(
		folder,
		"RailNorth",
		Vector3.new(size.X, railHeight, 1),
		deckCFrame * CFrame.new(0, railY, -halfZ),
		Color3.fromRGB(165, 220, 240),
		Enum.Material.Glass,
		0.72
	)
	createPart(
		folder,
		"RailSouth",
		Vector3.new(size.X, railHeight, 1),
		deckCFrame * CFrame.new(0, railY, halfZ),
		Color3.fromRGB(165, 220, 240),
		Enum.Material.Glass,
		0.72
	)
	createPart(
		folder,
		"RailWest",
		Vector3.new(1, railHeight, size.Z),
		deckCFrame * CFrame.new(-halfX, railY, 0),
		Color3.fromRGB(165, 220, 240),
		Enum.Material.Glass,
		0.72
	)
	createPart(
		folder,
		"RailEast",
		Vector3.new(1, railHeight, size.Z),
		deckCFrame * CFrame.new(halfX, railY, 0),
		Color3.fromRGB(165, 220, 240),
		Enum.Material.Glass,
		0.72
	)

	-- Dedicated spawn pad facing the live city.
	local spawnPart = createPart(
		folder,
		"LobbySpawn",
		Vector3.new(18, 0.5, 18),
		CFrame.lookAt(
			center + Vector3.new(0, size.Y * 0.5 + 0.25, 14),
			center + Vector3.new(0, size.Y * 0.5 + 0.25, -40)
		),
		Color3.fromRGB(48, 128, 198),
		Enum.Material.SmoothPlastic,
		0.15,
		false
	)
	self._spawnPart = spawnPart

	-- Live battle status board along the east edge facing inward.
	local board = createPart(
		folder,
		"StatusBoard",
		Vector3.new(28, 14, 1.2),
		CFrame.lookAt(
			center + Vector3.new(30, size.Y * 0.5 + 8, 22),
			center + Vector3.new(12, size.Y * 0.5 + 8, 0)
		),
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
	metaLabel.Text = "Fair dice-roll rotation • Zero pay-to-win"
	metaLabel.Parent = gui
	self._boardMetaLabel = metaLabel

	-- Original Brontide showcase pedestal along the west edge.
	local pedestalPos = center + Vector3.new(-32, size.Y * 0.5 + 1.5, 16)
	createPart(
		folder,
		"BrontidePedestal",
		Vector3.new(16, 3, 16),
		CFrame.new(pedestalPos),
		Color3.fromRGB(28, 36, 48),
		Enum.Material.Slate
	)
	local statueModel = Instance.new("Model")
	statueModel.Name = "BrontideShowcase"
	statueModel.Parent = folder
	local base = pedestalPos + Vector3.new(0, 7, 0)
	createPart(
		statueModel,
		"Body",
		Vector3.new(7, 8, 5),
		CFrame.new(base),
		Color3.fromRGB(31, 48, 55),
		Enum.Material.Slate
	)
	createPart(
		statueModel,
		"Crown",
		Vector3.new(3.2, 3.6, 2.2),
		CFrame.new(base + Vector3.new(0, 6.2, -0.5)),
		Color3.fromRGB(53, 225, 211),
		Enum.Material.Neon,
		0.05,
		false
	)
	createPart(
		statueModel,
		"CoreSeam",
		Vector3.new(1.2, 5.2, 0.8),
		CFrame.new(base + Vector3.new(0, 0.2, -2.5)),
		Color3.fromRGB(53, 225, 211),
		Enum.Material.Neon,
		0.05,
		false
	)

	-- Three non-destructive practice targets along the back edge.
	for index = -1, 1 do
		createPart(
			folder,
			`PracticeTarget{index + 2}`,
			Vector3.new(5, 6, 1.2),
			CFrame.new(center + Vector3.new(index * 10, size.Y * 0.5 + 5, -24)),
			Color3.fromRGB(255, 168, 54),
			Enum.Material.SmoothPlastic
		)
	end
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
			`Players: {playerCount}/{Config.Round.MaxPlayers} • Next round starts automatically`
	elseif snapshot.phase == "Countdown" then
		local kaijuName = snapshot.kaijuName or "Rolling..."
		self._boardStatusLabel.Text = `DICE ROLL: {string.upper(kaijuName)} IS KAIJU`
		self._boardMetaLabel.Text = `Round #{snapshot.roundNumber or 1} • Deploying shortly`
	elseif snapshot.phase == "Active" then
		local stageLabel = snapshot.stage or "Mobilization"
		local kaijuHp = if snapshot.kaijuHealth and snapshot.kaijuMaxHealth
			then `{math.ceil(snapshot.kaijuHealth)}/{math.ceil(snapshot.kaijuMaxHealth)} HP`
			else "Active"
		self._boardStatusLabel.Text =
			`{string.upper(stageLabel)} • CORES {aliveCores}/{totalCores}`
		self._boardMetaLabel.Text =
			`Kaiju: {snapshot.kaijuName or "Brontide"} ({kaijuHp}) • Players: {playerCount}`
	else
		local winner = snapshot.winnerTeam or "None"
		self._boardStatusLabel.Text = if winner == "Kaiju"
			then "KAIJU VICTORY"
			elseif winner == "Defenders" then "DEFENDERS VICTORY"
			else "ROUND COMPLETE"
		self._boardMetaLabel.Text = snapshot.winReason or "Preparing next dice roll..."
	end
end

function LobbyService:Stop()
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
	self._spawnPart = nil
	self._boardStatusLabel = nil
	self._boardMetaLabel = nil
end

return LobbyService
