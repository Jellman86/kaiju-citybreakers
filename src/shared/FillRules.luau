--!strict

-- Whether the computer holds a city as well as the players. With one commander there was one
-- city: the kaiju went straight there and the round was over in five minutes. One more, on top
-- of theirs, gives it somewhere else to go and them time to build. Players vote for it on the
-- PLAY pad, as a question of its own (ChooserRules); unless most would rather not, it is there.
-- How much each such city adds to the kaiju comes from tools/balance/fill.luau. Provisional: no
-- person has played with any of it.
local FillRules = {}

export type Choice = {
	id: string,
	-- As it reads on its card, and what it means.
	name: string,
	detail: string,
}

-- What a player has voted for in the coming round. Nothing until they press it.
FillRules.VoteAttribute = "FillVote"
-- On ReplicatedStorage: what it is while nobody votes, which is what it was last time.
FillRules.UsualAttribute = "FillUsual"

local COMPUTER: Choice = table.freeze({
	id = "computer",
	name = "COMPUTER PLAYS TOO",
	detail = "The computer holds one more city, so games last longer.",
})
local NOBODY: Choice = table.freeze({
	id = "nobody",
	name = "ONLY PLAYERS",
	detail = "Only cities with a commander are in the game, so it is shorter.",
})

FillRules.Order = table.freeze({ COMPUTER, NOBODY }) :: { Choice }
FillRules.Default = COMPUTER

-- How many cities the computer holds beside those of the players, and how many there can be.
local EXTRA, MOST = 1, 4
-- What one of them is worth, next to a player's own, when the kaiju's health is worked out.
local WEIGHS = 0.25
-- A city is never built more solidly than with this many of them (CoreShield), once there is
-- more than one.
local SOLID = 2

function FillRules.Find(id: any): Choice?
	for _, choice in FillRules.Order do
		if choice.id == id then
			return choice
		end
	end
	return nil
end

-- How many cities there are to be. With no commanders at all the computer has every one, and
-- how many that is, is not decided here.
function FillRules.Cities(commanders: number, id: string): number
	if commanders < 1 or id ~= COMPUTER.id then
		return commanders
	end
	return math.max(commanders, math.min(MOST, commanders + EXTRA))
end

-- Whether it can make a difference: only where there can be a commander, whose city the
-- computer's would stand beside.
function FillRules.Matters(side: any, players: number): boolean
	return side == "Commander" or players > 1
end

-- For how many cities the kaiju is as tough as it is.
function FillRules.HealthCities(commanders: number, cities: number): number
	return if commanders < 1 then cities else commanders + (cities - commanders) * WEIGHS
end

-- As if there were so many cities, when it comes to how much of a blow each one feels.
function FillRules.SolidCities(commanders: number, cities: number): number
	return if commanders < 1 then cities else math.max(commanders, math.min(cities, SOLID))
end

return table.freeze(FillRules)
