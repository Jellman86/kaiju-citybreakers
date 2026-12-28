--!strict

-- The land too far off for Roblox to draw. How far it draws depends on the machine: on a
-- tablet the ground and the houses stop about 1,700 studs away. So the whole of a map is
-- also here as a few light meshes made from the same heights, streets and houses
-- (tools/landform/far.py). The land lies just under the real ground everywhere, which
-- covers it as somebody comes near.
--
-- Whether something is too far away is measured to the box round its mesh, and each of
-- these reaches from one side of the map to the other, so they are never left out.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CityState = require(ReplicatedStorage.Shared.World.CityState)
local FarPieces = require(script.Parent.FarPieces)
local IslandSky = require(script.Parent.IslandSky)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local FarLand = {}

-- The real ground is drawn more roughly the further off it is.
local UNDER = 2
-- Where the houses start to go missing, and how many of a city may have fallen before it
-- is not worth pretending that it stands.
local HOUSES_DRAWN = 1650
local STANDING_SHARE = 0.55

type City = { part: BasePart, center: Vector3, radius: number, houses: number, fallen: number }

-- As bright as the real ground beside it, which is a photograph and has its own shadows.
local GROUND_TINT = Vector3.new(0.74, 0.79, 0.68)
local PLAIN_TINT = Vector3.new(0.86, 0.86, 0.86)
-- Nothing on the moon is lit from the sky, and white would stand out like chalk.
local MOON_TINT = Vector3.new(0.6, 0.6, 0.62)
-- After dark the island's cities change to a picture with lights in the windows, turned up
-- because a picture cannot shine by itself.
local NIGHT_TINT = Vector3.new(1.7, 1.6, 1.5)

local function place(
	piece: FarPieces.Piece,
	picture: string,
	tint: Vector3,
	at: Vector3,
	parent: Instance
): Part
	local part = Instance.new("Part")
	part.Name = "FarLand"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = Vector3.new(4, 4, 4)
	-- Anything smoother throws the low sun back in one great pale patch.
	part.Material = Enum.Material.Fabric
	-- A model comes out of Roblox's importer facing the other way.
	part.CFrame = CFrame.new(at + piece.middle) * CFrame.Angles(0, math.pi, 0)
	-- A part may not be as big as this, but the mesh in it may.
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = piece.mesh
	mesh.TextureId = picture
	mesh.VertexColor = tint
	mesh.Scale = Vector3.one * piece.scale
	mesh.Parent = part
	part.Parent = parent
	return part
end

local cities = {} :: { [string]: City }
local isDark = false

local function lightCities(isNight: boolean)
	isDark = isNight
	for _, city in cities do
		local mesh = city.part:FindFirstChildOfClass("SpecialMesh")
		if mesh and WorldPlan.RegionAt(city.center.X) == WorldPlan.Island then
			mesh.TextureId = FarPieces.Pictures[if isNight then "night" else "island"]
			mesh.VertexColor = if isNight then NIGHT_TINT else PLAIN_TINT
		end
	end
end

function FarLand.Build(region: WorldPlan.Region, parent: Instance)
	local at = Vector3.new(region.originX, 0, 0)
	for _, piece in FarPieces.Land do
		if piece.kind == region.id then
			local tint = if region == WorldPlan.Island then GROUND_TINT else Vector3.one
			place(
				piece,
				FarPieces.Pictures[piece.kind],
				tint,
				at - Vector3.new(0, UNDER, 0),
				parent
			)
		elseif piece.kind == "isles" and region == WorldPlan.Island then
			place(piece, FarPieces.Pictures.isles, PLAIN_TINT, at, parent)
		end
	end
	local built = WorldPlan.Get()
	for _, kind in { built.cities, built.towns } do
		for _, plan in kind do
			local piece = FarPieces.Cities[plan.cityId]
			if piece and WorldPlan.RegionAt(plan.center.X) == region then
				cities[plan.cityId] = {
					-- The walls are painted in a corner of the picture of the island. Those on
					-- the moon have their own, or it looks like the island on the horizon.
					part = place(
						piece,
						FarPieces.Pictures[if region == WorldPlan.Moon then "base" else "island"],
						if region == WorldPlan.Moon then MOON_TINT else PLAIN_TINT,
						at,
						parent
					),
					center = plan.center,
					radius = plan.radius,
					houses = 0,
					fallen = 0,
				}
			end
		end
	end
	for _, building in built.buildings do
		-- Those of a map that is built already have been counted.
		local city = cities[building.cityId]
		if city and WorldPlan.RegionAt(city.center.X) == region then
			city.houses += 1
		end
	end
end

-- Which of the cities are far enough off, and still stand.
function FarLand.Step(camera: Vector3)
	if next(cities) == nil then
		return
	end
	local isNight = IslandSky.IsNight()
	if isNight ~= isDark then
		lightCities(isNight)
	end
	for _, city in cities do
		city.fallen = 0
	end
	local byId = WorldPlan.Get().buildingById
	for name in CityState.GetFolder():GetAttributes() do
		local building = byId[name]
		local city = if building then cities[building.cityId] else nil
		if city then
			city.fallen += 1
		end
	end
	for _, city in cities do
		local away = ((city.center - camera) * Vector3.new(1, 0, 1)).Magnitude
		local isShown = away > HOUSES_DRAWN - city.radius / 2
			and city.fallen < city.houses * (1 - STANDING_SHARE)
		city.part.Transparency = if isShown then 0 else 1
	end
end

return table.freeze(FarLand)
