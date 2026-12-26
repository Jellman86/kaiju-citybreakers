--!strict

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ActionPad = require(script.Parent.Parent.ActionPad)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local TurretContract = require(ReplicatedStorage.Shared.TurretContract)

local AIM_SEND_INTERVAL = 0.1
local KEY = Enum.KeyCode
local player = Players.LocalPlayer

local TurretPilotController = {}
TurretPilotController.__index = TurretPilotController

function TurretPilotController.new(turretActionRemote: RemoteEvent, aimController: any)
	local self = setmetatable({}, TurretPilotController)
	self._turretActionRemote = turretActionRemote
	self._aimController = aimController
	self._turretId = ""
	self._muzzle = nil :: BasePart?
	self._pad = nil :: any
	self._accumulator = 0
	self._attrConnection = nil :: RBXScriptConnection?
	self._renderConnection = nil :: RBXScriptConnection?
	return self
end

local function findMuzzle(turretId: string): BasePart?
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		if turret:GetAttribute(TurretContract.Attribute.Id) == turretId then
			local muzzle = turret:FindFirstChild(TurretContract.Rig.MuzzleName)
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

function TurretPilotController:_send(action: string)
	if self._turretId == "" then
		return
	end
	self._turretActionRemote:FireServer({
		action = action,
		turretId = self._turretId,
		aimDirection = self:_aim(),
		aimPoint = self._aimController:GetAimPoint(),
	})
end

function TurretPilotController:_bind()
	if self._pad then
		return
	end
	self._pad = ActionPad.Open("Gun", ActionPad.Priority.Seat, {
		{
			id = "fire",
			label = "FIRE",
			keys = { KEY.MouseLeftButton, KEY.F },
			pad = { KEY.ButtonR2 },
			color = ActionPad.Color.Fire,
			pressed = function()
				self:_send("pilotFire")
			end,
		},
		{
			id = "exit",
			label = "GET OFF",
			keys = { KEY.E },
			pad = { KEY.ButtonB },
			color = ActionPad.Color.Exit,
			pressed = function()
				self:_send("pilotExit")
			end,
		},
		{
			id = "aim",
			label = "AIM",
			kind = "Stick",
			pad = { KEY.Thumbstick2 },
		},
	})
end

function TurretPilotController:_unbind()
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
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
			-- Always, even with the trigger up: missiles already in the air follow
			-- the sights. Holding it down keeps firing, and the server sets the pace.
			self:_send(if self._pad and self._pad:IsDown("fire") then "pilotFire" else "pilotAim")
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
