--!strict

-- Who finished it, and with what: the last blow to a kaiju, or to the last city. The server
-- writes down who and which kind (LastBlow), and each player reads it as it is for them.
-- Every kind has whole sentences of its own, so that no language has to glue one together
-- (src/localization). Nothing in here decides anything.
local FinishRules = {}

export type Side = "Kaiju" | "City"
export type Finish = {
	-- What was finished.
	side: Side,
	kind: string,
	-- Whoever did it, if that was a player who is still here.
	userId: number?,
	name: string?,
}
type Look = {
	-- To whoever did it.
	you: string?,
	-- To everybody else, with a name in place of %NAME%.
	other: string?,
	-- Nobody in particular did it, or they have left.
	nobody: string,
	-- The same, to a commander: it was their city's doing.
	ours: string?,
}

-- As string.gsub reads it.
local NAME = "%%NAME%%"

-- What a kaiju can be finished with.
local KAIJU = {
	Shot = {
		you = "YOU FINISHED IT WITH ONE LAST SHOT!",
		other = "%NAME% FINISHED IT WITH ONE LAST SHOT!",
		nobody = "ONE LAST SHOT FINISHED IT!",
	},
	-- One of the city's guns, with somebody aiming it.
	Gun = {
		you = "YOU FINISHED IT WITH A CITY GUN!",
		other = "%NAME% FINISHED IT WITH A CITY GUN!",
		nobody = "A CITY GUN FINISHED IT!",
	},
	-- From behind the wheel, or the stick.
	Drive = {
		you = "YOU FINISHED IT FROM A VEHICLE!",
		other = "%NAME% FINISHED IT FROM A VEHICLE!",
		nobody = "A VEHICLE FINISHED IT!",
	},
	Mine = {
		you = "YOU FINISHED IT WITH A MINE!",
		other = "%NAME% FINISHED IT WITH A MINE!",
		nobody = "A MINE FINISHED IT!",
	},
	-- Stuck to its back by somebody who climbed up there.
	Bomb = {
		you = "YOU FINISHED IT WITH A BOMB ON ITS BACK!",
		other = "%NAME% FINISHED IT WITH A BOMB ON ITS BACK!",
		nobody = "A BOMB ON ITS BACK FINISHED IT!",
	},
	Ram = {
		you = "YOU FINISHED IT WITH A RAM!",
		other = "%NAME% FINISHED IT WITH A RAM!",
		nobody = "A RAM FINISHED IT!",
	},
	Strike = {
		you = "YOU FINISHED IT WITH AN AIRSTRIKE!",
		other = "%NAME% FINISHED IT WITH AN AIRSTRIKE!",
		nobody = "AN AIRSTRIKE FINISHED IT!",
	},
	Helper = {
		you = "YOUR ROBOT FRIEND FINISHED IT!",
		other = "%NAME%'S ROBOT FRIEND FINISHED IT!",
		nobody = "A ROBOT FRIEND FINISHED IT!",
	},
	-- By themselves, whoever built them.
	Guns = { nobody = "THE CITY GUNS FINISHED IT!", ours = "YOUR GUNS FINISHED IT!" },
	Units = { nobody = "THE CITY UNITS FINISHED IT!", ours = "YOUR UNITS FINISHED IT!" },
	Rock = { nobody = "A STAR ROCK FINISHED IT!" },
} :: { [string]: Look }

-- And the last city, or its core.
local CITY = {
	Heart = {
		you = "YOU TORE THE HEART OUT OF THE LAST CITY!",
		other = "%NAME% TORE THE HEART OUT OF THE LAST CITY!",
		nobody = "THE KAIJU TORE THE HEART OUT OF THE LAST CITY!",
	},
	Car = {
		you = "YOU FINISHED THE LAST CITY WITH A THROWN CAR!",
		other = "%NAME% FINISHED THE LAST CITY WITH A THROWN CAR!",
		nobody = "THE KAIJU FINISHED THE LAST CITY WITH A THROWN CAR!",
	},
	-- Anything else out of its hand.
	Throw = {
		you = "YOU FINISHED THE LAST CITY WITH A BIG THROW!",
		other = "%NAME% FINISHED THE LAST CITY WITH A BIG THROW!",
		nobody = "THE KAIJU FINISHED THE LAST CITY WITH A BIG THROW!",
	},
	Fists = {
		you = "YOU FINISHED THE LAST CITY WITH FISTS AND FEET!",
		other = "%NAME% FINISHED THE LAST CITY WITH FISTS AND FEET!",
		nobody = "THE KAIJU FINISHED THE LAST CITY WITH FISTS AND FEET!",
	},
	-- One that fell on it, or went off beside it.
	Tower = {
		you = "YOU FINISHED THE LAST CITY WITH A FALLING BUILDING!",
		other = "%NAME% FINISHED THE LAST CITY WITH A FALLING BUILDING!",
		nobody = "THE KAIJU FINISHED THE LAST CITY WITH A FALLING BUILDING!",
	},
	-- Its beam, its rocks, a charge, a landing: whatever it has to wait for.
	Power = {
		you = "YOU FINISHED THE LAST CITY WITH A BIG ATTACK!",
		other = "%NAME% FINISHED THE LAST CITY WITH A BIG ATTACK!",
		nobody = "THE KAIJU FINISHED THE LAST CITY WITH A BIG ATTACK!",
	},
	Pack = {
		you = "YOUR PACK FINISHED THE LAST CITY!",
		other = "%NAME%'S PACK FINISHED THE LAST CITY!",
		nobody = "THE PACK FINISHED THE LAST CITY!",
	},
	Rock = { nobody = "A STAR ROCK FINISHED THE LAST CITY!" },
} :: { [string]: Look }

FinishRules.Looks = table.freeze({ Kaiju = table.freeze(KAIJU), City = table.freeze(CITY) }) :: {
	[Side]: { [string]: Look },
}

-- Nobody's doing, even if somebody owns them.
function FinishRules.IsNobodys(side: Side, kind: string): boolean
	local look = FinishRules.Looks[side][kind]
	return look == nil or look.other == nil
end

-- For whoever has this number, who is a commander or not. Nil if there is nothing to say.
function FinishRules.Words(finish: Finish?, reader: number, isCommander: boolean): string?
	local look = if finish then FinishRules.Looks[finish.side][finish.kind] else nil
	if not finish or not look then
		return nil
	end
	local name, other = finish.name, look.other
	if finish.userId and look.you and finish.userId == reader then
		return look.you
	elseif finish.userId and name and other then
		-- By a function, as a percent sign in a name would mean something to gsub.
		return (string.gsub(other, NAME, function()
			return string.upper(name)
		end))
	end
	return if isCommander and look.ours then look.ours else look.nobody
end

return table.freeze(FinishRules)
