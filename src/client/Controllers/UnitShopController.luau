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
local ActionLook = require(script.Parent.Parent.ActionLook)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local ControlMode = require(script.Parent.Parent.ControlMode)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local FactoryContract = require(ReplicatedStorage.Shared.FactoryContract)
local HudScale = require(script.Parent.Parent.HudScale)
local Look = require(script.Parent.Parent.Look)
local JetContract = require(ReplicatedStorage.Shared.JetContract)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local OrderSwitch = require(script.Parent.Parent.OrderSwitch)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local WeaponContract = require(ReplicatedStorage.Shared.WeaponContract)
local WorksRules = require(ReplicatedStorage.Shared.WorksRules)

local C, Face = Look.Color, Look.Face

local KEY = Enum.KeyCode
local SHOP = UnitContract.ShopAttribute
local PAGE = UnitContract.Page
local PANEL_WIDTH = 540
local ROW_HEIGHT = 80
local TOP = 116
local ROWS = 5
local REFRESH_SECONDS = 0.1
-- Further than this from both stands and the panel shuts.
local LEAVE_DISTANCE = UnitContract.ConsoleReach + 8
-- Whoever wants the buggy they came in instead is a few steps from the stand.
local JET_STAND_NEAR = 12
local ROW_KEYS = { KEY.One, KEY.Two, KEY.Three, KEY.Four, KEY.Five }
local function isDeep(): boolean
	return MapRoster.InPlay().id == "deep"
end

local UNIT_ICONS: { [string]: string } =
	table.freeze({ Scout = "Look", Tank = "Tank", SiegeTank = "Tank", Gunship = "Gunship" })

local function unitIcon(id: string): string
	return if id == "Gunship" and isDeep() then "Submarine" else UNIT_ICONS[id] or "Tank"
end

local function tierAdds(tier: number): string?
	if tier == 2 then
		return if isDeep()
			then "Attack subs and room for 5 units"
			else "Gunships and room for 5 units"
	end
	return if tier == 3 then "Siege tank, tougher units, room for 7" else nil
end

local TABS = {
	{ page = PAGE.Units, title = "UNITS" },
	{ page = PAGE.Drive, title = "DRIVE" },
	{ page = PAGE.Gear, title = "WEAPONS" },
}

local ORDERS: { OrderSwitch.Choice } = {
	{ id = UnitContract.Order.Defend, label = "GUARD", icon = "Shield" },
	{ id = UnitContract.Order.Strike, label = "ATTACK", icon = "Claw" },
}

local player = Players.LocalPlayer

type Row = {
	frame: Frame,
	title: TextLabel,
	note: TextLabel,
	button: TextButton,
	skin: Look.Skin,
	icon: ImageLabel,
	press: (() -> ())?,
}
-- What one row says and does.
type Offer = {
	title: string,
	icon: string,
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
		_switch = nil :: OrderSwitch.Switch?,
		_panel = nil :: Frame?,
		_title = nil :: TextLabel?,
		_points = nil :: TextLabel?,
		_footer = nil :: TextLabel?,
		_tabs = {} :: { [string]: { button: TextButton, skin: Look.Skin } },
		_rows = {} :: { Row },
		_page = PAGE.Units :: string,
		_pad = nil :: any,
		_connections = {} :: { RBXScriptConnection },
		_open = false,
		_usable = false,
		-- Whether the free rides near them keep quiet.
		_isQuiet = false,
		_clock = 0,
	}, UnitShopController)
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
	created.FontFace = Face.Strong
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

local function button(
	parent: Instance,
	name: string,
	position: UDim2,
	extent: UDim2
): (TextButton, Look.Skin)
	local created = Instance.new("TextButton")
	created.Name = name
	created.FontFace = Face.Plate
	created.TextSize = 17
	created.TextColor3 = C.Ink
	created.Position = position
	created.Size = extent
	created.Parent = parent
	return created, Look.Dress(created, "Plate", C.White)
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

function UnitShopController:_giveOrder(id: string)
	if id ~= order() then
		Sfx.Play("Click")
		self:_send({ action = UnitContract.Action.Order, order = id })
	end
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

-- What the line is doing about this kind of unit, if it is on it.
local function onTheLine(shop: Instance, unitId: string): string?
	if shop:GetAttribute(WorksRules.Attribute.Making) ~= unitId then
		return nil
	end
	local left = number(shop, WorksRules.Attribute.By, 0) - workspace:GetServerTimeNow()
	return `Being built now. {math.max(0, math.ceil(left))}s to go`
end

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
			title = UnitContract.Label(unit, MapRoster.InPlay().id),
			icon = unitIcon(unitId),
			note = onTheLine(shop, unitId) or UnitContract.Role(unit, MapRoster.InPlay().id),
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
		icon = "Upgrade",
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
	local isWaiting =
		WorksRules.IsRider(shop:GetAttribute(WorksRules.Attribute.Riders), player.UserId)
	local offers = {} :: { Offer }
	for _, unitId in UnitContract.Rides do
		local unit = UnitContract.Get(unitId) :: UnitContract.Definition
		local owned = number(shop, SHOP.CountPrefix .. unitId, 0)
		-- One still being built, or with somebody in it, cannot be climbed into.
		local free = number(shop, SHOP.FreePrefix .. unitId, 0)
		local isMine = shop:GetAttribute(WorksRules.Attribute.Rider) == player.UserId
			and onTheLine(shop, unitId) ~= nil
		local problem = if free > 0
			then nil
			else UnitContract.BuyProblem(unit, {
				tier = tier,
				units = number(shop, SHOP.Units, 0),
				ofKind = owned,
			}, balance)
		table.insert(offers, {
			title = UnitContract.Label(unit, MapRoster.InPlay().id),
			icon = unitIcon(unitId),
			note = if free > 0
				then `{free} of yours {if free == 1 then "is" else "are"} ready. Jump straight in.`
				elseif onTheLine(shop, unitId) then onTheLine(shop, unitId) :: string
				elseif owned > 0 then "Yours is taken or still being built"
				elseif unit.tier > tier then `Upgrade the factory to tier {unit.tier} first`
				else "Have one built and take it out yourself",
			button = if free > 0
				then "GET IN"
				elseif isMine then "BUILDING NOW"
				elseif isWaiting then "ONE RIDE\nAT A TIME"
				elseif problem then `{unit.cost}\n{problem}`
				else `BUILD MY OWN\n{unit.cost}`,
			ready = free > 0 or (problem == nil and not isWaiting),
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
		if weapon.isTreasure and not owned then
			continue
		end
		local short = weapon.cost - balance
		table.insert(offers, {
			title = weapon.label,
			icon = ActionLook.Weapon(weapon.id),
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
			icon = "Repair",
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

-- How many of this factory's units are shooting at something as we speak.
local function fighting(shop: Instance): number
	local count = 0
	local own = shop:GetAttribute(FactoryContract.Attribute.Id)
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if
			vehicle:GetAttribute(VehicleContract.Attribute.FactoryId) == own
			and vehicle:GetAttribute(VehicleContract.Attribute.State)
				== VehicleContract.State.Engaging
		then
			count += 1
		end
	end
	return count
end

function UnitShopController:_refreshOrders(shop: Instance?)
	local switch = self._switch :: OrderSwitch.Switch
	local working = shop ~= nil and shop:GetAttribute(SHOP.Open) == true
	local units = if shop then number(shop, SHOP.Units, 0) else 0
	local shown = working and units > 0
	local strike = order() == UnitContract.Order.Strike
	if self._pad then
		self._pad:SetEnabled("orders", shown)
		self._pad:SetLabel("orders", if strike then "CALL UNITS HOME" else "SEND UNITS TO ATTACK")
	end
	if not shop or not shown then
		switch.Set(nil)
		return
	end
	local device = Buttons.Device()
	local busy = fighting(shop)
	switch.Set({
		heading = if busy > 0
			then `{units} UNITS, {busy} FIGHTING NOW`
			elseif units == 1 then if strike
				then "1 UNIT HUNTING THE KAIJU"
				else "1 UNIT GUARDING THE CITY"
			elseif strike then `{units} UNITS HUNTING THE KAIJU`
			else `{units} UNITS GUARDING THE CITY`,
		choices = ORDERS,
		current = order(),
		key = if device == "Touch" then nil elseif device == "Gamepad" then KEY.DPadDown else KEY.G,
	})
end

function UnitShopController:_refresh()
	local shop = myShop()
	self:_refreshOrders(shop)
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
		choice.button.Visible = not lost
		choice.skin.Tint(if tab.page == self._page then C.Yellow else C.Steel)
	end
	for index, row in self._rows do
		local offer = offers[index]
		row.frame.Visible = offer ~= nil
		if offer then
			row.title.Text = offer.title
			row.note.Text = offer.note
			row.button.Text = offer.button
			Look.SetIcon(row.icon, offer.icon)
			row.icon.ImageColor3 = if offer.ready then C.Ink else C.Slate
			row.skin.Tint(if offer.ready then C.Yellow else C.Steel)
			row.button.TextColor3 = if offer.ready then C.Ink else C.Slate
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
	self._switch = OrderSwitch.New(gui, function(id)
		self:_giveOrder(id)
	end)

	local panel = Instance.new("Frame")
	panel.Name = "UnitShop"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(PANEL_WIDTH, TOP + ROWS * ROW_HEIGHT + 44)
	panel.Active = true
	panel.Visible = false
	panel.Parent = gui
	Look.Dress(panel, "Dark")
	HudScale.Attach(panel, 0.52)
	self._panel = panel

	self._title =
		label(panel, "FACTORY", 22, C.White, UDim2.fromOffset(24, 18), UDim2.new(1, -230, 0, 30))
	local balance =
		label(panel, "0 PTS", 22, C.Yellow, UDim2.new(1, -186, 0, 18), UDim2.fromOffset(110, 30))
	balance.TextXAlignment = Enum.TextXAlignment.Right
	self._points = balance
	local close = button(panel, "Close", UDim2.new(1, -66, 0, 10), UDim2.fromOffset(50, 46))
	close.Text = "X"
	close.Activated:Connect(function()
		self:_setOpen(false)
	end)
	for index, tab in TABS do
		local choice, skin = button(
			panel,
			`Tab{tab.page}`,
			UDim2.new((index - 1) / 3, if index == 1 then 18 elseif index == 2 then 9 else 0, 0, 62),
			UDim2.new(1 / 3, -18, 0, 46)
		)
		choice.Text = tab.title
		choice.Activated:Connect(function()
			self._page = tab.page
			Sfx.Play("Click")
			self:_refresh()
		end)
		self._tabs[tab.page] = { button = choice, skin = skin }
	end
	for index = 1, ROWS do
		local frame = Instance.new("Frame")
		frame.Name = `Row{index}`
		frame.Position = UDim2.fromOffset(18, TOP + (index - 1) * ROW_HEIGHT)
		frame.Size = UDim2.new(1, -36, 0, ROW_HEIGHT - 6)
		frame.Parent = panel
		Look.Dress(frame, "Plate", C.White)
		local icon = Look.Icon(frame, "Tank", 46, C.Ink)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 14, 0.5, -2)
		local title =
			label(frame, "", 20, C.Ink, UDim2.fromOffset(72, 8), UDim2.new(1, -224, 0, 24))
		title.FontFace = Face.Plate
		local note =
			label(frame, "", 15, C.Slate, UDim2.fromOffset(72, 31), UDim2.new(1, -224, 0, 34))
		note.TextWrapped = true
		note.TextYAlignment = Enum.TextYAlignment.Top
		note.FontFace = Face.Body
		local press, skin =
			button(frame, "Press", UDim2.new(1, -148, 0, 7), UDim2.new(0, 138, 1, -17))
		press.Activated:Connect(function()
			self:_press(index)
		end)
		self._rows[index] = {
			frame = frame,
			title = title,
			note = note,
			button = press,
			skin = skin,
			icon = icon,
			press = nil,
		}
	end
	local footer = label(panel, "", 16, C.Bone, UDim2.new(0, 24, 1, -38), UDim2.new(1, -48, 0, 24))
	footer.FontFace = Face.Body
	self._footer = footer
end

-- The stands ------------------------------------------------------------------

-- Ten times a second is too often to go through all that a stand is made of.
local prompts = setmetatable({}, { __mode = "k" }) :: { [Instance]: ProximityPrompt }
local function promptOf(console: Instance): ProximityPrompt?
	local known = prompts[console]
	if known and known:IsDescendantOf(console) then
		return known
	end
	local found = console:FindFirstChild("ConsolePrompt", true)
	if found and found:IsA("ProximityPrompt") then
		prompts[console] = found
		return found
	end
	return nil
end

-- Each commander sees only their own factory's stands light up, and only while
-- there is something to buy at them.
-- At the stand of an airbase, with a jet to be had there and the points for it.
local function isAtJets(): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") or points() < JetContract.Cost then
		return false
	end
	for _, stand in CollectionService:GetTagged(JetContract.StandTag) do
		if
			stand:IsA("Model")
			and (stand:GetPivot().Position - root.Position).Magnitude <= JET_STAND_NEAR
		then
			local prompt = stand:FindFirstChild(JetContract.PromptName, true)
			return prompt ~= nil and prompt:IsA("ProximityPrompt") and prompt.Enabled
		end
	end
	return false
end

function UnitShopController:_syncConsoles(shop: Instance?)
	local cityId = player:GetAttribute("AssignedCityId")
	local offered = self._usable
		and shop ~= nil
		and ControlMode.Get() == "OnFoot"
		and (shop:GetAttribute(SHOP.Open) == true or shop:GetAttribute(SHOP.Destroyed) == true)
	for _, console in CollectionService:GetTagged(UnitContract.ConsoleTag) do
		local prompt = promptOf(console)
		if prompt then
			prompt.Enabled = offered and console:GetAttribute("HomeCityId") == cityId
		end
	end
	self:_quietRides(
		(offered and self:_isAtStand(shop :: Instance))
			or (self._usable and ControlMode.Get() == "OnFoot" and isAtJets())
	)
end

function UnitShopController:_isAtStand(shop: Instance): boolean
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return false
	end
	for _, attribute in { SHOP.Console, SHOP.Station } do
		local position = shop:GetAttribute(attribute)
		if
			typeof(position) == "Vector3"
			and (root.Position - position).Magnitude <= UnitContract.ConsoleReach
		then
			return true
		end
	end
	return false
end

-- The key that opens a stand is the key that gets into the buggy left beside it, and only one
-- of them shows. It is the stand, or whoever drove there for a tank ends up in the buggy again.
-- By how far it reaches and not by Enabled, which is the server's to say.
function UnitShopController:_quietRides(isQuiet: boolean)
	if not isQuiet and not self._isQuiet then
		return
	end
	self._isQuiet = isQuiet
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		local prompt = vehicle:FindFirstChild(VehicleContract.RidePrompt, true)
		if prompt and prompt:IsA("ProximityPrompt") then
			prompt.MaxActivationDistance = if isQuiet then 0 else VehicleContract.RideReach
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
				label = "SEND UNITS TO ATTACK",
				keys = { KEY.G },
				pad = { KEY.DPadDown },
				pressed = function()
					self:_giveOrder(OrderSwitch.Next(ORDERS, order()))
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
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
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
