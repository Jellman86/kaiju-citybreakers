--!strict

-- Keeps a round against the computer close for whoever is playing alone. It
-- starts one notch easy, and moves a notch after every result. Never used when
-- anybody else is in the round, and the player is told when it changes.
-- Provisional: the steps have not been tried on people.
local SoloTuning = {}

SoloTuning.Attribute = "SoloLevel"
SoloTuning.First = -1
SoloTuning.Easiest = -4
SoloTuning.Hardest = 3

local KAIJU_HEALTH_STEP = 0.07
local CITY_DAMAGE_STEP = 0.09
local HEAD_START_STEP = 12
local RAID_SECONDS = 120
local RAID_STEP = 15
local SLEEPY_CITY = 0.5
local WAKES_AFTER = 45
local AWAKE_BY = 150
local REST_PER_SECOND = 0.006
SoloTuning.RestAfter = 6

function SoloTuning.Clamp(level: any): number
	if type(level) ~= "number" or level ~= level then
		return SoloTuning.First
	end
	return math.clamp(math.round(level), SoloTuning.Easiest, SoloTuning.Hardest)
end

function SoloTuning.After(level: any, won: boolean): number
	return SoloTuning.Clamp(SoloTuning.Clamp(level) + (if won then 1 else -1))
end

-- For a lone commander: how tough the computer's kaiju is.
function SoloTuning.KaijuHealth(level: any): number
	return 1 + KAIJU_HEALTH_STEP * SoloTuning.Clamp(level)
end

-- For a lone commander on an easier level: how many seconds longer the computer's
-- kaiju takes to set off, which is time to find the factory in.
function SoloTuning.HeadStart(level: any): number
	return HEAD_START_STEP * math.max(0, -SoloTuning.Clamp(level))
end

-- And how long it stays with the towns before it turns to the one city there is to
-- defend, even once it is strong enough. Nobody else is there to hold it up.
function SoloTuning.RaidSeconds(level: any): number
	return RAID_SECONDS - RAID_STEP * SoloTuning.Clamp(level)
end

-- For a lone kaiju: how hard the computer's cities hit.
function SoloTuning.CityDamage(level: any): number
	return 1 + CITY_DAMAGE_STEP * SoloTuning.Clamp(level)
end

-- The computer's cities take this long to wake up, so a first go at smashing is not
-- also a last one. Seconds are counted from the start of the round.
function SoloTuning.Mobilised(seconds: number): number
	return SLEEPY_CITY
		+ (1 - SLEEPY_CITY)
			* math.clamp((seconds - WAKES_AFTER) / (AWAKE_BY - WAKES_AFTER), 0, 1)
end

-- The share of its health a lone kaiju gets back each second, once nothing has hurt
-- it for a while. It makes backing off a choice, and the clock is what it costs.
function SoloTuning.Rest(secondsSinceHurt: number): number
	return if secondsSinceHurt >= SoloTuning.RestAfter then REST_PER_SECOND else 0
end

-- What to tell the player about the next round, or nil when nothing changes.
function SoloTuning.Notice(level: any, won: boolean): string?
	if SoloTuning.After(level, won) == SoloTuning.Clamp(level) then
		return nil
	end
	return if won then "Next round will be a bit harder." else "Next round will be a bit easier."
end

return table.freeze(SoloTuning)
