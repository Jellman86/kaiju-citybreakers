--!strict

-- Writes down which ground TerrainSculptor would paint on every eight studs of the three
-- maps, for far.py to make the land on the horizon from and map.py the maps on the screen.
-- Run in Lune from the root of the repository: lune run tools/landform/paint.luau <data folder>

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")

local folder = process.args[1] or "landform"
local WorldPlan, Land = require("../../tests/lune/support/plan")()
local MoonGrounds = require("../../tests/lune/support/moon_grounds")(WorldPlan)

-- The rules are the sculptor's own. It keeps them to itself, so they are taken out here.
local source = fs.readFile("src/server/World/TerrainSculptor.luau")
local ending = "return table.freeze(TerrainSculptor)"
local cut = string.find(source, "\n" .. ending, 1, true)
assert(cut, "The sculptor does not end the way it did")
source = string.sub(source, 1, cut)
	.. "return { surface = surfaceMaterial, slots = SLOTS, "
	.. "of = function(isMoon) moon = isMoon end }"
local sculptor = luau.load(source, {
	debugName = "TerrainSculptor",
	environment = {
		Vector2 = roblox.Vector2,
		Vector3 = roblox.Vector3,
		Color3 = roblox.Color3,
		Enum = roblox.Enum,
		game = {
			GetService = function(_self: any, _name: string): any
				return {
					Shared = {
						World = {
							Land = "Land",
							MoonGrounds = "MoonGrounds",
							WorldPlan = "WorldPlan",
						},
					},
				}
			end,
		},
		require = function(name: any): any
			return if name == "Land"
				then Land
				elseif name == "MoonGrounds" then MoonGrounds
				else WorldPlan
		end,
	} :: { [string]: any },
})()

local slots = {}
for _, slot in sculptor.slots do
	local tint = slot.tint
	table.insert(slots, {
		slot = slot.slot,
		variant = slot.variant,
		tint = { tint.R * 255, tint.G * 255, tint.B * 255 },
	})
end
fs.writeFile(`{folder}/slots.json`, serde.encode("json", slots))

-- The sculptor also cuts the highways into the hills.
local roads = {} :: { string }
for _, highway in WorldPlan.Get().highways do
	for index = 2, #highway.points do
		local a, b = highway.points[index - 1].position, highway.points[index].position
		table.insert(
			roads,
			string.format(
				"%s %.1f %.1f %.1f %.1f %.1f %.1f",
				WorldPlan.RegionAt(a.X).id,
				a.X,
				a.Y,
				a.Z,
				b.X,
				b.Y,
				b.Z
			)
		)
	end
end
fs.writeFile(`{folder}/roads.txt`, table.concat(roads, "\n") .. "\n")

-- Every street, block and building, for the towns as they look from the next mountain.
local towns = {} :: { string }
local function put(format: string, ...: any)
	table.insert(towns, string.format(format, ...))
end
for _, block in WorldPlan.Get().blocks do
	local c = block.corners
	put(
		"block %s %s %.1f %.1f %.1f %.1f %.1f %.1f %.1f %.1f",
		WorldPlan.RegionAt(block.center.X).id,
		block.kind,
		c[1].X,
		c[1].Z,
		c[2].X,
		c[2].Z,
		c[3].X,
		c[3].Z,
		c[4].X,
		c[4].Z
	)
end
for _, street in WorldPlan.Get().streets do
	local a, b = street.from, street.to
	local region = WorldPlan.RegionAt(a.X).id
	put("street %s %.1f %.1f %.1f %.1f %.1f", region, a.X, a.Z, b.X, b.Z, street.halfWidth)
end
for _, building in WorldPlan.Get().buildings do
	local at, side, size = building.cframe.Position, building.cframe.XVector, building.size
	put(
		"building %s %s %s %.1f %.1f %.1f %.4f %.4f %.1f %.1f %.1f %d %s",
		WorldPlan.RegionAt(at.X).id,
		building.cityId,
		building.style,
		at.X,
		at.Y,
		at.Z,
		side.X,
		side.Z,
		size.X,
		size.Y,
		size.Z,
		building.seed % 9973,
		building.kind
	)
end
for _, region in { WorldPlan.Deep, WorldPlan.Moon } do
	for _, city in WorldPlan.CitiesOf(region.id) do
		local at = city.center
		put(
			"dome %s %s %.1f %.1f %.1f %.1f %.1f",
			region.id,
			city.cityId,
			at.X,
			at.Y,
			at.Z,
			WorldPlan.DomeRadius,
			WorldPlan.DomeHeight
		)
	end
end
fs.writeFile(`{folder}/towns.txt`, table.concat(towns, "\n") .. "\n")

local STEP = 8
for _, region in { WorldPlan.Island, WorldPlan.Deep, WorldPlan.Moon } do
	sculptor.of(region == WorldPlan.Moon)
	local side = region.halfExtent * 2 / STEP
	local out = buffer.create(side * side)
	local heights = table.create(side * side, 0)
	local function place(row: number, column: number): (number, number)
		return region.originX - region.halfExtent + (column + 0.5) * STEP,
			-region.halfExtent + (row + 0.5) * STEP
	end
	for row = 0, side - 1 do
		for column = 0, side - 1 do
			local x, z = place(row, column)
			heights[row * side + column + 1] = WorldPlan.BaseHeight(x, z)
		end
	end
	local floats = buffer.create(side * side * 4)
	for row = 0, side - 1 do
		for column = 0, side - 1 do
			local function at(r: number, c: number): number
				return heights[math.clamp(r, 0, side - 1) * side + math.clamp(c, 0, side - 1) + 1]
			end
			local x, z = place(row, column)
			local sx = (at(row, column + 1) - at(row, column - 1)) / (2 * STEP)
			local sz = (at(row + 1, column) - at(row - 1, column)) / (2 * STEP)
			local height = at(row, column)
			local index = row * side + column
			local slope = math.sqrt(sx * sx + sz * sz)
			buffer.writeu8(out, index, sculptor.surface(x, z, height, slope, 0))
			buffer.writef32(floats, index * 4, height)
		end
	end
	fs.writeFile(`{folder}/{region.id}.surface`, out)
	fs.writeFile(`{folder}/{region.id}.heights`, floats)
	print(region.id, side)
end
