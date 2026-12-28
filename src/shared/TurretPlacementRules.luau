--!strict

-- Where a commander may build a gun. The preview and the server both ask here,
-- so a spot shown in green is a spot the server will accept. The server's answer
-- is the only one that counts.
local CollectionService = game:GetService("CollectionService")

local Config = require(script.Parent.Config)
local CoverContract = require(script.Parent.CoverContract)
local DestructibleContract = require(script.Parent.DestructibleContract)
local EconomyContract = require(script.Parent.EconomyContract)
local ModularDestructibleContract = require(script.Parent.ModularDestructibleContract)
local TurretContract = require(script.Parent.TurretContract)
local VehicleContract = require(script.Parent.VehicleContract)
local WorldPlan = require(script.Parent.World.WorldPlan)

-- The body of a gun, starting high enough to ignore kerbs and gentle slopes.
local CLEARANCE_SIZE = Vector3.new(11, 7, 11)
local CLEARANCE_LIFT = 2.5
local VEHICLE_CLEARANCE = 15

local TurretPlacementRules = {}

-- Eight guns for each city, so whoever has lost one can start again in the next.
function TurretPlacementRules.InSameCity(gun: Model, position: Vector3): boolean
	return WorldPlan.CityAt(gun:GetPivot().Position) == WorldPlan.CityAt(position)
end

local overlap = OverlapParams.new()
overlap.FilterType = Enum.RaycastFilterType.Exclude
overlap.MaxParts = 60

local function taggedAncestor(instance: Instance, tags: { string }): Instance?
	local current: Instance? = instance
	while current and current ~= workspace do
		if current:IsA("Model") then
			for _, tag in tags do
				if CollectionService:HasTag(current, tag) then
					return current
				end
			end
		end
		current = current.Parent
	end
	return nil
end

local MOVING = { VehicleContract.Tag, TurretContract.Tag }
local BUILT = { DestructibleContract.Tag, ModularDestructibleContract.Tag }

local function standsOnSomeone(instance: Instance): boolean
	local model = instance:FindFirstAncestorOfClass("Model")
	return model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
end

-- Returns why the gun cannot go there, or nil when it can.
function TurretPlacementRules.Problem(
	player: Player,
	character: Model,
	surface: RaycastResult,
	ignore: { Instance }
): string?
	local position = surface.Position
	local root = character:FindFirstChild("HumanoidRootPart")
	if
		not root
		or not root:IsA("BasePart")
		or (position - root.Position).Magnitude > EconomyContract.MaxPlacementDistance
	then
		return "TOO FAR AWAY"
	end
	if surface.Normal.Y < EconomyContract.MinPlacementNormalY then
		return "TOO STEEP"
	end
	if
		taggedAncestor(surface.Instance, MOVING)
		or standsOnSomeone(surface.Instance)
		or CollectionService:HasTag(surface.Instance, CoverContract.Tag)
	then
		return "SPOT IS BLOCKED"
	end
	if Config.World.LivingIsland then
		-- Guns belong to the city their commander is assigned to defend.
		local city = WorldPlan.CityAt(position)
		if not city or city.cityId ~= player:GetAttribute("AssignedCityId") then
			return "ONLY IN YOUR CITY"
		end
	end

	local owned, total = 0, 0
	for _, turret in CollectionService:GetTagged(TurretContract.Tag) do
		if not turret:IsA("Model") or not turret:IsDescendantOf(workspace) then
			continue
		end
		if (turret:GetPivot().Position - position).Magnitude < EconomyContract.MinTurretSpacing then
			return "TOO CLOSE TO ANOTHER GUN"
		end
		total += 1
		if
			turret:GetAttribute(TurretContract.Attribute.IsRuntimePlaced) == true
			and turret:GetAttribute(TurretContract.Attribute.OwnerUserId) == player.UserId
			and turret:GetAttribute(TurretContract.Attribute.CaptureState) ~= TurretContract.State.Destroyed
			and TurretPlacementRules.InSameCity(turret, position)
		then
			owned += 1
		end
	end
	if owned >= Config.Turrets.MaximumPlacedPerPlayer then
		return `YOUR LIMIT IS {Config.Turrets.MaximumPlacedPerPlayer} GUNS`
	end

	if total >= Config.Turrets.MaximumActive then
		return "NO ROOM FOR MORE GUNS"
	end

	-- Vehicle hitboxes sit in a collision group that overlap tests cannot see.
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if vehicle:IsA("Model") and vehicle:IsDescendantOf(workspace) then
			local offset = vehicle:GetPivot().Position - position
			if
				Vector2.new(offset.X, offset.Z).Magnitude < VEHICLE_CLEARANCE
				and math.abs(offset.Y) < VEHICLE_CLEARANCE
			then
				return "SPOT IS BLOCKED"
			end
		end
	end

	-- A gun may stand on a roof, but not inside a wall.
	local support = taggedAncestor(surface.Instance, BUILT)
	overlap.FilterDescendantsInstances = ignore
	local box = CFrame.new(position + Vector3.new(0, CLEARANCE_LIFT + CLEARANCE_SIZE.Y / 2, 0))
	for _, part in workspace:GetPartBoundsInBox(box, CLEARANCE_SIZE, overlap) do
		local building = if part.CanCollide then taggedAncestor(part, BUILT) else nil
		if
			(building and building ~= support)
			or (part.CanCollide and CollectionService:HasTag(part, CoverContract.Tag))
		then
			return "SPOT IS BLOCKED"
		end
	end
	return nil
end

return table.freeze(TurretPlacementRules)
