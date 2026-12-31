--!strict

-- Where a commander may lay a mine. Like TurretPlacementRules, the preview and the server
-- both ask here, and only the server's answer counts.
local CollectionService = game:GetService("CollectionService")

local CityPlay = require(script.Parent.CityPlay)
local Config = require(script.Parent.Config)
local CoverContract = require(script.Parent.CoverContract)
local DestructibleContract = require(script.Parent.DestructibleContract)
local EconomyContract = require(script.Parent.EconomyContract)
local KaijuLocator = require(script.Parent.KaijuLocator)
local MineRules = require(script.Parent.MineRules)
local ModularDestructibleContract = require(script.Parent.ModularDestructibleContract)
local TurretContract = require(script.Parent.TurretContract)
local VehicleContract = require(script.Parent.VehicleContract)
local WorldPlan = require(script.Parent.World.WorldPlan)

local FLAT = Vector3.new(1, 0, 1)
local IN_THE_WAY = {
	DestructibleContract.Tag,
	ModularDestructibleContract.Tag,
	TurretContract.Tag,
	VehicleContract.Tag,
}

local MinePlacement = {}

local function isOnSomething(instance: Instance): boolean
	local current = instance:FindFirstAncestorOfClass("Model")
	while current do
		if current:FindFirstChildOfClass("Humanoid") then
			return true
		end
		for _, tag in IN_THE_WAY do
			if CollectionService:HasTag(current, tag) then
				return true
			end
		end
		current = current:FindFirstAncestorOfClass("Model")
	end
	return CollectionService:HasTag(instance, ModularDestructibleContract.ChunkTag)
		or CollectionService:HasTag(instance, CoverContract.Tag)
end

-- Returns why it cannot go there, or nil when it can.
function MinePlacement.Problem(player: Player, character: Model, surface: RaycastResult): string?
	local position = surface.Position
	local root = character:FindFirstChild("HumanoidRootPart")
	if
		not root
		or not root:IsA("BasePart")
		or (position - root.Position).Magnitude > EconomyContract.MaxPlacementDistance
	then
		return "TOO FAR AWAY"
	elseif surface.Normal.Y < EconomyContract.MinPlacementNormalY then
		return "TOO STEEP"
	elseif isOnSomething(surface.Instance) then
		return "ONLY ON THE GROUND"
	end
	local city = WorldPlan.CityAt(position)
	local problem = if Config.World.LivingIsland
		then CityPlay.BuildProblem(if city then city.cityId else nil)
		else nil
	if problem then
		return problem
	end
	local kaiju = KaijuLocator.Character()
	if
		kaiju
		and ((kaiju:GetPivot().Position - position) * FLAT).Magnitude < MineRules.KaijuClear
	then
		return "TOO CLOSE TO THE KAIJU"
	end
	local owned = 0
	for _, mine in CollectionService:GetTagged(MineRules.Tag) do
		if not mine:IsA("Model") or not mine:IsDescendantOf(workspace) then
			continue
		end
		local at = mine:GetPivot().Position
		if ((at - position) * FLAT).Magnitude < MineRules.Spacing then
			return "TOO CLOSE TO ANOTHER MINE"
		end
		if
			mine:GetAttribute(MineRules.Attribute.OwnerUserId) == player.UserId
			and WorldPlan.CityAt(at) == city
		then
			owned += 1
		end
	end
	return if owned >= MineRules.MostEach then `YOUR LIMIT IS {MineRules.MostEach} MINES` else nil
end

return table.freeze(MinePlacement)
