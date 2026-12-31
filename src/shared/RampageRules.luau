--!strict

-- The rampage chain: everything a kaiju breaks soon after the last thing adds one, the
-- word over it grows, and at the top the kaiju loses its temper for a few seconds. Plain
-- values in and new values out. The numbers are in Config.Rampage, the clock is the
-- caller's, and the server decides all of it (RampageService).
local RampageRules = {}

export type Tuning = {
	ChainSeconds: number,
	PackShare: number,
	Steps: { number },
	StepEnergy: { number },
	StepHeal: { number },
	Seconds: number,
	RestSeconds: number,
	Speed: number,
	Strength: number,
	BonusShare: number,
	FeatShare: number,
}

export type Chain = {
	-- Halves are kept: two bites of its pack make one.
	count: number,
	endsAt: number,
	-- The highest step it has reached; 0 before the first.
	step: number,
	-- 0 when it is not on a rampage.
	ragesUntil: number,
	-- When it can go on the next one.
	restedAt: number,
}

-- On the player of the kaiju, for the screen. Times are the server's.
RampageRules.Attribute = table.freeze({
	Count = "ChainCount",
	Until = "ChainUntil",
	Step = "ChainStep",
	-- What the last step paid.
	Paid = "ChainPaid",
})
-- And for a commander it has beaten. `Count` goes up with every one, so that the same
-- one twice is still news.
RampageRules.Trophy = table.freeze({
	Count = "TrophyCount",
	Name = "TrophyName",
	-- How much energy it got, or `TooSoon` for one who had only just come back.
	Paid = "TrophyPaid",
	-- What it was, if it was not a commander beaten.
	Feat = "TrophyFeat",
})
RampageRules.TooSoon = -1
-- The rest there is to shout about: a strike knocked back where it came from, a submarine
-- sunk with its own torpedoes, and somebody thrown off its back before their bomb was set.
export type Feat = "Batted" | "Sunk" | "Shaken" | "Cracked"
-- On its player: the server time at which its big attacks were last made ready.
RampageRules.ReadyAttribute = "AttacksReadyAt"
-- On a commander's body: the server time at which the kaiju or its pack last hit it.
RampageRules.StruckAttribute = "KaijuStruckAt"
-- The longest any big attack goes on, from the press.
local LONGEST_ATTACK = 4.6
-- On the body of the kaiju, so that everybody sees it steam.
RampageRules.RageAttribute = "RampageUntil"

RampageRules.Words = table.freeze({ "SMASH!", "WRECKER!", "RAMPAGE!" }) :: { string }

-- The same rules for a kaiju with less patience (Config.Rampage.Temper).
function RampageRules.Tempered(tuning: Tuning, temper: { [string]: any }): Tuning
	local changed = table.clone(tuning :: any)
	for name, value in temper do
		changed[name] = value
	end
	return table.freeze(changed)
end

function RampageRules.New(restedAt: number?): Chain
	return { count = 0, endsAt = 0, step = 0, ragesUntil = 0, restedAt = restedAt or 0 }
end

function RampageRules.IsRaging(chain: Chain, now: number): boolean
	return now < chain.ragesUntil
end

-- The chain as it is now: gone when its time is up, and new after a rampage.
function RampageRules.Settle(chain: Chain, now: number): Chain
	if RampageRules.IsRaging(chain, now) then
		return chain
	elseif chain.ragesUntil > 0 or (chain.count > 0 and now >= chain.endsAt) then
		return RampageRules.New(chain.restedAt)
	end
	return chain
end

-- Something broke. Also returns the step this has just reached, if it has.
function RampageRules.Hit(
	tuning: Tuning,
	chain: Chain,
	weight: number,
	now: number
): (Chain, number?)
	local before = RampageRules.Settle(chain, now)
	local after = table.clone(before)
	after.count += weight
	after.endsAt = math.max(now + tuning.ChainSeconds, before.ragesUntil)
	-- Until it has rested the chain goes on counting, one word short of the top.
	local top = #tuning.Steps - (if now < before.restedAt then 1 else 0)
	for step = before.step + 1, top do
		if after.count >= tuning.Steps[step] then
			after.step = step
		end
	end
	if after.step == before.step then
		return after, nil
	end
	if after.step == #tuning.Steps then
		after.ragesUntil = now + tuning.Seconds
		after.endsAt = math.max(after.endsAt, after.ragesUntil)
		after.restedAt = after.ragesUntil + tuning.RestSeconds
	end
	return after, after.step
end

-- Whether there is a chain going that can still earn a rampage of its own. A free one would
-- swallow what it has left to pay, so it waits until that is over.
function RampageRules.IsClimbing(chain: Chain, now: number): boolean
	return chain.count > 0 and now >= chain.restedAt and not RampageRules.IsRaging(chain, now)
end

-- A rampage it did not need a chain for. It takes nothing from the next one that it earns.
function RampageRules.Enrage(tuning: Tuning, chain: Chain, now: number): Chain
	local after = table.clone(RampageRules.Settle(chain, now))
	after.step = #tuning.Steps
	after.ragesUntil = math.max(after.ragesUntil, now + tuning.Seconds)
	after.endsAt = math.max(after.endsAt, after.ragesUntil)
	return after
end

export type Trophy = { FreshSeconds: number, StruckSeconds: number }

-- Whether a commander who has just gone down is the kaiju's doing, and whether they are
-- worth anything to it. Times are in seconds before now.
function RampageRules.IsTrophy(
	tuning: Trophy,
	struckAgo: number,
	backFor: number
): (boolean, boolean)
	local isIts = struckAgo <= tuning.StruckSeconds
	return isIts, isIts and backFor >= tuning.FreshSeconds
end

-- When an attack was last used, as far as its cooldown goes, if it is to be ready now.
-- One that is still going on is ready as soon as it is over, and not twice at once.
function RampageRules.Recharged(last: number, cooldown: number, now: number): number
	return math.min(last, math.max(now, last + LONGEST_ATTACK) - cooldown)
end

-- What there is to earn on top of the food until the next evolution. One that has
-- evolved all it can gets the last share once more, which feeds its pack.
function RampageRules.Allowance(tuning: Tuning, thresholds: { number }, level: number): number
	return thresholds[math.clamp(level + 1, 1, #thresholds)] * tuning.BonusShare
end

-- What a feat is still worth, when feats have paid this much since the last evolution.
function RampageRules.FeatPay(
	tuning: Tuning,
	thresholds: { number },
	level: number,
	energy: number,
	paid: number
): number
	local most = thresholds[math.clamp(level + 1, 1, #thresholds)] * tuning.FeatShare
	return math.max(0, math.floor(math.min(energy, most - paid)))
end

-- Whole energy only: a screen cannot say "+0.4".
function RampageRules.StepPay(tuning: Tuning, step: number, left: number): number
	return math.max(0, math.floor(math.min(tuning.StepEnergy[step] or 0, left)))
end

-- What a kaiju on a rampage walks straight through. A core and what holds up its shield
-- have to be fought.
function RampageRules.GivesWay(structureId: any): boolean
	return type(structureId) == "string"
		and string.sub(structureId, 1, 5) ~= "core_"
		and string.sub(structureId, 1, 6) ~= "power_"
end

-- A core has a city full of guns to itself and takes a hundred blows. Standing there is
-- no rampage, and neither is what comes down by itself.
function RampageRules.Feeds(structureId: any, isToppling: boolean): boolean
	return not isToppling
		and not (type(structureId) == "string" and string.sub(structureId, 1, 5) == "core_")
end

return table.freeze(RampageRules)
