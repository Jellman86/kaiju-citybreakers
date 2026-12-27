--!strict

-- A commander on foot makes fun of the kaiju: a wave, a flex, a dance step or "come on then!".
-- Everybody sees it. Doing it where the kaiju can see, and getting away with it, pays a little,
-- and the computer's kaiju comes after whoever does. The server decides all of it
-- (TauntService). That it is worth the risk is a hypothesis, and every number here is
-- provisional (docs/DECISIONS.md).
local TauntRules = {}

-- What a client asks for. Which of them it is, is up to the server.
TauntRules.Ability = "taunt"
TauntRules.Kinds = table.freeze({ "Wave", "Flex", "Dance", "Beckon" }) :: { string }
-- On the body, for as long as it goes on: which one.
TauntRules.Attribute = "Taunt"
-- On the player: the server time at which they last got away with it.
TauntRules.CheekyAttribute = "CheekyAt"

TauntRules.Seconds = 2.8
-- From the start of one to the start of the next.
TauntRules.RestSeconds = 4
-- Faster than this nobody is standing still, and further than this they have moved.
TauntRules.StandSpeed = 4
TauntRules.MoveSlack = 2

-- It counts once it has gone on this long, so a twitch between two shots does not.
TauntRules.CountsAfter = 1
TauntRules.Reach = 220
TauntRules.SurviveSeconds = 8
TauntRules.Points = 25
TauntRules.PaySeconds = 60

-- The computer's kaiju goes for them for this long, or until it has had one blow at them,
-- and then has no time for anybody's jokes for a while. How much it wants to is measured
-- against what else it could do (KaijuMind): more than a core, less than one that is nearly
-- down.
TauntRules.LureSeconds = 10
TauntRules.LureRestSeconds = 30
TauntRules.LureReach = 280
TauntRules.LurePull = 145

-- On a touch screen the button is there after standing still for this long. Elsewhere a
-- press on the run waits this long for them to stop.
TauntRules.StillSeconds = 0.8
TauntRules.WishSeconds = 1.2

-- On ServerStorage, in Studio only: true, or the name of one, and every commander on foot
-- does it.
TauntRules.TryAttribute = "TryTaunt"

function TauntRules.IsKind(kind: any): boolean
	return type(kind) == "string" and table.find(TauntRules.Kinds, kind) ~= nil
end

-- Any but the last one, with `roll` from 0 up to 1.
function TauntRules.Next(last: string?, roll: number): string
	local others = {}
	for _, kind in TauntRules.Kinds do
		if kind ~= last then
			table.insert(others, kind)
		end
	end
	return others[math.clamp(math.floor(roll * #others) + 1, 1, #others)]
end

export type Look = {
	-- Seconds since it began, and studs from where.
	elapsed: number,
	moved: number,
	wasHurt: boolean,
	-- Alive, on their own feet and in nobody's fist.
	isFree: boolean,
}
function TauntRules.IsOver(look: Look): boolean
	return look.elapsed >= TauntRules.Seconds
		or look.moved > TauntRules.MoveSlack
		or look.wasHurt
		or not look.isFree
end

-- What a commander has going: since when they have been getting away with it, and when they
-- were last paid for it.
export type Dare = { since: number?, paidAt: number }

function TauntRules.NewDare(): Dare
	return { since = nil, paidAt = -math.huge }
end

-- They have done it under its nose. Says whether that is worth waiting for.
function TauntRules.Begin(dare: Dare, now: number): boolean
	if dare.since or now - dare.paidAt < TauntRules.PaySeconds then
		return false
	end
	dare.since = now
	return true
end

-- Whether they have just earned it. Going down in the meantime loses it.
function TauntRules.Settle(dare: Dare, now: number, isAlive: boolean): boolean
	local since = dare.since
	if not since then
		return false
	elseif not isAlive then
		dare.since = nil
		return false
	elseif now - since < TauntRules.SurviveSeconds then
		return false
	end
	dare.since, dare.paidAt = nil, now
	return true
end

return table.freeze(TauntRules)
