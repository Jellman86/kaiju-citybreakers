--!strict

-- The next round is the default. Whoever played a round to its end and has not asked for
-- anything else by the time the results are over is in the next one, on the side they had, as
-- if they had pressed PLAY AGAIN. LOBBY and CHANGE MAP are how to stay out of it. The server
-- does it, and says on the player beforehand that it will, for the clock to read.
--
-- Nobody is kept in for ever: whoever touches nothing goes back to the lobby in the middle of
-- a round (Config.Round.IdleLeaveSeconds). Their own device sees to that, so the server has a
-- look of its own: not one sign of life in a whole round, and they are not taken along.
local GoOn = {}

export type Side = "Kaiju" | "Commander"

-- On a player, while the results are up: they are in the next round unless they say so.
GoOn.Attribute = "GoesOn"
-- On ReplicatedStorage, for tests that send everybody back to the lobby themselves.
GoOn.OffAttribute = "GoOnOff"

-- Which side somebody is on who has pressed nothing. `swapsTo` is what the one other player
-- there was has asked for with SWAP SIDES: they change places, as nobody has said no to it.
function GoOn.Side(own: Side, swapsTo: Side?): Side
	if swapsTo == own then
		return if own == "Kaiju" then "Commander" else "Kaiju"
	end
	return own
end

return table.freeze(GoOn)
