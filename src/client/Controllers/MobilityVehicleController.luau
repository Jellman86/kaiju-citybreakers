--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ActionPad = require(script.Parent.Parent.ActionPad)
local Config = require(ReplicatedStorage.Shared.Config)
local Driving = require(script.Parent.Parent.Driving)
local MapRoster = require(ReplicatedStorage.Shared.MapRoster)
local PilotedVehicle = require(script.Parent.Parent.PilotedVehicle)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)
local VehicleDrive = require(ReplicatedStorage.Shared.VehicleDrive)

local KEY = Enum.KeyCode
local player = Players.LocalPlayer

local MobilityVehicleController = {}
MobilityVehicleController.__index = MobilityVehicleController

local BACKING_OFF = 0.4

-- `intel` says what somebody who pulls the trigger should know.
function MobilityVehicleController.new(mobilityRemote: RemoteEvent, intel: any)
	local self = setmetatable({}, MobilityVehicleController)
	self._remote = mobilityRemote
	self._intel = intel
	self._vehicleId = ""
	self._kind = ""
	self._seat = nil :: VehicleSeat?
	self._pad = nil :: any
	self._reversing = false
	self._piloting = false
	self._accumulator = 0
	self._seatRetryAt = 0
	self._connections = {} :: { RBXScriptConnection }
	return self
end

function MobilityVehicleController:_findSeat(id: string): VehicleSeat?
	for _, tagged in CollectionService:GetTagged(VehicleContract.Tag) do
		if tagged:IsA("Model") and tagged:GetAttribute(VehicleContract.Attribute.Id) == id then
			local seat = tagged:FindFirstChild(VehicleContract.Authoring.DriverSeatName, true)
			if seat and seat:IsA("VehicleSeat") then
				return seat
			end
		end
	end
	return nil
end

function MobilityVehicleController:_bind()
	if self._pad then
		return
	end
	local color = ActionPad.Color
	local actions = {} :: { ActionPad.Action }
	local flying = self._kind == "ArcadeHeli"
	if flying then
		table.insert(actions, {
			id = "up",
			label = "UP",
			keys = { KEY.Space },
			pad = { KEY.ButtonA, KEY.ButtonR2 },
			color = color.Move,
		})
		table.insert(actions, {
			id = "down",
			label = "DOWN",
			keys = { KEY.C, KEY.LeftControl },
			pad = { KEY.ButtonL1, KEY.ButtonL2 },
			color = color.Move,
		})
	else
		-- For anyone whose hands expect a racing game.
		table.insert(actions, {
			id = "go",
			label = "GO",
			kind = "Axis",
			pad = { KEY.ButtonR2 },
		})
		table.insert(actions, {
			id = "back",
			label = "BRAKE",
			kind = "Axis",
			pad = { KEY.ButtonL2 },
		})
		if MapRoster.InPlay().id == "moon" then
			table.insert(actions, {
				id = "up",
				label = "KICK",
				keys = { KEY.Space },
				pad = { KEY.ButtonA },
				color = color.Move,
			})
		end
	end
	table.insert(actions, {
		id = "exit",
		label = "GET OUT",
		keys = { KEY.E },
		pad = { KEY.ButtonB },
		color = color.Exit,
		pressed = function()
			if self._vehicleId ~= "" then
				self._remote:FireServer({ action = "exit", vehicleId = self._vehicleId })
			end
		end,
	})
	-- None of these is armed, and somebody who has flown a gunship expects it.
	table.insert(actions, {
		id = "unarmed",
		label = "FIRE",
		keys = { KEY.MouseLeftButton, KEY.F },
		pad = { KEY.ButtonR1 },
		quiet = true,
		pressed = function()
			self._intel:Unarmed()
		end,
	})
	table.insert(actions, {
		id = "drive",
		label = if flying then "FLY" else "DRIVE",
		kind = "Stick",
		pad = { KEY.Thumbstick1 },
	})
	self._pad = ActionPad.Open("Transport", ActionPad.Priority.Seat, actions)
end

function MobilityVehicleController:_unbind()
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
	self._reversing = false
	Driving.SetRacing(false)
	if self._piloting then
		self._piloting = false
		PilotedVehicle.End()
	end
end

-- Throttle, steering and climb, from whatever is in the player's hands.
function MobilityVehicleController:_read(): (number, number, number)
	local pad = self._pad
	local seat = self._seat
	if not pad or not seat then
		return 0, 0, 0
	end
	local stick = Driving.Stick(pad, seat)
	local climb = (if pad:IsDown("up") then 1 else 0) - (if pad:IsDown("down") then 1 else 0)
	local trigger = (tonumber(pad:Value("go")) or 0) - (tonumber(pad:Value("back")) or 0)
	local racing = math.abs(trigger) > 0.05
	Driving.SetRacing(racing)
	if racing then
		return trigger, stick.X, climb
	end
	local wheels = self._kind ~= "ArcadeHeli"
	local throttle, steer, reversing = Driving.Steer(
		stick,
		seat.CFrame.LookVector,
		self._reversing,
		wheels,
		if wheels then 0.5 else nil
	)
	self._reversing = reversing
	if not wheels and throttle < 0 then
		-- On the keys it can back off, but slowly: a flier goes where its nose points.
		throttle *= BACKING_OFF
	end
	return throttle, steer, climb
end

function MobilityVehicleController:_refresh()
	local idRaw = player:GetAttribute("ActiveMobilityVehicleId")
	local kindRaw = player:GetAttribute("ActiveMobilityKind")
	local id = if type(idRaw) == "string" then idRaw else ""
	if id == "" then
		self._vehicleId = ""
		self._kind = ""
		self._seat = nil
		self:_unbind()
		return
	end
	self._vehicleId = id
	self._kind = if type(kindRaw) == "string" then kindRaw else ""
	self._seat = self:_findSeat(id)
	self._seatRetryAt = os.clock() + 0.5
	self:_bind()
	self:_takeWheel()
end

-- The vehicle itself moves on this device; see PilotedVehicle.
function MobilityVehicleController:_takeWheel()
	local seat = self._seat
	local vehicle = seat and seat:FindFirstAncestorOfClass("Model")
	if not vehicle then
		return
	end
	local flying = self._kind == "ArcadeHeli"
	self._piloting = true
	PilotedVehicle.Begin(vehicle, {
		kind = if flying then "Copter" else "Buggy",
		speed = if flying then VehicleDrive.CopterSpeed else VehicleDrive.BuggySpeed,
	}, function()
		local throttle, steer, climb = self:_read()
		return {
			throttle = throttle,
			steer = steer,
			climb = climb,
			move = Vector3.zero,
			aim = Vector3.zero,
			comesRound = Driving.ComesRound(),
		}
	end)
end

function MobilityVehicleController:Start()
	table.insert(
		self._connections,
		player:GetAttributeChangedSignal("ActiveMobilityVehicleId"):Connect(function()
			self:_refresh()
		end)
	)
	table.insert(
		self._connections,
		-- The two attributes can arrive in either order, and the kind decides which
		-- controls there are.
		player:GetAttributeChangedSignal("ActiveMobilityKind"):Connect(function()
			if
				self._vehicleId ~= ""
				and player:GetAttribute("ActiveMobilityKind") ~= self._kind
			then
				self:_unbind()
				self:_refresh()
			end
		end)
	)
	table.insert(
		self._connections,
		RunService.Heartbeat:Connect(function(dt)
			if self._vehicleId == "" then
				return
			end
			local now = os.clock()
			if not self._seat and now >= self._seatRetryAt then
				self._seatRetryAt = now + 0.5
				self._seat = self:_findSeat(self._vehicleId)
				self:_takeWheel()
			end
			self._accumulator += dt
			local pose = PilotedVehicle.Pose()
			if pose and self._accumulator >= Config.Factories.VehicleControlSendIntervalSeconds then
				self._accumulator %= Config.Factories.VehicleControlSendIntervalSeconds
				self._remote:FireServer({
					action = "input",
					vehicleId = self._vehicleId,
					pose = pose,
				})
			end
		end)
	)
	self:_refresh()
end

function MobilityVehicleController:Destroy()
	self:_unbind()
	for _, conn in self._connections do
		conn:Disconnect()
	end
	table.clear(self._connections)
end

return MobilityVehicleController
