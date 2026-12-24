--!strict

-- Draws the supply crates the server has scheduled: the parachute, the beam that
-- marks one from across the city, and a HUD marker on the nearest of your own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local DustPool = require(script.Parent.Parent.Effects.DustPool)
local HudScale = require(script.Parent.Parent.HudScale)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local ScreenMarker = require(script.Parent.Parent.ScreenMarker)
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
-- Clear of the kaiju marker and the core marker when all three share an edge.
local MARKER_LIFT = 116

type Crate = {
	model: Model,
	base: BasePart,
	chute: { BasePart },
	beam: BasePart,
	position: Vector3,
	landsAt: number,
	landed: boolean,
	swing: number,
}

local player = Players.LocalPlayer

local SupplyDropController = {}
SupplyDropController.__index = SupplyDropController

function SupplyDropController.new(roundController: any, tacticalMapController: any)
	return setmetatable({
		_roundController = roundController,
		_map = tacticalMapController,
		_crates = {} :: { [Instance]: Crate },
		_connections = {} :: { RBXScriptConnection },
		_folder = nil :: Folder?,
		_gui = nil :: ScreenGui?,
		_marker = nil :: TextLabel?,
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

-- "+60" floating up from where the crate stood.
local function floatPoints(parent: Instance, position: Vector3, points: number)
	local anchor = block(
		parent,
		Vector3.one,
		CFrame.new(position + Vector3.new(0, 9, 0)),
		AMBER,
		Enum.Material.SmoothPlastic
	)
	anchor.Transparency = 1
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(220, 44)
	gui.AlwaysOnTop = true
	gui.Parent = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBlack
	label.TextSize = 30
	label.TextColor3 = AMBER
	label.TextStrokeTransparency = 0.35
	label.Text = `+{points} PTS`
	label.Parent = gui
	local info = TweenInfo.new(1.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(gui, info, { StudsOffsetWorldSpace = Vector3.new(0, 14, 0) }):Play()
	TweenService:Create(
		label,
		TweenInfo.new(0.6, Enum.EasingStyle.Linear, Enum.EasingDirection.In, 0, false, 1),
		{ TextTransparency = 1, TextStrokeTransparency = 1 }
	):Play()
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
			floatPoints(self._folder, crate.position, points)
		end
	elseif state == STATE.Crushed then
		Sfx.Play("Crunch", crate.position)
		landingDust(crate.position)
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
	local crate = buildCrate(folder)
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
		if remaining > 0 then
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
			Sfx.Play("Bump", crate.position)
		else
			crate.beam.Transparency = 0.68 + math.sin(now * 3) * 0.1
		end
	end
end

function SupplyDropController:_updateMarker()
	local marker, gui = self._marker, self._gui
	local camera = workspace.CurrentCamera
	if not marker or not gui or not camera then
		return
	end
	local character = player.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local best: Crate? = nil
	local bestDistance = math.huge
	if root and root:IsA("BasePart") and PlayerRole.IsHuman(player) and not self._map:IsOpen() then
		local cityId = player:GetAttribute("AssignedCityId")
		for record, crate in self._crates do
			local distance = (crate.position - root.Position).Magnitude
			if record:GetAttribute(ATTRIBUTE.CityId) == cityId and distance < bestDistance then
				best, bestDistance = crate, distance
			end
		end
	end
	if not best or bestDistance < MARKER_HIDE_DISTANCE then
		marker.Visible = false
		return
	end
	local placement =
		ScreenMarker.Place(gui, camera, best.base.Position + Vector3.new(0, 16, 0), MARKER_LIFT)
	local arrow = if placement.inside
		then "▼"
		elseif placement.direction.X < 0 then "◀"
		else "▶"
	marker.Position = UDim2.fromOffset(placement.position.X, placement.position.Y)
	marker.Text = `{arrow} SUPPLIES {math.round(bestDistance)}m`
	marker.Visible = true
end

function SupplyDropController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "LocalSupplies"
	folder.Parent = workspace
	self._folder = folder

	local gui = Instance.new("ScreenGui")
	gui.Name = "SupplyMarkers"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 4
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	local marker = Instance.new("TextLabel")
	marker.Name = "SupplyMarker"
	HudScale.Attach(marker, 0.78)
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.AutomaticSize = Enum.AutomaticSize.X
	marker.Size = UDim2.fromOffset(0, 26)
	marker.BackgroundColor3 = rgb(112, 74, 16)
	marker.BackgroundTransparency = 0.15
	marker.BorderSizePixel = 0
	marker.Font = Enum.Font.GothamBold
	marker.TextSize = 13
	marker.TextColor3 = rgb(255, 240, 214)
	marker.Visible = false
	marker.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 13)
	corner.Parent = marker
	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 12)
	padding.PaddingRight = UDim.new(0, 12)
	padding.Parent = marker
	HudScale.Attach(marker, 0.75)
	self._marker = marker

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
			elseif marker.Visible then
				marker.Visible = false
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
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return SupplyDropController
