--!strict

-- Whether a panel that needs the pointer is open. While one is, the mouse is free,
-- the camera and the sights stand still and the world's own prompts step aside.
local Players = game:GetService("Players")

local player = Players.LocalPlayer

local PanelState = {}

PanelState.Attribute = table.freeze({
	Menu = "MenuOpen",
	Map = "MapOpen",
	Shop = "ShopOpen",
})

function PanelState.IsOpen(): boolean
	for _, attribute in PanelState.Attribute do
		if player:GetAttribute(attribute) == true then
			return true
		end
	end
	return false
end

function PanelState.OnChanged(callback: () -> ()): { RBXScriptConnection }
	local connections = {}
	for _, attribute in PanelState.Attribute do
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(callback))
	end
	return connections
end

return table.freeze(PanelState)
