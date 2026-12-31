--!strict

-- Where the computer's kaiju can go to be left alone, and the ways round a city that it can
-- walk to when it comes back. Worked out once for a round from the plan of the world, which
-- is handed in: there is nothing of Roblox's here.
local Refuges = {}

export type Kind = "Lair" | "Wild" | "Open"
export type Refuge = { id: string, kind: Kind, position: Vector3 }

-- How far outside its last houses the open country round a city is looked at.
local OPEN_OUT = 640
local OPEN_BEARINGS = 8
local OPEN_APART = 380
local SIDE_OUT = 170
local SIDE_BEARINGS = 12
-- Clear of the towns, the other places and the shore.
local FROM_TOWNS, FROM_CITIES, FROM_PLACES, FROM_SHORE = 120, 230, 220, 140
local SIDE_SHORE = 60
-- Room to stand: how far round it is looked at, and how much the ground may differ there.
local ROOM, UNEVEN = 40, 17
local DRY = 3

local function flatDistance(a: Vector3, b: Vector3): number
	return ((a - b) * Vector3.new(1, 0, 1)).Magnitude
end

local function standsAt(plan: any, x: number, z: number, shore: number): Vector3?
	if plan.CoastDistance(x, z) < shore then
		return nil
	end
	local height = plan.BaseHeight(x, z)
	if height < DRY then
		return nil
	end
	for _, step in { { ROOM, 0 }, { -ROOM, 0 }, { 0, ROOM }, { 0, -ROOM } } do
		if math.abs(plan.BaseHeight(x + step[1], z + step[2]) - height) > UNEVEN then
			return nil
		end
	end
	return Vector3.new(x, height, z)
end

local function onRing(city: any, out: number, index: number, count: number): (number, number)
	local angle = index / count * math.pi * 2
	local reach = city.radius * 1.1 + out
	return city.center.X + math.cos(angle) * reach, city.center.Z + math.sin(angle) * reach
end

-- `plan` is WorldPlan. First its own lair, then the wild places, then open country.
function Refuges.For(plan: any, lairId: string): { Refuge }
	local lair = plan.Lairs[lairId]
	local found: { Refuge } = { { id = lair.id, kind = "Lair", position = lair.center } }
	for _, place in plan.WildPlacesOf(lair.region) do
		table.insert(found, { id = place.id, kind = "Wild", position = place.center })
	end
	for _, city in plan.CitiesOf(lair.region) do
		for index = 1, OPEN_BEARINGS do
			local x, z = onRing(city, OPEN_OUT, index, OPEN_BEARINGS)
			local spot = standsAt(plan, x, z, FROM_SHORE)
			if
				not spot
				or not plan.IsOpenCountry(spot, FROM_TOWNS)
				or not plan.IsClearOfCities(spot, FROM_CITIES)
				or plan.LairAt(spot)
				-- Something waits there for whoever is first. It does not sit on that by chance.
				or plan.WildAt(x, z, FROM_PLACES)
				or plan.NestAt(x, z, FROM_PLACES)
			then
				continue
			end
			local isApart = true
			for _, other in found do
				isApart = isApart and flatDistance(other.position, spot) > OPEN_APART
			end
			if isApart then
				table.insert(
					found,
					{ id = `{city.cityId}:{index}`, kind = "Open", position = spot }
				)
			end
		end
	end
	return found
end

-- Places just outside a city, all the way round it, where there is ground to stand on.
function Refuges.Sides(plan: any, city: any): { Vector3 }
	local found = {} :: { Vector3 }
	for index = 1, SIDE_BEARINGS do
		local x, z = onRing(city, SIDE_OUT, index, SIDE_BEARINGS)
		local spot = standsAt(plan, x, z, SIDE_SHORE)
		if spot then
			table.insert(found, spot)
		end
	end
	return found
end

return table.freeze(Refuges)
