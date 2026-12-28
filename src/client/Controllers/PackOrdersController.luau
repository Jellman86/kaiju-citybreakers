--!strict

-- What the kaiju's young have been told to go for (BroodContract.Order), next to the map for
-- as long as there are any. One press moves on to the next order; it can also be tapped.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ActionPad = require(script.Parent.Parent.ActionPad)
local BroodContract = require(ReplicatedStorage.Shared.BroodContract)
local Buttons = require(script.Parent.Parent.Buttons)
local HudScale = require(script.Parent.Parent.HudScale)
local OrderSwitch = require(script.Parent.Parent.OrderSwitch)
local PanelState = require(script.Parent.Parent.PanelState)
local PlayerRole = require(ReplicatedStorage.Shared.PlayerRole)
local Sfx = require(script.Parent.Parent.Effects.Sfx)

local KEY = Enum.KeyCode
local REFRESH_SECONDS = 0.15
local ORDER = BroodContract.Order
local CHOICES: { OrderSwitch.Choice } = {
	{ id = ORDER.Guns, label = "GUNS", icon = "Cannon" },
	{ id = ORDER.Commanders, label = "PEOPLE", icon = "Person" },
	{ id = ORDER.City, label = "CITY", icon = "City" },
}
-- Against the computer's cities there is nobody to hunt.
local ALONE: { OrderSwitch.Choice } = { CHOICES[1], CHOICES[3] }
local DOING: { [string]: string } = table.freeze({
	Guns = "BREAKING GUNS",
	Commanders = "HUNTING COMMANDERS",
	City = "WRECKING THE CITY",
})
local SEND: { [string]: string } = table.freeze({
	Guns = "SEND PACK AT GUNS",
	Commanders = "HUNT COMMANDERS",
	City = "SEND PACK AT CITY",
})
local player = Players.LocalPlayer

local PackOrdersController = {}
PackOrdersController.__index = PackOrdersController

function PackOrdersController.new(abilityRemote: RemoteEvent)
	return setmetatable({
		_remote = abilityRemote,
		_gui = nil :: ScreenGui?,
		_switch = nil :: OrderSwitch.Switch?,
		_pad = nil :: any,
		_connection = nil :: RBXScriptConnection?,
		_clock = 0,
		-- Shown at once, before the server has said so.
		_asked = nil :: string?,
		_askedAt = 0,
	}, PackOrdersController)
end

local function choices(): { OrderSwitch.Choice }
	for _, other in Players:GetPlayers() do
		if PlayerRole.IsHuman(other) then
			return CHOICES
		end
	end
	return ALONE
end

function PackOrdersController:_order(): string
	if self._asked and os.clock() - self._askedAt < 0.8 then
		return self._asked
	end
	local set = player:GetAttribute(BroodContract.OrderAttribute)
	return if BroodContract.IsOrder(set) then set else ORDER.Guns
end

function PackOrdersController:_give(id: string)
	if id == self:_order() then
		return
	end
	self._asked, self._askedAt = id, os.clock()
	Sfx.Play("Click")
	self._remote:FireServer({ abilityId = "broodOrder", order = id })
	self:_refresh()
end

function PackOrdersController:_refresh()
	local gui, switch = self._gui, self._switch
	if not gui or not switch then
		return
	end
	local alive = (tonumber(player:GetAttribute(BroodContract.PlayerAttribute.Alive)) or 0)
		+ (if player:GetAttribute(BroodContract.PlayerAttribute.Alpha) == true then 1 else 0)
	local shown = PlayerRole.IsKaiju(player)
		and player:GetAttribute("RoundActive") == true
		and alive > 0
		and player:GetAttribute(PanelState.Attribute.Map) ~= true
		and player:GetAttribute(PanelState.CardsUp) ~= true
	-- On a phone there is one place for the two of them.
	gui.Enabled = shown
		and not (HudScale.IsCompact() and player:GetAttribute(PanelState.Shout) ~= nil)
	if shown and not self._pad then
		self._pad = ActionPad.Open("Pack", ActionPad.Priority.OnFoot, {
			{
				id = "packOrder",
				label = "PACK ORDERS",
				keys = { KEY.H },
				pad = { KEY.DPadRight },
				pressed = function()
					self:_give(OrderSwitch.Next(choices(), self:_order()))
				end,
			},
		})
	elseif not shown and self._pad then
		self._pad:Close()
		self._pad = nil
	end
	if not shown then
		switch.Set(nil)
		return
	end
	local order, open = self:_order(), choices()
	self._pad:SetLabel("packOrder", SEND[OrderSwitch.Next(open, order)])
	local device = Buttons.Device()
	switch.Set({
		heading = `{alive} YOUNG {DOING[order]}`,
		choices = open,
		current = order,
		key = if device == "Touch" then nil elseif device == "Gamepad" then KEY.DPadRight else KEY.H,
	})
end

function PackOrdersController:Start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "PackOrdersHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 16
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Enabled = false
	gui.Parent = player:WaitForChild("PlayerGui")
	self._gui = gui
	self._switch = OrderSwitch.New(gui, function(id)
		self:_give(id)
	end)
	self._connection = RunService.Heartbeat:Connect(function(dt)
		self._clock += dt
		if self._clock >= REFRESH_SECONDS then
			self._clock = 0
			self:_refresh()
		end
	end)
end

function PackOrdersController:Destroy()
	if self._connection then
		self._connection:Disconnect()
		self._connection = nil
	end
	if self._pad then
		self._pad:Close()
		self._pad = nil
	end
	if self._gui then
		self._gui:Destroy()
		self._gui = nil
	end
end

return PackOrdersController
