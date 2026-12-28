--!strict

-- The line in a factory that builds what a commander orders: how long each machine takes,
-- and what the line is doing at any moment of it. The server keeps the time and every
-- player's own device draws the work by it. Numbers are provisional.
local WorksRules = {}

-- Seconds on the line, at a factory of the first tier.
local SECONDS: { [string]: number } =
	table.freeze({ Scout = 3.5, Tank = 6, Gunship = 8, SiegeTank = 11 })
local TIER_SPEED = table.freeze({ 1, 0.85, 0.7 })
-- Between one leaving the hall and work on the next.
WorksRules.ClearSeconds = 1
-- Somebody who pays for one to drive goes to the front of the queue, and is put in it if
-- they are still this near when it comes out.
WorksRules.RiderReach = 110
-- Nobody asked for the one that is given to them at the start. Whoever has walked off by then
-- is left alone, and finds it standing there.
WorksRules.GivenReach = 40

-- On the shop of a city (UnitContract.ShopsName), for as long as something is being built.
WorksRules.Attribute = table.freeze({
	Making = "Making",
	From = "MakingFrom",
	By = "MakingBy",
	Waiting = "MakingWaiting",
	-- Who the one on the line is for, if they are going to drive it.
	Rider = "MakingFor",
	-- Everybody who gets into theirs as soon as it is done (WorksRules.RiderList).
	Riders = "MakingRiders",
})
-- In ReplicatedStorage: what each finished machine looks like, called <map>_<unit>.
WorksRules.BodiesName = "UnitBodies"

-- Shares of the time. First it is stamped, then put together, then it rolls out.
WorksRules.StampedAt = 0.3
WorksRules.DoneAt = 0.86
WorksRules.Stamps = 3
-- How much of the body is there before the first stamp.
local SLAB = 0.16

function WorksRules.Seconds(unitId: string, tier: number): number
	return (SECONDS[unitId] or 6) * (TIER_SPEED[tier] or 1)
end

-- An attribute holds no list, so this writes one down. The order does not matter.
function WorksRules.RiderList(userIds: { number }): string?
	if #userIds == 0 then
		return nil
	end
	table.sort(userIds)
	return `|{table.concat(userIds, "|")}|`
end

function WorksRules.IsRider(list: any, userId: number): boolean
	return type(list) == "string" and string.find(list, `|{userId}|`, 1, true) ~= nil
end

-- How far down the ram of the press is, from 0 to 1.
function WorksRules.Ram(done: number): number
	if done >= WorksRules.StampedAt then
		return 0
	end
	local beat = done / WorksRules.StampedAt * WorksRules.Stamps % 1
	-- It gathers itself, drops, and is wound back up.
	if beat < 0.45 then
		return 0
	elseif beat < 0.6 then
		return ((beat - 0.45) / 0.15) ^ 2
	end
	return 1 - (beat - 0.6) / 0.4
end

-- How many times it has come down so far.
function WorksRules.Stamped(done: number): number
	if done >= WorksRules.StampedAt then
		return WorksRules.Stamps
	end
	return math.floor(done / WorksRules.StampedAt * WorksRules.Stamps + 0.4)
end

-- How tall the body stands by now, as a share of its height.
function WorksRules.Height(done: number): number
	return SLAB + (1 - SLAB) * WorksRules.Stamped(done) / WorksRules.Stamps
end

-- How far along the belt it is, from the press at 0 to the end of it at 1. It moves in
-- steps, and stands still while the arms are at it.
function WorksRules.Along(done: number): number
	if done <= WorksRules.StampedAt then
		return 0
	elseif done >= WorksRules.DoneAt then
		return 1
	end
	local share = (done - WorksRules.StampedAt) / (WorksRules.DoneAt - WorksRules.StampedAt)
	local steps = 3
	local at = share * steps
	local whole = math.floor(at)
	local part = math.clamp((at - whole) / 0.4, 0, 1)
	return math.min(1, (whole + part * part * (3 - 2 * part)) / steps)
end

-- From 0 to 1: how far piece `index` of `count` has got on its way down onto the body.
function WorksRules.Fitted(done: number, index: number, count: number): number
	local from = WorksRules.StampedAt
	local each = (WorksRules.DoneAt - from) * 0.9 / math.max(count, 1)
	local starts = from + each * (index - 1)
	return math.clamp((done - starts) / (each * 0.6), 0, 1)
end

-- From 0 to 1 on its way out of the hall to where it will stand.
function WorksRules.Out(done: number): number
	local share = math.clamp((done - WorksRules.DoneAt) / (1 - WorksRules.DoneAt), 0, 1)
	return share * share * (3 - 2 * share)
end

-- The welding arm: a shoulder over its base, an elbow, and a torch at the end.
WorksRules.Shoulder = 5
WorksRules.UpperArm = 12
WorksRules.ForeArm = 10.54
-- The torch hangs a little below the line of the forearm.
WorksRules.TorchDroop = 0.09

-- How the arm has to bend for its torch to be `ahead` of the shoulder and `up` from it:
-- how far the upper arm leans forward from straight up, and how far the forearm points up
-- from level. Out of reach, it stretches towards it.
function WorksRules.Bend(ahead: number, up: number): (number, number)
	local first, second = WorksRules.UpperArm, WorksRules.ForeArm
	local distance = math.sqrt(ahead * ahead + up * up)
	local reach = math.clamp(distance, math.abs(first - second) + 0.5, first + second - 0.2)
	local towards = math.atan2(ahead, up)
	local open =
		math.acos(math.clamp((first ^ 2 + reach ^ 2 - second ^ 2) / (2 * first * reach), -1, 1))
	local lean = towards - open
	local scale = reach / math.max(distance, 0.001)
	local rest, climb = ahead * scale - first * math.sin(lean), up * scale - first * math.cos(lean)
	return lean, math.atan2(climb, rest) + WorksRules.TorchDroop
end

return table.freeze(WorksRules)
