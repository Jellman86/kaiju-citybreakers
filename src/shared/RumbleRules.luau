--!strict

-- What a blow feels like in the hands. Each kind has a shape of its own, short enough to be
-- told apart, and at most one is felt at a time. Pure arithmetic with no game services, so
-- tests/lune can run it; Rumble turns the motors. Every number is provisional: nobody has
-- held a controller with these yet.
local RumbleRules = {}

-- `keys` are when, in milliseconds, and how strongly. `rank` is what may cut in on what, and
-- `rest` how many seconds pass before the same one is felt again.
export type Kind = { read rank: number, read rest: number, read keys: { { number } } }

local function kind(rank: number, rest: number, keys: { { number } }): Kind
	return table.freeze({ rank = rank, rest = rest, keys = table.freeze(keys) :: any })
end

RumbleRules.Kinds = table.freeze({
	-- By nothing but how hard it shakes the view (ByAmount).
	Tap = kind(1, 0.2, { { 0, 0.3 }, { 45, 0.22 }, { 90, 0 } }),
	Thump = kind(2, 0.12, { { 0, 0.65 }, { 80, 0.5 }, { 190, 0 } }),
	Heavy = kind(3, 0.12, { { 0, 1 }, { 140, 0.85 }, { 300, 0.4 }, { 520, 0 } }),
	-- The kaiju: a foot down, a blow, both fists, and the end of a jump.
	Step = kind(1, 0.28, { { 0, 0.42 }, { 55, 0.2 }, { 110, 0 } }),
	Smash = kind(3, 0.2, { { 0, 0.9 }, { 70, 0.55 }, { 180, 0 } }),
	Finish = kind(4, 0.3, { { 0, 0.6 }, { 55, 0.15 }, { 95, 1 }, { 240, 0.6 }, { 430, 0 } }),
	Slam = kind(4, 0.4, { { 0, 1 }, { 160, 0.8 }, { 330, 0.3 }, { 600, 0 } }),
	-- Fingers closing, and an arm letting go.
	Grab = kind(3, 0.3, { { 0, 0.15 }, { 160, 0.6 }, { 220, 0 } }),
	Throw = kind(3, 0.3, { { 0, 0.2 }, { 120, 0.75 }, { 200, 0 } }),
	Roar = kind(3, 1, { { 0, 0.15 }, { 300, 0.5 }, { 500, 0.9 }, { 900, 0.7 }, { 1300, 0 } }),
	Evolve = kind(4, 2, { { 0, 0.1 }, { 500, 0.5 }, { 900, 1 }, { 1150, 1 }, { 1500, 0 } }),
	Heal = kind(2, 5, { { 0, 0 }, { 200, 0.3 }, { 400, 0 }, { 600, 0.3 }, { 800, 0 } }),
	-- Off its feet: the knees, then all of it.
	Floored = kind(4, 1, { { 0, 0.7 }, { 120, 0.2 }, { 260, 1 }, { 500, 0.5 }, { 900, 0 } }),
	Mine = kind(4, 0.4, { { 0, 1 }, { 50, 0 }, { 120, 1 }, { 260, 0 } }),
	-- Glass going, and a city.
	Shield = kind(
		4,
		1,
		{ { 0, 0.9 }, { 60, 0.2 }, { 120, 0.6 }, { 180, 0.15 }, { 240, 0.4 }, { 320, 0 } }
	),
	CoreBreak = kind(5, 2, { { 0, 1 }, { 200, 0.6 }, { 350, 1 }, { 600, 0.5 }, { 1200, 0 } }),
	-- A commander: the kick of a gun, a yellow spot, being hit, and being hit hard.
	Shot = kind(2, 0.3, { { 0, 0.55 }, { 40, 0.15 }, { 80, 0 } }),
	Spot = kind(2, 0.45, { { 0, 0.5 }, { 30, 0 }, { 70, 0.5 }, { 100, 0 } }),
	Hurt = kind(2, 0.8, { { 0, 0.2 }, { 90, 0.45 }, { 200, 0 } }),
	HurtBadly = kind(3, 0.6, { { 0, 0.9 }, { 90, 0.3 }, { 150, 0.9 }, { 300, 0 } }),
	Grabbed = kind(4, 1, { { 0, 0.3 }, { 250, 1 }, { 500, 0.5 }, { 650, 0 } }),
	Flung = kind(4, 0.6, { { 0, 1 }, { 130, 0.5 }, { 420, 0.12 }, { 620, 0 } }),
	Ram = kind(4, 0.6, { { 0, 1 }, { 200, 0.9 }, { 300, 0.2 }, { 380, 0.6 }, { 560, 0 } }),
	-- Two light taps for something won, one for each of the last seconds, a slow wail for what
	-- everybody has to know, and the end.
	Good = kind(2, 0.8, { { 0, 0.35 }, { 50, 0 }, { 110, 0.35 }, { 160, 0 } }),
	Tick = kind(2, 0.5, { { 0, 0.4 }, { 40, 0 } }),
	Siren = kind(3, 2, { { 0, 0.2 }, { 250, 0.6 }, { 500, 0.1 }, { 750, 0.6 }, { 1000, 0 } }),
	Won = kind(5, 3, { { 0, 0.6 }, { 120, 0 }, { 200, 0.6 }, { 320, 0 }, { 420, 1 }, { 800, 0 } }),
}) :: { [string]: Kind }

-- What goes on for as long as a beam does. It throbs: with no gaps in it, it is a buzz.
RumbleRules.Hum =
	table.freeze({ { 0, 0.42 }, { 90, 0.2 }, { 170, 0 }, { 300, 0 } }) :: { { number } }

-- Small knocks would keep a phone buzzing in the hand for a whole siege.
RumbleRules.PhoneFrom = 2
-- The small ones share out this much time in the long run, and may spend so many seconds of
-- it at once. Whatever is big is felt all the same.
RumbleRules.SmallShare = 0.3
RumbleRules.SmallMost = 0.9
local SMALL = 2

function RumbleRules.Seconds(name: string): number
	local keys = RumbleRules.Kinds[name].keys
	return keys[#keys][1] / 1000
end

-- What something with no feel of its own is like, by how much it shakes the view (0 to 1).
function RumbleRules.ByAmount(amount: number): string?
	return if amount >= 0.65
		then "Heavy"
		elseif amount >= 0.3 then "Thump"
		elseif amount >= 0.12 then "Tap"
		else nil
end

export type State = {
	-- What is felt now, and until when.
	on: string?,
	untilAt: number,
	readyAt: { [string]: number },
	-- Seconds of small ones that have not been made up for.
	spent: number,
	spentAt: number,
}

function RumbleRules.New(): State
	return { on = nil, untilAt = 0, readyAt = {}, spent = 0, spentAt = 0 }
end

-- Whether this one is felt, from `from` up. If so it takes the place of whatever is on.
function RumbleRules.Take(state: State, name: string, from: number, now: number): boolean
	local wanted = RumbleRules.Kinds[name]
	if not wanted or wanted.rank < from or now < (state.readyAt[name] or 0) then
		return false
	end
	local on = if state.on and now < state.untilAt then RumbleRules.Kinds[state.on] else nil
	-- A tap just after a thump would cut the thump short.
	if on and on.rank >= wanted.rank then
		return false
	end
	local seconds = RumbleRules.Seconds(name)
	if wanted.rank <= SMALL then
		local spent = math.max(0, state.spent - (now - state.spentAt) * RumbleRules.SmallShare)
		if spent + seconds > RumbleRules.SmallMost then
			return false
		end
		state.spent, state.spentAt = spent + seconds, now
	end
	state.on, state.untilAt = name, now + seconds
	state.readyAt[name] = now + seconds + wanted.rest
	return true
end

-- What somebody has lost lately and has not been told of.
export type Wounds = { lost: number, at: number }

-- Shares of all the health there is. A kaiju is shot at all the time, so little hits only
-- count together.
local WOUND_SECONDS = 1
local WOUNDS = table.freeze({
	Kaiju = table.freeze({ hurt = 0.02, badly = 0.06 }),
	Commander = table.freeze({ hurt = 0.03, badly = 0.2 }),
})

-- Whether losing this much more is felt, and how: "Hurt", "HurtBadly" or not at all.
function RumbleRules.Wound(
	wounds: Wounds,
	share: number,
	isKaiju: boolean,
	now: number
): ("Hurt" | "HurtBadly")?
	if now - wounds.at > WOUND_SECONDS then
		wounds.lost = 0
	end
	wounds.lost += share
	wounds.at = now
	local from = if isKaiju then WOUNDS.Kaiju else WOUNDS.Commander
	if wounds.lost < from.hurt then
		return nil
	end
	local isBad = wounds.lost >= from.badly
	wounds.lost = 0
	return if isBad then "HurtBadly" else "Hurt"
end

return table.freeze(RumbleRules)
