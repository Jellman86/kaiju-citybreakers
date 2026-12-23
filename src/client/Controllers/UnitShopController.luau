--!strict

-- The factory shop: buy units, raise the factory's tier, and tell everything you
-- own to defend your city or go after the kaiju. The server checks every request
-- again; this only shows what it will say.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local HudScale = require(script.Parent.Parent.HudScale)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)

local rgb = Color3.fromRGB
local COLOR_BG = rgb(13, 18, 28)
local COLOR_PANEL = rgb(22, 32, 48)
local COLOR_CYAN = rgb(53, 225, 211)
local COLOR_READY = rgb(28, 116, 108)
local COLOR_AMBER = rgb(255, 186, 62)
local COLOR_RED = rgb(206, 62, 54)
local COLOR_TEXT = rgb(241, 245, 249)
local COLOR_MUTED = rgb(150, 164, 184)

local SHOP = UnitContract.ShopAttribute
local PANEL_WIDTH = 360
local ROW_HEIGHT = 54
local SHELF_HEIGHT = #UnitContract.Shelf * ROW_HEIGHT + ROW_HEIGHT + 84
local OPEN_HEIGHT = 44 + SHELF_HEIGHT
local LOCKED_HEIGHT = 112
-- Room for the field depot button as well.
local LOST_HEIGHT = 180
local REFRESH_SECONDS = 0.1
local BUY_KEYS = {
	Enum.KeyCode.One,
	Enum.KeyCode.Two,
	Enum.KeyCode.Three,
	Enum.KeyCode.Four,
}
local UPGRADE_KEY = Enum.KeyCode.Five
local TIER_ADDS = table.freeze({
	[2] = "Gunships, and room for 5 units",
	[3] = "A siege tank, tougher units, room for 7",
})

local player = Players.LocalPlayer

type Row = { button: TextButton, note: TextLabel }

local UnitShopController = {}
UnitShopController.__index = UnitShopController

function UnitShopController.new(remote: RemoteEvent, roundController: any)
	return setmetatable({
		_remote = remote,
		_roundController = roundController,
		_gui = nil :: ScreenGui?,
		_opener = nil :: TextButton?,
		_panel = nil :: Frame?,
		_title = nil :: TextLabel?,
		_points = nil :: TextLabel?,
		_locked = nil :: TextLabel?,
		_depot = nil :: TextButton?,
		_shelf = nil :: Frame?,
		_rows = {} :: { [string]: Row },
		_upgrade = nil :: TextButton?,
		_upgradeNote = nil :: TextLabel?,
		_orders = {} :: { [string]: TextButton },
		_orderNote = nil :: TextLabel?,
		_connections = {} :: { RBXScriptConnection },
		_open = false,
		_usable = false,
		_clock = 0,
	}, UnitShopController)
end

local function round(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local function label(
	parent: Instance,
	content: string,
	size: number,
	color: Color3,
	position: UDim2,
	extent: UDim2
): TextLabel
	local created = Instance.new("TextLabel")
	created.BackgroundTransparency = 1
	created.Font = Enum.Font.GothamBold
	created.TextSize = size
	created.TextColor3 = color
	created.TextXAlignment = Enum.TextXAlignment.Left
	created.TextTruncate = Enum.TextTruncate.AtEnd
	created.Text = content
	created.Position = position
	created.Size = extent
	created.Parent = parent
	return created
end

local function button(parent: Instance, name: string, position: UDim2, extent: UDim2): TextButton
	local created = Instance.new("TextButton")
	created.Name = name
	created.Font = Enum.Font.GothamBlack
	created.TextSize = 12
	created.TextColor3 = COLOR_TEXT
	created.BackgroundColor3 = COLOR_PANEL
	created.BorderSizePixel = 0
	created.Position = position
	created.Size = extent
	created.Parent = parent
	round(created, 9)
	return created
end

local function points(): number
	local value = player:GetAttribute(EconomyContract.PlayerAttribute.DefenderPoints)
	return if type(value) == "number" then value else 0
end

local function order(): string
	return if player:GetAttribute(UnitContract.OrderAttribute) == UnitContract.Order.Strike
		then UnitContract.Order.Strike
		else UnitContract.Order.Defend
end

local function myShop(): Instance?
	local shops = ReplicatedStorage:FindFirstChild(UnitContract.ShopsName)
	local cityId = player:GetAttribute("AssignedCityId")
	return if shops
			and type(cityId) == "string"
			and cityId ~= ""
		then shops:FindFirstChild(cityId)
		else nil
end

local function number(shop: Instance, attribute: string, fallback: number): number
	local value = shop:GetAttribute(attribute)
	return if type(value) == "number" then value else fallback
end

local function setReady(target: TextButton, ready: boolean)
	target.BackgroundColor3 = if ready then COLOR_READY else COLOR_PANEL
	target.TextColor3 = if ready then COLOR_TEXT else COLOR_MUTED
	target.AutoButtonColor = ready
end

function UnitShopController:_send(payload: { [string]: any })
	Sfx.Play("Click")
	self._remote:FireServer(payload)
end

function UnitShopController:_buy(unitId: string)
	self:_send({ action = UnitContract.Action.Buy, unit = unitId })
end

function UnitShopController:_openDepot()
	self:_send({ action = UnitContract.Action.Depot })
end

function UnitShopController:_setOrder(chosen: string)
	self:_send({ action = UnitContract.Action.Order, order = chosen })
end

function UnitShopController:_setOpen(open: boolean)
	local panel = self._panel
	if not panel or self._open == open then
		return
	end
	self._open = open
	panel.Visible = open
	player:SetAttribute(PanelState.Attribute.Shop, open)
	Sfx.Play("Click")
	if open then
		self:_refresh()
		if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then
			GuiService:Select(panel)
		end
	elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(panel) then
		GuiService.SelectedObject = nil
	end
end

function UnitShopController:_refreshOpener(shop: Instance?)
	local opener = self._opener :: TextButton
	local preferred = UserInputService.PreferredInput
	local key = if preferred == Enum.PreferredInput.Touch
		then ""
		elseif preferred == Enum.PreferredInput.Gamepad then "  D-PAD LEFT"
		else "  B"
	if not shop then
		opener.Visible = false
		return
	end
	opener.Visible = true
	if shop:GetAttribute(SHOP.Destroyed) == true then
		local problem = UnitContract.DepotProblem(points())
		opener.Text = `FACTORY LOST\n{problem or "START AGAIN" .. key}`
		opener.TextColor3 = if problem then COLOR_MUTED else COLOR_AMBER
	elseif shop:GetAttribute(SHOP.Open) == true then
		local tier = number(shop, SHOP.Tier, 1)
		opener.Text =
			`UNITS{key}\n{number(shop, SHOP.Units, 0)}/{UnitContract.Capacity[tier]}  {string.upper(
				order()
			)}`
		opener.TextColor3 = COLOR_TEXT
	else
		local place = shop:GetAttribute(SHOP.Position)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local away = if typeof(place) == "Vector3"
				and root
				and root:IsA("BasePart")
			then ` {math.round((place - root.Position).Magnitude)}m`
			else ""
		opener.Text = `CAPTURE YOUR\nFACTORY{away}`
		opener.TextColor3 = COLOR_AMBER
	end
end

function UnitShopController:_refresh()
	local shop = myShop()
	self:_refreshOpener(shop)
	if not self._open then
		return
	end
	local open = shop ~= nil and shop:GetAttribute(SHOP.Open) == true
	local lost = shop ~= nil and shop:GetAttribute(SHOP.Destroyed) == true
	local height = if open then OPEN_HEIGHT elseif lost then LOST_HEIGHT else LOCKED_HEIGHT;
	(self._shelf :: Frame).Visible = open;
	(self._panel :: Frame).Size = UDim2.fromOffset(PANEL_WIDTH, height)
	local locked = self._locked :: TextLabel
	locked.Visible = not open
	local balance = points()
	local depot = self._depot :: TextButton
	depot.Visible = lost
	if lost then
		local problem = UnitContract.DepotProblem(balance)
		depot.Text = `BUILD FIELD DEPOT\n{problem or UnitContract.DepotCost}`
		setReady(depot, problem == nil)
	end
	(self._points :: TextLabel).Text = `{balance} PTS`
	if not shop or not open then
		(self._title :: TextLabel).Text = "FACTORY"
		locked.Text = if lost
			then "The kaiju has destroyed your factory. Set up a depot in the ruins to build units again, starting from tier 1."
			else "Stand in the ring at your city's factory to capture it. It is marked ⌂ on the map. The first tank is free."
		return
	end
	local tier = number(shop, SHOP.Tier, 1)
	local total = number(shop, SHOP.Units, 0);
	(self._title :: TextLabel).Text = `TIER {tier} FACTORY   {total}/{UnitContract.Capacity[tier]}`
	for _, unitId in UnitContract.Shelf do
		local unit = UnitContract.Get(unitId) :: UnitContract.Definition
		local row = self._rows[unitId]
		local problem = UnitContract.BuyProblem(unit, {
			tier = tier,
			units = total,
			ofKind = number(shop, SHOP.CountPrefix .. unitId, 0),
		}, balance)
		row.button.Text = if problem then `{unit.cost}\n{problem}` else `BUY\n{unit.cost}`
		setReady(row.button, problem == nil)
	end
	local upgrade = self._upgrade :: TextButton
	local problem = UnitContract.UpgradeProblem(tier, balance)
	local cost = UnitContract.UpgradeCost[tier + 1]
	upgrade.Text = if not cost
		then "TOP TIER"
		elseif problem then `{cost}\n{problem}`
		else `UPGRADE\n{cost}`
	setReady(upgrade, problem == nil);
	(self._upgradeNote :: TextLabel).Text = TIER_ADDS[tier + 1] or "Nothing left to add"
	local current = order()
	for name, choice in self._orders do
		local chosen = name == current
		choice.BackgroundColor3 = if not chosen
			then COLOR_PANEL
			elseif name == UnitContract.Order.Strike then COLOR_RED
			else COLOR_READY
		choice.TextColor3 = if chosen then COLOR_TEXT else COLOR_MUTED
	end
	(self._orderNote :: TextLabel).Text = if current == UnitContract.Order.Strike
		then "All your units hunt the kaiju. Your city is on its own."
		else "Your units guard your city."
end

function UnitShopController:_build(gui: ScreenGui)
	local opener = button(gui, "UnitsButton", UDim2.new(), UDim2.fromOffset(124, 48))
	opener.AnchorPoint = Vector2.new(1, 0)
	opener.BackgroundColor3 = COLOR_BG
	opener.BackgroundTransparency = 0.1
	opener.Visible = false
	HudScale.Attach(opener, 0.75)
	opener.Activated:Connect(function()
		self:_setOpen(not self._open)
	end)
	self._opener = opener

	local panel = Instance.new("Frame")
	panel.Name = "UnitShop"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, OPEN_HEIGHT)
	panel.BackgroundColor3 = COLOR_BG
	panel.BackgroundTransparency = 0.05
	panel.BorderSizePixel = 0
	panel.Active = true
	panel.Visible = false
	panel.Parent = gui
	round(panel, 14)
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR_CYAN
	stroke.Thickness = 1.5
	stroke.Transparency = 0.45
	stroke.Parent = panel
	HudScale.Attach(panel, 0.66)
	HudScale.Bind(panel, function()
		-- Both sit to the left of the minimap, which shrinks on a phone.
		local left = -22 - math.round(148 * HudScale.Get(0.6))
		opener.Position = UDim2.new(1, left, 0, 60)
		panel.Position = UDim2.new(1, left, 0, if HudScale.IsCompact() then 8 else 116)
	end)
	self._panel = panel

	self._title =
		label(panel, "FACTORY", 15, COLOR_CYAN, UDim2.fromOffset(14, 10), UDim2.new(1, -170, 0, 24))
	local balance =
		label(panel, "0 PTS", 14, COLOR_AMBER, UDim2.new(1, -150, 0, 10), UDim2.fromOffset(92, 24))
	balance.TextXAlignment = Enum.TextXAlignment.Right
	self._points = balance
	local close = button(panel, "Close", UDim2.new(1, -46, 0, 5), UDim2.fromOffset(38, 34))
	close.Text = "X"
	close.Activated:Connect(function()
		self:_setOpen(false)
	end)
	local locked =
		label(panel, "", 14, COLOR_TEXT, UDim2.fromOffset(18, 54), UDim2.new(1, -36, 0, 54))
	locked.TextWrapped = true
	locked.TextYAlignment = Enum.TextYAlignment.Top
	self._locked = locked
	local depot =
		button(panel, "Depot", UDim2.fromOffset(18, 112), UDim2.new(1, -36, 0, ROW_HEIGHT))
	depot.Visible = false
	depot.Activated:Connect(function()
		self:_openDepot()
	end)
	self._depot = depot

	local shelf = Instance.new("Frame")
	shelf.Name = "Shelf"
	shelf.Position = UDim2.fromOffset(0, 44)
	shelf.Size = UDim2.new(1, 0, 0, SHELF_HEIGHT)
	shelf.BackgroundTransparency = 1
	shelf.Parent = panel
	self._shelf = shelf
	local function row(index: number, name: string, title: string, note: string): Row
		local top = (index - 1) * ROW_HEIGHT
		label(
			shelf,
			title,
			14,
			COLOR_TEXT,
			UDim2.fromOffset(14, top + 7),
			UDim2.fromOffset(230, 18)
		)
		local detail = label(
			shelf,
			note,
			11,
			COLOR_MUTED,
			UDim2.fromOffset(14, top + 26),
			UDim2.fromOffset(236, 16)
		)
		local buy = button(
			shelf,
			name,
			UDim2.new(1, -108, 0, top + 4),
			UDim2.fromOffset(98, ROW_HEIGHT - 8)
		)
		return { button = buy, note = detail }
	end
	for index, unitId in UnitContract.Shelf do
		local unit = UnitContract.Get(unitId) :: UnitContract.Definition
		local created = row(index, `Buy_{unitId}`, unit.label, unit.role)
		created.button.Activated:Connect(function()
			self:_buy(unitId)
		end)
		self._rows[unitId] = created
	end
	local upgrade = row(#UnitContract.Shelf + 1, "Upgrade", "Next tier", "")
	upgrade.button.Activated:Connect(function()
		self:_send({ action = UnitContract.Action.Upgrade })
	end)
	self._upgrade = upgrade.button
	self._upgradeNote = upgrade.note

	local top = (#UnitContract.Shelf + 1) * ROW_HEIGHT + 6
	for index, name in { UnitContract.Order.Defend, UnitContract.Order.Strike } do
		local choice = button(
			shelf,
			`Order_{name}`,
			UDim2.new((index - 1) * 0.5, if index == 1 then 10 else 4, 0, top),
			UDim2.new(0.5, -14, 0, 44)
		)
		choice.Text = if name == UnitContract.Order.Defend then "DEFEND CITY" else "STRIKE KAIJU"
		choice.Activated:Connect(function()
			self:_setOrder(name)
		end)
		self._orders[name] = choice
	end
	self._orderNote =
		label(shelf, "", 11, COLOR_MUTED, UDim2.fromOffset(14, top + 50), UDim2.new(1, -28, 0, 16))
end

function UnitShopController:_handleKey(keyCode: Enum.KeyCode)
	if keyCode == Enum.KeyCode.B or keyCode == Enum.KeyCode.DPadLeft then
		self:_setOpen(not self._open)
	elseif keyCode == Enum.KeyCode.G then
		self:_setOrder(
			if order() == UnitContract.Order.Strike
				then UnitContract.Order.Defend
				else UnitContract.Order.Strike
		)
	elseif not self._open then
		return
	elseif keyCode == Enum.KeyCode.ButtonB then
		self:_setOpen(false)
	elseif keyCode == UPGRADE_KEY then
		self:_send({ action = UnitContract.Action.Upgrade })
	else
		local slot = table.find(BUY_KEYS, keyCode)
		if slot then
			self:_buy(UnitContract.Shelf[slot])
		end
	end
end

function UnitShopController:Start()
	player:SetAttribute(PanelState.Attribute.Shop, false)
	local gui = Instance.new("ScreenGui")
	gui.Name = "UnitShopHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 9
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	self:_build(gui)
	table.insert(
		self._connections,
		UserInputService.InputBegan:Connect(function(input)
			if self._usable and not UserInputService:GetFocusedTextBox() then
				self:_handleKey(input.KeyCode)
			end
		end)
	)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			self._clock += dt
			if self._clock < REFRESH_SECONDS then
				return
			end
			self._clock = 0
			local snapshot = self._roundController:GetSnapshot()
			self._usable = snapshot ~= nil
				and snapshot.phase == "Active"
				and PlayerRole.IsHuman(player)
				and player:GetAttribute("NeedsEvacuation") ~= true
				and player:GetAttribute(PanelState.Attribute.Menu) ~= true
				and player:GetAttribute(PanelState.Attribute.Map) ~= true
			gui.Enabled = self._usable
			if self._usable then
				self:_refresh()
			else
				self:_setOpen(false)
			end
		end)
	)
end

function UnitShopController:Destroy()
	self:_setOpen(false)
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return UnitShopController
