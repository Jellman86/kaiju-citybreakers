--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local HudScale = require(script.Parent.Parent.HudScale)
local Look = require(script.Parent.Parent.Look)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local ControlMode = require(script.Parent.Parent.ControlMode)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local GunShape = require(ReplicatedStorage.Shared.World.GunShape)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TurretDefinitions = require(ReplicatedStorage.Shared.TurretDefinitions)
local TurretPlacementRules = require(ReplicatedStorage.Shared.TurretPlacementRules)

local player = Players.LocalPlayer

local C, Face = Look.Color, Look.Face
local POINTS_WIDTH, SLOT_WIDTH, SLOT_HEIGHT = 112, 86, 90

local ARCHETYPES = {
	"MachineGun",
	"Minigun",
	"Cannon",
	"Rocket",
}

local KEY = Enum.KeyCode
-- How often the row of guns and what they cost is gone over.
local TRAY_SECONDS = 0.1
local SLOT_KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
}

type Slot = {
	button: TextButton,
	skin: Look.Skin,
	icon: ImageLabel,
	price: TextLabel,
	cap: Buttons.Cap,
}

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
	self._ghostColor = nil :: Color3?
	self._rangeRing = nil :: Part?
	self._validPlacement = false
	self._placementPos = Vector3.zero
	self._raycastParams = RaycastParams.new()
	self._raycastParams.FilterType = Enum.RaycastFilterType.Exclude
	self._raycastParams.IgnoreWater = true
	self._trayVisible = false
	self._trayClock = 0
	self._trayPad = nil :: any
	self._placePad = nil :: any
	self._renderConnection = nil :: RBXScriptConnection?
	self._inputConnection = nil :: RBXScriptConnection?
	self._pointsConnection = nil :: RBXScriptConnection?
	return self
end

-- The very pieces it will be built from, so what you see is what you get.
local function buildGhost(archetype: string): Model
	local ghost = Instance.new("Model")
	ghost.Name = "TurretPlacementGhost"
	local shape = GunShape.Get(archetype)
	if shape then
		GunShape.Place(shape, CFrame.identity, ghost)
	end
	ghost.WorldPivot = CFrame.identity
	for _, part in ghost:GetDescendants() do
		if part:IsA("SurfaceAppearance") then
			part:Destroy()
		end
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
	self._trayClock = TRAY_SECONDS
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
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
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
	tray.Size = UDim2.fromOffset(POINTS_WIDTH + #ARCHETYPES * (SLOT_WIDTH + 8), SLOT_HEIGHT)
	tray.BackgroundTransparency = 1
	tray.Visible = false
	tray.Parent = gui
	HudScale.Attach(tray, 0.68)
	HudScale.Bind(tray, function()
		-- Shifted on a phone to sit between the thumbstick and the fire button.
		tray.Position = UDim2.new(0.5, if HudScale.IsCompact() then -35 else 0, 1, -8)
	end)

	local purse = Instance.new("Frame")
	purse.Name = "Purse"
	purse.AnchorPoint = Vector2.new(0, 1)
	purse.Position = UDim2.fromScale(0, 1)
	purse.Size = UDim2.fromOffset(POINTS_WIDTH, 62)
	purse.Parent = tray
	Look.Dress(purse, "Plate", C.Soot)
	local coins = Look.Icon(purse, "Money", 34, C.Yellow)
	coins.Position = UDim2.fromOffset(12, 11)
	local pointsLabel = Instance.new("TextLabel")
	pointsLabel.Name = "Points"
	pointsLabel.BackgroundTransparency = 1
	pointsLabel.Position = UDim2.fromOffset(48, 0)
	pointsLabel.Size = UDim2.new(1, -56, 1, -5)
	pointsLabel.FontFace = Face.Plate
	pointsLabel.TextSize = 26
	pointsLabel.TextColor3 = C.Yellow
	pointsLabel.Text = "0"
	pointsLabel.Parent = purse

	local slots = {} :: { [string]: Slot }
	for index, archetype in ARCHETYPES do
		local button = Instance.new("TextButton")
		button.Name = `Build_{archetype}`
		button.Text = ""
		button.Selectable = false
		button.Position = UDim2.fromOffset(POINTS_WIDTH + 8 + (index - 1) * (SLOT_WIDTH + 8), 0)
		button.Size = UDim2.fromOffset(SLOT_WIDTH, SLOT_HEIGHT)
		button.Parent = tray
		local skin = Look.Dress(button, "Plate", C.Yellow)
		local icon = Look.Icon(button, archetype, 52, C.Ink)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 9)
		local price = Instance.new("TextLabel")
		price.Name = "Price"
		price.BackgroundTransparency = 1
		price.AnchorPoint = Vector2.new(0.5, 1)
		price.Position = UDim2.new(0.5, 0, 1, -7)
		price.Size = UDim2.new(1, -8, 0, 22)
		price.FontFace = Face.Plate
		price.TextSize = 21
		price.TextColor3 = C.Ink
		price.Text = tostring(EconomyContract.GetPlacementCost(archetype) or 0)
		price.Parent = button
		local cap = Buttons.CreateCap(button, 24, SLOT_KEYS[index])
		cap.frame.AnchorPoint = Vector2.new(0.5, 0.5)
		cap.frame.Position = UDim2.fromScale(0.5, 0)
		cap.frame.ZIndex = 3
		button.Activated:Connect(function()
			if self._selectedArchetype == archetype then
				self:_select(nil)
			else
				self:_select(archetype)
			end
		end)
		slots[archetype] = { button = button, skin = skin, icon = icon, price = price, cap = cap }
	end
	-- The name of the gun in hand, as its picture alone may not say enough.
	local holding = Instance.new("TextLabel")
	holding.Name = "Holding"
	holding.BackgroundTransparency = 1
	holding.AnchorPoint = Vector2.new(0.5, 1)
	holding.Position = UDim2.new(0.5, 0, 0, -16)
	holding.Size = UDim2.fromOffset(300, 26)
	holding.FontFace = Face.Plate
	holding.TextSize = 24
	holding.TextColor3 = C.White
	holding.Parent = tray
	Look.Outline(holding, 3)

	local placeBar = Instance.new("Frame")
	placeBar.Name = "PlaceConfirmBar"
	placeBar.AnchorPoint = Vector2.new(0.5, 1)
	placeBar.Size = UDim2.fromOffset(300, 50)
	placeBar.BackgroundTransparency = 1
	placeBar.Visible = false
	placeBar.Parent = gui
	HudScale.Attach(placeBar, 0.68)
	local confirmBtn = Instance.new("TextButton")
	local cancelBtn = Instance.new("TextButton")
	HudScale.Bind(placeBar, function()
		local touch = HudScale.IsTouch()
		local gamepad = InputKind.Get() == Enum.PreferredInput.Gamepad
		local place = Buttons.Name(if gamepad then KEY.ButtonR2 else KEY.MouseLeftButton)
		local cancel = Buttons.Name(if gamepad then KEY.ButtonB else KEY.X)
		confirmBtn.Text = if touch then "PLACE" else `{place}: PLACE`
		cancelBtn.Text = if touch then "CANCEL" else `{cancel}: CANCEL`
		local size = HudScale.Get(0.68)
		placeBar.Position =
			UDim2.new(0.5, if HudScale.IsCompact() then -35 else 0, 1, -(SLOT_HEIGHT + 56) * size)
		for _, slot in slots do
			slot.cap.frame.Visible = not touch and not gamepad
		end
	end)

	local function choice(button: TextButton, x: number, color: Color3, run: () -> ()): Look.Skin
		button.Position = UDim2.fromOffset(x, 0)
		button.Size = UDim2.fromOffset(146, 50)
		button.FontFace = Face.Plate
		button.TextSize = 19
		button.TextColor3 = Look.On(color)
		button.Selectable = false
		button.Parent = placeBar
		button.Activated:Connect(run)
		return Look.Dress(button, "Plate", color)
	end
	local confirmSkin = choice(confirmBtn, 0, C.Green, function()
		self:_confirmPlace()
	end)
	choice(cancelBtn, 154, C.Red, function()
		self:_select(nil)
	end)

	-- Says why a spot is refused. Without it a red preview is a guessing game.
	local reasonLabel = Instance.new("TextLabel")
	reasonLabel.Name = "Reason"
	reasonLabel.AnchorPoint = Vector2.new(0.5, 1)
	reasonLabel.Position = UDim2.new(0.5, 0, 0, -6)
	reasonLabel.Size = UDim2.fromOffset(340, 28)
	reasonLabel.BackgroundTransparency = 1
	reasonLabel.FontFace = Face.Plate
	reasonLabel.TextSize = 22
	reasonLabel.TextColor3 = C.Red
	reasonLabel.Visible = false
	reasonLabel.Parent = placeBar
	Look.Outline(reasonLabel, 3)

	local function updatePoints()
		local pts = player:GetAttribute(EconomyContract.PlayerAttribute.DefenderPoints)
		pointsLabel.Text = tostring(if type(pts) == "number" then pts else 0)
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

	self._renderConnection = RunService.Heartbeat:Connect(function(dt)
		-- Only a gun that is being held up has to keep pace with the sights.
		self._trayClock += dt
		if not self._selectedArchetype and self._trayClock < TRAY_SECONDS then
			return
		end
		self._trayClock = 0
		local snapshot = self._roundController:GetSnapshot()
		local visible = snapshot ~= nil
			and snapshot.phase == "Active"
			and PlayerRole.IsHuman(player)
			and ControlMode.Get() == "OnFoot"
			and not PanelState.TakesInput()
			and player:GetAttribute(PanelState.Held) ~= true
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
		for id, slot in slots do
			local canPay = balance >= (EconomyContract.GetPlacementCost(id) or 0)
			slot.skin.Tint(
				if self._selectedArchetype == id
					then C.Green
					elseif canPay then C.Yellow
					else C.Slate
			)
			slot.icon.ImageColor3 = C.Ink
			slot.price.TextColor3 = if canPay then C.Ink else C.White
		end
		local held = self._selectedArchetype
		holding.Text = if held then string.upper(TurretContract.Label(held)) else ""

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
		confirmSkin.Tint(if valid then C.Green else C.Steel)
		self._placementPos = pos

		local color = if valid then C.Green else C.Red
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
			self._ghost:PivotTo(CFrame.lookAt(pos, pos + look))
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
