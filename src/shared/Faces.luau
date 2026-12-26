--!strict

-- The two typefaces of the game, for its screens and for the signs in its world. Both
-- are Google fonts under the Open Font License that Roblox itself publishes.
local LONDRINA = "rbxassetid://113086061264643"
local BARLOW = "rbxassetid://12187372847"

return table.freeze({
	-- A kaiju shouts.
	Shout = Font.new(LONDRINA, Enum.FontWeight.Heavy),
	Plate = Font.new(BARLOW, Enum.FontWeight.Heavy),
	Strong = Font.new(BARLOW, Enum.FontWeight.ExtraBold),
	Body = Font.new(BARLOW, Enum.FontWeight.Bold),
})
