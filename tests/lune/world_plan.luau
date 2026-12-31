--!strict

-- Standalone Lune tests for the power stations the cities are planned with (WorldPlan).
-- Run via: ~/.cache/kaiju-ci/qcheck.sh lune tests/lune/world_plan.luau

local process = require("@lune/process")
local roblox = require("@lune/roblox")

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local WorldPlan = require("./support/plan")()
local Vector3 = roblox.Vector3

local passed, failed = 0, 0
local function test(name: string, body: () -> ())
	local ok, problem = pcall(body)
	if ok then
		passed += 1
		print(`  ok    {name}`)
	else
		failed += 1
		print(`  FAIL  {name}: {problem}`)
	end
end

local plan = WorldPlan.Get()

local function flat(a: any, b: any): number
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

test("every city has one power station and no town has any", function()
	local stations = 0
	for _, building in plan.buildings do
		if building.kind == "PowerStation" then
			stations += 1
		end
	end
	assert(#plan.cities == 12 and stations == 12, `{stations} for {#plan.cities} cities`)
	for _, city in plan.cities do
		local building = plan.buildingById[WorldPlan.PowerStationId(city.cityId)]
		assert(building and city.power, `{city.displayName} has none`)
		assert(building.cityId == city.cityId, `{city.displayName}'s belongs to another`)
	end
	for _, town in plan.towns do
		assert(town.power == nil, `{town.cityId} has one`)
	end
end)

test("a power station is inside its city, well away from the core and the hub", function()
	for _, city in plan.cities do
		local at = city.power.Position
		local out = flat(at, city.center)
		assert(out < city.radius, `{city.displayName}: {out} from the middle`)
		local toCore, toHub = flat(at, city.corePosition), flat(at, city.hub.Position)
		assert(toCore > 125, `{city.displayName}: {toCore} from the core`)
		assert(toHub > 90, `{city.displayName}: {toHub} from the hub`)
		assert(flat(at, city.factory.Position) > 60, `{city.displayName}: on the factory`)
	end
end)

test("nothing else is built where a power station stands", function()
	for _, city in plan.cities do
		local station = plan.buildingById[WorldPlan.PowerStationId(city.cityId)]
		for _, building in plan.buildings do
			if
				building ~= station
				and flat(building.cframe.Position, station.cframe.Position) < 200
			then
				-- Corners of each against the faces of the other.
				for _, pair in { { building, station }, { station, building } } do
					for x = -1, 1 do
						for z = -1, 1 do
							local corner = pair[1].cframe
								* roblox.Vector3.new(
									pair[1].size.X / 2 * x,
									0,
									pair[1].size.Z / 2 * z
								)
							local inside = pair[2].cframe:PointToObjectSpace(corner)
							assert(
								math.abs(inside.X) > pair[2].size.X / 2 - 0.5
									or math.abs(inside.Z) > pair[2].size.Z / 2 - 0.5,
								`{city.displayName}: {building.id} overlaps`
							)
						end
					end
				end
			end
		end
		for _, site in city.turretSites do
			local inside = station.cframe:PointToObjectSpace(site.Position)
			assert(
				math.abs(inside.X) > station.size.X / 2 + 4
					or math.abs(inside.Z) > station.size.Z / 2 + 4,
				`{city.displayName}: a gun stands in it`
			)
		end
	end
end)

test("a power station does not stand in the road", function()
	for _, city in plan.cities do
		local station = plan.buildingById[WorldPlan.PowerStationId(city.cityId)]
		for _, block in plan.blocks do
			if block.kind == "Power" and block.cityId == city.cityId then
				local inside = block.frame:ToObjectSpace(station.cframe)
				local turned = math.abs(inside.XVector.X) < 0.5
				local wide = if turned then station.size.Z else station.size.X
				local deep = if turned then station.size.X else station.size.Z
				local overX = math.abs(inside.X) + wide / 2 - block.size.X / 2
				local overZ = math.abs(inside.Z) + deep / 2 - block.size.Y / 2
				print(`        {city.displayName}: block {block.size}, over by {overX}, {overZ}`)
				assert(overX < 12 and overZ < 12, `{city.displayName}: sticks out of its block`)
			end
		end
	end
end)

test("three wild places on each map, in the open and off the roads", function()
	for _, region in WorldPlan.Regions do
		local places = WorldPlan.WildPlacesOf(region.id)
		assert(#places == 3, `{#places} on {region.id}`)
		local treasures = WorldPlan.TreasuresOf(region.id)
		assert(#treasures == 2, `{#treasures} treasures on {region.id}`)
		assert(treasures[1].prize ~= treasures[2].prize, `{region.id}: the same prize twice`)
		table.move(treasures, 1, 2, 4, places)
		for index, place in places do
			for other = 1, index - 1 do
				local apart = flat(places[other].center, place.center)
				assert(apart > 700, `{place.id} is {apart} from {places[other].id}`)
			end
			local at = place.center
			assert(WorldPlan.RegionAt(at.X).id == region.id, `{place.id} is on the other map`)
			assert(WorldPlan.CoastDistance(at.X, at.Z) > 300, `{place.id} is by the edge`)
			assert(WorldPlan.IsOpenCountry(at, place.flat), `{place.id} is in a town`)
			for _, highway in plan.highways do
				for _, point in highway.points do
					local away = flat(point.position, at)
					assert(away > place.flat + 40, `{place.id} is {away} from {highway.name}`)
				end
			end
			for _, lair in WorldPlan.Lairs do
				if lair.region == region.id then
					local away = WorldPlan.LairReach(lair, at.X, at.Z)
					assert(
						away > lair.rimRadius + place.flat,
						`{place.id} is {away} from {lair.id}`
					)
				end
			end
			for _, city in plan.cities do
				if city.region == region.id then
					local away = flat(city.center, at)
					assert(away > 900, `{place.id} is {away} from {city.cityId}`)
				end
			end
		end
	end
end)

test("every city has an airbase on level ground of its own", function()
	for _, city in plan.cities do
		local base = WorldPlan.AirbaseOf(city.cityId) :: any
		assert(base, `{city.cityId} has none`)
		assert(base.region == city.region, `{city.cityId}: on the wrong map`)
		local at = base.center
		assert(flat(at, city.center) - base.flat > city.radius * 1.1, `{city.cityId}: in the city`)
		assert(WorldPlan.CoastDistance(at.X, at.Z) > base.flat + 60, `{city.cityId}: in the sea`)
		assert(WorldPlan.IsOpenCountry(at, base.flat * 0.55), `{city.cityId}: in a town`)
		if city.region == "island" then
			assert(WorldPlan.RiverDistance(at.X, at.Z) > base.flat + 60, `{city.cityId}: river`)
		end
		-- The ring and the guns stand on it, clear of what is built there and of each other.
		assert(flat(base.gate, at) + 20 < base.flat, `{city.cityId}: the ring`)
		assert(#base.guns == 2, `{city.cityId}: {#base.guns} guns`)
		-- So does the stand where they get into a jet: beside the ring and out of the way of
		-- what comes out of the doors, turned to whoever stands in it, on the far side of the
		-- city.
		local stand = base.stand
		local across = base.frame:PointToObjectSpace(stand.Position)
		assert(
			math.abs(across.X) - 4.4 > (if city.region == "island" then 34 else 41),
			`{city.cityId}: the stand is in the way`
		)
		assert(flat(stand.Position, base.gate) < 52, `{city.cityId}: the stand is far off`)
		assert(
			stand.LookVector:Dot((base.gate - stand.Position).Unit) > 0.6,
			`{city.cityId}: the stand has its back to the ring`
		)
		assert(
			flat(stand.Position, city.center) > flat(base.gate, city.center),
			`{city.cityId}: the stand is on the city's side`
		)
		for _, site in base.guns do
			assert(flat(site.Position, stand.Position) > 20, `{city.cityId}: a gun at the stand`)
			local spot = site.Position
			assert(flat(spot, at) + 14 < base.flat, `{city.cityId}: a gun off the level`)
			assert(flat(spot, base.gate) > 20 + 14, `{city.cityId}: a gun in the ring`)
			for _, id in { base.hangar, base.tower } do
				local house = plan.buildingById[id]
				local near = house.cframe:PointToObjectSpace(spot)
				assert(
					math.abs(near.X) > house.size.X / 2 + 13
						or math.abs(near.Z) > house.size.Z / 2 + 13,
					`{city.cityId}: a gun in {id}`
				)
			end
		end
		local nearest = math.huge
		for _, highway in plan.highways do
			for _, point in highway.points do
				nearest = math.min(nearest, flat(point.position, at))
			end
		end
		assert(nearest > base.flat + 24, `{city.cityId}: {nearest} from a road`)
		for _, place in WorldPlan.WildPlaces do
			assert(flat(place.center, at) > place.flat + base.flat, `{city.cityId}: {place.id}`)
		end
		for _, lair in WorldPlan.Lairs do
			if lair.region == city.region then
				local away = WorldPlan.LairReach(lair, at.X, at.Z)
				assert(away > lair.rimRadius + base.flat, `{city.cityId}: {away} from {lair.id}`)
			end
		end
		local steepest = 0
		for turn = 0, 35 do
			local angle = turn / 36 * math.pi * 2
			local before = at.Y
			for distance = 0, base.clear, 12 do
				local x = at.X + math.cos(angle) * distance
				local z = at.Z + math.sin(angle) * distance
				local height = WorldPlan.BaseHeight(x, z)
				if distance <= base.flat then
					assert(math.abs(height - at.Y) < 0.6, `{city.cityId}: {height - at.Y} off`)
				end
				steepest = math.max(steepest, math.abs(height - before) / 12)
				before = height
			end
		end
		print(`        {city.cityId}: {math.round(nearest)} from a road, bank {steepest}`)
		for _, id in { base.hangar, base.tower } do
			local building = plan.buildingById[id]
			assert(building and building.cityId == city.cityId, `{id} is missing`)
			local reach = Vector3.new(building.size.X, 0, building.size.Z).Magnitude / 2
			assert(
				flat(building.cframe.Position, at) + reach < base.flat + 10,
				`{id}: off the level`
			)
			if city.region ~= "island" then
				local dome = WorldPlan.DomeOf(city)
				local gap = flat(building.cframe.Position, dome.center) - reach - dome.radius
				assert(gap > 30, `{id}: {gap} from the glass`)
			end
		end
	end
end)

test("the ground of cities and towns is as level as it was", function()
	for _, group in { plan.cities, plan.towns } do
		for _, city in group do
			for turn = 0, 23 do
				local angle = turn / 24 * math.pi * 2
				for share = 0, 1.05, 0.15 do
					local x = city.center.X + math.cos(angle) * city.radius * share
					local z = city.center.Z + math.sin(angle) * city.radius * share
					local off = WorldPlan.BaseHeight(x, z) - city.center.Y
					local wet = WorldPlan.CoastDistance(x, z) < 90
						or (city.region == "island" and WorldPlan.RiverDistance(x, z) < 190)
					assert(wet or math.abs(off) < 0.9, `{city.cityId}: {off} at {share}`)
				end
			end
		end
	end
end)

test("the ring of a wild place is level, and there is a way in from all round", function()
	for _, place in WorldPlan.WildPlaces do
		local open = 0
		for turn = 0, 23 do
			local angle = turn / 24 * math.pi * 2
			local before = place.center.Y
			local climb = 0
			for distance = 0, place.clear, 10 do
				local x = place.center.X + math.cos(angle) * distance
				local z = place.center.Z + math.sin(angle) * distance
				-- Under water it may be as steep as it likes.
				local height = math.max(WorldPlan.BaseHeight(x, z), 0)
				if distance <= 60 then
					assert(
						math.abs(height - place.center.Y) < 1,
						`{place.id}: {height} at {distance}`
					)
				end
				climb = math.max(climb, math.abs(height - before) / 10)
				before = height
			end
			open += if climb < 0.9 then 1 else 0
		end
		-- There may be a cliff on one side of it, as there may be anywhere.
		print(`        {place.id}: open on {open} sides of 24`)
		assert(open >= 12, `{place.id} can only be entered from {open} sides of 24`)
	end
end)

test("two sky nests on each map, out in the country on level ground", function()
	for _, region in WorldPlan.Regions do
		local nests = WorldPlan.NestsOf(region.id)
		assert(#nests == 2, `{#nests} on {region.id}`)
		assert(flat(nests[1].center, nests[2].center) > 1200, `{region.id}: side by side`)
		for _, nest in nests do
			local at = nest.center
			assert(WorldPlan.RegionAt(at.X).id == region.id, `{nest.id} is on the other map`)
			assert(WorldPlan.Nest(nest.id) == nest and WorldPlan.NestAt(at.X, at.Z, 0) == nest)
			assert(WorldPlan.CoastDistance(at.X, at.Z) > 300, `{nest.id} is by the edge`)
			assert(WorldPlan.IsOpenCountry(at, nest.flat), `{nest.id} is in a town`)
			assert(not WorldPlan.WildAt(at.X, at.Z, 220), `{nest.id} is in a wild place`)
			assert(not WorldPlan.AirbaseAt(at.X, at.Z, 200), `{nest.id} is by an airbase`)
			assert(not WorldPlan.OutpostAt(at.X, at.Z, 160), `{nest.id} is by an outpost`)
			if region.id == "island" then
				assert(WorldPlan.RiverDistance(at.X, at.Z) > nest.clear, `{nest.id}: river`)
			end
			for _, highway in plan.highways do
				for _, point in highway.points do
					local away = flat(point.position, at)
					assert(away > nest.clear + 60, `{nest.id} is {away} from {highway.name}`)
				end
			end
			for _, lair in WorldPlan.Lairs do
				if lair.region == region.id then
					local away = WorldPlan.LairReach(lair, at.X, at.Z)
					assert(away > lair.rimRadius + nest.clear, `{nest.id}: {away} from {lair.id}`)
				end
			end
			for _, city in plan.cities do
				if city.region == region.id then
					local away = flat(city.center, at) - city.radius
					assert(away > 260, `{nest.id} is {away} from {city.cityId}`)
				end
			end
			local steepest, open = 0, 0
			for turn = 0, 23 do
				local angle = turn / 24 * math.pi * 2
				local before, climb = at.Y, 0
				for distance = 0, nest.clear, 10 do
					local height = WorldPlan.BaseHeight(
						at.X + math.cos(angle) * distance,
						at.Z + math.sin(angle) * distance
					)
					if distance <= nest.flat then
						assert(math.abs(height - at.Y) < 1, `{nest.id}: {height} at {distance}`)
					end
					climb = math.max(climb, math.abs(height - before) / 10)
					before = height
				end
				steepest = math.max(steepest, climb)
				open += if climb < 0.9 then 1 else 0
			end
			print(`        {nest.id}: open on {open} sides of 24, {steepest} at the steepest`)
			assert(open >= 16, `{nest.id} can only be entered from {open} sides of 24`)
		end
	end
end)

test("two guns stand in front of every power station, off the road", function()
	for _, city in plan.cities do
		local station = plan.buildingById[WorldPlan.PowerStationId(city.cityId)]
		assert(#city.powerGuns == 2, `{city.displayName}: {#city.powerGuns}`)
		local from = roblox.Vector3.new(WorldPlan.RegionAt(city.center.X).originX, 0, 0)
		for _, site in city.powerGuns do
			local inside = station.cframe:PointToObjectSpace(site.Position)
			local gap = math.max(
				math.abs(inside.X) - station.size.X / 2,
				math.abs(inside.Z) - station.size.Z / 2
			)
			assert(gap > 9 and gap < 20, `{city.displayName}: {gap} from the station`)
			assert(
				flat(site.Position, from) < flat(station.cframe.Position, from),
				`{city.displayName}: behind it`
			)
			local ahead = site.Position + site.LookVector * 40
			assert(
				flat(ahead, station.cframe.Position) > flat(site.Position, station.cframe.Position),
				`{city.displayName}: faces the station`
			)
			for _, block in plan.blocks do
				if block.kind == "Power" and block.cityId == city.cityId then
					local at = block.frame:PointToObjectSpace(site.Position)
					assert(
						math.abs(at.X) + 8 < block.size.X / 2
							and math.abs(at.Z) + 8 < block.size.Y / 2,
						`{city.displayName}: in the road`
					)
				end
			end
		end
		assert(flat(city.powerGuns[1].Position, city.powerGuns[2].Position) > 30, "too close")
	end
	for _, town in plan.towns do
		assert(#town.powerGuns == 0, `{town.cityId} has guns`)
	end
end)

test("a player's kaiju wakes on the quickest way to a town", function()
	local AT_MOST = { StormPeak = 1100, Quarry = 1250, Rift = 1800, GreatCrater = 1050 }
	for id, lair in WorldPlan.Lairs do
		local ways = WorldPlan.WaysOut(lair)
		assert(#ways == #WorldPlan.CitiesOf(lair.region), `{id}: {#ways} ways out`)
		local at, ahead = WorldPlan.PlayerKaijuSpawn(id)
		local way = WorldPlan.QuickestWayOut(lair, at, ahead)
		assert(
			way and ahead:Dot(((way.gap - at) * Vector3.new(1, 0, 1)).Unit) > 0.98,
			`{id}: it looks somewhere else`
		)
		local walk = flat(way.gap, at) + way.onward
		assert(walk < AT_MOST[id], `{id}: {walk}`)
		for _, other in ways do
			assert(
				flat(other.gap, lair.center) + other.onward > walk,
				`{id}: there is a shorter way`
			)
		end
		-- Still in the lair, on its level floor, and so is the way ahead.
		assert(WorldPlan.LairAt(at) == lair and flat(at, lair.center) < lair.floorRadius, id)
		local ground = WorldPlan.BaseHeight(at.X, at.Z)
		for _, reach in { -40, 40, 80 } do
			local step = at + ahead * reach
			local height = WorldPlan.BaseHeight(step.X, step.Z)
			assert(math.abs(height - ground) < 6, `{id}: {height} at {reach}`)
		end
	end
end)

-- The corners of a building, the middles of its sides and its middle, from above.
local function footprint(building: any): { any }
	local points = {}
	for x = -1, 1 do
		for z = -1, 1 do
			table.insert(
				points,
				building.cframe * Vector3.new(building.size.X / 2 * x, 0, building.size.Z / 2 * z)
			)
		end
	end
	return points
end

local function covers(building: any, point: any, margin: number): boolean
	local inside = building.cframe:PointToObjectSpace(point)
	return math.abs(inside.X) < building.size.X / 2 + margin
		and math.abs(inside.Z) < building.size.Z / 2 + margin
end

test("every lair has an outpost on the way to the nearest town, a short walk away", function()
	local found = 0
	for id, lair in WorldPlan.Lairs do
		local outpost = WorldPlan.Outposts[id]
		assert(outpost and outpost.region == lair.region, `{id} has none on its map`)
		found += 1
		local at, ahead = WorldPlan.PlayerKaijuSpawn(id)
		local walk = flat(outpost.center, at)
		assert(walk >= 300 and walk <= 450, `{id}: {walk} from where the kaiju starts`)
		local right = Vector3.new(-ahead.Z, 0, ahead.X)
		local way = WorldPlan.QuickestWayOut(lair, at, ahead)
		local side = math.sign((way.town.center - at):Dot(right))
		local nearest, first = math.huge, math.huge
		for _, name in outpost.buildings do
			local building = plan.buildingById[name]
			assert(building and building.cityId == outpost.id, `{name} is missing`)
			for _, point in footprint(building) do
				nearest = math.min(nearest, (point - at):Dot(right) * side)
				first = math.min(first, flat(point, at))
				local off = point - at
				assert(off:Dot(ahead) > 0, `{name} is behind the kaiju`)
			end
		end
		-- Clear of the line it walks, on the side it turns to anyway.
		print(
			`        {id}: {math.round(walk)} off, first wall at {math.round(first)}, {math.round(
				nearest
			)} beside the way`
		)
		assert(nearest > 18 and nearest < 105, `{id}: {nearest} beside the way out`)
		assert(
			WorldPlan.LairReach(lair, outpost.center.X, outpost.center.Z) > lair.rimRadius + 60,
			`{id}: inside the lair`
		)
	end
	assert(found == 4, `{found} outposts`)
end)

test("an outpost stands on level ground, clear of everything else", function()
	for id, outpost in WorldPlan.Outposts do
		local at = outpost.center
		local reach = WorldPlan.OutpostYard.Magnitude
		assert(WorldPlan.CoastDistance(at.X, at.Z) > reach + 100, `{id}: by the edge`)
		assert(WorldPlan.RiverDistance(at.X, at.Z) > reach + 100, `{id}: in the river or the lake`)
		assert(WorldPlan.IsOpenCountry(at, reach + 230), `{id}: counts as part of a town`)
		assert(WorldPlan.CityAt(at) == nil, `{id}: in a city`)
		assert(WorldPlan.WildAt(at.X, at.Z, reach + 60) == nil, `{id}: in a wild place`)
		assert(WorldPlan.AirbaseAt(at.X, at.Z, reach + 60) == nil, `{id}: on an airbase`)
		for _, highway in plan.highways do
			for _, point in highway.points do
				local away = flat(point.position, at)
				assert(away > reach + highway.halfWidth + 60, `{id}: {away} from {highway.name}`)
			end
		end
		for index, name in outpost.buildings do
			local building = plan.buildingById[name]
			for _, point in footprint(building) do
				assert(WorldPlan.OutpostAt(point.X, point.Z, 0) == outpost, `{name}: off the yard`)
				local off = WorldPlan.BaseHeight(point.X, point.Z) - building.cframe.Y
				assert(off > -0.6 and off < 1, `{name}: the ground is {off} off`)
			end
			for other = 1, #outpost.buildings do
				if other == index then
					continue
				end
				for _, point in footprint(plan.buildingById[outpost.buildings[other]]) do
					assert(not covers(building, point, 1.5), `{name} runs into {other}`)
				end
			end
		end
		assert(WorldPlan.OutpostAt(at.X + 400, at.Z, 0) == nil, `{id}: too big a yard`)
	end
end)

test("the yard of an outpost is filled up, never dug, and can be walked onto", function()
	-- The same world without them.
	local fs = require("@lune/fs")
	local source = fs.readFile("src/shared/World/WorldPlan.luau")
	local bare, count = string.gsub(
		source,
		"for _, outpost in YARDS%[regionId%] do",
		"for _, outpost in {} :: { Outpost } do"
	)
	assert(count == 1, "the yards are filled somewhere else now")
	local Without = require("./support/plan")(bare)
	for id, outpost in WorldPlan.Outposts do
		local most, open = 0, 0
		for turn = 0, 23 do
			local angle = turn / 24 * math.pi * 2
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local before, climb = outpost.center.Y, 0
			for distance = 0, 170, 6 do
				local x = outpost.center.X + out.X * distance
				local z = outpost.center.Z + out.Z * distance
				local now, was = WorldPlan.BaseHeight(x, z), Without.BaseHeight(x, z)
				assert(now >= was - 0.01, `{id}: {was - now} dug away at {distance}`)
				assert(distance < 120 or now == was, `{id}: felt {distance} off`)
				most = math.max(most, now - was)
				if distance <= 120 then
					climb = math.max(climb, math.abs(now - before) / 6)
				end
				before = now
			end
			-- As steep as the way into a wild place may be.
			open += if climb < 0.9 then 1 else 0
			-- It faces the way out of the lair, which is where the kaiju is.
			assert(
				climb < 0.9 or out:Dot(outpost.frame.LookVector) < 0.3,
				`{id}: too steep on the side of the kaiju: {climb}`
			)
		end
		print(`        {id}: filled {most} at most, open on {open} sides of 24`)
		assert(most < 16 and open >= 18, `{id}: {most} high, open on {open} sides`)
	end
end)

test("an outpost goes down in one or two smashes and is a good first bite", function()
	local fs = require("@lune/fs")
	local thresholds = string.match(
		fs.readFile("src/shared/EconomyContract.luau"),
		"EvolutionThresholds = table.freeze%({ (%d+)"
	)
	local damage = string.match(fs.readFile("src/shared/Config.luau"), "BasicAttackDamage = (%d+)")
	-- The weakest fists of the four.
	local weakest = math.huge
	for times in string.gmatch(fs.readFile("src/shared/KaijuRoster.luau"), "smash = ([%d%.]+)") do
		weakest = math.min(weakest, tonumber(times) :: number)
	end
	assert(thresholds and damage and weakest < 2, "the numbers have moved")
	local first = tonumber(thresholds) :: number
	local smash = (tonumber(damage) :: number) * weakest
	for id, outpost in WorldPlan.Outposts do
		local pays, topples = 0, 0
		assert(#outpost.buildings >= 3 and #outpost.buildings <= 6, `{id}: {#outpost.buildings}`)
		for _, name in outpost.buildings do
			local building = plan.buildingById[name]
			assert(building.health <= smash * 2, `{name} takes more than two smashes`)
			assert(WorldPlan.IsOutpost(building.cityId), building.cityId)
			assert(not string.find(building.cityId, "^Town"), `{name} would count as a town`)
			pays += building.energy
			-- Tall and slender enough to fall over like a tree (TimberRules).
			topples += if building.size.Y >= 45
					and building.size.Y >= building.size.X * 1.15
				then 1
				else 0
		end
		print(`        {id}: {pays} of {first}`)
		-- Enough to see the ring fill, and a town still has to come down.
		assert(pays >= first * 0.2 and pays <= first * 0.3, `{id}: {pays} of {first}`)
		assert(topples >= 1, `{id}: nothing in it topples`)
	end
	for _, group in { plan.cities, plan.towns } do
		for _, city in group do
			assert(not WorldPlan.IsOutpost(city.cityId), city.cityId)
		end
	end
end)

test("the guns of all three maps leave room for four cities full of built ones", function()
	local turrets = (luau.load(fs.readFile("src/shared/Config.luau"), {
		debugName = "Config",
		environment = setmetatable(
			{ Vector3 = roblox.Vector3, CFrame = roblox.CFrame },
			{ __index = _G }
		) :: any,
	})() :: any).Turrets
	local own = 0
	for _, city in plan.cities do
		local base = WorldPlan.AirbaseOf(city.cityId)
		own += #city.turretSites + #city.powerGuns + (if base then #base.guns else 0)
	end
	print(`        {own} come with the maps`)
	assert(
		turrets.MaximumPlacedPerPlayer <= turrets.MaximumPlacedPerCity
			and own + 4 * turrets.MaximumPlacedPerCity <= turrets.MaximumActive,
		`{own} of {turrets.MaximumActive} are gone before anybody builds one`
	)
end)

print(`{passed} passed, {failed} failed`)
process.exit(if failed == 0 then 0 else 1)
