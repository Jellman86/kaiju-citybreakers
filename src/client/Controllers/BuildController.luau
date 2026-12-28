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
local Look = require(script.Parent.Parent.Look)
local ClimbRules = require(ReplicatedStorage.Shared.ClimbRules)
local Config = require(ReplicatedStorage.Shared.Config)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local ControlMode = require(script.Parent.Parent.ControlMode)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local GunShape = require(ReplicatedStorage.Shared.World.GunShape)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local TurretDefinitions = require(ReplicatedStorage.Shared.TurretDefinitions)
local TurretPlacementRules = require(ReplicatedStorage.Shared.TurretPlacementRules)
local KaijuForm = require(ReplicatedStorage.Shared.KaijuForm)
local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local LaunchRules = require(ReplicatedStorage.Shared.LaunchRules)
local MinePlacement = require(ReplicatedStorage.Shared.MinePlacement)
local MineRules = require(ReplicatedStorage.Shared.MineRules)
local MineShape = require(ReplicatedStorage.Shared.World.MineShape)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local player = Players.LocalPlayer

local C, Face = Look.Color, Look.Face
-- Five of them and the purse are as wide as four used to be, which is all the room there is
-- between the stick and the fire button of a phone.
local POINTS_WIDTH, SLOT_WIDTH, SLOT_HEIGHT, GAP = 96, 72, 90, 6

local ARCHETYPES = {
	"MachineGun",
	"Minigun",
	"Cannon",
	"Rocket",
	MineRules.Archetype,
}

-- How big the picture is with the name under it.
local NAMED_ICON = 0.76

local KEY = Enum.KeyCode
-- How often the row of guns and what they cost is gone over.
local TRAY_SECONDS = 0.1
-- A gun held up while looking straight ahead goes this far in front, or this far from a wall.
local STEPS_AHEAD = 26
local WALL_ROOM = 9
-- How nearly they have to look at one of their own guns for that to be the one they mean.
local OWN_GUN_AHEAD, GUN_MIDDLE = math.cos(math.rad(18)), Vector3.new(0, 6, 0)
local SLOT_KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
	Enum.KeyCode.Five,
}

type Slot = {
	button: TextButton,
	skin: Look.Skin,
	icon: ImageLabel,
	price: TextLabel,
	-- What it is called, and what makes room for that.
	name: TextLabel,
	small: UIScale,
	cap: Buttons.Cap,
}

local BuildController = {}
BuildController.__index = BuildController

-- Whoever looks straight ahead, as everybody does, still gets the gun on the ground: some
-- steps in front of them, or at the foot of the wall they are looking at.
local function onGround(
	hit: RaycastResult?,
	feet: Vector3,
	look: Vector3,
	params: RaycastParams
): RaycastResult?
	if hit and hit.Normal.Y >= EconomyContract.MinPlacementNormalY then
		return hit
	end
	local ahead = look * Vector3.new(1, 0, 1)
	if ahead.Magnitude < 0.05 then
		return hit
	end
	local over = if hit
		then hit.Position + hit.Normal * WALL_ROOM
		else feet + ahead.Unit * STEPS_AHEAD
	return Workspace:Raycast(
		Vector3.new(over.X, math.max(over.Y, feet.Y) + 4, over.Z),
		Vector3.new(0, -60, 0),
		params
	) or hit
end

-- With no room for another one, the nearest thing to aim at is one of their own to take down.
local function ownGunAhead(ray: Ray, feet: Vector3): Model?
	local best, straightest = nil, OWN_GUN_AHEAD
	for _, gun in CollectionService:GetTagged(TurretContract.Tag) do
		if gun:IsA("Model") and TurretPlacementRules.CanTakeDown(player, gun, feet) then
			local way = gun:GetPivot().Position + GUN_MIDDLE - ray.Origin
			local straight = way.Unit:Dot(ray.Direction.Unit)
			if straight > straightest then
				best, straightest = gun, straight
			end
		end
	end
	return best
end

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
	-- One of this player's own that the sights are on, to be taken down again.
	self._takeDown = nil :: Model?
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

local function costOf(archetype: string): number?
	return if archetype == MineRules.Archetype
		then MineRules.Cost
		else EconomyContract.GetPlacementCost(archetype)
end

local function nameOf(archetype: string): string
	return if archetype == MineRules.Archetype
		then "MINE"
		else string.upper(TurretContract.Label(archetype))
end

-- What the button that steps through them does next.
local function stepWords(archetype: string?): string
	return if not archetype
		then "BUILD A GUN"
		elseif archetype == ARCHETYPES[#ARCHETYPES] then "PUT IT AWAY"
		else "NEXT GUN"
end

-- How far it reaches: a gun's shots, or a mine, which has to be trodden on.
local function rangeOf(archetype: string): number?
	if archetype == MineRules.Archetype then
		return MineRules.ReachOf(KaijuForm.Of(KaijuLocator.Character()).scale)
	end
	local profile = TurretDefinitions.Get(archetype)
	return if profile then profile.Range else nil
end

-- There is no picture of a mine on the sheet, so it is drawn here.
local function drawMine(parent: GuiObject): ImageLabel
	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.fromOffset(52, 52)
	icon.Parent = parent
	local function disc(across: number, color: Color3, layer: number): Frame
		local frame = Instance.new("Frame")
		frame.AnchorPoint = Vector2.new(0.5, 0.5)
		frame.Position = UDim2.fromScale(0.5, 0.5)
		frame.Size = UDim2.fromOffset(across, across)
		frame.BackgroundColor3 = color
		frame.BorderSizePixel = 0
		frame.ZIndex = layer
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(1, 0)
		corner.Parent = frame
		frame.Parent = icon
		return frame
	end
	-- Horns all round and a red eye, the way everybody draws one. Bone spokes on a flat disc
	-- looked like a casino chip.
	for index = 0, 3 do
		local horns = Instance.new("Frame")
		horns.AnchorPoint = Vector2.new(0.5, 0.5)
		horns.Position = UDim2.fromScale(0.5, 0.5)
		horns.Size = UDim2.fromOffset(if index % 2 == 0 then 50 else 46, 8)
		horns.Rotation = index * 45
		horns.BackgroundColor3 = C.Ink
		horns.BorderSizePixel = 0
		horns.ZIndex = 1
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 3)
		corner.Parent = horns
		horns.Parent = icon
	end
	disc(35, C.Ink, 2)
	disc(17, C.Bone, 3)
	disc(12, C.Red, 4)
	local glint = disc(6, C.Bone, 3)
	glint.Position = UDim2.fromScale(0.34, 0.3)
	return icon
end

-- The very pieces it will be built from, so what you see is what you get.
local function buildGhost(archetype: string): Model
	local ghost: Model
	if archetype == MineRules.Archetype then
		local camera = Workspace.CurrentCamera
		local isDeep = camera ~= nil
			and WorldPlan.RegionAt(camera.CFrame.Position.X) == WorldPlan.Deep
		ghost = MineShape.Build(isDeep)
	else
		ghost = Instance.new("Model")
		local shape = GunShape.Get(archetype)
		if shape then
			GunShape.Place(shape, CFrame.identity, ghost)
		end
	end
	ghost.Name = "TurretPlacementGhost"
	ghost.WorldPivot = CFrame.identity
	for _, part in ghost:GetDescendants() do
		if part:IsA("SurfaceAppearance") or part:IsA("Light") then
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
	if self._trayPad then
		self._trayPad:SetLabel("build", stepWords(archetype))
	end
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
				label = stepWords(self._selectedArchetype),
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
	if not self._selectedArchetype then
		return
	end
	local gun = self._takeDown
	if gun then
		-- What was in hand stays there, to be put up somewhere better.
		self._takeDown = nil
		self._turretActionRemote:FireServer({
			action = "takeDown",
			turretId = gun:GetAttribute(TurretContract.Attribute.Id),
		})
		return
	elseif not self._validPlacement then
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
	tray.Size = UDim2.fromOffset(POINTS_WIDTH + #ARCHETYPES * (SLOT_WIDTH + GAP), SLOT_HEIGHT)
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
	local coins = Look.Icon(purse, "Money", 28, C.Yellow)
	coins.Position = UDim2.fromOffset(8, 6)
	local pointsLabel = Instance.new("TextLabel")
	pointsLabel.Name = "Points"
	pointsLabel.BackgroundTransparency = 1
	pointsLabel.Position = UDim2.fromOffset(37, 0)
	pointsLabel.Size = UDim2.new(1, -42, 0, 38)
	pointsLabel.FontFace = Face.Plate
	pointsLabel.TextSize = 23
	pointsLabel.TextColor3 = C.Yellow
	pointsLabel.Text = "0"
	pointsLabel.Parent = purse
	-- How many of the guns this city has room for are up.
	local countLabel = Instance.new("TextLabel")
	countLabel.Name = "GunCount"
	countLabel.BackgroundTransparency = 1
	countLabel.Position = UDim2.fromOffset(5, 36)
	countLabel.Size = UDim2.new(1, -10, 0, 17)
	countLabel.FontFace = Face.Plate
	countLabel.TextScaled = true
	countLabel.Text = ""
	countLabel.Parent = purse

	local slots = {} :: { [string]: Slot }
	for index, archetype in ARCHETYPES do
		local button = Instance.new("TextButton")
		button.Name = `Build_{archetype}`
		button.Text = ""
		button.Selectable = false
		button.Position = UDim2.fromOffset(POINTS_WIDTH + GAP + (index - 1) * (SLOT_WIDTH + GAP), 0)
		button.Size = UDim2.fromOffset(SLOT_WIDTH, SLOT_HEIGHT)
		button.Parent = tray
		local skin = Look.Dress(button, "Plate", C.Yellow)
		local icon = if archetype == MineRules.Archetype
			then drawMine(button)
			else Look.Icon(button, archetype, 52, C.Ink)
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
		price.Text = tostring(costOf(archetype) or 0)
		price.Parent = button
		-- The pictures alone do not say what they are to somebody new.
		local name = Instance.new("TextLabel")
		name.Name = "Name"
		name.BackgroundTransparency = 1
		name.AnchorPoint = Vector2.new(0.5, 0)
		name.Position = UDim2.new(0.5, 0, 0, 48)
		name.Size = UDim2.new(1, -4, 0, 15)
		name.FontFace = Face.Plate
		name.TextColor3 = C.Ink
		-- Roblox makes it fit, in any language.
		name.TextScaled = true
		name.Text = nameOf(archetype)
		name.Visible = false
		name.Parent = button
		local small = Instance.new("UIScale")
		small.Parent = icon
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
		slots[archetype] = {
			button = button,
			skin = skin,
			icon = icon,
			price = price,
			name = name,
			small = small,
			cap = cap,
		}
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
	local function nameConfirm()
		local gamepad = InputKind.Get() == Enum.PreferredInput.Gamepad
		local place = Buttons.Name(if gamepad then KEY.ButtonR2 else KEY.MouseLeftButton)
		local what = if self._takeDown then "TAKE DOWN" else "PLACE"
		local words = if HudScale.IsTouch() then what else `{place}: {what}`
		if confirmBtn.Text ~= words then
			confirmBtn.Text = words
		end
	end
	HudScale.Bind(placeBar, function()
		local touch = HudScale.IsTouch()
		local gamepad = InputKind.Get() == Enum.PreferredInput.Gamepad
		local cancel = Buttons.Name(if gamepad then KEY.ButtonB else KEY.X)
		nameConfirm()
		cancelBtn.Text = if touch then "CANCEL" else `{cancel}: CANCEL`
		local size = HudScale.Get(0.68)
		placeBar.Position =
			UDim2.new(0.5, if HudScale.IsCompact() then -35 else 0, 1, -(SLOT_HEIGHT + 56) * size)
		for _, slot in slots do
			slot.cap.frame.Visible = not touch and not gamepad
			-- On a phone they would be too small to read.
			slot.name.Visible = not HudScale.IsCompact()
			slot.small.Scale = if slot.name.Visible then NAMED_ICON else 1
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
	reasonLabel.Size = UDim2.fromOffset(560, 28)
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
			-- Nor is there any ground to put it on.
			and not ClimbRules.IsOn(player.Character)
			and not LaunchRules.IsFlying(player.Character)
		self._trayVisible = visible
		tray.Visible = visible
		self:_syncPad(visible)
		if not visible then
			self._takeDown = nil
			self:_select(nil)
			placeBar.Visible = false
			return
		end

		local pts = player:GetAttribute(EconomyContract.PlayerAttribute.DefenderPoints)
		local balance = if type(pts) == "number" then pts else 0
		for id, slot in slots do
			local canPay = balance >= (costOf(id) or 0)
			slot.skin.Tint(
				if self._selectedArchetype == id
					then C.Green
					elseif canPay then C.Yellow
					else C.Slate
			)
			slot.icon.ImageColor3 = C.Ink
			slot.price.TextColor3 = if canPay then C.Ink else C.White
			slot.name.TextColor3 = slot.price.TextColor3
		end
		local here = player.Character
		local city = if here then WorldPlan.CityAt(here:GetPivot().Position) else nil
		local built = if here and city
			then TurretPlacementRules.Count(player.UserId, here:GetPivot().Position)
			else 0
		local most = Config.Turrets.MaximumPlacedPerPlayer
		countLabel.Text = if city then `GUNS {built} / {most}` else ""
		countLabel.TextColor3 = if built >= most then C.Red else C.White
		local held = self._selectedArchetype
		holding.Text = if held then nameOf(held) else ""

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
		local gun = if hit then hit.Instance:FindFirstAncestorOfClass("Model") else nil
		while gun and not CollectionService:HasTag(gun, TurretContract.Tag) do
			gun = gun:FindFirstAncestorOfClass("Model")
		end
		-- Laying a mine beside a gun is no reason to take the gun away.
		local isMine = self._selectedArchetype == MineRules.Archetype
		if
			not isMine
			and not gun
			and TurretPlacementRules.FullProblem(player.UserId, root.Position)
		then
			gun = ownGunAhead(ray, root.Position)
		end
		if not gun then
			hit = onGround(hit, root.Position, ray.Direction, params)
		end
		self._takeDown = if gun
				and not isMine
				and TurretPlacementRules.CanTakeDown(player, gun, root.Position)
			then gun
			else nil
		nameConfirm()
		local target = self._takeDown
		if target then
			local attribute = TurretContract.Attribute
			local health = target:GetAttribute(attribute.Health)
			local whole = target:GetAttribute(attribute.MaxHealth)
			local refund = EconomyContract.GetTakeDownRefund(
				target:GetAttribute(attribute.Archetype),
				target:GetAttribute(attribute.Tier),
				if type(health) == "number"
						and type(whole) == "number"
						and whole > 0
					then health / whole
					else 1
			)
			pos = target:GetPivot().Position
			problem = `TAKE THIS ONE DOWN? +{refund or 0} POINTS`
		elseif hit then
			pos = hit.Position
			local cost = costOf(self._selectedArchetype) or math.huge
			problem = if balance < cost
				then `NEED {cost - balance} MORE POINTS`
				elseif isMine then MinePlacement.Problem(player, character, hit)
				else TurretPlacementRules.Problem(player, character, hit, filter)
		end
		local valid = problem == nil
		self._validPlacement = valid
		reasonLabel.Visible = not valid
		reasonLabel.Text = problem or ""
		reasonLabel.TextColor3 = if target then C.Yellow else C.Red
		confirmSkin.Tint(if target then C.Yellow elseif valid then C.Green else C.Steel)
		self._placementPos = pos

		local color = if valid then C.Green else C.Red
		if self._ghost then
			-- The one that stands there is what this is about.
			self._ghost.Parent = if target then nil else Workspace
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
		local range = rangeOf(self._selectedArchetype)
		if self._rangeRing and range then
			local ring = self._rangeRing:FindFirstChild("Ring")
			if ring and ring:IsA("CylinderHandleAdornment") then
				ring.Color3 = color
				ring.Radius = range
				ring.InnerRadius = range - 1.6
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
