--!strict

-- Health bars out in the world, with one rule for both sides: your own units always
-- have one, and anything else gets one for a few seconds each time it is hurt. So a
-- shot that lands always shows what it did. The kaiju's own and the cores' are at
-- the top of the screen, and buildings crack and lean instead.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Bar = require(script.Parent.Parent.Bar)
local EnemyContract = require(ReplicatedStorage.Shared.EnemyContract)
local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local Look = require(script.Parent.Parent.Look)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)
local UnitContract = require(ReplicatedStorage.Shared.UnitContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local REFRESH_SECONDS = 0.15
local HURT_SECONDS = 5
local OWN_DISTANCE = 420
local HURT_DISTANCE = 700

local DUTY_TEXT: { [string]: string } = table.freeze({
	[VehicleContract.Duty.Repairing] = "REPAIRING",
	[VehicleContract.Duty.Retreating] = "HEADING TO REPAIR",
	[VehicleContract.Duty.Fleeing] = "GETTING AWAY",
})

type Kind = { tag: string, health: string, most: string, height: number, width: number }
local KINDS: { Kind } = table.freeze({
	{
		tag = VehicleContract.Tag,
		health = VehicleContract.Attribute.Health,
		most = VehicleContract.Attribute.MaxHealth,
		height = 13,
		width = 60,
	},
	{
		tag = TurretContract.Tag,
		health = TurretContract.Attribute.Health,
		most = TurretContract.Attribute.MaxHealth,
		height = 21,
		width = 76,
	},
	{
		tag = BroodContract.Tag,
		health = EnemyContract.Attribute.Health,
		most = EnemyContract.Attribute.MaxHealth,
		height = 11,
		width = 60,
	},
	{
		tag = EnemyContract.Tag,
		health = EnemyContract.Attribute.Health,
		most = EnemyContract.Attribute.MaxHealth,
		height = 34,
		width = 90,
	},
}) :: any

local player = Players.LocalPlayer

type Plate = { gui: BillboardGui, bar: Bar.Bar, words: TextLabel }
type Reading = { health: number, hurtAt: number }

local HealthPlateController = {}
HealthPlateController.__index = HealthPlateController

function HealthPlateController.new()
	return setmetatable({
		_plates = {} :: { [Instance]: Plate },
		_readings = {} :: { [Instance]: Reading },
		_connection = nil :: RBXScriptConnection?,
		_playerGui = nil :: Instance?,
		_clock = 0,
	}, HealthPlateController)
end

local function buildPlate(parent: Instance, width: number, height: number): Plate
	local gui = Instance.new("BillboardGui")
	gui.Name = "HealthPlate"
	gui.Size = UDim2.fromOffset(200, 28)
	gui.StudsOffsetWorldSpace = Vector3.new(0, height, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false

	local words = Instance.new("TextLabel")
	words.Name = "Words"
	words.BackgroundTransparency = 1
	words.Size = UDim2.new(1, 0, 0, 15)
	words.FontFace = Look.Face.Strong
	words.TextSize = 15
	words.TextColor3 = Look.Color.White
	Look.Outline(words, 2)
	words.Text = ""
	words.Parent = gui
	local bar = Bar.New(gui, UDim2.new(0.5, -width / 2, 0, 18), UDim2.fromOffset(width, 7))
	gui.Parent = parent
	return { gui = gui, bar = bar, words = words }
end

-- Notes the health, and says whether it went down in the last few seconds.
function HealthPlateController:_isHurt(key: Instance, health: number, now: number): boolean
	local reading = self._readings[key]
	if not reading then
		self._readings[key] = { health = health, hurtAt = -math.huge }
		return false
	end
	if health < reading.health - 0.01 then
		reading.hurtAt = now
	end
	reading.health = health
	return now - reading.hurtAt < HURT_SECONDS
end

function HealthPlateController:_show(
	key: Instance,
	adornee: BasePart,
	width: number,
	height: number,
	share: number,
	words: string
): Plate
	local plate = self._plates[key]
	local fresh = plate == nil
	if not plate then
		plate = buildPlate(self._playerGui :: Instance, width, height)
		self._plates[key] = plate
	end
	if plate.gui.Adornee ~= adornee then
		plate.gui.Adornee = adornee
	end
	-- It comes up full of what is left, and only moves from the next hit on.
	plate.bar.Set(share, Bar.HealthColor(share), fresh)
	if plate.words.Text ~= words then
		plate.words.Text = words
	end
	return plate
end

function HealthPlateController:_refresh()
	local seen = {} :: { [Instance]: boolean }
	local known = {} :: { [Instance]: boolean }
	local camera = Workspace.CurrentCamera
	local now = os.clock()
	if camera and player:GetAttribute("RoundActive") == true then
		local eye = camera.CFrame.Position
		local isHuman = PlayerRole.IsHuman(player)
		local vehicle = player:GetAttribute(VehicleContract.PlayerAttribute)
		local mobility = player:GetAttribute("ActiveMobilityVehicleId")
		local gun = player:GetAttribute("ActiveTurretId")
		for _, kind in KINDS do
			for _, model in CollectionService:GetTagged(kind.tag) do
				local health = model:GetAttribute(kind.health)
				if not model:IsA("Model") or type(health) ~= "number" then
					continue
				end
				known[model] = true
				local hurt = self:_isHurt(model, health, now)
				local mine = isHuman
					and kind.tag == VehicleContract.Tag
					and model:GetAttribute(UnitContract.VehicleAttribute.Owner) == player.UserId
				-- Which is nearly all there is, so nothing else is asked about it.
				if health <= 0 or not (mine or hurt) then
					continue
				end
				local most = model:GetAttribute(kind.most)
				local id = model:GetAttribute(VehicleContract.Attribute.Id)
					or model:GetAttribute(TurretContract.Attribute.Id)
				local root = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
				if
					type(most) ~= "number"
					or not root
					-- Whatever I am in has its bar at the bottom of the screen.
					or (id ~= nil and (id == vehicle or id == mobility or id == gun))
				then
					continue
				end
				local distance = (root.Position - eye).Magnitude
				if (mine and distance < OWN_DISTANCE) or (hurt and distance < HURT_DISTANCE) then
					seen[model] = true
					local duty = if mine
						then model:GetAttribute(VehicleContract.Attribute.Duty)
						else nil
					self:_show(
						model,
						root,
						kind.width,
						kind.height,
						health / math.max(1, most),
						if type(duty) == "string" then DUTY_TEXT[duty] or "" else ""
					)
				end
			end
		end
	end
	for key, plate in self._plates do
		if not seen[key] then
			plate.gui:Destroy()
			self._plates[key] = nil
		end
	end
	for key in self._readings do
		if not known[key] then
			self._readings[key] = nil
		end
	end
end

function HealthPlateController:Start()
	-- Straight into PlayerGui: anything there that is not a gui, such as a folder,
	-- is thrown away with the old character.
	self._playerGui = player:WaitForChild("PlayerGui")
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= REFRESH_SECONDS then
			self._clock = 0
			self:_refresh()
		end
	end)
end

function HealthPlateController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	for _, plate in self._plates do
		plate.gui:Destroy()
	end
	table.clear(self._plates)
end

return HealthPlateController
