--!strict

-- The kelp nearest the camera leans over with the swell and comes back. The rest stands
-- still, which nobody can tell from that far off.
local KelpSway = {}

local RANGE = 230
local MOST = 60
local CHOOSE_SECONDS = 0.5
-- Radians, and how far apart two of them must be to lean different ways.
local LEAN = 0.075
local SWELL_SECONDS = 5.2
local WAVELENGTH = 210

type Weed = { foot: CFrame, offset: CFrame, phase: number }
local weeds = {} :: { [BasePart]: Weed }
local near = {} :: { BasePart }
local frames = {} :: { CFrame }
local clock, untilChoice = 0, 0

function KelpSway.Add(part: BasePart, foot: CFrame)
	weeds[part] = {
		foot = foot,
		offset = foot:ToObjectSpace(part.CFrame),
		phase = (foot.X + foot.Z * 0.6) / WAVELENGTH * math.pi * 2,
	}
end

-- It has been knocked down.
function KelpSway.Still(part: BasePart)
	if weeds[part] then
		weeds[part] = nil
		untilChoice = 0
	end
end

local function choose(camera: Vector3)
	local found = {} :: { { part: BasePart, away: number } }
	for part, weed in weeds do
		if not part:IsDescendantOf(workspace) then
			weeds[part] = nil
			continue
		end
		local away = (weed.foot.Position - camera).Magnitude
		if away < RANGE then
			table.insert(found, { part = part, away = away })
		end
	end
	table.sort(found, function(a, b)
		return a.away < b.away
	end)
	table.clear(near)
	for index = 1, math.min(#found, MOST) do
		near[index] = found[index].part
	end
end

function KelpSway.Step(dt: number, camera: Vector3)
	clock += dt
	untilChoice -= dt
	if untilChoice <= 0 then
		untilChoice = CHOOSE_SECONDS
		choose(camera)
	end
	if #near == 0 then
		return
	end
	table.clear(frames)
	local swell = clock / SWELL_SECONDS * math.pi * 2
	for index, part in near do
		local weed = weeds[part]
		local along = math.sin(swell - weed.phase) + 0.35 * math.sin(swell * 2.3 - weed.phase * 1.7)
		local across = math.sin(swell * 0.71 - weed.phase * 1.3)
		frames[index] = weed.foot
			* CFrame.Angles(across * LEAN * 0.5, 0, -along * LEAN)
			* weed.offset
	end
	workspace:BulkMoveTo(near, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

return table.freeze(KelpSway)
