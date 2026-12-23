--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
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

function EvacuationController.new(cityActionRemote: RemoteEvent, roundController: any)
	local self = setmetatable({}, EvacuationController)
	self._remote = cityActionRemote
	self._roundController = roundController
	self._screenGui = nil :: ScreenGui?
	self._panel = nil :: Frame?
	self._listContainer = nil :: Frame?
	self._repairBtn = nil :: TextButton?
	self._unsubscribe = nil :: (() -> ())?
	self._connections = {} :: { RBXScriptConnection }
	return self
end

function EvacuationController:_rebuildButtons(snapshot: RoundSnapshot?)
	local container = self._listContainer
	local panel = self._panel
	if not container or not panel then
		return
	end
	for _, child in container:GetChildren() do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end
	local needsEvac = player:GetAttribute("NeedsEvacuation") == true
		and PlayerRole.IsHuman(player)
		and snapshot ~= nil
		and snapshot.phase == "Active"
	panel.Visible = needsEvac
	if not needsEvac or not snapshot or not snapshot.coreSnapshots then
		return
	end
	local y = 0
	for _, core in snapshot.coreSnapshots do
		if core.state ~= "Destroyed" then
			local btn = Instance.new("TextButton")
			btn.Size = UDim2.new(1, 0, 0, 44)
			btn.Position = UDim2.fromOffset(0, y)
			btn.BackgroundColor3 = COLOR_PANEL
			btn.BorderSizePixel = 0
			btn.Font = Enum.Font.GothamBold
			btn.TextSize = 13
			btn.TextColor3 = COLOR_TEXT
			btn.Text = `AIRLIFT → {core.displayName} ({math.ceil(core.health)}/{math.ceil(
				core.maxHealth
			)}) • {core.perk}`
			btn.Parent = container
			addCorner(btn, 8)
			btn.Activated:Connect(function()
				self._remote:FireServer({
					action = "evacuate",
					cityId = core.cityId,
				})
			end)
			y += 50
		end
	end
end

function EvacuationController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "EvacuationMapGui"
	gui.ResetOnSpawn = false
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
	panel.Parent = gui
	addCorner(panel, 14)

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
	title.Text = "CITY CORE FALLEN — CHOOSE EVACUATION CITY"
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
	repairBtn.Position = UDim2.new(1, -62, 0, 8)
	repairBtn.Size = UDim2.fromOffset(128, 44)
	repairBtn.BackgroundColor3 = COLOR_PANEL
	repairBtn.BackgroundTransparency = 0.14
	repairBtn.BorderSizePixel = 0
	repairBtn.Font = Enum.Font.GothamBlack
	repairBtn.TextSize = 11
	repairBtn.TextColor3 = COLOR_CYAN
	repairBtn.Text = "REPAIR CORE (180)"
	repairBtn.Visible = false
	repairBtn.Parent = gui
	addCorner(repairBtn, 10)
	repairBtn.Activated:Connect(function()
		local cityId = player:GetAttribute("AssignedCityId")
		if type(cityId) == "string" and cityId ~= "" then
			self._remote:FireServer({
				action = "repairCore",
				cityId = cityId,
			})
		end
	end)
	self._repairBtn = repairBtn

	self._unsubscribe = self._roundController:OnChanged(function(snapshot: RoundSnapshot)
		self:_rebuildButtons(snapshot)
		repairBtn.Visible = snapshot.phase == "Active" and PlayerRole.IsHuman(player)
	end)
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal("NeedsEvacuation"):Connect(function()
			self:_rebuildButtons(self._roundController:GetSnapshot())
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
	if self._screenGui then
		self._screenGui:Destroy()
		self._screenGui = nil
	end
end

return EvacuationController
