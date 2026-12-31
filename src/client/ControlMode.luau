--!strict

-- What the local player is currently operating, read from the attributes the
-- server sets when it hands over a seat.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local JetContract = require(ReplicatedStorage.Shared.JetContract)
local VehicleContract = require(ReplicatedStorage.Shared.VehicleContract)

local player = Players.LocalPlayer

export type Mode = "OnFoot" | "Tank" | "Mobility" | "Turret"

local ControlMode = {}

ControlMode.Attributes = table.freeze({
	Tank = "ActiveVehicleId",
	Mobility = "ActiveMobilityVehicleId",
	Turret = "ActiveTurretId",
})

local function held(attribute: string): string?
	local id = player:GetAttribute(attribute)
	return if type(id) == "string" and id ~= "" then id else nil
end

function ControlMode.Get(): (Mode, string)
	local turret = held(ControlMode.Attributes.Turret)
	if turret then
		return "Turret", turret
	end
	local tank = held(ControlMode.Attributes.Tank)
	if tank then
		return "Tank", tank
	end
	local mobility = held(ControlMode.Attributes.Mobility)
	if mobility then
		return "Mobility", mobility
	end
	return "OnFoot", ""
end

-- Flying a jet counts as "Tank", as everything on the server that asks who is in what goes by
-- the same attribute. It has sights, a view and controls of its own (JetController).
function ControlMode.IsInJet(): boolean
	return held(ControlMode.Attributes.Tank) ~= nil
		and player:GetAttribute(VehicleContract.PlayerKindAttribute) == JetContract.Kind
end

function ControlMode.OnChanged(callback: () -> ()): { RBXScriptConnection }
	local connections = {}
	for _, attribute in ControlMode.Attributes do
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(callback))
	end
	return connections
end

return table.freeze(ControlMode)
