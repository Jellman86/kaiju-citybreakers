--!strict

-- What the simulation needs to know about the maps, read from the real world plan: how far
-- it is from each lair to food and from there to a city, what a town feeds, what stands in a
-- city, and how many of its guns reach its core and its power station.
-- Run on its own it prints the table: qcheck.sh lune tools/balance/world.luau

local load = require("./shared")

local WorldPlan = load("WorldPlan")
local CityRuin = load("CityRuin")
local TimberRules = load("TimberRules")
local TurretDefinitions = load("TurretDefinitions")
local World = {}

export type City = {
	id: string,
	region: string,
	radius: number,
	buildings: number,
	-- Buildings by what they can take.
	byHealth: { [number]: number },
	energy: number,
	guns: { string },
	-- Of the guns that come with it (without the guards): how many of them reach the core and
	-- the station from where they stand, by tier.
	reachCore: { number },
	reachStation: { number },
	-- And how far from both each of them stands.
	toCore: { number },
	toStation: { number },
	coreToStation: number,
	-- Of its buildings, the share that falls over like a tree (TimberRules).
	tall: number,
}
export type Region = {
	id: string,
	cities: { City },
	-- Averages over its towns and cities, in studs.
	lairToTown: number,
	townToTown: number,
	townToCity: number,
	cityToCity: number,
	townEnergy: number,
	townBuildings: number,
	towns: number,
}

local function flat(a: any, b: any): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

local function average(list: { number }): number
	local sum = 0
	for _, value in list do
		sum += value
	end
	return if #list > 0 then sum / #list else 0
end

-- Total Destruction: a kaiju that always goes for the nearest building and hits up to three
-- at a time with so much each, once every `SWING` seconds.
local SWING = 0.6
-- A smash is a box that ends 107 studs in front of a kaiju that has just woken and is 124 wide
-- (Config.Combat.BasicAttackHitboxSize, KaijuForm). Nobody aims it that well.
local ARM = 60
export type Flat = {
	-- Until the city falls: studs on foot, and seconds of hitting.
	walk: number,
	hits: number,
	-- What a repair could give back about halfway through, as a share of what has to be broken.
	mend: number,
}
local flattened = {} :: { [string]: Flat }
function World.Flatten(cityId: string, cities: number, second: number, armour: number): Flat
	local blow = math.max(1, math.round(second * SWING * 2) / 2)
	local key = `{cityId} {cities} {blow} {armour}`
	if flattened[key] then
		return flattened[key]
	end
	local all = {} :: { any }
	local whole = 0
	for _, building in WorldPlan.Get().buildings do
		if building.cityId == cityId then
			table.insert(all, {
				at = building.cframe.Position,
				wide = (building.size.X + building.size.Z) / 4,
				most = building.health,
				health = building.health,
			})
			whole += CityRuin.Weight(building.health)
		end
	end
	local city = WorldPlan.CityById(cityId)
	local at, wide = { X = city.center.X + city.radius, Z = city.center.Z }, 0
	local lost, walked, swings = 0, 0, 0
	local _, needed = CityRuin.Left(whole, 0, #all, cities)
	local mend = 0
	local function hit(one: any, amount: number)
		if one.health <= 0 then
			return
		end
		local harm = math.min(one.health, amount)
		one.health -= harm
		lost += CityRuin.Weight(one.most) * harm / one.most
		if one.health > 1e-6 then
			return
		end
		one.health = 0
		local near = {}
		for _, other in all do
			local gap = flat(one.at, other.at) - one.wide - other.wide
			if other ~= one and gap < CityRuin.NeighbourReach then
				table.insert(near, { one = other, gap = gap })
			end
		end
		table.sort(near, function(a, b)
			return a.gap < b.gap
		end)
		for index = 1, math.min(#near, CityRuin.Neighbours) do
			hit(near[index].one, near[index].one.most * CityRuin.NeighbourShare)
		end
	end
	while lost < needed and swings < 2000 do
		local reach = {}
		for _, one in all do
			if one.health > 0 then
				table.insert(reach, { one = one, gap = flat(at, one.at) - wide - one.wide })
			end
		end
		table.sort(reach, function(a, b)
			return a.gap < b.gap
		end)
		if reach[1].gap > ARM then
			walked += reach[1].gap - ARM
			at = reach[1].one.at
			for _, each in reach do
				each.gap = flat(at, each.one.at) - each.one.wide
			end
		end
		swings += 1
		for index = 1, math.min(3, #reach) do
			local each = reach[index]
			if each.gap < ARM then
				hit(each.one, blow * CityRuin.DamageShareOf(each.one.most, cities, #all, armour))
			end
		end
		if mend == 0 and lost > needed / 2 then
			for _, one in all do
				if one.health > 0 then
					mend += CityRuin.Weight(one.most) * math.min(
						CityRuin.MendShare,
						1 - one.health / one.most
					) / needed
				end
			end
		end
	end
	flattened[key] = { walk = walked, hits = swings * SWING, mend = mend }
	return flattened[key]
end

function World.Read(): { [string]: Region }
	local plan = WorldPlan.Get()
	local regions = {} :: { [string]: Region }
	for _, region in WorldPlan.Regions do
		local cities = {} :: { City }
		local centers, towns = {} :: { any }, {} :: { any }
		for index, city in plan.cities do
			if city.region ~= region.id then
				continue
			end
			-- As LivingWorldService deals them out.
			local kinds = { "Cannon", if index % 2 == 0 then "Minigun" else "MachineGun", "Rocket" }
			local guns, reachCore, reachStation = {}, { 0, 0, 0 }, { 0, 0, 0 }
			local toCore, toStation = {} :: { number }, {} :: { number }
			for site, frame in city.turretSites do
				local kind = kinds[(site - 1) % #kinds + 1]
				table.insert(guns, kind)
				table.insert(toCore, flat(frame.Position, city.corePosition))
				table.insert(toStation, flat(frame.Position, city.power.Position))
				for tier = 1, 3 do
					local range = TurretDefinitions.Get(kind, tier).Range
					if flat(frame.Position, city.corePosition) <= range then
						reachCore[tier] += 1
					end
					if flat(frame.Position, city.power.Position) <= range then
						reachStation[tier] += 1
					end
				end
			end
			local tall = 0
			local count, energy, byHealth = 0, 0, {} :: { [number]: number }
			for _, building in plan.buildings do
				if building.cityId == city.cityId then
					count += 1
					tall += if TimberRules.IsTall(building.size) then 1 else 0
					energy += building.energy
					byHealth[building.health] = (byHealth[building.health] or 0) + 1
				end
			end
			table.insert(centers, city.center)
			table.insert(cities, {
				id = city.cityId,
				region = region.id,
				radius = city.radius,
				buildings = count,
				byHealth = byHealth,
				energy = energy,
				guns = guns,
				reachCore = reachCore,
				reachStation = reachStation,
				toCore = toCore,
				toStation = toStation,
				coreToStation = flat(city.corePosition, city.power.Position),
				tall = tall / math.max(1, count),
			})
		end
		local energies, sizes = {} :: { number }, {} :: { number }
		for _, town in plan.towns do
			if WorldPlan.RegionAt(town.center.X).id ~= region.id then
				continue
			end
			table.insert(towns, town.center)
			local energy, count = 0, 0
			for _, building in plan.buildings do
				if building.cityId == town.cityId then
					energy += building.energy
					count += 1
				end
			end
			table.insert(energies, energy)
			table.insert(sizes, count)
		end
		local fromLair, between, toCity, apart = {}, {}, {}, {}
		for id in WorldPlan.Lairs :: any do
			local spawn = WorldPlan.KaijuSpawn(id).Position
			if WorldPlan.RegionAt(spawn.X).id == region.id then
				local nearest = math.huge
				for _, town in towns do
					nearest = math.min(nearest, flat(spawn, town))
				end
				table.insert(fromLair, nearest)
			end
		end
		for index, town in towns do
			local nearest = math.huge
			for other, position in towns do
				if other ~= index then
					nearest = math.min(nearest, flat(town, position))
				end
			end
			table.insert(between, nearest)
			for _, center in centers do
				table.insert(toCity, flat(town, center))
			end
		end
		for index, center in centers do
			for other, position in centers do
				if other ~= index then
					table.insert(apart, flat(center, position))
				end
			end
		end
		regions[region.id] = {
			id = region.id,
			cities = cities,
			lairToTown = average(fromLair),
			townToTown = average(between),
			townToCity = average(toCity),
			cityToCity = average(apart),
			townEnergy = average(energies),
			townBuildings = average(sizes),
			towns = #towns,
		}
	end
	return regions
end

function World.Print()
	print("\n== THE MAPS (from WorldPlan)")
	for _, id in { "island", "deep", "moon" } do
		local region = World.Read()[id]
		print(
			string.format(
				"%s: %d towns of %.0f buildings and %.0f energy; studs lair-town %.0f, town-town %.0f, town-city %.0f, city-city %.0f",
				id,
				region.towns,
				region.townBuildings,
				region.townEnergy,
				region.lairToTown,
				region.townToTown,
				region.townToCity,
				region.cityToCity
			)
		)
		for _, city in region.cities do
			local health = {} :: { string }
			for _, amount in { 3, 6, 12, 20, 30 } do
				table.insert(health, `{city.byHealth[amount] or 0}x{amount}`)
			end
			print(
				string.format(
					"  %-14s radius %3.0f  %3d buildings (%s)  %d guns; reach core %s, station %s of tiers 1/2/3; core-station %.0f",
					city.id,
					city.radius,
					city.buildings,
					table.concat(health, " "),
					#city.guns,
					table.concat(city.reachCore :: any, "/"),
					table.concat(city.reachStation :: any, "/"),
					city.coreToStation
				)
			)
		end
	end
end

return table.freeze(World)
