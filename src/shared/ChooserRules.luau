--!strict

-- What the PLAY pad asks, and in which order.
--
-- Four questions stood between a new player and their first game. The first time on a
-- visit it asks only for a side, with the map and the mode already set and one button to
-- change them. And no question is ever asked that has only one answer. Plain values in
-- and out; the server checks whatever comes of it (init.server).
local ChooserRules = {}

export type Step = "Map" | "Mode" | "Side" | "Kaiju" | "City"

-- `kaiju` and `cities` are how many there are to pick from on that map.
function ChooserRules.Steps(side: string, kaiju: number, cities: number): { Step }
	local steps = { "Map", "Mode", "Side" } :: { Step }
	if side == "Kaiju" and kaiju > 1 then
		table.insert(steps, "Kaiju")
	elseif side ~= "Kaiju" and cities > 1 then
		table.insert(steps, "City")
	end
	return steps
end

-- Nothing when that was the last one.
function ChooserRules.After(steps: { Step }, step: Step): Step?
	return steps[(table.find(steps, step) or #steps) + 1]
end

-- Nothing for the first one.
function ChooserRules.Before(steps: { Step }, step: Step): Step?
	return steps[(table.find(steps, step) or #steps) - 1]
end

-- What to set for somebody who has not been asked: whatever most of the others have
-- voted for, otherwise the first that is ready to be played on, otherwise `usual`.
-- `ids` is everything there is, in the order it is shown.
function ChooserRules.Suggest(
	ids: { string },
	votes: { any },
	isReady: (id: string) -> boolean,
	usual: string
): string
	local best, most, bestIsReady = nil :: string?, 0, false
	for _, id in ids do
		local count = 0
		for _, vote in votes do
			count += if vote == id then 1 else 0
		end
		local ready = isReady(id)
		if count > most or (count == most and ready and not bestIsReady) then
			best, most, bestIsReady = id, count, ready
		end
	end
	return best or usual
end

return table.freeze(ChooserRules)
