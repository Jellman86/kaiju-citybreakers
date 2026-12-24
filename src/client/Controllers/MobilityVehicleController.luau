--!strict

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PanelState = require(script.Parent.Parent.PanelState)
local TouchButtons = require(script.Parent.Parent.TouchButtons)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local ACTION_UP = "HeliClimb"
local ACTION_DOWN = "HeliDescend"
local ACTION_EXIT = "MobilityExit"
-- Above Roblox's own jump and vehicle-seat bindings, which share these keys.
local SEAT_PRIORITY = Enum.ContextActionPriority.High.Value
local player = Players.LocalPlayer

local MobilityVehicleController = {}
MobilityVehicleController.__index = MobilityVehicleController

function MobilityVehicleController.new(mobilityRemote: RemoteEvent)
	local self = setmetatable({}, MobilityVehicleController)
	self._remote = mobilityRemote
	self._vehicleId = ""
	self._kind = ""
	self._seat = nil :: VehicleSeat?
	self._climb = 0
	self._held = {} :: { [string]: boolean }
	self._bound = false
	self._releaseButtons = nil :: (() -> ())?
	self._accumulator = 0
	self._seatRetryAt = 0
	self._lastThrottle = 0
	self._lastSteer = 0
	self._lastClimb = 0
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

-- A thumb that slides on a held button reports Change, which is not letting go.
function MobilityVehicleController:_hold(which: string, state: Enum.UserInputState)
	if state == Enum.UserInputState.Begin then
		self._held[which] = true
	elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
		self._held[which] = nil
	end
	self._climb = (if self._held.up then 1 else 0) - (if self._held.down then 1 else 0)
end

function MobilityVehicleController:_bind()
	if self._bound then
		return
	end
	self._bound = true
	ContextActionService:BindActionAtPriority(ACTION_EXIT, function(_name, state)
		if
			state == Enum.UserInputState.Begin
			and self._vehicleId ~= ""
			and not PanelState.TakesInput()
		then
			self._remote:FireServer({ action = "exit", vehicleId = self._vehicleId })
		end
		return Enum.ContextActionResult.Sink
	end, true, SEAT_PRIORITY, Enum.KeyCode.E, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle(ACTION_EXIT, "EXIT")
	local buttons = { { action = ACTION_EXIT, color = TouchButtons.Color.Exit } }

	if self._kind == "ArcadeHeli" then
		ContextActionService:BindActionAtPriority(ACTION_UP, function(_name, state)
			self:_hold("up", state)
			return Enum.ContextActionResult.Sink
		end, true, SEAT_PRIORITY, Enum.KeyCode.Space, Enum.KeyCode.ButtonA)
		ContextActionService:SetTitle(ACTION_UP, "UP")

		ContextActionService:BindActionAtPriority(ACTION_DOWN, function(_name, state)
			self:_hold("down", state)
			return Enum.ContextActionResult.Sink
		end, true, SEAT_PRIORITY, Enum.KeyCode.LeftControl, Enum.KeyCode.C, Enum.KeyCode.ButtonL1)
		ContextActionService:SetTitle(ACTION_DOWN, "DOWN")
		buttons = {
			{ action = ACTION_DOWN, color = TouchButtons.Color.Move },
			{ action = ACTION_UP, color = TouchButtons.Color.Move },
			{ action = ACTION_EXIT, color = TouchButtons.Color.Exit },
		}
	end
	self._releaseButtons = TouchButtons.Arrange(buttons)
end

function MobilityVehicleController:_unbind()
	if not self._bound then
		return
	end
	self._bound = false
	self._climb = 0
	table.clear(self._held)
	if self._releaseButtons then
		self._releaseButtons()
		self._releaseButtons = nil
	end
	ContextActionService:UnbindAction(ACTION_EXIT)
	ContextActionService:UnbindAction(ACTION_UP)
	ContextActionService:UnbindAction(ACTION_DOWN)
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
	self._lastThrottle = 0
	self._lastSteer = 0
	self._lastClimb = 0
	self:_bind()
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
			end
			local throttle = if self._seat then self._seat.ThrottleFloat else 0
			local steer = if self._seat then self._seat.SteerFloat else 0
			local changed = throttle ~= self._lastThrottle
				or steer ~= self._lastSteer
				or self._climb ~= self._lastClimb
			local active = throttle ~= 0 or steer ~= 0 or self._climb ~= 0
			self._accumulator += dt
			if changed or (active and self._accumulator >= 0.25) then
				self._accumulator = 0
				self._lastThrottle = throttle
				self._lastSteer = steer
				self._lastClimb = self._climb
				self._remote:FireServer({
					action = "input",
					vehicleId = self._vehicleId,
					throttle = throttle,
					steer = steer,
					altitude = self._climb,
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
