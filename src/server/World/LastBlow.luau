--!strict

-- Everything that hurts the kaiju goes through here, so that whoever did it last, and with
-- what, is known when it is down (FinishRules). The same is written down for each blow to a
-- city. One kaiju, one round at a time, so there is one of this.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FinishRules = require(ReplicatedStorage.Shared.FinishRules)
local LastMinute = require(ReplicatedStorage.Shared.LastMinute)
local TollRules = require(ReplicatedStorage.Shared.TollRules)

type Finish = FinishRules.Finish

local LastBlow = {}

local kaiju = nil :: Finish?
local city = nil :: Finish?
-- The round is decided already, and the kaiju has won it.
local isSafe = false
-- What the big hits of the last moment took off it, until it is told; and what those just
-- before them did, which it goes on from.
local toll = 0
local told, toldAt = 0, -math.huge

local function finishBy(side: FinishRules.Side, kind: string, player: Player?): Finish
	local isTheirs = player ~= nil and not FinishRules.IsNobodys(side, kind)
	return {
		side = side,
		kind = kind,
		userId = if isTheirs then (player :: Player).UserId else nil,
	}
end

local function tell(humanoid: Humanoid)
	local now = os.clock()
	told = toll + (if now - toldAt < TollRules.SameSeconds then told else 0)
	toll, toldAt = 0, now
	local percent = TollRules.Percent(told, humanoid.MaxHealth)
	local body = humanoid.Parent
	if body and percent > 0 then
		local count = tonumber(body:GetAttribute(TollRules.CountAttribute)) or 0
		body:SetAttribute(TollRules.PercentAttribute, percent)
		body:SetAttribute(TollRules.HarmAttribute, TollRules.Harm(told))
		body:SetAttribute(TollRules.CountAttribute, count + 1)
	end
end

-- Hurts the kaiju and says how much that came to, which is more in the last minute. Only the
-- blow that brings it down is remembered: what hits it afterwards has not finished anything.
function LastBlow.Strike(humanoid: Humanoid, damage: number, kind: string, player: Player?): number
	if isSafe then
		return 0
	end
	damage *= LastMinute.HitTimes()
	local before = humanoid.Health
	local stood = before > 0
	humanoid:TakeDamage(damage)
	local lost = before - humanoid.Health
	if lost > 0 and TollRules.IsWorthSaying(kind) then
		if toll == 0 then
			task.delay(TollRules.GatherSeconds, tell, humanoid)
		end
		toll += lost
	end
	if stood and humanoid.Health <= 0 then
		kaiju = finishBy("Kaiju", kind, player)
	end
	return damage
end

-- Just before a city is told that it has been hit.
function LastBlow.NoteCity(kind: string, player: Player?)
	city = finishBy("City", kind, player)
end

function LastBlow.Get(side: FinishRules.Side): Finish?
	return if side == "Kaiju" then kaiju else city
end

-- Nothing hurts the kaiju from here on, until the next round.
function LastBlow.Spare()
	isSafe = true
end

function LastBlow.Clear()
	kaiju, city, isSafe = nil, nil, false
	told, toldAt = 0, -math.huge
end

return table.freeze(LastBlow)
