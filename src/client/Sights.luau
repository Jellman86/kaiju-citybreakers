--!strict

-- Whether a commander is taking careful aim: holding L2, LT or the right mouse
-- button. The camera moves in, the weapon stays up and the sticks slow down.
local Sights = {}

local held = false

function Sights.Set(isHeld: boolean)
	held = isHeld
end

function Sights.Held(): boolean
	return held
end

return table.freeze(Sights)
