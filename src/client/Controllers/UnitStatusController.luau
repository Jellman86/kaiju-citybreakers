--!strict

-- A small bar over each of your own units: how hurt it is, and what it is doing
-- when that is not fighting. Without it a tank driving away looks like a fault.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local rgb = Color3.fromRGB
local HEALTHY = rgb(94, 226, 138)
local HURT = rgb(255, 186, 62)
local CRITICAL = rgb(239, 82, 72)
local REFRESH_SECONDS = 0.2
local VIEW_DISTANCE = 420
local HEIGHT = 13

local DUTY_TEXT: { [string]: string } = table.freeze({
	[VehicleContract.Duty.Repairing] = "REPAIRING",
	[VehicleContract.Duty.Retreating] = "GOING FOR REPAIRS",
	[VehicleContract.Duty.Fleeing] = "GETTING AWAY",
})

local player = Players.LocalPlayer

type Plate = { gui: BillboardGui, fill: Frame, duty: TextLabel }

local UnitStatusController = {}
UnitStatusController.__index = UnitStatusController

function UnitStatusController.new()
	return setmetatable({
		_plates = {} :: { [Model]: Plate },
		_connection = nil :: RBXScriptConnection?,
		_folder = nil :: Folder?,
		_clock = 0,
	}, UnitStatusController)
end

local function buildPlate(parent: Instance): Plate
	local gui = Instance.new("BillboardGui")
	gui.Name = "UnitStatus"
	gui.Size = UDim2.fromOffset(120, 26)
	gui.StudsOffsetWorldSpace = Vector3.new(0, HEIGHT, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = VIEW_DISTANCE
	gui.ResetOnSpawn = false

	local duty = Instance.new("TextLabel")
	duty.Name = "Duty"
	duty.BackgroundTransparency = 1
	duty.Size = UDim2.new(1, 0, 0, 14)
	duty.Font = Enum.Font.GothamBold
	duty.TextSize = 11
	duty.TextColor3 = rgb(241, 245, 249)
	duty.TextStrokeColor3 = rgb(13, 18, 28)
	duty.TextStrokeTransparency = 0.3
	duty.Text = ""
	duty.Parent = gui

	local track = Instance.new("Frame")
	track.Name = "Track"
	track.AnchorPoint = Vector2.new(0.5, 0)
	track.Position = UDim2.new(0.5, 0, 0, 17)
	track.Size = UDim2.fromOffset(56, 6)
	track.BackgroundColor3 = rgb(13, 18, 28)
	track.BackgroundTransparency = 0.25
	track.BorderSizePixel = 0
	track.Parent = gui
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.BorderSizePixel = 0
	fill.Size = UDim2.fromScale(1, 1)
	fill.Parent = track
	for _, bar in { track, fill } do
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = bar
	end
	gui.Parent = parent
	return { gui = gui, fill = fill, duty = duty }
end

function UnitStatusController:_clear(model: Model)
	local plate = self._plates[model]
	if plate then
		plate.gui:Destroy()
		self._plates[model] = nil
	end
end

function UnitStatusController:_refresh()
	local attribute = VehicleContract.Attribute
	local showing = PlayerRole.IsHuman(player) and player:GetAttribute("RoundActive") == true
	local driving = player:GetAttribute(VehicleContract.PlayerAttribute)
	local seen: { [Model]: boolean } = {}
	if showing then
		for _, model in CollectionService:GetTagged(VehicleContract.Tag) do
			local health = model:GetAttribute(attribute.Health)
			local maximum = model:GetAttribute(attribute.MaxHealth)
			if
				not model:IsA("Model")
				or not model.PrimaryPart
				or model:GetAttribute(UnitContract.VehicleAttribute.Owner) ~= player.UserId
				or type(health) ~= "number"
				or type(maximum) ~= "number"
				or health <= 0
				-- The driver already has a health bar of their own.
				or model:GetAttribute(attribute.Id) == driving
			then
				continue
			end
			seen[model] = true
			local plate = self._plates[model]
			if not plate then
				plate = buildPlate(self._folder :: Folder)
				self._plates[model] = plate
			end
			plate.gui.Adornee = model.PrimaryPart
			local share = math.clamp(health / math.max(1, maximum), 0, 1)
			plate.fill.Size = UDim2.fromScale(share, 1)
			plate.fill.BackgroundColor3 = if share > 0.6
				then HEALTHY
				elseif share > 0.3 then HURT
				else CRITICAL
			local duty = model:GetAttribute(attribute.Duty)
			plate.duty.Text = if type(duty) == "string" then DUTY_TEXT[duty] or "" else ""
		end
	end
	for model in self._plates do
		if not seen[model] then
			self:_clear(model)
		end
	end
end

function UnitStatusController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "UnitStatusHud"
	folder.Parent = player:WaitForChild("PlayerGui")
	self._folder = folder
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= REFRESH_SECONDS then
			self._clock = 0
			self:_refresh()
		end
	end)
end

function UnitStatusController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	for model in self._plates do
		self:_clear(model)
	end
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return UnitStatusController
