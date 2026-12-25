--!strict

-- The factory shop. It opens at the two stands in the factory yard and nowhere
-- else, so stocking up means leaving something unguarded. One stand orders units,
-- upgrades and weapons; the other puts the commander straight into a vehicle. The
-- server checks every request again; this only shows what it will say.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local ControlMode = require(script.Parent.Parent.ControlMode)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local HudScale = require(script.Parent.Parent.HudScale)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)

local rgb = Color3.fromRGB
local COLOR_BG = rgb(13, 18, 28)
local COLOR_PANEL = rgb(22, 32, 48)
local COLOR_CYAN = rgb(53, 225, 211)
local COLOR_READY = rgb(28, 116, 108)
local COLOR_AMBER = rgb(255, 186, 62)
local COLOR_TEXT = rgb(241, 245, 249)
local COLOR_MUTED = rgb(150, 164, 184)

local KEY = Enum.KeyCode
local SHOP = UnitContract.ShopAttribute
local PAGE = UnitContract.Page
local PANEL_WIDTH = 430
local ROW_HEIGHT = 64
local TOP = 100
local ROWS = 5
local REFRESH_SECONDS = 0.1
-- Further than this from both stands and the panel shuts.
local LEAVE_DISTANCE = UnitContract.ConsoleReach + 8
local ROW_KEYS = { KEY.One, KEY.Two, KEY.Three, KEY.Four, KEY.Five }
local TIER_ADDS = table.freeze({
	[2] = "%ss and room for 5 units",
	[3] = "Siege tank, tougher units, room for 7",
})
local function isDeep(): boolean
	return MapRoster.InPlay().id == "deep"
end

local function tierAdds(tier: number): string?
	local gunship = UnitContract.Get("Gunship")
	local adds = TIER_ADDS[tier]
	return if adds and gunship
		then string.format(adds, UnitContract.Label(gunship, isDeep()))
		else adds
end

local TABS = {
	{ page = PAGE.Units, title = "UNITS" },
	{ page = PAGE.Drive, title = "DRIVE" },
	{ page = PAGE.Gear, title = "WEAPONS" },
}

local player = Players.LocalPlayer

type Row = {
	frame: Frame,
	title: TextLabel,
	note: TextLabel,
	button: TextButton,
	press: (() -> ())?,
}
-- What one row says and does.
type Offer = {
	title: string,
	note: string,
	button: string,
	ready: boolean,
	press: (() -> ())?,
}

local UnitShopController = {}
UnitShopController.__index = UnitShopController

function UnitShopController.new(remote: RemoteEvent, roundController: any)
	return setmetatable({
		_remote = remote,
		_roundController = roundController,
		_gui = nil :: ScreenGui?,
		_chip = nil :: TextButton?,
		_panel = nil :: Frame?,
		_title = nil :: TextLabel?,
		_points = nil :: TextLabel?,
		_footer = nil :: TextLabel?,
		_tabs = {} :: { [string]: TextButton },
		_rows = {} :: { Row },
		_page = PAGE.Units :: string,
		_pad = nil :: any,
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
	created.TextSize = 13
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

function UnitShopController:_send(payload: { [string]: any })
	Sfx.Play("Click")
	self._remote:FireServer(payload)
end

function UnitShopController:_toggleOrder()
	self:_send({
		action = UnitContract.Action.Order,
		order = if order() == UnitContract.Order.Strike
			then UnitContract.Order.Defend
			else UnitContract.Order.Strike,
	})
end

function UnitShopController:_setOpen(open: boolean, page: string?)
	local panel = self._panel
	if not panel then
		return
	end
	if page then
		self._page = page
	end
	if self._open == open then
		return
	end
	self._open = open
	panel.Visible = open
	PanelState.Set(PanelState.Attribute.Shop, open)
	Sfx.Play("Click")
	if open then
		self:_refresh()
		if InputKind.Get() == Enum.PreferredInput.Gamepad then
			self:_selectFirst()
		end
	elseif GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(panel) then
		GuiService.SelectedObject = nil
	end
end

-- A controller starts on the first thing it can buy.
function UnitShopController:_selectFirst()
	for _, row in self._rows do
		if row.frame.Visible and row.press then
			GuiService.SelectedObject = row.button
			return
		end
	end
	GuiService:Select(self._panel :: Instance)
end

-- What each page has on it --------------------------------------------------

function UnitShopController:_unitOffers(shop: Instance): { Offer }
	local balance = points()
	local tier = number(shop, SHOP.Tier, 1)
	local total = number(shop, SHOP.Units, 0)
	local offers = {} :: { Offer }
	for _, unitId in UnitContract.Shelf do
		local unit = UnitContract.Get(unitId) :: UnitContract.Definition
		local problem = UnitContract.BuyProblem(unit, {
			tier = tier,
			units = total,
			ofKind = number(shop, SHOP.CountPrefix .. unitId, 0),
		}, balance)
		table.insert(offers, {
			title = UnitContract.Label(unit, isDeep()),
			note = unit.role,
			button = if problem then `{unit.cost}\n{problem}` else `BUY\n{unit.cost}`,
			ready = problem == nil,
			press = function()
				self:_send({ action = UnitContract.Action.Buy, unit = unitId })
			end,
		})
	end
	local cost = UnitContract.UpgradeCost[tier + 1]
	local problem = UnitContract.UpgradeProblem(tier, balance)
	table.insert(offers, {
		title = if cost then `Upgrade to tier {tier + 1}` else "Factory",
		note = tierAdds(tier + 1) or "This factory is as good as it gets",
		button = if not cost
			then "TOP TIER"
			elseif problem then `{cost}\n{problem}`
			else `UPGRADE\n{cost}`,
		ready = problem == nil,
		press = function()
			self:_send({ action = UnitContract.Action.Upgrade })
		end,
	})
	return offers
end

function UnitShopController:_rideOffers(shop: Instance): { Offer }
	local balance = points()
	local tier = number(shop, SHOP.Tier, 1)
	local offers = {} :: { Offer }
	for _, unitId in UnitContract.Rides do
		local unit = UnitContract.Get(unitId) :: UnitContract.Definition
		local owned = number(shop, SHOP.CountPrefix .. unitId, 0)
		-- One still being built, or with somebody in it, cannot be climbed into.
		local free = number(shop, SHOP.FreePrefix .. unitId, 0)
		local problem = if free > 0
			then nil
			else UnitContract.BuyProblem(unit, {
				tier = tier,
				units = number(shop, SHOP.Units, 0),
				ofKind = owned,
			}, balance)
		table.insert(offers, {
			title = UnitContract.Label(unit, isDeep()),
			note = if free > 0
				then `{free} of yours {if free == 1 then "is" else "are"} ready. Jump straight in.`
				elseif owned > 0 then "Yours is taken or still being built"
				elseif unit.tier > tier then `Upgrade the factory to tier {unit.tier} first`
				else "Buy one and take it out yourself",
			button = if free > 0
				then "GET IN"
				elseif problem then `{unit.cost}\n{problem}`
				else `BUY + GET IN\n{unit.cost}`,
			ready = problem == nil,
			press = function()
				self:_send({
					action = UnitContract.Action.Ride,
					unit = unitId,
					-- Somebody may take it first. That is no reason to spend points.
					onlyFree = free > 0,
				})
			end,
		})
	end
	return offers
end

function UnitShopController:_weaponOffers(): { Offer }
	local balance = points()
	local offers = {} :: { Offer }
	for _, weapon in WeaponContract.Order do
		local inHand = WeaponContract.Equipped(player).id == weapon.id
		local owned = WeaponContract.Owns(player, weapon.id)
		local short = weapon.cost - balance
		table.insert(offers, {
			title = weapon.label,
			note = weapon.role,
			button = if inHand
				then "IN HAND"
				elseif owned then "USE"
				elseif short > 0 then `{weapon.cost}\nNEED {short} MORE`
				else `BUY\n{weapon.cost}`,
			ready = not inHand and (owned or short <= 0),
			press = function()
				self:_send({ action = UnitContract.Action.Weapon, weapon = weapon.id })
			end,
		})
	end
	return offers
end

function UnitShopController:_ruinOffers(): { Offer }
	local problem = UnitContract.DepotProblem(points())
	return {
		{
			title = "Rebuild the factory",
			note = "Make units again from the ruins. Starts at tier 1.",
			button = if problem
				then `{UnitContract.DepotCost}\n{problem}`
				else `REBUILD\n{UnitContract.DepotCost}`,
			ready = problem == nil,
			press = function()
				self:_send({ action = UnitContract.Action.Depot })
			end,
		},
	}
end

-- Drawing -------------------------------------------------------------------

function UnitShopController:_refreshChip(shop: Instance?)
	local chip = self._chip :: TextButton
	local working = shop ~= nil and shop:GetAttribute(SHOP.Open) == true
	local units = if shop then number(shop, SHOP.Units, 0) else 0
	chip.Visible = working and units > 0
	local strike = order() == UnitContract.Order.Strike
	if self._pad then
		self._pad:SetEnabled("orders", chip.Visible)
		self._pad:SetLabel("orders", if strike then "UNITS: GUARD" else "UNITS: ATTACK")
	end
	if not shop or not chip.Visible then
		return
	end
	local device = Buttons.Device()
	local tier = number(shop, SHOP.Tier, 1)
	local change = if strike then "SEND TO GUARD" else "SEND TO ATTACK"
	chip.Text = `{units}/{UnitContract.Capacity[tier]} UNITS {if strike
		then "ATTACKING"
		else "GUARDING"}\n{if device == "Touch"
		then `TAP: {change}`
		else `{Buttons.Name(if device == "Gamepad" then KEY.DPadDown else KEY.G)}: {change}`}`
	chip.TextColor3 = if strike then COLOR_AMBER else COLOR_TEXT
end

function UnitShopController:_refresh()
	local shop = myShop()
	self:_refreshChip(shop)
	if not self._open then
		return
	end
	local lost = shop ~= nil and shop:GetAttribute(SHOP.Destroyed) == true
	if not shop or (not lost and shop:GetAttribute(SHOP.Open) ~= true) then
		self:_setOpen(false)
		return
	end
	(self._points :: TextLabel).Text = `{points()} PTS`
	local offers: { Offer }
	local footer: string
	if lost then
		(self._title :: TextLabel).Text = "FACTORY RUINS"
		offers, footer = self:_ruinOffers(), "Everything this factory had was lost with it."
	else
		local tier = number(shop, SHOP.Tier, 1);
		(self._title :: TextLabel).Text =
			`TIER {tier} FACTORY   {number(shop, SHOP.Units, 0)}/{UnitContract.Capacity[tier]} UNITS`
		if self._page == PAGE.Drive then
			local device = Buttons.Device()
			local exit = if device == "Touch"
				then "Tap GET OUT"
				else `Press {Buttons.Name(if device == "Gamepad" then KEY.ButtonB else KEY.E)}`
			offers, footer = self:_rideOffers(shop), `{exit} at any time to climb out again.`
		elseif self._page == PAGE.Gear then
			offers, footer = self:_weaponOffers(), "Weapons are yours until the round ends."
		else
			offers, footer = self:_unitOffers(shop), "Units guard your city on their own."
		end
	end
	for _, tab in TABS do
		local choice = self._tabs[tab.page]
		choice.Visible = not lost
		local chosen = tab.page == self._page
		choice.BackgroundColor3 = if chosen then COLOR_READY else COLOR_PANEL
		choice.TextColor3 = if chosen then COLOR_TEXT else COLOR_MUTED
	end
	for index, row in self._rows do
		local offer = offers[index]
		row.frame.Visible = offer ~= nil
		if offer then
			row.title.Text = offer.title
			row.note.Text = offer.note
			row.button.Text = offer.button
			row.button.BackgroundColor3 = if offer.ready then COLOR_READY else COLOR_PANEL
			row.button.TextColor3 = if offer.ready then COLOR_TEXT else COLOR_MUTED
			row.button.AutoButtonColor = offer.ready
			row.press = if offer.ready then offer.press else nil
		else
			row.press = nil
		end
	end
	if Buttons.Device() == "Gamepad" and not lost and self._page ~= PAGE.Drive then
		footer =
			`{Buttons.Name(KEY.ButtonL1)} or {Buttons.Name(KEY.ButtonR1)} to change page, {Buttons.Name(
				KEY.ButtonB
			)} to close.`
	end
	(self._footer :: TextLabel).Text = footer
end

function UnitShopController:_press(index: number)
	local row = self._rows[index]
	if self._open and row and row.press then
		row.press()
	end
end

function UnitShopController:_build(gui: ScreenGui)
	local chip = button(gui, "UnitOrders", UDim2.new(), UDim2.fromOffset(172, 44))
	chip.AnchorPoint = Vector2.new(1, 0)
	chip.BackgroundColor3 = COLOR_BG
	chip.BackgroundTransparency = 0.1
	chip.TextSize = 12
	-- A controller's button names are the longest.
	chip.TextWrapped = false
	chip.AutomaticSize = Enum.AutomaticSize.X
	local margin = Instance.new("UIPadding")
	margin.PaddingLeft = UDim.new(0, 14)
	margin.PaddingRight = UDim.new(0, 14)
	margin.Parent = chip
	chip.Visible = false
	HudScale.Attach(chip, 0.75)
	HudScale.Bind(chip, function()
		-- To the left of the minimap, which shrinks on a phone.
		chip.Position = UDim2.new(1, -22 - math.round(148 * HudScale.Get(0.6)), 0, 60)
	end)
	chip.Activated:Connect(function()
		self:_toggleOrder()
	end)
	self._chip = chip
	MarkerLayer.KeepClear(chip)

	local panel = Instance.new("Frame")
	panel.Name = "UnitShop"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, TOP + ROWS * ROW_HEIGHT + 34)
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
	HudScale.Attach(panel, 0.61)
	self._panel = panel

	self._title =
		label(panel, "FACTORY", 15, COLOR_CYAN, UDim2.fromOffset(14, 12), UDim2.new(1, -170, 0, 24))
	local balance =
		label(panel, "0 PTS", 15, COLOR_AMBER, UDim2.new(1, -150, 0, 12), UDim2.fromOffset(92, 24))
	balance.TextXAlignment = Enum.TextXAlignment.Right
	self._points = balance
	local close = button(panel, "Close", UDim2.new(1, -50, 0, 4), UDim2.fromOffset(46, 40))
	close.Text = "X"
	close.Activated:Connect(function()
		self:_setOpen(false)
	end)
	for index, tab in TABS do
		local choice = button(
			panel,
			`Tab{tab.page}`,
			UDim2.new((index - 1) / 3, if index == 1 then 12 else 6, 0, 50),
			UDim2.new(1 / 3, if index == 2 then -12 else -15, 0, 42)
		)
		choice.Text = tab.title
		choice.Activated:Connect(function()
			self._page = tab.page
			Sfx.Play("Click")
			self:_refresh()
		end)
		self._tabs[tab.page] = choice
	end
	for index = 1, ROWS do
		local frame = Instance.new("Frame")
		frame.Name = `Row{index}`
		frame.Position = UDim2.fromOffset(12, TOP + (index - 1) * ROW_HEIGHT)
		frame.Size = UDim2.new(1, -24, 0, ROW_HEIGHT - 6)
		frame.BackgroundColor3 = COLOR_PANEL
		frame.BackgroundTransparency = 0.6
		frame.BorderSizePixel = 0
		frame.Parent = panel
		round(frame, 10)
		local title =
			label(frame, "", 16, COLOR_TEXT, UDim2.fromOffset(12, 7), UDim2.new(1, -144, 0, 20))
		local note =
			label(frame, "", 12, COLOR_MUTED, UDim2.fromOffset(12, 27), UDim2.new(1, -144, 0, 28))
		note.TextWrapped = true
		note.TextYAlignment = Enum.TextYAlignment.Top
		note.Font = Enum.Font.GothamMedium
		local press = button(frame, "Press", UDim2.new(1, -122, 0, 5), UDim2.new(0, 116, 1, -10))
		press.Activated:Connect(function()
			self:_press(index)
		end)
		self._rows[index] =
			{ frame = frame, title = title, note = note, button = press, press = nil }
	end
	local footer =
		label(panel, "", 12, COLOR_MUTED, UDim2.new(0, 14, 1, -30), UDim2.new(1, -28, 0, 22))
	footer.Font = Enum.Font.GothamMedium
	self._footer = footer
end

-- The stands ------------------------------------------------------------------

-- Each commander sees only their own factory's stands light up, and only while
-- there is something to buy at them.
function UnitShopController:_syncConsoles(shop: Instance?)
	local cityId = player:GetAttribute("AssignedCityId")
	local offered = self._usable
		and shop ~= nil
		and ControlMode.Get() == "OnFoot"
		and (shop:GetAttribute(SHOP.Open) == true or shop:GetAttribute(SHOP.Destroyed) == true)
	for _, console in CollectionService:GetTagged(UnitContract.ConsoleTag) do
		local prompt = console:FindFirstChild("ConsolePrompt", true)
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.Enabled = offered and console:GetAttribute("HomeCityId") == cityId
		end
	end
end

function UnitShopController:_leftConsole(shop: Instance?): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not shop or not root or not root:IsA("BasePart") or ControlMode.Get() ~= "OnFoot" then
		return true
	end
	for _, attribute in { SHOP.Console, SHOP.Station } do
		local position = shop:GetAttribute(attribute)
		if
			typeof(position) == "Vector3"
			and (root.Position - position).Magnitude <= LEAVE_DISTANCE
		then
			return false
		end
	end
	return true
end

function UnitShopController:_syncPad()
	if self._usable and not self._pad then
		local actions: { ActionPad.Action } = {
			{
				id = "orders",
				label = "UNITS: ATTACK",
				keys = { KEY.G },
				pad = { KEY.DPadDown },
				pressed = function()
					self:_toggleOrder()
				end,
			},
		}
		self._pad = ActionPad.Open("Units", ActionPad.Priority.OnFoot, actions)
	elseif not self._usable and self._pad then
		self._pad:Close()
		self._pad = nil
	end
end

function UnitShopController:Start()
	player:SetAttribute(PanelState.Attribute.Shop, false)
	local gui = Instance.new("ScreenGui")
	gui.Name = "UnitShopHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 16
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	self:_build(gui)
	table.insert(
		self._connections,
		ProximityPromptService.PromptTriggered:Connect(function(prompt)
			if prompt.Name ~= "ConsolePrompt" or not self._usable then
				return
			end
			local console = prompt:FindFirstAncestorOfClass("Model")
			local page = console and console:GetAttribute(UnitContract.ConsolePage)
			-- The same button again puts it away.
			self:_setOpen(not self._open, if type(page) == "string" then page else nil)
		end)
	)
	table.insert(
		self._connections,
		UserInputService.InputBegan:Connect(function(input)
			if not self._open or UserInputService:GetFocusedTextBox() then
				return
			end
			if input.KeyCode == KEY.ButtonB then
				self:_setOpen(false)
				return
			end
			local step = if input.KeyCode == KEY.ButtonR1
				then 1
				elseif input.KeyCode == KEY.ButtonL1 then -1
				else 0
			if step ~= 0 then
				for index, tab in TABS do
					if tab.page == self._page then
						self._page = TABS[(index - 1 + step) % #TABS + 1].page
						break
					end
				end
				Sfx.Play("Click")
				self:_refresh()
				self:_selectFirst()
				return
			end
			local slot = table.find(ROW_KEYS, input.KeyCode)
			if slot then
				self:_press(slot)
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
				and not PanelState.IsDown()
			local shop = myShop()
			self:_syncPad()
			self:_syncConsoles(shop)
			gui.Enabled = self._usable
				and player:GetAttribute(PanelState.Attribute.Menu) ~= true
				and player:GetAttribute(PanelState.Attribute.Map) ~= true
			if not self._usable or self:_leftConsole(shop) then
				self:_setOpen(false)
			end
			if self._usable then
				self:_refresh()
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
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return UnitShopController
