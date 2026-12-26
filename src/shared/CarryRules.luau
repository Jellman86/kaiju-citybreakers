--!strict

-- A kaiju picks a car up off the street and throws it. The cars are only drawn on
-- each player's own device, so the server cannot see them: it checks that the kaiju
-- could have reached one from where it stands, that there is a street there, and that
-- it has not thrown one a moment ago. The kind of car changes nothing but its looks,
-- so there is nothing to win by making one up. Every number here is provisional.
local CarryRules = {}

-- On the player of a kaiju, by their own device: a car is in reach or in its hands.
CarryRules.NearAttribute = "CarNear"

-- From the kaiju to a car, along the ground. Anything nearer than its feet reach is
-- flattened, so this has to be well past that.
CarryRules.Reach = 64
-- For a car that drove on while the message was on its way.
CarryRules.ReachSlack = 26
CarryRules.HeightReach = 45
-- How long it takes to stoop and lift it.
CarryRules.LiftSeconds = 0.55
-- From one car picked up to the next.
CarryRules.CooldownSeconds = 5
-- From the middle of the body to where a throw starts. A little further in than the
-- fist, which reaches past the houses on either side of a narrow street.
CarryRules.Hand = Vector3.new(15, 40, -9)

CarryRules.Range = 420
CarryRules.Speed = 175
CarryRules.Splash = 24
-- One car is worth about three blows of the fist.
CarryRules.Damage = 15
CarryRules.Structures = 3
CarryRules.TurretDamage = 190
CarryRules.VehicleDamage = 130
CarryRules.HumanDamage = 60

-- The computer's kaiju: how long it holds one up before throwing it, so there is time
-- to see it coming, and how long before it looks for another.
CarryRules.AiHoldSeconds = 0.8
CarryRules.AiCooldownSeconds = 15
CarryRules.AiNearest = 70
CarryRules.AiFurthest = 330

-- Every car that drives or parks in a city, and how big it is drawn there.
CarryRules.CarScale = 0.95
CarryRules.BusScale = 0.82
local EARTH_CARS = table.freeze({
	"Hatchback",
	"RedCar",
	"Taxi",
	"TealSedan",
	"Pickup",
	"CreamCar",
	"Sedan",
	"OrangeVan",
	"Van",
	"RedTruck",
	"Bus",
}) :: { string }

-- The moon's own. The colour is a part of the kind, so that a car is still the same one
-- to everybody when it has been picked up. The first has no name: it is left white.
CarryRules.MoonVehicles =
	table.freeze({ "MoonBuggy", "MoonCab", "MoonHauler", "MoonTruck", "MoonBus" }) :: { string }
CarryRules.MoonPaints = table.freeze({ "", "Mango", "Lagoon", "Berry" }) :: { string }

local function inEveryPaint(vehicles: { string }): { string }
	local kinds = {} :: { string }
	for _, vehicle in vehicles do
		for _, paint in CarryRules.MoonPaints do
			table.insert(kinds, vehicle .. paint)
		end
	end
	return table.freeze(kinds)
end

local MOON_CARS = inEveryPaint(CarryRules.MoonVehicles)

-- By the id of the map. Nothing from one of them is ever seen on another.
function CarryRules.CarsOn(mapId: string): { string }
	return if mapId == "moon" then MOON_CARS else EARTH_CARS
end

function CarryRules.IsCar(kind: any, mapId: string): boolean
	return type(kind) == "string" and table.find(CarryRules.CarsOn(mapId), kind) ~= nil
end

-- Too long for anything but an avenue.
function CarryRules.IsBus(kind: string): boolean
	return kind == "Bus" or string.sub(kind, 1, 7) == "MoonBus"
end

function CarryRules.ScaleOf(kind: string): number
	return if CarryRules.IsBus(kind) then CarryRules.BusScale else CarryRules.CarScale
end

function CarryRules.CanReach(kaiju: Vector3, car: Vector3): boolean
	local offset = car - kaiju
	return Vector3.new(offset.X, 0, offset.Z).Magnitude <= CarryRules.Reach + CarryRules.ReachSlack
		and math.abs(offset.Y) <= CarryRules.HeightReach
end

-- How good a car is to pick up: near, and near the middle of the view. Lower is
-- better; nil is out of reach or behind.
function CarryRules.Score(kaiju: Vector3, look: Vector3, car: Vector3): number?
	local offset = car - kaiju
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local ahead = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude > CarryRules.Reach or math.abs(offset.Y) > CarryRules.HeightReach then
		return nil
	end
	if flat.Magnitude < 0.1 or ahead.Magnitude < 0.01 then
		return flat.Magnitude
	end
	local facing = flat.Unit:Dot(ahead.Unit)
	if facing < -0.2 then
		return nil
	end
	return flat.Magnitude + (1 - facing) * 45
end

export type Street = { from: Vector3, to: Vector3, halfWidth: number, cityId: string }

-- Towns out on the open sea floor have streets and nobody driving on them.
function CarryRules.HasCars(street: Street): boolean
	return string.sub(street.cityId, 1, 5) ~= "TownD"
end

-- The nearest point of a street's middle line.
function CarryRules.OnStreet(street: Street, position: Vector3): Vector3
	local along = street.to - street.from
	local length = along:Dot(along)
	if length < 0.01 then
		return street.from
	end
	local share = math.clamp((position - street.from):Dot(along) / length, 0, 1)
	return street.from + along * share
end

-- Whether a car could be standing or driving here.
function CarryRules.IsOnAnyStreet(streets: { Street }, position: Vector3): boolean
	for _, street in streets do
		if CarryRules.HasCars(street) then
			local offset = CarryRules.OnStreet(street, position) - position
			-- A car turning a corner is a little outside both streets.
			if
				Vector3.new(offset.X, 0, offset.Z).Magnitude < street.halfWidth + 18
				and math.abs(offset.Y) < 30
			then
				return true
			end
		end
	end
	return false
end

-- Where a kaiju that cannot see the cars finds one: beside the kerb of the nearest
-- street, close enough to take and not under its feet.
function CarryRules.NearestKerb(streets: { Street }, kaiju: Vector3): Vector3?
	local best: Vector3? = nil
	local bestDistance = math.huge
	for _, street in streets do
		if not CarryRules.HasCars(street) then
			continue
		end
		local middle = CarryRules.OnStreet(street, kaiju)
		local along = street.to - street.from
		if (middle - kaiju).Magnitude > CarryRules.Reach + 60 or along.Magnitude < 1 then
			continue
		end
		local across = along.Unit:Cross(Vector3.yAxis) * math.max(0, street.halfWidth - 3.4)
		for _, slide in { 0, 30, -30 } do
			for _, side in { 1, -1 } do
				local spot = CarryRules.OnStreet(street, middle + along.Unit * slide)
					+ across * side
				local distance = ((spot - kaiju) * Vector3.new(1, 0, 1)).Magnitude
				if distance > 22 and distance < CarryRules.Reach and distance < bestDistance then
					best, bestDistance = spot, distance
				end
			end
		end
	end
	return best
end

return table.freeze(CarryRules)
