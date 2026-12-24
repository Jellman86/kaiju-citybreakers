--!strict

local CollectionService = game:GetService("CollectionService")
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TouchButtons = require(script.Parent.Parent.TouchButtons)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

local ACTION_FIRE = "TurretPilotFire"
local ACTION_EXIT = "TurretPilotExit"
local AIM_SEND_INTERVAL = 0.1
-- Above Roblox's own jump and vehicle-seat bindings, which share these keys.
local SEAT_PRIORITY = Enum.ContextActionPriority.High.Value
local player = Players.LocalPlayer

local TurretPilotController = {}
TurretPilotController.__index = TurretPilotController

function TurretPilotController.new(turretActionRemote: RemoteEvent, aimController: any)
	local self = setmetatable({}, TurretPilotController)
	self._turretActionRemote = turretActionRemote
	self._aimController = aimController
	self._turretId = ""
	self._muzzle = nil :: BasePart?
	self._releaseButtons = nil :: (() -> ())?
	self._firing = false
	self._bound = false
	self._accumulator = 0
	self._lastAimDir = nil :: Vector3?
	self._attrConnection = nil :: RBXScriptConnection?
	self._renderConnection = nil :: RBXScriptConnection?
	return self
end

local function findMuzzle(turretId: string): BasePart?
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		if turret:GetAttribute(TurretContract.Attribute.Id) == turretId then
			local muzzle = turret:FindFirstChild("Muzzle", true)
			return if muzzle and muzzle:IsA("BasePart") then muzzle else nil
		end
	end
	return nil
end

-- Aim from the gun rather than the gunner, so shells go where the reticle is.
function TurretPilotController:_aim(): Vector3
	local muzzle = self._muzzle
	return self._aimController:GetAimDirectionFrom(if muzzle then muzzle.Position else nil)
end

function TurretPilotController:_send(action: string, aimDir: Vector3?)
	if self._turretId == "" then
		return
	end
	local dir = aimDir or self:_aim()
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
	ContextActionService:BindActionAtPriority(
		ACTION_FIRE,
		function(_name, state)
			-- A trigger, or a thumb that slides, also reports Change while held.
			if state == Enum.UserInputState.Begin and not PanelState.TakesInput() then
				self._firing = true
				self:_send("pilotFire")
			elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
				self._firing = false
			end
			return Enum.ContextActionResult.Sink
		end,
		true,
		SEAT_PRIORITY,
		Enum.UserInputType.MouseButton1,
		Enum.KeyCode.F,
		Enum.KeyCode.ButtonR2
	)
	ContextActionService:SetTitle(ACTION_FIRE, "FIRE")

	ContextActionService:BindActionAtPriority(ACTION_EXIT, function(_name, state)
		if state == Enum.UserInputState.Begin and not PanelState.TakesInput() then
			self:_send("pilotExit")
		end
		return Enum.ContextActionResult.Sink
	end, true, SEAT_PRIORITY, Enum.KeyCode.E, Enum.KeyCode.ButtonB)
	ContextActionService:SetTitle(ACTION_EXIT, "EXIT")
	self._releaseButtons = TouchButtons.Arrange({
		{ action = ACTION_FIRE, color = TouchButtons.Color.Fire },
		{ action = ACTION_EXIT, color = TouchButtons.Color.Exit },
	})
end

function TurretPilotController:_unbind()
	if not self._bound then
		return
	end
	self._bound = false
	self._firing = false
	if self._releaseButtons then
		self._releaseButtons()
		self._releaseButtons = nil
	end
	ContextActionService:UnbindAction(ACTION_FIRE)
	ContextActionService:UnbindAction(ACTION_EXIT)
end

function TurretPilotController:_refresh()
	local raw = player:GetAttribute("ActiveTurretId")
	local id = if type(raw) == "string" then raw else ""
	if id == "" or not PlayerRole.IsHuman(player) then
		self._turretId = ""
		self._muzzle = nil
		self:_unbind()
		return
	end
	self._turretId = id
	self._lastAimDir = nil
	self._muzzle = findMuzzle(id)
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
			local dir = self:_aim()
			if self._firing then
				-- Holding the trigger keeps firing; the server sets the pace.
				self:_send("pilotFire", dir)
			elseif not self._lastAimDir or self._lastAimDir:Dot(dir) < 0.9994 then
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
