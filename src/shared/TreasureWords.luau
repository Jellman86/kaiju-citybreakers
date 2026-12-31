--!strict

-- What each treasure is called and what it does, for both sides. Short enough to be read
-- in the middle of a round.
local TreasureRules = require(script.Parent.TreasureRules)

export type Words = { name: string, does: string, icon: string }

local TreasureWords = {}

local WEAPONS: { [string]: Words } = table.freeze({
	Railgun = {
		name = "RAIL GUN",
		does = "Shoots straight through buildings!",
		icon = "Beam",
	},
	Trident = {
		name = "STORM TRIDENT",
		does = "Its lightning jumps from monster to monster!",
		icon = "Pulse",
	},
	RayGun = {
		name = "ALIEN RAY GUN",
		does = "Fires super fast and slows the kaiju down!",
		icon = "Meteor",
	},
})
local POWERS: { [string]: Words } = table.freeze({
	FireFists = { name = "FIRE FISTS", does = "Your smashes explode!", icon = "Fire" },
	StoneSkin = { name = "STONE SKIN", does = "Everything hurts you less!", icon = "Shield" },
	StarHeart = {
		name = "STAR HEART",
		does = "Your special attack hits much harder!",
		icon = "Star",
	},
})
local GIANT: Words = table.freeze({
	name = "GIANT",
	does = "A giant fights for you!",
	icon = "Pack",
})

function TreasureWords.For(placeId: string, side: TreasureRules.Side): Words
	local prizes = TreasureRules.PrizesOf(placeId)
	if side == "Kaiju" then
		return if prizes.power then POWERS[prizes.power] else GIANT
	elseif prizes.weapon then
		return WEAPONS[prizes.weapon]
	end
	return {
		name = TreasureRules.HelperNames[prizes.helper or ""] or "HELPER",
		does = "A robot friend that flies with you and shoots for you!",
		icon = "Shield",
	}
end

return table.freeze(TreasureWords)
