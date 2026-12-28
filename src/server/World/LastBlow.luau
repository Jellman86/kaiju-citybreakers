--!strict

-- Everything that hurts the kaiju goes through here, so that whoever did it last, and with
-- what, is known when it is down (FinishRules). The same is written down for each blow to a
-- city. One kaiju, one round at a time, so there is one of this.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FinishRules = require(ReplicatedStorage.Shared.FinishRules)
local LastMinute = require(ReplicatedStorage.Shared.LastMinute)

type Finish = FinishRules.Finish

local LastBlow = {}

local kaiju = nil :: Finish?
local city = nil :: Finish?
-- The round is decided already, and the kaiju has won it.
local isSafe = false

local function finishBy(side: FinishRules.Side, kind: string, player: Player?): Finish
	local isTheirs = player ~= nil and not FinishRules.IsNobodys(side, kind)
	return {
		side = side,
		kind = kind,
		userId = if isTheirs then (player :: Player).UserId else nil,
	}
end

-- Hurts the kaiju and says how much that came to, which is more in the last minute. Only the
-- blow that brings it down is remembered: what hits it afterwards has not finished anything.
function LastBlow.Strike(humanoid: Humanoid, damage: number, kind: string, player: Player?): number
	if isSafe then
		return 0
	end
	damage *= LastMinute.HitTimes()
	local stood = humanoid.Health > 0
	humanoid:TakeDamage(damage)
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
end

return table.freeze(LastBlow)
