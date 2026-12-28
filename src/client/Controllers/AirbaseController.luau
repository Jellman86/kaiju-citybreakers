--!strict

-- Shows both sides what an airbase is worth: a sign over its hangar, a shaft of light and a
-- label on the screen for whoever has something to do there, and word of it changing hands. A
-- commander takes the one of their city to fly its planes. The kaiju smashes a hangar that
-- planes come from. How it is taken is the server's (AirbaseService), and the ring to stand in
-- is with the other rings (CaptureMarkerController).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local AirbaseContract = require(ReplicatedStorage.Shared.AirbaseContract)
local BuildingSign = require(script.Parent.Parent.World.BuildingSign)
local CityState = require(ReplicatedStorage.Shared.World.CityState)
local CoreShield = require(ReplicatedStorage.Shared.CoreShield)
local EconomyContract = require(ReplicatedStorage.Shared.EconomyContract)
local FirstRoundStage = require(script.Parent.Parent.FirstRoundStage)
local LastStandRules = require(ReplicatedStorage.Shared.LastStandRules)
local Look = require(script.Parent.Parent.Look)
local MarkerLayer = require(script.Parent.Parent.MarkerLayer)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local SkyShaft = require(script.Parent.Parent.World.SkyShaft)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local player = Players.LocalPlayer
local ATTRIBUTE = AirbaseContract.Attribute

local STEP_SECONDS = 0.2
-- Its own city lies right beside it. A kaiju is told of those it could soon be at.
local COMMANDER_REACH, KAIJU_REACH = 1700, 1000
-- Closer than this the thing itself says it.
local LABEL_FROM = 60
local SHAFT_HEIGHT, SHAFT_FOOT, SHAFT_TOP = 420, 20, 50
local SHAFT_STRENGTH = 0.4
local FLAT = Vector3.new(1, 0, 1)

type Side = "Human" | "Kaiju"
type Base = {
	plan: WorldPlan.Airbase,
	record: Instance,
	hall: Vector3,
	sign: Model,
	shafts: { [Side]: SkyShaft.Shaft },
	-- Who can fly from it, as far as this screen has been told.
	wasOpen: boolean,
	connection: RBXScriptConnection,
}

local AirbaseController = {}
AirbaseController.__index = AirbaseController

function AirbaseController.new(intelController: any)
	return setmetatable({
		_intel = intelController,
		_bases = {} :: { [Instance]: Base },
		_folder = nil :: Folder?,
		_connections = {} :: { RBXScriptConnection },
		_clock = 0,
	}, AirbaseController)
end

local function isOpen(record: Instance): boolean
	return record:GetAttribute(ATTRIBUTE.Open) == true
end

local function isOn(): boolean
	return player:GetAttribute("RoundActive") == true and not LastStandRules.IsOn()
end

function AirbaseController:_add(record: Instance)
	local plan = WorldPlan.AirbaseOf(record.Name)
	local folder = self._folder
	if not plan or not folder or self._bases[record] then
		return
	end
	local field = WorldPlan.Airfield
	local at = if plan.region == WorldPlan.Island.id then field.hangar else field.dock
	local hall = plan.frame * CFrame.new(at)
	self._bases[record] = {
		plan = plan,
		record = record,
		hall = hall.Position,
		sign = BuildingSign.Build(BuildingSign.Airbase, hall, 1, folder),
		shafts = {},
		wasOpen = isOpen(record),
		connection = record:GetAttributeChangedSignal(ATTRIBUTE.Open):Connect(function()
			self:_turn(record)
		end),
	}
end

-- Taken by a commander, in the middle of a round. A new round shuts all of them again, and
-- the last stand opens one by itself, which nobody has to be told as well.
function AirbaseController:_turn(record: Instance)
	local base = self._bases[record]
	local now = isOpen(record)
	if not base or base.wasOpen == now then
		return
	end
	base.wasOpen = now
	if now and isOn() then
		self._intel:Airbase("Taken", base.plan.cityId)
	end
end

function AirbaseController:_remove(record: Instance)
	local base = self._bases[record]
	if not base then
		return
	end
	self._bases[record] = nil
	base.connection:Disconnect()
	base.sign:Destroy()
	for _, shaft in base.shafts do
		shaft.Destroy()
	end
	-- It goes when the hangar has been smashed, and else only between rounds.
	if isOn() and CityState.GetFolder():GetAttribute(base.plan.hangar) then
		self._intel:Airbase("Smashed", base.plan.cityId)
	end
end

local function shaftOf(base: Base, side: Side, parent: Instance): SkyShaft.Shaft
	local shaft = base.shafts[side]
	if not shaft then
		shaft = SkyShaft.new(
			"AirbaseBeam",
			parent,
			if side == "Human" then Look.Color.Yellow else Look.Color.Red,
			SHAFT_HEIGHT,
			SHAFT_FOOT,
			SHAFT_TOP
		)
		shaft.Place(if side == "Human" then base.plan.gate else base.hall)
		base.shafts[side] = shaft
	end
	return shaft
end

-- Whether there is something to do at this one for whoever sits here.
local function isWanted(base: Base, side: Side, cityId: any): boolean
	if side == "Human" then
		return base.plan.cityId == cityId and not isOpen(base.record)
	end
	return isOpen(base.record)
end

function AirbaseController:_step()
	local role = PlayerRole.Get(player)
	local side: Side? = if role == PlayerRole.Human
		then "Human"
		elseif role == PlayerRole.Kaiju then "Kaiju"
		else nil
	local character = player.Character
	local folder = self._folder
	local from = if character then character:GetPivot().Position else nil
	-- Nothing it does in a city gets through before it has evolved once.
	local mayAct = side ~= "Kaiju"
		or not CoreShield.IsYoung(
			player:GetAttribute(EconomyContract.PlayerAttribute.EvolutionLevel)
		)
	local cityId = player:GetAttribute("AssignedCityId")
	local nearest: Base? = nil
	local shortest = if side == "Kaiju" then KAIJU_REACH else COMMANDER_REACH
	for _, base in self._bases do
		local wants = side ~= nil
			and from ~= nil
			and folder ~= nil
			and mayAct
			and isOn()
			and FirstRoundStage.Shows("Sites")
			and isWanted(base, side, cityId)
		local away = if from then ((base.hall - from) * FLAT).Magnitude else math.huge
		for of, shaft in base.shafts do
			if not wants or of ~= side then
				shaft.Hide()
			end
		end
		if
			wants
			and side
			and folder
			and away < (if side == "Kaiju" then KAIJU_REACH else COMMANDER_REACH)
		then
			shaftOf(base, side, folder).Show(SHAFT_STRENGTH * math.clamp((away - 70) / 160, 0, 1))
			if away < shortest then
				nearest, shortest = base, away
			end
		elseif side and base.shafts[side] then
			base.shafts[side].Hide()
		end
	end
	if not nearest or shortest < LABEL_FROM or player:GetAttribute("PlacingGun") == true then
		MarkerLayer.Hide("Airbase")
		return
	end
	local progress = nearest.record:GetAttribute(ATTRIBUTE.Progress)
	local taking = type(progress) == "number" and progress > 0
	MarkerLayer.Show("Airbase", {
		world = (if side == "Human" then nearest.plan.gate else nearest.hall)
			+ Vector3.new(0, 30, 0),
		-- What it is worth, not only what it is.
		text = if side == "Kaiju"
			then "SMASH THE HANGAR"
			elseif taking then `AIRBASE {math.floor((progress :: number) * 100)}%`
			else "AIRBASE: GET PLANES",
		color = if side == "Kaiju" then Look.Color.Red else Look.Color.Yellow,
		icon = "Strike",
		priority = MarkerLayer.Priority.Site,
		distance = shortest,
	})
end

function AirbaseController:Start()
	local folder = Instance.new("Folder")
	folder.Name = "AirbaseSigns"
	folder.Parent = workspace
	self._folder = folder
	task.spawn(function()
		local records = ReplicatedStorage:WaitForChild(AirbaseContract.FolderName)
		table.insert(
			self._connections,
			records.ChildAdded:Connect(function(record)
				self:_add(record)
			end)
		)
		table.insert(
			self._connections,
			records.ChildRemoved:Connect(function(record)
				self:_remove(record)
			end)
		)
		for _, record in records:GetChildren() do
			self:_add(record)
		end
		table.insert(
			self._connections,
			RunService.Heartbeat:Connect(function(dt)
				self._clock += dt
				if self._clock >= STEP_SECONDS then
					self._clock = 0
					self:_step()
				end
			end)
		)
	end)
end

function AirbaseController:Destroy()
	for _, connection in self._connections do
		connection:Disconnect()
	end
	table.clear(self._connections)
	for record in table.clone(self._bases) do
		self._bases[record].connection:Disconnect()
		self._bases[record] = nil
	end
	MarkerLayer.Hide("Airbase")
	if self._folder then
		self._folder:Destroy()
		self._folder = nil
	end
end

return AirbaseController
