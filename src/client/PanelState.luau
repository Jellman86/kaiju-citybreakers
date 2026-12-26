--!strict

-- Whether a panel that needs the pointer is open. While one is, the mouse is free,
-- the camera and the sights stand still and the world's own prompts step aside.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RespawnRules = require(ReplicatedStorage.Shared.RespawnRules)

local player = Players.LocalPlayer

local PanelState = {}

-- One press of a button should not close a panel and also do what the button does
-- in the world, whichever of the two hears it first.
local CLOSING_SECONDS = 0.15
local closedAt = -math.huge

PanelState.Attribute = table.freeze({
	Menu = "MenuOpen",
	Map = "MapOpen",
	Shop = "ShopOpen",
	Tutorial = "TutorialOpen",
	Play = "PlayOpen",
})

-- The evolution cards are up. They take no pointer, but on a touch screen they need
-- the guide's corner.
PanelState.CardsUp = "EvolutionCardsUp"
-- A kaiju's own evolution has the whole screen for a moment (EvolveScene).
PanelState.Scene = "EvolveScene"
-- A line of news is across the top, which on a phone is most of the way across.
PanelState.Notice = "NoticeUp"

function PanelState.IsOpen(): boolean
	for _, attribute in PanelState.Attribute do
		if player:GetAttribute(attribute) == true then
			return true
		end
	end
	return false
end

function PanelState.Set(attribute: string, open: boolean)
	if not open and player:GetAttribute(attribute) == true then
		closedAt = os.clock()
	end
	player:SetAttribute(attribute, open)
end

-- Whether this commander is out of the fight and waiting to come back.
function PanelState.IsDown(): boolean
	return player:GetAttribute(RespawnRules.Attribute) ~= nil
end

-- Whether buttons belong to a panel, or to the choice of a new city, right now.
function PanelState.TakesInput(): boolean
	return PanelState.IsOpen()
		or os.clock() - closedAt < CLOSING_SECONDS
		or player:GetAttribute("NeedsEvacuation") == true
		or PanelState.IsDown()
end

function PanelState.OnChanged(callback: () -> ()): { RBXScriptConnection }
	local connections = {}
	for _, attribute in PanelState.Attribute do
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(callback))
	end
	return connections
end

return table.freeze(PanelState)
