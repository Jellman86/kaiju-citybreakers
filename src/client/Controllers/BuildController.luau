--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local HudScale = require(script.Parent.Parent.HudScale)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local ControlMode = require(script.Parent.Parent.ControlMode)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Seating = require(ReplicatedStorage.Shared.World.Seating)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TurretDefinitions = require(ReplicatedStorage.Shared.TurretDefinitions)
local TurretPlacementRules = require(ReplicatedStorage.Shared.TurretPlacementRules)

local player = Players.LocalPlayer

local COLOR_BG = Color3.fromRGB(13, 18, 28)
local COLOR_PANEL = Color3.fromRGB(22, 32, 48)
local COLOR_CYAN = Color3.fromRGB(53, 225, 211)
local COLOR_GREEN = Color3.fromRGB(72, 226, 130)
local COLOR_RED = Color3.fromRGB(239, 82, 72)
local COLOR_TEXT = Color3.fromRGB(241, 245, 249)
local SLOT_WIDTH = 78

local ARCHETYPES = {
	"MachineGun",
	"Minigun",
	"Cannon",
	"Rocket",
}

local KEY = Enum.KeyCode
local SLOT_KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
}

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local BuildController = {}
BuildController.__index = BuildController

function BuildController.new(
	turretActionRemote: RemoteEvent,
	roundController: any,
	aimController: any
)
	local self = setmetatable({}, BuildController)
	self._aimController = aimController
	self._turretActionRemote = turretActionRemote
	self._roundController = roundController
	self._screenGui = nil :: ScreenGui?
	self._selectedArchetype = nil :: string?
	self._ghost = nil :: Model?
	self._ghostHeight = 0
	self._ghostColor = nil :: Color3?
	self._rangeRing = nil :: Part?
	self._validPlacement = false
	self._placementPos = Vector3.zero
	self._raycastParams = RaycastParams.new()
	self._raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	self._raycastParams.IgnoreWater = true
	self._trayVisible = false
	self._trayPad = nil :: any
	self._placePad = nil :: any
	self._renderConnection = nil :: RBXScriptConnection?
	self._inputConnection = nil :: RBXScriptConnection?
	self._pointsConnection = nil :: RBXScriptConnection?
	return self
end

-- A see-through copy of a real emplacement, so what you see is what you get.
local function buildGhost(archetype: string): Model
	local ghost = Instance.new("Model")
	ghost.Name = "TurretPlacementGhost"
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		if
			turret:IsA("Model")
			and turret:GetAttribute(TurretContract.Attribute.Archetype) == archetype
		then
			for _, part in turret:GetDescendants() do
				if
					part:IsA("BasePart")
					and part.Transparency < 0.95
					and part.Name ~= "CaptureZone"
				then
					local copy = part:Clone()
					for _, child in copy:GetChildren() do
						if not child:IsA("DataModelMesh") then
							child:Destroy()
						end
					end
					copy.Parent = ghost
				end
			end
			ghost.WorldPivot = turret:GetPivot()
			break
		end
	end
	if #ghost:GetChildren() == 0 then
		-- No emplacement of this kind has streamed in yet.
		local block = Instance.new("Part")
		block.Size = Vector3.new(10, 8, 10)
		block.Parent = ghost
	end
	for _, part in ghost:GetChildren() do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.CastShadow = false
			part.Material = Enum.Material.ForceField
			part.Transparency = 0.1
			if part:IsA("MeshPart") then
				part.TextureID = ""
			end
		end
	end
	return ghost
end

function BuildController:_ensurePreview()
	local archetype = self._selectedArchetype
	if archetype and not self._ghost then
		local ghost = buildGhost(archetype)
		self._ghostHeight = Seating.PivotHeight(ghost)
		ghost.Parent = Workspace
		self._ghost = ghost
	end
	if not self._rangeRing then
		local anchor = Instance.new("Part")
		anchor.Name = "TurretPlacementRange"
		anchor.Size = Vector3.one
		anchor.Transparency = 1
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanTouch = false
		anchor.CanQuery = false
		local ring = Instance.new("CylinderHandleAdornment")
		ring.Name = "Ring"
		ring.Adornee = anchor
		ring.Height = 0.6
		ring.Transparency = 0.25
		ring.CFrame = CFrame.Angles(math.rad(90), 0, 0)
		ring.Parent = anchor
		anchor.Parent = Workspace
		self._rangeRing = anchor
	end
end

function BuildController:_clearPreview()
	if self._ghost then
		self._ghost:Destroy()
		self._ghost = nil
		self._ghostColor = nil
	end
	if self._rangeRing then
		self._rangeRing:Destroy()
		self._rangeRing = nil
	end
end

function BuildController:_select(archetype: string?)
	if archetype == self._selectedArchetype then
		return
	end
	self:_clearPreview()
	self._selectedArchetype = archetype
	-- The panel about the nearest gun makes way for the reason a spot is refused.
	player:SetAttribute("PlacingGun", archetype ~= nil)
	if archetype then
		self:_ensurePreview()
		if not self._placePad then
			-- Above the blaster, so while a gun is in hand the trigger places it.
			self._placePad = ActionPad.Open("Placing", ActionPad.Priority.Placing, {
				{
					id = "place",
					label = "PLACE",
					keys = { KEY.MouseLeftButton, KEY.Return },
					pad = { KEY.ButtonR2 },
					pressed = function()
						self:_confirmPlace()
					end,
				},
				{
					id = "cancel",
					label = "CANCEL",
					keys = { KEY.X, KEY.MouseRightButton },
					pad = { KEY.ButtonB },
					pressed = function()
						self:_select(nil)
					end,
				},
			})
		end
	elseif self._placePad then
		self._placePad:Close()
		self._placePad = nil
	end
end

-- A gamepad steps through the guns, then back to none.
function BuildController:_step()
	local current = 0
	for index, archetype in ARCHETYPES do
		if archetype == self._selectedArchetype then
			current = index
		end
	end
	-- Past the last one there is nothing, which puts the gun away.
	self:_select(ARCHETYPES[current + 1])
end

function BuildController:_syncPad(visible: boolean)
	if visible and not self._trayPad then
		self._trayPad = ActionPad.Open("Build", ActionPad.Priority.OnFoot, {
			{
				id = "build",
				label = "BUILD A GUN",
				pad = { KEY.DPadRight },
				pressed = function()
					self:_step()
				end,
			},
		})
	elseif not visible and self._trayPad then
		self._trayPad:Close()
		self._trayPad = nil
	end
end

function BuildController:_confirmPlace()
	if not self._selectedArchetype or not self._validPlacement then
		return
	end
	self._turretActionRemote:FireServer({
		action = "place",
		archetype = self._selectedArchetype,
		position = self._placementPos,
	})
	self:_select(nil)
end

function BuildController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TurretBuildTray"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ClipToDeviceSafeArea = true
	gui.Parent = player:WaitForChild("PlayerGui")
	self._screenGui = gui

	local tray = Instance.new("Frame")
	tray.Name = "Tray"
	tray.AnchorPoint = Vector2.new(0.5, 1)
	tray.Position = UDim2.new(0.5, 0, 1, -12)
	tray.Size = UDim2.fromOffset(100 + #ARCHETYPES * (SLOT_WIDTH + 6) + 4, 56)
	tray.BackgroundColor3 = COLOR_BG
	tray.BackgroundTransparency = 0.16
	tray.BorderSizePixel = 0
	tray.Visible = false
	tray.Parent = gui
	addCorner(tray, 12)

	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR_CYAN
	stroke.Thickness = 1.5
	stroke.Transparency = 0.45
	stroke.Parent = tray

	HudScale.Attach(tray, 0.85)
	HudScale.Bind(tray, function()
		-- Shifted on a phone to sit between the thumbstick and the fire button.
		tray.Position = UDim2.new(0.5, if HudScale.IsCompact() then -35 else 0, 1, -12)
	end)

	local pointsLabel = Instance.new("TextLabel")
	pointsLabel.Name = "Points"
	pointsLabel.Position = UDim2.fromOffset(10, 8)
	pointsLabel.Size = UDim2.fromOffset(82, 40)
	pointsLabel.BackgroundColor3 = COLOR_PANEL
	pointsLabel.BorderSizePixel = 0
	pointsLabel.Font = Enum.Font.GothamBlack
	pointsLabel.TextSize = 13
	pointsLabel.TextColor3 = COLOR_CYAN
	pointsLabel.Text = "0 PTS"
	pointsLabel.Parent = tray
	addCorner(pointsLabel, 8)

	local buttons = {} :: { [string]: TextButton }
	for index, archetype in ARCHETYPES do
		local cost = EconomyContract.GetPlacementCost(archetype) or 0
		local btn = Instance.new("TextButton")
		btn.Name = `Build_{archetype}`
		btn.Position = UDim2.fromOffset(100 + (index - 1) * (SLOT_WIDTH + 6), 8)
		btn.Size = UDim2.fromOffset(SLOT_WIDTH, 40)
		btn.BackgroundColor3 = COLOR_PANEL
		btn.BorderSizePixel = 0
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 11
		btn.TextColor3 = COLOR_TEXT
		btn.Text = `{TurretContract.Label(archetype)}\n{cost}`
		btn.Parent = tray
		addCorner(btn, 8)
		btn.Activated:Connect(function()
			if self._selectedArchetype == archetype then
				self:_select(nil)
			else
				self:_select(archetype)
			end
		end)
		buttons[archetype] = btn
	end

	local placeBar = Instance.new("Frame")
	placeBar.Name = "PlaceConfirmBar"
	placeBar.AnchorPoint = Vector2.new(0.5, 1)
	placeBar.Position = UDim2.new(0.5, 0, 1, -76)
	placeBar.Size = UDim2.fromOffset(250, 44)
	placeBar.BackgroundTransparency = 1
	placeBar.Visible = false
	placeBar.Parent = gui
	local confirmBtn = Instance.new("TextButton")
	local cancelBtn = Instance.new("TextButton")
	HudScale.Bind(placeBar, function()
		local touch = HudScale.IsTouch()
		local gamepad = InputKind.Get() == Enum.PreferredInput.Gamepad
		local place = Buttons.Name(if gamepad then KEY.ButtonR2 else KEY.MouseLeftButton)
		local cancel = Buttons.Name(if gamepad then KEY.ButtonB else KEY.X)
		confirmBtn.Text = if touch then "PLACE" else `{place}: PLACE`
		cancelBtn.Text = if touch then "CANCEL" else `{cancel}: CANCEL`
		placeBar.Position = if HudScale.IsCompact()
			then UDim2.new(0.5, -35, 1, -64)
			else UDim2.new(0.5, 0, 1, -76)
	end)

	confirmBtn.Size = UDim2.fromOffset(120, 44)
	confirmBtn.BackgroundColor3 = COLOR_GREEN
	confirmBtn.BorderSizePixel = 0
	confirmBtn.Font = Enum.Font.GothamBlack
	confirmBtn.TextSize = 12
	confirmBtn.TextColor3 = Color3.fromRGB(10, 20, 16)
	confirmBtn.Parent = placeBar
	addCorner(confirmBtn, 8)
	confirmBtn.Activated:Connect(function()
		self:_confirmPlace()
	end)

	cancelBtn.Position = UDim2.fromOffset(130, 0)
	cancelBtn.Size = UDim2.fromOffset(120, 44)
	cancelBtn.BackgroundColor3 = COLOR_RED
	cancelBtn.BorderSizePixel = 0
	cancelBtn.Font = Enum.Font.GothamBlack
	cancelBtn.TextSize = 12
	cancelBtn.TextColor3 = COLOR_TEXT
	cancelBtn.Parent = placeBar
	addCorner(cancelBtn, 8)
	cancelBtn.Activated:Connect(function()
		self:_select(nil)
	end)

	-- Says why a spot is refused. Without it a red preview is a guessing game.
	local reasonLabel = Instance.new("TextLabel")
	reasonLabel.Name = "Reason"
	reasonLabel.AnchorPoint = Vector2.new(0.5, 1)
	reasonLabel.Position = UDim2.new(0.5, 0, 0, -8)
	reasonLabel.Size = UDim2.fromOffset(250, 28)
	reasonLabel.BackgroundColor3 = COLOR_BG
	reasonLabel.BackgroundTransparency = 0.16
	reasonLabel.BorderSizePixel = 0
	reasonLabel.Font = Enum.Font.GothamBold
	reasonLabel.TextSize = 13
	reasonLabel.TextColor3 = Color3.fromRGB(255, 142, 130)
	reasonLabel.Visible = false
	reasonLabel.Parent = placeBar
	addCorner(reasonLabel, 8)

	local function updatePoints()
		local pts = player:GetAttribute(EconomyContract.PlayerAttribute.DefenderPoints)
		pointsLabel.Text = `{if type(pts) == "number" then pts else 0} PTS`
	end
	self._pointsConnection = player
		:GetAttributeChangedSignal(EconomyContract.PlayerAttribute.DefenderPoints)
		:Connect(updatePoints)
	updatePoints()

	self._inputConnection = UserInputService.InputBegan:Connect(function(input, processed)
		if processed or not self._trayVisible or PanelState.IsOpen() then
			return
		end
		local slot = table.find(SLOT_KEYS, input.KeyCode)
		if slot then
			-- The same key again puts it away. Roblox keeps Escape for its own menu.
			local archetype = ARCHETYPES[slot]
			self:_select(if self._selectedArchetype == archetype then nil else archetype)
		end
	end)

	self._renderConnection = RunService.Heartbeat:Connect(function()
		local snapshot = self._roundController:GetSnapshot()
		local visible = snapshot ~= nil
			and snapshot.phase == "Active"
			and PlayerRole.IsHuman(player)
			and ControlMode.Get() == "OnFoot"
			and not PanelState.TakesInput()
		self._trayVisible = visible
		tray.Visible = visible
		self:_syncPad(visible)
		if not visible then
			self:_select(nil)
			placeBar.Visible = false
			return
		end

		local pts = player:GetAttribute(EconomyContract.PlayerAttribute.DefenderPoints)
		local balance = if type(pts) == "number" then pts else 0
		for id, btn in buttons do
			local cost = EconomyContract.GetPlacementCost(id) or 0
			local selected = self._selectedArchetype == id
			btn.BackgroundColor3 = if selected then Color3.fromRGB(40, 128, 120) else COLOR_PANEL
			btn.TextColor3 = if balance >= cost then COLOR_TEXT else Color3.fromRGB(130, 140, 155)
		end

		placeBar.Visible = self._selectedArchetype ~= nil
		if not self._selectedArchetype then
			return
		end
		local camera = Workspace.CurrentCamera
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not camera or not root or not root:IsA("BasePart") then
			return
		end

		self:_ensurePreview()
		-- Where the sights are, which on a desktop is not quite the middle.
		local sights = self._aimController:GetAimViewportPoint()
		local ray = camera:ViewportPointToRay(sights.X, sights.Y)
		local params = self._raycastParams
		local filter: { Instance } = { character }
		if self._ghost then
			table.insert(filter, self._ghost)
		end
		if self._rangeRing then
			table.insert(filter, self._rangeRing)
		end
		params.FilterDescendantsInstances = filter

		local hit = Workspace:Raycast(
			ray.Origin,
			ray.Direction * EconomyContract.MaxPlacementDistance,
			params
		)
		local problem: string? = "AIM AT THE GROUND"
		local pos = root.Position + root.CFrame.LookVector * 20
		if hit then
			pos = hit.Position
			local cost = EconomyContract.GetPlacementCost(self._selectedArchetype) or math.huge
			problem = if balance < cost
				then `NEED {cost - balance} MORE POINTS`
				else TurretPlacementRules.Problem(player, character, hit, filter)
		end
		local valid = problem == nil
		self._validPlacement = valid
		reasonLabel.Visible = not valid
		reasonLabel.Text = problem or ""
		confirmBtn.BackgroundColor3 = if valid then COLOR_GREEN else COLOR_PANEL
		confirmBtn.TextColor3 = if valid
			then Color3.fromRGB(10, 20, 16)
			else Color3.fromRGB(130, 140, 155)
		self._placementPos = pos

		local color = if valid then COLOR_GREEN else COLOR_RED
		if self._ghost then
			if color ~= self._ghostColor then
				self._ghostColor = color
				for _, part in self._ghost:GetChildren() do
					if part:IsA("BasePart") then
						part.Color = color
					end
				end
			end
			local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
			look = if look.Magnitude > 0.01 then look.Unit else -Vector3.zAxis
			local at = pos + Vector3.new(0, self._ghostHeight, 0)
			self._ghost:PivotTo(CFrame.lookAt(at, at + look))
		end
		local profile = TurretDefinitions.Get(self._selectedArchetype)
		if self._rangeRing and profile then
			local ring = self._rangeRing:FindFirstChild("Ring")
			if ring and ring:IsA("CylinderHandleAdornment") then
				ring.Color3 = color
				ring.Radius = profile.Range
				ring.InnerRadius = profile.Range - 1.6
			end
			self._rangeRing.CFrame = CFrame.new(pos + Vector3.new(0, 1.2, 0))
		end
	end)
end

function BuildController:Destroy()
	self:_select(nil)
	self:_syncPad(false)
	self:_clearPreview()
	for _, conn in { self._renderConnection, self._inputConnection, self._pointsConnection } do
		if conn then
			conn:Disconnect()
		end
	end
	self._renderConnection = nil
	self._inputConnection = nil
	self._pointsConnection = nil
	if self._screenGui then
		self._screenGui:Destroy()
		self._screenGui = nil
	end
end

return BuildController
