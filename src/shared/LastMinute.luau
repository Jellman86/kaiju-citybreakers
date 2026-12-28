--!strict

-- The last minute of a round: everything hits harder. What the kaiju does to a core, a power
-- station or a city that has to come down whole, and whatever is done to the kaiju, counts
-- for more, and the cities' crews lay no more plates (CityHelpService). So whoever is behind
-- has a way back, and whoever is ahead cannot sit it out. Whether it is on is an attribute
-- that only the server writes, and everybody is told once (TwistController).
--
-- It is put on last, after everything else: evolutions, surprises, how good a lone player
-- is, a yellow spot. The most one shot can come to is on a kaiju that has been floored, which
-- feels 2.5 times as much of it (JackpotRules): 3.75 times. What one fall costs it on top of
-- the shots themselves goes from 4% of its health to 6%, as the purse fills no faster.
-- Mines and rams do the same share of its health as ever, times this.
-- Every number is provisional.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LastMinute = {}

LastMinute.Attribute = "LastMinute"
LastMinute.Seconds = 60
LastMinute.Times = 1.5
-- What is stamped across the screen, and for how long.
LastMinute.Stamp = table.freeze({
	title = "LAST MINUTE!",
	line = "EVERYTHING HITS HARDER!",
	icon = "Boom",
	seconds = 3,
})

function LastMinute.IsDue(secondsLeft: number): boolean
	return secondsLeft <= LastMinute.Seconds
end

function LastMinute.IsOn(): boolean
	return ReplicatedStorage:GetAttribute(LastMinute.Attribute) == true
end

-- Only the server says so.
function LastMinute.Set(isOn: boolean)
	if LastMinute.IsOn() ~= isOn then
		ReplicatedStorage:SetAttribute(LastMinute.Attribute, if isOn then true else nil)
	end
end

-- So many times what hurts the kaiju.
function LastMinute.HitTimes(): number
	return if LastMinute.IsOn() then LastMinute.Times else 1
end

-- And what the kaiju does to a building: only to those a round is about, and not what one
-- falling house does to the next. That goes on by itself, and would run through a city.
function LastMinute.BlowTimes(isObjective: boolean, isRipple: boolean): number
	return if isObjective and not isRipple then LastMinute.HitTimes() else 1
end

return table.freeze(LastMinute)
