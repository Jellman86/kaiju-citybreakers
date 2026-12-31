--!strict

-- Keeps a round against the computer close for whoever is playing alone. It
-- starts one notch easy, and moves a notch after every result. Never used when
-- anybody else is in the round. The player is told when it gets harder, and not when it gets
-- easier: nobody who has just lost wants to hear that.
-- Provisional: the steps have not been tried on people.
local SoloTuning = {}

SoloTuning.Attribute = "SoloLevel"
SoloTuning.First = -1
SoloTuning.Easiest = -4
SoloTuning.Hardest = 3

-- About what it has against one person. The computer plays it more gently than a person would
-- (Config.AiKaiju.SoloDifficultyScale), but has nobody to stop it waking a sky nest. A step is what a round won or lost
-- changes, and wide enough that three or four rounds find a fair fight (tools/balance).
local KAIJU_HEALTH_SHARE = 0.95
local KAIJU_HEALTH_STEP = 0.07
local CITY_DAMAGE_FIRST, CITY_DAMAGE_GROWTH = 0.8, 1.12
local CITY_PACE_FIRST, CITY_PACE_STEP = 0.4, 0.2
-- A lone kaiju that loses gets this many steps back, or two lost rounds could follow each other
-- for as long as it takes to get back to a fair fight. Never past where a first round starts.
local KAIJU_EASING = 2
local HEAD_START_STEP = 8
local RAID_SECONDS = 78
local RAID_STEP = 6
local SLEEPY_CITY = 0.5
local WAKES_AFTER = 45
local AWAKE_BY = 150

function SoloTuning.Clamp(level: any): number
	if type(level) ~= "number" or level ~= level then
		return SoloTuning.First
	end
	return math.clamp(math.round(level), SoloTuning.Easiest, SoloTuning.Hardest)
end

function SoloTuning.After(level: any, won: boolean, wasKaiju: boolean?): number
	local now = SoloTuning.Clamp(level)
	if won then
		return SoloTuning.Clamp(now + 1)
	elseif wasKaiju and now > SoloTuning.First then
		return math.max(SoloTuning.First, now - KAIJU_EASING)
	end
	return SoloTuning.Clamp(now - 1)
end

-- For a lone commander: how tough the computer's kaiju is.
function SoloTuning.KaijuHealth(level: any): number
	return KAIJU_HEALTH_SHARE + KAIJU_HEALTH_STEP * SoloTuning.Clamp(level)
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

-- For a lone commander: whether it is a first round, or an easier one after losing.
function SoloTuning.IsGentle(level: any): boolean
	return SoloTuning.Clamp(level) <= SoloTuning.First
end

-- For a lone kaiju: how hard the computer's cities hit. A fifth under what the guns do to
-- anybody else's kaiju in a first round, and each round won adds an eighth. Most of what gets
-- harder is how soon the cities have better guns (CityPace).
function SoloTuning.CityDamage(level: any): number
	return CITY_DAMAGE_FIRST * CITY_DAMAGE_GROWTH ^ (SoloTuning.Clamp(level) - SoloTuning.First)
end

-- And how quickly they get better guns as the round goes on (CityGrowth).
function SoloTuning.CityPace(level: any): number
	return math.max(
		0,
		CITY_PACE_FIRST + CITY_PACE_STEP * (SoloTuning.Clamp(level) - SoloTuning.First)
	)
end

-- The computer's cities take this long to wake up, so a first go at smashing is not
-- also a last one. Seconds are counted from the start of the round.
function SoloTuning.Mobilised(seconds: number): number
	return SLEEPY_CITY
		+ (1 - SLEEPY_CITY)
			* math.clamp((seconds - WAKES_AFTER) / (AWAKE_BY - WAKES_AFTER), 0, 1)
end

-- What anybody who plays against the computer is told when they have won and it changes.
SoloTuning.Harder = "You are getting good. The next one fights back!"

-- What to tell the player about the next round, or nil when nothing changes or
-- they have lost.
function SoloTuning.Notice(level: any, won: boolean, wasKaiju: boolean?): string?
	if not won or SoloTuning.After(level, won, wasKaiju) == SoloTuning.Clamp(level) then
		return nil
	end
	return SoloTuning.Harder
end

return table.freeze(SoloTuning)
