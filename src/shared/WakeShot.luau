--!strict

-- How a round opens, for commanders and for whoever is the kaiju: a few seconds of the kaiju getting up in its lair and
-- roaring, before anything is asked of them. This says who sees it, for how long, when
-- it roars and where the camera is. OpeningShotController does the rest.
-- Pure arithmetic with no game services, so tests/lune can run it.
local WakeShot = {}

export type Moment = {
	before: string, -- the phase before this one, "" for somebody who has only just come
	phase: string,
	hasPart: boolean, -- a commander, or the kaiju itself
	isCalm: boolean, -- they have asked for fewer effects
	isBusy: boolean, -- a panel is open, or the camera belongs to something else
}
-- From the kaiju's middle: how far round from its front, how far out, and how high the
-- camera is and looks.
export type View = { angle: number, reach: number, eye: number, look: number }

-- From the start of the round to the cut, waiting for the kaiju included: these seconds
-- come out of the time there is for building. Provisional.
WakeShot.Seconds = 3.5
-- If its body or its lair is not here by then, there is no shot.
WakeShot.Patience = 1
-- For its own player, who sees it from in front as nobody else ever lets them. Their body is
-- with them already, and there is a long walk to come.
WakeShot.OwnSeconds = 3
WakeShot.OwnPatience = 0.5
-- A thumb that was already on its way down is not asking to skip.
WakeShot.DeafSeconds = 0.4
-- Up off its hands and knees.
WakeShot.RiseSeconds = 0.5
WakeShot.FieldOfView = 58

-- Each lair has a welcome of its own (LairController): the big bolt, the floor breaking,
-- the water, the stones dropping. The roar comes on top of that and not before it.
local ROAR_AT: { [string]: number } = table.freeze({
	StormPeak = 1.2,
	Quarry = 1,
	Rift = 1.1,
	GreatCrater = 1.7,
})
local USUAL_ROAR = 1.2

function WakeShot.IsWanted(moment: Moment): boolean
	return moment.phase == "Active"
		and moment.before ~= "Active"
		and moment.before ~= ""
		and moment.hasPart
		and not moment.isCalm
		and not moment.isBusy
end

-- What is left for the shot after waiting for the kaiju.
function WakeShot.Length(waited: number, isOwn: boolean?): number
	local seconds = if isOwn then WakeShot.OwnSeconds else WakeShot.Seconds
	return seconds - math.clamp(waited, 0, WakeShot.PatienceOf(isOwn))
end

function WakeShot.PatienceOf(isOwn: boolean?): number
	return if isOwn then WakeShot.OwnPatience else WakeShot.Patience
end

-- Seconds into the shot.
function WakeShot.RoarAt(lairId: string): number
	return ROAR_AT[lairId] or USUAL_ROAR
end

function WakeShot.CanSkip(elapsed: number): boolean
	return elapsed >= WakeShot.DeafSeconds
end

-- Starts close and low, and draws back and looks up as it gets to its feet. High enough
-- to see over the slabs that Tecton throws up round itself.
function WakeShot.View(share: number): View
	local along = math.clamp(share, 0, 1)
	local eased = along * along * (3 - 2 * along)
	return {
		angle = math.rad(38 - 26 * eased),
		reach = 125 + 33 * eased,
		eye = -20 + 22 * eased,
		look = -6 + 22 * eased,
	}
end

return table.freeze(WakeShot)
