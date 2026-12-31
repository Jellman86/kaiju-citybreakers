--!strict

-- Everything near a kaiju that it could pick up, apart from cars, which only each
-- player's own device can see. The kaiju's device uses this to choose and to say what the
-- button will take; the server uses the same to look up what it was asked for and to
-- decide. Neither believes the other.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CarryRules = require(script.Parent.CarryRules)
local CityCoreContract = require(script.Parent.CityCoreContract)
local CityState = require(script.Parent.World.CityState)
local Config = require(script.Parent.Config)
local CoreShield = require(script.Parent.CoreShield)
local DestructibleContract = require(script.Parent.DestructibleContract)
local GameMode = require(script.Parent.GameMode)
local GrabRules = require(script.Parent.GrabRules)
local HeartRules = require(script.Parent.HeartRules)
local KaijuForm = require(script.Parent.KaijuForm)
local KaijuGrowth = require(script.Parent.KaijuGrowth)
local LaunchRules = require(script.Parent.LaunchRules)
local ModularDestructibleContract = require(script.Parent.ModularDestructibleContract)
local PlayerRole = require(script.Parent.PlayerRole)
local VehicleContract = require(script.Parent.VehicleContract)

local GrabTarget = {}

export type Thing = {
	id: string,
	kind: GrabRules.Kind,
	position: Vector3,
	-- Somebody is in it, or it is somebody.
	crewed: boolean,
	-- A vehicle or a commander's body. For a building, the building.
	model: Model,
	player: Player?,
	-- For a building, what the fist would close on.
	part: BasePart?,
}

local VEHICLE = VehicleContract.Attribute
local KINDS: { [string]: GrabRules.Kind } = table.freeze({
	[VehicleContract.Archetype.Tank] = GrabRules.Kind.Tank,
	[VehicleContract.Archetype.Helicopter] = GrabRules.Kind.Helicopter,
	-- The two that stand free on every hub (TransportService).
	ArcadeHeli = GrabRules.Kind.Helicopter,
	Recon = GrabRules.Kind.Buggy,
}) :: any

-- A box in front of the chest, as deep as a smash reaches and not as wide, so that what
-- it tears a piece out of is what it is looking at.
local BUILDING_BOX = Config.Combat.BasicAttackHitboxSize * Vector3.new(0.7, 1, 1)
local MOST_BUILDINGS = 24

function GrabTarget.Root(kaiju: Model): (BasePart?, Vector3)
	local root = kaiju:FindFirstChild("HumanoidRootPart")
	local humanoid = kaiju:FindFirstChildOfClass("Humanoid")
	if not root or not root:IsA("BasePart") or not humanoid or humanoid.Health <= 0 then
		return nil, Vector3.zero
	end
	return root, root.Position - Vector3.new(0, root.Size.Y / 2 + humanoid.HipHeight, 0)
end

-- In a fist, or on its way through the air out of one.
function GrabTarget.IsTaken(model: Instance): boolean
	return model:GetAttribute(GrabRules.Attribute.HeldBy) ~= nil
		or model:GetAttribute(GrabRules.Attribute.FlownFrom) ~= nil
end

local function driverOf(vehicle: Model): Player?
	local userId = vehicle:GetAttribute(VEHICLE.DriverUserId)
	return if type(userId) == "number" and userId ~= 0
		then Players:GetPlayerByUserId(userId)
		else nil
end

function GrabTarget.OfVehicle(vehicle: Instance): Thing?
	if not vehicle:IsA("Model") or not vehicle:IsDescendantOf(workspace) then
		return nil
	end
	local kind = KINDS[tostring(vehicle:GetAttribute(VEHICLE.Archetype))]
	local id = vehicle:GetAttribute(VEHICLE.Id)
	local health = vehicle:GetAttribute(VEHICLE.Health)
	if
		not kind
		or type(id) ~= "string"
		or id == ""
		or vehicle:GetAttribute(VEHICLE.State) == VehicleContract.State.Defeated
		or type(health) ~= "number"
		or health <= 0
	then
		return nil
	end
	local driver = driverOf(vehicle)
	return {
		id = GrabRules.VehicleId(id),
		kind = kind,
		position = vehicle:GetPivot().Position,
		crewed = driver ~= nil,
		model = vehicle,
		player = driver,
	}
end

-- Nil for anybody who is not there to be taken at all: a driver comes with the vehicle,
-- and a gunner is indoors.
function GrabTarget.OfCommander(player: Player): Thing?
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if
		not PlayerRole.IsHuman(player)
		or not VehicleContract.IsOnFoot(player)
		or not character
		or not character:IsDescendantOf(workspace)
		or not humanoid
		or humanoid.Health <= 0
		-- As good as knocked out, and flying past.
		or character:GetAttribute(LaunchRules.FlungAttribute) ~= nil
		or not root
		or not root:IsA("BasePart")
	then
		return nil
	end
	return {
		id = GrabRules.CommanderId(player.UserId),
		kind = GrabRules.Kind.Commander,
		position = root.Position,
		crewed = true,
		model = character,
		player = player,
	}
end

-- Under something solid that does not belong to anybody who walks about.
local function isIndoors(thing: Thing, kaiju: Model): boolean
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { thing.model, kaiju }
	params.RespectCanCollide = true
	return workspace:Raycast(thing.position, Vector3.new(0, GrabRules.RoofHeight, 0), params) ~= nil
end

-- Why the kaiju may not take this one, or nil. Reach is asked about separately, because
-- the server allows more of it. `now` is the server's clock.
function GrabTarget.Problem(thing: Thing, kaiju: Model, now: number): string?
	local attribute = GrabRules.Attribute
	local model, player = thing.model, thing.player
	local rests = GrabRules.RestsUntil(model:GetAttribute(attribute.RestsUntil)) or 0
	if player then
		rests =
			math.max(rests, GrabRules.RestsUntil(player:GetAttribute(attribute.RestsUntil)) or 0)
	end
	local held = GrabTarget.IsTaken(model)
	local inside, shielded = false, false
	if thing.kind == GrabRules.Kind.Commander then
		local root = model:FindFirstChild("HumanoidRootPart")
		-- Something else has hold of them: the ground under them has not come yet, or
		-- the shutters of a lost city are coming down.
		held = held or (root ~= nil and root:IsA("BasePart") and root.Anchored)
		shielded = model:FindFirstChildWhichIsA("ForceField") ~= nil
		inside = not held and not shielded and isIndoors(thing, kaiju)
	elseif thing.crewed and not GrabRules.TakesRiders then
		local archetype = model:GetAttribute(VEHICLE.Archetype)
		inside = archetype == "ArcadeHeli" or archetype == "Recon"
	end
	return GrabRules.Problem({
		kind = thing.kind,
		young = CoreShield.IsYoung(KaijuGrowth.Level(kaiju)),
		now = now,
		restsUntil = rests,
		inside = inside,
		shielded = shielded,
		held = held,
	})
end

-- Every vehicle and commander round here, whether or not it can be taken.
function GrabTarget.Near(feet: Vector3): { Thing }
	local list = {} :: { Thing }
	for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
		if
			vehicle:IsA("Model")
			and (vehicle:GetPivot().Position - feet).Magnitude < GrabRules.LookRadius
		then
			local thing = GrabTarget.OfVehicle(vehicle)
			if thing then
				table.insert(list, thing)
			end
		end
	end
	for _, player in Players:GetPlayers() do
		local thing = GrabTarget.OfCommander(player)
		if thing and (thing.position - feet).Magnitude < GrabRules.LookRadius then
			table.insert(list, thing)
		end
	end
	return list
end

-- The best vehicle or commander in reach, and how good it is against a car
-- (CarryRules.Score). `look` is the way the player is looking.
function GrabTarget.Best(kaiju: Model, look: Vector3, now: number): (Thing?, number)
	local root, feet = GrabTarget.Root(kaiju)
	local best: Thing?, bestScore = nil, math.huge
	if not root then
		return nil, bestScore
	end
	local scale = KaijuForm.Of(kaiju).scale
	for _, thing in GrabTarget.Near(feet) do
		local score = GrabRules.Score(feet, look, thing, scale)
		if score and score < bestScore and not GrabTarget.Problem(thing, kaiju, now) then
			best, bestScore = thing, score
		end
	end
	return best, bestScore
end

-- Whether a fist gets anything out of this building. The server hurts it to find out;
-- this is so that the button does not promise what it cannot do.
local function isSolid(structure: Model, isYoung: boolean): boolean
	local attribute = DestructibleContract.Attribute
	local health = structure:GetAttribute(attribute.CurrentHealth)
	local home = structure:GetAttribute("HomeCityId")
	return structure:GetAttribute(attribute.State) ~= "Collapsed"
		and (type(health) ~= "number" or health > 0)
		-- These go flat under its feet and are no taller than its shins.
		and structure:GetAttribute(CityState.CrushableAttribute) ~= true
		and not CoreShield.Holds(structure:GetAttribute(CoreShield.PoweredAttribute))
		and not (isYoung and type(home) == "string" and CityCoreContract.GetDefinition(home) ~= nil)
end

local function buildingOf(part: BasePart, isYoung: boolean): Thing?
	if CollectionService:HasTag(part, ModularDestructibleContract.ChunkTag) then
		local id = part:GetAttribute(ModularDestructibleContract.Attribute.Id)
		local index = part:GetAttribute(ModularDestructibleContract.Attribute.ChunkIndex)
		local tower = part:FindFirstAncestorOfClass("Model")
		-- The tall ones that come apart stand in cities, which are closed at first.
		if type(id) ~= "string" or type(index) ~= "number" or not tower or isYoung then
			return nil
		end
		return {
			id = GrabRules.ChunkId(id, index),
			kind = GrabRules.Kind.Building,
			position = part.Position,
			crewed = false,
			model = tower,
			part = part,
		}
	end
	local candidate: Instance? = part
	while candidate and candidate ~= workspace do
		if
			candidate:IsA("Model")
			and CollectionService:HasTag(candidate, DestructibleContract.Tag)
		then
			local id = candidate:GetAttribute(DestructibleContract.Attribute.StructureId)
			if type(id) ~= "string" or id == "" or not isSolid(candidate, isYoung) then
				return nil
			end
			return {
				id = GrabRules.StructureId(id),
				kind = GrabRules.Kind.Building,
				position = part.Position,
				crewed = false,
				model = candidate,
				part = part,
			}
		end
		candidate = candidate.Parent
	end
	return nil
end

local function nearestBuilding(
	parts: { BasePart },
	from: Vector3,
	isYoung: boolean,
	wanted: string?
): Thing?
	local best: Thing?, nearest = nil, math.huge
	for _, part in parts do
		local at = part:GetClosestPointOnSurface(from)
		local distance = (at - from).Magnitude
		if distance < nearest then
			local thing = buildingOf(part, isYoung)
			if thing and (wanted == nil or thing.id == wanted) then
				thing.position = at
				best, nearest = thing, distance
			end
		end
	end
	return best
end

local function buildingParams(kaiju: Model): OverlapParams
	local params = OverlapParams.new()
	params.CollisionGroup = DestructibleContract.AttackQueryCollisionGroup
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { kaiju }
	return params
end

-- The building in front of the kaiju, if there is one its fist can close on. `position`
-- is where on it.
function GrabTarget.Building(kaiju: Model, look: Vector3): Thing?
	local root = GrabTarget.Root(kaiju)
	local ahead = look * Vector3.new(1, 0, 1)
	if not root or ahead.Magnitude < 0.01 then
		return nil
	end
	local scale = KaijuForm.Of(kaiju).scale
	local params = buildingParams(kaiju)
	params.MaxParts = MOST_BUILDINGS
	local box = CFrame.lookAlong(root.Position, ahead.Unit)
		* CFrame.new(0, 0, -Config.Combat.BasicAttackForwardOffset * scale)
	return nearestBuilding(
		workspace:GetPartBoundsInBox(box, BUILDING_BOX * scale, params),
		root.Position,
		CoreShield.IsYoung(KaijuGrowth.Level(kaiju)),
		nil
	)
end

-- As far as a smash reaches, all the way round.
local function armOf(kaiju: Model): number
	local scale = KaijuForm.Of(kaiju).scale
	return Config.Combat.BasicAttackForwardOffset * scale + BUILDING_BOX.Z * scale / 2
end

-- The heart of a core that is so nearly broken that it can be torn out, if one is in
-- reach. `position` is where on the core the fist goes in.
function GrabTarget.Heart(kaiju: Model, slack: number?): Thing?
	local root = GrabTarget.Root(kaiju)
	if not root or GameMode.IsRuin() or CoreShield.IsYoung(KaijuGrowth.Level(kaiju)) then
		return nil
	end
	-- The last one is out, and its city falls when it lands.
	if ReplicatedStorage:GetAttribute(HeartRules.LastAttribute) then
		return nil
	end
	local attribute = DestructibleContract.Attribute
	local best: Thing?, nearest = nil, armOf(kaiju) + (slack or 0)
	for _, core in CollectionService:GetTagged(CityCoreContract.Tag) do
		local id = core:GetAttribute(attribute.StructureId)
		-- Only a city in this round has one, and only until it falls.
		local state = core:GetAttribute(CityCoreContract.Attribute.CoreState)
		local part = core:FindFirstChild("DamageHitbox")
		if
			not core:IsA("Model")
			or not core:IsDescendantOf(workspace)
			or type(id) ~= "string"
			or state == nil
			or state == CityCoreContract.State.Destroyed
			or core:GetAttribute(attribute.State) == "Collapsed"
			or CoreShield.Holds(core:GetAttribute(CoreShield.PoweredAttribute))
			or not HeartRules.IsLoose(
				core:GetAttribute(attribute.CurrentHealth),
				core:GetAttribute(attribute.MaxHealth)
			)
			or not part
			or not part:IsA("BasePart")
		then
			continue
		end
		local at = part:GetClosestPointOnSurface(root.Position)
		local distance = (at - root.Position).Magnitude
		if distance < nearest then
			nearest = distance
			best = {
				id = GrabRules.HeartId(id),
				kind = GrabRules.Kind.Heart,
				position = at,
				crewed = false,
				model = core,
				part = part,
			}
		end
	end
	return best
end

-- What a request names, or nil. It is all made up until it is found here. Says nothing
-- about whether it can be reached, but for a building, which is only looked for within
-- the reach of a smash in any direction.
function GrabTarget.Find(kaiju: Model, id: any): Thing?
	local named = GrabRules.Parse(id)
	local root = GrabTarget.Root(kaiju)
	if not named or not root then
		return nil
	elseif named.what == "Commander" then
		local userId = tonumber(named.id)
		local player = if userId
				and userId == math.floor(userId)
				and math.abs(userId) < 2 ^ 53
			then Players:GetPlayerByUserId(userId)
			else nil
		return if player then GrabTarget.OfCommander(player) else nil
	elseif named.what == "Vehicle" then
		for _, vehicle in CollectionService:GetTagged(VehicleContract.Tag) do
			if vehicle:GetAttribute(VEHICLE.Id) == named.id then
				return GrabTarget.OfVehicle(vehicle)
			end
		end
		return nil
	elseif named.what == "Heart" then
		local heart = GrabTarget.Heart(kaiju, CarryRules.ReachSlack)
		return if heart and heart.id == id then heart else nil
	end
	local reach = armOf(kaiju) + CarryRules.ReachSlack
	return nearestBuilding(
		workspace:GetPartBoundsInRadius(root.Position, reach, buildingParams(kaiju)),
		root.Position,
		CoreShield.IsYoung(KaijuGrowth.Level(kaiju)),
		id
	)
end

return table.freeze(GrabTarget)
