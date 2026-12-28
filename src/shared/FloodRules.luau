--!strict

-- The sea breaking into a city in The Deep. A city there is a bubble of air at the bottom
-- of the sea. Where the kaiju walks through its glass the water bursts in, throws about
-- whatever is near the hole, and fills the dome to the top. It stays full until the next
-- round. The server moves people and vehicles by these rules and every player's own
-- device draws the water by them. Numbers are provisional.
local FloodRules = {}

FloodRules.Remote = "Flood"
-- In ReplicatedStorage. For each flooded city it has when the glass broke, by the
-- server's clock, and which pieces of it are gone.
FloodRules.FolderName = "FloodedCities"
FloodRules.GlassSuffix = "_Glass"

-- The glass of a dome is in this many pieces, counted from 1.
FloodRules.Sectors = 12
local SECTOR_ANGLE = math.pi * 2 / FloodRules.Sectors
-- How near the glass the middle of a kaiju has to come to break it.
local BREAK_REACH = 34
-- Two pieces go together when it walks through right where they meet.
local JOINT = 0.05

-- The first rush gets from the hole to the far side of the dome in this time.
FloodRules.RushSeconds = 2.8
local SLOWING = 1.7
-- How much of its strength is left there.
local SPENT = 0.1
-- Until the water is at the top.
FloodRules.FillSeconds = 7
-- By now nothing loose stands on the streets any more, whichever it was.
FloodRules.LeavingSeconds = 6

-- It throws people about and does not hurt them: this is a scratch, of a hundred, and
-- never the last of somebody's health.
FloodRules.Scratch = 1
FloodRules.MostOfHealth = 0.5
-- Weaker than this it does not take anybody off their feet.
FloodRules.Harmless = 0.42
-- Vehicles are shoved and not damaged.
FloodRules.VehicleStunSeconds = 1.3
FloodRules.SlideSeconds = 1
FloodRules.SlideFurthest = 62
-- Air on its way out into nothing pulls harder than the sea pushes.
FloodRules.AirPull = 1.7

-- `airless` is a dome on the moon. There is nothing outside to come in: the air goes out
-- through the hole and takes the same things with it, the other way.
export type Dome = { center: Vector3, radius: number, height: number, airless: boolean? }

local function flat(position: Vector3): Vector3
	return Vector3.new(position.X, 0, position.Z)
end

-- Out from the middle of the dome through the middle of one piece of its glass.
function FloodRules.SectorOut(sector: number): Vector3
	local angle = (sector - 1) * SECTOR_ANGLE
	return Vector3.new(-math.sin(angle), 0, -math.cos(angle))
end

-- Which pieces of the glass a kaiju standing here is walking through.
function FloodRules.SectorsAt(center: Vector3, radius: number, giant: Vector3): { number }
	local found = {}
	local offset = flat(giant - center)
	if math.abs(offset.Magnitude - radius) > BREAK_REACH then
		return found
	end
	local out = offset.Unit
	for sector = 1, FloodRules.Sectors do
		if out:Dot(FloodRules.SectorOut(sector)) > math.cos(SECTOR_ANGLE / 2 + JOINT) then
			table.insert(found, sector)
		end
	end
	return found
end

-- Which piece of the glass is out this way from the middle.
local function sectorOf(offset: Vector3): number
	local out = flat(offset)
	local best, most = 1, -math.huge
	for sector = 1, FloodRules.Sectors do
		local agrees = out:Dot(FloodRules.SectorOut(sector))
		if agrees > most then
			best, most = sector, agrees
		end
	end
	return best
end

-- The piece of the glass that stands in a straight line between two places, or nil if none
-- does. Over the city it is half a ball, as high as it is wide or not.
function FloodRules.SectorBetween(dome: Dome, from: Vector3, to: Vector3): number?
	local shrink = Vector3.new(1 / dome.radius, 1 / dome.height, 1 / dome.radius)
	local start, step = (from - dome.center) * shrink, (to - from) * shrink
	local a, b, c = step:Dot(step), start:Dot(step), start:Dot(start) - 1
	local under = b * b - a * c
	if a < 1e-9 or under <= 0 then
		return nil
	end
	local root = math.sqrt(under)
	for _, along in { (-b - root) / a, (-b + root) / a } do
		if along > 0 and along < 1 then
			return sectorOf(from + (to - from) * along - dome.center)
		end
	end
	return nil
end

-- Where on the ground the water comes in.
function FloodRules.Breach(dome: Dome, giant: Vector3): Vector3
	local offset = flat(giant - dome.center)
	local out = if offset.Magnitude > 0.1 then offset.Unit else Vector3.new(0, 0, 1)
	return dome.center + out * dome.radius
end

-- How far from the hole the first of the water has got.
function FloodRules.Rush(dome: Dome, seconds: number): number
	local done = math.clamp(seconds / FloodRules.RushSeconds, 0, 1)
	return dome.radius * 2 * (1 - (1 - done) ^ SLOWING)
end

-- How hard it hits at this distance from the hole, from 1 down to almost nothing.
function FloodRules.Strength(dome: Dome, distance: number): number
	local far = math.clamp(distance / (dome.radius * 2), 0, 1)
	return SPENT + (1 - SPENT) * (1 - far) ^ 1.3
end

-- Which way it carries something, along the ground: away from the hole, or towards it
-- when it is air that is leaving.
function FloodRules.Push(dome: Dome, breach: Vector3, position: Vector3): Vector3
	local away = flat(position - breach)
	local inward = if away.Magnitude > 1 then away.Unit else flat(dome.center - breach).Unit
	return if dome.airless then -inward else inward
end

-- How high the water stands, above the street.
function FloodRules.Level(dome: Dome, seconds: number): number
	local done = math.clamp(seconds / FloodRules.FillSeconds, 0, 1)
	-- Slower where the dome is wide, faster as it closes in towards the top.
	return dome.height * done ^ 1.25
end

-- How far it is from the middle to the glass at this height.
function FloodRules.Width(dome: Dome, height: number): number
	return dome.radius * math.sqrt(math.max(0, 1 - (height / dome.height) ^ 2))
end

function FloodRules.IsInside(dome: Dome, position: Vector3): boolean
	local offset = position - dome.center
	return offset.Y < dome.height
		and flat(offset).Magnitude <= FloodRules.Width(dome, math.max(0, offset.Y))
end

-- How high the glass stands over a place, for something that flies at `from`. Nil where there is
-- none in its way: beside the dome, over a piece that is gone, and for whoever is under it.
function FloodRules.RoofAt(
	dome: Dome,
	from: Vector3,
	x: number,
	z: number,
	gone: { number }
): number?
	local offset = Vector3.new(x - dome.center.X, 0, z - dome.center.Z)
	local share = offset.Magnitude / dome.radius
	if share >= 1 or FloodRules.IsInside(dome, from) or table.find(gone, sectorOf(offset)) then
		return nil
	end
	return dome.center.Y + dome.height * math.sqrt(1 - share * share)
end

-- How far it sweeps something that stays on its wheels.
function FloodRules.Slide(dome: Dome, strength: number): number
	return FloodRules.SlideFurthest * strength * (if dome.airless then FloodRules.AirPull else 1)
end

return table.freeze(FloodRules)
