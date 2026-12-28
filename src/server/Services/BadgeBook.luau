--!strict

-- The game's badges on Roblox, and which of them a round is worth. BadgeKeeper gives them out.
-- Three for each side and four for anybody, so that neither side is the one to collect with.
-- Each is something to do in a round or two, on your own as well as with others.
local BadgeBook = {}

export type Key =
	"First"
	| "Saved"
	| "Smashed"
	| "Grown"
	| "Pilot"
	| "Climber"
	| "Nest"
	| "Treasure"
	| "Deep"
	| "Moon"

-- Their numbers on Roblox, in the order they are shown there. What they are called, and what
-- they say, is only there (docs/STORE_LISTING.md). One with a 0 has not been made yet.
BadgeBook.Ids = table.freeze({
	First = 0,
	Saved = 0,
	Smashed = 0,
	Grown = 0,
	Pilot = 0,
	Climber = 0,
	Nest = 0,
	Treasure = 0,
	Deep = 0,
	Moon = 0,
} :: { [Key]: number })

-- For playing on another map than the first.
local OF_MAP: { [string]: Key } = table.freeze({ deep = "Deep", moon = "Moon" })

-- What somebody who played a round to its end has earned by it.
function BadgeBook.ForRound(isKaiju: boolean, kaijuWon: boolean, map: string): { Key }
	local earned = { "First" } :: { Key }
	if isKaiju == kaijuWon then
		table.insert(earned, if isKaiju then "Smashed" else "Saved")
	end
	if OF_MAP[map] then
		table.insert(earned, OF_MAP[map])
	end
	return earned
end

function BadgeBook.Made(): { number }
	local made = {}
	for _, id in BadgeBook.Ids do
		if id > 0 then
			table.insert(made, id)
		end
	end
	return made
end

function BadgeBook.KeyOf(id: number): Key?
	for key, other in BadgeBook.Ids do
		if other == id and id > 0 then
			return key
		end
	end
	return nil
end

return table.freeze(BadgeBook)
