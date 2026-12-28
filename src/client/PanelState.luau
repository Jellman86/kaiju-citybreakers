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
	-- The kaiju waking, before a round (OpeningShotController). It is over
	-- at a press, and that press should do nothing else.
	Opening = "OpeningShot",
})

-- The evolution cards are up. They take no pointer, but on a touch screen they need
-- the guide's corner.
PanelState.CardsUp = "EvolutionCardsUp"
-- A scene has the whole screen for a moment: a kaiju's own evolution (EvolveScene), or
-- the kaiju waking at the start of a round (OpeningShotController).
PanelState.Scene = "EvolveScene"
-- Something is stamped across the screen: what is different about this round, the last minute
-- or who finished it (TwistController), or the last stand (LastStandController). Nothing else
-- is said until it has gone.
PanelState.Stamp = "TwistStamp"
-- A line of news is across the top, which on a phone is most of the way across.
PanelState.Notice = "NoticeUp"
-- What a kaiju is being told in large letters (RampageController): "Trophy" for a commander
-- beaten, "Crushed" for what lay under a tower. Only news that cannot wait is told on top
-- of the first, and on a phone the orders of a pack make way for both.
PanelState.Shout = "RampageShout"
-- This commander is in the kaiju's fist (GrabController). Getting out is all there is to
-- do, so whatever is along the bottom makes room for how.
PanelState.Held = "InTheFist"
-- The results are up, or the end of the round is playing before them. There is nothing
-- left in the world to press.
PanelState.Results = "ResultsUp"

-- `except` is for a panel that asks about the others.
function PanelState.IsOpen(except: string?): boolean
	for _, attribute in PanelState.Attribute do
		if attribute ~= except and player:GetAttribute(attribute) == true then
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

-- The press that closed something may still be on its way to whatever else it does.
function PanelState.JustClosed(): boolean
	return os.clock() - closedAt < CLOSING_SECONDS
end

-- Whether buttons belong to a panel, or to the choice of a new city, right now.
function PanelState.TakesInput(): boolean
	return PanelState.IsOpen()
		or PanelState.JustClosed()
		or player:GetAttribute("NeedsEvacuation") == true
		or PanelState.IsDown()
end

-- Whether a scene, a stamp or the choice of a new city has the middle of the screen. The next
-- stamp waits for that, as they all go in the same place.
function PanelState.IsStageTaken(): boolean
	return player:GetAttribute(PanelState.Scene) == true
		or player:GetAttribute(PanelState.Stamp) == true
		or player:GetAttribute("NeedsEvacuation") == true
end

function PanelState.OnChanged(callback: () -> ()): { RBXScriptConnection }
	local connections = {}
	for _, attribute in PanelState.Attribute do
		table.insert(connections, player:GetAttributeChangedSignal(attribute):Connect(callback))
	end
	return connections
end

return table.freeze(PanelState)
