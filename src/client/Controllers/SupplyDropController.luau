--!strict

-- Draws the supply crates the server has scheduled: the parachute, the beam that
-- marks one from across the city, and a HUD marker on the nearest of your own. The rocks
-- of a meteor shower (RoundTwist) come the same way, only faster, and are for anybody.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CombatVisuals = require(script.Parent.Parent.Effects.CombatVisuals)
local DustPool = require(script.Parent.Parent.Effects.DustPool)
local FirstRoundStage = require(script.Parent.Parent.FirstRoundStage)
local Look = require(script.Parent.Parent.Look)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local RoundTwist = require(ReplicatedStorage.Shared.RoundTwist)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local SupplyContract = require(ReplicatedStorage.Shared.SupplyContract)

local ATTRIBUTE = SupplyContract.Attribute
local STATE = SupplyContract.State
local rgb = Color3.fromRGB
local AMBER = rgb(255, 186, 72)
local CRATE_HEIGHT = 6.4
local BEAM_HEIGHT = 170
-- The marker steps aside once the crate itself is easy to see.
local MARKER_HIDE_DISTANCE = 45
-- A rock: how high it comes from, how far to the side, and from how far off it is worth
-- a marker.
local ROCK_HEIGHT = 620
local ROCK_ASIDE = Vector3.new(330, 0, 190)
local ROCK_SIZE = 18
local ROCK_MARKER_REACH = 900
local ROCK_DANGER_RADIUS = 34
local EMBER = rgb(255, 122, 46)

type Crate = {
	model: Model,
	base: BasePart,
	chute: { BasePart },
	beam: BasePart,
	position: Vector3,
	landsAt: number,
	landed: boolean,
	swing: number,
	isRock: boolean,
	-- What only shows while it falls.
	tail: { Instance },
}

local player = Players.LocalPlayer

local SupplyDropController = {}
SupplyDropController.__index = SupplyDropController

function SupplyDropController.new(roundController: any)
	return setmetatable({
		_roundController = roundController,
		_crates = {} :: { [Instance]: Crate },
		_connections = {} :: { RBXScriptConnection },
		_folder = nil :: Folder?,
	}, SupplyDropController)
end

local function block(
	parent: Instance,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material
): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Size = size
	part.CFrame = offset
	part.Color = color
	part.Material = material
	part.Parent = parent
	return part
end

local function buildCrate(parent: Instance): Crate
	local model = Instance.new("Model")
	model.Name = "SupplyCrate"
	local h = CRATE_HEIGHT
	local base = block(
		model,
		Vector3.new(8, h, 8),
		CFrame.new(0, h / 2, 0),
		rgb(72, 92, 84),
		Enum.Material.Metal
	)
	model.PrimaryPart = base
	for _, x in { -2.6, 2.6 } do
		block(
			model,
			Vector3.new(1.1, h + 0.5, 8.5),
			CFrame.new(x, h / 2, 0),
			rgb(236, 170, 48),
			Enum.Material.SmoothPlastic
		)
	end
	block(
		model,
		Vector3.new(8.7, 1, 8.7),
		CFrame.new(0, h * 0.5, 0),
		rgb(44, 54, 56),
		Enum.Material.Metal
	)
	block(model, Vector3.new(3, 0.4, 3), CFrame.new(0, h + 0.2, 0), AMBER, Enum.Material.Neon)
	local beam = block(
		model,
		Vector3.new(BEAM_HEIGHT, 2.6, 2.6),
		CFrame.new(0, h + BEAM_HEIGHT / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		AMBER,
		Enum.Material.Neon
	)
	beam.Shape = Enum.PartType.Cylinder
	beam.CastShadow = false
	beam.Transparency = 0.72

	local chute = {} :: { BasePart }
	-- Eight tilted panels in alternating colours open like an umbrella.
	for index = 1, 8 do
		local panel = block(
			model,
			Vector3.new(11.4, 0.5, 14),
			CFrame.new(0, 30, 0)
				* CFrame.Angles(0, index * math.pi / 4, 0)
				* CFrame.new(0, -2.6, 6.4)
				* CFrame.Angles(math.rad(24), 0, 0),
			if index % 2 == 0 then rgb(244, 240, 228) else rgb(236, 112, 44),
			Enum.Material.SmoothPlastic
		)
		table.insert(chute, panel)
	end
	for _, corner in
		{
			Vector3.new(1, 0, 1),
			Vector3.new(-1, 0, 1),
			Vector3.new(1, 0, -1),
			Vector3.new(-1, 0, -1),
		}
	do
		local from = corner * 3.6 + Vector3.new(0, h, 0)
		local to = corner * 8.4 + Vector3.new(0, 25, 0)
		local rope = block(
			model,
			Vector3.new(0.22, 0.22, (to - from).Magnitude),
			CFrame.lookAt((from + to) / 2, to),
			rgb(66, 62, 56),
			Enum.Material.Fabric
		)
		rope.CastShadow = false
		table.insert(chute, rope)
	end
	model.PrimaryPart.PivotOffset = CFrame.new(0, -h / 2, 0)
	model.Parent = parent
	return {
		model = model,
		base = base,
		chute = chute,
		beam = beam,
		position = Vector3.zero,
		landsAt = 0,
		landed = false,
		swing = 0,
		isRock = false,
		tail = {},
	}
end

-- A black lump with fire in its cracks, and a tail that can be seen from anywhere.
local function buildRock(parent: Instance): Crate
	local model = Instance.new("Model")
	model.Name = "StarRock"
	local base = block(
		model,
		Vector3.one * ROCK_SIZE,
		CFrame.new(0, ROCK_SIZE * 0.3, 0),
		rgb(44, 36, 40),
		Enum.Material.Slate
	)
	model.PrimaryPart = base
	for index = 1, 5 do
		local turn = CFrame.Angles(index * 1.7, index * 2.4, index * 0.9)
		local lump = block(
			model,
			Vector3.new(0.9, 0.7, 0.8) * ROCK_SIZE * (0.72 + index % 3 * 0.12),
			base.CFrame * turn * CFrame.new(0, ROCK_SIZE * 0.2, 0),
			if index % 2 == 0 then rgb(66, 52, 54) else rgb(38, 32, 38),
			Enum.Material.Slate
		)
		lump.CastShadow = false
		block(
			model,
			Vector3.new(ROCK_SIZE * 1.06, 1.1, 1.3),
			base.CFrame * CFrame.Angles(index * 0.8, index * 1.3, index * 0.5),
			if index % 2 == 0 then EMBER else rgb(255, 196, 70),
			Enum.Material.Neon
		).CastShadow =
			false
	end
	local beam = block(
		model,
		Vector3.new(BEAM_HEIGHT, 3.4, 3.4),
		CFrame.new(0, ROCK_SIZE * 0.6 + BEAM_HEIGHT / 2, 0) * CFrame.Angles(0, 0, math.pi / 2),
		EMBER,
		Enum.Material.Neon
	)
	beam.Shape = Enum.PartType.Cylinder
	beam.CastShadow = false
	beam.Transparency = 1

	local light = Instance.new("PointLight")
	light.Color = EMBER
	light.Range = 48
	light.Brightness = 3
	light.Parent = base
	local tail = {} :: { Instance }
	local top, bottom = Instance.new("Attachment"), Instance.new("Attachment")
	top.Position = Vector3.new(0, ROCK_SIZE * 0.55, 0)
	bottom.Position = Vector3.new(0, -ROCK_SIZE * 0.55, 0)
	top.Parent, bottom.Parent = base, base
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = top, bottom
	trail.FaceCamera = true
	trail.Lifetime = 1.3
	trail.LightEmission = 0.5
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new(rgb(255, 206, 92), rgb(255, 74, 30))
	trail.Transparency = NumberSequence.new(0, 1)
	trail.WidthScale = NumberSequence.new(1.3, 0.1)
	trail.Parent = base
	table.insert(tail, trail)
	-- The air burns in front of it, so that it can be seen against a bright sky.
	local fire = block(
		model,
		Vector3.one * ROCK_SIZE * 1.55,
		base.CFrame,
		rgb(255, 132, 40),
		Enum.Material.Neon
	)
	fire.Shape = Enum.PartType.Ball
	fire.CastShadow = false
	fire.Transparency = 0.45
	table.insert(tail, fire)
	-- Its foot is the ground it lies on.
	base.PivotOffset = CFrame.new(0, -ROCK_SIZE * 0.3, 0)
	model.Parent = parent
	return {
		model = model,
		base = base,
		chute = {},
		beam = beam,
		position = Vector3.zero,
		landsAt = 0,
		landed = false,
		swing = 0,
		isRock = true,
		tail = tail,
	}
end

local function dropChute(crate: Crate)
	for _, part in crate.chute do
		local fall = TweenService:Create(
			part,
			TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{
				CFrame = part.CFrame
					+ Vector3.new(9, -(part.Position.Y - crate.position.Y) * 0.8, 5),
				Transparency = 1,
			}
		)
		fall:Play()
		fall.Completed:Once(function()
			part:Destroy()
		end)
	end
	table.clear(crate.chute)
end

local function landingDust(position: Vector3)
	DustPool.Burst(CFrame.new(position + Vector3.new(0, 1, 0)), {
		count = 9,
		size = 9,
		speed = 16,
		lifetime = 1.6,
		color = rgb(176, 168, 156),
		area = Vector3.new(9, 1, 9),
		opacity = 0.55,
	})
end

-- "+60" floating up from where the crate stood, and higher up what else was in it.
local function floatWords(parent: Instance, position: Vector3, words: string, height: number)
	local anchor = block(
		parent,
		Vector3.one,
		CFrame.new(position + Vector3.new(0, height, 0)),
		AMBER,
		Enum.Material.SmoothPlastic
	)
	anchor.Transparency = 1
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(420, 44)
	gui.AlwaysOnTop = true
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.FontFace = Look.Face.Plate
	label.TextSize = 34
	label.TextColor3 = Look.Color.Yellow
	local outline = Look.Outline(label, 3)
	label.Text = words
	label.Parent = gui
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffsetWorldSpace = Vector3.new(0, 14, 0) }):Play()
	local away = TweenInfo.new(0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 1)
	TweenService:Create(label, away, { TextTransparency = 1 }):Play()
	TweenService:Create(outline, away, { Transparency = 1 }):Play()
	task.delay(1.7, function()
		anchor:Destroy()
	end)
end

function SupplyDropController:_finish(record: Instance)
	local crate = self._crates[record]
	if not crate then
		return
	end
	self._crates[record] = nil
	local state = record:GetAttribute(ATTRIBUTE.State)
	if state == STATE.Collected then
		Sfx.Play("Capture", crate.position)
		local mine = record:GetAttribute(ATTRIBUTE.CollectorUserId) == player.UserId
		local points = record:GetAttribute(ATTRIBUTE.Points)
		if mine and self._folder and type(points) == "number" then
			floatWords(self._folder, crate.position, `+{points} PTS`, 9)
			if record:GetAttribute(ATTRIBUTE.Upgraded) == true then
				floatWords(self._folder, crate.position, "GUN UPGRADED!", 14)
			end
		end
	elseif state == STATE.Crushed then
		Sfx.Play("Crunch", crate.position)
		landingDust(crate.position)
		if crate.isRock then
			CombatVisuals.Shockring(crate.position + Vector3.new(0, 3, 0), 40, EMBER)
		end
	end
	crate.model:Destroy()
end

function SupplyDropController:_add(record: Instance)
	local folder = self._folder
	local position = record:GetAttribute(ATTRIBUTE.Position)
	local landsAt = record:GetAttribute(ATTRIBUTE.LandsAt)
	if
		not folder
		or self._crates[record]
		or typeof(position) ~= "Vector3"
		or type(landsAt) ~= "number"
		or record:GetAttribute(ATTRIBUTE.State) ~= STATE.Open
	then
		return
	end
	local isRock = record:GetAttribute(ATTRIBUTE.Kind) == SupplyContract.Rock
	local crate = if isRock then buildRock(folder) else buildCrate(folder)
	if isRock then
		-- Where it is going to hit, for whoever is standing there.
		local seconds = landsAt - workspace:GetServerTimeNow()
		CombatVisuals.DangerRing(
			position + Vector3.new(0, 6, 0),
			ROCK_DANGER_RADIUS,
			math.max(0.5, seconds)
		)
	end
	crate.position = position
	crate.landsAt = landsAt
	crate.swing = math.random() * 6
	self._crates[record] = crate
	-- The record is destroyed a few seconds after it closes, which also drops this.
	record:GetAttributeChangedSignal(ATTRIBUTE.State):Connect(function()
		self:_finish(record)
	end)
end

function SupplyDropController:_animate()
	local now = workspace:GetServerTimeNow()
	for _, crate in self._crates do
		local remaining = crate.landsAt - now
		if remaining > 0 and crate.isRock then
			-- Straight down a slope, faster and faster.
			local share = math.min(1, remaining / RoundTwist.Rock.fallSeconds)
			local away = share * (0.6 + 0.4 * share)
			local offset = (ROCK_ASIDE + Vector3.new(0, ROCK_HEIGHT, 0)) * away
			crate.model:PivotTo(
				CFrame.new(crate.position + offset)
					* CFrame.Angles(remaining * 3.1, crate.swing, remaining * 2.3)
			)
		elseif remaining > 0 then
			local height = SupplyContract.FallHeight * remaining / SupplyContract.FallSeconds
			local sway = math.sin(now * 1.5 + crate.swing) * math.min(1, remaining)
			crate.model:PivotTo(
				CFrame.new(crate.position + Vector3.new(sway * 2.5, height, 0))
					* CFrame.Angles(0, crate.swing, sway * 0.09)
			)
		elseif not crate.landed then
			crate.landed = true
			crate.model:PivotTo(CFrame.new(crate.position) * CFrame.Angles(0, crate.swing, 0))
			dropChute(crate)
			landingDust(crate.position)
			for _, part in crate.tail do
				part:Destroy()
			end
			-- The bang itself is the server's to send: it does harm (TwistService).
			if not crate.isRock then
				Sfx.Play("Bump", crate.position)
			end
		else
			crate.beam.Transparency = 0.68 + math.sin(now * 3) * 0.1
		end
	end
end

function SupplyDropController:_updateMarker()
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local best: Crate? = nil
	local bestDistance = math.huge
	local hasParts = false
	if root and root:IsA("BasePart") and not PlayerRole.IsSpectator(player) then
		-- A kaiju has no city, and crates are nothing it is sent out for.
		local cityId = player:GetAttribute("AssignedCityId")
		local isHuman = PlayerRole.IsHuman(player)
		for record, crate in self._crates do
			local distance = (crate.position - root.Position).Magnitude
			local isWanted = if crate.isRock
				then distance < ROCK_MARKER_REACH
				else isHuman
					and record:GetAttribute(ATTRIBUTE.CityId) == cityId
					and FirstRoundStage.Shows("Supplies")
			if isWanted and distance < bestDistance then
				best, bestDistance = crate, distance
				hasParts = record:GetAttribute(ATTRIBUTE.Parts) == true
			end
		end
	end
	if not best or bestDistance < MARKER_HIDE_DISTANCE then
		MarkerLayer.Hide("Supplies")
		return
	end
	MarkerLayer.Show("Supplies", {
		world = best.base.Position + Vector3.new(0, 16, 0),
		text = if best.isRock then "STAR ROCK" elseif hasParts then "GUN PARTS" else "SUPPLIES",
		color = if best.isRock then EMBER else AMBER,
		icon = if best.isRock then "Meteor" else "Drop",
		priority = MarkerLayer.Priority.Supplies,
		distance = bestDistance,
	})
end

function SupplyDropController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "LocalSupplies"
	folder.Parent = workspace
	self._folder = folder

	task.spawn(function()
		local records = SupplyContract.GetFolder()
		for _, record in records:GetChildren() do
			self:_add(record)
		end
		table.insert(
			self._connections,
			records.ChildAdded:Connect(function(record)
				self:_add(record)
			end)
		)
		-- Covers a round reset, which removes crates without closing them.
		table.insert(
			self._connections,
			records.ChildRemoved:Connect(function(record)
				self:_finish(record)
			end)
		)
	end)
	table.insert(
		self._connections,
		RunService.RenderStepped:Connect(function()
			if next(self._crates) ~= nil then
				self:_animate()
				self:_updateMarker()
			else
				MarkerLayer.Hide("Supplies")
			end
		end)
	)
end

function SupplyDropController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._crates)
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return SupplyDropController
