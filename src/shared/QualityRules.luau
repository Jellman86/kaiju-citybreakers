--!strict

-- How much of the city is drawn, so that a slower device plays smoothly: less of it as soon
-- as the picture falters, more again only once it has run well for a while. What costs the
-- most is shadows (docs/PLAYTESTS.md, version 38), and they are the last thing to go.
local QualityRules = {}

QualityRules.Least = 0.45
-- How much is always left when it is only a little uneven, which nobody minds much.
QualityRules.LeastUneven = 0.8
-- Under these it is slow, and under the first one very slow.
QualityRules.Struggling, QualityRules.Uneven, QualityRules.Smooth = 40, 55, 58
QualityRules.FastFall, QualityRules.SlowFall, QualityRules.Rise = 0.08, 0.03, 0.012
-- Seconds of a smooth picture before more is drawn, and how long it leaves well alone
-- after that turned out to be too much.
QualityRules.SmoothFor, QualityRules.TooSoon, QualityRules.LeaveAlone = 8, 20, 60
-- A hitch now and then says nothing about the device, however often it comes: only a picture
-- that has not been smooth for this long counts.
QualityRules.Hitch = 1.2
-- Everything is slow while the first map goes up, so no less than LeastUneven until then, or
-- until this many seconds have gone.
QualityRules.LoadedBy = 90
-- With hardly anything left to take away and still this slow for this long, the shadows go:
-- without them the picture is flat, so not before. If it is no faster for it some seconds
-- later then something else is the matter, and they come back for good.
QualityRules.NoShadowsUnder, QualityRules.NoShadowsBelow = 45, 0.6
QualityRules.NoShadowsAfter = 5
QualityRules.JudgedAfter, QualityRules.WorthIt = 10, 1.12
-- They come back once, if all else is there again and has been for a while.
QualityRules.ShadowsBackAfter = 180

export type State = {
	quality: number,
	most: number,
	frame: number,
	-- The same over some seconds, so that one busy moment does not decide about the shadows.
	steady: number,
	clock: number,
	smoothFor: number,
	brokenFor: number,
	hasLoaded: boolean,
	slowFor: number,
	roseAt: number,
	holdUntil: number,
	hasShadows: boolean,
	shadowsAt: number,
	hasTriedAgain: boolean,
	-- How fast it was with shadows, until it is known whether going without them helped.
	rateWith: number?,
	needsShadows: boolean,
}

function QualityRules.New(quality: number, most: number): State
	return {
		quality = quality,
		most = most,
		frame = 1 / 60,
		steady = 1 / 60,
		clock = 0,
		smoothFor = 0,
		brokenFor = 0,
		hasLoaded = false,
		slowFor = 0,
		roseAt = -math.huge,
		holdUntil = 0,
		hasShadows = true,
		shadowsAt = 0,
		hasTriedAgain = false,
		rateWith = nil,
		needsShadows = false,
	}
end

function QualityRules.LeastAt(rate: number): number
	local share = (rate - QualityRules.Struggling) / (QualityRules.Uneven - QualityRules.Struggling)
	return QualityRules.Least
		+ (QualityRules.LeastUneven - QualityRules.Least) * math.clamp(share, 0, 1)
end

-- One frame. `isSettled` is false while a map is still being put up, when everything is slow.
function QualityRules.Step(state: State, dt: number, isSettled: boolean)
	-- One long frame, as when a window is dragged about, is not a slow device.
	dt = math.min(dt, 0.05)
	state.clock += dt
	state.frame += (dt - state.frame) * (1 - math.exp(-1.2 * dt))
	state.steady += (dt - state.steady) * (1 - math.exp(-0.3 * dt))
	state.hasLoaded = state.hasLoaded or isSettled or state.clock > QualityRules.LoadedBy
	local rate = 1 / state.frame
	state.brokenFor = if rate > QualityRules.Smooth then 0 else state.brokenFor + dt
	if state.brokenFor > QualityRules.Hitch then
		state.smoothFor = 0
	end
	if rate < QualityRules.Uneven and state.brokenFor > QualityRules.Hitch then
		if state.clock - state.roseAt < QualityRules.TooSoon then
			state.holdUntil = state.clock + QualityRules.LeaveAlone
		end
		local fall = if rate < QualityRules.Struggling
			then QualityRules.FastFall
			else QualityRules.SlowFall
		local least = if state.hasLoaded
			then QualityRules.LeastAt(rate)
			else QualityRules.LeastUneven
		if state.quality > least then
			state.quality = math.max(least, state.quality - fall * dt)
		end
	elseif rate > QualityRules.Smooth then
		state.smoothFor += dt
		if
			state.smoothFor > QualityRules.SmoothFor
			and state.clock >= state.holdUntil
			and state.quality < state.most
		then
			state.quality = math.min(state.most, state.quality + QualityRules.Rise * dt)
			state.roseAt = state.clock
		end
	end

	local isTooMuch = isSettled
		and not state.needsShadows
		and rate < QualityRules.NoShadowsUnder
		and state.quality < QualityRules.NoShadowsBelow
	state.slowFor = if isTooMuch then state.slowFor + dt else 0
	local rateWith = state.rateWith
	if rateWith and not isSettled then
		-- A map going up in the middle of the trial would be blamed on it.
		state.shadowsAt = state.clock
	elseif rateWith and state.clock - state.shadowsAt > QualityRules.JudgedAfter then
		state.rateWith = nil
		if 1 / state.steady < rateWith * QualityRules.WorthIt then
			state.hasShadows = true
			state.needsShadows = true
		end
	elseif state.hasShadows and state.slowFor > QualityRules.NoShadowsAfter then
		state.hasShadows = false
		state.shadowsAt = state.clock
		state.rateWith = 1 / state.steady
		-- What that wins may go into the city again straight away.
		state.holdUntil = 0
		state.roseAt = -math.huge
	elseif
		not state.hasShadows
		and not state.hasTriedAgain
		and state.quality >= state.most
		and state.clock - state.shadowsAt > QualityRules.ShadowsBackAfter
	then
		state.hasShadows = true
		state.hasTriedAgain = true
	end
end

-- How near cars and trees have to be to have a shadow of their own.
function QualityRules.PropShadowReach(quality: number): number
	return 180 * math.clamp((quality - 0.5) / 0.4, 0, 1)
end

return table.freeze(QualityRules)
