--!strict

-- A commander flies up behind a kaiju, grabs hold of its back and hangs on. Their shots count
-- for more from there, but what they are up there for is the bomb: if they are still on after a
-- few seconds they have stuck one to it, and then they had better jump. So the kaiju has that
-- long to throw them off, and gets something for it if it does. A smash does not reach its own
-- back: it takes something that shakes the whole body. All numbers are provisional
-- (docs/DECISIONS.md says how to tell whether it is any good).
local ClimbRules = {}

ClimbRules.RemoteName = "ClimbLetGo"
ClimbRules.PromptName = "ClimbPrompt"
-- The weak spot they hang beside (WeakSpotRig).
ClimbRules.SpotId = "back"

ClimbRules.Attribute = table.freeze({
	-- On the body of whoever is up there: the kaiju's user id (KaijuLocator.AiUserId for the
	-- computer's), when they got hold of it by the server's clock, and which hold they have.
	On = "ClimbsOn",
	Since = "ClimbsSince",
	Hold = "ClimbsAt",
	-- On a player: the server time from which they may do it again.
	RestsUntil = "NoClimbUntil",
	-- On the kaiju: how many are on it. By the server's clock, when the first of them has the
	-- bomb set, when the one that is set goes off, and when the last one did.
	Riders = "Riders",
	SetsAt = "BackBombSetsAt",
	BlowsAt = "BackBombBlowsAt",
	Blew = "BackBombBlew",
})

-- From the glow on its back to whoever reaches for it, and what lag may add to that.
ClimbRules.Reach = 38
ClimbRules.ReachSlack = 16
ClimbRules.SetSeconds = 4
-- From there to the bang. Whoever is still on is blown off with it.
ClimbRules.FuseSeconds = 2.4
ClimbRules.HoldSeconds = ClimbRules.SetSeconds + ClimbRules.FuseSeconds + 0.4
ClimbRules.RestSeconds = 12
-- For whoever has set one: longer, or its back would be all there is to do.
ClimbRules.BombRestSeconds = 22
ClimbRules.DamageTimes = 1.5
-- Of all its health: as much as an airstrike that hits, for six seconds on its back and the way
-- up there.
ClimbRules.BombShare = 0.05
ClimbRules.BombStagger = 1.3
ClimbRules.BombPoints = 80
-- A blow that had begun when they got hold does not count, and neither does a press on
-- jump that was meant for the jetpack.
ClimbRules.SettleSeconds = 0.6
ClimbRules.ShakeDamage = 15
-- What the kaiju is paid for shaking somebody off (Config.Rampage.Feats): only if they had been
-- on it this long, and for each of them only so often.
ClimbRules.PayHoldSeconds = 1.5
ClimbRules.PayAgainSeconds = 30
-- The computer's kaiju puts up with it for this long, then roars, and then it lets fly. In
-- about one of three that is before the bomb is set.
ClimbRules.AiPatience = NumberRange.new(3, 6)
ClimbRules.AiWarnSeconds = 0.9
-- They come down with a shield this long, or its feet would have them.
ClimbRules.ShieldSeconds = 1.6

-- Beside the glow and never over it: they came to shoot it, and so did everybody else.
-- Across, up, and the way they lean.
local HOLDS: { { x: number, y: number } } = table.freeze({
	table.freeze({ x = 1, y = 0.1 }),
	table.freeze({ x = -1, y = 0.1 }),
	table.freeze({ x = 0.55, y = 1 }),
	table.freeze({ x = -0.55, y = -1 }),
})
-- From the edge of the glow to the middle of a body, along the back and out of it.
local ASIDE, OUT = 3.6, 1.6

ClimbRules.Holds = #HOLDS

-- Where a body hangs, in the glow's own space: that looks out of the back along +Z, and
-- the body looks into it.
function ClimbRules.Place(hold: number, size: Vector3): CFrame
	local at = HOLDS[hold] or HOLDS[1]
	return CFrame.new(
		at.x * (size.X / 2 + ASIDE),
		at.y * (size.Y / 2 + (if math.abs(at.y) > 0.5 then ASIDE else 0)),
		size.Z / 2 + OUT
	)
end

function ClimbRules.IsOn(character: Instance?): boolean
	return character ~= nil and character:GetAttribute(ClimbRules.Attribute.On) ~= nil
end

-- Whether a press on "let go" means anything yet.
function ClimbRules.CanLetGo(heldFor: number): boolean
	return heldFor >= ClimbRules.SettleSeconds
end

export type State = {
	-- The round, the kaiju and the climber are all still there.
	fit: boolean,
	heldFor: number,
	shaken: boolean,
	letGo: boolean,
}
export type End = "Over" | "Shaken" | "LetGo" | "Tired"

-- Why it is over, or nil while it is not.
function ClimbRules.Ends(state: State): End?
	if not state.fit then
		return "Over"
	elseif state.shaken and state.heldFor >= ClimbRules.SettleSeconds then
		return "Shaken"
	elseif state.letGo and ClimbRules.CanLetGo(state.heldFor) then
		return "LetGo"
	end
	return if state.heldFor >= ClimbRules.HoldSeconds then "Tired" else nil
end

-- Whether they have been on it long enough to have stuck a bomb to it. There is only room for
-- one at a time.
function ClimbRules.HasSet(heldFor: number, isTaken: boolean): boolean
	return not isTaken and heldFor >= ClimbRules.SetSeconds
end

-- Whether throwing them off is any credit to the kaiju. Somebody who hops on and off again would
-- otherwise feed it as fast as it can stamp.
function ClimbRules.IsWorthPaying(heldFor: number, sincePaid: number): boolean
	return heldFor >= ClimbRules.PayHoldSeconds and sincePaid >= ClimbRules.PayAgainSeconds
end

-- Where the bomb sits, in the glow's own space: above it, flat on the back.
function ClimbRules.BombPlace(size: Vector3): CFrame
	return CFrame.new(0, size.Y / 2 + 5, size.Z / 2 - 0.5) * CFrame.Angles(math.pi / 2, 0, 0)
end

return table.freeze(ClimbRules)
