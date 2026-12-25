--!strict

-- Where in a city a commander comes back. That is its hub, unless the kaiju is
-- standing over it: then a street nearby that is out of the kaiju's reach.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local KaijuLocator = require(ReplicatedStorage.Shared.KaijuLocator)
local WorldPlan = require(ReplicatedStorage.Shared.World.WorldPlan)

local SafeSpawn = {}

local FLAT = Vector3.new(1, 0, 1)
-- A smash reaches about 65 studs and a charge about 100. Provisional.
local DANGER = 170
-- Further than that, but still close enough to see what it is doing.
local WANTED = 230
local FEET = 4

local function flat(a: Vector3, b: Vector3): number
	return ((a - b) * FLAT).Magnitude
end

-- Nil when the hub will do. `kaiju` is where it stands, or nil when there is none.
function SafeSpawn.Away(cityId: string, kaiju: Vector3?): CFrame?
	local city = WorldPlan.CityById(cityId)
	if not city or not kaiju or flat(city.spawn.Position, kaiju) >= DANGER then
		return nil
	end
	local best: Vector3? = nil
	local bestScore = math.huge
	for _, street in WorldPlan.Get().streets do
		if street.cityId ~= cityId then
			continue
		end
		for _, share in { 0.3, 0.5, 0.7 } do
			local spot = street.from:Lerp(street.to, share)
			local distance = flat(spot, kaiju)
			-- Too near costs far more than a longer walk.
			local score = math.abs(distance - WANTED)
				+ (if distance < WANTED then 1000 else 0)
				+ flat(spot, city.spawn.Position) * 0.25
			if score < bestScore then
				best, bestScore = spot, score
			end
		end
	end
	if not best then
		return nil
	end
	local position = best + Vector3.new(0, FEET, 0)
	return CFrame.lookAt(position, Vector3.new(kaiju.X, position.Y, kaiju.Z))
end

-- The same, with the kaiju wherever it is now.
function SafeSpawn.Find(cityId: string): CFrame?
	local body = KaijuLocator.Character()
	local root = if body then body:FindFirstChild("HumanoidRootPart") else nil
	return SafeSpawn.Away(cityId, if root and root:IsA("BasePart") then root.Position else nil)
end

return table.freeze(SafeSpawn)
