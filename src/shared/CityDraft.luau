--!strict

-- Deals out the cities of a round: which are in play, and whose is whose. Whoever
-- asked for a city gets it, unless somebody else drew it first. Plain values in and
-- out, so the rules can be tested outside Roblox.
local CityDraft = {}

export type Deal = {
	-- The cities in play.
	active: { string },
	-- One for each commander, in the order they came in.
	assigned: { string },
}

-- `order` is every city of the map, `wishes` one entry for each commander ("" for no
-- wish), and `spare` how many cities to play with when there are no commanders.
-- `pick` is given a number and says which one of that many it is to be.
function CityDraft.Deal(
	order: { string },
	wishes: { string },
	spare: number,
	rotation: number,
	pick: (count: number) -> number
): Deal
	local count = math.clamp(if #wishes > 0 then #wishes else spare, 1, #order)
	local active = {} :: { string }
	local assigned = {} :: { [number]: string }
	for _, cityId in order do
		local claims = {} :: { number }
		for index, wish in wishes do
			if wish == cityId then
				table.insert(claims, index)
			end
		end
		if #claims > 0 and #active < count then
			assigned[claims[math.clamp(pick(#claims), 1, #claims)]] = cityId
			table.insert(active, cityId)
		end
	end
	-- The rest take turns, so short-handed rounds see them all.
	local free = {} :: { string }
	for offset = 1, #order do
		local cityId = order[(offset + rotation - 1) % #order + 1]
		if #active < count and not table.find(active, cityId) then
			table.insert(active, cityId)
			table.insert(free, cityId)
		end
	end
	local dealt = {} :: { string }
	for index in wishes do
		local cityId = assigned[index]
		if not cityId then
			cityId = table.remove(free, 1) or active[(index - 1) % #active + 1]
		end
		dealt[index] = cityId
	end
	return { active = active, assigned = dealt }
end

return table.freeze(CityDraft)
