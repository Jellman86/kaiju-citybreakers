--!strict

-- The cities a lone kaiju is up against are run by the computer, and used to be as strong as
-- they would ever be after four minutes, while the kaiju kept evolving. From then on their guns
-- get better one at a time, and their factories have room for more. No gun hits harder than
-- the same gun does for a person. Provisional (docs/DECISIONS.md).
local CityGrowth = {}

-- What they start with, but for the two beside the power station.
CityGrowth.FirstTier = 2
-- Seconds into the round at which each city gets its first better gun, and between two.
CityGrowth.From = 240
CityGrowth.Every = 45
-- Seconds at which there is room for one unit more, and for how many.
CityGrowth.RoomFrom = 300
CityGrowth.RoomEvery = 90
CityGrowth.RoomMost = 1
-- And once a city has fallen, those that are left know what is coming: so many guns made
-- better at once, and room for so many more units. Without it the second city was no harder
-- than the first, for a kaiju that had grown since.
CityGrowth.AfterFall = table.freeze({ Steps = 4, Room = 1 })
-- On ServerStorage, in Studio only: seconds to add to the age of the round, for this alone.
CityGrowth.TryAttribute = "CityAge"

-- How many times each city should have had a gun made better by now. `pace` is how quickly it
-- goes for this player (SoloTuning.CityPace); at none at all they stay as they are. `fallen` is
-- how many cities the kaiju has broken: only the first of them counts.
function CityGrowth.Steps(seconds: number, pace: number, fallen: number?): number
	if pace <= 0 then
		return 0
	end
	local warned = if (fallen or 0) > 0 then CityGrowth.AfterFall.Steps else 0
	if seconds < CityGrowth.From then
		return warned
	end
	return warned + 1 + (seconds - CityGrowth.From) * pace // CityGrowth.Every
end

-- And how many more units than usual there is room for.
function CityGrowth.Room(seconds: number, pace: number, fallen: number?): number
	if pace <= 0 then
		return 0
	end
	local warned = if (fallen or 0) > 0 then CityGrowth.AfterFall.Room else 0
	if seconds < CityGrowth.RoomFrom then
		return warned
	end
	return warned
		+ math.min(
			1 + (seconds - CityGrowth.RoomFrom) * pace // CityGrowth.RoomEvery,
			CityGrowth.RoomMost
		)
end

return table.freeze(CityGrowth)
