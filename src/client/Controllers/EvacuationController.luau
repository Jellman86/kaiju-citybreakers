--!strict

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local InputKind = require(script.Parent.Parent.InputKind)
local ActionPad = require(script.Parent.Parent.ActionPad)
local Buttons = require(script.Parent.Parent.Buttons)
local CityCoreContract = require(ReplicatedStorage.Shared.CityCoreContract)
local ControlMode = require(script.Parent.Parent.ControlMode)
local CityRuin = require(ReplicatedStorage.Shared.CityRuin)
local GameMode = require(ReplicatedStorage.Shared.GameMode)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local HudScale = require(script.Parent.Parent.HudScale)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)
local Types = require(ReplicatedStorage.Shared.Types)

type RoundSnapshot = Types.RoundSnapshot

local player = Players.LocalPlayer

local COLOR_BG = Color3.fromRGB(13, 18, 28)
local COLOR_PANEL = Color3.fromRGB(22, 32, 48)
local COLOR_CYAN = Color3.fromRGB(53, 225, 211)
local COLOR_AMBER = Color3.fromRGB(255, 188, 62)
local COLOR_TEXT = Color3.fromRGB(241, 245, 249)

local function addCorner(parent: Instance, radius: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
end

local EvacuationController = {}
EvacuationController.__index = EvacuationController

local function isAlive(): boolean
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0
end

function EvacuationController.new(cityActionRemote: RemoteEvent, roundController: any)
	local self = setmetatable({}, EvacuationController)
	self._remote = cityActionRemote
	self._roundController = roundController
	self._screenGui = nil :: ScreenGui?
	self._panel = nil :: Frame?
	self._listContainer = nil :: Frame?
	self._buttons = {} :: { [string]: TextButton }
	self._repairBtn = nil :: TextButton?
	self._repairReady = false
	self._repair = nil :: (() -> ())?
	self._pad = nil :: any
	self._sinceSync = 0
	self._unsubscribe = nil :: (() -> ())?
	self._connections = {} :: { RBXScriptConnection }
	return self
end

function EvacuationController:_syncRepairButton(snapshot: RoundSnapshot?)
	self:_describeRepair(snapshot)
	local offered = self._repairReady
		and self._repairBtn ~= nil
		and self._repairBtn.Visible
		and self._repair ~= nil
	if offered and not self._pad then
		self._pad = ActionPad.Open("Repair", ActionPad.Priority.Menu, {
			{
				id = "repair",
				label = if GameMode.IsRuin() then "REPAIR CITY" else "REPAIR CORE",
				keys = { Enum.KeyCode.H },
				-- Down gives the units their orders. R1 still changes weapon.
				pad = { Enum.KeyCode.DPadLeft },
				pressed = self._repair,
			},
		})
	elseif not offered and self._pad then
		self._pad:Close()
		self._pad = nil
	end
end

function EvacuationController:_describeRepair(snapshot: RoundSnapshot?)
	self._repairReady = false
	local repairBtn = self._repairBtn
	if not repairBtn then
		return
	end
	local visible = snapshot ~= nil
		and snapshot.phase == "Active"
		and PlayerRole.IsHuman(player)
		-- It lies over the panels, and none of them is a place to repair from.
		and not PanelState.IsOpen()
		and player:GetAttribute("NeedsEvacuation") ~= true
		-- The server refuses a commander who is down, so do not offer it.
		and isAlive()
	if not visible or not snapshot then
		repairBtn.Visible = false
		return
	end
	local assignedId = player:GetAttribute("AssignedCityId")
	local ptsRaw = player:GetAttribute("DefenderPoints")
	local pts = if type(ptsRaw) == "number" then ptsRaw else 0
	local assignedCore = nil
	if snapshot.coreSnapshots then
		for _, core in snapshot.coreSnapshots do
			if core.cityId == assignedId then
				assignedCore = core
				break
			end
		end
	end
	local damaged = assignedCore ~= nil
		and assignedCore.state ~= "Destroyed"
		and (
						-- What has fallen cannot be repaired, only what still stands.
if GameMode.IsRuin()
				then assignedCore.mendable == true
				else (assignedCore.power or assignedCore).health < (
					assignedCore.power or assignedCore
				).maxHealth
		)
	-- Nothing to repair, nothing to show.
	repairBtn.Visible = damaged
	if not damaged or not assignedCore then
		return
	end
	local repair = EconomyContract.CoreRepair
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	-- The power station while it stands, because nothing else can be hurt until then.
	local target = assignedCore.power or assignedCore
	local isRuin = GameMode.IsRuin()
	local city = if isRuin then WorldPlan.CityById(assignedCore.cityId) else nil
	local what = if isRuin
		then "REPAIR CITY"
		elseif assignedCore.power then "REPAIR STATION"
		else "REPAIR CORE"
	local wait = (assignedCore.repairReadyAt or 0) - Workspace:GetServerTimeNow()
	local near = root ~= nil
		and root:IsA("BasePart")
		and target.position ~= nil
		and (
			if city
				then ((root.Position - city.center) * Vector3.new(1, 0, 1)).Magnitude
					<= city.radius + CityRuin.RepairMargin
				else (root.Position - target.position).Magnitude <= repair.MaxDistance
		)
	local label: string
	local ready = false
	if wait > 0 then
		label = `REPAIR IN {math.ceil(wait)}s`
	elseif pts < repair.Cost then
		label = `{what}\nNEEDS {repair.Cost} POINTS`
	elseif not near then
		label = `{what}\nGET CLOSER TO IT`
	elseif ControlMode.Get() ~= "OnFoot" then
		label = `{what}\nGET OUT FIRST`
	else
		local device = Buttons.Device()
		local key = if device == "Touch"
			then ""
			else `{Buttons.Name(
				if device == "Gamepad" then Enum.KeyCode.DPadLeft else Enum.KeyCode.H
			)}: `
		label = `{key}{what}\n{repair.Cost} POINTS`
		ready = true
	end
	repairBtn.Active = ready
	repairBtn.AutoButtonColor = ready
	repairBtn.Text = label
	repairBtn.TextColor3 = if ready then COLOR_CYAN else Color3.fromRGB(130, 144, 160)
	self._repairReady = ready
end

function EvacuationController:_rebuildButtons(snapshot: RoundSnapshot?)
	local container = self._listContainer
	local panel = self._panel
	if not container or not panel then
		return
	end
	local needsEvac = player:GetAttribute("NeedsEvacuation") == true
		and PlayerRole.IsHuman(player)
		and snapshot ~= nil
		and snapshot.phase == "Active"
	panel.Visible = needsEvac
	if not needsEvac then
		local selected = GuiService.SelectedObject
		if selected and selected:IsDescendantOf(panel) then
			GuiService.SelectedObject = nil
		end
	end
	if not needsEvac or not snapshot or not snapshot.coreSnapshots then
		return
	end
	-- Update buttons in place by cityId so 1 Hz snapshot updates never cancel
	-- an active touch tap on iPad.
	local aliveIds: { [string]: boolean } = {}
	local y = 0
	for _, core in snapshot.coreSnapshots do
		if core.state ~= "Destroyed" then
			aliveIds[core.cityId] = true
			local btn = self._buttons[core.cityId]
			if not btn or not btn.Parent then
				local newBtn = Instance.new("TextButton")
				newBtn.Name = `Evac_{core.cityId}`
				newBtn.Size = UDim2.new(1, 0, 0, 60)
				newBtn.TextWrapped = true
				newBtn.LineHeight = 1.15
				newBtn.BackgroundColor3 = COLOR_PANEL
				newBtn.BorderSizePixel = 0
				newBtn.Font = Enum.Font.GothamBold
				newBtn.TextSize = 13
				newBtn.TextColor3 = COLOR_TEXT
				newBtn.Parent = container
				addCorner(newBtn, 8)
				local targetCityId = core.cityId
				newBtn.Activated:Connect(function()
					self._remote:FireServer({
						action = "evacuate",
						cityId = targetCityId,
					})
				end)
				self._buttons[core.cityId] = newBtn
				btn = newBtn
			end
			btn.Position = UDim2.fromOffset(0, y)
			local share = math.ceil(core.health / math.max(1, core.maxHealth) * 100)
			btn.Text =
				`JOIN {string.upper(core.displayName)}  ({share}%)\n{CityCoreContract.PerkLabel[core.perk] or ""}`
			y += 66
		end
	end
	for cityId, btn in self._buttons do
		if not aliveIds[cityId] then
			btn:Destroy()
			self._buttons[cityId] = nil
		end
	end
	if
		InputKind.Get() == Enum.PreferredInput.Gamepad
		and not (GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(container))
	then
		GuiService:Select(container)
	end
end

function EvacuationController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "EvacuationMapGui"
	gui.ResetOnSpawn = false
	-- Over the markers: nothing else matters until a city is chosen.
	gui.DisplayOrder = 20
	gui.IgnoreGuiInset = false
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.ClipToDeviceSafeArea = true
	gui.Parent = player:WaitForChild("PlayerGui")
	self._screenGui = gui

	local panel = Instance.new("Frame")
	panel.Name = "EvacuationPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.45)
	panel.Size = UDim2.fromOffset(420, 260)
	panel.BackgroundColor3 = COLOR_BG
	panel.BackgroundTransparency = 0.08
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Active = true
	panel.Parent = gui
	addCorner(panel, 14)
	HudScale.Attach(panel, 0.72)

	local stroke = Instance.new("UIStroke")
	stroke.Color = COLOR_AMBER
	stroke.Thickness = 2
	stroke.Parent = panel

	local title = Instance.new("TextLabel")
	title.Position = UDim2.fromOffset(16, 12)
	title.Size = UDim2.new(1, -32, 0, 28)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.GothamBlack
	title.TextSize = 17
	title.TextColor3 = COLOR_AMBER
	title.Text = "CITY LOST! PICK A NEW ONE"
	title.Parent = panel

	local container = Instance.new("Frame")
	container.Position = UDim2.fromOffset(16, 48)
	container.Size = UDim2.new(1, -32, 1, -60)
	container.BackgroundTransparency = 1
	container.Parent = panel

	self._panel = panel
	self._listContainer = container

	local repairBtn = Instance.new("TextButton")
	repairBtn.Name = "RepairCoreButton"
	repairBtn.AnchorPoint = Vector2.new(1, 0)
	repairBtn.Position = UDim2.new(1, -12, 0, 220)
	repairBtn.Size = UDim2.fromOffset(196, 44)
	repairBtn.BackgroundColor3 = COLOR_PANEL
	repairBtn.BackgroundTransparency = 0.14
	repairBtn.BorderSizePixel = 0
	repairBtn.Font = Enum.Font.GothamBlack
	repairBtn.TextSize = 11
	repairBtn.TextColor3 = COLOR_CYAN
	repairBtn.Visible = false
	repairBtn.Parent = gui
	HudScale.Bind(repairBtn, function()
		-- Hangs below the minimap, which shrinks on a phone.
		local top = 72 + math.round(148 * HudScale.Get(0.6))
		-- There, it has to stop short of the FIRE button too.
		local isCompact = HudScale.IsCompact()
		repairBtn.Position = UDim2.new(1, -12, 0, if isCompact then top - 6 else top)
		repairBtn.Size = UDim2.fromOffset(196, if isCompact then 36 else 44)
	end)
	addCorner(repairBtn, 10)
	local function repair()
		local cityId = player:GetAttribute("AssignedCityId")
		if self._repairReady and type(cityId) == "string" and cityId ~= "" then
			self._remote:FireServer({
				action = "repairCore",
				cityId = cityId,
			})
		end
	end
	repairBtn.Activated:Connect(repair)
	-- The pointer is locked to the sights on a desktop, so it needs a key too.
	self._repair = repair
	self._repairBtn = repairBtn

	self._unsubscribe = self._roundController:OnChanged(function(snapshot: RoundSnapshot)
		self:_rebuildButtons(snapshot)
		self:_syncRepairButton(snapshot)
	end)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal("NeedsEvacuation"):Connect(function()
			self:_rebuildButtons(self._roundController:GetSnapshot())
		end)
	)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal("DefenderPoints"):Connect(function()
			self:_syncRepairButton(self._roundController:GetSnapshot())
		end)
	)
	-- Distance and the cooldown change without anyone sending a message.
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			self._sinceSync += dt
			if self._sinceSync >= 0.25 then
				self._sinceSync = 0
				self:_syncRepairButton(self._roundController:GetSnapshot())
			end
		end)
	)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal("AssignedCityId"):Connect(function()
			self:_syncRepairButton(self._roundController:GetSnapshot())
		end)
	)
end

function EvacuationController:Destroy()
	if self._unsubscribe then
		self._unsubscribe()
		self._unsubscribe = nil
	end
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
	table.clear(self._buttons)
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
	if self._screenGui then
		self._screenGui:Destroy()
		self._screenGui = nil
	end
end

return EvacuationController
