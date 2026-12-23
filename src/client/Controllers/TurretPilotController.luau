--!strict

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)

local ACTION_FIRE = "TurretPilotFire"
local ACTION_EXIT = "TurretPilotExit"
local AIM_SEND_INTERVAL = 0.1
local player = Players.LocalPlayer

local TurretPilotController = {}
TurretPilotController.__index = TurretPilotController

function TurretPilotController.new(turretActionRemote: RemoteEvent, aimController: any)
	local self = setmetatable({}, TurretPilotController)
	self._turretActionRemote = turretActionRemote
	self._aimController = aimController
	self._turretId = ""
	self._bound = false
	self._accumulator = 0
	self._lastAimDir = nil :: Vector3?
	self._attrConnection = nil :: RBXScriptConnection?
	self._renderConnection = nil :: RBXScriptConnection?
	return self
end

function TurretPilotController:_send(action: string, aimDir: Vector3?)
	if self._turretId == "" then
		return
	end
	local dir = aimDir or self._aimController:GetAimDirection()
	self._lastAimDir = dir
	self._turretActionRemote:FireServer({
		action = action,
		turretId = self._turretId,
		aimDirection = dir,
	})
end

function TurretPilotController:_bind()
	if self._bound then
		return
	end
	self._bound = true
	ContextActionService:BindAction(ACTION_FIRE, function(_name, state)
		if state == Enum.UserInputState.Begin then
			self:_send("pilotFire")
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.UserInputType.MouseButton1, Enum.KeyCode.F, Enum.KeyCode.ButtonR2)
	ContextActionService:SetTitle(ACTION_FIRE, "FIRE")

	ContextActionService:BindAction(ACTION_EXIT, function(_name, state)
		if state == Enum.UserInputState.Begin then
			self:_send("pilotExit")
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.E, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle(ACTION_EXIT, "EXIT")
end

function TurretPilotController:_unbind()
	if not self._bound then
		return
	end
	self._bound = false
	ContextActionService:UnbindAction(ACTION_FIRE)
	ContextActionService:UnbindAction(ACTION_EXIT)
end

function TurretPilotController:_refresh()
	local raw = player:GetAttribute("ActiveTurretId")
	local id = if type(raw) == "string" then raw else ""
	if id == "" or not PlayerRole.IsHuman(player) then
		self._turretId = ""
		self:_unbind()
		return
	end
	self._turretId = id
	self._lastAimDir = nil
	self:_bind()
end

function TurretPilotController:Start()
	self._attrConnection = player:GetAttributeChangedSignal("ActiveTurretId"):Connect(function()
		self:_refresh()
	end)
	self._renderConnection = RunService.Heartbeat:Connect(function(dt)
		if self._turretId == "" then
			return
		end
		self._accumulator += dt
		if self._accumulator >= AIM_SEND_INTERVAL then
			self._accumulator %= AIM_SEND_INTERVAL
			local dir = self._aimController:GetAimDirection()
			if not self._lastAimDir or self._lastAimDir:Dot(dir) < 0.9994 then
				self:_send("pilotAim", dir)
			end
		end
	end)
	self:_refresh()
end

function TurretPilotController:Destroy()
	self:_unbind()
	if self._attrConnection then
		self._attrConnection:Disconnect()
		self._attrConnection = nil
	end
	if self._renderConnection then
		self._renderConnection:Disconnect()
		self._renderConnection = nil
	end
end

return TurretPilotController
