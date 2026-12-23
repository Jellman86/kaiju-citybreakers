--!strict

-- Fair shuffle bag for round-by-round Kaiju role selection. Every eligible
-- player receives a turn before anyone repeats; players who opt out of being
-- Kaiju are skipped unless every present candidate has opted out.
local ShuffleBag = {}
ShuffleBag.__index = ShuffleBag

export type Candidate = {
	id: number,
	optOut: boolean,
}

export type ShuffleBagInstance = typeof(setmetatable(
	{} :: {
		_remaining: { [number]: boolean },
		_lastPickedId: number?,
		_rng: Random,
	},
	ShuffleBag
))

function ShuffleBag.new(seed: number?): ShuffleBagInstance
	local self = setmetatable({
		_remaining = {} :: { [number]: boolean },
		_lastPickedId = nil :: number?,
		_rng = if seed then Random.new(seed) else Random.new(),
	}, ShuffleBag)
	return self
end

function ShuffleBag.Draw(self: ShuffleBagInstance, candidates: { Candidate }): (number?, boolean)
	if #candidates == 0 then
		return nil, false
	end
	if #candidates == 1 then
		local only = candidates[1].id
		self._remaining[only] = nil
		self._lastPickedId = only
		return only, false
	end

	local eligible = {} :: { number }
	for _, candidate in candidates do
		if not candidate.optOut then
			table.insert(eligible, candidate.id)
		end
	end

	local usedFallback = false
	if #eligible == 0 then
		usedFallback = true
		for _, candidate in candidates do
			table.insert(eligible, candidate.id)
		end
	end

	local pool = {} :: { number }
	for _, id in eligible do
		if self._remaining[id] then
			table.insert(pool, id)
		end
	end

	if #pool == 0 then
		-- Refill the bag for all eligible players, avoiding an immediate repeat
		-- when more than one eligible player is available.
		for _, id in eligible do
			self._remaining[id] = true
			if #eligible == 1 or id ~= self._lastPickedId then
				table.insert(pool, id)
			end
		end
		if #pool == 0 then
			for _, id in eligible do
				table.insert(pool, id)
			end
		end
	end

	local pickedIndex = self._rng:NextInteger(1, #pool)
	local pickedId = pool[pickedIndex]
	self._remaining[pickedId] = nil
	self._lastPickedId = pickedId
	return pickedId, usedFallback
end

-- Gives back a turn that was drawn but never played.
function ShuffleBag.Return(self: ShuffleBagInstance, id: number)
	self._remaining[id] = true
	if self._lastPickedId == id then
		self._lastPickedId = nil
	end
end

function ShuffleBag.Remove(self: ShuffleBagInstance, id: number)
	self._remaining[id] = nil
end

function ShuffleBag.Reset(self: ShuffleBagInstance)
	table.clear(self._remaining)
	self._lastPickedId = nil
end

return ShuffleBag
